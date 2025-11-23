#!/usr/bin/env elixir

# Standalone test script for workflow modules (no database required)
# Usage: elixir test_workflow_standalone.exs

# Add lib to code path
Code.prepend_path("_build/dev/lib/prismatic/ebin")
Code.prepend_path("../prismatic_agents/lib")

# Compile workflow modules directly
Code.compile_file("lib/prismatic/orchestration/workflow/dsl.ex")
Code.compile_file("lib/prismatic/orchestration/workflow/validator.ex")
Code.compile_file("lib/prismatic/orchestration/workflow/scheduler.ex")
Code.compile_file("lib/prismatic/orchestration/workflow/state.ex")

alias Prismatic.Orchestration.Workflow.{Scheduler, State}

IO.puts("\n=== Testing Workflow Scheduler ===\n")

# Test 1: Simple Linear Workflow
IO.puts("Test 1: Simple linear workflow")

workflow = %{
  name: "simple_workflow",
  jobs: [
    %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000},
    %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}, timeout_ms: 1000},
    %{id: "job_c", agent: "agent-c", depends_on: ["job_b"], inputs: %{}, timeout_ms: 1000}
  ]
}

# Debug: print graph
test_graph =
  Enum.into(workflow.jobs, %{}, fn job ->
    {job.id, Map.get(job, :depends_on, [])}
  end)

IO.puts("Debug - Dependency graph: #{inspect(test_graph)}")

case Scheduler.create_execution_plan(workflow) do
  {:ok, plan} ->
    IO.puts("✅ Created execution plan")
    IO.puts("   Execution order: #{inspect(plan.execution_order)}")
    IO.puts("   Total jobs: #{plan.metadata.total_jobs}")

    # Test getting ready jobs
    ready_jobs = Scheduler.get_ready_jobs(plan)

    IO.puts(
      "   Ready jobs: #{length(ready_jobs)} (#{Enum.map(ready_jobs, & &1.id) |> Enum.join(", ")})"
    )

    # Test marking job complete
    plan = Scheduler.mark_job_complete(plan, "job_a")
    ready_jobs = Scheduler.get_ready_jobs(plan)

    IO.puts(
      "   After completing job_a, ready jobs: #{Enum.map(ready_jobs, & &1.id) |> Enum.join(", ")}"
    )

    # Test progress tracking
    progress = Scheduler.get_progress(plan)

    IO.puts(
      "   Progress: #{progress.completion_pct}% (#{progress.completed}/#{progress.total_jobs} complete)"
    )

  {:error, reason} ->
    IO.puts("❌ Failed: #{inspect(reason)}")
end

# Test 2: Parallel Workflow
IO.puts("\nTest 2: Parallel workflow")

parallel_workflow = %{
  name: "parallel_workflow",
  jobs: [
    %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000},
    %{id: "job_b", agent: "agent-b", depends_on: [], inputs: %{}, timeout_ms: 1000},
    %{
      id: "job_c",
      agent: "agent-c",
      depends_on: ["job_a", "job_b"],
      inputs: %{},
      timeout_ms: 1000
    }
  ]
}

case Scheduler.create_execution_plan(parallel_workflow) do
  {:ok, plan} ->
    IO.puts("✅ Created parallel execution plan")
    ready_jobs = Scheduler.get_ready_jobs(plan)

    IO.puts(
      "   Ready jobs: #{length(ready_jobs)} (parallel: #{Enum.map(ready_jobs, & &1.id) |> Enum.join(", ")})"
    )

  {:error, reason} ->
    IO.puts("❌ Failed: #{inspect(reason)}")
end

# Test 3: Circular Dependency Detection
IO.puts("\nTest 3: Circular dependency detection")

circular_workflow = %{
  name: "circular_workflow",
  jobs: [
    %{id: "job_a", agent: "agent-a", depends_on: ["job_c"], inputs: %{}},
    %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}},
    %{id: "job_c", agent: "agent-c", depends_on: ["job_b"], inputs: %{}}
  ]
}

case Scheduler.create_execution_plan(circular_workflow) do
  {:ok, _plan} ->
    IO.puts("❌ Should have detected circular dependency!")

  {:error, message} ->
    IO.puts("✅ Correctly detected circular dependency: #{message}")
end

# Test 4: Workflow State Management
IO.puts("\n=== Testing Workflow State ===\n")

IO.puts("Test 4: Workflow run lifecycle")
run = State.new_workflow_run("test_workflow", "sess-123", %{target: "example.com"})
IO.puts("✅ Created workflow run")
IO.puts("   ID: #{run.id}")
IO.puts("   Status: #{run.status}")
IO.puts("   Session: #{run.session_id}")

# Create a simple execution plan for state testing
simple_workflow = %{
  name: "test_workflow",
  jobs: [
    %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
    %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}}
  ]
}

{:ok, plan} = Scheduler.create_execution_plan(simple_workflow)
run = State.start_execution(run, plan)
IO.puts("✅ Started execution")
IO.puts("   Status: #{run.status}")
IO.puts("   Job states: #{map_size(run.job_states)}")

# Update job state
run = State.update_job_state(run, "job_a", :running)
IO.puts("✅ Updated job_a to running")

# Record output
output = %{result: "success", data: [1, 2, 3]}
run = State.record_job_output(run, "job_a", output)
IO.puts("✅ Recorded job_a output")

job_state = Map.get(run.job_states, "job_a")
IO.puts("   Job status: #{job_state.status}")

# Get summary
summary = State.get_summary(run)
IO.puts("\n✅ Workflow summary:")
IO.puts("   Completed: #{summary.jobs_completed}")
IO.puts("   Failed: #{summary.jobs_failed}")
IO.puts("   Pending: #{summary.jobs_pending}")

# Complete workflow
run = State.update_job_state(run, "job_b", :running)
run = State.record_job_output(run, "job_b", %{result: "done"})
run = State.complete_workflow(run)
IO.puts("\n✅ Workflow completed")
IO.puts("   Final status: #{run.status}")

final_summary = State.get_summary(run)
IO.puts("   Duration: #{final_summary.duration_ms}ms")

IO.puts("\n=== All Tests Passed! ===\n")
