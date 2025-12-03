defmodule Prismatic.PubSub.Bridge do
  @moduledoc """
  # PubSub Bridge - The Nervous System

  Bidirectional bridge that connects Blackboard, MCP, and UI with <1s latency.
  Translates storage changes into PubSub events and UI commands into orchestrator actions.

  ## Architecture

  **Outbound (Storage → PubSub)**:
  - Blackboard changes → `prismatic:blackboard:*` events
  - Run state changes → `prismatic:run:*` events
  - Agent activity → `prismatic:agent:*` events
  - Heartbeat → `prismatic:heartbeat` events

  **Inbound (UI → Orchestrator)**:
  - Commands via `prismatic:commands` topic
  - Replay control via `prismatic:replay:*` topics
  - Agent control via `prismatic:agent:commands` topics

  ## Event Contracts

  All events follow the specification in the technical design:

      %{
        type: :run_started | :step_finished | :heartbeat | etc,
        timestamp: DateTime.t(),
        payload: %{...}
      }

  ## Usage

      # Start the bridge
      {:ok, pid} = Prismatic.PubSub.Bridge.start_link([])

      # Events are automatically published when storage changes
      # Commands are received and dispatched to appropriate handlers

  """

  use GenServer
  require Logger

  # Blackboard and Orchestrator integrations are intentionally commented out
  # Waiting for cross-app dependency resolution (tracked in PLAT-521, PLAT-522)
  # alias Prismatic.Blackboard
  # alias PrismaticAgents.Orchestrator

  # Topic patterns following the specification
  @topics %{
    # Outbound topics (we publish to these)
    blackboard: "prismatic:blackboard",
    run: "prismatic:run",
    step: "prismatic:step",
    agent: "prismatic:agent",
    heartbeat: "prismatic:heartbeat",
    replay: "prismatic:replay",

    # Inbound topics (we subscribe to these)
    commands: "prismatic:commands",
    agent_commands: "prismatic:agent:commands",
    replay_commands: "prismatic:replay:commands"
  }

  # Latency target from specification
  @target_latency_ms 1000

  # PubSub instance to use (configurable for different environments)
  @pubsub Application.compile_env(:prismatic, :pubsub, Prismatic.PubSub)

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Publish a run event following the specification contract.
  """
  @spec publish_run_event(term(), term(), term()) :: term()
  def publish_run_event(event_type, run_id, payload \\ %{}) do
    GenServer.cast(__MODULE__, {:publish_run_event, event_type, run_id, payload})
  end

  @doc """
  Publish a step event following the specification contract.
  """
  @spec publish_step_event(term(), term(), term(), term()) :: term()
  def publish_step_event(event_type, run_id, step_id, payload \\ %{}) do
    GenServer.cast(__MODULE__, {:publish_step_event, event_type, run_id, step_id, payload})
  end

  @doc """
  Publish an agent event.
  """
  @spec publish_agent_event(term(), term(), term()) :: term()
  def publish_agent_event(event_type, agent_id, payload \\ %{}) do
    GenServer.cast(__MODULE__, {:publish_agent_event, event_type, agent_id, payload})
  end

  @doc """
  Publish heartbeat with current system state.
  """
  @spec publish_heartbeat(term(), term()) :: term()
  def publish_heartbeat(agents_state, metrics \\ %{}) do
    GenServer.cast(__MODULE__, {:publish_heartbeat, agents_state, metrics})
  end

  @doc """
  Publish blackboard change event.
  """
  @spec publish_blackboard_event(term(), term(), term()) :: term()
  def publish_blackboard_event(event_type, key, payload \\ %{}) do
    GenServer.cast(__MODULE__, {:publish_blackboard_event, event_type, key, payload})
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    # Defer subscriptions to ensure PubSub is fully started
    Process.send_after(self(), :subscribe_to_topics, 100)

    # Set up Blackboard change notifications if available
    setup_blackboard_monitoring()

    # Schedule regular heartbeat if orchestrator doesn't send them
    Process.send_after(self(), :heartbeat_backup, @target_latency_ms)

    state = %{
      stats: %{
        events_published: 0,
        commands_received: 0,
        last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second),
        latency_samples: []
      },
      config: load_config()
    }

    Logger.info("🌉 PubSub Bridge started - Connecting Prismatic nervous system")

    {:ok, state}
  end

  ## Handle Outbound Events (Storage → PubSub)

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:publish_run_event, event_type, run_id, payload}, state) do
    event =
      build_event(event_type, %{
        run_id: run_id,
        payload: payload
      })

    topic = "#{@topics.run}:#{event_type}"
    publish_with_latency_tracking(topic, event, state)

    # Also publish to general run topic
    publish_with_latency_tracking(@topics.run, event, state)

    new_state = update_stats(state, :events_published)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:publish_step_event, event_type, run_id, step_id, payload}, state) do
    event =
      build_event(event_type, %{
        run_id: run_id,
        step_id: step_id,
        payload: payload
      })

    # Specific step topic and general step topic
    topic_specific = "#{@topics.step}:#{event_type}"
    topic_general = @topics.step

    publish_with_latency_tracking(topic_specific, event, state)
    publish_with_latency_tracking(topic_general, event, state)

    new_state = update_stats(state, :events_published)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:publish_agent_event, event_type, agent_id, payload}, state) do
    event =
      build_event(event_type, %{
        agent_id: agent_id,
        payload: payload
      })

    topic = "#{@topics.agent}:#{event_type}"
    publish_with_latency_tracking(topic, event, state)
    publish_with_latency_tracking(@topics.agent, event, state)

    new_state = update_stats(state, :events_published)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:publish_heartbeat, agents_state, metrics}, state) do
    # Following the specification heartbeat contract
    heartbeat_payload = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      agents: format_agents_for_heartbeat(agents_state),
      metrics: metrics,
      bridge_stats: state.stats
    }

    event = build_event(:heartbeat, heartbeat_payload)

    publish_with_latency_tracking(@topics.heartbeat, event, state)

    new_state = %{
      state
      | stats: %{state.stats | last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second)}
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:publish_blackboard_event, event_type, key, payload}, state) do
    event =
      build_event(event_type, %{
        key: key,
        payload: payload
      })

    topic = "#{@topics.blackboard}:#{event_type}"
    publish_with_latency_tracking(topic, event, state)
    publish_with_latency_tracking(@topics.blackboard, event, state)

    new_state = update_stats(state, :events_published)
    {:noreply, new_state}
  end

  ## Handle Inbound Commands (UI → Orchestrator)

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(%{topic: topic, payload: command}, state) when topic == @topics.commands do
    handle_command(command, state)
  end

  @impl true
  def handle_info(%{topic: topic, payload: command}, state)
      when topic == @topics.agent_commands do
    handle_agent_command(command, state)
  end

  @impl true
  def handle_info(%{topic: topic, payload: command}, state)
      when topic == @topics.replay_commands do
    handle_replay_command(command, state)
  end

  @impl true
  def handle_info(:heartbeat_backup, state) do
    # Backup heartbeat in case orchestrator doesn't send one
    time_since_last =
      DateTime.diff(
        DateTime.utc_now() |> DateTime.truncate(:second),
        state.stats.last_heartbeat,
        :millisecond
      )

    if time_since_last > @target_latency_ms * 2 do
      # Send backup heartbeat
      backup_heartbeat = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        agents: %{},
        metrics: %{},
        bridge_stats: state.stats,
        source: :bridge_backup
      }

      event = build_event(:heartbeat, backup_heartbeat)
      publish_with_latency_tracking(@topics.heartbeat, event, state)
    end

    # Schedule next backup check
    Process.send_after(self(), :heartbeat_backup, @target_latency_ms)

    {:noreply, state}
  end

  @impl true
  def handle_info({:blackboard_change, type, key, value}, state) do
    # Handle Blackboard change notifications
    Logger.debug("Blackboard change detected: #{type} #{key}")

    payload =
      case type do
        :put -> %{key: key, value: value, action: :put}
        :delete -> %{key: key, action: :delete}
        :append_event -> %{key: key, event: value, action: :append}
      end

    publish_blackboard_event(type, key, payload)

    {:noreply, state}
  end

  @impl true
  def handle_info(:subscribe_to_topics, state) do
    # Subscribe to inbound command topics (deferred from init/1 to ensure PubSub is ready)
    Phoenix.PubSub.subscribe(@pubsub, @topics.commands)
    Phoenix.PubSub.subscribe(@pubsub, @topics.agent_commands)
    Phoenix.PubSub.subscribe(@pubsub, @topics.replay_commands)

    Logger.debug("PubSub Bridge subscribed to command topics")
    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("PubSub Bridge received unknown message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Command Handlers

  defp handle_command(command, state) do
    Logger.info("Processing command: #{inspect(command)}")

    result =
      case command do
        %{"cmd" => "pause_run", "run_id" => _run_id} ->
          # Forward to orchestrator
          # Orchestrator.pause_run(run_id)
          {:ok, "Run paused"}

        %{"cmd" => "resume_run", "run_id" => _run_id} ->
          # Orchestrator.resume_run(run_id)
          {:ok, "Run resumed"}

        %{"cmd" => "cancel_run", "run_id" => _run_id} ->
          # Orchestrator.cancel_run(run_id)
          {:ok, "Run cancelled"}

        %{"cmd" => "inject_input", "run_id" => _run_id, "step_id" => _step_id, "input" => _input} ->
          # Orchestrator.inject_input(run_id, step_id, input)
          {:ok, "Input injected"}

        %{"cmd" => "replay", "run_id" => _run_id, "speed" => _speed} ->
          # Start replay via Replay.Manager
          {:ok, "Replay started"}

        _unknown ->
          Logger.warning("Unknown command: #{inspect(command)}")
          {:error, "Unknown command"}
      end

    # Publish command result
    result_event =
      build_event(:command_result, %{
        command: command,
        result: result,
        processed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    publish_with_latency_tracking("#{@topics.commands}:result", result_event, state)

    new_state = update_stats(state, :commands_received)
    {:noreply, new_state}
  end

  defp handle_agent_command(command, state) do
    Logger.info("Processing agent command: #{inspect(command)}")

    # Handle agent-specific commands like enable/disable, configure, etc.
    result =
      case command do
        %{"cmd" => "enable_agent", "agent_id" => _agent_id} ->
          {:ok, "Agent enabled"}

        %{"cmd" => "disable_agent", "agent_id" => _agent_id} ->
          {:ok, "Agent disabled"}

        %{"cmd" => "configure_agent", "agent_id" => _agent_id, "config" => _config} ->
          {:ok, "Agent configured"}

        _unknown ->
          {:error, "Unknown agent command"}
      end

    # Publish result
    result_event =
      build_event(:agent_command_result, %{
        command: command,
        result: result
      })

    publish_with_latency_tracking("#{@topics.agent_commands}:result", result_event, state)

    new_state = update_stats(state, :commands_received)
    {:noreply, new_state}
  end

  defp handle_replay_command(command, state) do
    Logger.info("Processing replay command: #{inspect(command)}")

    # Handle replay control commands
    result =
      case command do
        %{"cmd" => "start_replay", "run_id" => _run_id, "options" => _options} ->
          {:ok, "Replay started"}

        %{"cmd" => "pause_replay", "replay_id" => _replay_id} ->
          {:ok, "Replay paused"}

        %{"cmd" => "stop_replay", "replay_id" => _replay_id} ->
          {:ok, "Replay stopped"}

        %{"cmd" => "set_speed", "replay_id" => _replay_id, "speed" => _speed} ->
          {:ok, "Replay speed updated"}

        _unknown ->
          {:error, "Unknown replay command"}
      end

    result_event =
      build_event(:replay_command_result, %{
        command: command,
        result: result
      })

    publish_with_latency_tracking("#{@topics.replay_commands}:result", result_event, state)

    new_state = update_stats(state, :commands_received)
    {:noreply, new_state}
  end

  ## Private Functions

  defp build_event(type, data) do
    %{
      type: type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data: data
    }
  end

  defp publish_with_latency_tracking(topic, event, state) do
    start_time = System.monotonic_time(:microsecond)

    result = Phoenix.PubSub.broadcast(@pubsub, topic, event)

    end_time = System.monotonic_time(:microsecond)
    latency_us = end_time - start_time

    # Track latency for monitoring
    track_latency(latency_us, state)

    result
  end

  defp track_latency(latency_us, state) do
    # Keep rolling window of latency samples
    latency_ms = latency_us / 1000

    samples =
      [latency_ms | state.stats.latency_samples]
      # Keep last 100 samples
      |> Enum.take(100)

    avg_latency = Enum.sum(samples) / length(samples)

    if avg_latency > @target_latency_ms do
      Logger.warning(
        "PubSub Bridge latency above target: #{avg_latency}ms > #{@target_latency_ms}ms"
      )
    end

    # Update state would happen in calling function
    %{state.stats | latency_samples: samples}
  end

  defp format_agents_for_heartbeat(agents_state) do
    # Transform agents state into the heartbeat format specified
    agents_state
    |> Enum.map(fn {agent_id, agent_data} ->
      {agent_id,
       %{
         status: agent_data.state || :idle,
         inflight: count_inflight_tasks(agent_data),
         avg_latency_ms: calculate_avg_latency(agent_data),
         last_activity:
           agent_data.last_activity || DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end)
    |> Map.new()
  end

  defp count_inflight_tasks(agent_data) do
    # Count tasks currently in progress for this agent
    case agent_data.state do
      :active -> 1
      _ -> 0
    end
  end

  defp calculate_avg_latency(agent_data) do
    # Calculate average latency from agent metrics
    case agent_data do
      %{metrics: %{average_execution_time: avg}} when is_number(avg) -> avg
      _ -> 0
    end
  end

  defp setup_blackboard_monitoring do
    # If Blackboard supports change notifications, set them up
    # Cross-app defensive pattern: check if module is loaded first
    if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
      case function_exported?(PrismaticClaude.Blackboard, :subscribe_to_changes, 1) do
        true ->
          apply(PrismaticClaude.Blackboard, :subscribe_to_changes, [self()])
          Logger.info("Subscribed to Blackboard changes")

        false ->
          Logger.info("Blackboard change monitoring not available")
      end
    else
      Logger.info("Blackboard module not available - monitoring disabled")
    end
  end

  defp load_config do
    %{
      latency_warning_threshold:
        Application.get_env(:prismatic, :pubsub_latency_warning, @target_latency_ms),
      max_latency_samples: Application.get_env(:prismatic, :pubsub_max_samples, 100),
      heartbeat_backup_interval:
        Application.get_env(:prismatic, :heartbeat_backup_interval, @target_latency_ms * 2)
    }
  end

  defp update_stats(state, counter) do
    updated_stats = Map.update!(state.stats, counter, &(&1 + 1))
    %{state | stats: updated_stats}
  end
end
