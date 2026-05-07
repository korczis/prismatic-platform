defmodule Prismatic.Orchestrator.PlanValidatorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{Job, PlanValidator, Session}

  doctest PlanValidator

  setup do
    session = Session.new(%{type: "test"}, %{}, %{})
    {:ok, session: session}
  end

  describe "validate_plan/1" do
    test "validates simple valid plan", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])

      {:ok, validation} = PlanValidator.validate_plan([job1, job2])

      assert validation.valid == true
      assert validation.errors == []
      assert validation.feasibility == :feasible
      assert is_map(validation.resource_estimate)
      assert validation.metadata.total_jobs == 2
    end

    test "detects cycle in plan", %{session: session} do
      job1 = %Job{Job.new(session.id, 1, :ir_execution, %{}) | dependencies: ["job-2"]}

      job2 = %Job{
        Job.new(session.id, 2, :ir_execution, %{})
        | id: "job-2",
          dependencies: [job1.id]
      }

      {:ok, validation} = PlanValidator.validate_plan([job1, job2])

      assert validation.valid == false
      assert !Enum.empty?(validation.errors)

      cycle_error = Enum.find(validation.errors, fn e -> e.type == :cycle_detected end)
      assert cycle_error != nil
      assert cycle_error.severity == :critical
    end

    test "detects missing dependencies", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{}, dependencies: ["nonexistent-job-id"])

      {:ok, validation} = PlanValidator.validate_plan([job1])

      assert validation.valid == false
      assert !Enum.empty?(validation.errors)

      missing_dep_error =
        Enum.find(validation.errors, fn e ->
          e.type == :missing_dependencies
        end)

      assert missing_dep_error != nil
      assert missing_dep_error.severity == :error
    end

    test "warns about high parallelism", %{session: session} do
      # Create 60 parallel jobs (above warning threshold)
      jobs =
        Enum.map(1..60, fn seq ->
          Job.new(session.id, seq, :ir_execution, %{})
        end)

      {:ok, validation} = PlanValidator.validate_plan(jobs)

      high_parallel_warning =
        Enum.find(validation.warnings, fn w ->
          w.type == :high_parallelism
        end)

      assert high_parallel_warning != nil
      assert high_parallel_warning.severity == :warning
    end

    test "warns about low parallelism", %{session: session} do
      # Create 5 sequential jobs (no parallelism)
      jobs =
        Enum.reduce(1..5, [], fn seq, acc ->
          deps = if seq == 1, do: [], else: [List.last(acc).id]
          job = Job.new(session.id, seq, :ir_execution, %{}, dependencies: deps)
          acc ++ [job]
        end)

      {:ok, validation} = PlanValidator.validate_plan(jobs)

      low_parallel_warning =
        Enum.find(validation.warnings, fn w ->
          w.type == :low_parallelism
        end)

      assert low_parallel_warning != nil
      assert low_parallel_warning.severity == :info
    end

    test "includes resource estimate", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :pvm_execution, %{}, dependencies: [job1.id])

      {:ok, validation} = PlanValidator.validate_plan([job1, job2])

      estimate = validation.resource_estimate

      assert is_integer(estimate.estimated_duration_ms)
      assert is_integer(estimate.estimated_memory_mb)
      assert is_float(estimate.estimated_cpu_cores)
      assert is_integer(estimate.max_parallel_jobs)
      assert estimate.total_jobs == 2
    end

    test "includes metadata", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})

      {:ok, validation} = PlanValidator.validate_plan([job1])

      metadata = validation.metadata

      assert is_integer(metadata.total_jobs)
      assert is_struct(metadata.validation_timestamp, DateTime)
      assert is_binary(metadata.validator_version)
    end
  end

  describe "check_dependencies/1" do
    test "returns ok for valid dependencies", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])

      assert {:ok, :valid} = PlanValidator.check_dependencies([job1, job2])
    end

    test "returns error for missing dependencies", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{}, dependencies: ["nonexistent"])

      assert {:error, {:missing_dependencies, ["nonexistent"]}} =
               PlanValidator.check_dependencies([job1])
    end

    test "returns error for cycle", %{session: session} do
      job1 = %Job{Job.new(session.id, 1, :ir_execution, %{}) | dependencies: ["job-2"]}

      job2 = %Job{
        Job.new(session.id, 2, :ir_execution, %{})
        | id: "job-2",
          dependencies: [job1.id]
      }

      assert {:error, :cycle_detected} = PlanValidator.check_dependencies([job1, job2])
    end

    test "handles empty job list" do
      assert {:ok, :valid} = PlanValidator.check_dependencies([])
    end

    test "handles jobs with no dependencies", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{})

      assert {:ok, :valid} = PlanValidator.check_dependencies([job1, job2])
    end
  end

  describe "estimate_resources/1" do
    test "estimates duration for sequential jobs", %{session: session} do
      jobs =
        Enum.reduce(1..3, [], fn seq, acc ->
          deps = if seq == 1, do: [], else: [List.last(acc).id]
          job = Job.new(session.id, seq, :ir_execution, %{}, dependencies: deps)
          acc ++ [job]
        end)

      estimate = PlanValidator.estimate_resources(jobs)

      # 3 sequential IR jobs should take ~45 seconds (15s each)
      assert estimate.estimated_duration_ms >= 40_000
      assert estimate.estimated_duration_ms <= 50_000
      assert estimate.max_parallel_jobs == 1
    end

    test "estimates duration for parallel jobs", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job1.id])
      job4 = Job.new(session.id, 4, :ir_execution, %{}, dependencies: [job2.id, job3.id])

      estimate = PlanValidator.estimate_resources([job1, job2, job3, job4])

      # Diamond pattern: 3 levels (job1, job2+job3 parallel, job4)
      # Should take ~45s (15s + 15s + 15s)
      assert estimate.estimated_duration_ms >= 40_000
      assert estimate.estimated_duration_ms <= 50_000
      assert estimate.max_parallel_jobs == 2
    end

    test "estimates memory for multiple jobs", %{session: session} do
      jobs =
        Enum.map(1..10, fn seq ->
          Job.new(session.id, seq, :ir_execution, %{})
        end)

      estimate = PlanValidator.estimate_resources(jobs)

      # Base (512 MB) + scaled job memory
      assert estimate.estimated_memory_mb > 512
      assert estimate.estimated_memory_mb < 4096
    end

    test "estimates CPU for parallel execution", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})

      parallel_jobs =
        Enum.map(2..11, fn seq ->
          Job.new(session.id, seq, :ir_execution, %{}, dependencies: [job1.id])
        end)

      jobs = [job1 | parallel_jobs]

      estimate = PlanValidator.estimate_resources(jobs)

      # 10 parallel IR jobs, each using ~1 core
      assert estimate.estimated_cpu_cores >= 8.0
      assert estimate.estimated_cpu_cores <= 12.0
      assert estimate.max_parallel_jobs == 10
    end

    test "handles different job types", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :pvm_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :hybrid_execution, %{}, dependencies: [job2.id])

      estimate = PlanValidator.estimate_resources([job1, job2, job3])

      # Different types have different durations
      # IR: 15s, PVM: 10s, Hybrid: 25s = 50s total
      assert estimate.estimated_duration_ms >= 45_000
      assert estimate.estimated_duration_ms <= 55_000
    end
  end

  describe "assess_feasibility/2" do
    test "returns feasible for small plan", %{session: session} do
      jobs =
        Enum.map(1..5, fn seq ->
          Job.new(session.id, seq, :ir_execution, %{})
        end)

      assert {:ok, :feasible} = PlanValidator.assess_feasibility(jobs)
    end

    test "returns marginal for large plan", %{session: session} do
      # Create very long sequential chain (high duration)
      jobs =
        Enum.reduce(1..50, [], fn seq, acc ->
          deps = if seq == 1, do: [], else: [List.last(acc).id]
          job = Job.new(session.id, seq, :hybrid_execution, %{}, dependencies: deps)
          acc ++ [job]
        end)

      {:ok, feasibility} = PlanValidator.assess_feasibility(jobs)

      # Should be marginal or infeasible due to duration
      assert feasibility in [:marginal, :infeasible]
    end

    test "uses provided resource estimate", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})

      # Provide artificially high estimate
      estimate = %{
        estimated_duration_ms: 700_000,
        estimated_memory_mb: 5000,
        estimated_cpu_cores: 20.0,
        max_parallel_jobs: 1,
        total_jobs: 1
      }

      assert {:ok, :infeasible} = PlanValidator.assess_feasibility([job1], estimate)
    end

    test "handles empty job list" do
      assert {:ok, :feasible} = PlanValidator.assess_feasibility([])
    end
  end

  describe "validation_report/1" do
    test "generates report for valid plan", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])

      report = PlanValidator.validation_report([job1, job2])

      assert String.contains?(report, "VALIDATION REPORT")
      assert String.contains?(report, "VALID")
      assert String.contains?(report, "RESOURCE ESTIMATE")
      assert String.contains?(report, "FEASIBILITY")
    end

    test "includes errors in report", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{}, dependencies: ["nonexistent"])

      report = PlanValidator.validation_report([job1])

      assert String.contains?(report, "INVALID")
      assert String.contains?(report, "ERRORS")
      assert String.contains?(report, "missing_dependencies")
    end

    test "includes warnings in report", %{session: session} do
      # Create high parallelism to trigger warning
      jobs =
        Enum.map(1..60, fn seq ->
          Job.new(session.id, seq, :ir_execution, %{})
        end)

      report = PlanValidator.validation_report(jobs)

      assert String.contains?(report, "WARNINGS")
      assert String.contains?(report, "high_parallelism")
    end

    test "formats duration correctly", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})

      report = PlanValidator.validation_report([job1])

      # Duration should be formatted (ms, s, or min)
      assert String.contains?(report, "Duration:")
      assert Regex.match?(~r/Duration: \d+(\.\d+)?(ms|s|min)/, report)
    end

    test "includes resource breakdown", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :pvm_execution, %{}, dependencies: [job1.id])

      report = PlanValidator.validation_report([job1, job2])

      assert String.contains?(report, "Memory:")
      assert String.contains?(report, "CPU Cores:")
      assert String.contains?(report, "Max Parallel Jobs:")
      assert String.contains?(report, "Total Jobs: 2")
    end

    test "shows feasibility with icon", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})

      report = PlanValidator.validation_report([job1])

      assert String.contains?(report, "FEASIBILITY: ✓ FEASIBLE")
    end
  end

  describe "edge cases" do
    test "handles empty job list" do
      {:ok, validation} = PlanValidator.validate_plan([])

      assert validation.valid == true
      assert validation.errors == []
      assert validation.resource_estimate.total_jobs == 0
    end

    test "handles single job", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})

      {:ok, validation} = PlanValidator.validate_plan([job1])

      assert validation.valid == true
      assert validation.errors == []
      assert validation.feasibility == :feasible
    end

    test "handles complex diamond pattern", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job1.id])
      job4 = Job.new(session.id, 4, :ir_execution, %{}, dependencies: [job2.id, job3.id])

      {:ok, validation} = PlanValidator.validate_plan([job1, job2, job3, job4])

      assert validation.valid == true
      assert validation.errors == []
      assert validation.resource_estimate.max_parallel_jobs == 2
    end

    test "handles multiple root nodes", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{})
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job1.id, job2.id])

      {:ok, validation} = PlanValidator.validate_plan([job1, job2, job3])

      assert validation.valid == true
      assert validation.resource_estimate.max_parallel_jobs == 2
    end

    test "validates jobs with invalid structure", %{session: session} do
      # Create job with nil result but status completed (invalid)
      invalid_job = %Job{
        Job.new(session.id, 1, :ir_execution, %{})
        | status: :completed,
          result: nil
      }

      {:ok, validation} = PlanValidator.validate_plan([invalid_job])

      assert validation.valid == false

      struct_error =
        Enum.find(validation.errors, fn e ->
          e.type == :invalid_job_structure
        end)

      assert struct_error != nil
    end
  end
end
