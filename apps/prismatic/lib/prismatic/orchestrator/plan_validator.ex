defmodule Prismatic.Orchestrator.PlanValidator do
  @moduledoc """
  Plan validation API for pre-flight checks before orchestrator execution.

  Provides comprehensive validation of job execution plans including:
  - Dependency cycle detection
  - Resource requirement estimation
  - Plan feasibility assessment
  - Validation error reporting

  ## Features

  - **Pre-Flight Checks** - Validate plan before execution
  - **Cycle Detection** - Identify circular dependencies
  - **Resource Estimation** - Estimate memory, CPU, time requirements
  - **Feasibility Analysis** - Assess if plan can execute successfully
  - **Detailed Error Reporting** - Actionable validation errors

  ## Usage

      # Validate execution plan
      {:ok, validation} = PlanValidator.validate_plan(jobs)

      # Check specific validations
      {:ok, :valid} = PlanValidator.check_dependencies(jobs)
      {:ok, estimate} = PlanValidator.estimate_resources(jobs)
      {:ok, :feasible} = PlanValidator.assess_feasibility(jobs)

      # Get validation report
      report = PlanValidator.validation_report(jobs)
  """

  alias Prismatic.Orchestrator.{Job, DAGRenderer}

  @type validation_result :: %{
          valid: boolean(),
          errors: [validation_error()],
          warnings: [validation_warning()],
          resource_estimate: resource_estimate(),
          feasibility: :feasible | :marginal | :infeasible,
          metadata: map()
        }

  @type validation_error :: %{
          type: atom(),
          severity: :error | :critical,
          message: String.t(),
          affected_jobs: [String.t()]
        }

  @type validation_warning :: %{
          type: atom(),
          severity: :warning | :info,
          message: String.t(),
          recommendation: String.t()
        }

  @type resource_estimate :: %{
          estimated_duration_ms: non_neg_integer(),
          estimated_memory_mb: non_neg_integer(),
          estimated_cpu_cores: float(),
          max_parallel_jobs: non_neg_integer(),
          total_jobs: non_neg_integer()
        }

  @doc """
  Validate an execution plan comprehensively.

  Performs all validation checks and returns detailed results.

  ## Parameters

  - `jobs` - List of Job structs forming the execution plan

  ## Returns

  `{:ok, validation_result()}` - Comprehensive validation results

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{})
      iex> job2 = Prismatic.Orchestrator.Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      iex> {:ok, validation} = PlanValidator.validate_plan([job1, job2])
      iex> validation.valid
      true
      iex> validation.errors
      []
      iex> validation.feasibility
      :feasible
  """
  @spec validate_plan([Job.t()]) :: {:ok, validation_result()}
  def validate_plan(jobs) when is_list(jobs) do
    errors = []
    warnings = []

    # Check 1: Dependency validation
    {dep_errors, dep_warnings} = validate_dependencies(jobs)
    errors = errors ++ dep_errors
    warnings = warnings ++ dep_warnings

    # Check 2: Job structure validation
    {struct_errors, struct_warnings} = validate_job_structures(jobs)
    errors = errors ++ struct_errors
    warnings = warnings ++ struct_warnings

    # Check 3: Resource estimation
    resource_estimate = estimate_resources(jobs)

    # Check 4: Feasibility assessment
    {:ok, feasibility} = assess_feasibility(jobs, resource_estimate)

    # Check 5: Parallelism analysis
    {parallel_errors, parallel_warnings} = validate_parallelism(jobs)
    errors = errors ++ parallel_errors
    warnings = warnings ++ parallel_warnings

    # Build result
    validation = %{
      valid: Enum.empty?(errors),
      errors: errors,
      warnings: warnings,
      resource_estimate: resource_estimate,
      feasibility: feasibility,
      metadata: %{
        total_jobs: Enum.count(jobs),
        validation_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        validator_version: "1.0.0"
      }
    }

    {:ok, validation}
  end

  @doc """
  Check dependency integrity.

  Validates that all dependencies are satisfied and no cycles exist.

  ## Parameters

  - `jobs` - List of Job structs

  ## Returns

  `:ok` - Dependencies valid
  `{:error, reason}` - Dependency validation failed

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{})
      iex> job2 = Prismatic.Orchestrator.Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      iex> PlanValidator.check_dependencies([job1, job2])
      {:ok, :valid}

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{}, dependencies: ["nonexistent"])
      iex> {:error, reason} = PlanValidator.check_dependencies([job1])
      iex> reason
      {:missing_dependencies, ["nonexistent"]}
  """
  @spec check_dependencies([Job.t()]) :: {:ok, :valid} | {:error, term()}
  def check_dependencies(jobs) when is_list(jobs) do
    job_ids = MapSet.new(jobs, & &1.id)

    # Check for missing dependencies
    missing_deps =
      jobs
      |> Enum.flat_map(fn job ->
        (job.dependencies || [])
        |> Enum.reject(&MapSet.member?(job_ids, &1))
      end)
      |> Enum.uniq()

    # Check for cycles
    cycle_check = DAGRenderer.detect_cycles(jobs)

    cond do
      Enum.any?(missing_deps) ->
        {:error, {:missing_dependencies, missing_deps}}

      match?({:error, _}, cycle_check) ->
        {:error, :cycle_detected}

      true ->
        {:ok, :valid}
    end
  end

  @doc """
  Estimate resource requirements for plan execution.

  ## Parameters

  - `jobs` - List of Job structs

  ## Returns

  Resource estimate map.

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{})
      iex> job2 = Prismatic.Orchestrator.Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      iex> estimate = PlanValidator.estimate_resources([job1, job2])
      iex> is_integer(estimate.estimated_duration_ms)
      true
      iex> is_integer(estimate.total_jobs)
      true
      iex> estimate.total_jobs
      2
  """
  @spec estimate_resources([Job.t()]) :: resource_estimate()
  def estimate_resources(jobs) when is_list(jobs) do
    # Get execution levels for parallelism analysis
    {:ok, levels} = DAGRenderer.get_execution_levels(jobs)

    max_parallel = levels |> Map.values() |> Enum.map(&Enum.count/1) |> Enum.max(fn -> 0 end)

    # Estimate duration based on job types and levels
    estimated_duration = estimate_duration(jobs, levels)

    # Estimate memory based on job types
    estimated_memory = estimate_memory(jobs)

    # Estimate CPU based on parallelism
    estimated_cpu = estimate_cpu(max_parallel, jobs)

    %{
      estimated_duration_ms: estimated_duration,
      estimated_memory_mb: estimated_memory,
      estimated_cpu_cores: estimated_cpu,
      max_parallel_jobs: max_parallel,
      total_jobs: Enum.count(jobs)
    }
  end

  @doc """
  Assess plan feasibility.

  ## Parameters

  - `jobs` - List of Job structs
  - `resource_estimate` - Resource estimate (optional)

  ## Returns

  `:feasible` - Plan can execute successfully
  `:marginal` - Plan may have resource constraints
  `:infeasible` - Plan likely to fail due to resource limits

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{})
      iex> PlanValidator.assess_feasibility([job1])
      {:ok, :feasible}
  """
  @spec assess_feasibility([Job.t()], resource_estimate() | nil) ::
          {:ok, :feasible | :marginal | :infeasible}
  def assess_feasibility(jobs, resource_estimate \\ nil) when is_list(jobs) do
    estimate = resource_estimate || estimate_resources(jobs)

    # Feasibility thresholds
    # 10 minutes
    max_duration_ms = 600_000
    # 4GB
    max_memory_mb = 4096
    max_cpu_cores = 16.0

    feasible =
      estimate.estimated_duration_ms <= max_duration_ms and
        estimate.estimated_memory_mb <= max_memory_mb and
        estimate.estimated_cpu_cores <= max_cpu_cores

    marginal =
      estimate.estimated_duration_ms <= max_duration_ms * 1.5 and
        estimate.estimated_memory_mb <= max_memory_mb * 1.5 and
        estimate.estimated_cpu_cores <= max_cpu_cores * 1.5

    result =
      cond do
        feasible -> :feasible
        marginal -> :marginal
        true -> :infeasible
      end

    {:ok, result}
  end

  @doc """
  Generate validation report.

  ## Parameters

  - `jobs` - List of Job structs

  ## Returns

  Human-readable validation report string.

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{})
      iex> report = PlanValidator.validation_report([job1])
      iex> String.contains?(report, "Validation Report")
      true
  """
  @spec validation_report([Job.t()]) :: String.t()
  def validation_report(jobs) when is_list(jobs) do
    {:ok, validation} = validate_plan(jobs)

    lines = []

    # Header
    lines = lines ++ ["=" <> String.duplicate("=", 70)]
    lines = lines ++ ["  EXECUTION PLAN VALIDATION REPORT"]
    lines = lines ++ ["=" <> String.duplicate("=", 70)]
    lines = lines ++ [""]

    # Status
    status_icon = if validation.valid, do: "✓", else: "✗"
    status_text = if validation.valid, do: "VALID", else: "INVALID"
    lines = lines ++ ["Status: #{status_icon} #{status_text}"]

    lines =
      lines ++ ["Timestamp: #{DateTime.to_string(validation.metadata.validation_timestamp)}"]

    lines = lines ++ [""]

    # Errors
    lines =
      if Enum.any?(validation.errors) do
        error_section = ["ERRORS (#{Enum.count(validation.errors)}):"]

        error_lines =
          Enum.map(validation.errors, fn error ->
            "  [#{error.severity}] #{error.type}: #{error.message}"
          end)

        lines ++ error_section ++ error_lines ++ [""]
      else
        lines
      end

    # Warnings
    lines =
      if Enum.any?(validation.warnings) do
        warning_section = ["WARNINGS (#{Enum.count(validation.warnings)}):"]

        warning_lines =
          Enum.map(validation.warnings, fn warning ->
            "  [#{warning.severity}] #{warning.type}: #{warning.message}"
          end)

        lines ++ warning_section ++ warning_lines ++ [""]
      else
        lines
      end

    # Resource Estimate
    lines = lines ++ ["RESOURCE ESTIMATE:"]
    est = validation.resource_estimate
    lines = lines ++ ["  Duration: #{format_duration(est.estimated_duration_ms)}"]
    lines = lines ++ ["  Memory: #{est.estimated_memory_mb} MB"]
    lines = lines ++ ["  CPU Cores: #{Float.round(est.estimated_cpu_cores, 1)}"]
    lines = lines ++ ["  Max Parallel Jobs: #{est.max_parallel_jobs}"]
    lines = lines ++ ["  Total Jobs: #{est.total_jobs}"]
    lines = lines ++ [""]

    # Feasibility
    {feasibility, feasibility_icon} =
      case validation.feasibility do
        :feasible -> {:feasible, "✓"}
        :marginal -> {:marginal, "⚠"}
        :infeasible -> {:infeasible, "✗"}
        _ -> {:unknown, "?"}
      end

    lines = lines ++ ["FEASIBILITY: #{feasibility_icon} #{String.upcase(to_string(feasibility))}"]
    lines = lines ++ [""]

    # Footer
    lines = lines ++ ["=" <> String.duplicate("=", 70)]

    Enum.join(lines, "\n")
  end

  # === Private Implementation ===

  @spec validate_dependencies([Job.t()]) :: {[validation_error()], [validation_warning()]}
  defp validate_dependencies(jobs) do
    errors = []
    warnings = []

    # Check for cycles
    case DAGRenderer.detect_cycles(jobs) do
      {:error, {:cycle_detected, cycle_jobs}} ->
        error = %{
          type: :cycle_detected,
          severity: :critical,
          message: "Circular dependency detected in execution plan",
          affected_jobs: cycle_jobs
        }

        {[error | errors], warnings}

      :ok ->
        # Check for missing dependencies
        job_ids = MapSet.new(jobs, & &1.id)

        missing_deps =
          jobs
          |> Enum.flat_map(fn job ->
            (job.dependencies || [])
            |> Enum.reject(&MapSet.member?(job_ids, &1))
            |> Enum.map(fn dep -> {job.id, dep} end)
          end)

        case missing_deps do
          [] ->
            {errors, warnings}

          deps ->
            error = %{
              type: :missing_dependencies,
              severity: :error,
              message: "Jobs reference non-existent dependencies",
              affected_jobs: Enum.map(deps, fn {job_id, _dep} -> job_id end)
            }

            {[error | errors], warnings}
        end
    end
  end

  @spec validate_job_structures([Job.t()]) :: {[validation_error()], [validation_warning()]}
  defp validate_job_structures(jobs) do
    errors = []
    warnings = []

    # Validate each job structure
    {job_errors, job_warnings} =
      Enum.reduce(jobs, {[], []}, fn job, {errs, warns} ->
        case Job.validate(job) do
          :ok ->
            {errs, warns}

          {:error, reason} ->
            error = %{
              type: :invalid_job_structure,
              severity: :error,
              message: "Job validation failed: #{inspect(reason)}",
              affected_jobs: [job.id]
            }

            {[error | errs], warns}
        end
      end)

    {errors ++ job_errors, warnings ++ job_warnings}
  end

  @spec validate_parallelism([Job.t()]) :: {[validation_error()], [validation_warning()]}
  defp validate_parallelism(jobs) do
    errors = []
    warnings = []

    {:ok, levels} = DAGRenderer.get_execution_levels(jobs)
    max_parallel = levels |> Map.values() |> Enum.map(&Enum.count/1) |> Enum.max(fn -> 0 end)

    # Warn if too many parallel jobs
    warnings =
      if max_parallel > 50 do
        warning = %{
          type: :high_parallelism,
          severity: :warning,
          message: "Plan has #{max_parallel} jobs in parallel. Consider reducing parallelism.",
          recommendation: "Split into smaller batches or increase concurrency limits"
        }

        [warning | warnings]
      else
        warnings
      end

    # Warn if no parallelism
    job_count = Enum.count(jobs)

    warnings =
      if max_parallel == 1 and job_count > 3 do
        warning = %{
          type: :low_parallelism,
          severity: :info,
          message: "Plan has no parallelism. Execution will be fully sequential.",
          recommendation: "Consider restructuring to enable parallel execution"
        }

        [warning | warnings]
      else
        warnings
      end

    {errors, warnings}
  end

  @spec estimate_duration([Job.t()], map()) :: non_neg_integer()
  defp estimate_duration(_jobs, levels) do
    # Estimate duration per job type (milliseconds)
    type_durations = %{
      ir_execution: 15_000,
      pvm_execution: 10_000,
      hybrid_execution: 25_000,
      blackboard_operation: 2_000,
      knowledge_saver: 5_000
    }

    # Calculate critical path duration (sum of longest chain)
    level_count = map_size(levels)

    # Estimate per level (max duration in that level)
    level_durations =
      Enum.map(0..(level_count - 1), fn level ->
        level_jobs = Map.get(levels, level, [])

        level_jobs
        |> Enum.map(fn job ->
          Map.get(type_durations, job.type, 10_000)
        end)
        |> Enum.max(fn -> 0 end)
      end)

    Enum.sum(level_durations)
  end

  @spec estimate_memory([Job.t()]) :: non_neg_integer()
  defp estimate_memory(jobs) do
    # Estimate memory per job type (MB)
    type_memory = %{
      ir_execution: 256,
      pvm_execution: 128,
      hybrid_execution: 384,
      blackboard_operation: 64,
      knowledge_saver: 128
    }

    # Base memory
    base_memory = 512

    # Sum memory for all jobs (assuming some will run in parallel)
    job_memory =
      jobs
      |> Enum.map(fn job -> Map.get(type_memory, job.type, 128) end)
      |> Enum.sum()

    # Scale down for parallelism (not all jobs run simultaneously)
    scaled_memory = div(job_memory, 2)

    base_memory + scaled_memory
  end

  @spec estimate_cpu(non_neg_integer(), [Job.t()]) :: float()
  defp estimate_cpu(max_parallel, jobs) do
    # Estimate CPU per job type (cores)
    type_cpu = %{
      ir_execution: 1.0,
      pvm_execution: 0.5,
      hybrid_execution: 1.5,
      blackboard_operation: 0.25,
      knowledge_saver: 0.5
    }

    # Average CPU per job
    job_count = Enum.count(jobs)

    avg_cpu =
      jobs
      |> Enum.map(fn job -> Map.get(type_cpu, job.type, 0.5) end)
      |> Enum.sum()
      |> Kernel./(job_count)

    # Multiply by max parallel jobs
    max_parallel * avg_cpu
  end

  @spec format_duration(non_neg_integer()) :: String.t()
  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}min"

  # === Optimization Suggestions (Phase 2) ===

  @type optimization_suggestion :: %{
          type: atom(),
          priority: :low | :medium | :high | :critical,
          description: String.t(),
          impact: String.t(),
          implementation: String.t(),
          estimated_improvement: String.t()
        }

  @doc """
  Generate optimization suggestions for execution plan.

  Analyzes the plan and suggests improvements for:
  - Resource efficiency
  - Execution parallelism
  - Dependency optimization
  - Memory usage reduction
  - Duration improvements

  ## Parameters

  - `jobs` - List of Job structs
  - `opts` - Options
    - `:min_priority` - Minimum priority to include (default: :low)
    - `:categories` - Specific optimization categories to analyze (default: :all)

  ## Returns

  `{:ok, [optimization_suggestion()]}` - List of optimization suggestions

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> jobs = [
      ...>   Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{}),
      ...>   Prismatic.Orchestrator.Job.new(session.id, 2, :ir_execution, %{}),
      ...>   Prismatic.Orchestrator.Job.new(session.id, 3, :ir_execution, %{})
      ...> ]
      iex> {:ok, suggestions} = PlanValidator.suggest_optimizations(jobs)
      iex> is_list(suggestions)
      true
  """
  @spec suggest_optimizations([Job.t()], keyword()) ::
          {:ok, [optimization_suggestion()]}
  def suggest_optimizations(jobs, opts \\ []) when is_list(jobs) do
    min_priority = Keyword.get(opts, :min_priority, :low)

    # Collect optimization suggestions from multiple analyzers
    suggestions = []

    # Analyze parallelism opportunities
    suggestions = suggestions ++ analyze_parallelism_optimizations(jobs)

    # Analyze resource usage
    suggestions = suggestions ++ analyze_resource_optimizations(jobs)

    # Analyze dependency structure
    suggestions = suggestions ++ analyze_dependency_optimizations(jobs)

    # Analyze job batching opportunities
    suggestions = suggestions ++ analyze_batching_optimizations(jobs)

    # Filter by priority
    filtered_suggestions =
      suggestions
      |> Enum.filter(fn suggestion ->
        priority_level(suggestion.priority) >= priority_level(min_priority)
      end)
      |> Enum.sort_by(fn suggestion -> priority_level(suggestion.priority) end, :desc)

    {:ok, filtered_suggestions}
  end

  # === Private Optimization Analyzers ===

  @spec analyze_parallelism_optimizations([Job.t()]) :: [optimization_suggestion()]
  defp analyze_parallelism_optimizations(jobs) do
    {:ok, levels} = DAGRenderer.get_execution_levels(jobs)
    suggestions = []

    # Check for under-utilized parallelism
    sequential_chains = find_sequential_chains(jobs, levels)

    chain_count = Enum.count(sequential_chains)

    suggestions =
      if chain_count > 3 do
        [
          %{
            type: :increase_parallelism,
            priority: :high,
            description:
              "Found #{chain_count} sequential chains that could be parallelized",
            impact:
              "Could reduce execution time by ~#{calculate_parallelism_savings(sequential_chains)}%",
            implementation:
              "Review job dependencies and remove unnecessary sequential constraints",
            estimated_improvement: "30-50% duration reduction"
          }
          | suggestions
        ]
      else
        suggestions
      end

    # Check for over-parallelization
    max_parallel = levels |> Map.values() |> Enum.map(&Enum.count/1) |> Enum.max(fn -> 0 end)

    suggestions =
      if max_parallel > 30 do
        [
          %{
            type: :reduce_parallelism,
            priority: :medium,
            description:
              "Plan has #{max_parallel} jobs in parallel, may cause resource contention",
            impact: "Could improve stability and reduce memory pressure",
            implementation: "Consider batching or staged execution",
            estimated_improvement: "20-30% memory reduction"
          }
          | suggestions
        ]
      else
        suggestions
      end

    suggestions
  end

  @spec analyze_resource_optimizations([Job.t()]) :: [optimization_suggestion()]
  defp analyze_resource_optimizations(jobs) do
    estimate = estimate_resources(jobs)
    suggestions = []

    # Memory optimization
    suggestions =
      if estimate.estimated_memory_mb > 2048 do
        [
          %{
            type: :optimize_memory,
            priority: :high,
            description:
              "Estimated memory usage (#{estimate.estimated_memory_mb}MB) exceeds recommended limit",
            impact: "Reduce risk of OOM errors and improve stability",
            implementation: "Consider streaming data, reducing batch sizes, or staging execution",
            estimated_improvement: "40-60% memory reduction"
          }
          | suggestions
        ]
      else
        suggestions
      end

    # Duration optimization
    suggestions =
      if estimate.estimated_duration_ms > 300_000 do
        [
          %{
            type: :optimize_duration,
            priority: :medium,
            description:
              "Estimated duration (#{format_duration(estimate.estimated_duration_ms)}) is long",
            impact: "Improve user experience with faster results",
            implementation:
              "Increase parallelism, optimize job types, or cache intermediate results",
            estimated_improvement: "20-40% duration reduction"
          }
          | suggestions
        ]
      else
        suggestions
      end

    suggestions
  end

  @spec analyze_dependency_optimizations([Job.t()]) :: [optimization_suggestion()]
  defp analyze_dependency_optimizations(jobs) do
    suggestions = []

    # Find jobs with many dependencies
    high_dep_jobs =
      jobs
      |> Enum.filter(fn job ->
        Enum.count(job.dependencies || []) > 5
      end)

    suggestions =
      if Enum.any?(high_dep_jobs) do
        high_dep_count = Enum.count(high_dep_jobs)

        [
          %{
            type: :simplify_dependencies,
            priority: :medium,
            description: "Found #{high_dep_count} jobs with >5 dependencies",
            impact: "Simplify dependency graph for better maintainability",
            implementation: "Consider introducing aggregation jobs to reduce fan-in",
            estimated_improvement: "Improved graph clarity"
          }
          | suggestions
        ]
      else
        suggestions
      end

    # Find redundant dependency paths
    redundant_deps = find_redundant_dependencies(jobs)

    suggestions =
      if Enum.any?(redundant_deps) do
        redundant_count = Enum.count(redundant_deps)

        [
          %{
            type: :remove_redundant_dependencies,
            priority: :low,
            description: "Found #{redundant_count} redundant dependency relationships",
            impact: "Simplify dependency graph",
            implementation: "Remove transitive dependencies that are implied by other paths",
            estimated_improvement: "Cleaner dependency graph"
          }
          | suggestions
        ]
      else
        suggestions
      end

    suggestions
  end

  @spec analyze_batching_optimizations([Job.t()]) :: [optimization_suggestion()]
  defp analyze_batching_optimizations(jobs) do
    suggestions = []

    # Find jobs of same type that could be batched
    job_type_counts =
      jobs
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, type_jobs} -> {type, Enum.count(type_jobs)} end)
      |> Enum.filter(fn {_type, count} -> count > 5 end)

    suggestions =
      if Enum.any?(job_type_counts) do
        {type, count} = hd(job_type_counts)

        [
          %{
            type: :enable_batching,
            priority: :medium,
            description: "Found #{count} jobs of type :#{type} that could be batched",
            impact: "Reduce overhead and improve throughput",
            implementation: "Implement batch processing for :#{type} jobs",
            estimated_improvement: "15-25% throughput increase"
          }
          | suggestions
        ]
      else
        suggestions
      end

    suggestions
  end

  # === Helper Functions ===

  @spec priority_level(atom()) :: integer()
  defp priority_level(:critical), do: 4
  defp priority_level(:high), do: 3
  defp priority_level(:medium), do: 2
  defp priority_level(:low), do: 1

  @spec find_sequential_chains([Job.t()], map()) :: [[Job.t()]]
  defp find_sequential_chains(_jobs, levels) do
    # Find chains where jobs execute sequentially (each level has only 1 job)
    levels
    |> Enum.filter(fn {_level, level_jobs} -> Enum.count(level_jobs) == 1 end)
    |> Enum.map(fn {_level, level_jobs} -> hd(level_jobs) end)
    |> chunk_consecutive_jobs()
  end

  @spec chunk_consecutive_jobs([Job.t()]) :: [[Job.t()]]
  defp chunk_consecutive_jobs(jobs) do
    jobs
    |> Enum.chunk_by(fn job -> Enum.any?(job.dependencies || []) end)
    |> Enum.filter(fn chunk -> Enum.count(chunk) > 2 end)
  end

  @spec calculate_parallelism_savings([[Job.t()]]) :: integer()
  defp calculate_parallelism_savings(chains) do
    # Estimate percentage savings from parallelizing sequential chains
    total_sequential = chains |> Enum.map(&Enum.count/1) |> Enum.sum()
    min(total_sequential * 10, 70)
  end

  @spec find_redundant_dependencies([Job.t()]) :: [{String.t(), String.t()}]
  defp find_redundant_dependencies(jobs) do
    job_map = Map.new(jobs, fn job -> {job.id, job} end)

    jobs
    |> Enum.flat_map(fn job ->
      deps = job.dependencies || []

      # Find transitive dependencies
      transitive = find_transitive_dependencies(job, job_map, MapSet.new())

      # Find direct dependencies that are also transitive
      deps
      |> Enum.filter(fn dep -> MapSet.member?(transitive, dep) end)
      |> Enum.map(fn dep -> {job.id, dep} end)
    end)
  end

  @spec find_transitive_dependencies(Job.t(), map(), MapSet.t()) :: MapSet.t()
  defp find_transitive_dependencies(job, job_map, visited) do
    if MapSet.member?(visited, job.id) do
      MapSet.new()
    else
      new_visited = MapSet.put(visited, job.id)
      direct_deps = job.dependencies || []

      # Get dependencies of dependencies
      direct_deps
      |> Enum.reduce(MapSet.new(), fn dep_id, acc ->
        case Map.get(job_map, dep_id) do
          nil ->
            acc

          dep_job ->
            transitive = find_transitive_dependencies(dep_job, job_map, new_visited)
            MapSet.union(acc, transitive)
        end
      end)
    end
  end
end
