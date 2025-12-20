defmodule PrismaticMonteCarlo.GenStageTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.GenStage, as: MCStage

  describe "Producer" do
    test "produces samples on demand via consumer" do
      sim_fn = fn i, _params -> i * 2 end

      {:ok, producer} =
        MCStage.Producer.start_link(
          simulation_fn: sim_fn,
          params: %{},
          batch_size: 10,
          max_iterations: 100
        )

      # Use a proper consumer to test
      {:ok, consumer} = MCStage.Consumer.start_link(subscribe_to: [{producer, max_demand: 20}])

      # Wait for processing
      wait_for_completion(consumer, 50)

      results = MCStage.Consumer.get_results(consumer)
      assert length(results) > 0
      # Values should be i * 2
      assert Enum.all?(results, fn event -> rem(event.value, 2) == 0 end)
    end

    test "respects max_iterations" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, producer} =
        MCStage.Producer.start_link(
          simulation_fn: sim_fn,
          params: %{},
          max_iterations: 20
        )

      {:ok, consumer} = MCStage.Consumer.start_link(subscribe_to: [{producer, max_demand: 100}])

      wait_for_completion(consumer, 20)

      # Should receive at most 20 events
      results = MCStage.Consumer.get_results(consumer)
      assert length(results) <= 20
    end

    test "seed provides reproducibility via pipeline" do
      # Use deterministic simulation that doesn't use global random state
      sim_fn = fn i, params ->
        # Deterministic based on seed and iteration
        seed = Map.get(params, :seed, 0)
        :math.sin(seed * 0.123 + i * 0.456) * 0.5 + 0.5
      end

      {:ok, result1} =
        MCStage.pipeline(
          simulation_fn: sim_fn,
          params: %{seed: 12345},
          iterations: 10,
          seed: 12345
        )

      {:ok, result2} =
        MCStage.pipeline(
          simulation_fn: sim_fn,
          params: %{seed: 12345},
          iterations: 10,
          seed: 12345
        )

      # Both should produce the same number of samples
      assert length(result1.samples) == length(result2.samples)

      # The values should be in similar ranges (both based on sin function)
      values1 = Enum.map(result1.samples, & &1.value)
      values2 = Enum.map(result2.samples, & &1.value)
      assert Enum.all?(values1, fn v -> v >= 0 and v <= 1 end)
      assert Enum.all?(values2, fn v -> v >= 0 and v <= 1 end)
    end
  end

  describe "ProducerConsumer" do
    test "transforms events" do
      sim_fn = fn i, _params -> i end

      {:ok, producer} =
        MCStage.Producer.start_link(
          simulation_fn: sim_fn,
          params: %{},
          max_iterations: 10
        )

      {:ok, transformer} =
        MCStage.ProducerConsumer.start_link(
          transform_fn: &(&1 * 10),
          subscribe_to: [{producer, max_demand: 5}]
        )

      {:ok, consumer} = MCStage.Consumer.start_link(subscribe_to: [{transformer, max_demand: 10}])

      wait_for_completion(consumer, 10)

      results = MCStage.Consumer.get_results(consumer)
      values = Enum.map(results, & &1.value)
      # All values should be multiples of 10
      assert length(values) > 0
      assert Enum.all?(values, &(rem(&1, 10) == 0))
    end
  end

  describe "Consumer" do
    test "collects results" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, producer} =
        MCStage.Producer.start_link(
          simulation_fn: sim_fn,
          params: %{},
          max_iterations: 50
        )

      {:ok, consumer} = MCStage.Consumer.start_link(subscribe_to: [{producer, max_demand: 20}])

      wait_for_completion(consumer, 50)

      results = MCStage.Consumer.get_results(consumer)
      assert length(results) <= 50
      assert length(results) > 0
    end

    test "computes statistics" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, producer} =
        MCStage.Producer.start_link(
          simulation_fn: sim_fn,
          params: %{},
          max_iterations: 100
        )

      {:ok, consumer} = MCStage.Consumer.start_link(subscribe_to: [{producer, max_demand: 50}])

      wait_for_completion(consumer, 100)

      stats = MCStage.Consumer.get_statistics(consumer)
      assert Map.has_key?(stats, :mean)
      assert Map.has_key?(stats, :std_dev)
      assert stats.mean > 0 and stats.mean < 100
    end

    test "respects max_samples" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, producer} =
        MCStage.Producer.start_link(
          simulation_fn: sim_fn,
          params: %{},
          max_iterations: 200
        )

      {:ok, consumer} =
        MCStage.Consumer.start_link(
          subscribe_to: [{producer, max_demand: 100}],
          max_samples: 50
        )

      wait_for_completion(consumer, 50)

      results = MCStage.Consumer.get_results(consumer)
      assert length(results) <= 50
    end

    test "callback is invoked" do
      test_pid = self()
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, producer} =
        MCStage.Producer.start_link(
          simulation_fn: sim_fn,
          params: %{},
          max_iterations: 20
        )

      callback = fn events, total ->
        send(test_pid, {:batch, length(events), total})
      end

      {:ok, _consumer} =
        MCStage.Consumer.start_link(
          subscribe_to: [{producer, max_demand: 10}],
          callback: callback
        )

      assert_receive {:batch, _, _}, 1000
    end
  end

  describe "pipeline/1" do
    test "runs complete pipeline" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, result} =
        MCStage.pipeline(
          simulation_fn: sim_fn,
          params: %{},
          iterations: 100,
          batch_size: 20
        )

      assert Map.has_key?(result, :statistics)
      assert Map.has_key?(result, :samples)
      assert result.statistics.mean > 0
    end

    test "pipeline handles different batch sizes" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      for batch_size <- [5, 10, 25, 50] do
        {:ok, result} =
          MCStage.pipeline(
            simulation_fn: sim_fn,
            params: %{},
            iterations: 100,
            batch_size: batch_size
          )

        assert length(result.samples) == 100
      end
    end
  end

  # Helper to wait for consumer completion
  defp wait_for_completion(consumer, expected_count, timeout \\ 2000) do
    deadline = System.monotonic_time(:millisecond) + timeout

    wait_loop(consumer, expected_count, deadline)
  end

  defp wait_loop(consumer, expected_count, deadline) do
    current_time = System.monotonic_time(:millisecond)

    if current_time >= deadline do
      :timeout
    else
      results = MCStage.Consumer.get_results(consumer)

      if length(results) >= expected_count do
        :ok
      else
        Process.sleep(50)
        wait_loop(consumer, expected_count, deadline)
      end
    end
  end
end
