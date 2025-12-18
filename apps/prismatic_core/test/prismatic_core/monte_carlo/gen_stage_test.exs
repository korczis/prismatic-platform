defmodule PrismaticCore.MonteCarlo.GenStageTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.MonteCarlo.GenStage, as: MCStage

  describe "Producer" do
    test "produces samples on demand" do
      sim_fn = fn i, _params -> i * 2 end

      {:ok, producer} = MCStage.Producer.start_link(
        simulation_fn: sim_fn,
        params: %{},
        batch_size: 10,
        max_iterations: 100
      )

      # Subscribe manually
      GenStage.sync_subscribe(self(), to: producer, max_demand: 5)

      assert_receive {:producer, _ref, events}, 1000
      assert length(events) == 5
    end

    test "respects max_iterations" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, producer} = MCStage.Producer.start_link(
        simulation_fn: sim_fn,
        params: %{},
        max_iterations: 20
      )

      GenStage.sync_subscribe(self(), to: producer, max_demand: 100)

      # Should receive at most 20 events
      events = receive_all_events([])
      assert length(events) <= 20
    end

    test "seed provides reproducibility" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, p1} = MCStage.Producer.start_link(
        simulation_fn: sim_fn,
        params: %{},
        max_iterations: 10,
        seed: 12345
      )

      {:ok, p2} = MCStage.Producer.start_link(
        simulation_fn: sim_fn,
        params: %{},
        max_iterations: 10,
        seed: 12345
      )

      GenStage.sync_subscribe(self(), to: p1, max_demand: 10)
      events1 = receive_all_events([])

      GenStage.sync_subscribe(self(), to: p2, max_demand: 10)
      events2 = receive_all_events([])

      values1 = Enum.map(events1, & &1.value)
      values2 = Enum.map(events2, & &1.value)
      assert values1 == values2
    end
  end

  describe "ProducerConsumer" do
    test "transforms events" do
      sim_fn = fn i, _params -> i end

      {:ok, producer} = MCStage.Producer.start_link(
        simulation_fn: sim_fn,
        params: %{},
        max_iterations: 10
      )

      {:ok, transformer} = MCStage.ProducerConsumer.start_link(
        transform_fn: &(&1 * 10),
        subscribe_to: [{producer, max_demand: 5}]
      )

      GenStage.sync_subscribe(self(), to: transformer, max_demand: 10)

      events = receive_all_events([])
      values = Enum.map(events, & &1.value)
      # All values should be multiples of 10
      assert Enum.all?(values, &(rem(&1, 10) == 0))
    end
  end

  describe "Consumer" do
    test "collects results" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, producer} = MCStage.Producer.start_link(
        simulation_fn: sim_fn,
        params: %{},
        max_iterations: 50
      )

      {:ok, consumer} = MCStage.Consumer.start_link(
        subscribe_to: [{producer, max_demand: 20}]
      )

      # Wait for processing
      Process.sleep(200)

      results = MCStage.Consumer.get_results(consumer)
      assert length(results) <= 50
    end

    test "computes statistics" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, producer} = MCStage.Producer.start_link(
        simulation_fn: sim_fn,
        params: %{},
        max_iterations: 100
      )

      {:ok, consumer} = MCStage.Consumer.start_link(
        subscribe_to: [{producer, max_demand: 50}]
      )

      Process.sleep(300)

      stats = MCStage.Consumer.get_statistics(consumer)
      assert Map.has_key?(stats, :mean)
      assert Map.has_key?(stats, :std_dev)
      assert stats.mean > 0 and stats.mean < 100
    end

    test "respects max_samples" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, producer} = MCStage.Producer.start_link(
        simulation_fn: sim_fn,
        params: %{},
        max_iterations: 200
      )

      {:ok, consumer} = MCStage.Consumer.start_link(
        subscribe_to: [{producer, max_demand: 100}],
        max_samples: 50
      )

      Process.sleep(300)

      results = MCStage.Consumer.get_results(consumer)
      assert length(results) <= 50
    end

    test "callback is invoked" do
      test_pid = self()
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, producer} = MCStage.Producer.start_link(
        simulation_fn: sim_fn,
        params: %{},
        max_iterations: 20
      )

      callback = fn events, total ->
        send(test_pid, {:batch, length(events), total})
      end

      {:ok, _consumer} = MCStage.Consumer.start_link(
        subscribe_to: [{producer, max_demand: 10}],
        callback: callback
      )

      assert_receive {:batch, _, _}, 1000
    end
  end

  describe "pipeline/1" do
    test "runs complete pipeline" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, result} = MCStage.pipeline(
        simulation_fn: sim_fn,
        params: %{},
        iterations: 100,
        batch_size: 20
      )

      assert Map.has_key?(result, :statistics)
      assert Map.has_key?(result, :samples)
      assert result.statistics.mean > 0
    end
  end

  # Helper functions
  defp receive_all_events(acc) do
    receive do
      {_, _, events} when is_list(events) ->
        receive_all_events(acc ++ events)
    after
      200 -> acc
    end
  end
end
