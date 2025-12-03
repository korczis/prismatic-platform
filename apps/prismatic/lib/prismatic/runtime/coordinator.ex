defmodule Prismatic.Runtime.Coordinator do
  @moduledoc """
  # Runtime Coordinator - The Central Heartbeat Authority

  The living heart of the mycelial organism. Subscribes to all step:* and run:*
  events, aggregates real-time metrics, and publishes unified heartbeat every
  1 second with complete system state.

  ## Responsibilities

  1. **Event Aggregation**: Subscribe to all prismatic:run:* and prismatic:step:*
  2. **Metrics Calculation**: Real-time calculation of system health metrics
  3. **Heartbeat Publishing**: Publish prismatic:heartbeat every 1000ms
  4. **State Persistence**: Save snapshots to Blackboard (if available)
  5. **Circuit Breaking**: Detect system degradation and trigger safeguards

  ## Heartbeat Payload

      %{
        "v" => 1,
        "t" => "2025-10-31T15:30:00.000000Z",
        "data" => %{
          "inflight" => 5,           # Currently executing steps
          "ok" => 142,               # Successful completions since startup
          "failed" => 3,             # Failed steps since startup
          "timeout" => 1,            # Timed out steps since startup
          "avg_latency_ms" => 850,   # Average step latency
          "agents" => %{             # Per-agent status
            "agent-123" => %{
              "status" => "active",
              "inflight" => 2,
              "avg_latency_ms" => 800
            }
          },
          "system" => %{
            "uptime_seconds" => 3600,
            "memory_mb" => 256,
            "cpu_percent" => 15.5
          }
        }
      }

  ## Usage

      # Start coordinator
      {:ok, pid} = Prismatic.Runtime.Coordinator.start_link([])

      # Get current metrics (for debugging)
      metrics = Prismatic.Runtime.Coordinator.get_metrics()

      # Force immediate heartbeat
      Prismatic.Runtime.Coordinator.pulse()
  """

  use GenServer
  require Logger

  alias Prismatic.Runtime.{Event, Topics, Telemetry}

  # Configuration
  # 1 second as specified
  @heartbeat_interval 1000
  # Keep 60 seconds of history
  @metrics_window 60
  # Performance window for throughput calculation
  @perf_window_seconds 60
  @pubsub Application.compile_env(:prismatic, :pubsub, Prismatic.PubSub)

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get current aggregated metrics"
  @spec get_metrics() :: {:ok, term()} | {:error, term()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  @doc "Force immediate heartbeat pulse"
  @spec pulse() :: term()
  def pulse do
    GenServer.cast(__MODULE__, :force_pulse)
  end

  @doc "Get current system health status"
  @spec health_status() :: term()
  def health_status do
    GenServer.call(__MODULE__, :health_status, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    # Subscribe to all runtime events
    Topics.all_run_topics() |> Enum.each(&Phoenix.PubSub.subscribe(@pubsub, &1))
    Topics.all_step_topics() |> Enum.each(&Phoenix.PubSub.subscribe(@pubsub, &1))

    # Subscribe to UI commands for coordinator control
    Phoenix.PubSub.subscribe(@pubsub, Topics.commands())

    # Schedule first heartbeat
    schedule_heartbeat()

    state = %{
      # Real-time counters
      metrics: %{
        # Currently executing steps
        inflight: 0,
        # Total successful completions
        ok: 0,
        # Total failures
        failed: 0,
        # Total timeouts
        timeout: 0,
        # Sum of all latencies
        total_latency: 0,
        # Count for average calculation
        completed_count: 0
      },

      # Per-agent tracking
      agents: %{},

      # Execution tracking (for inflight calculation)
      # step_id => start_time
      active_steps: %{},

      # Performance window (last N seconds) for throughput calculation
      # [{timestamp, event_type, latency_ms}]
      performance_window: :queue.new(),

      # Performance metrics (calculated periodically)
      performance: %{
        ops_per_sec: 0,
        p50_latency: 0,
        p95_latency: 0,
        p99_latency: 0
      },

      # Health tracking
      health: :healthy,
      health_history: [],

      # System info
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      last_heartbeat: nil,
      heartbeat_count: 0,

      # Configuration
      config: load_config()
    }

    Logger.info("💓 Runtime Coordinator started - Heartbeat every #{@heartbeat_interval}ms")

    # Schedule the initial heartbeat to start the 1Hz pulse
    schedule_heartbeat()

    {:ok, state}
  end

  ## Handle PubSub Events

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info({:prismatic, topic, payload}, state) do
    new_state =
      case Topics.extract_event(topic) do
        {:run, event} -> handle_run_event(event, payload, state)
        {:step, event} -> handle_step_event(event, payload, state)
        {:commands, _} -> handle_command_event(payload, state)
        _ -> state
      end

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:heartbeat, state) do
    new_state = publish_heartbeat(state)
    schedule_heartbeat()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("Runtime Coordinator received unknown message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Handle Calls and Casts

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_metrics, _from, state) do
    {:reply, format_metrics_for_client(state), state}
  end

  @impl true
  def handle_call(:health_status, _from, state) do
    health = calculate_health_status(state)
    {:reply, health, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast(:force_pulse, state) do
    new_state = publish_heartbeat(state)
    {:noreply, new_state}
  end

  ## Event Handlers

  defp handle_run_event("started", payload, state) do
    run_id = payload["run_id"]
    Logger.debug("🚀 Run started: #{run_id}")

    # Track run start in agent metrics if agent specified
    case payload["agent"] do
      %{"id" => agent_id} ->
        update_agent_metrics(state, agent_id, :run_started)

      _ ->
        state
    end
  end

  defp handle_run_event("finished", payload, state) do
    run_id = payload["run_id"]
    status = get_in(payload, ["data", "status"])
    Logger.debug("🏁 Run finished: #{run_id} (#{status})")

    # Track run completion
    case payload["agent"] do
      %{"id" => agent_id} ->
        update_agent_metrics(state, agent_id, :run_finished)

      _ ->
        state
    end
  end

  defp handle_run_event(_event, _payload, state), do: state

  defp handle_step_event("started", payload, state) do
    step_id = payload["step_id"]
    run_id = payload["run_id"]
    start_time = System.monotonic_time(:millisecond)

    Logger.debug("⚡ Step started: #{step_id}")

    # Track active step
    active_steps =
      Map.put(state.active_steps, step_id, %{
        run_id: run_id,
        start_time: start_time,
        agent: payload["agent"]
      })

    # Update inflight count
    metrics = %{state.metrics | inflight: map_size(active_steps)}

    %{state | active_steps: active_steps, metrics: metrics}
  end

  defp handle_step_event("finished", payload, state) do
    step_id = payload["step_id"]
    end_time = System.monotonic_time(:millisecond)

    case Map.pop(state.active_steps, step_id) do
      {nil, _} ->
        Logger.warning("Step finished but not tracked: #{step_id}")
        state

      {step_info, remaining_steps} ->
        # Calculate latency
        latency_ms = end_time - step_info.start_time

        Logger.debug("✅ Step finished: #{step_id} (#{latency_ms}ms)")

        # Update metrics
        updated_metrics = %{
          state.metrics
          | inflight: map_size(remaining_steps),
            ok: state.metrics.ok + 1,
            total_latency: state.metrics.total_latency + latency_ms,
            completed_count: state.metrics.completed_count + 1
        }

        # Add to performance window
        performance_window =
          add_to_performance_window(
            state.performance_window,
            {:step_finished, latency_ms,
             DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
          )

        # Update agent metrics if agent specified
        new_state = %{
          state
          | active_steps: remaining_steps,
            metrics: updated_metrics,
            performance_window: performance_window
        }

        case step_info.agent do
          %{"id" => agent_id} ->
            update_agent_metrics(new_state, agent_id, {:step_finished, latency_ms})

          _ ->
            new_state
        end
    end
  end

  defp handle_step_event("failed", payload, state) do
    step_id = payload["step_id"]

    case Map.pop(state.active_steps, step_id) do
      {nil, _} ->
        state

      {_step_info, remaining_steps} ->
        Logger.debug("❌ Step failed: #{step_id}")

        updated_metrics = %{
          state.metrics
          | inflight: map_size(remaining_steps),
            failed: state.metrics.failed + 1
        }

        %{state | active_steps: remaining_steps, metrics: updated_metrics}
    end
  end

  defp handle_step_event("timeout", payload, state) do
    step_id = payload["step_id"]

    case Map.pop(state.active_steps, step_id) do
      {nil, _} ->
        state

      {_step_info, remaining_steps} ->
        Logger.debug("⏰ Step timeout: #{step_id}")

        updated_metrics = %{
          state.metrics
          | inflight: map_size(remaining_steps),
            timeout: state.metrics.timeout + 1
        }

        %{state | active_steps: remaining_steps, metrics: updated_metrics}
    end
  end

  defp handle_step_event(_event, _payload, state), do: state

  defp handle_command_event(payload, state) do
    # Handle UI commands directed at coordinator
    case get_in(payload, ["data", "target"]) do
      "coordinator" ->
        handle_coordinator_command(payload, state)

      _ ->
        state
    end
  end

  defp handle_coordinator_command(payload, state) do
    command = get_in(payload, ["data", "command"])

    case command do
      "reset_metrics" ->
        Logger.info("💓 Coordinator: Resetting metrics")
        reset_metrics(state)

      "force_heartbeat" ->
        Logger.info("💓 Coordinator: Forcing heartbeat")
        publish_heartbeat(state)

      _ ->
        state
    end
  end

  ## Heartbeat Publishing

  defp publish_heartbeat(state) do
    # Calculate performance metrics
    avg_latency_ms = calculate_avg_latency(state.metrics)
    performance = calculate_performance_metrics(state)

    # Get system metrics
    system_metrics = get_system_metrics(state)

    # Calculate current health
    new_health = calculate_health_status(state)

    # Build heartbeat data
    heartbeat_data = %{
      "inflight" => state.metrics.inflight,
      "ok" => state.metrics.ok,
      "failed" => state.metrics.failed,
      "timeout" => state.metrics.timeout,
      "avg_latency_ms" => Float.round(avg_latency_ms, 2),
      "agents" => format_agent_metrics(state.agents),
      "system" => system_metrics,
      "performance" => %{
        "ops_per_sec" => performance.ops_per_sec,
        "p50_latency_ms" => performance.p50_latency,
        "p95_latency_ms" => performance.p95_latency,
        "p99_latency_ms" => performance.p99_latency
      }
    }

    # Publish heartbeat
    Event.heartbeat(heartbeat_data)

    # Emit telemetry
    Telemetry.emit_heartbeat(state.metrics, state.agents, system_metrics)

    # Detect health changes
    if new_health != state.health do
      Telemetry.emit_health_changed(state.health, new_health, state.metrics)
      Logger.warning("💓 Coordinator: Health changed #{state.health} → #{new_health}")
    end

    # Persist snapshot to Blackboard if available
    persist_snapshot(state, heartbeat_data)

    %{
      state
      | last_heartbeat:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        heartbeat_count: state.heartbeat_count + 1,
        health: new_health,
        performance: performance
    }
  end

  ## Metrics Management

  defp update_agent_metrics(state, agent_id, event) do
    current_agent =
      Map.get(state.agents, agent_id, %{
        status: :idle,
        inflight: 0,
        total_steps: 0,
        total_latency: 0,
        last_activity:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })

    updated_agent =
      case event do
        :run_started ->
          %{
            current_agent
            | status: :active,
              last_activity:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          }

        :run_finished ->
          %{
            current_agent
            | status: :idle,
              last_activity:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          }

        {:step_finished, latency_ms} ->
          %{
            current_agent
            | total_steps: current_agent.total_steps + 1,
              total_latency: current_agent.total_latency + latency_ms,
              last_activity:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          }

        _ ->
          current_agent
      end

    %{state | agents: Map.put(state.agents, agent_id, updated_agent)}
  end

  defp format_agent_metrics(agents) do
    Enum.reduce(agents, %{}, fn {agent_id, metrics}, acc ->
      avg_latency =
        if metrics.total_steps > 0 do
          metrics.total_latency / metrics.total_steps
        else
          0
        end

      formatted = %{
        "status" => to_string(metrics.status),
        "inflight" => metrics.inflight,
        "avg_latency_ms" => Float.round(avg_latency, 2),
        "last_activity" => DateTime.to_iso8601(metrics.last_activity)
      }

      Map.put(acc, agent_id, formatted)
    end)
  end

  defp get_system_metrics(state) do
    uptime_seconds =
      DateTime.diff(
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        state.started_at
      )

    # Get memory and CPU info
    memory_info = :erlang.memory()
    total_memory_bytes = Keyword.get(memory_info, :total, 0)
    memory_mb = Float.round(total_memory_bytes / 1_048_576, 2)

    %{
      "uptime_seconds" => uptime_seconds,
      "memory_mb" => memory_mb,
      "cpu_percent" => get_cpu_usage(),
      "process_count" => :erlang.system_info(:process_count),
      "active_steps" => map_size(state.active_steps)
    }
  end

  defp get_cpu_usage do
    # Get CPU usage (requires os_mon application)
    if Code.ensure_loaded?(:cpu_sup) do
      try do
        case :cpu_sup.util() do
          {usage, _} when is_number(usage) -> Float.round(usage, 1)
          _ -> 0.0
        end
      rescue
        _ -> 0.0
      end
    else
      # Default if os_mon not available
      0.0
    end
  end

  defp calculate_health_status(state) do
    inflight = state.metrics.inflight

    failed_rate =
      if state.metrics.ok + state.metrics.failed > 0 do
        state.metrics.failed / (state.metrics.ok + state.metrics.failed)
      else
        0
      end

    avg_latency =
      if state.metrics.completed_count > 0 do
        state.metrics.total_latency / state.metrics.completed_count
      else
        0
      end

    cond do
      # >20% failure rate
      failed_rate > 0.2 -> :critical
      # >10% failure rate
      failed_rate > 0.1 -> :degraded
      # >5s average latency
      avg_latency > 5000 -> :degraded
      # >100 concurrent steps
      inflight > 100 -> :degraded
      true -> :healthy
    end
  end

  ## Utility Functions

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
  end

  defp reset_metrics(state) do
    %{
      state
      | metrics: %{
          # Keep current inflight
          inflight: map_size(state.active_steps),
          ok: 0,
          failed: 0,
          timeout: 0,
          total_latency: 0,
          completed_count: 0
        },
        performance_window: []
    }
  end

  defp format_metrics_for_client(state) do
    avg_latency =
      if state.metrics.completed_count > 0 do
        state.metrics.total_latency / state.metrics.completed_count
      else
        0.0
      end

    %{
      metrics: %{
        inflight: state.metrics.inflight,
        ok: state.metrics.ok,
        failed: state.metrics.failed,
        timeout: state.metrics.timeout,
        avg_latency_ms: Float.round(avg_latency, 2)
      },
      agents: format_agent_metrics(state.agents),
      system: get_system_metrics(state),
      health: calculate_health_status(state),
      last_heartbeat: state.last_heartbeat
    }
  end

  defp load_config do
    %{
      heartbeat_interval: @heartbeat_interval,
      metrics_window: @metrics_window,
      blackboard_persistence: Application.get_env(:prismatic, :coordinator_persistence, true)
    }
  end

  defp persist_snapshot(state, heartbeat_data) do
    if state.config.blackboard_persistence do
      case safe_blackboard_call(:put, [
             :coordinator_snapshot,
             :current,
             %{
               timestamp:
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
               metrics: state.metrics,
               agents: state.agents,
               heartbeat_data: heartbeat_data
             }
           ]) do
        {:ok, _} ->
          :ok

        {:error, reason} ->
          Logger.debug("Failed to persist coordinator snapshot: #{inspect(reason)}")
      end
    end
  end

  defp safe_blackboard_call(function, args) do
    mod = Prismatic.Blackboard

    if Code.ensure_loaded?(mod) and function_exported?(mod, function, length(args)) do
      try do
        apply(mod, function, args)
      rescue
        e -> {:error, e}
      catch
        :exit, reason -> {:error, reason}
      end
    else
      {:error, :not_available}
    end
  end

  ## Performance Calculation

  defp add_to_performance_window(window, entry) do
    # Add new entry
    new_window = :queue.in(entry, window)

    # Remove entries older than window size
    prune_performance_window(new_window)
  end

  defp prune_performance_window(window) do
    cutoff =
      DateTime.add(
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        -@perf_window_seconds,
        :second
      )

    case :queue.out(window) do
      {{:value, {_event, _latency, timestamp}}, rest} ->
        if DateTime.compare(timestamp, cutoff) == :lt do
          prune_performance_window(rest)
        else
          window
        end

      {:empty, _} ->
        window
    end
  end

  defp calculate_performance_metrics(state) do
    # Extract latencies from performance window
    latencies =
      :queue.to_list(state.performance_window)
      |> Enum.map(fn {_event, latency_ms, _timestamp} -> latency_ms end)
      |> Enum.sort()

    # Calculate percentiles
    {p50, p95, p99} =
      if length(latencies) > 0 do
        {
          percentile(latencies, 0.50),
          percentile(latencies, 0.95),
          percentile(latencies, 0.99)
        }
      else
        {0.0, 0.0, 0.0}
      end

    # Calculate throughput (ops per second)
    ops_per_sec =
      if state.heartbeat_count > 0 do
        # Operations completed / uptime in seconds
        uptime_sec =
          DateTime.diff(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            state.started_at
          )

        if uptime_sec > 0 do
          Float.round(state.metrics.ok / uptime_sec, 2)
        else
          0.0
        end
      else
        0.0
      end

    %{
      ops_per_sec: ops_per_sec,
      p50_latency: Float.round(p50, 2),
      p95_latency: Float.round(p95, 2),
      p99_latency: Float.round(p99, 2)
    }
  end

  defp percentile([], _p), do: 0

  defp percentile(sorted_list, p) when is_list(sorted_list) and p >= 0 and p <= 1 do
    len = length(sorted_list)
    index = Float.ceil(len * p) - 1
    index = max(0, round(index))
    Enum.at(sorted_list, index, 0)
  end

  defp calculate_avg_latency(%{completed_count: 0}), do: 0.0

  defp calculate_avg_latency(%{total_latency: total, completed_count: count}) do
    # Ensure float division to avoid Float.round/2 errors
    total / count * 1.0
  end
end
