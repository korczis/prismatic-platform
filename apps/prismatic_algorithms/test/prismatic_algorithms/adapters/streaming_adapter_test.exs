defmodule PrismaticAlgorithms.Adapters.StreamingAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticAlgorithms.Adapters.StreamingAdapter

  describe "process_chunked/3" do
    test "processes data in chunks" do
      data = Enum.to_list(1..100)

      processor = fn chunk ->
        {:ok, Enum.sum(chunk)}
      end

      assert {:ok, result} = StreamingAdapter.process_chunked(data, processor, chunk_size: 10)
      assert result.total_chunks == 10
      assert result.total_elements == 100
      assert length(result.results) == 10

      # Verify sums
      assert Enum.sum(result.results) == Enum.sum(1..100)
    end

    test "handles overlap between chunks" do
      data = Enum.to_list(1..20)

      processor = fn chunk ->
        {:ok, length(chunk)}
      end

      assert {:ok, result} =
               StreamingAdapter.process_chunked(
                 data,
                 processor,
                 chunk_size: 10,
                 overlap: 5
               )

      # With overlap of 5, step is 5, so we get more chunks
      assert result.total_chunks > 2
    end

    test "processes chunks in parallel" do
      data = Enum.to_list(1..100)

      processor = fn chunk ->
        # Simulate some work
        Process.sleep(1)
        {:ok, Enum.sum(chunk)}
      end

      start_time = System.monotonic_time(:millisecond)

      assert {:ok, result} =
               StreamingAdapter.process_chunked(
                 data,
                 processor,
                 chunk_size: 10,
                 parallel: true,
                 max_concurrency: 4
               )

      end_time = System.monotonic_time(:millisecond)

      assert result.total_chunks == 10
      # Parallel should be faster than sequential (10 * 1ms)
      assert end_time - start_time < 50
    end

    test "handles processor errors" do
      data = Enum.to_list(1..30)

      processor = fn chunk ->
        if Enum.member?(chunk, 15) do
          {:error, :intentional_error}
        else
          {:ok, Enum.sum(chunk)}
        end
      end

      assert {:error, {:chunk_processing_failed, _errors}} =
               StreamingAdapter.process_chunked(data, processor, chunk_size: 10)
    end

    test "returns statistics about processing" do
      data = Enum.to_list(1..50)

      processor = fn chunk ->
        {:ok, Enum.sum(chunk)}
      end

      assert {:ok, result} = StreamingAdapter.process_chunked(data, processor, chunk_size: 10)

      assert Map.has_key?(result, :statistics)
      assert result.statistics.total_chunks == 5
      assert result.statistics.successful_chunks == 5
      assert result.statistics.avg_processing_time_us >= 0
    end
  end

  describe "create_stream/3" do
    test "creates a stream that processes elements" do
      source = Stream.iterate(1, &(&1 + 1))

      processor = fn x ->
        {:ok, x * 2}
      end

      stream = StreamingAdapter.create_stream(source, processor)

      # Take first 5 elements
      results = Enum.take(stream, 5)
      assert results == [2, 4, 6, 8, 10]
    end

    test "chunks before processing when specified" do
      source = Stream.iterate(1, &(&1 + 1))

      processor = fn chunk ->
        {:ok, Enum.sum(chunk)}
      end

      stream = StreamingAdapter.create_stream(source, processor, chunk_before_process: 3)

      # Take first 3 results (each is sum of 3 elements)
      results = Enum.take(stream, 3)
      # 1+2+3, 4+5+6, 7+8+9
      assert results == [6, 15, 24]
    end

    test "filters out errors" do
      source = Stream.iterate(1, &(&1 + 1))

      processor = fn x ->
        if rem(x, 2) == 0 do
          {:ok, x}
        else
          {:error, :odd_number}
        end
      end

      stream = StreamingAdapter.create_stream(source, processor)

      # Only even numbers should pass through
      results = Enum.take(stream, 5)
      assert results == [2, 4, 6, 8, 10]
    end
  end

  describe "windowed_stream/2" do
    test "creates sliding windows" do
      data = Enum.to_list(1..20)

      stream =
        StreamingAdapter.windowed_stream(
          data,
          window_size: 5,
          step_size: 2,
          processor: fn window -> {:ok, Enum.sum(window)} end
        )

      results = Enum.to_list(stream)

      assert results != []
      assert Enum.all?(results, fn r -> Map.has_key?(r, :window_index) end)
      assert Enum.all?(results, fn r -> Map.has_key?(r, :result) end)
    end

    test "creates tumbling windows" do
      data = Enum.to_list(1..20)

      stream =
        StreamingAdapter.windowed_stream(
          data,
          window_size: 5,
          step_size: 5,
          window_type: :tumbling
        )

      results = Enum.to_list(stream)

      # Should have exactly 4 windows (20 / 5)
      assert length(results) == 4
    end

    test "uses default processor" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0]

      stream =
        StreamingAdapter.windowed_stream(
          data,
          window_size: 5,
          step_size: 5
        )

      results = Enum.to_list(stream)

      # Default processor returns statistics
      first_result = hd(results).result
      assert match?({:ok, %{mean: _, count: _}}, first_result)
    end

    test "tracks processing time" do
      data = Enum.to_list(1..20)

      stream =
        StreamingAdapter.windowed_stream(
          data,
          window_size: 5,
          step_size: 5,
          processor: fn _window ->
            Process.sleep(1)
            {:ok, :done}
          end
        )

      results = Enum.to_list(stream)

      assert Enum.all?(results, fn r -> r.processing_time_us > 0 end)
    end
  end

  describe "process_with_windows/4" do
    test "processes and aggregates window results" do
      data = Enum.to_list(1..100)

      processor = fn window ->
        mean = Enum.sum(window) / length(window)
        {:ok, mean}
      end

      aggregator = fn means ->
        {:ok, Enum.sum(means) / length(means)}
      end

      assert {:ok, result} =
               StreamingAdapter.process_with_windows(
                 data,
                 processor,
                 aggregator,
                 window_size: 10,
                 step_size: 10
               )

      # Result should be approximately the mean of means
      assert is_float(result)
    end

    test "handles window processing errors" do
      data = Enum.to_list(1..50)

      processor = fn window ->
        if Enum.member?(window, 25) do
          {:error, :contains_25}
        else
          {:ok, Enum.sum(window)}
        end
      end

      aggregator = fn results -> {:ok, results} end

      assert {:error, {:window_processing_failed, _errors}} =
               StreamingAdapter.process_with_windows(data, processor, aggregator, window_size: 10)
    end
  end

  describe "batch_process/3" do
    test "processes multiple datasets in parallel" do
      datasets = [
        [1, 2, 3],
        [4, 5, 6],
        [7, 8, 9],
        [10, 11, 12]
      ]

      processor = fn dataset ->
        {:ok, Enum.sum(dataset)}
      end

      assert {:ok, results} =
               StreamingAdapter.batch_process(
                 datasets,
                 processor,
                 parallelism: 2
               )

      assert results == [6, 15, 24, 33]
    end

    test "skips errors when on_error is :skip" do
      datasets = [
        [1, 2, 3],
        :invalid,
        [7, 8, 9]
      ]

      processor = fn
        dataset when is_list(dataset) -> {:ok, Enum.sum(dataset)}
        _ -> {:error, :invalid_dataset}
      end

      assert {:ok, results} =
               StreamingAdapter.batch_process(
                 datasets,
                 processor,
                 on_error: :skip
               )

      assert results == [6, 24]
    end

    test "halts on error when on_error is :halt" do
      datasets = [
        [1, 2, 3],
        :invalid,
        [7, 8, 9]
      ]

      processor = fn
        dataset when is_list(dataset) -> {:ok, Enum.sum(dataset)}
        _ -> {:error, :invalid_dataset}
      end

      assert {:error, {:batch_failed, :invalid_dataset}} =
               StreamingAdapter.batch_process(datasets, processor, on_error: :halt)
    end

    test "collects all results including errors when on_error is :collect" do
      datasets = [
        [1, 2, 3],
        :invalid,
        [7, 8, 9]
      ]

      processor = fn
        dataset when is_list(dataset) -> {:ok, Enum.sum(dataset)}
        _ -> {:error, :invalid_dataset}
      end

      assert {:ok, results} =
               StreamingAdapter.batch_process(
                 datasets,
                 processor,
                 on_error: :collect
               )

      assert length(results) == 3
      assert Enum.any?(results, &match?({:error, _}, &1))
    end
  end

  describe "create_batch_processor/2" do
    test "accumulates and processes batches" do
      processor = fn batch ->
        {:ok, Enum.sum(batch)}
      end

      batch_proc = StreamingAdapter.create_batch_processor(processor, batch_size: 3)

      # Add items one by one
      batch_proc.add.(1)
      batch_proc.add.(2)
      # Triggers batch processing
      batch_proc.add.(3)
      batch_proc.add.(4)
      batch_proc.add.(5)

      # Flush remaining
      {:ok, results} = batch_proc.flush.()

      # Should have 2 batches: [1,2,3] -> 6 and [4,5] -> 9
      assert length(results) == 2

      batch_proc.stop.()
    end

    test "returns status" do
      processor = fn _batch -> {:ok, :processed} end

      batch_proc = StreamingAdapter.create_batch_processor(processor, batch_size: 5)

      batch_proc.add.(1)
      batch_proc.add.(2)

      status = batch_proc.status.()
      assert status.buffer_size == 2
      assert status.completed_batches == 0
      assert status.batch_size == 5

      batch_proc.stop.()
    end
  end

  describe "create_statistics_accumulator/1" do
    test "computes running statistics" do
      acc = StreamingAdapter.create_statistics_accumulator()

      acc.update.(1.0)
      acc.update.(2.0)
      acc.update.(3.0)
      acc.update.(4.0)
      acc.update.(5.0)

      stats = acc.get.()

      assert stats.count == 5
      assert_in_delta stats.mean, 3.0, 0.001
      assert stats.min == 1.0
      assert stats.max == 5.0
      assert stats.variance > 0

      acc.stop.()
    end

    test "handles batch updates" do
      acc = StreamingAdapter.create_statistics_accumulator()

      acc.update_batch.([1.0, 2.0, 3.0, 4.0, 5.0])

      stats = acc.get.()

      assert stats.count == 5
      assert_in_delta stats.mean, 3.0, 0.001

      acc.stop.()
    end

    test "resets statistics" do
      acc = StreamingAdapter.create_statistics_accumulator()

      acc.update_batch.([1.0, 2.0, 3.0])
      acc.reset.()

      stats = acc.get.()
      assert stats.count == 0
      assert stats.mean == 0.0

      acc.stop.()
    end
  end

  describe "stream_statistics/2" do
    test "computes statistics from stream" do
      stream = Stream.iterate(1.0, &(&1 + 1.0)) |> Stream.take(100)

      assert {:ok, stats} = StreamingAdapter.stream_statistics(stream)

      assert stats.count == 100
      assert_in_delta stats.mean, 50.5, 0.001
      assert stats.min == 1.0
      assert stats.max == 100.0
    end

    test "handles empty stream" do
      stream = Stream.take([], 0)

      assert {:ok, stats} = StreamingAdapter.stream_statistics(stream)
      assert stats.count == 0
    end
  end
end
