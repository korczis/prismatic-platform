defmodule PrismaticKernel.Core.DecisionEngine do
  @moduledoc """
  Decision Engine for the Prismatic Self-Healing Kernel.

  This GenServer analyzes diagnostic results from the Health Monitor and makes
  intelligent decisions about which fixes to apply. It implements decision logic
  based on issue severity, confidence levels, operational mode, and historical
  success rates.

  ## Responsibilities

  - Analyze diagnostic results and identify root causes
  - Prioritize issues based on severity and impact
  - Generate fix recommendations with confidence scores
  - Create implementation plans with step-by-step instructions
  - Track decision history and success rates
  - Integrate with ADR system for decision documentation

  ## Decision Process

  1. **Issue Analysis**: Parse diagnostic results and categorize issues
  2. **Root Cause Analysis**: Identify underlying causes and dependencies
  3. **Solution Generation**: Create potential fix strategies
  4. **Risk Assessment**: Evaluate potential impact and success probability
  5. **Prioritization**: Rank solutions by effectiveness and safety
  6. **Plan Creation**: Generate detailed implementation steps

  ## Configuration

      config :prismatic_kernel, PrismaticKernel.Core.DecisionEngine,
        confidence_threshold: 0.7,
        max_concurrent_analyses: 5,
        decision_timeout: 30_000

  """

  use GenServer
  require Logger

  alias PrismaticKernel.Schemas.DiagnosticResult

  @type issue_severity :: :low | :medium | :high | :critical
  @type confidence_level :: float()  # 0.0 to 1.0
  @type fix_strategy :: :automated | :guided | :manual | :escalate

  @type decision :: %{
    operation_id: String.t(),
    issue_analysis: map(),
    root_causes: [String.t()],
    solution: map(),
    steps: [map()],
    confidence: confidence_level(),
    risk_level: issue_severity(),
    estimated_duration: non_neg_integer(),
    success_probability: float(),
    rollback_strategy: map()
  }

  @type analysis_context :: %{
    operation_id: String.t(),
    diagnostic_results: [DiagnosticResult.t()],
    mode: atom(),
    started_at: DateTime.t(),
    timeout_ref: reference() | nil
  }

  defstruct [
    :active_analyses,
    :decision_history,
    :success_rates,
    :confidence_threshold
  ]

  @type t :: %__MODULE__{
    active_analyses: map(),
    decision_history: [decision()],
    success_rates: map(),
    confidence_threshold: float()
  }

  ## Public API

  @doc """
  Starts the Decision Engine GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyzes diagnostic results and generates fix decisions.
  """
  @spec analyze_issues(pid(), String.t(), [DiagnosticResult.t()]) :: :ok
  def analyze_issues(pid, operation_id, diagnostic_results) do
    GenServer.cast(pid, {:analyze_issues, operation_id, diagnostic_results})
  end

  @doc """
  Gets the current analysis status for an operation.
  """
  @spec get_analysis_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_analysis_status(operation_id) do
    GenServer.call(__MODULE__, {:get_analysis_status, operation_id}, 30_000)
  end

  @doc """
  Gets decision history with optional filtering.
  """
  @spec get_decision_history(keyword()) :: [decision()]
  def get_decision_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_decision_history, opts}, 30_000)
  end

  @doc """
  Gets success rates for different issue types.
  """
  @spec get_success_rates() :: map()
  def get_success_rates do
    GenServer.call(__MODULE__, :get_success_rates, 30_000)
  end

  @doc """
  Updates the confidence threshold for decision making.
  """
  @spec set_confidence_threshold(float()) :: :ok
  def set_confidence_threshold(threshold) when threshold >= 0.0 and threshold <= 1.0 do
    GenServer.cast(__MODULE__, {:set_confidence_threshold, threshold})
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting PrismaticKernel Decision Engine")

    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.7)

    state = %__MODULE__{
      active_analyses: %{},
      decision_history: [],
      success_rates: load_success_rates(),
      confidence_threshold: confidence_threshold
    }

    Logger.info("Decision Engine started with confidence threshold: #{confidence_threshold}")
    {:ok, state}
  end

  @impl true
  def handle_cast({:analyze_issues, operation_id, diagnostic_results}, state) do
    Logger.info("Starting analysis for operation #{operation_id}")

    # Create analysis context
    timeout_ref = Process.send_after(self(), {:analysis_timeout, operation_id}, analysis_timeout())

    context = %{
      operation_id: operation_id,
      diagnostic_results: diagnostic_results,
      mode: get_operation_mode(operation_id),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      timeout_ref: timeout_ref
    }

    # Add to active analyses
    new_active = Map.put(state.active_analyses, operation_id, context)
    new_state = %{state | active_analyses: new_active}

    # Start analysis process
    Task.start(fn -> perform_analysis(operation_id, diagnostic_results, state.confidence_threshold) end)

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:set_confidence_threshold, threshold}, state) do
    Logger.info("Updated confidence threshold to #{threshold}")
    {:noreply, %{state | confidence_threshold: threshold}}
  end

  @impl true
  def handle_call({:get_analysis_status, operation_id}, _from, state) do
    case Map.get(state.active_analyses, operation_id) do
      nil -> {:reply, {:error, :not_found}, state}
      context -> {:reply, {:ok, context}, state}
    end
  end

  @impl true
  def handle_call({:get_decision_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)
    filtered_history = Enum.take(state.decision_history, limit)
    {:reply, filtered_history, state}
  end

  @impl true
  def handle_call(:get_success_rates, _from, state) do
    {:reply, state.success_rates, state}
  end

  @impl true
  def handle_info({:analysis_completed, operation_id, decision}, state) do
    case Map.get(state.active_analyses, operation_id) do
      nil ->
        Logger.warning("Received analysis result for unknown operation: #{operation_id}")
        {:noreply, state}

      context ->
        # Cancel timeout
        if context.timeout_ref, do: Process.cancel_timer(context.timeout_ref)

        # Remove from active analyses
        new_active = Map.delete(state.active_analyses, operation_id)

        # Add to decision history
        new_history = [decision | Enum.take(state.decision_history, 99)]

        new_state = %{state |
          active_analyses: new_active,
          decision_history: new_history
        }

        # Notify Kernel Core
        send(PrismaticKernel.Core.Kernel, {:operation_step_completed, operation_id, {:analysis_completed, decision}})

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_kernel, :decision, :completed],
          %{
            duration: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), context.started_at, :millisecond),
            confidence: decision.confidence
          },
          %{
            operation_id: operation_id,
            issue_count: length(context.diagnostic_results),
            risk_level: decision.risk_level
          }
        )

        Logger.info("Analysis completed for operation #{operation_id} with confidence #{decision.confidence}")
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:analysis_timeout, operation_id}, state) do
    case Map.get(state.active_analyses, operation_id) do
      nil ->
        {:noreply, state}

      _context ->
        Logger.warning("Analysis timed out for operation #{operation_id}")

        # Remove from active analyses
        new_active = Map.delete(state.active_analyses, operation_id)
        new_state = %{state | active_analyses: new_active}

        # Notify Kernel Core of timeout
        send(PrismaticKernel.Core.Kernel, {:operation_step_completed, operation_id, {:error, :analysis_timeout}})

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:analysis_failed, operation_id, reason}, state) do
    case Map.get(state.active_analyses, operation_id) do
      nil ->
        {:noreply, state}

      context ->
        Logger.error("Analysis failed for operation #{operation_id}: #{inspect(reason)}")

        # Cancel timeout
        if context.timeout_ref, do: Process.cancel_timer(context.timeout_ref)

        # Remove from active analyses
        new_active = Map.delete(state.active_analyses, operation_id)
        new_state = %{state | active_analyses: new_active}

        # Notify Kernel Core of failure
        send(PrismaticKernel.Core.Kernel, {:operation_step_completed, operation_id, {:error, reason}})

        {:noreply, new_state}
    end
  end

  ## Private Functions

  defp perform_analysis(operation_id, diagnostic_results, confidence_threshold) do
    try do
      Logger.debug("Performing analysis for operation #{operation_id}")

      # Step 1: Analyze issues and categorize them
      issue_analysis = analyze_diagnostic_results(diagnostic_results)

      # Step 2: Identify root causes
      root_causes = identify_root_causes(issue_analysis)

      # Step 3: Generate potential solutions
      solutions = generate_solutions(issue_analysis, root_causes)

      # Step 4: Evaluate and select best solution
      best_solution = select_best_solution(solutions, confidence_threshold)

      # Step 5: Create implementation plan
      implementation_steps = create_implementation_plan(best_solution, issue_analysis)

      # Step 6: Assess risks and create rollback strategy
      {risk_level, rollback_strategy} = assess_risks_and_rollback(best_solution, implementation_steps)

      # Step 7: Calculate confidence and success probability
      confidence = calculate_confidence(best_solution, issue_analysis)
      success_probability = estimate_success_probability(best_solution, issue_analysis)

      decision = %{
        operation_id: operation_id,
        issue_analysis: issue_analysis,
        root_causes: root_causes,
        solution: best_solution,
        steps: implementation_steps,
        confidence: confidence,
        risk_level: risk_level,
        estimated_duration: estimate_duration(implementation_steps),
        success_probability: success_probability,
        rollback_strategy: rollback_strategy
      }

      send(self(), {:analysis_completed, operation_id, decision})

    rescue
      error ->
        Logger.error("Analysis failed for operation #{operation_id}: #{inspect(error)}")
        send(self(), {:analysis_failed, operation_id, error})
    end
  end

  defp analyze_diagnostic_results(diagnostic_results) do
    diagnostic_results
    |> Enum.group_by(& &1.diagnostic_type)
    |> Enum.map(fn {type, results} ->
      {type, %{
        count: length(results),
        severity: determine_severity(results),
        details: Enum.map(results, & &1.details),
        recommendations: Enum.flat_map(results, fn r -> Map.get(r.recommendations, :actions, []) end)
      }}
    end)
    |> Map.new()
  end

  defp determine_severity(results) do
    scores = Enum.map(results, & &1.score)
    avg_score = Enum.sum(scores) / length(scores)

    cond do
      avg_score >= 90.0 -> :low
      avg_score >= 70.0 -> :medium
      avg_score >= 50.0 -> :high
      true -> :critical
    end
  end

  defp identify_root_causes(issue_analysis) do
    # Analyze patterns and dependencies between issues
    issue_analysis
    |> Enum.flat_map(fn {type, analysis} ->
      case type do
        "build" -> identify_build_root_causes(analysis)
        "test" -> identify_test_root_causes(analysis)
        "dependencies" -> identify_dependency_root_causes(analysis)
        "performance" -> identify_performance_root_causes(analysis)
        "quality" -> identify_quality_root_causes(analysis)
        _ -> ["unknown_issue_type"]
      end
    end)
    |> Enum.uniq()
  end

  defp identify_build_root_causes(analysis) do
    # Analyze build failures and identify common causes
    recommendations = analysis.recommendations

    cond do
      Enum.any?(recommendations, &String.contains?(&1, "dependency")) -> ["dependency_conflict", "missing_dependency"]
      Enum.any?(recommendations, &String.contains?(&1, "syntax")) -> ["syntax_error", "compilation_error"]
      Enum.any?(recommendations, &String.contains?(&1, "version")) -> ["version_mismatch", "compatibility_issue"]
      true -> ["build_configuration_issue"]
    end
  end

  defp identify_test_root_causes(analysis) do
    recommendations = analysis.recommendations

    cond do
      Enum.any?(recommendations, &String.contains?(&1, "timeout")) -> ["test_timeout", "performance_degradation"]
      Enum.any?(recommendations, &String.contains?(&1, "assertion")) -> ["logic_error", "data_inconsistency"]
      Enum.any?(recommendations, &String.contains?(&1, "setup")) -> ["test_environment_issue", "fixture_problem"]
      true -> ["test_implementation_issue"]
    end
  end

  defp identify_dependency_root_causes(analysis) do
    recommendations = analysis.recommendations

    cond do
      Enum.any?(recommendations, &String.contains?(&1, "outdated")) -> ["outdated_dependencies", "security_vulnerability"]
      Enum.any?(recommendations, &String.contains?(&1, "conflict")) -> ["dependency_conflict", "version_incompatibility"]
      Enum.any?(recommendations, &String.contains?(&1, "missing")) -> ["missing_dependency", "incomplete_installation"]
      true -> ["dependency_management_issue"]
    end
  end

  defp identify_performance_root_causes(analysis) do
    recommendations = analysis.recommendations

    cond do
      Enum.any?(recommendations, &String.contains?(&1, "memory")) -> ["memory_leak", "inefficient_memory_usage"]
      Enum.any?(recommendations, &String.contains?(&1, "cpu")) -> ["cpu_intensive_operation", "inefficient_algorithm"]
      Enum.any?(recommendations, &String.contains?(&1, "database")) -> ["database_performance", "query_optimization"]
      true -> ["general_performance_issue"]
    end
  end

  defp identify_quality_root_causes(analysis) do
    recommendations = analysis.recommendations

    cond do
      Enum.any?(recommendations, &String.contains?(&1, "complexity")) -> ["code_complexity", "refactoring_needed"]
      Enum.any?(recommendations, &String.contains?(&1, "duplication")) -> ["code_duplication", "design_issue"]
      Enum.any?(recommendations, &String.contains?(&1, "style")) -> ["code_style_violation", "formatting_issue"]
      true -> ["code_quality_issue"]
    end
  end

  defp generate_solutions(issue_analysis, root_causes) do
    # Generate multiple solution strategies based on root causes
    root_causes
    |> Enum.flat_map(&generate_solutions_for_cause(&1, issue_analysis))
    |> Enum.uniq_by(& &1.strategy)
  end

  defp generate_solutions_for_cause(root_cause, _issue_analysis) do
    case root_cause do
      "dependency_conflict" ->
        [%{
          strategy: :dependency_resolution,
          description: "Resolve dependency conflicts",
          actions: ["analyze_dependency_tree", "update_conflicting_dependencies", "test_compatibility"],
          complexity: :medium,
          impact: :high
        }]

      "syntax_error" ->
        [%{
          strategy: :syntax_fix,
          description: "Fix syntax and compilation errors",
          actions: ["identify_syntax_errors", "apply_syntax_fixes", "verify_compilation"],
          complexity: :low,
          impact: :high
        }]

      "test_timeout" ->
        [%{
          strategy: :test_optimization,
          description: "Optimize slow tests",
          actions: ["identify_slow_tests", "optimize_test_performance", "adjust_timeouts"],
          complexity: :medium,
          impact: :medium
        }]

      "memory_leak" ->
        [%{
          strategy: :memory_optimization,
          description: "Fix memory leaks and optimize usage",
          actions: ["profile_memory_usage", "fix_memory_leaks", "optimize_memory_allocation"],
          complexity: :high,
          impact: :high
        }]

      "code_complexity" ->
        [%{
          strategy: :refactoring,
          description: "Refactor complex code",
          actions: ["identify_complex_functions", "extract_methods", "simplify_logic"],
          complexity: :high,
          impact: :medium
        }]

      _ ->
        [%{
          strategy: :generic_fix,
          description: "Apply generic fix strategy",
          actions: ["analyze_issue", "apply_recommended_fix", "verify_resolution"],
          complexity: :medium,
          impact: :medium
        }]
    end
  end

  defp select_best_solution(solutions, confidence_threshold) do
    solutions
    |> Enum.map(&score_solution/1)
    |> Enum.filter(fn solution -> solution.confidence >= confidence_threshold end)
    |> Enum.max_by(& &1.score, fn -> List.first(solutions) end)
  end

  defp score_solution(solution) do
    # Score based on complexity, impact, and historical success
    complexity_score = case solution.complexity do
      :low -> 0.9
      :medium -> 0.7
      :high -> 0.5
    end

    impact_score = case solution.impact do
      :high -> 0.9
      :medium -> 0.7
      :low -> 0.5
    end

    # Historical success rate (mock for now)
    historical_score = 0.8

    confidence = (complexity_score + impact_score + historical_score) / 3
    score = confidence * impact_score

    solution
    |> Map.put(:confidence, confidence)
    |> Map.put(:score, score)
  end

  defp create_implementation_plan(solution, issue_analysis) do
    solution.actions
    |> Enum.with_index(1)
    |> Enum.map(fn {action, index} ->
      %{
        step: index,
        action: action,
        description: generate_step_description(action, issue_analysis),
        estimated_duration: estimate_step_duration(action),
        dependencies: [],
        validation: generate_validation_criteria(action)
      }
    end)
  end

  defp generate_step_description(action, _issue_analysis) do
    case action do
      "analyze_dependency_tree" -> "Analyze the dependency tree to identify conflicts"
      "update_conflicting_dependencies" -> "Update dependencies to resolve conflicts"
      "test_compatibility" -> "Run tests to verify compatibility"
      "identify_syntax_errors" -> "Scan code for syntax and compilation errors"
      "apply_syntax_fixes" -> "Apply automated syntax fixes"
      "verify_compilation" -> "Verify that code compiles successfully"
      _ -> "Execute #{action}"
    end
  end

  defp estimate_step_duration(action) do
    case action do
      "analyze_dependency_tree" -> 30_000  # 30 seconds
      "update_conflicting_dependencies" -> 120_000  # 2 minutes
      "test_compatibility" -> 180_000  # 3 minutes
      "identify_syntax_errors" -> 15_000  # 15 seconds
      "apply_syntax_fixes" -> 60_000  # 1 minute
      "verify_compilation" -> 45_000  # 45 seconds
      _ -> 60_000  # 1 minute default
    end
  end

  defp generate_validation_criteria(action) do
    case action do
      "verify_compilation" -> ["compilation_successful", "no_syntax_errors"]
      "test_compatibility" -> ["all_tests_pass", "no_dependency_conflicts"]
      "apply_syntax_fixes" -> ["syntax_errors_resolved", "code_compiles"]
      _ -> ["step_completed_successfully"]
    end
  end

  defp assess_risks_and_rollback(solution, implementation_steps) do
    risk_level = case solution.complexity do
      :low -> :low
      :medium -> :medium
      :high -> :high
    end

    rollback_strategy = %{
      enabled: true,
      automatic: risk_level in [:medium, :high],
      steps: generate_rollback_steps(implementation_steps),
      validation: ["system_functional", "no_regressions", "performance_maintained"]
    }

    {risk_level, rollback_strategy}
  end

  defp generate_rollback_steps(implementation_steps) do
    implementation_steps
    |> Enum.reverse()
    |> Enum.map(fn step ->
      %{
        step: step.step,
        action: "rollback_" <> step.action,
        description: "Rollback: " <> step.description
      }
    end)
  end

  defp calculate_confidence(solution, issue_analysis) do
    # Base confidence from solution scoring
    base_confidence = Map.get(solution, :confidence, 0.5)

    # Adjust based on issue complexity
    issue_count = Map.values(issue_analysis) |> Enum.map(& &1.count) |> Enum.sum()
    complexity_factor = max(0.1, 1.0 - (issue_count * 0.1))

    # Adjust based on severity
    severity_factor = case get_max_severity(issue_analysis) do
      :low -> 1.0
      :medium -> 0.9
      :high -> 0.8
      :critical -> 0.7
    end

    min(1.0, base_confidence * complexity_factor * severity_factor)
  end

  defp estimate_success_probability(solution, issue_analysis) do
    # Base probability from solution type
    base_probability = case solution.strategy do
      :syntax_fix -> 0.95
      :dependency_resolution -> 0.85
      :test_optimization -> 0.80
      :memory_optimization -> 0.70
      :refactoring -> 0.75
      _ -> 0.70
    end

    # Adjust based on issue severity
    severity_factor = case get_max_severity(issue_analysis) do
      :low -> 1.0
      :medium -> 0.9
      :high -> 0.8
      :critical -> 0.7
    end

    base_probability * severity_factor
  end

  defp get_max_severity(issue_analysis) do
    issue_analysis
    |> Map.values()
    |> Enum.map(& &1.severity)
    |> Enum.max_by(&severity_to_number/1, fn -> :low end)
  end

  defp severity_to_number(:low), do: 1
  defp severity_to_number(:medium), do: 2
  defp severity_to_number(:high), do: 3
  defp severity_to_number(:critical), do: 4

  defp estimate_duration(implementation_steps) do
    implementation_steps
    |> Enum.map(& &1.estimated_duration)
    |> Enum.sum()
  end

  defp get_operation_mode(_operation_id) do
    # In a real implementation, this would query the operation from the database
    # For now, return the current kernel mode
    PrismaticKernel.mode()
  end

  defp load_success_rates do
    # In a real implementation, this would load from database or cache
    # For now, return default success rates
    %{
      "dependency_resolution" => 0.85,
      "syntax_fix" => 0.95,
      "test_optimization" => 0.80,
      "memory_optimization" => 0.70,
      "refactoring" => 0.75,
      "generic_fix" => 0.70
    }
  end

  defp analysis_timeout do
    Application.get_env(:prismatic_kernel, :decision_timeout, 30_000)
  end
end
