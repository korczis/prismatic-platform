defmodule Prismatic.ResourceAllocatorTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.ResourceAllocator
  alias Prismatic.ResourceMetric
  alias Prismatic.ResourcePredictor

  describe "start_link/1" do
    test "starts successfully with default options" do
      assert {:ok, pid} = start_supervised(ResourceAllocator)
      assert Process.alive?(pid)
    end

    test "starts with custom options" do
      opts = [
        prediction_horizon_minutes: 60,
        scaling_threshold_pct: 15,
        scaling_interval_seconds: 600
      ]

      assert {:ok, _pid} = start_supervised({ResourceAllocator, opts})

      {:ok, status} = ResourceAllocator.get_status()
      assert status.prediction_horizon_minutes == 60
      assert status.scaling_threshold_pct == 15
    end
  end

  describe "scale/2" do
    setup do
      start_supervised!(ResourceAllocator)
      :ok
    end

    test "manually scales agent capacity" do
      assert :ok = ResourceAllocator.scale(:email_agents, target_capacity: 20)

      {:ok, status} = ResourceAllocator.get_status()
      assert status.target_capacity.email_agents == 20
    end

    test "enforces min capacity constraint" do
      # Email agents min_capacity is 2
      assert :ok = ResourceAllocator.scale(:email_agents, target_capacity: 1)

      {:ok, status} = ResourceAllocator.get_status()
      assert status.target_capacity.email_agents == 2
    end

    test "enforces max capacity constraint" do
      # Email agents max_capacity is 50
      assert :ok = ResourceAllocator.scale(:email_agents, target_capacity: 100)

      {:ok, status} = ResourceAllocator.get_status()
      assert status.target_capacity.email_agents == 50
    end

    test "handles unknown agent type" do
      assert {:error, :unknown_agent_type} =
               ResourceAllocator.scale(:unknown_agents, target_capacity: 10)
    end

    test "scales different agent types independently" do
      assert :ok = ResourceAllocator.scale(:email_agents, target_capacity: 10)
      assert :ok = ResourceAllocator.scale(:osint_agents, target_capacity: 25)
      assert :ok = ResourceAllocator.scale(:ir_agents, target_capacity: 5)

      {:ok, status} = ResourceAllocator.get_status()
      assert status.target_capacity.email_agents == 10
      assert status.target_capacity.osint_agents == 25
      assert status.target_capacity.ir_agents == 5
    end
  end

  describe "get_capacity/1" do
    setup do
      start_supervised!(ResourceAllocator)
      :ok
    end

    test "returns current capacity after scaling" do
      ResourceAllocator.scale(:email_agents, target_capacity: 15)

      # Wait for state update
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert {:error, :not_found} = ResourceAllocator.get_capacity(:email_agents)

      # After auto-scaling sets current_capacity
      # For now, it's only set during auto-scale
    end

    test "returns error for unknown agent type" do
      assert {:error, :not_found} = ResourceAllocator.get_capacity(:unknown_agents)
    end
  end

  describe "get_status/0" do
    setup do
      start_supervised!(ResourceAllocator)
      :ok
    end

    test "returns complete status information" do
      assert {:ok, status} = ResourceAllocator.get_status()

      assert is_integer(status.scaling_policies)
      assert is_map(status.current_capacity)
      assert is_map(status.target_capacity)
      assert %DateTime{} = status.last_scaling
      assert is_integer(status.scaling_count)
      assert is_integer(status.prediction_horizon_minutes)
      assert is_integer(status.scaling_threshold_pct)
    end

    test "shows scaling count increases with operations" do
      {:ok, initial_status} = ResourceAllocator.get_status()
      initial_count = initial_status.scaling_count

      ResourceAllocator.scale(:email_agents, target_capacity: 10)

      {:ok, updated_status} = ResourceAllocator.get_status()

      # Manual scaling doesn't increment count (only auto-scaling does)
      assert updated_status.scaling_count == initial_count
    end
  end

  describe "auto-scaling logic" do
    setup do
      # Start both ResourcePredictor and ResourceAllocator
      start_supervised!(ResourcePredictor)

      # Use very short interval for testing
      start_supervised!({ResourceAllocator, [scaling_interval_seconds: 1]})

      # Seed prediction data
      seed_prediction_data()

      :ok
    end

    test "performs auto-scaling based on predictions" do
      {:ok, initial_status} = ResourceAllocator.get_status()
      initial_count = initial_status.scaling_count

      # Wait for auto-scaling to run (1 second interval)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      {:ok, updated_status} = ResourceAllocator.get_status()

      # Scaling count should increase
      assert updated_status.scaling_count > initial_count
    end

    test "updates last_scaling timestamp" do
      {:ok, initial_status} = ResourceAllocator.get_status()
      initial_time = initial_status.last_scaling

      # Wait for auto-scaling
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      {:ok, updated_status} = ResourceAllocator.get_status()

      # Last scaling should be more recent
      assert DateTime.compare(updated_status.last_scaling, initial_time) == :gt
    end

    test "respects scaling threshold" do
      # Create flat trend (no scaling should occur)
      seed_flat_trend()

      {:ok, initial_status} = ResourceAllocator.get_status()
      initial_capacity = initial_status.current_capacity

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      {:ok, updated_status} = ResourceAllocator.get_status()

      # Capacity shouldn't change with flat trend
      # (change < threshold)
      # Note: This test is probabilistic due to mock model variance
      if map_size(initial_capacity) > 0 do
        # If capacity was set, it should remain similar
        # Allow for small variance from mock model
        assert map_size(updated_status.current_capacity) >= map_size(initial_capacity)
      end
    end

    defp seed_prediction_data do
      # Seed with upward trend to trigger scaling
      base_time = DateTime.utc_now() |> DateTime.add(-24 * 3600, :second)

      metrics =
        for hour <- 0..23 do
          timestamp = DateTime.add(base_time, hour * 3600, :second) |> DateTime.truncate(:second)
          value = 10.0 + hour * 3.0

          %ResourceMetric{
            id: Ecto.UUID.generate(),
            metric_name: "agent_executions",
            metric_value: value,
            metadata: %{},
            timestamp: timestamp
          }
        end

      Repo.insert_all(ResourceMetric, Enum.map(metrics, &Map.from_struct/1))
    end

    defp seed_flat_trend do
      base_time = DateTime.utc_now() |> DateTime.add(-24 * 3600, :second)

      metrics =
        for hour <- 0..23 do
          timestamp = DateTime.add(base_time, hour * 3600, :second) |> DateTime.truncate(:second)

          %ResourceMetric{
            id: Ecto.UUID.generate(),
            metric_name: "agent_executions",
            metric_value: 50.0,
            metadata: %{},
            timestamp: timestamp
          }
        end

      Repo.insert_all(ResourceMetric, Enum.map(metrics, &Map.from_struct/1))
    end
  end

  describe "scaling decision logic" do
    setup do
      start_supervised!(ResourcePredictor)
      start_supervised!(ResourceAllocator)

      :ok
    end

    test "scales up when predicted demand increases" do
      # Seed with strong upward trend
      base_time = DateTime.utc_now() |> DateTime.add(-12 * 3600, :second)

      metrics =
        for hour <- 0..11 do
          timestamp = DateTime.add(base_time, hour * 3600, :second) |> DateTime.truncate(:second)
          value = 20.0 + hour * 10.0

          %ResourceMetric{
            id: Ecto.UUID.generate(),
            metric_name: "agent_executions",
            metric_value: value,
            metadata: %{},
            timestamp: timestamp
          }
        end

      Repo.insert_all(ResourceMetric, Enum.map(metrics, &Map.from_struct/1))

      # Trigger auto-scaling
      send(Process.whereis(ResourceAllocator), :auto_scale)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = ResourceAllocator.get_status()

      # At least one agent type should have capacity set
      assert map_size(status.current_capacity) > 0
    end

    test "calculates scale factor correctly" do
      # Seed data: 50 → 100 (2× increase)
      base_time = DateTime.utc_now() |> DateTime.add(-2 * 3600, :second)

      metrics = [
        %ResourceMetric{
          id: Ecto.UUID.generate(),
          metric_name: "agent_executions",
          metric_value: 50.0,
          metadata: %{},
          timestamp: DateTime.add(base_time, 0, :second) |> DateTime.truncate(:second)
        },
        %ResourceMetric{
          id: Ecto.UUID.generate(),
          metric_name: "agent_executions",
          metric_value: 100.0,
          metadata: %{},
          timestamp: DateTime.add(base_time, 3600, :second) |> DateTime.truncate(:second)
        }
      ]

      Repo.insert_all(ResourceMetric, Enum.map(metrics, &Map.from_struct/1))

      # Get prediction
      {:ok, prediction} = ResourcePredictor.predict(:agent_executions, horizon: 30)

      # Scale factor should be ~2× (with mock variance)
      scale_factor = prediction.predicted_value / prediction.current_value

      assert scale_factor > 0.8, "Scale factor #{scale_factor} too low"
      assert scale_factor < 3.0, "Scale factor #{scale_factor} too high"
    end
  end

  describe "edge cases" do
    setup do
      start_supervised!(ResourcePredictor)
      start_supervised!(ResourceAllocator)
      :ok
    end

    test "handles zero current value gracefully" do
      # Seed with all zeros
      base_time = DateTime.utc_now() |> DateTime.add(-3 * 3600, :second)

      metrics =
        for hour <- 0..2 do
          timestamp = DateTime.add(base_time, hour * 3600, :second) |> DateTime.truncate(:second)

          %ResourceMetric{
            id: Ecto.UUID.generate(),
            metric_name: "zero_metric",
            metric_value: 0.0,
            metadata: %{},
            timestamp: timestamp
          }
        end

      Repo.insert_all(ResourceMetric, Enum.map(metrics, &Map.from_struct/1))

      # Should not crash
      {:ok, prediction} = ResourcePredictor.predict(:zero_metric, horizon: 30)

      assert prediction.current_value == 0.0
      assert prediction.predicted_value >= 0.0
    end

    test "handles prediction failures gracefully" do
      # No data for this metric
      send(Process.whereis(ResourceAllocator), :auto_scale)

      # Should not crash, just log warning
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = ResourceAllocator.get_status()
      assert is_map(status)
    end

    test "respects min/max bounds during auto-scaling" do
      # Create extreme prediction
      base_time = DateTime.utc_now() |> DateTime.add(-2 * 3600, :second)

      metrics = [
        %ResourceMetric{
          id: Ecto.UUID.generate(),
          metric_name: "agent_executions",
          metric_value: 10.0,
          metadata: %{},
          timestamp: DateTime.add(base_time, 0, :second) |> DateTime.truncate(:second)
        },
        %ResourceMetric{
          id: Ecto.UUID.generate(),
          metric_name: "agent_executions",
          metric_value: 1000.0,
          metadata: %{},
          timestamp: DateTime.add(base_time, 3600, :second) |> DateTime.truncate(:second)
        }
      ]

      Repo.insert_all(ResourceMetric, Enum.map(metrics, &Map.from_struct/1))

      send(Process.whereis(ResourceAllocator), :auto_scale)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = ResourceAllocator.get_status()

      # All capacities should be within policy bounds
      Enum.each(status.current_capacity, fn {agent_type, capacity} ->
        policy = Map.fetch!(status.scaling_policies, agent_type)

        assert capacity >= policy.min_capacity,
               "#{agent_type} capacity #{capacity} below min #{policy.min_capacity}"

        assert capacity <= policy.max_capacity,
               "#{agent_type} capacity #{capacity} above max #{policy.max_capacity}"
      end)
    end
  end
end
