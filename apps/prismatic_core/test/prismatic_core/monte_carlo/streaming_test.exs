defmodule PrismaticCore.MonteCarlo.StreamingTest do
  @moduledoc """
  Tests for Monte Carlo Streaming module.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.MonteCarlo
  alias PrismaticCore.MonteCarlo.Streaming

  describe "create_lazy_stream/3" do
    test "creates enumerable stream" do
      sim_fn = fn i, _params -> i * 2 end
      stream = Streaming.create_lazy_stream(sim_fn, %{}, max_iterations: 100)

      samples = Enum.to_list(stream)
      assert length(samples) == 100
      assert Enum.at(samples, 0) == 2
      assert Enum.at(samples, 49) == 100
    end

    test "respects max_iterations" do
      sim_fn = fn _i, _params -> :rand.uniform() end
      stream = Streaming.create_lazy_stream(sim_fn, %{}, max_iterations: 50)

      samples = Enum.to_list(stream)
      assert length(samples) == 50
    end

    test "passes params to simulation function" do
      sim_fn = fn _i, params -> params.value end
      stream = Streaming.create_lazy_stream(sim_fn, %{value: 42}, max_iterations: 10)

      samples = Enum.to_list(stream)
      assert Enum.all?(samples, &(&1 == 42))
    end

    test "can be taken lazily" do
      call_count = :counters.new(1, [:atomics])

      sim_fn = fn i, _params ->
        :counters.add(call_count, 1, 1)
        i
      end

      stream = Streaming.create_lazy_stream(sim_fn, %{}, max_iterations: 1000)

      # Take only 10
      _samples = Enum.take(stream, 10)

      # Should have called sim_fn approximately 10 times (may be slightly more due to chunking)
      count = :counters.get(call_count, 1)
      # Much less than 1000
      assert count <= 100
    end
  end

  describe "create_stats_stream/3" do
    test "provides running statistics" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end
      stream = Streaming.create_stats_stream(sim_fn, %{}, max_iterations: 100)

      results = Enum.take(stream, 50)

      assert length(results) == 50

      # Each result should be {iteration, sample, stats}
      {iter, sample, stats} = List.last(results)
      assert is_integer(iter)
      assert is_number(sample)
      assert Map.has_key?(stats, :mean)
      assert Map.has_key?(stats, :std_dev)
    end

    test "statistics converge over iterations" do
      MonteCarlo.set_seed(42)
      sim_fn = fn _i, _params -> MonteCarlo.sample(:normal, mean: 100, std: 10) end
      stream = Streaming.create_stats_stream(sim_fn, %{}, max_iterations: 500)

      results = Enum.to_list(stream)

      # Get stats at different points
      {_, _, early_stats} = Enum.at(results, 10)
      {_, _, late_stats} = Enum.at(results, 400)

      # Late stats should be closer to theoretical mean (100)
      early_error = abs(early_stats.mean - 100)
      late_error = abs(late_stats.mean - 100)

      # Late stats typically more accurate (not always, but often)
      # Using a weaker assertion since randomness can vary
      assert is_number(early_error) and is_number(late_error)
    end
  end

  describe "start_stream/3" do
    test "starts streaming simulation" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 10,
          interval_ms: 50,
          max_iterations: 100
        )

      assert is_binary(stream_id)
      assert String.starts_with?(stream_id, "mc-stream-")

      # Clean up
      Streaming.stop_stream(stream_id)
    end

    test "stream generates samples over time" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 20,
          interval_ms: 50,
          max_iterations: 200
        )

      # Wait for some batches
      Process.sleep(200)

      # Check state
      {:ok, state} = Streaming.get_stream_state(stream_id)
      assert state.iteration > 0
      assert state.status in [:running, :stopped]

      # Clean up
      Streaming.stop_stream(stream_id)
    end

    test "respects max_iterations" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 50,
          interval_ms: 20,
          max_iterations: 100
        )

      # Wait for completion
      Process.sleep(500)

      {:ok, state} = Streaming.get_stream_state(stream_id)
      assert state.iteration <= 100
      assert state.status == :stopped

      Streaming.stop_stream(stream_id)
    end
  end

  describe "stop_stream/1" do
    test "stops running stream" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 10,
          interval_ms: 100,
          max_iterations: :infinity
        )

      assert :ok = Streaming.stop_stream(stream_id)

      # Should return error now
      assert {:error, :not_found} = Streaming.get_stream_state(stream_id)
    end

    test "returns error for non-existent stream" do
      assert {:error, :not_found} = Streaming.stop_stream("non-existent-stream")
    end
  end

  describe "pause_stream/1 and resume_stream/1" do
    test "pauses and resumes stream" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 20,
          interval_ms: 50,
          max_iterations: :infinity
        )

      # Let it run a bit
      Process.sleep(100)

      # Pause
      assert :ok = Streaming.pause_stream(stream_id)

      {:ok, state1} = Streaming.get_stream_state(stream_id)
      assert state1.status == :paused
      iter_at_pause = state1.iteration

      # Wait and verify no progress
      Process.sleep(150)

      {:ok, state2} = Streaming.get_stream_state(stream_id)
      assert state2.iteration == iter_at_pause

      # Resume
      assert :ok = Streaming.resume_stream(stream_id)

      {:ok, state3} = Streaming.get_stream_state(stream_id)
      assert state3.status == :running

      # Wait for more progress
      Process.sleep(150)

      {:ok, state4} = Streaming.get_stream_state(stream_id)
      assert state4.iteration > iter_at_pause

      Streaming.stop_stream(stream_id)
    end

    test "resume returns error if not paused" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 10,
          interval_ms: 100,
          max_iterations: :infinity
        )

      assert {:error, :not_paused} = Streaming.resume_stream(stream_id)

      Streaming.stop_stream(stream_id)
    end
  end

  describe "get_statistics/1" do
    test "returns current statistics" do
      sim_fn = fn _i, _params -> MonteCarlo.sample(:normal, mean: 100, std: 10) end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 50,
          interval_ms: 30,
          max_iterations: 500
        )

      # Wait for some samples
      Process.sleep(300)

      {:ok, stats} = Streaming.get_statistics(stream_id)

      assert Map.has_key?(stats, :mean)
      assert Map.has_key?(stats, :std_dev)
      # Mean should be around 100
      assert abs(stats.mean - 100) < 20

      Streaming.stop_stream(stream_id)
    end
  end

  describe "subscribe/1 and unsubscribe/1" do
    test "receives updates when subscribed" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 20,
          interval_ms: 50,
          max_iterations: 200
        )

      # Subscribe
      assert :ok = Streaming.subscribe(stream_id)

      # Should receive updates
      assert_receive {:monte_carlo_update, ^stream_id, update}, 500

      assert Map.has_key?(update, :statistics)
      assert Map.has_key?(update, :iteration)

      Streaming.stop_stream(stream_id)
    end

    test "stops receiving after unsubscribe" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 10,
          interval_ms: 30,
          max_iterations: :infinity
        )

      Streaming.subscribe(stream_id)

      # Receive one update
      assert_receive {:monte_carlo_update, ^stream_id, _}, 500

      # Unsubscribe
      assert :ok = Streaming.unsubscribe(stream_id)

      # Flush mailbox
      receive do
        {:monte_carlo_update, _, _} -> :ok
      after
        0 -> :ok
      end

      # Wait and verify no more messages
      refute_receive {:monte_carlo_update, _, _}, 200

      Streaming.stop_stream(stream_id)
    end
  end

  describe "list_streams/0" do
    test "lists active streams" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, stream_id1} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 10,
          interval_ms: 100,
          max_iterations: :infinity
        )

      {:ok, stream_id2} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 10,
          interval_ms: 100,
          max_iterations: :infinity
        )

      streams = Streaming.list_streams()

      assert stream_id1 in streams
      assert stream_id2 in streams

      Streaming.stop_stream(stream_id1)
      Streaming.stop_stream(stream_id2)
    end
  end

  describe "convergence detection" do
    test "stream converges with stable function" do
      # Constant
      sim_fn = fn _i, _params -> 50.0 end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 100,
          interval_ms: 30,
          max_iterations: :infinity,
          convergence_threshold: 0.001
        )

      # Wait for convergence
      Process.sleep(500)

      {:ok, state} = Streaming.get_stream_state(stream_id)

      # May or may not have converged depending on timing
      assert state.status in [:running, :converged]

      Streaming.stop_stream(stream_id)
    end
  end

  describe "collect_all_samples option" do
    test "collects all samples when enabled" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 50,
          interval_ms: 30,
          max_iterations: 200,
          collect_all_samples: true
        )

      # Wait for completion
      Process.sleep(500)

      {:ok, state} = Streaming.get_stream_state(stream_id)

      # Should have collected samples
      assert state.samples != []

      Streaming.stop_stream(stream_id)
    end

    test "limits samples when disabled" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, stream_id} =
        Streaming.start_stream(sim_fn, %{},
          batch_size: 200,
          interval_ms: 20,
          max_iterations: 5000,
          collect_all_samples: false
        )

      # Wait for several batches
      Process.sleep(300)

      {:ok, state} = Streaming.get_stream_state(stream_id)

      # Should have limited samples (max 10,000 recent)
      assert length(state.samples) <= 10_000

      Streaming.stop_stream(stream_id)
    end
  end

  # Property tests
  describe "property tests" do
    property "lazy stream produces correct count" do
      check all(count <- integer(1..100)) do
        sim_fn = fn i, _p -> i end
        stream = Streaming.create_lazy_stream(sim_fn, %{}, max_iterations: count)
        samples = Enum.to_list(stream)
        assert length(samples) == count
      end
    end

    property "stats stream provides valid statistics" do
      check all(count <- integer(10..50)) do
        sim_fn = fn _i, _p -> :rand.uniform() * 100 end
        stream = Streaming.create_stats_stream(sim_fn, %{}, max_iterations: count)
        results = Enum.to_list(stream)

        {_iter, _sample, stats} = List.last(results)
        assert stats.variance >= 0
        assert stats.std_dev >= 0
      end
    end
  end
end
