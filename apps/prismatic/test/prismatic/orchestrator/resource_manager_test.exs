defmodule Prismatic.Orchestrator.ResourceManagerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.ResourceManager

  setup do
    # Start ResourceManager with test configuration
    name = :"ResourceManager_#{:erlang.unique_integer([:positive])}"

    {:ok, pid} =
      ResourceManager.start_link(
        name: name,
        cpu_cores: 8.0,
        memory_mb: 16_384,
        network_bandwidth_mbps: 1000,
        gpu_units: 2
      )

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid)
      end
    end)

    %{manager: pid, name: name}
  end

  describe "ResourceManager allocation" do
    test "allocates resources successfully", %{name: name} do
      requirements = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      {:ok, allocated} = ResourceManager.allocate("job-1", requirements, name)

      assert allocated == requirements
    end

    test "tracks resource availability after allocation", %{manager: manager} do
      requirements = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      ResourceManager.allocate("job-1", requirements)

      {:ok, available} = ResourceManager.available()

      assert available.cpu_cores == 6.0
      assert available.memory_mb == 12_288
      assert available.network_bandwidth_mbps == 900
      assert available.gpu_units == 2
    end

    test "prevents double allocation for same job", %{manager: manager} do
      requirements = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      ResourceManager.allocate("job-1", requirements)
      result = ResourceManager.allocate("job-1", requirements)

      assert {:error, :already_allocated} = result
    end

    test "returns error when insufficient resources", %{manager: manager} do
      requirements = %{
        cpu_cores: 10.0,
        memory_mb: 20_000,
        network_bandwidth_mbps: 2000,
        gpu_units: 5
      }

      result = ResourceManager.allocate("job-1", requirements)

      assert {:error, :insufficient_resources} = result
    end
  end

  describe "ResourceManager deallocation" do
    test "deallocates resources and returns to pool", %{manager: manager} do
      requirements = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      ResourceManager.allocate("job-1", requirements)
      {:ok, available_before} = ResourceManager.available()

      :ok = ResourceManager.deallocate("job-1")

      {:ok, available_after} = ResourceManager.available()

      assert available_after.cpu_cores == available_before.cpu_cores + 2.0
      assert available_after.memory_mb == available_before.memory_mb + 4096
    end

    test "returns error when job not allocated", %{manager: manager} do
      result = ResourceManager.deallocate("nonexistent")

      assert {:error, :not_allocated} = result
    end

    test "allows reallocation after deallocation", %{manager: manager} do
      requirements = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      ResourceManager.allocate("job-1", requirements)
      ResourceManager.deallocate("job-1")
      result = ResourceManager.allocate("job-1", requirements)

      assert {:ok, ^requirements} = result
    end
  end

  describe "ResourceManager can_allocate?" do
    test "returns true when resources available", %{manager: manager} do
      requirements = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      result = ResourceManager.can_allocate?(requirements)

      assert result == true
    end

    test "returns false when resources insufficient", %{manager: manager} do
      requirements = %{
        cpu_cores: 10.0,
        memory_mb: 20_000,
        network_bandwidth_mbps: 2000,
        gpu_units: 5
      }

      result = ResourceManager.can_allocate?(requirements)

      assert result == false
    end
  end

  describe "ResourceManager stats" do
    test "provides resource utilization statistics", %{manager: manager} do
      requirements = %{
        cpu_cores: 4.0,
        memory_mb: 8192,
        network_bandwidth_mbps: 500,
        gpu_units: 1
      }

      ResourceManager.allocate("job-1", requirements)

      {:ok, stats} = ResourceManager.stats()

      assert stats.total_resources.cpu_cores == 8.0
      assert stats.available_resources.cpu_cores == 4.0
      assert stats.allocated_jobs_count == 1
      assert stats.utilization.cpu_percent == 50.0
      assert stats.utilization.memory_percent == 50.0
      assert stats.utilization.gpu_percent == 50.0
    end
  end

  describe "ResourceManager waitlist" do
    test "adds job to waitlist when resources unavailable", %{manager: manager} do
      # Allocate most resources
      ResourceManager.allocate("job-1", %{
        cpu_cores: 7.0,
        memory_mb: 15_000,
        network_bandwidth_mbps: 900,
        gpu_units: 2
      })

      # Try to allocate more than available
      requirements = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 200,
        gpu_units: 1
      }

      {:error, :insufficient_resources} = ResourceManager.allocate("job-2", requirements)

      {:ok, waitlist} = ResourceManager.waitlist()

      assert length(waitlist) == 1
      assert {"job-2", ^requirements} = hd(waitlist)
    end

    test "processes waitlist after deallocation", %{manager: manager} do
      # Allocate all GPU units
      ResourceManager.allocate("job-1", %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 2
      })

      # Try to allocate GPU (should waitlist)
      requirements = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 1
      }

      {:error, :insufficient_resources} = ResourceManager.allocate("job-2", requirements)

      # Deallocate first job
      ResourceManager.deallocate("job-1")

      # Waitlist should be empty (job-2 allocated)
      {:ok, waitlist} = ResourceManager.waitlist()
      assert waitlist == []
    end
  end

  describe "ResourceManager concurrent allocations" do
    test "handles multiple concurrent jobs", %{manager: manager} do
      tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            requirements = %{
              cpu_cores: 1.0,
              memory_mb: 2048,
              network_bandwidth_mbps: 100,
              gpu_units: 0
            }

            ResourceManager.allocate("job-#{i}", requirements)
          end)
        end)

      results = Task.await_many(tasks)

      # All should succeed (total 5 cores out of 8 available)
      assert Enum.all?(results, &match?({:ok, _}, &1))

      {:ok, stats} = ResourceManager.stats()
      assert stats.allocated_jobs_count == 5
    end
  end
end
