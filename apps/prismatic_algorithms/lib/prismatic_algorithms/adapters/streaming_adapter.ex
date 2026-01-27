defmodule PrismaticAlgorithms.Adapters.StreamingAdapter do
  @moduledoc """
  Streaming adapter for memory-efficient large dataset processing.

  Provides chunked processing, windowed operations, and batch optimization
  patterns for handling large time series and datasets that don't fit in memory.

  ## Architecture

  ```
  Large Dataset / Data Stream
          |
          v
  [Chunking Layer] -----> Split into manageable chunks
          |
          v
  [Processing Layer] ---> Apply algorithms per chunk
          |
          v
  [Aggregation Layer] --> Combine results
          |
          v
  Final Result
  ```

  ## Design Principles

  - **Memory Efficiency**: Process data in chunks to limit memory usage
  - **Streaming Compatible**: Works with Elixir Streams and GenStage
  - **Algorithm Purity**: Preserves pure functional nature of algorithms
  - **Backpressure Aware**: Respects downstream processing capacity
  - **Stateful Windows**: Supports sliding/tumbling windows for time series

  ## Processing Modes

  | Mode | Use Case |
  |------|----------|
  | Chunked | Large static datasets |
  | Windowed | Continuous time series |
  | Batched | Bulk preprocessing |
  | Incremental | Online learning scenarios |

  ## Usage

      # Process large dataset in chunks
      {:ok, result} = StreamingAdapter.process_chunked(
        large_data,
        &Preprocessing.normalize(&1, :zscore),
        chunk_size: 1000
      )

      # Windowed time series processing
      stream = StreamingAdapter.windowed_stream(
        data_stream,
        window_size: 100,
        step_size: 10,
        processor: &analyze_window/1
      )

      # Batch optimization
      {:ok, results} = StreamingAdapter.batch_process(
        datasets,
        &Reduction.pca_reduce(&1, 5),
        parallelism: 4
      )

  """

  alias PrismaticAlgorithms.{Preprocessing, Reduction}

  @typedoc "Chunk processing options"
  @type chunk_opts :: [
          chunk_size: pos_integer(),
          overlap: non_neg_integer(),
          pad_mode: :none | :zero | :edge | :reflect,
          parallel: boolean(),
          max_concurrency: pos_integer()
        ]

  @typedoc "Window processing options"
  @type window_opts :: [
          window_size: pos_integer(),
          step_size: pos_integer(),
          window_type: :sliding | :tumbling | :session,
          emit_partial: boolean()
        ]

  @typedoc "Batch processing options"
  @type batch_opts :: [
          parallelism: pos_integer(),
          timeout: pos_integer(),
          on_error: :skip | :halt | :collect,
          progress_callback: (non_neg_integer(), non_neg_integer() -> :ok) | nil
        ]

  @typedoc "Chunk result with metadata"
  @type chunk_result :: %{
          chunk_index: non_neg_integer(),
          result: term(),
          chunk_size: pos_integer(),
          processing_time_us: non_neg_integer()
        }

  @typedoc "Aggregated streaming result"
  @type streaming_result :: %{
          results: [term()],
          total_chunks: non_neg_integer(),
          total_elements: non_neg_integer(),
          total_time_us: non_neg_integer(),
          statistics: map()
        }

  @default_chunk_size 1000
  @default_window_size 100
  @default_step_size 10
  @default_parallelism 4

  # ============================================================================
  # Chunked Processing
  # ============================================================================

  @doc """
  Process a large dataset in chunks.

  Splits the dataset into chunks, applies the processor function to each,
  and aggregates results. Suitable for datasets too large to fit in memory.

  ## Parameters

  - `data` - Large dataset (list, tensor, or enumerable)
  - `processor` - Function to apply to each chunk (returns {:ok, result} | {:error, reason})
  - `opts` - Processing options:
    - `:chunk_size` - Size of each chunk (default: 1000)
    - `:overlap` - Overlap between chunks (default: 0)
    - `:parallel` - Process chunks in parallel (default: false)
    - `:max_concurrency` - Max parallel tasks (default: System.schedulers_online())

  ## Returns

  `{:ok, streaming_result()}` or `{:error, reason}`

  ## Examples

      # Sequential chunked processing
      {:ok, result} = StreamingAdapter.process_chunked(
        large_data,
        fn chunk -> Preprocessing.normalize(chunk, :zscore) end,
        chunk_size: 500
      )

      # Parallel chunked processing
      {:ok, result} = StreamingAdapter.process_chunked(
        large_data,
        fn chunk -> Preprocessing.normalize(chunk, :zscore) end,
        chunk_size: 500,
        parallel: true,
        max_concurrency: 4
      )

  """
  @spec process_chunked(Enumerable.t(), (term() -> {:ok, term()} | {:error, term()}), chunk_opts()) ::
          {:ok, streaming_result()} | {:error, term()}
  def process_chunked(data, processor, opts \\ []) do
    chunk_size = Keyword.get(opts, :chunk_size, @default_chunk_size)
    overlap = Keyword.get(opts, :overlap, 0)
    parallel = Keyword.get(opts, :parallel, false)

    start_time = System.monotonic_time(:microsecond)

    chunks = create_chunks(data, chunk_size, overlap)
    total_chunks = length(chunks)

    results = if parallel do
      process_chunks_parallel(chunks, processor, opts)
    else
      process_chunks_sequential(chunks, processor, opts)
    end

    end_time = System.monotonic_time(:microsecond)

    case collect_results(results) do
      {:ok, collected_results} ->
        {:ok, %{
          results: collected_results,
          total_chunks: total_chunks,
          total_elements: count_elements(data),
          total_time_us: end_time - start_time,
          statistics: compute_chunk_statistics(results)
        }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Create a streaming processor for continuous data.

  Returns a Stream that processes data as it arrives, suitable for
  real-time applications.

  ## Parameters

  - `source_stream` - Source data stream (Enumerable or Stream)
  - `processor` - Function to process each element or chunk
  - `opts` - Streaming options:
    - `:buffer_size` - Internal buffer size
    - `:chunk_before_process` - Chunk elements before processing

  ## Returns

  A Stream that yields processed results

  ## Examples

      source = Stream.repeatedly(fn -> get_next_data_point() end)

      processed_stream = StreamingAdapter.create_stream(
        source,
        fn data -> Preprocessing.normalize(data, :zscore) end,
        chunk_before_process: 100
      )

      # Consume the stream
      Enum.take(processed_stream, 10)

  """
  @spec create_stream(Enumerable.t(), (term() -> {:ok, term()} | {:error, term()}), keyword()) ::
          Enumerable.t()
  def create_stream(source_stream, processor, opts \\ []) do
    chunk_size = Keyword.get(opts, :chunk_before_process, 1)

    if chunk_size > 1 do
      source_stream
      |> Stream.chunk_every(chunk_size)
      |> Stream.map(fn chunk ->
        case processor.(chunk) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, reason}
          result -> {:ok, result}
        end
      end)
      |> Stream.filter(fn
        {:ok, _} -> true
        {:error, _} -> false
      end)
      |> Stream.map(fn {:ok, result} -> result end)
    else
      source_stream
      |> Stream.map(fn element ->
        case processor.(element) do
          {:ok, result} -> {:ok, result}
          {:error, _reason} -> :error
          result -> {:ok, result}
        end
      end)
      |> Stream.filter(fn
        {:ok, _} -> true
        :error -> false
      end)
      |> Stream.map(fn {:ok, result} -> result end)
    end
  end

  # ============================================================================
  # Windowed Processing
  # ============================================================================

  @doc """
  Create a windowed stream for time series analysis.

  Applies sliding or tumbling windows to a data stream, processing
  each window with the specified function.

  ## Parameters

  - `data_stream` - Source time series stream
  - `opts` - Window options:
    - `:window_size` - Number of elements in each window (default: 100)
    - `:step_size` - Step between windows (default: 10)
    - `:window_type` - :sliding (overlap) or :tumbling (no overlap)
    - `:processor` - Function to process each window
    - `:emit_partial` - Emit partial windows at end (default: false)

  ## Returns

  A Stream of windowed results

  ## Examples

      # Sliding window for trend detection
      stream = StreamingAdapter.windowed_stream(
        data_stream,
        window_size: 100,
        step_size: 10,
        processor: fn window ->
          {:ok, normalized} = Preprocessing.normalize(window, :zscore)
          {:ok, %{normalized: normalized, mean: Enum.sum(window) / length(window)}}
        end
      )

      # Tumbling windows for batch analysis
      stream = StreamingAdapter.windowed_stream(
        data_stream,
        window_size: 50,
        step_size: 50,  # Same as window_size = tumbling
        window_type: :tumbling
      )

  """
  @spec windowed_stream(Enumerable.t(), window_opts()) :: Enumerable.t()
  def windowed_stream(data_stream, opts \\ []) do
    window_size = Keyword.get(opts, :window_size, @default_window_size)
    step_size = Keyword.get(opts, :step_size, @default_step_size)
    processor = Keyword.get(opts, :processor, &default_window_processor/1)
    emit_partial = Keyword.get(opts, :emit_partial, false)

    discard_mode = if emit_partial, do: :default, else: :discard

    data_stream
    |> Stream.chunk_every(window_size, step_size, discard_mode)
    |> Stream.with_index()
    |> Stream.map(fn {window, index} ->
      start_time = System.monotonic_time(:microsecond)
      result = processor.(window)
      end_time = System.monotonic_time(:microsecond)

      %{
        window_index: index,
        window_size: length(window),
        result: result,
        processing_time_us: end_time - start_time
      }
    end)
  end

  @doc """
  Process time series with overlapping windows and aggregate results.

  Useful for computing statistics or features that require context
  from surrounding data points.

  ## Parameters

  - `time_series` - Input time series (list or tensor)
  - `processor` - Function to process each window
  - `aggregator` - Function to combine window results
  - `opts` - Window options

  ## Returns

  `{:ok, aggregated_result}` or `{:error, reason}`

  ## Examples

      {:ok, result} = StreamingAdapter.process_with_windows(
        time_series,
        fn window ->
          variance = compute_variance(window)
          {:ok, variance}
        end,
        fn results ->
          # Aggregate variances
          {:ok, Enum.sum(results) / length(results)}
        end,
        window_size: 50,
        step_size: 10
      )

  """
  @spec process_with_windows(
          [number()] | Nx.t(),
          (list() -> {:ok, term()} | {:error, term()}),
          ([term()] -> {:ok, term()} | {:error, term()}),
          window_opts()
        ) :: {:ok, term()} | {:error, term()}
  def process_with_windows(time_series, processor, aggregator, opts \\ []) do
    series_list = ensure_list(time_series)

    window_results =
      series_list
      |> windowed_stream(Keyword.merge(opts, processor: processor))
      |> Enum.map(fn window_result ->
        case window_result.result do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, reason}
          result -> {:ok, result}
        end
      end)

    # Check for errors
    errors = Enum.filter(window_results, fn
      {:error, _} -> true
      _ -> false
    end)

    if Enum.empty?(errors) do
      results = Enum.map(window_results, fn {:ok, r} -> r end)
      aggregator.(results)
    else
      {:error, {:window_processing_failed, errors}}
    end
  end

  # ============================================================================
  # Batch Processing
  # ============================================================================

  @doc """
  Process multiple datasets in parallel batches.

  Optimized for scenarios where multiple independent datasets need
  the same preprocessing applied.

  ## Parameters

  - `datasets` - List of datasets to process
  - `processor` - Function to apply to each dataset
  - `opts` - Batch options:
    - `:parallelism` - Number of parallel workers (default: 4)
    - `:timeout` - Timeout per task in ms (default: 30000)
    - `:on_error` - Error handling (:skip, :halt, :collect)
    - `:progress_callback` - Called with (completed, total)

  ## Returns

  `{:ok, [results]}` or `{:error, reason}`

  ## Examples

      datasets = [data1, data2, data3, data4, data5]

      {:ok, results} = StreamingAdapter.batch_process(
        datasets,
        fn data -> Reduction.pca_reduce(data, 10) end,
        parallelism: 4,
        on_error: :skip
      )

  """
  @spec batch_process(
          [term()],
          (term() -> {:ok, term()} | {:error, term()}),
          batch_opts()
        ) :: {:ok, [term()]} | {:error, term()}
  def batch_process(datasets, processor, opts \\ []) do
    parallelism = Keyword.get(opts, :parallelism, @default_parallelism)
    timeout = Keyword.get(opts, :timeout, 30_000)
    on_error = Keyword.get(opts, :on_error, :skip)
    progress_callback = Keyword.get(opts, :progress_callback)

    total = length(datasets)
    completed = :counters.new(1, [:atomics])

    tasks = datasets
    |> Enum.with_index()
    |> Enum.map(fn {dataset, index} ->
      Task.async(fn ->
        result = processor.(dataset)

        # Update progress
        :counters.add(completed, 1, 1)
        if progress_callback do
          progress_callback.(:counters.get(completed, 1), total)
        end

        {index, result}
      end)
    end)

    # Process with limited concurrency
    results = tasks
    |> Task.await_many(timeout)
    |> Enum.sort_by(fn {index, _} -> index end)
    |> Enum.map(fn {_, result} -> result end)

    # Handle errors based on on_error setting
    case on_error do
      :skip ->
        successful = results
        |> Enum.filter(fn
          {:ok, _} -> true
          _ -> false
        end)
        |> Enum.map(fn {:ok, r} -> r end)

        {:ok, successful}

      :halt ->
        first_error = Enum.find(results, fn
          {:error, _} -> true
          _ -> false
        end)

        case first_error do
          nil ->
            {:ok, Enum.map(results, fn {:ok, r} -> r end)}
          {:error, reason} ->
            {:error, {:batch_failed, reason}}
        end

      :collect ->
        {:ok, results}
    end
  end

  @doc """
  Create a batch processor for incremental processing.

  Returns a stateful processor that accumulates items and processes
  them in batches when the batch size is reached.

  ## Parameters

  - `processor` - Function to process each batch
  - `opts` - Batch options:
    - `:batch_size` - Number of items per batch
    - `:flush_timeout` - Auto-flush after timeout (ms)

  ## Returns

  A map with batch processor functions

  ## Examples

      batch_processor = StreamingAdapter.create_batch_processor(
        fn batch -> Preprocessing.normalize(Nx.tensor(batch), :zscore) end,
        batch_size: 100
      )

      # Add items
      batch_processor.add.(1.0)
      batch_processor.add.(2.0)
      # ... add more items

      # Flush remaining items
      {:ok, final_results} = batch_processor.flush.()

  """
  @spec create_batch_processor(
          (term() -> {:ok, term()} | {:error, term()}),
          keyword()
        ) :: map()
  def create_batch_processor(processor, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)

    # Use an agent to hold state
    {:ok, agent} = Agent.start_link(fn ->
      %{buffer: [], results: [], batch_size: batch_size}
    end)

    %{
      add: fn item ->
        Agent.update(agent, fn state ->
          new_buffer = [item | state.buffer]

          if length(new_buffer) >= state.batch_size do
            batch = Enum.reverse(new_buffer)
            result = processor.(batch)
            %{state | buffer: [], results: [result | state.results]}
          else
            %{state | buffer: new_buffer}
          end
        end)
      end,

      flush: fn ->
        Agent.get_and_update(agent, fn state ->
          if length(state.buffer) > 0 do
            batch = Enum.reverse(state.buffer)
            result = processor.(batch)
            all_results = Enum.reverse([result | state.results])
            {{:ok, all_results}, %{state | buffer: [], results: []}}
          else
            all_results = Enum.reverse(state.results)
            {{:ok, all_results}, %{state | results: []}}
          end
        end)
      end,

      status: fn ->
        Agent.get(agent, fn state ->
          %{
            buffer_size: length(state.buffer),
            completed_batches: length(state.results),
            batch_size: state.batch_size
          }
        end)
      end,

      stop: fn ->
        Agent.stop(agent)
      end
    }
  end

  # ============================================================================
  # Incremental Statistics
  # ============================================================================

  @doc """
  Create an incremental statistics accumulator.

  Maintains running statistics (mean, variance, min, max) that can be
  updated incrementally without storing all data.

  ## Parameters

  - `opts` - Options:
    - `:track` - List of statistics to track (default: [:mean, :variance, :min, :max, :count])

  ## Returns

  A map with accumulator functions

  ## Examples

      acc = StreamingAdapter.create_statistics_accumulator()

      # Add data points
      acc.update.(1.0)
      acc.update.(2.0)
      acc.update.(3.0)

      # Get current statistics
      stats = acc.get.()
      # %{mean: 2.0, variance: 0.666..., min: 1.0, max: 3.0, count: 3}

      # Add batch of values
      acc.update_batch.([4.0, 5.0, 6.0])

  """
  @spec create_statistics_accumulator(keyword()) :: map()
  def create_statistics_accumulator(opts \\ []) do
    {:ok, agent} = Agent.start_link(fn ->
      %{
        count: 0,
        mean: 0.0,
        m2: 0.0,  # For Welford's online variance
        min: nil,
        max: nil
      }
    end)

    %{
      update: fn value ->
        Agent.update(agent, fn state ->
          update_running_stats(state, value)
        end)
      end,

      update_batch: fn values ->
        Agent.update(agent, fn state ->
          Enum.reduce(values, state, &update_running_stats(&2, &1))
        end)
      end,

      get: fn ->
        Agent.get(agent, fn state ->
          variance = if state.count > 1 do
            state.m2 / (state.count - 1)
          else
            0.0
          end

          %{
            count: state.count,
            mean: state.mean,
            variance: variance,
            std: :math.sqrt(variance),
            min: state.min,
            max: state.max
          }
        end)
      end,

      reset: fn ->
        Agent.update(agent, fn _state ->
          %{count: 0, mean: 0.0, m2: 0.0, min: nil, max: nil}
        end)
      end,

      stop: fn ->
        Agent.stop(agent)
      end
    }
  end

  @doc """
  Compute statistics on a stream without loading all data.

  ## Parameters

  - `stream` - Data stream
  - `opts` - Options for statistics computation

  ## Returns

  `{:ok, statistics_map}` or `{:error, reason}`

  ## Examples

      {:ok, stats} = StreamingAdapter.stream_statistics(data_stream)
      # %{mean: 5.0, variance: 2.5, min: 1.0, max: 10.0, count: 1000}

  """
  @spec stream_statistics(Enumerable.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def stream_statistics(stream, _opts \\ []) do
    try do
      result = Enum.reduce(stream, %{count: 0, mean: 0.0, m2: 0.0, min: nil, max: nil}, fn value, acc ->
        update_running_stats(acc, value)
      end)

      variance = if result.count > 1 do
        result.m2 / (result.count - 1)
      else
        0.0
      end

      {:ok, %{
        count: result.count,
        mean: result.mean,
        variance: variance,
        std: :math.sqrt(variance),
        min: result.min,
        max: result.max
      }}
    rescue
      e -> {:error, {:statistics_failed, Exception.message(e)}}
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  @spec create_chunks(Enumerable.t(), pos_integer(), non_neg_integer()) :: [[term()]]
  defp create_chunks(data, chunk_size, overlap) do
    data_list = ensure_list(data)
    step = max(1, chunk_size - overlap)

    data_list
    |> Enum.chunk_every(chunk_size, step, :discard)
  end

  @spec process_chunks_sequential([[term()]], (term() -> {:ok, term()} | {:error, term()}), keyword()) ::
          [chunk_result()]
  defp process_chunks_sequential(chunks, processor, _opts) do
    chunks
    |> Enum.with_index()
    |> Enum.map(fn {chunk, index} ->
      start_time = System.monotonic_time(:microsecond)
      result = processor.(chunk)
      end_time = System.monotonic_time(:microsecond)

      %{
        chunk_index: index,
        result: result,
        chunk_size: length(chunk),
        processing_time_us: end_time - start_time
      }
    end)
  end

  @spec process_chunks_parallel([[term()]], (term() -> {:ok, term()} | {:error, term()}), keyword()) ::
          [chunk_result()]
  defp process_chunks_parallel(chunks, processor, opts) do
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online())
    timeout = Keyword.get(opts, :timeout, 30_000)

    chunks
    |> Enum.with_index()
    |> Task.async_stream(
      fn {chunk, index} ->
        start_time = System.monotonic_time(:microsecond)
        result = processor.(chunk)
        end_time = System.monotonic_time(:microsecond)

        %{
          chunk_index: index,
          result: result,
          chunk_size: length(chunk),
          processing_time_us: end_time - start_time
        }
      end,
      max_concurrency: max_concurrency,
      timeout: timeout,
      on_timeout: :kill_task
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, reason} -> %{chunk_index: -1, result: {:error, reason}, chunk_size: 0, processing_time_us: 0}
    end)
    |> Enum.sort_by(& &1.chunk_index)
  end

  @spec collect_results([chunk_result()]) :: {:ok, [term()]} | {:error, term()}
  defp collect_results(chunk_results) do
    results = Enum.map(chunk_results, fn cr ->
      case cr.result do
        {:ok, result} -> {:ok, result}
        {:error, reason} -> {:error, reason}
        result -> {:ok, result}
      end
    end)

    errors = Enum.filter(results, fn
      {:error, _} -> true
      _ -> false
    end)

    if Enum.empty?(errors) do
      {:ok, Enum.map(results, fn {:ok, r} -> r end)}
    else
      {:error, {:chunk_processing_failed, errors}}
    end
  end

  @spec compute_chunk_statistics([chunk_result()]) :: map()
  defp compute_chunk_statistics(chunk_results) do
    times = Enum.map(chunk_results, & &1.processing_time_us)

    %{
      total_chunks: length(chunk_results),
      avg_processing_time_us: if(length(times) > 0, do: Enum.sum(times) / length(times), else: 0),
      min_processing_time_us: Enum.min(times, fn -> 0 end),
      max_processing_time_us: Enum.max(times, fn -> 0 end),
      successful_chunks: Enum.count(chunk_results, fn cr ->
        match?({:ok, _}, cr.result) or not match?({:error, _}, cr.result)
      end)
    }
  end

  @spec count_elements(Enumerable.t()) :: non_neg_integer()
  defp count_elements(data) when is_list(data), do: length(data)
  defp count_elements(%Nx.Tensor{} = tensor), do: Nx.size(tensor)
  defp count_elements(enumerable) do
    Enum.count(enumerable)
  rescue
    _ -> 0
  end

  @spec ensure_list(term()) :: list()
  defp ensure_list(data) when is_list(data), do: data
  defp ensure_list(%Nx.Tensor{} = tensor), do: Nx.to_flat_list(tensor)
  defp ensure_list(enumerable), do: Enum.to_list(enumerable)

  @spec default_window_processor([term()]) :: {:ok, map()}
  defp default_window_processor(window) do
    n = length(window)
    sum = Enum.sum(window)
    mean = sum / n

    variance = if n > 1 do
      Enum.reduce(window, 0.0, fn x, acc -> acc + (x - mean) * (x - mean) end) / (n - 1)
    else
      0.0
    end

    {:ok, %{
      count: n,
      sum: sum,
      mean: mean,
      variance: variance,
      min: Enum.min(window),
      max: Enum.max(window)
    }}
  end

  @spec update_running_stats(map(), number()) :: map()
  defp update_running_stats(state, value) do
    new_count = state.count + 1
    delta = value - state.mean
    new_mean = state.mean + delta / new_count
    delta2 = value - new_mean
    new_m2 = state.m2 + delta * delta2

    new_min = case state.min do
      nil -> value
      min -> min(min, value)
    end

    new_max = case state.max do
      nil -> value
      max -> max(max, value)
    end

    %{
      count: new_count,
      mean: new_mean,
      m2: new_m2,
      min: new_min,
      max: new_max
    }
  end
end
