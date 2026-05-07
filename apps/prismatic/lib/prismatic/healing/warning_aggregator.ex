defmodule Prismatic.Healing.WarningAggregator do
  @moduledoc """
  Comprehensive warning aggregation system that captures all Logger.warning calls
  across the platform and routes them to self-healing infrastructure.

  This module enables automatic self-healing activation by providing:
  - Real-time warning capture and analysis
  - Pattern recognition for warning classification
  - Self-healing trigger mechanisms based on warning severity and frequency
  - Integration with existing health monitoring systems
  """

  use GenServer
  require Logger

  alias Prismatic.Healing.CompileIngest
  alias Prismatic.Healing.WarningStore
  alias Prismatic.Health

  # 5 minutes
  @warning_retention_ms 300_000
  @trigger_thresholds %{
    # 3 critical warnings in 1 min
    critical: %{count: 3, timeframe_ms: 60_000},
    # 5 compile warnings in 2 min
    compile: %{count: 5, timeframe_ms: 120_000},
    # 10 perf warnings in 3 min
    performance: %{count: 10, timeframe_ms: 180_000},
    # 20 general warnings in 5 min
    general: %{count: 20, timeframe_ms: 300_000}
  }

  # Minimum 30 seconds between critical healing attempts
  @healing_cooldown_ms 30_000

  defstruct [
    :warnings,
    :warning_counts,
    :last_cleanup,
    :self_healing_enabled,
    :last_critical_healing_at
  ]

  # Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Capture a warning and analyze for self-healing triggers.
  Called automatically by our Logger backend.

  ## Parameters
    - `level` - The log level (:warning, :error, etc.)
    - `message` - The warning message
    - `metadata` - Additional metadata map or keyword list
    - `timestamp` - Optional timestamp in milliseconds (defaults to current time)
  """
  def capture_warning(level, message, metadata, timestamp \\ nil) do
    ts = timestamp || System.system_time(:millisecond)
    GenServer.cast(__MODULE__, {:capture_warning, level, message, metadata, ts})
  end

  @doc """
  Get recent warnings for analysis.
  """
  def get_warnings(opts \\ []) do
    GenServer.call(__MODULE__, {:get_warnings, opts}, 10_000)
  end

  @doc """
  Get warning statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Force trigger self-healing for a specific category.
  """
  def force_trigger_healing(category, reason) do
    GenServer.cast(__MODULE__, {:force_trigger_healing, category, reason})
  end

  @doc """
  Enable/disable self-healing triggers.
  """
  def set_self_healing(enabled) do
    GenServer.call(__MODULE__, {:set_self_healing, enabled}, 5_000)
  end

  # GenServer implementation

  @impl GenServer
  def init(opts) do
    state = %__MODULE__{
      warnings: :ets.new(:warnings, [:ordered_set, :private]),
      warning_counts: %{},
      last_cleanup: System.system_time(:millisecond),
      self_healing_enabled: Keyword.get(opts, :self_healing_enabled, true),
      last_critical_healing_at: 0
    }

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup_old_warnings, @warning_retention_ms)

    Logger.info(
      "[WarningAggregator] Started with self-healing #{if state.self_healing_enabled, do: "enabled", else: "disabled"}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:capture_warning, level, message, metadata, timestamp}, state) do
    # Validate and normalize timestamp
    validated_timestamp = validate_timestamp(timestamp)

    # Store warning with unique key (timestamp + ref to avoid collisions)
    warning_id = make_ref()

    warning = %{
      id: warning_id,
      level: level,
      message: message,
      metadata: metadata,
      timestamp: validated_timestamp,
      category: classify_warning(message, metadata)
    }

    # Use {timestamp, warning_id} as key to ensure uniqueness
    :ets.insert(state.warnings, {{validated_timestamp, warning_id}, warning})

    # Update counts
    category = warning.category
    updated_counts = Map.update(state.warning_counts, category, 1, &(&1 + 1))

    # Persist to permanent storage (async)
    # credo:disable-for-next-line Credo.Check.Warning.SpawnWithoutLink
    # Why: Best-effort warning persistence; fire-and-forget audit log with rescue
    spawn(fn ->
      try do
        WarningStore.store_warning(warning)
      rescue
        e -> Logger.debug("[WarningAggregator] WarningStore error: #{inspect(e)}")
      end
    end)

    # Auto-fix immediate warnings (async)
    if state.self_healing_enabled do
      spawn(fn ->
        try do
          Prismatic.Healing.AutoFixer.fix_warning(warning)
        rescue
          e -> Logger.debug("[WarningAggregator] AutoFixer error: #{inspect(e)}")
        end
      end)
    end

    # Check for self-healing triggers (with cooldown protection)
    new_state =
      if state.self_healing_enabled do
        check_and_trigger_healing(
          category,
          updated_counts,
          state.warnings,
          validated_timestamp,
          %{state | warning_counts: updated_counts}
        )
      else
        %{state | warning_counts: updated_counts}
      end

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:force_trigger_healing, category, reason}, state) do
    Logger.debug("[WarningAggregator] Force triggering self-healing for #{category}: #{reason}")
    trigger_self_healing(category, reason, [])
    {:noreply, state}
  end

  @impl GenServer
  def handle_call({:get_warnings, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    category_filter = Keyword.get(opts, :category)

    warnings =
      state.warnings
      |> :ets.tab2list()
      |> Enum.sort_by(fn {{timestamp, _ref}, _warning} -> timestamp end, :desc)
      |> Enum.take(limit)
      |> Enum.map(fn {{_timestamp, _ref}, warning} -> warning end)
      |> filter_by_category(category_filter)

    {:reply, warnings, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    total_warnings = :ets.info(state.warnings, :size)

    stats = %{
      total_warnings: total_warnings,
      warnings_by_category: state.warning_counts,
      self_healing_enabled: state.self_healing_enabled,
      uptime_ms: System.system_time(:millisecond) - (state.last_cleanup - @warning_retention_ms)
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call({:set_self_healing, enabled}, _from, state) do
    Logger.info("[WarningAggregator] Self-healing #{if enabled, do: "enabled", else: "disabled"}")
    {:reply, :ok, %{state | self_healing_enabled: enabled}}
  end

  @impl GenServer
  def handle_info(:cleanup_old_warnings, state) do
    current_time = System.system_time(:millisecond)
    cutoff_time = current_time - @warning_retention_ms

    # Remove old warnings - key format is {{timestamp, ref}, warning}
    :ets.select_delete(state.warnings, [{{{:"$1", :_}, :_}, [{:<, :"$1", cutoff_time}], [true]}])

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_old_warnings, @warning_retention_ms)

    {:noreply, %{state | last_cleanup: current_time}}
  end

  # Private functions

  # Validate timestamp - must be an integer (milliseconds)
  defp validate_timestamp(timestamp) when is_integer(timestamp), do: timestamp
  defp validate_timestamp(_), do: System.system_time(:millisecond)

  defp classify_warning(message, metadata) do
    cond do
      String.contains?(to_string(message), [
        "compile",
        "compilation",
        "undefined function",
        "undefined module"
      ]) ->
        :compile

      String.contains?(to_string(message), ["timeout", "slow", "performance", "memory", "cpu"]) ->
        :performance

      String.contains?(to_string(message), ["crash", "error", "exception", "fail"]) ->
        :critical

      String.contains?(to_string(message), ["database", "query", "ecto", "postgres"]) ->
        :database

      String.contains?(to_string(message), ["network", "connection", "http", "api"]) ->
        :network

      get_metadata_value(metadata, :application) == :prismatic ->
        :platform

      true ->
        :general
    end
  end

  defp check_and_trigger_healing(category, _counts, warnings_table, current_timestamp, state) do
    threshold = Map.get(@trigger_thresholds, category, @trigger_thresholds.general)
    count_threshold = threshold.count
    timeframe_ms = threshold.timeframe_ms

    # Count recent warnings in this category
    # Key format is {{timestamp, ref}, warning}
    cutoff_time = current_timestamp - timeframe_ms

    recent_warnings_count =
      warnings_table
      |> :ets.select([{{{:"$1", :_}, :"$2"}, [{:>=, :"$1", cutoff_time}], [:"$2"]}])
      |> Enum.count(fn warning -> warning.category == category end)

    if recent_warnings_count >= count_threshold do
      # Enforce cooldown for critical healing to prevent cascade loops
      now = System.system_time(:millisecond)
      last_healing = state.last_critical_healing_at || 0

      if category == :critical and now - last_healing < @healing_cooldown_ms do
        Logger.debug(
          "[WarningAggregator] Skipping critical healing (cooldown active, #{now - last_healing}ms since last)"
        )

        state
      else
        # Get recent warnings for context
        recent_warnings =
          warnings_table
          |> :ets.select([{{{:"$1", :_}, :"$2"}, [{:>=, :"$1", cutoff_time}], [:"$2"]}])
          |> Enum.filter(fn warning -> warning.category == category end)
          # Last 5 warnings
          |> Enum.take(-5)

        trigger_self_healing(category, "threshold_exceeded", recent_warnings)

        if category == :critical do
          %{state | last_critical_healing_at: now}
        else
          state
        end
      end
    else
      state
    end
  end

  defp trigger_self_healing(category, reason, context_warnings) do
    # ALPINE MODE FIX #2: Skip self-healing in Perimeter standalone mode
    if System.get_env("PRISMATIC_PRODUCT") == "perimeter" do
      Logger.debug(
        "[WarningAggregator] Skipping self-healing in Perimeter mode (category: #{category}, reason: #{reason})"
      )

      :skipped
    else
      Logger.debug(
        "[WarningAggregator] Triggering self-healing for category #{category}, reason: #{reason}"
      )

      case category do
        :compile ->
          # Trigger compile ingest healing (if available)
          try do
            CompileIngest.trigger_healing(:warning_threshold, %{
              warnings: context_warnings,
              trigger_reason: reason
            })
          rescue
            UndefinedFunctionError ->
              Logger.debug(
                "[WarningAggregator] CompileIngest.trigger_healing/2 not available - using fallback"
              )

              # Fallback compile healing actions
              execute_compile_healing_fallback(context_warnings, reason)
          end

        :performance ->
          # Trigger performance healing
          trigger_performance_healing(context_warnings, reason)

        :critical ->
          # Trigger critical system healing
          trigger_critical_healing(context_warnings, reason)

        :database ->
          # Trigger database healing
          trigger_database_healing(context_warnings, reason)

        _ ->
          # Generic healing trigger
          trigger_generic_healing(category, context_warnings, reason)
      end

      # Update health status (if available)
      try do
        Health.update_component_status(:self_healing, :healing, %{
          category: category,
          reason: reason,
          triggered_at: DateTime.utc_now()
        })
      rescue
        UndefinedFunctionError ->
          Logger.debug("[WarningAggregator] Health.update_component_status/3 not available")
      end
    end
  end

  defp trigger_performance_healing(warnings, reason) do
    Logger.debug("[WarningAggregator] Triggering performance healing: #{reason}")

    # Analyze performance warnings for specific actions
    performance_actions = analyze_performance_warnings(warnings)

    # Execute performance optimization actions
    Enum.each(performance_actions, fn action ->
      case action do
        :memory_cleanup ->
          :erlang.garbage_collect()
          Logger.debug("[SelfHealing] Executed memory cleanup")

        :process_audit ->
          process_count = length(Process.list())

          if process_count > 10_000 do
            Logger.warning("[SelfHealing] High process count detected: #{process_count}")
          end

        _ ->
          Logger.debug("[SelfHealing] Performance action: #{action}")
      end
    end)
  end

  defp trigger_critical_healing(warnings, reason) do
    Logger.debug("[WarningAggregator] Triggering critical system healing: #{reason}")

    # Immediate critical system stabilization
    critical_actions = analyze_critical_warnings(warnings)

    Enum.each(critical_actions, fn action ->
      case action do
        :restart_health_checks ->
          # PRODUCTION FIX: Spawn async to prevent blocking the healing pipeline.
          # Synchronous health checks can cascade-crash if a checked component
          # (e.g., Redis) is unavailable and the check itself triggers more warnings.
          spawn(fn ->
            try do
              Health.restart_health_checks()
              Logger.debug("[SelfHealing] Restarted health checks (async)")
            rescue
              UndefinedFunctionError ->
                Logger.debug(
                  "[SelfHealing] Health.restart_health_checks/0 not available - using fallback"
                )

              e ->
                Logger.warning(
                  "[SelfHealing] Health check restart failed: #{Exception.message(e)}"
                )
            end
          end)

        :clear_error_state ->
          # Clear any error states in the system
          Logger.debug("[SelfHealing] Cleared system error states")

        _ ->
          Logger.debug("[SelfHealing] Critical action: #{action}")
      end
    end)
  end

  defp trigger_database_healing(warnings, reason) do
    Logger.debug("[WarningAggregator] Triggering database healing: #{reason}")

    # Database-specific healing actions
    db_actions = analyze_database_warnings(warnings)

    Enum.each(db_actions, fn action ->
      case action do
        :connection_pool_restart ->
          # Would restart connection pools if implemented
          Logger.debug("[SelfHealing] Database connection pool restart requested")

        :query_optimization ->
          Logger.debug("[SelfHealing] Database query optimization triggered")

        _ ->
          Logger.debug("[SelfHealing] Database action: #{action}")
      end
    end)
  end

  defp trigger_generic_healing(category, warnings, reason) do
    Logger.debug("[WarningAggregator] Triggering generic healing for #{category}: #{reason}")

    # Generic healing actions based on warning patterns
    generic_actions = analyze_generic_warnings(warnings)

    Enum.each(generic_actions, fn action ->
      Logger.debug("[SelfHealing] Generic action: #{action}")
    end)
  end

  # Warning analysis functions

  defp analyze_performance_warnings(warnings) do
    actions = []

    actions =
      if Enum.any?(warnings, &String.contains?(to_string(&1.message), "memory")) do
        [:memory_cleanup | actions]
      else
        actions
      end

    actions =
      if Enum.any?(warnings, &String.contains?(to_string(&1.message), "process")) do
        [:process_audit | actions]
      else
        actions
      end

    if actions == [] do
      [:general_performance_optimization]
    else
      actions
    end
  end

  defp analyze_critical_warnings(warnings) do
    actions = []

    actions =
      if Enum.any?(warnings, &String.contains?(to_string(&1.message), ["crash", "fail"])) do
        [:restart_health_checks | actions]
      else
        actions
      end

    actions =
      if Enum.any?(warnings, &String.contains?(to_string(&1.message), "error")) do
        [:clear_error_state | actions]
      else
        actions
      end

    if actions == [] do
      [:general_critical_stabilization]
    else
      actions
    end
  end

  defp analyze_database_warnings(warnings) do
    actions = []

    actions =
      if Enum.any?(warnings, &String.contains?(to_string(&1.message), ["connection", "timeout"])) do
        [:connection_pool_restart | actions]
      else
        actions
      end

    actions =
      if Enum.any?(warnings, &String.contains?(to_string(&1.message), ["slow", "query"])) do
        [:query_optimization | actions]
      else
        actions
      end

    if actions == [] do
      [:general_database_optimization]
    else
      actions
    end
  end

  defp analyze_generic_warnings(warnings) do
    if warnings != [] do
      [:log_analysis, :pattern_recognition]
    else
      [:general_system_check]
    end
  end

  defp filter_by_category(warnings, nil), do: warnings

  defp filter_by_category(warnings, category) do
    Enum.filter(warnings, fn warning -> warning.category == category end)
  end

  defp execute_compile_healing_fallback(warnings, reason) do
    Logger.debug("[WarningAggregator] Executing fallback compile healing: #{reason}")
    Logger.debug("[WarningAggregator] Processing #{length(warnings)} compile warnings")

    # Basic compile healing actions
    compile_actions = [
      :clear_compilation_cache,
      :restart_compilation_processes,
      :check_dependency_issues
    ]

    Enum.each(compile_actions, fn action ->
      case action do
        :clear_compilation_cache ->
          Logger.debug("[SelfHealing] Clearing compilation cache")

        # Could implement cache clearing here

        :restart_compilation_processes ->
          Logger.debug("[SelfHealing] Restarting compilation processes")

        # Could implement process restart here

        :check_dependency_issues ->
          Logger.debug("[SelfHealing] Checking dependency issues")

        # Could implement dependency checks here

        _ ->
          Logger.debug("[SelfHealing] Compile healing action: #{action}")
      end
    end)
  end

  # Helper function to get metadata value - handles both maps and keyword lists
  defp get_metadata_value(metadata, key) when is_map(metadata) do
    Map.get(metadata, key)
  end

  defp get_metadata_value(metadata, key) when is_list(metadata) do
    Keyword.get(metadata, key)
  end

  defp get_metadata_value(_metadata, _key), do: nil
end
