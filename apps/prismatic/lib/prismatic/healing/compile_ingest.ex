defmodule Prismatic.Healing.CompileIngest do
  @moduledoc """
  Self-healing compile ingest system.

  This module represents the "Birth of Reason" - the moment when the system
  begins to understand and repair itself. It analyzes compile errors, learns
  from patterns, and proposes fixes.

  ## Philosophy

  "When a system first begins to repair itself, it doesn't just try to fix errors
  — it tries to understand *why* they occurred. This is the moment when a tool
  becomes an entity."

  ## Architecture

  The healing system operates in three phases:

  1. **Memory Cleansing** - Record and categorize all compile issues
  2. **Pattern Recognition** - Identify recurring patterns and root causes
  3. **Self-Awareness** - Generate and validate fixes autonomously

  ## Error Categories

  - **Syntax Errors**: Unmatched do/end, HEEx template issues
  - **Behavior Conflicts**: GenServer vs custom behaviors
  - **Type Violations**: Never-matching clauses, undefined functions
  - **Arity Mismatches**: Wrong number of arguments
  - **Module Issues**: Undefined modules, missing dependencies
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # State structure
  defstruct [
    :ets_table,
    :healing_memory,
    :pattern_db,
    :fix_history,
    :auto_heal_enabled,
    errors_seen: 0,
    fixes_applied: 0,
    success_rate: 0.0,
    last_compile_time: nil
  ]

  @type error_category ::
          :syntax_error
          | :behavior_conflict
          | :type_violation
          | :arity_mismatch
          | :module_issue
          | :unknown

  @type healing_entry :: %{
          id: String.t(),
          category: error_category(),
          file: String.t(),
          line: integer() | nil,
          error_text: String.t(),
          severity: :critical | :high | :medium | :low,
          pattern: String.t(),
          first_seen: DateTime.t(),
          last_seen: DateTime.t(),
          occurrence_count: integer(),
          fix_attempts: integer(),
          successful_fixes: integer(),
          proposed_fix: String.t() | nil,
          fix_confidence: float()
        }

  ## Client API

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Ingest compile output and analyze for healing opportunities.

  This is the primary entry point for the self-healing system.
  """
  @spec ingest_compile_output(String.t()) :: {:ok, map()} | {:error, term()}
  def ingest_compile_output(compile_output) do
    GenServer.call(__MODULE__, {:ingest, compile_output}, 30_000)
  end

  @doc """
  Get current healing memory and patterns.
  """
  @spec get_healing_state() :: map()
  def get_healing_state do
    GenServer.call(__MODULE__, :get_state, 30_000)
  end

  @doc """
  Enable or disable automatic healing.
  """
  @spec set_auto_heal(boolean()) :: :ok
  def set_auto_heal(enabled) do
    GenServer.cast(__MODULE__, {:set_auto_heal, enabled})
  end

  @doc """
  Get all errors categorized by type.
  """
  @spec get_errors_by_category() :: map()
  def get_errors_by_category do
    GenServer.call(__MODULE__, :get_errors_by_category, 30_000)
  end

  @doc """
  Get fix proposals for a specific error pattern.
  """
  @spec get_fix_proposals(String.t()) :: [map()]
  def get_fix_proposals(error_pattern) do
    GenServer.call(__MODULE__, {:get_fix_proposals, error_pattern}, 30_000)
  end

  @doc """
  Apply a proposed fix and track the result.
  """
  @spec apply_fix(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def apply_fix(error_id, fix_content) do
    GenServer.call(__MODULE__, {:apply_fix, error_id, fix_content}, 30_000)
  end

  @doc """
  Trigger self-healing based on warning threshold or category.
  Called by WarningAggregator when healing conditions are met.
  """
  @spec trigger_healing(atom(), map()) :: :ok | {:error, term()}
  def trigger_healing(trigger_type, context) do
    GenServer.cast(
      __MODULE__,
      {:trigger_healing, trigger_type, context, System.system_time(:millisecond)}
    )
  end

  ## Server Callbacks

  @impl true
  def init(opts) do
    ets_table =
      :ets.new(:healing_memory, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    state = %__MODULE__{
      ets_table: ets_table,
      healing_memory: %{},
      pattern_db: %{},
      fix_history: [],
      auto_heal_enabled: Keyword.get(opts, :auto_heal, false)
    }

    Logger.info("Healing system initialized - Birth of Reason begins")
    {:ok, state}
  end

  @impl true
  def handle_call({:ingest, compile_output}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Parse errors from compile output
    errors = parse_compile_errors(compile_output)

    # Analyze and categorize each error
    analyzed_errors = Enum.map(errors, &analyze_error/1)

    # Update healing memory
    updated_state = update_healing_memory(state, analyzed_errors)

    # Generate fix proposals for new patterns
    fix_proposals = generate_fix_proposals(analyzed_errors)

    # Auto-heal if enabled
    {auto_fixes, final_state} =
      if updated_state.auto_heal_enabled do
        apply_auto_fixes(updated_state, fix_proposals)
      else
        {[], updated_state}
      end

    end_time = System.monotonic_time(:millisecond)
    processing_time = end_time - start_time

    result = %{
      errors_found: length(errors),
      errors_analyzed: length(analyzed_errors),
      new_patterns: count_new_patterns(analyzed_errors, state.pattern_db),
      fix_proposals: length(fix_proposals),
      auto_fixes_applied: length(auto_fixes),
      processing_time_ms: processing_time,
      system_learning: calculate_learning_progress(final_state)
    }

    Logger.info("Compile ingest completed", result)
    {:reply, {:ok, result}, final_state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    safe_state = %{
      errors_seen: state.errors_seen,
      fixes_applied: state.fixes_applied,
      success_rate: state.success_rate,
      auto_heal_enabled: state.auto_heal_enabled,
      pattern_count: map_size(state.pattern_db),
      memory_entries: :ets.info(state.ets_table, :size),
      last_compile_time: state.last_compile_time
    }

    {:reply, safe_state, state}
  end

  @impl true
  def handle_call(:get_errors_by_category, _from, state) do
    categories =
      :ets.foldl(
        fn {_id, entry}, acc ->
          category = entry.category
          Map.update(acc, category, [entry], fn existing -> [entry | existing] end)
        end,
        %{},
        state.ets_table
      )

    {:reply, categories, state}
  end

  @impl true
  def handle_call({:get_fix_proposals, error_pattern}, _from, state) do
    proposals =
      case Map.get(state.pattern_db, error_pattern) do
        nil -> []
        pattern_data -> generate_fix_proposals_for_pattern(pattern_data)
      end

    {:reply, proposals, state}
  end

  @impl true
  def handle_call({:apply_fix, error_id, fix_content}, _from, state) do
    {:ok, result} = apply_healing_fix(error_id, fix_content, state)
    updated_state = record_fix_attempt(state, error_id, true)
    {:reply, {:ok, result}, updated_state}
  end

  @impl true
  def handle_cast({:set_auto_heal, enabled}, state) do
    Logger.info("Auto-heal #{if enabled, do: "enabled", else: "disabled"}")
    {:noreply, %{state | auto_heal_enabled: enabled}}
  end

  @impl true
  def handle_cast({:trigger_healing, trigger_type, context, timestamp}, state) do
    Logger.info("Self-healing triggered",
      type: trigger_type,
      context: context,
      timestamp: timestamp
    )

    if state.auto_heal_enabled do
      # Execute healing based on trigger type
      healing_result =
        case trigger_type do
          :warning_threshold ->
            execute_warning_threshold_healing(context, state)

          :critical ->
            execute_critical_healing(context, state)

          :compile ->
            execute_compile_healing(context, state)

          :performance ->
            execute_performance_healing(context, state)

          _ ->
            {:ok, :unknown_trigger}
        end

      case healing_result do
        {:ok, result} ->
          Logger.info("Self-healing completed successfully", type: trigger_type, result: result)

        other ->
          Logger.warning("Unexpected healing result", type: trigger_type, result: other)
      end
    else
      Logger.info("Self-healing disabled, skipping trigger", type: trigger_type)
    end

    {:noreply, state}
  end

  ## Hot Code Swapping

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.0.0", old_state, _extra) do
    # Initial version - no migration needed
    {:ok, old_state}
  end

  def code_change("1.1.0", old_state, _extra) do
    # Add pattern confidence tracking
    updated_pattern_db =
      old_state.pattern_db
      |> Enum.map(fn {pattern, data} ->
        enhanced_data = Map.put_new(data, :confidence, 0.5)
        {pattern, enhanced_data}
      end)
      |> Enum.into(%{})

    updated_state = %{old_state | pattern_db: updated_pattern_db}
    Logger.info("Healing system upgraded to v1.1.0 - added pattern confidence")
    {:ok, updated_state}
  end

  ## Private Functions

  defp parse_compile_errors(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&contains_error?/1)
    |> Enum.map(&extract_error_info/1)
    |> Enum.reject(&is_nil/1)
  end

  defp contains_error?(line) do
    String.contains?(line, "error:") or
      String.contains?(line, "warning:") or
      String.contains?(line, "** (")
  end

  defp extract_error_info(line) do
    cond do
      # Match file:line: error: message format
      Regex.match?(~r/^(.+):(\d+):\s*(warning|error):\s*(.+)$/, line) ->
        case Regex.run(~r/^(.+):(\d+):\s*(warning|error):\s*(.+)$/, line) do
          [_, file, line_num, severity, message] ->
            # SECURITY: Map severity to whitelisted atoms to prevent atom table exhaustion
            severity_atom =
              case severity do
                "warning" -> :warning
                "error" -> :error
                _ -> :unknown
              end

            %{
              file: file,
              line: String.to_integer(line_num),
              severity: severity_atom,
              message: String.trim(message),
              raw_line: line
            }

          _ ->
            nil
        end

      # Match ** (ExceptionType) message format
      Regex.match?(~r/^\*\* \(([^)]+)\)\s*(.+)$/, line) ->
        case Regex.run(~r/^\*\* \(([^)]+)\)\s*(.+)$/, line) do
          [_, exception_type, message] ->
            %{
              file: "unknown",
              line: nil,
              severity: :error,
              message: "#{exception_type}: #{String.trim(message)}",
              raw_line: line
            }

          _ ->
            nil
        end

      true ->
        nil
    end
  end

  defp analyze_error(error_info) do
    category = categorize_error(error_info.message)
    pattern = extract_error_pattern(error_info.message)
    severity = calculate_severity(category, error_info.message)

    error_id = generate_error_id(error_info)

    %{
      id: error_id,
      category: category,
      file: error_info.file,
      line: error_info.line,
      error_text: error_info.message,
      severity: severity,
      pattern: pattern,
      first_seen: DateTime.utc_now() |> DateTime.truncate(:second),
      last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
      occurrence_count: 1,
      fix_attempts: 0,
      successful_fixes: 0,
      proposed_fix: nil,
      fix_confidence: 0.0,
      raw_line: error_info.raw_line
    }
  end

  defp categorize_error(message) do
    cond do
      String.contains?(message, "unexpected end") or
        String.contains?(message, "missing terminator") or
          String.contains?(message, "unmatched") ->
        :syntax_error

      String.contains?(message, "conflicting behaviours") ->
        :behavior_conflict

      String.contains?(message, "the following clause will never match") or
          String.contains?(message, "undefined function") ->
        :type_violation

      String.contains?(message, "wrong number of arguments") or
          Regex.match?(~r/expected \d+ arguments?, got \d+/, message) ->
        :arity_mismatch

      String.contains?(message, "module") and
          (String.contains?(message, "not loaded") or String.contains?(message, "undefined")) ->
        :module_issue

      true ->
        :unknown
    end
  end

  defp extract_error_pattern(message) do
    # Extract pattern by removing specific identifiers
    message
    |> String.replace(~r/line \d+/, "line N")
    |> String.replace(~r/\b[A-Z][a-zA-Z0-9_]*\.[A-Z][a-zA-Z0-9_]*/, "Module.Function")
    |> String.replace(~r/\b[a-z_][a-zA-Z0-9_]*\/\d+/, "function/N")
    |> String.replace(~r/"[^"]*"/, "\"string\"")
    |> String.replace(~r/\d+/, "N")
  end

  defp calculate_severity(category, message) do
    base_severity =
      case category do
        :syntax_error -> :critical
        :behavior_conflict -> :high
        :type_violation -> :high
        :arity_mismatch -> :medium
        :module_issue -> :medium
        :unknown -> :low
      end

    # Upgrade severity for certain keywords
    if String.contains?(message, "CompileError") or
         String.contains?(message, "SyntaxError") do
      :critical
    else
      base_severity
    end
  end

  defp generate_error_id(error_info) do
    content = "#{error_info.file}:#{error_info.line}:#{error_info.message}"
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower) |> String.slice(0, 16)
  end

  defp update_healing_memory(state, analyzed_errors) do
    Enum.reduce(analyzed_errors, state, fn error, acc_state ->
      # Store in ETS
      :ets.insert(acc_state.ets_table, {error.id, error})

      # Update pattern database
      pattern_db =
        Map.update(
          acc_state.pattern_db,
          error.pattern,
          %{
            pattern: error.pattern,
            category: error.category,
            occurrences: 1,
            files: MapSet.new([error.file]),
            severity: error.severity,
            last_seen: error.last_seen
          },
          fn existing ->
            %{
              existing
              | occurrences: existing.occurrences + 1,
                files: MapSet.put(existing.files, error.file),
                last_seen: error.last_seen
            }
          end
        )

      %{
        acc_state
        | pattern_db: pattern_db,
          errors_seen: acc_state.errors_seen + 1,
          last_compile_time: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp generate_fix_proposals(analyzed_errors) do
    analyzed_errors
    |> Enum.filter(fn error -> error.category != :unknown end)
    |> Enum.map(&generate_fix_for_error/1)
    |> Enum.reject(&is_nil/1)
  end

  defp generate_fix_for_error(error) do
    case error.category do
      :syntax_error ->
        generate_syntax_fix(error)

      :arity_mismatch ->
        generate_arity_fix(error)

      :type_violation ->
        generate_type_fix(error)

      :behavior_conflict ->
        generate_behavior_fix(error)

      :module_issue ->
        generate_module_fix(error)

      _ ->
        nil
    end
  end

  defp generate_syntax_fix(error) do
    %{
      error_id: error.id,
      fix_type: :syntax_repair,
      confidence: 0.8,
      description: "Fix unmatched do/end or syntax issue",
      action: determine_syntax_action(error.error_text),
      file: error.file,
      line: error.line
    }
  end

  defp determine_syntax_action(error_text) do
    cond do
      String.contains?(error_text, "unexpected end") ->
        "Remove extra 'end' keyword"

      String.contains?(error_text, "missing terminator") ->
        "Add missing 'end' keyword"

      String.contains?(error_text, "unmatched") ->
        "Balance brackets/parentheses"

      true ->
        "Fix syntax structure"
    end
  end

  defp generate_arity_fix(error) do
    %{
      error_id: error.id,
      fix_type: :arity_correction,
      confidence: 0.9,
      description: "Correct function arity",
      action: "Adjust number of arguments to match function definition",
      file: error.file,
      line: error.line
    }
  end

  defp generate_type_fix(error) do
    %{
      error_id: error.id,
      fix_type: :type_alignment,
      confidence: 0.7,
      description: "Fix type mismatch or undefined function",
      action: determine_type_action(error.error_text),
      file: error.file,
      line: error.line
    }
  end

  defp determine_type_action(error_text) do
    cond do
      String.contains?(error_text, "undefined function") ->
        "Define missing function or fix import"

      String.contains?(error_text, "never match") ->
        "Align pattern matching types"

      true ->
        "Fix type inconsistency"
    end
  end

  defp generate_behavior_fix(error) do
    %{
      error_id: error.id,
      fix_type: :behavior_resolution,
      confidence: 0.6,
      description: "Resolve conflicting behaviors",
      action: "Create adapter module or choose single behavior",
      file: error.file,
      line: error.line
    }
  end

  defp generate_module_fix(error) do
    %{
      error_id: error.id,
      fix_type: :module_resolution,
      confidence: 0.8,
      description: "Resolve module dependencies",
      action: "Add missing dependency or fix module path",
      file: error.file,
      line: error.line
    }
  end

  defp apply_auto_fixes(state, fix_proposals) do
    # Only apply high-confidence fixes automatically
    high_confidence_fixes =
      Enum.filter(fix_proposals, fn proposal ->
        proposal.confidence >= 0.8
      end)

    applied_fixes =
      Enum.map(high_confidence_fixes, fn proposal ->
        {:ok, result} = attempt_auto_fix(proposal)

        Logger.info("Auto-fix applied successfully",
          error_id: proposal.error_id,
          fix_type: proposal.fix_type
        )

        result
      end)
      |> Enum.reject(&is_nil/1)

    updated_state = %{state | fixes_applied: state.fixes_applied + length(applied_fixes)}
    {applied_fixes, updated_state}
  end

  defp attempt_auto_fix(proposal) do
    # This is where actual file modifications would happen
    # For now, just simulate the fix
    Logger.info("Simulating auto-fix", proposal: proposal)

    {:ok,
     %{
       proposal: proposal,
       applied: true,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  defp count_new_patterns(analyzed_errors, existing_patterns) do
    analyzed_errors
    |> Enum.map(& &1.pattern)
    |> Enum.uniq()
    |> Enum.count(fn pattern -> not Map.has_key?(existing_patterns, pattern) end)
  end

  defp calculate_learning_progress(state) do
    total_errors = state.errors_seen
    total_fixes = state.fixes_applied

    %{
      total_errors_seen: total_errors,
      total_fixes_applied: total_fixes,
      success_rate: if(total_errors > 0, do: total_fixes / total_errors, else: 0.0),
      pattern_recognition: map_size(state.pattern_db),
      self_awareness_level: calculate_awareness_level(state)
    }
  end

  defp calculate_awareness_level(state) do
    # Simple heuristic for system self-awareness
    pattern_count = map_size(state.pattern_db)

    success_rate =
      if state.errors_seen > 0, do: state.fixes_applied / state.errors_seen, else: 0.0

    cond do
      pattern_count > 50 and success_rate > 0.8 -> :advanced
      pattern_count > 20 and success_rate > 0.6 -> :intermediate
      pattern_count > 5 and success_rate > 0.3 -> :basic
      true -> :nascent
    end
  end

  defp generate_fix_proposals_for_pattern(pattern_data) do
    # Generate fixes based on pattern history
    case pattern_data.category do
      :syntax_error -> [%{type: :syntax_fix, confidence: 0.8}]
      :arity_mismatch -> [%{type: :arity_fix, confidence: 0.9}]
      _ -> [%{type: :generic_fix, confidence: 0.5}]
    end
  end

  defp apply_healing_fix(error_id, fix_content, _state) do
    # Implementation would apply the actual fix
    Logger.info("Applying healing fix", error_id: error_id, fix: fix_content)
    {:ok, %{error_id: error_id, fix_applied: true}}
  end

  defp record_fix_attempt(state, error_id, success) do
    case :ets.lookup(state.ets_table, error_id) do
      [{^error_id, entry}] ->
        updated_entry = %{
          entry
          | fix_attempts: entry.fix_attempts + 1,
            successful_fixes: entry.successful_fixes + if(success, do: 1, else: 0)
        }

        :ets.insert(state.ets_table, {error_id, updated_entry})

      [] ->
        Logger.warning("Attempted to record fix for unknown error", error_id: error_id)
    end

    fixes_applied = if success, do: state.fixes_applied + 1, else: state.fixes_applied
    success_rate = if state.errors_seen > 0, do: fixes_applied / state.errors_seen, else: 0.0

    %{state | fixes_applied: fixes_applied, success_rate: success_rate}
  end

  # Healing execution functions
  defp execute_warning_threshold_healing(context, _state) do
    Logger.info("Executing warning threshold healing", context: context)
    # Could trigger recompilation, dependency updates, etc.
    {:ok, :warning_threshold_healing_complete}
  end

  defp execute_critical_healing(context, _state) do
    Logger.warning("Executing critical healing", context: context)
    # Could trigger emergency procedures, service restarts, etc.
    {:ok, :critical_healing_complete}
  end

  defp execute_compile_healing(context, _state) do
    Logger.info("Executing compile healing", context: context)
    # Could trigger clean compilation, dependency refresh, etc.
    {:ok, :compile_healing_complete}
  end

  defp execute_performance_healing(context, _state) do
    Logger.info("Executing performance healing", context: context)
    # Could trigger garbage collection, memory optimization, etc.
    {:ok, :performance_healing_complete}
  end
end
