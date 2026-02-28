defmodule Prismatic.Orchestration.Workflow.SchedulerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestration.Workflow.Scheduler

  describe "create_execution_plan/1" do
    test "creates plan for simple linear workflow" do
      workflow = %{
        name: "simple_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}},
          %{id: "job_c", agent: "agent-c", depends_on: ["job_b"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      assert plan.workflow == workflow
      assert plan.execution_order == ["job_a", "job_b", "job_c"]
      assert map_size(plan.job_states) == 3
      assert Enum.all?(plan.job_states, fn {_id, state} -> state == :pending end)
      assert MapSet.size(plan.completed_jobs) == 0
      assert MapSet.size(plan.failed_jobs) == 0
    end

    test "creates plan for parallel workflow" do
      workflow = %{
        name: "parallel_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: [], inputs: %{}},
          %{id: "job_c", agent: "agent-c", depends_on: ["job_a", "job_b"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      # job_a and job_b can be in any order (parallel)
      assert "job_c" == List.last(plan.execution_order)
      assert length(plan.execution_order) == 3
    end

    test "creates plan with parallel groups" do
      workflow = %{
        name: "workflow_with_parallel",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: [], inputs: %{}},
          %{id: "job_c", agent: "agent-c", depends_on: ["job_a", "job_b"], inputs: %{}}
        ],
        parallel: [
          %{group: "parallel_group", jobs: ["job_a", "job_b"], strategy: :wait_all}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      assert length(plan.parallel_groups) == 1
      assert hd(plan.parallel_groups).group == "parallel_group"
      assert hd(plan.parallel_groups).jobs == ["job_a", "job_b"]
    end

    test "detects circular dependencies" do
      workflow = %{
        name: "circular_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: ["job_c"], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}},
          %{id: "job_c", agent: "agent-c", depends_on: ["job_b"], inputs: %{}}
        ]
      }

      {:error, message} = Scheduler.create_execution_plan(workflow)

      assert message =~ "Circular dependency"
    end
  end

  describe "get_ready_jobs/1" do
    test "returns jobs with no dependencies" do
      workflow = %{
        name: "simple_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}, timeout_ms: 2000},
          %{id: "job_c", agent: "agent-c", depends_on: [], inputs: %{}, timeout_ms: 1500}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)
      ready_jobs = Scheduler.get_ready_jobs(plan)

      assert length(ready_jobs) == 2
      assert Enum.any?(ready_jobs, fn j -> j.id == "job_a" end)
      assert Enum.any?(ready_jobs, fn j -> j.id == "job_c" end)
    end

    test "returns empty list when no jobs ready" do
      workflow = %{
        name: "dependent_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: ["job_b"], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:error, _} = Scheduler.create_execution_plan(workflow)
      # Circular dependency prevents plan creation
    end

    test "returns dependent jobs after dependencies complete" do
      workflow = %{
        name: "sequential_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}},
          %{id: "job_c", agent: "agent-c", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      # Initially only job_a ready
      ready_jobs = Scheduler.get_ready_jobs(plan)
      assert length(ready_jobs) == 1
      assert hd(ready_jobs).id == "job_a"

      # Complete job_a
      plan = Scheduler.mark_job_complete(plan, "job_a")

      # Now job_b and job_c ready
      ready_jobs = Scheduler.get_ready_jobs(plan)
      assert length(ready_jobs) == 2
      assert Enum.any?(ready_jobs, fn j -> j.id == "job_b" end)
      assert Enum.any?(ready_jobs, fn j -> j.id == "job_c" end)
    end
  end

  describe "mark_job_complete/2" do
    test "marks job as complete and updates state" do
      workflow = %{
        name: "simple_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      updated_plan = Scheduler.mark_job_complete(plan, "job_a")

      assert Map.get(updated_plan.job_states, "job_a") == :completed
      assert MapSet.member?(updated_plan.completed_jobs, "job_a")
    end

    test "allows dependent jobs to become ready" do
      workflow = %{
        name: "dependent_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      # job_b not ready initially
      ready_jobs = Scheduler.get_ready_jobs(plan)
      assert not Enum.any?(ready_jobs, fn j -> j.id == "job_b" end)

      # Complete job_a
      plan = Scheduler.mark_job_complete(plan, "job_a")

      # job_b now ready
      ready_jobs = Scheduler.get_ready_jobs(plan)
      assert Enum.any?(ready_jobs, fn j -> j.id == "job_b" end)
    end
  end

  describe "mark_job_failed/3" do
    test "marks job as failed with reason" do
      workflow = %{
        name: "simple_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      updated_plan = Scheduler.mark_job_failed(plan, "job_a", "Connection timeout")

      assert Map.get(updated_plan.job_states, "job_a") == :failed
      assert MapSet.member?(updated_plan.failed_jobs, "job_a")
    end
  end

  describe "mark_job_skipped/2" do
    test "marks job as skipped" do
      workflow = %{
        name: "conditional_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      updated_plan = Scheduler.mark_job_skipped(plan, "job_b")

      assert Map.get(updated_plan.job_states, "job_b") == :skipped
      assert MapSet.member?(updated_plan.skipped_jobs, "job_b")
    end

    test "allows dependent jobs to become ready if dependency skipped" do
      workflow = %{
        name: "workflow_with_skip",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      # Skip job_a
      plan = Scheduler.mark_job_skipped(plan, "job_a")

      # job_b should still be ready (skipped dependencies count as satisfied)
      ready_jobs = Scheduler.get_ready_jobs(plan)
      assert Enum.any?(ready_jobs, fn j -> j.id == "job_b" end)
    end
  end

  describe "is_execution_complete?/1" do
    test "returns false when jobs pending" do
      workflow = %{
        name: "simple_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      assert Scheduler.is_execution_complete?(plan) == false
    end

    test "returns true when all jobs completed" do
      workflow = %{
        name: "simple_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      plan = Scheduler.mark_job_complete(plan, "job_a")
      plan = Scheduler.mark_job_complete(plan, "job_b")

      assert Scheduler.is_execution_complete?(plan) == true
    end

    test "returns true when all jobs in terminal state (completed/failed/skipped)" do
      workflow = %{
        name: "mixed_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}},
          %{id: "job_c", agent: "agent-c", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      plan = Scheduler.mark_job_complete(plan, "job_a")
      plan = Scheduler.mark_job_failed(plan, "job_b", "Error")
      plan = Scheduler.mark_job_skipped(plan, "job_c")

      assert Scheduler.is_execution_complete?(plan) == true
    end
  end

  describe "get_progress/1" do
    test "returns completion percentage" do
      workflow = %{
        name: "simple_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}},
          %{id: "job_c", agent: "agent-c", depends_on: ["job_b"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      # No progress initially
      progress = Scheduler.get_progress(plan)
      assert progress.completion_pct == 0.0
      assert progress.total_jobs == 3
      assert progress.completed == 0

      # Complete one job
      plan = Scheduler.mark_job_complete(plan, "job_a")
      progress = Scheduler.get_progress(plan)
      assert progress.completion_pct == 33.3
      assert progress.completed == 1

      # Complete all jobs
      plan = Scheduler.mark_job_complete(plan, "job_b")
      plan = Scheduler.mark_job_complete(plan, "job_c")
      progress = Scheduler.get_progress(plan)
      assert progress.completion_pct == 100.0
      assert progress.completed == 3
    end

    test "counts failed and skipped jobs in completion" do
      workflow = %{
        name: "workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: [], inputs: %{}},
          %{id: "job_c", agent: "agent-c", depends_on: [], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      plan = Scheduler.mark_job_complete(plan, "job_a")
      plan = Scheduler.mark_job_failed(plan, "job_b", "Error")
      plan = Scheduler.mark_job_skipped(plan, "job_c")

      progress = Scheduler.get_progress(plan)
      assert progress.completion_pct == 100.0
      assert progress.completed == 1
      assert progress.failed == 1
      assert progress.skipped == 1
    end
  end

  describe "get_parallel_ready_jobs/2" do
    test "returns jobs in parallel group that are ready" do
      workflow = %{
        name: "parallel_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: [], inputs: %{}},
          %{id: "job_c", agent: "agent-c", depends_on: ["job_a"], inputs: %{}}
        ],
        parallel: [
          %{group: "group1", jobs: ["job_a", "job_b", "job_c"], strategy: :wait_all}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      # Initially job_a and job_b ready (no dependencies)
      parallel_jobs = Scheduler.get_parallel_ready_jobs(plan, "group1")
      assert length(parallel_jobs) == 2
      assert "job_a" in parallel_jobs
      assert "job_b" in parallel_jobs

      # After job_a completes, job_c becomes ready
      plan = Scheduler.mark_job_complete(plan, "job_a")
      parallel_jobs = Scheduler.get_parallel_ready_jobs(plan, "group1")
      assert "job_c" in parallel_jobs
    end

    test "returns empty list for non-existent group" do
      workflow = %{
        name: "workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}}
        ],
        parallel: []
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)

      parallel_jobs = Scheduler.get_parallel_ready_jobs(plan, "nonexistent")
      assert parallel_jobs == []
    end
  end
end
