defmodule Prismatic.Orchestrator.JobEnhancedTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.Job

  describe "Job.new/5 with enhanced fields" do
    test "creates job with resource requirements" do
      resources = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      job =
        Job.new("sess-123", 1, :ir_analysis, %{}, resource_requirements: resources)

      assert job.resource_requirements == resources
      assert job.progress_percentage == 0.0
      assert job.allocated_resources == nil
    end

    test "creates job with progress callback" do
      callback_pid = self()

      job =
        Job.new("sess-123", 1, :ir_analysis, %{}, progress_callback: callback_pid)

      assert job.progress_callback == callback_pid
    end

    test "creates job with estimated duration" do
      job =
        Job.new("sess-123", 1, :ir_analysis, %{}, estimated_duration_ms: 30_000)

      assert job.estimated_duration_ms == 30_000
    end

    test "creates job with all enhanced fields" do
      resources = %{
        cpu_cores: 4.0,
        memory_mb: 8192,
        network_bandwidth_mbps: 200,
        gpu_units: 1
      }

      job =
        Job.new("sess-123", 1, :ir_analysis, %{},
          resource_requirements: resources,
          progress_callback: self(),
          estimated_duration_ms: 60_000
        )

      assert job.resource_requirements == resources
      assert job.progress_callback == self()
      assert job.estimated_duration_ms == 60_000
      assert job.progress_percentage == 0.0
    end
  end

  describe "Job.update_progress/2" do
    test "updates progress percentage" do
      job = Job.new("sess-123", 1, :ir_analysis, %{})
      {:ok, updated} = Job.update_progress(job, 50.0)

      assert updated.progress_percentage == 50.0
    end

    test "sends progress notification to callback" do
      job = Job.new("sess-123", 1, :ir_analysis, %{}, progress_callback: self())
      {:ok, _updated} = Job.update_progress(job, 75.0)

      assert_receive {:job_progress, job_id, 75.0}
      assert job_id == job.id
    end

    test "validates percentage range" do
      job = Job.new("sess-123", 1, :ir_analysis, %{})

      assert {:error, :invalid_percentage} = Job.update_progress(job, -1.0)
      assert {:error, :invalid_percentage} = Job.update_progress(job, 101.0)
    end

    test "accepts valid percentage range" do
      job = Job.new("sess-123", 1, :ir_analysis, %{})

      assert {:ok, _} = Job.update_progress(job, 0.0)
      assert {:ok, _} = Job.update_progress(job, 50.0)
      assert {:ok, _} = Job.update_progress(job, 100.0)
    end
  end

  describe "Job.allocate_resources/2" do
    test "allocates resources to job" do
      job = Job.new("sess-123", 1, :ir_analysis, %{})

      resources = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      {:ok, updated} = Job.allocate_resources(job, resources)

      assert updated.allocated_resources == resources
    end

    test "overwrites previous allocation" do
      job = Job.new("sess-123", 1, :ir_analysis, %{})

      resources1 = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      resources2 = %{
        cpu_cores: 4.0,
        memory_mb: 8192,
        network_bandwidth_mbps: 200,
        gpu_units: 1
      }

      {:ok, updated1} = Job.allocate_resources(job, resources1)
      {:ok, updated2} = Job.allocate_resources(updated1, resources2)

      assert updated2.allocated_resources == resources2
    end
  end

  describe "Job.estimated_time_remaining/1" do
    test "returns nil when no estimate provided" do
      job = Job.new("sess-123", 1, :ir_analysis, %{})
      {:ok, updated} = Job.update_progress(job, 50.0)

      assert Job.estimated_time_remaining(updated) == nil
    end

    test "calculates remaining time based on progress" do
      job =
        Job.new("sess-123", 1, :ir_analysis, %{}, estimated_duration_ms: 10_000)

      {:ok, updated} = Job.update_progress(job, 50.0)

      assert Job.estimated_time_remaining(updated) == 5000
    end

    test "returns zero when progress is 100%" do
      job =
        Job.new("sess-123", 1, :ir_analysis, %{}, estimated_duration_ms: 10_000)

      {:ok, updated} = Job.update_progress(job, 100.0)

      assert Job.estimated_time_remaining(updated) == 0
    end

    test "calculates correctly for various progress values" do
      job =
        Job.new("sess-123", 1, :ir_analysis, %{}, estimated_duration_ms: 20_000)

      {:ok, progress_25} = Job.update_progress(job, 25.0)
      {:ok, progress_75} = Job.update_progress(job, 75.0)

      assert Job.estimated_time_remaining(progress_25) == 15_000
      assert Job.estimated_time_remaining(progress_75) == 5000
    end
  end

  describe "Job integration with enhanced fields" do
    test "complete workflow with all enhanced features" do
      # Create job with full configuration
      resources = %{
        cpu_cores: 4.0,
        memory_mb: 8192,
        network_bandwidth_mbps: 200,
        gpu_units: 1
      }

      job =
        Job.new("sess-123", 1, :ir_analysis, %{target: "example.com"},
          resource_requirements: resources,
          progress_callback: self(),
          estimated_duration_ms: 60_000,
          priority: :high
        )

      # Allocate resources
      allocated_resources = %{
        cpu_cores: 3.5,
        memory_mb: 7168,
        network_bandwidth_mbps: 180,
        gpu_units: 1
      }

      {:ok, job_with_resources} = Job.allocate_resources(job, allocated_resources)

      # Start execution
      {:ok, running} = Job.update_status(job_with_resources, :running)

      # Update progress
      {:ok, progress_50} = Job.update_progress(running, 50.0)
      assert_receive {:job_progress, _, 50.0}

      # Check ETA
      eta = Job.estimated_time_remaining(progress_50)
      assert eta == 30_000

      # Complete job
      {:ok, completed} = Job.complete(progress_50, %{result: "success"})

      assert completed.status == :completed
      assert completed.result == %{result: "success"}
      assert completed.allocated_resources == allocated_resources
    end
  end
end
