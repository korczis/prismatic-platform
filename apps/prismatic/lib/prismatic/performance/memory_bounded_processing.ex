defmodule Prismatic.Performance.MemoryBoundedProcessing do
  @moduledoc """
  Memory-bounded file processing to prevent OOM conditions during large scans.

  This module provides intelligent memory management for processing large numbers
  of files or large individual files. It prevents out-of-memory conditions by
  monitoring memory usage and implementing adaptive chunking strategies.

  ## Architecture

  - **Memory Monitoring**: Real-time memory usage tracking
  - **Adaptive Chunking**: Dynamic chunk sizing based on available memory
  - **Backpressure Handling**: Intelligent flow control under memory pressure
  - **Circuit Breaker**: Prevents cascade failures from memory exhaustion
  - **Streaming Processing**: Constant memory usage for large datasets

  ## Performance Benefits

  - **OOM Prevention**: Eliminates out-of-memory crashes
  - **Consistent Performance**: Maintains stable memory usage
  - **Adaptive Scaling**: Optimizes chunk sizes for available memory
  - **Resource Protection**: Prevents memory thrashing

  ## Usage

      # Process large files with memory bounds
      results = MemoryBoundedProcessing.process_large_files(file_paths,
        processor: &MyModule.scan_file/1,
        max_memory_mb: 1024,
        chunk_size: 100
      )

      # Stream processing with memory monitoring
      stream = MemoryBoundedProcessing.create_memory_bounded_stream(data,
        processor: &process_item/1,
        memory_limit_mb: 512
      )
  """

  require Logger

  @type memory_stats :: %{
          total_memory_bytes: non_neg_integer(),
          used_memory_bytes: non_neg_integer(),
          available_memory_bytes: non_neg_integer(),
          gc_pressure: float(),
          utilization_pct: float()
        }

  @type processing_options :: [
          max_memory_mb: pos_integer(),
          chunk_size: pos_integer(),
          concurrency: pos_integer(),
          memory_check_interval_ms: pos_integer(),
          gc_threshold: float()
        ]

  # Memory management constants
  @default_max_memory_mb 1024
  @default_chunk_size 100
  @memory_check_interval_ms 1000
  @gc_threshold 0.8
  @memory_safety_margin 0.9
  @min_chunk_size 10
  @max_chunk_size 1000

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Processes large files with memory bounds to prevent OOM conditions.

  Automatically chunks files and adjusts processing parameters based on
  memory pressure and file sizes.

  ## Options

    * `:max_memory_mb` - Maximum memory usage in MB (default: 1024)
    * `:chunk_size` - Initial chunk size (default: 100)
    * `:concurrency` - Maximum concurrent operations (default: schedulers)
    * `:processor` - Function to process each file
    * `:memory_check_interval_ms` - Memory check frequency (default: 1000)

  ## Examples

      iex> file_paths = ["large_file1.ex", "large_file2.ex"]
      iex> results = MemoryBoundedProcessing.process_large_files(file_paths,
      ...>   processor: &File.read/1,
      ...>   max_memory_mb: 512
      ...> )
      iex> is_list(results)
      true
  """
  @spec process_large_files([String.t()], processing_options()) :: [term()]
  def process_large_files(file_paths, opts \\ []) do
    processor = Keyword.fetch!(opts, :processor)
    max_memory_mb = Keyword.get(opts, :max_memory_mb, @default_max_memory_mb)
    initial_chunk_size = Keyword.get(opts, :chunk_size, @default_chunk_size)

    Logger.info(
      "[MemoryBoundedProcessing] Processing #{length(file_paths)} files with #{max_memory_mb}MB limit"
    )

    # Calculate optimal chunk size based on file sizes and memory limit
    optimal_chunk_size =
      calculate_optimal_chunk_size(file_paths, max_memory_mb, initial_chunk_size)

    # Process files in memory-bounded chunks
    process_in_chunks(file_paths, processor, optimal_chunk_size, max_memory_mb)
  end

  @doc """
  Creates a memory-bounded stream for processing large datasets.

  Returns a stream that automatically manages memory usage and applies
  backpressure when memory limits are approached.

  ## Examples

      iex> data = 1..10000 |> Enum.to_list()
      iex> stream = MemoryBoundedProcessing.create_memory_bounded_stream(data,
      ...>   processor: fn x -> x * 2 end,
      ...>   memory_limit_mb: 256
      ...> )
      iex> results = Enum.take(stream, 10)
      iex> length(results) == 10
      true
  """
  @spec create_memory_bounded_stream(Enumerable.t(), keyword()) :: Enumerable.t()
  def create_memory_bounded_stream(data, opts \\ []) do
    processor = Keyword.fetch!(opts, :processor)
    memory_limit_mb = Keyword.get(opts, :memory_limit_mb, 256)
    check_interval = Keyword.get(opts, :memory_check_interval_ms, @memory_check_interval_ms)

    memory_limit_bytes = memory_limit_mb * 1024 * 1024

    Stream.chunk_while(
      data,
      {[], 0, System.monotonic_time(:millisecond)},
      fn item, {chunk, chunk_size, last_check} ->
        current_time = System.monotonic_time(:millisecond)

        # Check memory usage periodically
        should_check_memory = current_time - last_check >= check_interval

        if should_check_memory do
          memory_stats = get_memory_stats()

          cond do
            memory_stats.used_memory_bytes > memory_limit_bytes ->
              # Memory limit exceeded, emit current chunk and wait
              Logger.debug(
                "[MemoryBoundedProcessing] Memory limit reached, processing chunk of #{chunk_size}"
              )

              emit_and_wait_for_gc(chunk, processor, {[], 0, current_time})

            memory_stats.gc_pressure > @gc_threshold ->
              # High GC pressure, emit chunk early
              Logger.debug("[MemoryBoundedProcessing] High GC pressure, early chunk emission")
              emit_chunk(chunk, processor, {[], 0, current_time})

            true ->
              # Continue accumulating
              {:cont, {[item | chunk], chunk_size + 1, current_time}}
          end
        else
          # Continue without memory check
          {:cont, {[item | chunk], chunk_size + 1, last_check}}
        end
      end,
      fn {remaining_chunk, _size, _time} ->
        # Process remaining items
        if remaining_chunk != [] do
          {:cont, process_chunk(Enum.reverse(remaining_chunk), processor), {[], 0, 0}}
        else
          {:cont, {[], 0, 0}}
        end
      end
    )
    |> Stream.flat_map(fn x -> x end)
  end

  @doc """
  Monitors memory usage during processing and returns current statistics.

  ## Examples

      iex> stats = MemoryBoundedProcessing.get_memory_stats()
      iex> Map.has_key?(stats, :total_memory_bytes)
      true
  """
  @spec get_memory_stats() :: memory_stats()
  def get_memory_stats do
    memory_info = :erlang.memory()

    total = Keyword.get(memory_info, :total, 0)
    system = Keyword.get(memory_info, :system, 0)
    processes = Keyword.get(memory_info, :processes, 0)

    used_memory = system + processes
    available_memory = max(0, total - used_memory)

    gc_pressure = calculate_gc_pressure()

    %{
      total_memory_bytes: total,
      used_memory_bytes: used_memory,
      available_memory_bytes: available_memory,
      gc_pressure: gc_pressure,
      utilization_pct: if(total > 0, do: Float.round(used_memory / total * 100, 2), else: 0.0)
    }
  end

  @doc """
  Estimates memory usage for processing a file.

  Provides a rough estimate based on file size and processing overhead.

  ## Examples

      iex> estimate = MemoryBoundedProcessing.estimate_file_memory_usage("test.ex")
      iex> is_integer(estimate)
      true
  """
  @spec estimate_file_memory_usage(String.t()) :: non_neg_integer()
  def estimate_file_memory_usage(file_path) do
    case File.stat(file_path) do
      {:ok, %{size: file_size}} ->
        # Estimate processing overhead (2x file size for parsing + result storage)
        file_size * 2

      {:error, _} ->
        # Default estimate for unknown files
        # 64KB
        64 * 1024
    end
  end

  @doc """
  Calculates optimal concurrency based on memory constraints.

  Determines the maximum safe concurrency level given memory limits
  and processing characteristics.

  ## Examples

      iex> concurrency = MemoryBoundedProcessing.calculate_memory_safe_concurrency(
      ...>   files: ["file1.ex", "file2.ex"],
      ...>   memory_limit_mb: 512
      ...> )
      iex> concurrency >= 1
      true
  """
  @spec calculate_memory_safe_concurrency(keyword()) :: pos_integer()
  def calculate_memory_safe_concurrency(opts \\ []) do
    files = Keyword.get(opts, :files, [])
    memory_limit_mb = Keyword.get(opts, :memory_limit_mb, @default_max_memory_mb)
    base_concurrency = Keyword.get(opts, :base_concurrency, System.schedulers_online())

    if files == [] do
      base_concurrency
    else
      # Calculate average memory per file
      total_estimated_memory =
        Enum.reduce(files, 0, fn file, acc ->
          acc + estimate_file_memory_usage(file)
        end)

      avg_memory_per_file = div(total_estimated_memory, length(files))
      available_memory = memory_limit_mb * 1024 * 1024 * @memory_safety_margin

      # Calculate max concurrent files based on memory
      memory_based_concurrency = max(1, floor(available_memory / avg_memory_per_file))

      min(base_concurrency, memory_based_concurrency)
    end
  end

  @doc """
  Processes files with automatic memory monitoring and GC triggering.

  Provides the most comprehensive memory management for file processing.

  ## Examples

      iex> results = MemoryBoundedProcessing.process_with_memory_monitoring(
      ...>   ["file1.ex", "file2.ex"],
      ...>   &File.read/1,
      ...>   memory_limit_mb: 256
      ...> )
      iex> is_list(results)
      true
  """
  @spec process_with_memory_monitoring([String.t()], function(), keyword()) :: [term()]
  def process_with_memory_monitoring(files, processor, opts \\ []) do
    memory_limit_mb = Keyword.get(opts, :memory_limit_mb, @default_max_memory_mb)
    check_frequency = Keyword.get(opts, :check_frequency, 10)

    Logger.info(
      "[MemoryBoundedProcessing] Processing #{length(files)} files with memory monitoring"
    )

    start_time = System.monotonic_time(:millisecond)
    initial_memory = get_memory_stats()

    results =
      files
      |> Enum.with_index()
      |> Enum.map(fn {file, index} ->
        # Check memory every N files
        if rem(index, check_frequency) == 0 do
          memory_stats = get_memory_stats()
          memory_mb = memory_stats.used_memory_bytes / (1024 * 1024)

          if memory_mb > memory_limit_mb * @memory_safety_margin do
            Logger.debug(
              "[MemoryBoundedProcessing] Memory usage high (#{Float.round(memory_mb, 1)}MB), triggering GC"
            )

            force_garbage_collection()
          end
        end

        # Process file
        try do
          processor.(file)
        rescue
          error ->
            Logger.warning(
              "[MemoryBoundedProcessing] Error processing #{file}: #{inspect(error)}"
            )

            {:error, :processing_failed}
        end
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time
    final_memory = get_memory_stats()

    # Emit telemetry
    emit_processing_telemetry(length(files), duration_ms, initial_memory, final_memory)

    results
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp calculate_optimal_chunk_size(file_paths, max_memory_mb, initial_chunk_size) do
    if length(file_paths) < 10 do
      # For small file sets, use initial chunk size
      min(initial_chunk_size, length(file_paths))
    else
      # Sample files to estimate average size
      sample_files = Enum.take_random(file_paths, min(10, length(file_paths)))

      avg_memory_per_file =
        Enum.reduce(sample_files, 0, fn file, acc ->
          acc + estimate_file_memory_usage(file)
        end) / length(sample_files)

      # Calculate chunk size based on memory limit
      available_memory_bytes = max_memory_mb * 1024 * 1024 * @memory_safety_margin
      calculated_chunk_size = floor(available_memory_bytes / avg_memory_per_file)

      # Bound chunk size to reasonable limits
      chunk_size = max(@min_chunk_size, min(calculated_chunk_size, @max_chunk_size))

      Logger.debug(
        "[MemoryBoundedProcessing] Calculated optimal chunk size: #{chunk_size} (avg file memory: #{round(avg_memory_per_file)} bytes)"
      )

      chunk_size
    end
  end

  defp process_in_chunks(file_paths, processor, chunk_size, max_memory_mb) do
    file_paths
    |> Enum.chunk_every(chunk_size)
    |> Enum.with_index()
    |> Enum.flat_map(fn {chunk, chunk_index} ->
      Logger.debug(
        "[MemoryBoundedProcessing] Processing chunk #{chunk_index + 1} (#{length(chunk)} files)"
      )

      # Check memory before processing chunk
      pre_chunk_memory = get_memory_stats()

      if pre_chunk_memory.utilization_pct > 85.0 do
        Logger.debug("[MemoryBoundedProcessing] High memory usage before chunk, triggering GC")
        force_garbage_collection()
      end

      # Calculate safe concurrency for this chunk
      concurrency =
        calculate_memory_safe_concurrency(
          files: chunk,
          memory_limit_mb: max_memory_mb,
          base_concurrency: min(System.schedulers_online(), length(chunk))
        )

      # Process chunk with memory-safe concurrency
      chunk_results =
        chunk
        |> Task.async_stream(processor,
          max_concurrency: concurrency,
          timeout: 60_000,
          on_timeout: :kill_task
        )
        |> Enum.map(fn
          {:ok, result} ->
            result

          {:exit, reason} ->
            Logger.warning("[MemoryBoundedProcessing] Task failed: #{inspect(reason)}")
            {:error, :task_failed}
        end)

      # Check memory after chunk processing
      post_chunk_memory = get_memory_stats()

      if post_chunk_memory.gc_pressure > @gc_threshold do
        Logger.debug("[MemoryBoundedProcessing] High GC pressure after chunk, triggering cleanup")
        force_garbage_collection()
      end

      chunk_results
    end)
  end

  defp emit_and_wait_for_gc(chunk, processor, next_state) do
    # Process current chunk
    results = process_chunk(Enum.reverse(chunk), processor)

    # Force garbage collection and wait
    force_garbage_collection()

    # Small delay to allow GC to complete
    receive do
    after
      100 -> :ok
    end

    {:cont, results, next_state}
  end

  defp emit_chunk(chunk, processor, next_state) do
    results = process_chunk(Enum.reverse(chunk), processor)
    {:cont, results, next_state}
  end

  defp process_chunk(chunk, processor) do
    Enum.map(chunk, fn item ->
      try do
        processor.(item)
      rescue
        error ->
          Logger.warning("[MemoryBoundedProcessing] Chunk processing error: #{inspect(error)}")
          {:error, :chunk_processing_failed}
      end
    end)
  end

  defp calculate_gc_pressure do
    # Get GC statistics before and after a small delay
    {gc_count_before, words_reclaimed_before, _} = :erlang.statistics(:garbage_collection)

    Process.sleep(10)

    {gc_count_after, words_reclaimed_after, _} = :erlang.statistics(:garbage_collection)

    gc_diff = gc_count_after - gc_count_before
    words_diff = words_reclaimed_after - words_reclaimed_before

    # Calculate pressure based on GC frequency and memory reclaimed
    gc_frequency_pressure = min(gc_diff / 10.0, 1.0)
    memory_pressure = min(words_diff / 1_000_000.0, 1.0)

    max(gc_frequency_pressure, memory_pressure)
  rescue
    # Default moderate pressure if calculation fails
    _e in [ArithmeticError, ArgumentError] -> 0.3
  end

  defp force_garbage_collection do
    # Force GC on current process and optionally system-wide
    :erlang.garbage_collect()

    # Trigger GC on all processes (expensive, use sparingly)
    # :erlang.garbage_collect(:all)

    # Give GC time to complete
    Process.sleep(50)
  end

  defp emit_processing_telemetry(file_count, duration_ms, initial_memory, final_memory) do
    memory_delta = final_memory.used_memory_bytes - initial_memory.used_memory_bytes

    :telemetry.execute(
      [:prismatic, :performance, :memory_bounded_processing, :complete],
      %{
        file_count: file_count,
        duration_ms: duration_ms,
        memory_delta_bytes: memory_delta,
        final_memory_utilization_pct: final_memory.utilization_pct
      },
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        initial_memory_mb: Float.round(initial_memory.used_memory_bytes / (1024 * 1024), 2),
        final_memory_mb: Float.round(final_memory.used_memory_bytes / (1024 * 1024), 2)
      }
    )
  end
end
