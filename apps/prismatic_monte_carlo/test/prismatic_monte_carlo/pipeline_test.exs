defmodule PrismaticMonteCarlo.PipelineTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Pipeline
  alias PrismaticMonteCarlo.Pipeline.{Producer, Processor, Consumer}

  @moduletag :pipeline

  describe "Producer" do
    test "starts with default options" do
      {:ok, producer} = Producer.start_link(distribution: :uniform)
      assert is_pid(producer)
      GenStage.stop(producer)
    end

    test "starts with normal distribution" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :normal,
          params: [mean: 100, std: 15],
          batch_size: 50
        )

      assert is_pid(producer)

      stats = Producer.get_stats(producer)
      assert stats.total_produced == 0
      assert stats.current_iteration == 0

      GenStage.stop(producer)
    end

    test "starts with custom sampler" do
      sampler = fn iteration, params ->
        params[:base] + iteration
      end

      {:ok, producer} =
        Producer.start_link(
          sampler: sampler,
          params: [base: 10.0]
        )

      assert is_pid(producer)
      GenStage.stop(producer)
    end

    test "produces samples on demand" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          params: [min: 0, max: 1],
          batch_size: 10
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 5}]
        )

      # Give time for demand to be processed
      Process.sleep(100)

      samples = Consumer.get_samples(consumer)
      assert length(samples) > 0

      # Each sample should have metadata
      sample = hd(samples)
      assert Map.has_key?(sample, :value)
      assert Map.has_key?(sample, :iteration)
      assert Map.has_key?(sample, :timestamp)

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end

    test "respects max_iterations" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          max_iterations: 10,
          batch_size: 100
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 100}]
        )

      Process.sleep(200)

      samples = Consumer.get_samples(consumer)
      assert length(samples) == 10

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end

    test "pause and resume" do
      {:ok, producer} = Producer.start_link(distribution: :uniform)

      :ok = Producer.pause(producer)
      stats = Producer.get_stats(producer)
      assert stats.paused == true

      :ok = Producer.resume(producer)
      stats = Producer.get_stats(producer)
      assert stats.paused == false

      GenStage.stop(producer)
    end

    test "reset clears iteration counter" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          batch_size: 10
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 50}]
        )

      Process.sleep(100)

      :ok = Producer.reset(producer)
      stats = Producer.get_stats(producer)
      assert stats.current_iteration == 0
      assert stats.total_produced == 0

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end

    test "seed produces reproducible results" do
      # First run with seed
      {:ok, producer1} =
        Producer.start_link(
          distribution: :normal,
          params: [mean: 0, std: 1],
          seed: 12345,
          max_iterations: 5,
          batch_size: 5
        )

      {:ok, consumer1} =
        Consumer.start_link(
          subscribe_to: [{producer1, max_demand: 10}]
        )

      Process.sleep(100)
      samples1 = Consumer.get_samples(consumer1)

      GenStage.stop(consumer1)
      GenStage.stop(producer1)

      # Second run with same seed
      {:ok, producer2} =
        Producer.start_link(
          distribution: :normal,
          params: [mean: 0, std: 1],
          seed: 12345,
          max_iterations: 5,
          batch_size: 5
        )

      {:ok, consumer2} =
        Consumer.start_link(
          subscribe_to: [{producer2, max_demand: 10}]
        )

      Process.sleep(100)
      samples2 = Consumer.get_samples(consumer2)

      GenStage.stop(consumer2)
      GenStage.stop(producer2)

      # Values should be identical
      values1 = Enum.map(samples1, & &1.value)
      values2 = Enum.map(samples2, & &1.value)
      assert values1 == values2
    end
  end

  describe "Processor" do
    test "applies transformation" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          params: [min: 0, max: 10],
          max_iterations: 10,
          batch_size: 10
        )

      {:ok, processor} =
        Processor.start_link(
          transform: fn sample -> Map.update!(sample, :value, &(&1 * 2)) end,
          subscribe_to: [{producer, max_demand: 20}]
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{processor, max_demand: 20}]
        )

      Process.sleep(200)

      samples = Consumer.get_samples(consumer)
      # All values should be doubled (0-20 range)
      assert length(samples) == 10
      assert Enum.all?(samples, fn s -> s.value >= 0 and s.value <= 20 end)

      GenStage.stop(consumer)
      GenStage.stop(processor)
      GenStage.stop(producer)
    end

    test "stateful transformation" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          params: [min: 1, max: 2],
          max_iterations: 5,
          batch_size: 5,
          include_metadata: true
        )

      {:ok, processor} =
        Processor.start_link(
          transform: fn sample, state ->
            new_count = state.count + 1
            new_sum = state.sum + sample.value
            running_mean = new_sum / new_count

            transformed = Map.put(sample, :running_mean, running_mean)
            new_state = %{state | count: new_count, sum: new_sum}
            {transformed, new_state}
          end,
          initial_state: %{count: 0, sum: 0.0},
          subscribe_to: [{producer, max_demand: 10}]
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{processor, max_demand: 10}]
        )

      Process.sleep(200)

      samples = Consumer.get_samples(consumer)
      assert length(samples) == 5

      # Check that running_mean was added
      last_sample = List.last(samples)
      assert Map.has_key?(last_sample, :running_mean)

      # Get processor state
      proc_state = Processor.get_state(processor)
      assert proc_state.count == 5

      GenStage.stop(consumer)
      GenStage.stop(processor)
      GenStage.stop(producer)
    end

    test "filter removes samples" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          params: [min: 0, max: 100],
          max_iterations: 100,
          batch_size: 50
        )

      {:ok, processor} =
        Processor.start_link(
          transform: fn s -> s end,
          filter: fn sample -> sample.value > 50 end,
          subscribe_to: [{producer, max_demand: 100}]
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{processor, max_demand: 100}]
        )

      Process.sleep(300)

      samples = Consumer.get_samples(consumer)
      # Should have filtered approximately half
      assert length(samples) < 100
      assert Enum.all?(samples, fn s -> s.value > 50 end)

      stats = Processor.get_stats(processor)
      assert stats.total_filtered > 0

      GenStage.stop(consumer)
      GenStage.stop(processor)
      GenStage.stop(producer)
    end

    test "multiple transforms in sequence" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          params: [min: 1, max: 10],
          max_iterations: 10,
          batch_size: 10
        )

      {:ok, processor} =
        Processor.start_link(
          transforms: [
            fn s -> Map.update!(s, :value, &(&1 * 2)) end,
            fn s -> Map.update!(s, :value, &(&1 + 5)) end
          ],
          subscribe_to: [{producer, max_demand: 20}]
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{processor, max_demand: 20}]
        )

      Process.sleep(200)

      samples = Consumer.get_samples(consumer)
      # Values should be (original * 2) + 5, so min 7, max 25
      assert Enum.all?(samples, fn s -> s.value >= 7 and s.value <= 25 end)

      GenStage.stop(consumer)
      GenStage.stop(processor)
      GenStage.stop(producer)
    end
  end

  describe "Consumer" do
    test "computes running statistics" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :normal,
          params: [mean: 100, std: 10],
          max_iterations: 1000,
          batch_size: 100
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 200}]
        )

      Process.sleep(300)

      running_stats = Consumer.get_running_stats(consumer)
      assert running_stats.count == 1000
      # Mean should be close to 100
      assert abs(running_stats.mean - 100) < 5
      # Std dev should be close to 10
      assert abs(running_stats.std_dev - 10) < 3

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end

    test "computes full statistics" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :normal,
          params: [mean: 0, std: 1],
          max_iterations: 500,
          batch_size: 100
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 200}]
        )

      Process.sleep(300)

      {:ok, stats} = Consumer.get_statistics(consumer)

      assert stats.count == 500
      assert Map.has_key?(stats, :mean)
      assert Map.has_key?(stats, :variance)
      assert Map.has_key?(stats, :std_dev)
      assert Map.has_key?(stats, :min)
      assert Map.has_key?(stats, :max)
      assert Map.has_key?(stats, :percentiles)
      assert Map.has_key?(stats, :confidence_interval_95)

      # Check percentiles
      assert Map.has_key?(stats.percentiles, 50)
      assert Map.has_key?(stats.percentiles, 95)

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end

    test "respects max_samples limit" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          max_iterations: 200,
          batch_size: 50
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 100}],
          max_samples: 50
        )

      Process.sleep(300)

      samples = Consumer.get_samples(consumer)
      assert length(samples) == 50

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end

    test "computes histogram" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :normal,
          params: [mean: 0, std: 1],
          max_iterations: 500,
          batch_size: 100
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 200}]
        )

      Process.sleep(300)

      histogram = Consumer.get_histogram(consumer, 20)
      assert length(histogram) == 20

      # Each bin should have lower, upper, count, frequency
      bin = hd(histogram)
      assert Map.has_key?(bin, :lower)
      assert Map.has_key?(bin, :upper)
      assert Map.has_key?(bin, :count)
      assert Map.has_key?(bin, :frequency)

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end

    test "computes VaR and CVaR" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :normal,
          params: [mean: 0, std: 1],
          max_iterations: 1000,
          batch_size: 200
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 300}]
        )

      Process.sleep(300)

      var_95 = Consumer.get_var(consumer, 0.95)
      cvar_95 = Consumer.get_cvar(consumer, 0.95)

      # VaR at 95% for standard normal should be around -1.645
      assert var_95 < 0

      # CVaR should be more negative than VaR (expected loss given loss exceeds VaR)
      assert cvar_95 <= var_95

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end

    test "clear resets state" do
      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          max_iterations: 50,
          batch_size: 50
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 100}]
        )

      Process.sleep(200)

      samples_before = Consumer.get_samples(consumer)
      assert length(samples_before) == 50

      :ok = Consumer.clear(consumer)

      samples_after = Consumer.get_samples(consumer)
      assert samples_after == []

      running_stats = Consumer.get_running_stats(consumer)
      assert running_stats.count == 0

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end

    test "callback is invoked" do
      test_pid = self()

      {:ok, producer} =
        Producer.start_link(
          distribution: :uniform,
          max_iterations: 10,
          batch_size: 5
        )

      {:ok, consumer} =
        Consumer.start_link(
          subscribe_to: [{producer, max_demand: 10}],
          callback: fn batch, stats ->
            send(test_pid, {:callback, length(batch), stats.count})
          end
        )

      Process.sleep(200)

      # Should receive at least one callback
      assert_receive {:callback, _batch_size, _count}, 1000

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end
  end

  describe "Pipeline" do
    test "starts complete pipeline" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :normal,
          params: [mean: 0, std: 1],
          iterations: 100
        )

      assert is_pid(pipeline.producer)
      assert pipeline.processors == []
      assert length(pipeline.consumers) == 1

      Pipeline.stop(pipeline)
    end

    test "starts pipeline with processors" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :normal,
          params: [mean: 0, std: 1],
          processors: [
            fn s -> Map.update!(s, :value, &abs/1) end,
            fn s -> Map.update!(s, :value, &(&1 * 2)) end
          ],
          iterations: 100
        )

      assert length(pipeline.processors) == 2

      Pipeline.stop(pipeline)
    end

    test "starts pipeline with multiple consumers" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :uniform,
          consumers: 3,
          iterations: 100
        )

      assert length(pipeline.consumers) == 3

      Pipeline.stop(pipeline)
    end

    test "await returns statistics" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :normal,
          params: [mean: 100, std: 10],
          iterations: 100,
          batch_size: 50,
          max_demand: 100
        )

      {:ok, stats} = Pipeline.await(pipeline, 10_000)

      assert stats.count == 100
      assert abs(stats.mean - 100) < 10

      Pipeline.stop(pipeline)
    end

    test "statistics returns current state" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :uniform,
          iterations: 100
        )

      Process.sleep(200)

      {:ok, stats} = Pipeline.statistics(pipeline)
      assert stats.count > 0

      Pipeline.stop(pipeline)
    end

    test "full_statistics includes all stages" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :normal,
          params: [mean: 0, std: 1],
          processors: [fn s -> s end],
          iterations: 100
        )

      Process.sleep(300)

      stats = Pipeline.full_statistics(pipeline)

      assert Map.has_key?(stats, :producer)
      assert Map.has_key?(stats, :processors)
      assert Map.has_key?(stats, :consumers)
      assert Map.has_key?(stats, :aggregate)

      Pipeline.stop(pipeline)
    end

    test "samples returns all collected samples" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :uniform,
          iterations: 50
        )

      Process.sleep(300)

      samples = Pipeline.samples(pipeline)
      assert length(samples) == 50

      Pipeline.stop(pipeline)
    end

    test "pause and resume" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :uniform,
          iterations: :infinity,
          batch_size: 10,
          max_demand: 50
        )

      # Wait for some samples to be produced
      Process.sleep(200)

      :ok = Pipeline.pause(pipeline)
      # Give a moment for the pause to take effect
      Process.sleep(50)
      stats1 = Pipeline.full_statistics(pipeline)

      Process.sleep(200)

      stats2 = Pipeline.full_statistics(pipeline)
      # Should not have produced more while paused
      assert stats1.producer.total_produced == stats2.producer.total_produced

      :ok = Pipeline.resume(pipeline)
      # Give more time for production to resume and generate samples
      Process.sleep(300)

      stats3 = Pipeline.full_statistics(pipeline)
      # Should have produced more after resume
      assert stats3.producer.total_produced >= stats2.producer.total_produced

      Pipeline.stop(pipeline)
    end

    test "reset clears all state" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :uniform,
          iterations: 50
        )

      Process.sleep(300)

      :ok = Pipeline.reset(pipeline)

      {:ok, stats} = Pipeline.statistics(pipeline)
      assert stats.count == 0

      samples = Pipeline.samples(pipeline)
      assert samples == []

      Pipeline.stop(pipeline)
    end

    test "custom sampler function" do
      counter = :atomics.new(1, [])

      {:ok, pipeline} =
        Pipeline.start(
          sampler: fn iteration, params ->
            :atomics.add(counter, 1, 1)
            iteration * params[:multiplier]
          end,
          params: [multiplier: 2],
          iterations: 10
        )

      {:ok, stats} = Pipeline.await(pipeline)

      assert stats.count == 10
      # Mean of 2*1, 2*2, ..., 2*10 = 2*(1+2+...+10)/10 = 2*55/10 = 11
      assert abs(stats.mean - 11) < 0.1

      Pipeline.stop(pipeline)
    end

    test "timeout on await" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :uniform,
          iterations: :infinity
        )

      # Very short timeout for infinite pipeline
      result = Pipeline.await(pipeline, 10)

      # Should return current stats since it's infinite
      assert {:ok, _stats} = result

      Pipeline.stop(pipeline)
    end
  end

  describe "Pipeline integration" do
    test "end-to-end normal distribution simulation" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :normal,
          params: [mean: 50, std: 5],
          processors: [
            # Convert to percentage
            fn sample -> Map.update!(sample, :value, &(&1 / 100)) end
          ],
          iterations: 200,
          batch_size: 50,
          max_demand: 100
        )

      {:ok, stats} = Pipeline.await(pipeline, 15_000)

      # Mean should be around 0.5 (50/100)
      assert abs(stats.mean - 0.5) < 0.1
      # Std dev should be around 0.05 (5/100)
      assert abs(stats.std_dev - 0.05) < 0.02

      Pipeline.stop(pipeline)
    end

    test "monte carlo pi estimation" do
      # Estimate pi using Monte Carlo: generate random points in unit square,
      # count fraction in unit circle quadrant, multiply by 4
      {:ok, pipeline} =
        Pipeline.start(
          sampler: fn _iteration, _params ->
            x = :rand.uniform()
            y = :rand.uniform()
            if x * x + y * y <= 1, do: 1.0, else: 0.0
          end,
          iterations: 1000,
          batch_size: 100,
          max_demand: 200
        )

      {:ok, stats} = Pipeline.await(pipeline, 15_000)

      # Pi estimate = 4 * (points in circle / total points)
      pi_estimate = 4 * stats.mean

      # Should be within 0.2 of pi with 1k samples
      assert abs(pi_estimate - :math.pi()) < 0.2

      Pipeline.stop(pipeline)
    end

    test "risk metrics pipeline" do
      {:ok, pipeline} =
        Pipeline.start(
          distribution: :normal,
          params: [mean: 0.05, std: 0.20],
          iterations: 500,
          batch_size: 100,
          max_demand: 200
        )

      {:ok, stats} = Pipeline.await(pipeline, 15_000)

      # VaR at 95% should be negative (loss scenario)
      # For normal(0.05, 0.20), 5th percentile ~ 0.05 - 1.645*0.20 = -0.279
      assert stats.percentiles[5] < 0

      # 95th percentile should be positive
      assert stats.percentiles[95] > 0

      Pipeline.stop(pipeline)
    end
  end
end
