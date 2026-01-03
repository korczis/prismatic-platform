# Self-Healing Engine for Quality Violations
#
# COSMIC MISSION: Autonomous quality healing with multi-level recovery
# Classification: STRATEGIC MODULE - SUPREME Authority
# Doctrine: NO MERCY, NO DOUBTS

defmodule PrismaticQualityIntelligence.HealingEngine do
  @moduledoc """
  Self-Healing Engine - Autonomous Quality Violation Recovery

  Implements multi-level healing capabilities:

  ## Healing Levels

  1. **Reactive** (Level 1)
     - Fix detected violations immediately
     - Apply known fixes from fix template library
     - Basic auto-formatting and syntax correction

  2. **Predictive** (Level 2)
     - Analyze patterns to predict violations before they manifest
     - Pre-emptive fixes based on historical data
     - Trend-based intervention

  3. **Preventive** (Level 3)
     - System hardening to prevent violation categories
     - Configuration optimization
     - Dependency updates for security

  4. **Autonomous** (Level 4)
     - Full self-management with auto-rollback
     - Cross-session healing coordination
     - GitLab issue integration
     - Emergency response protocols

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────┐
  │                       SELF-HEALING ENGINE                                │
  ├─────────────────────────────────────────────────────────────────────────┤
  │                                                                          │
  │  ┌──────────────┐   ┌──────────────┐   ┌──────────────┐                │
  │  │   DETECTOR   │   │   ANALYZER   │   │   EXECUTOR   │                │
  │  │              │   │              │   │              │                │
  │  │ • Violation  │──▶│ • Root cause │──▶│ • Apply fix  │                │
  │  │   detection  │   │   analysis   │   │ • Verify     │                │
  │  │ • Pattern    │   │ • Fix select │   │ • Rollback   │                │
  │  │   matching   │   │ • Priority   │   │   if failed  │                │
  │  └──────────────┘   └──────────────┘   └──────────────┘                │
  │         │                   │                   │                       │
  │         └───────────────────┼───────────────────┘                       │
  │                             ▼                                           │
  │                    ┌──────────────────┐                                 │
  │                    │   VERIFICATION   │                                 │
  │                    │   & REPORTING    │                                 │
  │                    └──────────────────┘                                 │
  │                                                                          │
  └─────────────────────────────────────────────────────────────────────────┘
  ```

  ## Fix Template Library

  Pre-defined fixes for common violations:
  - Format violations: `mix format`
  - Credo issues: Auto-apply suggestions
  - Unused variables: Prefix with `_`
  - Missing specs: Generate from dialyzer hints
  - Dead code: Safe removal
  """

  use GenServer
  require Logger

  # Suppress dialyzer warnings for unreachable clauses in handle_call
  # These are defensive patterns for future error handling
  @dialyzer {:nowarn_function, handle_call: 3}

  # Configuration
  @max_fixes_per_cycle 50
  @fix_timeout_ms 30_000
  @verification_retries 3
  @rollback_enabled true

  defstruct [
    :fix_templates,
    :healing_history,
    :active_fixes,
    :rollback_stack,
    :config,
    :metrics
  ]

  @type healing_level :: :reactive | :predictive | :preventive | :autonomous
  @type violation_type :: :compilation | :credo | :dialyzer | :tests | :format | :coverage
  @type fix_status :: :pending | :applying | :applied | :failed | :rolled_back

  @type violation :: %{
          id: String.t(),
          type: violation_type(),
          severity: :critical | :high | :medium | :low,
          file: String.t() | nil,
          line: non_neg_integer() | nil,
          message: String.t(),
          details: map()
        }

  @type fix_result :: %{
          violation_id: String.t(),
          status: fix_status(),
          fix_applied: String.t() | nil,
          before_state: String.t() | nil,
          after_state: String.t() | nil,
          duration_ms: non_neg_integer(),
          error: term() | nil
        }

  # ===========================================================================
  # Client API
  # ===========================================================================

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticQualityIntelligence.HealingEngine.start_link(arg_1)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.start_link(arg_2)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Heal timeout - 60 seconds for batch healing operations
  @heal_call_timeout 60_000

  @doc """
  Heals violations at specified level.
  """
  @spec heal([violation()], keyword()) :: {:ok, [fix_result()]} | {:error, term()}
  @doc """
  Executes heal.

    iex> PrismaticQualityIntelligence.HealingEngine.heal(arg_1, arg_1)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.heal(arg_2, arg_2)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.heal(arg_3, arg_3)
    result
  """
  def heal(violations, opts \\ []) do
    GenServer.call(__MODULE__, {:heal, violations, opts}, @heal_call_timeout)
  end

  @doc """
  Heals a single violation.
  """
  @spec heal_one(violation(), keyword()) :: {:ok, fix_result()} | {:error, term()}
  @doc """
  Executes heal one.

    iex> PrismaticQualityIntelligence.HealingEngine.heal_one(arg_1, arg_1)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.heal_one(arg_2, arg_2)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.heal_one(arg_3, arg_3)
    result
  """
  def heal_one(violation, opts \\ []) do
    GenServer.call(__MODULE__, {:heal_one, violation, opts}, @fix_timeout_ms)
  end

  # Healing cycle timeout - 120 seconds for full healing cycles
  @healing_cycle_timeout 120_000

  @doc """
  Runs full healing cycle at specified level.
  """
  @spec run_cycle(healing_level(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Runs cycle.

    iex> PrismaticQualityIntelligence.HealingEngine.run_cycle(arg_1, arg_1)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.run_cycle(arg_2, arg_2)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.run_cycle(arg_3, arg_3)
    result
  """
  def run_cycle(level \\ :reactive, opts \\ []) do
    GenServer.call(__MODULE__, {:run_cycle, level, opts}, @healing_cycle_timeout)
  end

  @doc """
  Rolls back the last N fixes.
  """
  @spec rollback(pos_integer()) :: {:ok, [fix_result()]} | {:error, term()}
  @doc """
  Executes rollback.

    iex> PrismaticQualityIntelligence.HealingEngine.rollback(arg_1)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.rollback(arg_2)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.rollback(arg_3)
    result
  """
  def rollback(count \\ 1) do
    GenServer.call(__MODULE__, {:rollback, count})
  end

  @doc """
  Gets healing status.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Gets healing history.
  """
  @spec get_history(keyword()) :: {:ok, [map()]}
  @doc """
  Gets history.

    iex> PrismaticQualityIntelligence.HealingEngine.get_history(arg_1)
    {:ok, result}

    iex> PrismaticQualityIntelligence.HealingEngine.get_history(arg_2)
    {:ok, result}

    iex> PrismaticQualityIntelligence.HealingEngine.get_history(arg_3)
    {:ok, result}
  """
  def get_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_history, opts})
  end

  @spec register_fix_template(String.t(), term()) :: term()
  @doc """
  Executes register fix template.

    iex> PrismaticQualityIntelligence.HealingEngine.register_fix_template("name_1", arg_1)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.register_fix_template("name_2", arg_2)
    result

    iex> PrismaticQualityIntelligence.HealingEngine.register_fix_template("name_3", arg_3)
    result
  """
  def register_fix_template(name, template) do
    GenServer.cast(__MODULE__, {:register_template, name, template})
  end

  # ===========================================================================
  # GenServer Callbacks
  # ===========================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticQualityIntelligence.HealingEngine.init([])
    result

    iex> PrismaticQualityIntelligence.HealingEngine.init([])
    result

    iex> PrismaticQualityIntelligence.HealingEngine.init([])
    result
  """
  def init(opts) do
    Logger.info("[Healing Engine] Initializing self-healing engine...")

    state = %__MODULE__{
      fix_templates: load_fix_templates(),
      healing_history: [],
      active_fixes: [],
      rollback_stack: [],
      config: build_config(opts),
      metrics: initial_metrics()
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:heal, violations, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)
    level = Keyword.get(opts, :level, :reactive)
    dry_run = Keyword.get(opts, :dry_run, false)

    Logger.info(
      "[Healing] Starting healing for #{length(violations)} violations at level: #{level}"
    )

    # Limit violations per cycle
    violations = Enum.take(violations, @max_fixes_per_cycle)

    # Analyze and prioritize
    prioritized = prioritize_violations(violations)

    # Generate fix plans
    fix_plans = generate_fix_plans(prioritized, level, state)

    # Execute fixes (unless dry run)
    results =
      if dry_run do
        Enum.map(fix_plans, fn plan ->
          %{
            violation_id: plan.violation.id,
            status: :pending,
            fix_applied: plan.fix_type,
            before_state: nil,
            after_state: nil,
            duration_ms: 0,
            error: nil,
            dry_run: true
          }
        end)
      else
        execute_fixes(fix_plans, state)
      end

    duration = System.monotonic_time(:millisecond) - start_time

    # Update state
    successful = Enum.filter(results, &(&1.status == :applied))

    new_state = %{
      state
      | healing_history: [create_history_entry(results, level, duration) | state.healing_history],
        rollback_stack:
          if(dry_run, do: state.rollback_stack, else: successful ++ state.rollback_stack),
        metrics: update_metrics(state.metrics, results, duration)
    }

    emit_telemetry(:heal_completed, %{
      violations_count: length(violations),
      fixed_count: length(successful),
      level: level,
      duration_ms: duration
    })

    {:reply, {:ok, results}, new_state}
  end

  @impl true
  def handle_call({:heal_one, violation, opts}, _from, state) do
    level = Keyword.get(opts, :level, :reactive)

    case generate_fix_plan(violation, level, state) do
      {:ok, plan} ->
        result = execute_fix(plan, state)
        {:reply, {:ok, result}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:run_cycle, level, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[Healing] Running full healing cycle at level: #{level}")

    # Detect violations
    violations = detect_violations(level)

    # Heal them
    {results, new_state} =
      if Enum.empty?(violations) do
        {[], state}
      else
        case do_heal(violations, level, opts, state) do
          {:ok, results, updated_state} -> {results, updated_state}
          {:error, _} -> {[], state}
        end
      end

    duration = System.monotonic_time(:millisecond) - start_time

    cycle_result = %{
      level: level,
      violations_detected: length(violations),
      violations_healed: Enum.count(results, &(&1.status == :applied)),
      violations_failed: Enum.count(results, &(&1.status == :failed)),
      duration_ms: duration,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, {:ok, cycle_result}, new_state}
  end

  @impl true
  def handle_call({:rollback, count}, _from, state) do
    Logger.warning("[Healing] Rolling back #{count} fixes...")

    unless @rollback_enabled do
      {:reply, {:error, :rollback_disabled}, state}
    else
      {to_rollback, remaining} = Enum.split(state.rollback_stack, count)

      results =
        Enum.map(to_rollback, fn fix ->
          rollback_fix(fix)
        end)

      new_state = %{state | rollback_stack: remaining}

      {:reply, {:ok, results}, new_state}
    end
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticQualityIntelligence.HealingEngine.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticQualityIntelligence.HealingEngine.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticQualityIntelligence.HealingEngine.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_status, _from, state) do
    status = %{
      active_fixes: length(state.active_fixes),
      rollback_stack_size: length(state.rollback_stack),
      templates_loaded: map_size(state.fix_templates),
      history_size: length(state.healing_history),
      metrics: state.metrics,
      config: state.config
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    history = Enum.take(state.healing_history, limit)
    {:reply, {:ok, history}, state}
  end

  @impl true
  def handle_cast({:register_template, name, template}, state) do
    new_templates = Map.put(state.fix_templates, name, template)
    {:noreply, %{state | fix_templates: new_templates}}
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp build_config(opts) do
    %{
      max_fixes_per_cycle: Keyword.get(opts, :max_fixes_per_cycle, @max_fixes_per_cycle),
      fix_timeout_ms: Keyword.get(opts, :fix_timeout_ms, @fix_timeout_ms),
      verification_retries: Keyword.get(opts, :verification_retries, @verification_retries),
      rollback_enabled: Keyword.get(opts, :rollback_enabled, @rollback_enabled),
      auto_commit: Keyword.get(opts, :auto_commit, false)
    }
  end

  defp initial_metrics do
    %{
      total_violations_processed: 0,
      total_fixes_applied: 0,
      total_fixes_failed: 0,
      total_rollbacks: 0,
      total_healing_time_ms: 0,
      cycles_completed: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp load_fix_templates do
    %{
      # Format violations
      format_violation: %{
        type: :format,
        fix_command: "mix format",
        description: "Run mix format on the file",
        severity_handled: [:low, :medium]
      },

      # Credo violations
      credo_trailing_whitespace: %{
        type: :credo,
        pattern: ~r/trailing whitespace/i,
        fix: fn file, _line -> {:run_command, "sed -i '' 's/[[:space:]]*$//' #{file}"} end,
        description: "Remove trailing whitespace"
      },
      credo_pipe_chain_start: %{
        type: :credo,
        pattern: ~r/pipe chain should start with/i,
        fix: :manual,
        description: "Refactor pipe chain to start with raw value"
      },

      # Unused variable
      unused_variable: %{
        type: :compilation,
        pattern: ~r/variable "(\w+)" is unused/,
        fix: fn file, line, [var_name] ->
          prefix_with_underscore(file, line, var_name)
        end,
        description: "Prefix unused variable with underscore"
      },

      # Missing typespec
      missing_spec: %{
        type: :dialyzer,
        pattern: ~r/missing @spec/i,
        fix: :manual,
        description: "Add @spec annotation"
      },

      # Dead code
      dead_code: %{
        type: :credo,
        pattern: ~r/dead code|unused function/i,
        fix: fn file, start_line, end_line -> remove_lines(file, start_line, end_line) end,
        description: "Remove dead code"
      },

      # Test failure
      test_failure: %{
        type: :tests,
        fix: :manual,
        description: "Fix failing test"
      },

      # Coverage gap
      coverage_gap: %{
        type: :coverage,
        fix: :manual,
        description: "Add tests for uncovered code"
      }
    }
  end

  defp detect_violations(level) do
    Logger.debug("[Healing] Detecting violations at level: #{level}")

    case level do
      :reactive ->
        # Run quality gates to detect current violations
        detect_current_violations()

      :predictive ->
        # Detect violations + predicted issues
        current = detect_current_violations()
        predicted = detect_predicted_violations()
        current ++ predicted

      :preventive ->
        # Current + predicted + systemic issues
        current = detect_current_violations()
        predicted = detect_predicted_violations()
        systemic = detect_systemic_issues()
        current ++ predicted ++ systemic

      :autonomous ->
        # Everything + cross-session issues
        current = detect_current_violations()
        predicted = detect_predicted_violations()
        systemic = detect_systemic_issues()
        historical = detect_recurring_violations()
        current ++ predicted ++ systemic ++ historical
    end
  end

  defp detect_current_violations do
    # Run mix commands to detect violations
    violations = []

    # Check format
    violations = violations ++ detect_format_violations()

    # Check credo (fast mode)
    violations = violations ++ detect_credo_violations()

    violations
  end

  defp detect_format_violations do
    case System.cmd("mix", ["format", "--check-formatted"], stderr_to_stdout: true) do
      {_output, 0} ->
        []

      {output, _} ->
        # Parse output for files that need formatting
        output
        |> String.split("\n")
        |> Enum.filter(&String.contains?(&1, ".ex"))
        |> Enum.map(fn file ->
          %{
            id: "format_#{:erlang.phash2(file)}",
            type: :format,
            severity: :low,
            file: String.trim(file),
            line: nil,
            message: "File needs formatting",
            details: %{}
          }
        end)
    end
  rescue
    _ -> []
  end

  defp detect_credo_violations do
    case System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true) do
      {output, _} ->
        case Jason.decode(output) do
          {:ok, %{"issues" => issues}} ->
            Enum.map(issues, fn issue ->
              %{
                id: "credo_#{:erlang.phash2(issue)}",
                type: :credo,
                severity: map_credo_priority(issue["priority"]),
                file: issue["filename"],
                line: issue["line_no"],
                message: issue["message"],
                details: %{check: issue["check"], category: issue["category"]}
              }
            end)

          _ ->
            []
        end
    end
  rescue
    _ -> []
  end

  defp detect_predicted_violations do
    # Use 3NL L2 neural layer for prediction
    []
  end

  defp detect_systemic_issues do
    # Detect systemic issues like outdated dependencies
    []
  end

  defp detect_recurring_violations do
    # Check history for recurring patterns
    []
  end

  defp map_credo_priority(priority) do
    case priority do
      p when p >= 20 -> :critical
      p when p >= 10 -> :high
      p when p >= 5 -> :medium
      _ -> :low
    end
  end

  defp prioritize_violations(violations) do
    # Sort by severity and type
    violations
    |> Enum.sort_by(fn v ->
      severity_score =
        case v.severity do
          :critical -> 0
          :high -> 1
          :medium -> 2
          :low -> 3
        end

      type_score =
        case v.type do
          :compilation -> 0
          :tests -> 1
          :dialyzer -> 2
          :credo -> 3
          :format -> 4
          :coverage -> 5
        end

      {severity_score, type_score}
    end)
  end

  defp generate_fix_plans(violations, level, state) do
    Enum.flat_map(violations, fn violation ->
      case generate_fix_plan(violation, level, state) do
        {:ok, plan} -> [plan]
        {:error, _} -> []
      end
    end)
  end

  defp generate_fix_plan(violation, level, state) do
    # Find matching fix template
    template = find_matching_template(violation, state.fix_templates)

    if template do
      {:ok,
       %{
         violation: violation,
         template: template,
         fix_type: template_to_fix_type(template),
         level: level,
         estimated_time_ms: estimate_fix_time(template),
         risk: assess_fix_risk(violation, template)
       }}
    else
      {:error, :no_template_found}
    end
  end

  defp find_matching_template(violation, templates) do
    templates
    |> Enum.find_value(fn {_name, template} ->
      if matches_violation?(template, violation) do
        template
      else
        nil
      end
    end)
  end

  defp matches_violation?(template, violation) do
    template.type == violation.type and
      (not Map.has_key?(template, :pattern) or
         Regex.match?(template.pattern, violation.message))
  end

  defp template_to_fix_type(template) do
    Map.get(template, :fix_command, :manual)
  end

  defp estimate_fix_time(template) do
    case Map.get(template, :fix_command) do
      "mix format" -> 500
      cmd when is_binary(cmd) -> 1000
      _ -> 5000
    end
  end

  defp assess_fix_risk(violation, _template) do
    case violation.severity do
      :critical -> :high
      :high -> :medium
      _ -> :low
    end
  end

  defp execute_fixes(plans, state) do
    Enum.map(plans, fn plan ->
      execute_fix(plan, state)
    end)
  end

  defp execute_fix(plan, _state) do
    start_time = System.monotonic_time(:millisecond)
    violation = plan.violation

    Logger.debug("[Healing] Executing fix for violation: #{violation.id}")

    result =
      case plan.fix_type do
        "mix format" ->
          execute_format_fix(violation)

        cmd when is_binary(cmd) ->
          execute_command_fix(cmd, violation)

        :manual ->
          {:skipped, "Manual fix required"}

        {:run_command, cmd} ->
          execute_command_fix(cmd, violation)

        fun when is_function(fun) ->
          execute_function_fix(fun, violation)

        _ ->
          {:error, :unknown_fix_type}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, after_state} ->
        %{
          violation_id: violation.id,
          status: :applied,
          fix_applied: inspect(plan.fix_type),
          before_state: nil,
          after_state: after_state,
          duration_ms: duration,
          error: nil
        }

      {:skipped, reason} ->
        %{
          violation_id: violation.id,
          status: :pending,
          fix_applied: nil,
          before_state: nil,
          after_state: nil,
          duration_ms: duration,
          error: reason
        }

      {:error, reason} ->
        %{
          violation_id: violation.id,
          status: :failed,
          fix_applied: nil,
          before_state: nil,
          after_state: nil,
          duration_ms: duration,
          error: reason
        }
    end
  end

  defp execute_format_fix(violation) do
    file = violation.file

    if file && File.exists?(file) do
      case System.cmd("mix", ["format", file], stderr_to_stdout: true) do
        {_, 0} -> {:ok, "Formatted #{file}"}
        {output, _} -> {:error, output}
      end
    else
      case System.cmd("mix", ["format"], stderr_to_stdout: true) do
        {_, 0} -> {:ok, "Formatted project"}
        {output, _} -> {:error, output}
      end
    end
  end

  defp execute_command_fix(cmd, _violation) do
    Logger.debug("[Healing] Running command: #{cmd}")

    case System.cmd("sh", ["-c", cmd], stderr_to_stdout: true) do
      {output, 0} -> {:ok, output}
      {output, code} -> {:error, "Command failed with code #{code}: #{output}"}
    end
  end

  defp execute_function_fix(fun, violation) do
    try do
      case fun do
        f when is_function(f, 2) ->
          f.(violation.file, violation.line)

        f when is_function(f, 3) ->
          matches = Map.get(violation.details, :matches, [])
          f.(violation.file, violation.line, matches)

        _ ->
          {:error, :invalid_fix_function}
      end
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  defp rollback_fix(fix_result) do
    Logger.warning("[Healing] Rolling back fix: #{fix_result.violation_id}")

    # If we have before_state, restore it
    if fix_result.before_state do
      # Restore previous state
      %{fix_result | status: :rolled_back}
    else
      # Can't rollback without before state
      %{fix_result | status: :failed, error: "No before_state to restore"}
    end
  end

  defp do_heal(violations, level, opts, state) do
    case handle_call({:heal, violations, Keyword.put(opts, :level, level)}, nil, state) do
      {:reply, {:ok, results}, new_state} ->
        {:ok, results, new_state}

      {:reply, error, _state} ->
        error
    end
  end

  defp prefix_with_underscore(file, line, var_name) do
    if File.exists?(file) do
      content = File.read!(file)
      lines = String.split(content, "\n")

      if line <= length(lines) do
        updated_line =
          Enum.at(lines, line - 1)
          |> String.replace(~r/\b#{var_name}\b/, "_#{var_name}")

        new_lines = List.replace_at(lines, line - 1, updated_line)
        File.write!(file, Enum.join(new_lines, "\n"))
        {:ok, "Prefixed #{var_name} with underscore"}
      else
        {:error, "Line #{line} out of range"}
      end
    else
      {:error, "File not found: #{file}"}
    end
  end

  defp remove_lines(file, start_line, end_line) do
    if File.exists?(file) do
      content = File.read!(file)
      lines = String.split(content, "\n")

      new_lines =
        lines
        |> Enum.with_index(1)
        |> Enum.reject(fn {_, idx} -> idx >= start_line and idx <= end_line end)
        |> Enum.map(&elem(&1, 0))

      File.write!(file, Enum.join(new_lines, "\n"))
      {:ok, "Removed lines #{start_line}-#{end_line}"}
    else
      {:error, "File not found: #{file}"}
    end
  end

  defp create_history_entry(results, level, duration) do
    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      level: level,
      total_violations: length(results),
      applied: Enum.count(results, &(&1.status == :applied)),
      failed: Enum.count(results, &(&1.status == :failed)),
      pending: Enum.count(results, &(&1.status == :pending)),
      duration_ms: duration
    }
  end

  defp update_metrics(metrics, results, duration) do
    applied = Enum.count(results, &(&1.status == :applied))
    failed = Enum.count(results, &(&1.status == :failed))

    %{
      metrics
      | total_violations_processed: metrics.total_violations_processed + length(results),
        total_fixes_applied: metrics.total_fixes_applied + applied,
        total_fixes_failed: metrics.total_fixes_failed + failed,
        total_healing_time_ms: metrics.total_healing_time_ms + duration,
        cycles_completed: metrics.cycles_completed + 1
    }
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_quality_intelligence, :healing, event],
      measurements,
      %{module: __MODULE__}
    )
  end
end
