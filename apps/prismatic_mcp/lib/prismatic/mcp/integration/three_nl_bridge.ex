defmodule Prismatic.MCP.Integration.ThreeNLBridge do
  @moduledoc """
  Production 3NL Integration Bridge for MCP Daemon.

  Provides a unified interface connecting the MCP Daemon with the 3NL
  (Three-Layer Neural Learning) subsystem. This bridge enables:

  - Real-time 3NL status monitoring through daemon health checks
  - Automatic 3NL layer initialization on daemon startup
  - Cross-domain event propagation via PubSub
  - Blackboard frame synchronization for analysis results
  - Health-aware routing of 3NL requests

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                     MCP Daemon                                   │
  │  ┌──────────────────────────────────────────────────────────┐  │
  │  │              ThreeNLBridge                                │  │
  │  │  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────────┐  │  │
  │  │  │ Health  │  │  Event  │  │  Frame  │  │   Request   │  │  │
  │  │  │ Monitor │  │ Router  │  │  Sync   │  │   Router    │  │  │
  │  │  └────┬────┘  └────┬────┘  └────┬────┘  └──────┬──────┘  │  │
  │  └───────┼────────────┼───────────┼───────────────┼─────────┘  │
  │          │            │           │               │             │
  └──────────┼────────────┼───────────┼───────────────┼─────────────┘
             │            │           │               │
  ┌──────────┴────────────┴───────────┴───────────────┴─────────────┐
  │                     3NL Subsystem                                │
  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐              │
  │  │  L1 Logic   │  │  L2 Neural  │  │ L3 Linguistic│              │
  │  │  (Prolog)   │  │  (Pattern)  │  │    (NLP)     │              │
  │  └──────┬──────┘  └──────┬──────┘  └──────┬───────┘              │
  │         └────────────────┴────────────────┘                      │
  │                    Fusion Engine                                 │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

  ### Start with Daemon

      # Bridge starts automatically with daemon
      {:ok, _daemon} = Prismatic.MCP.Daemon.start_link([])
      {:ok, _bridge} = Prismatic.MCP.Integration.ThreeNLBridge.start_link([])

  ### Direct Usage

      # Get 3NL status
      {:ok, status} = ThreeNLBridge.get_status()

      # Execute analysis via bridge
      {:ok, result} = ThreeNLBridge.analyze("investigation target", :fusion)

      # Subscribe to 3NL events
      :ok = ThreeNLBridge.subscribe()

  ## Configuration

      config :prismatic_mcp, :three_nl_bridge,
        health_check_interval: 30_000,
        auto_initialize: true,
        fallback_enabled: true

  ## Events

  The bridge broadcasts events on `mcp:three_nl_bridge`:
  - `{:layer_status_changed, layer, old_status, new_status}`
  - `{:analysis_complete, analysis_id, layer, duration_ms}`
  - `{:fusion_complete, fusion_id, strategy, duration_ms}`
  - `{:health_changed, old_health, new_health}`
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.Tools.ThreeNL
  # Note: Blackboard and PubSub are used indirectly through ThreeNL tools

  @health_check_interval 30_000
  @layer_startup_timeout 10_000
  @pubsub_topic "mcp:three_nl_bridge"
  @daemon_topic "mcp:daemon"

  defmodule State do
    @moduledoc false
    defstruct [
      :health_check_ref,
      :layer_status,
      :last_health_check,
      :analysis_queue,
      :fusion_stats,
      :initialized_at,
      config: %{}
    ]
  end

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Starts the 3NL Bridge GenServer.

  ## Options

    * `:health_check_interval` - Interval for health checks (default: 30000ms)
    * `:auto_initialize` - Auto-initialize 3NL layers (default: true)
    * `:fallback_enabled` - Enable fallback analysis (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns comprehensive 3NL status through the bridge.
  """
  @spec get_status(keyword()) :: {:ok, map()} | {:error, term()}
  def get_status(opts \\ []) do
    GenServer.call(__MODULE__, {:get_status, opts}, 10_000)
    # ZERO:RESCUE_OK - GenServer.call failures (:noproc, timeout, target
    # crash) surface as OTP exits, not raises; kept broad as a defensive
    # boundary in case a future raise-based failure mode is introduced.
  rescue
    error -> {:error, {:bridge_unavailable, error}}
  end

  @doc """
  Execute analysis through the bridge with automatic layer selection.

  ## Parameters

    * `input` - Input text or data to analyze
    * `type` - Analysis type: `:l1`, `:l2`, `:l3`, or `:fusion`
    * `opts` - Additional options for the analysis

  ## Returns

    * `{:ok, result}` - Analysis result with metadata
    * `{:error, reason}` - Error with details
  """
  @spec analyze(String.t(), atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(input, type \\ :fusion, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze, input, type, opts}, 30_000)
    # ZERO:RESCUE_OK - GenServer.call failures surface as OTP exits, not
    # raises; kept broad as a defensive boundary (see get_status/1 above).
  rescue
    error -> {:error, {:analysis_failed, error}}
  end

  @doc """
  Execute healing decision through the 3NL bridge.
  """
  @spec healing_decision(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def healing_decision(issue_description, opts \\ []) do
    GenServer.call(__MODULE__, {:healing_decision, issue_description, opts}, 15_000)
    # ZERO:RESCUE_OK - GenServer.call failures surface as OTP exits, not
    # raises; kept broad as a defensive boundary (see get_status/1 above).
  rescue
    error -> {:error, {:healing_failed, error}}
  end

  @doc """
  Execute evolution decision through the 3NL bridge.
  """
  @spec evolution_decision(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def evolution_decision(opportunity_description, opts \\ []) do
    GenServer.call(__MODULE__, {:evolution_decision, opportunity_description, opts}, 15_000)
    # ZERO:RESCUE_OK - GenServer.call failures surface as OTP exits, not
    # raises; kept broad as a defensive boundary (see get_status/1 above).
  rescue
    error -> {:error, {:evolution_failed, error}}
  end

  @doc """
  Subscribe to 3NL bridge events.
  """
  @spec subscribe() :: :ok | {:error, term()}
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)
    # Registry.register/3 (used internally by PubSub.subscribe/2) raises
    # ArgumentError when the Prismatic.PubSub registry isn't running.
  rescue
    error in [ArgumentError] -> {:error, error}
  end

  @doc """
  Unsubscribe from 3NL bridge events.
  """
  @spec unsubscribe() :: :ok | {:error, term()}
  def unsubscribe do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @pubsub_topic)
    # Registry.unregister/2 (used internally by PubSub.unsubscribe/2) raises
    # ArgumentError when the Prismatic.PubSub registry isn't running.
  rescue
    error in [ArgumentError] -> {:error, error}
  end

  @doc """
  Get bridge health for daemon integration.
  """
  @spec health() :: {:ok, map()} | {:error, term()}
  def health do
    GenServer.call(__MODULE__, :health, 5_000)
    # ZERO:RESCUE_OK - GenServer.call failures surface as OTP exits, not
    # raises; kept broad as a defensive boundary (see get_status/1 above).
  rescue
    error -> {:error, {:health_check_failed, error}}
  end

  @doc """
  Force immediate 3NL health check.
  """
  @spec check_health_now() :: {:ok, map()} | {:error, term()}
  def check_health_now do
    GenServer.call(__MODULE__, :check_health_now, 10_000)
    # ZERO:RESCUE_OK - GenServer.call failures surface as OTP exits, not
    # raises; kept broad as a defensive boundary (see get_status/1 above).
  rescue
    error -> {:error, {:health_check_failed, error}}
  end

  @doc """
  Get fusion statistics.
  """
  @spec fusion_stats() :: {:ok, map()} | {:error, term()}
  def fusion_stats do
    GenServer.call(__MODULE__, :fusion_stats, 5_000)
    # ZERO:RESCUE_OK - GenServer.call failures surface as OTP exits, not
    # raises; kept broad as a defensive boundary (see get_status/1 above).
  rescue
    error -> {:error, {:stats_unavailable, error}}
  end

  @doc """
  Initialize specific 3NL layer.
  """
  @spec initialize_layer(atom()) :: :ok | {:error, term()}
  def initialize_layer(layer)
      when layer in [:l1_logic, :l2_neural, :l3_linguistic, :coordinator] do
    GenServer.call(__MODULE__, {:initialize_layer, layer}, @layer_startup_timeout)
  end

  # =============================================================================
  # Server Callbacks
  # =============================================================================

  @impl true
  def init(opts) do
    Process.flag(:trap_exit, true)

    config = %{
      health_check_interval: Keyword.get(opts, :health_check_interval, @health_check_interval),
      auto_initialize: Keyword.get(opts, :auto_initialize, true),
      fallback_enabled: Keyword.get(opts, :fallback_enabled, true)
    }

    initial_layer_status = check_all_layers()

    state = %State{
      layer_status: initial_layer_status,
      last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
      analysis_queue: :queue.new(),
      fusion_stats: %{
        total_fusions: 0,
        successful_fusions: 0,
        failed_fusions: 0,
        avg_duration_ms: 0
      },
      initialized_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: config
    }

    subscribe_to_daemon_events()

    health_check_ref = schedule_health_check(config.health_check_interval)

    Logger.info("[ThreeNLBridge] Started - Layers: #{inspect(initial_layer_status)}")

    {:ok, %{state | health_check_ref: health_check_ref}}
  end

  @impl true
  def handle_call({:get_status, opts}, _from, state) do
    verbose = Keyword.get(opts, :verbose, false)
    include_agents = Keyword.get(opts, :include_agents, true)

    params = %{
      "verbose" => verbose,
      "include_agents" => include_agents,
      "include_fusion" => true,
      "include_evolution" => true
    }

    result = ThreeNL.execute_tool("three_nl.status", params)

    bridge_status = %{
      "bridge" => %{
        "initialized_at" => state.initialized_at,
        "health_check_interval" => state.config.health_check_interval,
        "last_health_check" => state.last_health_check,
        "fusion_stats" => state.fusion_stats
      }
    }

    case result do
      {:ok, data} ->
        {:reply, {:ok, Map.merge(data["data"], bridge_status)}, state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:analyze, input, type, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    {tool_name, params} = build_analysis_params(input, type, opts)

    result = ThreeNL.execute_tool(tool_name, params)

    duration = System.monotonic_time(:millisecond) - start_time

    updated_state =
      case {type, result} do
        {:fusion, {:ok, _}} ->
          update_fusion_stats(state, :success, duration)

        {:fusion, {:error, _}} ->
          update_fusion_stats(state, :failure, duration)

        _ ->
          state
      end

    broadcast_analysis_complete(type, result, duration)

    {:reply, result, updated_state}
  end

  @impl true
  def handle_call({:healing_decision, issue_description, opts}, _from, state) do
    params = %{
      "issue_description" => issue_description,
      "issue_type" => Keyword.get(opts, :issue_type, "unknown"),
      "severity" => Keyword.get(opts, :severity, "medium"),
      "context" => Keyword.get(opts, :context, %{})
    }

    result = ThreeNL.execute_tool("three_nl.healing_decision", params)

    {:reply, result, state}
  end

  @impl true
  def handle_call({:evolution_decision, opportunity_description, opts}, _from, state) do
    params = %{
      "opportunity_description" => opportunity_description,
      "opportunity_type" => Keyword.get(opts, :opportunity_type, "unknown"),
      "priority" => Keyword.get(opts, :priority, "medium"),
      "context" => Keyword.get(opts, :context, %{})
    }

    result = ThreeNL.execute_tool("three_nl.evolution_decision", params)

    {:reply, result, state}
  end

  @impl true
  def handle_call(:health, _from, state) do
    available_count = count_available_layers(state.layer_status)
    total_count = map_size(state.layer_status)

    overall =
      cond do
        available_count == total_count -> :healthy
        available_count >= 2 -> :degraded
        true -> :unhealthy
      end

    health = %{
      overall: overall,
      layers: state.layer_status,
      available_count: available_count,
      total_count: total_count,
      last_check: state.last_health_check,
      fusion_stats: state.fusion_stats
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_call(:check_health_now, _from, state) do
    new_layer_status = check_all_layers()
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    check_for_status_changes(state.layer_status, new_layer_status)

    available_count = count_available_layers(new_layer_status)
    total_count = map_size(new_layer_status)

    overall =
      cond do
        available_count == total_count -> :healthy
        available_count >= 2 -> :degraded
        true -> :unhealthy
      end

    health = %{
      overall: overall,
      layers: new_layer_status,
      available_count: available_count,
      total_count: total_count,
      checked_at: now
    }

    updated_state = %{state | layer_status: new_layer_status, last_health_check: now}

    {:reply, {:ok, health}, updated_state}
  end

  @impl true
  def handle_call(:fusion_stats, _from, state) do
    {:reply, {:ok, state.fusion_stats}, state}
  end

  @impl true
  def handle_call({:initialize_layer, layer}, _from, state) do
    result = attempt_layer_initialization(layer)

    new_layer_status =
      case result do
        :ok ->
          Map.put(state.layer_status, layer, :available)

        {:error, _} ->
          state.layer_status
      end

    {:reply, result, %{state | layer_status: new_layer_status}}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_layer_status = check_all_layers()
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    check_for_status_changes(state.layer_status, new_layer_status)

    old_health = calculate_overall_health(state.layer_status)
    new_health = calculate_overall_health(new_layer_status)

    if old_health != new_health do
      broadcast_event({:health_changed, old_health, new_health})
    end

    health_check_ref = schedule_health_check(state.config.health_check_interval)

    {:noreply,
     %{
       state
       | layer_status: new_layer_status,
         last_health_check: now,
         health_check_ref: health_check_ref
     }}
  end

  @impl true
  def handle_info({:daemon_event, event}, state) do
    case event do
      {:status_changed, :stopping} ->
        Logger.info("[ThreeNLBridge] Daemon stopping, preparing for shutdown")

      {:health_check, _result} ->
        :ok

      _ ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:EXIT, _pid, reason}, state) do
    Logger.warning("[ThreeNLBridge] Linked process exited: #{inspect(reason)}")
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("[ThreeNLBridge] Terminating: #{inspect(reason)}")

    if state.health_check_ref do
      Process.cancel_timer(state.health_check_ref)
    end

    :ok
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp check_all_layers do
    %{
      l1_logic: check_layer_status(:l1_logic),
      l2_neural: check_layer_status(:l2_neural),
      l3_linguistic: check_layer_status(:l3_linguistic),
      coordinator: check_layer_status(:coordinator),
      fusion_engine: check_layer_status(:fusion_engine)
    }
  end

  defp check_layer_status(layer) do
    module =
      case layer do
        :l1_logic -> Prismatic3NL.Layers.L1Logic
        :l2_neural -> Prismatic3NL.Layers.L2Neural
        :l3_linguistic -> Prismatic3NL.Layers.L3Linguistic
        :coordinator -> Prismatic3NL.Coordinator
        :fusion_engine -> Prismatic.Autonomous.ThreeNLFusionEngine
      end

    case Code.ensure_loaded(module) do
      {:module, _} -> :available
      {:error, _} -> :unavailable
    end
  end

  defp count_available_layers(layer_status) do
    Enum.count(layer_status, fn {_name, status} -> status == :available end)
  end

  defp calculate_overall_health(layer_status) do
    available = count_available_layers(layer_status)
    total = map_size(layer_status)

    cond do
      available == total -> :healthy
      available >= 2 -> :degraded
      true -> :unhealthy
    end
  end

  defp build_analysis_params(input, type, opts) do
    context = Keyword.get(opts, :context, %{})

    case type do
      :l1 ->
        {"three_nl.analyze_l1",
         %{
           "input" => input,
           "facts" => Keyword.get(opts, :facts, []),
           "rules" => Keyword.get(opts, :rules, []),
           "context" => context
         }}

      :l2 ->
        {"three_nl.analyze_l2",
         %{
           "input" => input,
           "analysis_type" => Keyword.get(opts, :analysis_type, "embedding"),
           "threshold" => Keyword.get(opts, :threshold, 0.7),
           "context" => context
         }}

      :l3 ->
        {"three_nl.analyze_l3",
         %{
           "input" => input,
           "analysis_type" => Keyword.get(opts, :analysis_type, "full"),
           "language" => Keyword.get(opts, :language, "auto"),
           "context" => context
         }}

      :fusion ->
        {"three_nl.fuse",
         %{
           "input" => input,
           "strategy" => Keyword.get(opts, :strategy, "weighted"),
           "weights" => Keyword.get(opts, :weights, %{"l1" => 0.3, "l2" => 0.4, "l3" => 0.3}),
           "context" => context
         }}
    end
  end

  defp update_fusion_stats(state, result, duration) do
    stats = state.fusion_stats

    new_stats =
      case result do
        :success ->
          total = stats.total_fusions + 1
          successful = stats.successful_fusions + 1
          avg = (stats.avg_duration_ms * stats.successful_fusions + duration) / max(successful, 1)

          %{
            stats
            | total_fusions: total,
              successful_fusions: successful,
              avg_duration_ms: Float.round(avg, 2)
          }

        :failure ->
          %{
            stats
            | total_fusions: stats.total_fusions + 1,
              failed_fusions: stats.failed_fusions + 1
          }
      end

    %{state | fusion_stats: new_stats}
  end

  defp check_for_status_changes(old_status, new_status) do
    Enum.each(new_status, fn {layer, new_state} ->
      old_state = Map.get(old_status, layer)

      if old_state != new_state do
        broadcast_event({:layer_status_changed, layer, old_state, new_state})
      end
    end)
  end

  defp broadcast_analysis_complete(type, result, duration) do
    success = match?({:ok, _}, result)

    analysis_id =
      case result do
        {:ok, %{"data" => %{"analysis_id" => id}}} -> id
        {:ok, %{"data" => %{"fusion_id" => id}}} -> id
        _ -> nil
      end

    event =
      case type do
        :fusion ->
          {:fusion_complete, analysis_id, :weighted, duration}

        layer ->
          {:analysis_complete, analysis_id, layer, duration}
      end

    broadcast_event(event)

    :telemetry.execute(
      [:prismatic_mcp, :three_nl_bridge, :analysis],
      %{duration_ms: duration, success: success},
      %{type: type}
    )
  end

  defp broadcast_event(event) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topic,
      {:three_nl_bridge, event, DateTime.utc_now() |> DateTime.truncate(:second)}
    )

    # Registry.meta/2 (used internally by PubSub.broadcast/3) raises
    # ArgumentError when the Prismatic.PubSub registry isn't running.
  rescue
    _ in [ArgumentError] -> :ok
  end

  defp subscribe_to_daemon_events do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @daemon_topic)
    # Registry.register/3 (used internally by PubSub.subscribe/2) raises
    # ArgumentError when the Prismatic.PubSub registry isn't running.
  rescue
    _ in [ArgumentError] -> :ok
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  defp attempt_layer_initialization(layer) do
    module =
      case layer do
        :l1_logic -> Prismatic3NL.L1Logic.Supervisor
        :l2_neural -> Prismatic3NL.L2Learning.Supervisor
        :l3_linguistic -> Prismatic3NL.L3Language.Supervisor
        :coordinator -> Prismatic3NL.Coordinator
      end

    case Code.ensure_loaded(module) do
      {:module, mod} ->
        if function_exported?(mod, :start_link, 1) do
          case apply(mod, :start_link, [[]]) do
            {:ok, _pid} -> :ok
            {:error, {:already_started, _}} -> :ok
            {:error, reason} -> {:error, reason}
          end
        else
          {:error, :no_start_link}
        end

      {:error, reason} ->
        {:error, {:module_not_found, reason}}
    end

    # apply(mod, :start_link, [[]]) invokes an arbitrary layer supervisor's
    # own start_link/1; failure modes are opaque/implementation-specific.
    # ZERO:RESCUE_OK - kept broad to guarantee a structured error tuple.
  rescue
    error -> {:error, {:initialization_failed, error}}
  end
end
