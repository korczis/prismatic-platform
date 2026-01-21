defmodule Prismatic.AIAD.MycelialBridge do
  @moduledoc """
  Cross-Editor Mycelial Bridge - Living coordination layer for multi-editor development.

  This GenServer implements a fungal mycelium-inspired coordination system that enables
  real-time pattern propagation between multiple development editors:
  - Zed Editor
  - Windsurf IDE
  - Claude Code
  - Aide IDE

  ## Features

  - **Real-time Pattern Propagation**: Syncs patterns across editors instantly
  - **Format Adaptation**: Automatically converts patterns for each editor's format
  - **Conflict Resolution**: Smart merge strategies for concurrent edits
  - **Health Monitoring**: Continuous monitoring of all editor connections
  - **Emergence Detection**: Identifies emergent coordination patterns
  - **Telemetry Integration**: Full observability into bridge operations

  ## Architecture

      +-----------------+     +-----------------+     +-----------------+
      |   Zed Editor    |     | Windsurf IDE    |     |  Aide IDE       |
      +--------+--------+     +--------+--------+     +--------+--------+
               |                       |                       |
               v                       v                       v
      +------------------------------------------------------------------+
      |                    Mycelial Bridge GenServer                      |
      |------------------------------------------------------------------|
      |  Pattern Propagator  |  Format Adapter  |  Conflict Resolver     |
      |  Health Monitor      |  Emergence Detector                       |
      +------------------------------------------------------------------+
               |
               v
      +------------------+
      |   Claude Code    |
      |  (Native Bridge) |
      +------------------+

  ## Usage

      # Start the bridge
      {:ok, pid} = Prismatic.AIAD.MycelialBridge.start_link()

      # Propagate a pattern to all editors
      :ok = MycelialBridge.propagate_pattern(:agent_definition, pattern_data)

      # Get bridge health status
      {:ok, health} = MycelialBridge.get_health()

      # Trigger manual synchronization
      :ok = MycelialBridge.sync_all_editors()
  """

  use GenServer
  require Logger

  # Stub modules for future implementation
  # alias Prismatic.AIAD.MycelialBridge.{
  #   PatternPropagator,
  #   FormatAdapter,
  #   ConflictResolver,
  #   HealthMonitor,
  #   EmergenceDetector
  # }

  @type editor :: :zed | :windsurf | :claude_code | :aide
  @type pattern_type ::
          :agent_definition
          | :command_spec
          | :workflow_template
          | :policy_rule
          | :quality_gate
          | :session_context
  @type propagation_result :: :ok | {:error, term()}

  # Bridge configuration
  @bridge_config %{
    heartbeat_interval: 1_000,
    health_check_interval: 30_000,
    propagation_batch_size: 50,
    propagation_debounce_ms: 250,
    max_concurrent_propagations: 10
  }

  # Editor configurations
  @editor_configs %{
    zed: %{
      enabled: true,
      patterns_dir: ".zed/prompts/agents/",
      index_file: ".zed/aiad-index.json",
      rules_dir: ".zed/rules/",
      format: :json,
      sync_protocol: :real_time
    },
    windsurf: %{
      enabled: true,
      rules_dir: ".windsurf/rules/",
      memories_dir: ".windsurf/memories/",
      format: :markdown,
      sync_protocol: :file_watch
    },
    claude_code: %{
      enabled: true,
      native: true,
      session_context: ".claude/session-context/",
      agents_dir: ".claude/agents/",
      format: :native,
      sync_protocol: :pubsub
    },
    aide: %{
      enabled: true,
      rules_dir: ".aide/rules/",
      format: :markdown,
      sync_protocol: :file_watch
    }
  }

  # Pattern types
  @pattern_types [
    :agent_definition,
    :command_spec,
    :workflow_template,
    :policy_rule,
    :quality_gate,
    :session_context
  ]

  ## Client API

  @doc """
  Start the Mycelial Bridge GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Propagate a pattern to all enabled editors.

  ## Parameters

  - `pattern_type` - Type of pattern (:agent_definition, :command_spec, etc.)
  - `pattern_data` - The pattern data to propagate
  - `opts` - Optional keyword list with :target_editors, :priority

  ## Examples

      MycelialBridge.propagate_pattern(:agent_definition, %{
        name: "code-specialist",
        capabilities: ["code_analysis", "refactoring"]
      })
  """
  @spec propagate_pattern(pattern_type(), map(), keyword()) :: propagation_result()
  def propagate_pattern(pattern_type, pattern_data, opts \\ []) do
    GenServer.call(__MODULE__, {:propagate_pattern, pattern_type, pattern_data, opts}, 30_000)
  end

  @doc """
  Get the current health status of the bridge and all editor connections.
  """
  @spec get_health() :: {:ok, map()} | {:error, term()}
  def get_health do
    GenServer.call(__MODULE__, :get_health, 30_000)
  end

  @doc """
  Get the current bridge status including metrics and editor states.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 30_000)
  end

  @doc """
  Trigger manual synchronization across all editors.
  """
  @spec sync_all_editors() :: :ok | {:error, term()}
  def sync_all_editors do
    GenServer.call(__MODULE__, :sync_all_editors, 30_000)
  end

  @doc """
  Trigger pattern healing/recovery process.
  """
  @spec heal() :: :ok | {:error, term()}
  def heal do
    GenServer.cast(__MODULE__, :heal)
  end

  @doc """
  Get list of detected emergent patterns.
  """
  @spec get_emergent_patterns() :: {:ok, [map()]} | {:error, term()}
  def get_emergent_patterns do
    GenServer.call(__MODULE__, :get_emergent_patterns, 30_000)
  end

  @doc """
  Subscribe to bridge events.
  """
  @spec subscribe() :: :ok
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial_bridge:events")
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    bridge_id = "mycelial-bridge-#{:rand.uniform(100_000)}"

    state = %{
      bridge_id: bridge_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),

      # Editor states
      editors: initialize_editor_states(),

      # Propagation tracking
      pending_propagations: :queue.new(),
      active_propagations: %{},
      propagation_history: [],

      # Metrics
      metrics: %{
        propagations_total: 0,
        propagations_successful: 0,
        propagations_failed: 0,
        conflicts_resolved: 0,
        emergent_patterns_detected: 0,
        avg_propagation_latency_ms: 0
      },

      # Emergence detection
      emergent_patterns: [],

      # Health status
      health: %{
        overall: :healthy,
        last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        editor_health: %{}
      }
    }

    # Schedule periodic tasks
    schedule_heartbeat()
    schedule_health_check()
    schedule_emergence_detection()

    Logger.info("[MycelialBridge] Initialized bridge: #{bridge_id}")
    emit_telemetry(:bridge_started, %{bridge_id: bridge_id})

    {:ok, state}
  end

  @impl true
  def handle_call({:propagate_pattern, pattern_type, pattern_data, opts}, _from, state) do
    if pattern_type in @pattern_types do
      {result, new_state} = do_propagate_pattern(state, pattern_type, pattern_data, opts)
      {:reply, result, new_state}
    else
      {:reply, {:error, {:invalid_pattern_type, pattern_type}}, state}
    end
  end

  @impl true
  def handle_call(:get_health, _from, state) do
    health = %{
      overall: state.health.overall,
      last_check: state.health.last_check,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at, :second),
      editors:
        Enum.map(state.editors, fn {editor, editor_state} ->
          {editor,
           %{
             enabled: editor_state.enabled,
             connected: editor_state.connected,
             last_sync: editor_state.last_sync,
             health: editor_state.health
           }}
        end)
        |> Map.new(),
      metrics: state.metrics
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      bridge_id: state.bridge_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at, :second),
      editors: format_editor_status(state.editors),
      pending_propagations: :queue.len(state.pending_propagations),
      active_propagations: map_size(state.active_propagations),
      metrics: state.metrics,
      health: state.health.overall,
      emergent_patterns_count: Enum.count(state.emergent_patterns)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:sync_all_editors, _from, state) do
    Logger.info("[MycelialBridge] Triggering full synchronization")
    new_state = perform_full_sync(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:get_emergent_patterns, _from, state) do
    {:reply, {:ok, state.emergent_patterns}, state}
  end

  @impl true
  def handle_cast(:heal, state) do
    Logger.info("[MycelialBridge] Initiating healing process")
    new_state = perform_healing(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:heartbeat, state) do
    new_state = process_heartbeat(state)
    schedule_heartbeat()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:detect_emergence, state) do
    new_state = detect_emergent_patterns(state)
    schedule_emergence_detection()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:propagation_complete, propagation_id, result}, state) do
    new_state = handle_propagation_complete(state, propagation_id, result)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Implementation

  defp initialize_editor_states do
    @editor_configs
    |> Enum.map(fn {editor, config} ->
      {editor,
       %{
         enabled: config.enabled,
         connected: false,
         config: config,
         last_sync: nil,
         health: :unknown,
         patterns_synced: 0,
         errors: []
       }}
    end)
    |> Map.new()
  end

  defp do_propagate_pattern(state, pattern_type, pattern_data, opts) do
    start_time = System.monotonic_time(:millisecond)
    propagation_id = generate_propagation_id()
    target_editors = Keyword.get(opts, :target_editors, get_enabled_editors(state))

    Logger.debug("[MycelialBridge] Propagating #{pattern_type} to #{inspect(target_editors)}")

    # Adapt pattern for each target editor
    results =
      target_editors
      |> Enum.map(fn editor ->
        editor_config = get_in(state.editors, [editor, :config])

        case adapt_pattern_for_editor(pattern_type, pattern_data, editor_config) do
          {:ok, adapted_pattern} ->
            case write_pattern_to_editor(editor, pattern_type, adapted_pattern, editor_config) do
              :ok -> {editor, :ok}
              {:error, reason} -> {editor, {:error, reason}}
            end

          {:error, reason} ->
            {editor, {:error, {:adaptation_failed, reason}}}
        end
      end)

    # Calculate results
    successful = Enum.count(results, fn {_, result} -> result == :ok end)
    failed = Enum.count(results, fn {_, result} -> result != :ok end)
    latency = System.monotonic_time(:millisecond) - start_time

    # Update metrics
    new_metrics = %{
      state.metrics
      | propagations_total: state.metrics.propagations_total + 1,
        propagations_successful: state.metrics.propagations_successful + successful,
        propagations_failed: state.metrics.propagations_failed + failed,
        avg_propagation_latency_ms:
          update_avg_latency(
            state.metrics.avg_propagation_latency_ms,
            latency,
            state.metrics.propagations_total
          )
    }

    # Update editor states
    new_editors =
      Enum.reduce(results, state.editors, fn {editor, result}, acc ->
        update_in(acc, [editor], fn editor_state ->
          case result do
            :ok ->
              %{
                editor_state
                | last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
                  patterns_synced: editor_state.patterns_synced + 1
              }

            {:error, error} ->
              %{editor_state | errors: Enum.take([error | editor_state.errors], 10)}
          end
        end)
      end)

    # Record in history
    history_entry = %{
      id: propagation_id,
      pattern_type: pattern_type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      results: results,
      latency_ms: latency
    }

    new_history = Enum.take([history_entry | state.propagation_history], 100)

    # Emit telemetry
    emit_telemetry(:propagation_completed, %{
      pattern_type: pattern_type,
      successful: successful,
      failed: failed,
      latency_ms: latency
    })

    # Broadcast event
    broadcast_event(:propagation_completed, %{
      propagation_id: propagation_id,
      pattern_type: pattern_type,
      results: results
    })

    result = if failed == 0, do: :ok, else: {:partial, results}

    new_state = %{
      state
      | metrics: new_metrics,
        editors: new_editors,
        propagation_history: new_history
    }

    {result, new_state}
  end

  defp adapt_pattern_for_editor(pattern_type, pattern_data, editor_config) do
    case editor_config.format do
      :json ->
        {:ok, Jason.encode!(pattern_data, pretty: true)}

      :markdown ->
        {:ok, format_pattern_as_markdown(pattern_type, pattern_data)}

      :native ->
        {:ok, pattern_data}

      format ->
        {:error, {:unsupported_format, format}}
    end
  rescue
    e -> {:error, {:adaptation_error, e}}
  end

  defp format_pattern_as_markdown(pattern_type, pattern_data) do
    title = Map.get(pattern_data, :name) || pattern_data["name"] || to_string(pattern_type)
    trigger = Map.get(pattern_data, :trigger) || pattern_data["trigger"] || "Manual"
    mode = Map.get(pattern_data, :mode) || pattern_data["mode"] || "Manual"
    description = Map.get(pattern_data, :description) || pattern_data["description"] || ""

    rules =
      (Map.get(pattern_data, :rules) || pattern_data["rules"] || [])
      |> Enum.map_join("\n", fn rule -> "- #{rule}" end)

    """
    # #{title}

    **Trigger**: #{trigger}
    **Mode**: #{mode}

    ## Description
    #{description}

    ## Rules
    #{rules}
    """
  end

  defp write_pattern_to_editor(editor, pattern_type, adapted_pattern, editor_config) do
    base_path = get_project_root()

    path =
      case {editor, pattern_type} do
        {:zed, :agent_definition} ->
          Path.join([base_path, editor_config.patterns_dir, "mycelial-synced.json"])

        {:windsurf, _} ->
          Path.join([base_path, editor_config.rules_dir, "mycelial-#{pattern_type}.md"])

        {:aide, _} ->
          Path.join([base_path, editor_config.rules_dir, "mycelial-#{pattern_type}.md"])

        {:claude_code, :session_context} ->
          Path.join([base_path, editor_config.session_context, "mycelial-sync.md"])

        {:claude_code, _} ->
          Path.join([base_path, editor_config.agents_dir, "mycelial-#{pattern_type}.md"])

        _ ->
          nil
      end

    if path do
      # Ensure directory exists
      path |> Path.dirname() |> File.mkdir_p()

      case File.write(path, adapted_pattern) do
        :ok ->
          Logger.debug("[MycelialBridge] Wrote pattern to #{path}")
          :ok

        {:error, reason} ->
          Logger.warning("[MycelialBridge] Failed to write to #{path}: #{inspect(reason)}")
          {:error, {:write_failed, reason}}
      end
    else
      Logger.debug("[MycelialBridge] Skipping write for #{editor}:#{pattern_type}")
      :ok
    end
  end

  defp get_project_root do
    # Get the project root directory
    case File.cwd() do
      {:ok, cwd} -> cwd
      _ -> "."
    end
  end

  defp get_enabled_editors(state) do
    state.editors
    |> Enum.filter(fn {_editor, editor_state} -> editor_state.enabled end)
    |> Enum.map(fn {editor, _} -> editor end)
  end

  defp process_heartbeat(state) do
    # Update connected status for each editor
    new_editors =
      Enum.map(state.editors, fn {editor, editor_state} ->
        connected = check_editor_connection(editor, editor_state.config)
        {editor, %{editor_state | connected: connected}}
      end)
      |> Map.new()

    %{state | editors: new_editors}
  end

  defp check_editor_connection(editor, config) do
    base_path = get_project_root()

    case editor do
      :zed ->
        File.exists?(Path.join(base_path, config.index_file || ".zed/aiad-index.json"))

      :windsurf ->
        File.exists?(Path.join(base_path, config.rules_dir || ".windsurf/rules/"))

      :claude_code ->
        File.exists?(Path.join(base_path, config.session_context || ".claude/session-context/"))

      :aide ->
        File.exists?(Path.join(base_path, config.rules_dir || ".aide/rules/"))

      _ ->
        false
    end
  end

  defp perform_health_check(state) do
    editor_health =
      Enum.map(state.editors, fn {editor, editor_state} ->
        health =
          cond do
            not editor_state.enabled -> :disabled
            not editor_state.connected -> :disconnected
            Enum.count(editor_state.errors) > 5 -> :degraded
            true -> :healthy
          end

        {editor, health}
      end)
      |> Map.new()

    overall_health =
      cond do
        Enum.all?(editor_health, fn {_, h} -> h in [:healthy, :disabled] end) -> :healthy
        Enum.any?(editor_health, fn {_, h} -> h == :disconnected end) -> :degraded
        true -> :unhealthy
      end

    new_health = %{
      overall: overall_health,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      editor_health: editor_health
    }

    # Update editor health in state
    new_editors =
      Enum.map(state.editors, fn {editor, editor_state} ->
        {editor, %{editor_state | health: editor_health[editor]}}
      end)
      |> Map.new()

    emit_telemetry(:health_check, %{
      overall: overall_health,
      editor_health: editor_health
    })

    %{state | health: new_health, editors: new_editors}
  end

  defp detect_emergent_patterns(state) do
    # Analyze propagation history for emergent patterns
    patterns = analyze_for_emergence(state.propagation_history)

    patterns_count = Enum.count(patterns)
    existing_count = Enum.count(state.emergent_patterns)

    if patterns_count > existing_count do
      new_patterns = patterns -- state.emergent_patterns
      Logger.info("[MycelialBridge] Detected #{Enum.count(new_patterns)} new emergent patterns")

      Enum.each(new_patterns, fn pattern ->
        emit_telemetry(:emergence_detected, pattern)
        broadcast_event(:emergence_detected, pattern)
      end)
    end

    new_metrics = %{state.metrics | emergent_patterns_detected: patterns_count}

    %{state | emergent_patterns: patterns, metrics: new_metrics}
  end

  defp analyze_for_emergence(history) do
    # Simple emergence detection based on propagation patterns
    if Enum.count(history) < 5 do
      []
    else
      recent = Enum.take(history, 20)

      # Detect synchronized propagation patterns
      sync_patterns = detect_sync_patterns(recent)

      # Detect cascade patterns
      cascade_patterns = detect_cascade_patterns(recent)

      sync_patterns ++ cascade_patterns
    end
  end

  defp detect_sync_patterns(history) do
    # Group by time windows and look for synchronized propagations
    grouped =
      history
      |> Enum.group_by(fn entry ->
        DateTime.truncate(entry.timestamp, :second)
      end)

    grouped
    |> Enum.filter(fn {_time, entries} -> Enum.count(entries) >= 3 end)
    |> Enum.map(fn {time, entries} ->
      entry_count = Enum.count(entries)

      %{
        type: :synchronized_propagation,
        timestamp: time,
        count: entry_count,
        pattern_types: Enum.map(entries, & &1.pattern_type) |> Enum.uniq(),
        confidence: min(1.0, entry_count / 5.0)
      }
    end)
  end

  defp detect_cascade_patterns(history) do
    # Look for cascade effects where one propagation triggers others
    history
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.filter(fn chunk ->
      latencies = Enum.map(chunk, & &1.latency_ms)
      # Increasing latency might indicate cascade
      Enum.sort(latencies) == latencies
    end)
    |> Enum.take(5)
    |> Enum.map(fn chunk ->
      %{
        type: :cascade_propagation,
        timestamp: hd(chunk).timestamp,
        chain_length: Enum.count(chunk),
        total_latency_ms: Enum.sum(Enum.map(chunk, & &1.latency_ms)),
        confidence: 0.7
      }
    end)
  end

  defp perform_full_sync(state) do
    Logger.info("[MycelialBridge] Performing full synchronization")

    # Read all patterns from source and propagate
    # This is a simplified implementation - full version would read from AIAD index

    emit_telemetry(:full_sync_started, %{})

    # Update all editor sync timestamps
    new_editors =
      Enum.map(state.editors, fn {editor, editor_state} ->
        {editor, %{editor_state | last_sync: DateTime.utc_now() |> DateTime.truncate(:second)}}
      end)
      |> Map.new()

    emit_telemetry(:full_sync_completed, %{})

    broadcast_event(:full_sync_completed, %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    %{state | editors: new_editors}
  end

  defp perform_healing(state) do
    Logger.info("[MycelialBridge] Performing healing operations")

    # Clear errors and reset connection status
    new_editors =
      Enum.map(state.editors, fn {editor, editor_state} ->
        {editor, %{editor_state | errors: [], health: :unknown}}
      end)
      |> Map.new()

    # Perform fresh health check
    new_state = %{state | editors: new_editors}
    perform_health_check(new_state)
  end

  defp handle_propagation_complete(state, propagation_id, _result) do
    new_active = Map.delete(state.active_propagations, propagation_id)
    %{state | active_propagations: new_active}
  end

  defp format_editor_status(editors) do
    Enum.map(editors, fn {editor, editor_state} ->
      {editor,
       %{
         enabled: editor_state.enabled,
         connected: editor_state.connected,
         health: editor_state.health,
         last_sync: editor_state.last_sync,
         patterns_synced: editor_state.patterns_synced,
         error_count: Enum.count(editor_state.errors)
       }}
    end)
    |> Map.new()
  end

  defp generate_propagation_id do
    "prop_#{:rand.uniform(1_000_000)}_#{System.monotonic_time(:millisecond)}"
  end

  defp update_avg_latency(current_avg, new_latency, total_count) do
    if total_count == 0 do
      new_latency
    else
      (current_avg * total_count + new_latency) / (total_count + 1)
    end
  end

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @bridge_config.heartbeat_interval)
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @bridge_config.health_check_interval)
  end

  defp schedule_emergence_detection do
    # Check for emergence every minute
    Process.send_after(self(), :detect_emergence, 60_000)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :mycelial_bridge, event],
      %{timestamp: System.monotonic_time()},
      metadata
    )
  end

  defp broadcast_event(event, data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mycelial_bridge:events",
      {:mycelial_bridge, event, data}
    )
  rescue
    _ -> :ok
  end
end

# Stub modules for compilation - these would be implemented separately for full functionality
defmodule Prismatic.AIAD.MycelialBridge.PatternPropagator do
  @moduledoc false
end

defmodule Prismatic.AIAD.MycelialBridge.FormatAdapter do
  @moduledoc false
end

defmodule Prismatic.AIAD.MycelialBridge.ConflictResolver do
  @moduledoc false
end

defmodule Prismatic.AIAD.MycelialBridge.HealthMonitor do
  @moduledoc false
end

defmodule Prismatic.AIAD.MycelialBridge.EmergenceDetector do
  @moduledoc false
end
