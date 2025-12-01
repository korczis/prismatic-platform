defmodule Prismatic.Orchestration.Workflow.Scheduler do
  @moduledoc """
  DAG-based workflow scheduler for execution planning.

  Converts validated workflows into executable plans with dependency-aware
  job scheduling, parallel execution groups, and conditional branching support.

  ## Execution Plan

  An execution plan represents a workflow ready for execution:
  - Topologically sorted jobs respecting dependencies
  - Parallel execution groups for independent jobs
  - Conditional branching logic (if/else/switch)
  - Job status tracking for dependency satisfaction
  - Progress monitoring for real-time status

  ## Workflow Execution States

  Jobs progress through states:
  - `:pending` - Waiting for dependencies
  - `:ready` - Dependencies satisfied, ready to run
  - `:running` - Currently executing
  - `:completed` - Successfully finished
  - `:failed` - Execution failed
  - `:skipped` - Conditional execution skipped

  ## Usage

      # Create execution plan from validated workflow
      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      # Get jobs ready to execute
      ready_jobs = Scheduler.get_ready_jobs(plan)

      # Mark job as complete
      updated_plan = Scheduler.mark_job_complete(plan, "dns_lookup")

      # Check if workflow complete
      true = Scheduler.is_execution_complete?(plan)

  """

  alias Prismatic.Orchestration.Workflow.{DSL, Validator}

  require Logger

  @type execution_plan :: %{
          workflow: DSL.workflow(),
          execution_order: [String.t()],
          dependency_graph: %{String.t() => [String.t()]},
          parallel_groups: [%{group: String.t(), jobs: [String.t()], strategy: atom()}],
          job_states: %{String.t() => job_state()},
          completed_jobs: MapSet.t(),
          failed_jobs: MapSet.t(),
          skipped_jobs: MapSet.t(),
          started_at: DateTime.t() | nil,
          metadata: map()
        }

  @type job_state :: :pending | :ready | :running | :completed | :failed | :skipped

  @doc """
  Create execution plan from validated workflow.

  Uses topological sort to determine execution order and identifies
  parallel execution groups.

  Returns `{:ok, execution_plan}` or `{:error, reason}`.
  """
  @spec create_execution_plan(DSL.workflow()) :: {:ok, execution_plan()} | {:error, term()}
  def create_execution_plan(%{jobs: jobs} = workflow) do
    # Extract dependency graph
    graph = build_dependency_graph(jobs)

    # Get topologically sorted execution order
    case Validator.topological_sort(graph) do
      {:ok, execution_order} ->
        # Initialize job states
        job_states = Enum.into(jobs, %{}, fn %{id: id} -> {id, :pending} end)

        # Identify parallel groups from workflow definition
        parallel_groups = Map.get(workflow, :parallel, [])

        plan = %{
          workflow: workflow,
          execution_order: execution_order,
          dependency_graph: graph,
          parallel_groups: parallel_groups,
          job_states: job_states,
          completed_jobs: MapSet.new(),
          failed_jobs: MapSet.new(),
          skipped_jobs: MapSet.new(),
          started_at: nil,
          metadata: %{
            total_jobs: length(jobs),
            estimated_duration_ms: estimate_duration(workflow, execution_order)
          }
        }

        {:ok, plan}

      {:error, :cycle_detected} ->
        {:error, "Circular dependency detected in workflow"}
    end
  end

  @doc """
  Get jobs ready to execute (dependencies satisfied).

  Returns list of job definitions for jobs in :pending state
  whose dependencies are all complete.

  ## Example

      ready_jobs = Scheduler.get_ready_jobs(plan)
      # => [%{id: "dns_lookup", agent: "osint-dns-specialist", ...}]

  """
  @spec get_ready_jobs(execution_plan()) :: [DSL.job()]
  def get_ready_jobs(%{} = plan) do
    plan.workflow.jobs
    |> Enum.filter(fn job ->
      job_state = Map.get(plan.job_states, job.id)

      # Job must be pending
      job_state == :pending and dependencies_satisfied?(job, plan)
    end)
  end

  @doc """
  Mark job as running.

  Updates job state to :running and records start time.
  """
  @spec mark_job_running(execution_plan(), String.t()) :: execution_plan()
  def mark_job_running(%{} = plan, job_id) when is_binary(job_id) do
    updated_states = Map.put(plan.job_states, job_id, :running)

    %{
      plan
      | job_states: updated_states,
        started_at: plan.started_at || DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Mark job as complete.

  Updates job state to :completed, adds to completed set,
  and potentially makes dependent jobs ready.

  ## Example

      updated_plan = Scheduler.mark_job_complete(plan, "dns_lookup")
      # Dependent jobs like "ssl_certificate" may now be ready

  """
  @spec mark_job_complete(execution_plan(), String.t()) :: execution_plan()
  def mark_job_complete(%{} = plan, job_id) when is_binary(job_id) do
    updated_states = Map.put(plan.job_states, job_id, :completed)
    updated_completed = MapSet.put(plan.completed_jobs, job_id)

    Logger.debug(
      "Job #{job_id} completed. Total completed: #{MapSet.size(updated_completed)}/#{plan.metadata.total_jobs}"
    )

    %{plan | job_states: updated_states, completed_jobs: updated_completed}
  end

  @doc """
  Mark job as failed.

  Updates job state to :failed and adds to failed set.

  ## Example

      updated_plan = Scheduler.mark_job_failed(plan, "whois_query", "Connection timeout")

  """
  @spec mark_job_failed(execution_plan(), String.t(), String.t()) :: execution_plan()
  def mark_job_failed(%{} = plan, job_id, reason) when is_binary(job_id) do
    updated_states = Map.put(plan.job_states, job_id, :failed)
    updated_failed = MapSet.put(plan.failed_jobs, job_id)

    Logger.warning("Job #{job_id} failed: #{reason}")

    %{plan | job_states: updated_states, failed_jobs: updated_failed}
  end

  @doc """
  Mark job as skipped (conditional execution).

  Updates job state to :skipped for jobs that don't meet conditions.

  ## Example

      updated_plan = Scheduler.mark_job_skipped(plan, "optional_enrichment")

  """
  @spec mark_job_skipped(execution_plan(), String.t()) :: execution_plan()
  def mark_job_skipped(%{} = plan, job_id) when is_binary(job_id) do
    updated_states = Map.put(plan.job_states, job_id, :skipped)
    updated_skipped = MapSet.put(plan.skipped_jobs, job_id)

    Logger.debug("Job #{job_id} skipped due to condition not met")

    %{plan | job_states: updated_states, skipped_jobs: updated_skipped}
  end

  @doc """
  Check if workflow execution is complete.

  Returns `true` if all jobs are in terminal state (completed/failed/skipped).

  ## Example

      if Scheduler.is_execution_complete?(plan) do
        Logger.info("Workflow finished!")
      end

  """
  @spec is_execution_complete?(execution_plan()) :: boolean()
  def is_execution_complete?(%{} = plan) do
    total_jobs = plan.metadata.total_jobs

    terminal_jobs =
      MapSet.size(plan.completed_jobs) +
        MapSet.size(plan.failed_jobs) +
        MapSet.size(plan.skipped_jobs)

    terminal_jobs == total_jobs
  end

  @doc """
  Get workflow execution progress.

  Returns map with completion percentage and job counts by state.

  ## Example

      progress = Scheduler.get_progress(plan)
      # => %{
      #   completion_pct: 65.0,
      #   total_jobs: 10,
      #   completed: 5,
      #   failed: 1,
      #   skipped: 1,
      #   running: 2,
      #   pending: 1
      # }

  """
  @spec get_progress(execution_plan()) :: map()
  def get_progress(%{} = plan) do
    total = plan.metadata.total_jobs
    completed = MapSet.size(plan.completed_jobs)
    failed = MapSet.size(plan.failed_jobs)
    skipped = MapSet.size(plan.skipped_jobs)

    states = plan.job_states
    running = Enum.count(states, fn {_id, state} -> state == :running end)
    pending = Enum.count(states, fn {_id, state} -> state == :pending end)

    terminal = completed + failed + skipped
    completion_pct = if total > 0, do: terminal / total * 100, else: 0.0

    %{
      completion_pct: Float.round(completion_pct, 1),
      total_jobs: total,
      completed: completed,
      failed: failed,
      skipped: skipped,
      running: running,
      pending: pending
    }
  end

  @doc """
  Get jobs in parallel group that are ready to execute.

  Returns list of job IDs for parallel execution.

  ## Example

      parallel_jobs = Scheduler.get_parallel_ready_jobs(plan, "osint_collection")
      # => ["dns_lookup", "whois_query", "email_intelligence"]

  """
  @spec get_parallel_ready_jobs(execution_plan(), String.t()) :: [String.t()]
  def get_parallel_ready_jobs(%{} = plan, group_name) when is_binary(group_name) do
    # Find parallel group definition
    group = Enum.find(plan.parallel_groups, fn g -> g.group == group_name end)

    if group do
      # Get jobs in group that are ready
      group.jobs
      |> Enum.filter(fn job_id ->
        state = Map.get(plan.job_states, job_id)

        state == :pending and
          dependencies_satisfied?(find_job(plan, job_id), plan)
      end)
    else
      []
    end
  end

  # Private Functions

  defp build_dependency_graph(jobs) do
    Enum.into(jobs, %{}, fn job ->
      {job.id, Map.get(job, :depends_on, [])}
    end)
  end

  defp dependencies_satisfied?(job, plan) do
    deps = Map.get(job, :depends_on, [])

    Enum.all?(deps, fn dep_id ->
      # Dependency is satisfied if completed OR skipped
      MapSet.member?(plan.completed_jobs, dep_id) or
        MapSet.member?(plan.skipped_jobs, dep_id)
    end)
  end

  defp find_job(%{workflow: %{jobs: jobs}}, job_id) do
    Enum.find(jobs, fn job -> job.id == job_id end)
  end

  defp estimate_duration(workflow, execution_order) do
    jobs = Map.get(workflow, :jobs, [])
    _parallel = Map.get(workflow, :parallel, [])

    # Build job duration map
    job_durations =
      Enum.into(jobs, %{}, fn job ->
        timeout = Map.get(job, :timeout_ms, 30_000)
        {job.id, timeout}
      end)

    # Calculate critical path (longest sequential path)
    # This is a simplified estimation - doesn't account for parallel groups
    # For MVP, sum all timeouts (pessimistic)
    Enum.reduce(execution_order, 0, fn job_id, total ->
      duration = Map.get(job_durations, job_id, 30_000)
      total + duration
    end)
  end
end
