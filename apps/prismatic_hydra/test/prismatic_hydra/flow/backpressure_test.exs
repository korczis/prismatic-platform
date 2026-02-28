defmodule PrismaticHydra.Flow.BackpressureTest do
  use ExUnit.Case

  alias PrismaticHydra.Flow.Backpressure

  describe "compute_demand/2" do
    test "returns full demand when circuit is closed" do
      {:ok, demand} = Backpressure.compute_demand(:test_category, requested: 10)
      assert demand == 10
    end

    test "returns requested demand for new category" do
      {:ok, demand} = Backpressure.compute_demand(:brand_new_category, requested: 5)
      assert demand == 5
    end
  end

  describe "record_success/1 and record_failure/2" do
    test "success resets consecutive failures" do
      Backpressure.record_failure(:test_success, :timeout)
      Backpressure.record_failure(:test_success, :timeout)
      Backpressure.record_success(:test_success)

      {:ok, demand} = Backpressure.compute_demand(:test_success, requested: 10)
      assert demand == 10
    end

    test "multiple failures open circuit" do
      category = :circuit_test

      # Reset to ensure clean state
      Backpressure.reset_circuit(category)

      # Trigger failures to open circuit
      for _i <- 1..5 do
        Backpressure.record_failure(category, :error)
      end

      # Allow GenServer to process all casts
      Process.sleep(50)

      result = Backpressure.compute_demand(category, requested: 10)
      assert result == {:error, :circuit_open}
    end
  end

  describe "circuit_state/1" do
    test "new category starts closed" do
      state = Backpressure.circuit_state(:fresh_category)
      assert state == :closed
    end
  end

  describe "update_queue_depth/2" do
    test "reduces demand at warning threshold" do
      category = :queue_depth_test
      Backpressure.reset_circuit(category)

      Backpressure.update_queue_depth(category, 150)
      Process.sleep(10)

      {:ok, demand} = Backpressure.compute_demand(category, requested: 10)
      assert demand == 5
    end

    test "further reduces demand at critical threshold" do
      category = :queue_critical_test
      Backpressure.reset_circuit(category)

      Backpressure.update_queue_depth(category, 600)
      Process.sleep(10)

      {:ok, demand} = Backpressure.compute_demand(category, requested: 10)
      assert demand == 2
    end
  end

  describe "reset_circuit/1" do
    test "resets circuit to closed" do
      category = :reset_test

      # Open circuit
      for _i <- 1..5 do
        Backpressure.record_failure(category, :error)
      end

      Process.sleep(50)
      assert Backpressure.circuit_state(category) == :open

      # Reset
      Backpressure.reset_circuit(category)
      assert Backpressure.circuit_state(category) == :closed
    end
  end

  describe "status/0" do
    test "returns status for all tracked categories" do
      Backpressure.compute_demand(:status_test, requested: 1)
      status = Backpressure.status()

      assert is_map(status)
      assert Map.has_key?(status, :status_test)
      assert status[:status_test].circuit == :closed
    end
  end
end
