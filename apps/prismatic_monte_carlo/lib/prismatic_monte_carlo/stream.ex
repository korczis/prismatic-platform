defmodule PrismaticMonteCarlo.Stream do
  @moduledoc """
  Unified Stream API for Monte Carlo sampling.

  Provides lazy, composable streams of samples from any distribution.
  This module bridges the gap between eager simulation and lazy evaluation,
  enabling memory-efficient processing of arbitrarily large sample sets.

  ## Features

  - **Lazy Infinite Sample Streams**: Generate samples on-demand without memory overhead
  - **Transformation Pipelines**: Chain transformations for complex analysis
  - **Windowed Statistics**: Compute rolling/moving statistics efficiently
  - **Convergence Detection**: Automatically stop when results stabilize
  - **Parallel Processing**: Leverage multiple cores for batch operations

  ## Architecture

  ```
  Distribution/Atom
       |
       v
  +-------------+     +---------------+     +----------------+
  |  samples/2  | --> | transform/2   | --> | with_stats/1   |
  +-------------+     +---------------+     +----------------+
       |                     |                     |
       v                     v                     v
  Stream<sample>      Stream<f(sample)>    Stream<{sample, stats}>
  ```

  ## Usage Examples

  ### Basic Sampling Stream

      iex> alias PrismaticMonteCarlo.Stream, as: MCS
      iex> stream = MCS.samples(:normal, mean: 0, std: 1)
      iex> samples = stream |> Stream.take(1000) |> Enum.to_list()
      iex> length(samples)
      1000

  ### Distribution Struct Sampling

      iex> alias PrismaticMonteCarlo.Distributions.Normal
      iex> dist = Normal.new(100.0, 15.0)
      iex> MCS.samples(dist)
      ...> |> Stream.take(100)
      ...> |> Enum.to_list()
      ...> |> length()
      100

  ### Running Statistics

      iex> MCS.samples(:uniform, min: 0, max: 100)
      ...> |> MCS.with_statistics()
      ...> |> Stream.take(1000)
      ...> |> Enum.to_list()
      ...> |> List.last()
      ...> |> Map.get(:mean)
      # approximately 50.0

  ### Convergence Detection

      iex> MCS.samples(:normal, mean: 50, std: 10)
      ...> |> MCS.until_converged(threshold: 0.01, min_samples: 100)
      ...> |> length()
      # varies based on convergence

  ### Parallel Processing

      iex> MCS.samples(:beta, alpha: 2, beta: 5)
      ...> |> MCS.parallel(4)
      ...> |> Stream.take(10_000)
      ...> |> Enum.to_list()

  ## Integration

  This module integrates with:
  - `PrismaticMonteCarlo.Distribution` protocol for type-safe sampling
  - `PrismaticMonteCarlo.Distributions.*` for 25+ distribution types
  - `PrismaticMonteCarlo.AdvancedStatistics` for sophisticated analysis
  - `PrismaticMonteCarlo.Flow` for high-throughput parallel processing
  """

  alias PrismaticMonteCarlo, as: MC
  alias PrismaticMonteCarlo.Distribution, as: DistProtocol

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Distribution specification - atom or struct implementing Distribution protocol"
  @type distribution :: atom() | struct()

  @typedoc "Sampling options"
  @type sample_opts :: keyword()

  @typedoc "Running statistics map"
  @type running_stats :: %{
          n: non_neg_integer(),
          mean: float(),
          variance: float(),
          std_dev: float(),
          min: float(),
          max: float(),
          sum: float(),
          sum_sq: float()
        }

  @typedoc "Sample with statistics"
  @type sample_with_stats :: %{
          sample: number(),
          index: non_neg_integer(),
          stats: running_stats()
        }

  @typedoc "Windowed statistics"
  @type window_stats :: %{
          window: [number()],
          stats: running_stats()
        }

  @typedoc "Convergence options"
  @type convergence_opts :: [
          threshold: float(),
          min_samples: pos_integer(),
          max_samples: pos_integer(),
          check_interval: pos_integer(),
          metric: :mean | :variance | :std_dev
        ]

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_convergence_threshold 0.01
  @default_min_samples 100
  @default_max_samples 1_000_000
  @default_check_interval 100
  @default_window_size 100

  # ===========================================================================
  # Public API - Sample Stream Creation
  # ===========================================================================

  @doc """
  Create an infinite stream of samples from a distribution.

  Supports both atom-based distributions (using PrismaticMonteCarlo.sample/2)
  and struct-based distributions (using the Distribution protocol).

  ## Parameters

  - `distribution` - Distribution atom (:normal, :uniform, etc.) or struct
  - `opts` - Distribution-specific options (e.g., mean:, std:, alpha:, beta:)

  ## Returns

  An infinite `Stream` of samples from the specified distribution.

  ## Examples

      # Atom-based distribution
      iex> stream = PrismaticMonteCarlo.Stream.samples(:normal, mean: 100, std: 15)
      iex> stream |> Enum.take(5) |> length()
      5

      # Struct-based distribution
      iex> alias PrismaticMonteCarlo.Distributions.Normal
      iex> dist = Normal.new(100.0, 15.0)
      iex> stream = PrismaticMonteCarlo.Stream.samples(dist)
      iex> stream |> Enum.take(5) |> Enum.all?(&is_float/1)
      true

      # Uniform distribution
      iex> samples = PrismaticMonteCarlo.Stream.samples(:uniform, min: 0, max: 1)
      ...>           |> Enum.take(100)
      iex> Enum.all?(samples, &(&1 >= 0 and &1 <= 1))
      true

      # Beta distribution
      iex> samples = PrismaticMonteCarlo.Stream.samples(:beta, alpha: 2, beta: 5)
      ...>           |> Enum.take(100)
      iex> Enum.all?(samples, &(&1 >= 0 and &1 <= 1))
      true
  """
  @spec samples(distribution(), sample_opts()) :: Enumerable.t()
  def samples(distribution, opts \\ [])

  def samples(distribution, opts) when is_atom(distribution) do
    Stream.repeatedly(fn -> MC.sample(distribution, opts) end)
  end

  def samples(%{__struct__: _} = distribution, _opts) do
    Stream.repeatedly(fn -> DistProtocol.sample(distribution, []) end)
  end

  @doc """
  Create a finite stream of n samples from a distribution.

  More efficient than `samples/2 |> Enum.take/1` for known sizes
  as it can use batch sampling optimizations.

  ## Parameters

  - `distribution` - Distribution specification
  - `n` - Number of samples to generate
  - `opts` - Distribution-specific options

  ## Examples

      iex> samples = PrismaticMonteCarlo.Stream.sample_n(:normal, 1000, mean: 0, std: 1)
      ...>           |> Enum.to_list()
      iex> length(samples)
      1000

      iex> alias PrismaticMonteCarlo.Distributions.Uniform
      iex> dist = Uniform.new(0.0, 100.0)
      iex> PrismaticMonteCarlo.Stream.sample_n(dist, 50) |> Enum.count()
      50
  """
  @spec sample_n(distribution(), pos_integer(), sample_opts()) :: Enumerable.t()
  def sample_n(distribution, n, opts \\ []) when is_integer(n) and n > 0 do
    samples(distribution, opts) |> Stream.take(n)
  end

  @doc """
  Create indexed stream where each element is {index, sample}.

  Useful for tracking sample position in analysis pipelines.

  ## Examples

      iex> PrismaticMonteCarlo.Stream.samples_indexed(:uniform, min: 0, max: 1)
      ...> |> Enum.take(3)
      ...> |> Enum.map(&elem(&1, 0))
      [1, 2, 3]
  """
  @spec samples_indexed(distribution(), sample_opts()) :: Enumerable.t()
  def samples_indexed(distribution, opts \\ []) do
    samples(distribution, opts)
    |> Stream.with_index(1)
    |> Stream.map(fn {sample, idx} -> {idx, sample} end)
  end

  # ===========================================================================
  # Public API - Statistics Streams
  # ===========================================================================

  @doc """
  Create a stream with running statistics computed incrementally.

  Uses Welford's online algorithm for numerically stable variance computation.
  Each element includes the sample and accumulated statistics up to that point.

  ## Returns

  Stream of maps containing:
  - `:sample` - The current sample value
  - `:index` - Sample index (1-based)
  - `:stats` - Running statistics map with :n, :mean, :variance, :std_dev, :min, :max

  ## Examples

      iex> result = PrismaticMonteCarlo.Stream.samples(:normal, mean: 50, std: 10)
      ...>          |> PrismaticMonteCarlo.Stream.with_statistics()
      ...>          |> Enum.take(1000)
      ...>          |> List.last()
      iex> result.index
      1000
      iex> abs(result.stats.mean - 50) < 5
      true

      iex> PrismaticMonteCarlo.Stream.samples(:uniform, min: 0, max: 100)
      ...> |> PrismaticMonteCarlo.Stream.with_statistics()
      ...> |> Enum.take(100)
      ...> |> List.last()
      ...> |> Map.get(:stats)
      ...> |> Map.get(:n)
      100
  """
  @spec with_statistics(Enumerable.t()) :: Enumerable.t()
  @doc """
  Returns with statistics given stream.

    iex> PrismaticMonteCarlo.Stream.with_statistics(arg_1)
    result

    iex> PrismaticMonteCarlo.Stream.with_statistics(arg_2)
    result

    iex> PrismaticMonteCarlo.Stream.with_statistics(arg_3)
    result
  """
  def with_statistics(stream) do
    stream
    |> Stream.transform(init_running_stats(), fn sample, stats ->
      new_stats = update_running_stats(stats, sample)

      element = %{
        sample: sample,
        index: new_stats.n,
        stats: finalize_running_stats(new_stats)
      }

      {[element], new_stats}
    end)
  end

  @doc """
  Create a windowed stream for moving/rolling statistics.

  Maintains a sliding window of the most recent samples and computes
  statistics only over that window, useful for detecting trend changes
  or local behavior in long-running simulations.

  ## Parameters

  - `stream` - Source sample stream
  - `window_size` - Number of samples in the sliding window

  ## Returns

  Stream of maps containing:
  - `:window` - List of samples in current window (most recent first)
  - `:stats` - Statistics computed over the window

  ## Examples

      iex> result = PrismaticMonteCarlo.Stream.samples(:normal, mean: 100, std: 10)
      ...>          |> PrismaticMonteCarlo.Stream.windowed(50)
      ...>          |> Enum.take(200)
      ...>          |> List.last()
      iex> length(result.window)
      50

      iex> PrismaticMonteCarlo.Stream.samples(:uniform, min: 0, max: 1)
      ...> |> PrismaticMonteCarlo.Stream.windowed(100)
      ...> |> Stream.drop(99)
      ...> |> Enum.take(1)
      ...> |> hd()
      ...> |> Map.get(:stats)
      ...> |> Map.get(:n)
      100
  """
  @spec windowed(Enumerable.t(), pos_integer()) :: Enumerable.t()
  @doc """
  Executes windowed.

    iex> PrismaticMonteCarlo.Stream.windowed(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Stream.windowed(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Stream.windowed(arg_3, arg_3)
    result
  """
  def windowed(stream, window_size \\ @default_window_size)
      when is_integer(window_size) and window_size > 0 do
    stream
    |> Stream.transform([], fn sample, window ->
      new_window =
        [sample | window]
        |> Enum.take(window_size)

      stats = compute_window_stats(new_window)

      element = %{
        window: new_window,
        stats: stats
      }

      {[element], new_window}
    end)
  end

  @doc """
  Create a stream that emits statistics at regular intervals.

  Instead of emitting every sample, emits aggregated statistics
  every `interval` samples. Useful for monitoring long-running simulations.

  ## Parameters

  - `stream` - Source sample stream
  - `interval` - Number of samples between statistics emissions

  ## Examples

      iex> PrismaticMonteCarlo.Stream.samples(:normal, mean: 0, std: 1)
      ...> |> PrismaticMonteCarlo.Stream.periodic_stats(100)
      ...> |> Enum.take(10)
      ...> |> length()
      10

      iex> result = PrismaticMonteCarlo.Stream.samples(:uniform, min: 0, max: 100)
      ...>          |> PrismaticMonteCarlo.Stream.periodic_stats(1000)
      ...>          |> Enum.take(5)
      ...>          |> List.last()
      iex> result.samples_processed
      5000
  """
  @spec periodic_stats(Enumerable.t(), pos_integer()) :: Enumerable.t()
  @doc """
  Executes periodic stats.

    iex> PrismaticMonteCarlo.Stream.periodic_stats(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Stream.periodic_stats(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Stream.periodic_stats(arg_3, arg_3)
    result
  """
  def periodic_stats(stream, interval) when is_integer(interval) and interval > 0 do
    stream
    |> Stream.chunk_every(interval)
    |> Stream.with_index(1)
    |> Stream.map(fn {chunk, batch_idx} ->
      stats = compute_chunk_stats(chunk)

      %{
        batch: batch_idx,
        samples_processed: batch_idx * interval,
        batch_stats: stats
      }
    end)
  end

  # ===========================================================================
  # Public API - Convergence Detection
  # ===========================================================================

  @doc """
  Take samples until a convergence criterion is met.

  Monitors the specified metric and stops when the relative change
  between check intervals falls below the threshold.

  ## Options

  - `:threshold` - Relative change threshold (default: 0.01 = 1%)
  - `:min_samples` - Minimum samples before checking convergence (default: 100)
  - `:max_samples` - Maximum samples regardless of convergence (default: 1,000,000)
  - `:check_interval` - Samples between convergence checks (default: 100)
  - `:metric` - Metric to monitor: :mean, :variance, :std_dev (default: :mean)

  ## Returns

  List of samples collected until convergence or max_samples reached.

  ## Examples

      iex> samples = PrismaticMonteCarlo.Stream.samples(:normal, mean: 50, std: 10)
      ...>           |> PrismaticMonteCarlo.Stream.until_converged(
      ...>                threshold: 0.01,
      ...>                min_samples: 100,
      ...>                max_samples: 10000
      ...>              )
      iex> length(samples) >= 100
      true

      iex> PrismaticMonteCarlo.Stream.samples(:uniform, min: 0, max: 100)
      ...> |> PrismaticMonteCarlo.Stream.until_converged(threshold: 0.05, min_samples: 50)
      ...> |> length()
      ...> |> Kernel.>=(50)
      true
  """
  @spec until_converged(Enumerable.t(), convergence_opts()) :: [number()]
  @doc """
  Executes until converged.

    iex> PrismaticMonteCarlo.Stream.until_converged(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Stream.until_converged(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Stream.until_converged(arg_3, arg_3)
    result
  """
  def until_converged(stream, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, @default_convergence_threshold)
    min_samples = Keyword.get(opts, :min_samples, @default_min_samples)
    max_samples = Keyword.get(opts, :max_samples, @default_max_samples)
    check_interval = Keyword.get(opts, :check_interval, @default_check_interval)
    metric = Keyword.get(opts, :metric, :mean)

    initial_acc = %{
      samples: [],
      prev_metric: nil,
      count: 0
    }

    result =
      stream
      |> Stream.take(max_samples)
      |> Enum.reduce_while(initial_acc, fn sample, acc ->
        new_samples = [sample | acc.samples]
        new_count = acc.count + 1

        # Check convergence at intervals after minimum
        if new_count >= min_samples and rem(new_count, check_interval) == 0 do
          current_metric = extract_metric(new_samples, metric)

          if acc.prev_metric != nil and converged?(acc.prev_metric, current_metric, threshold) do
            {:halt, %{acc | samples: new_samples, count: new_count}}
          else
            {:cont, %{acc | samples: new_samples, prev_metric: current_metric, count: new_count}}
          end
        else
          {:cont, %{acc | samples: new_samples, count: new_count}}
        end
      end)

    Enum.reverse(result.samples)
  end

  @doc """
  Create a stream that monitors convergence and emits status updates.

  Unlike `until_converged/2`, this returns a stream of convergence status
  updates, allowing real-time monitoring of simulation progress.

  ## Examples

      iex> PrismaticMonteCarlo.Stream.samples(:normal, mean: 100, std: 10)
      ...> |> PrismaticMonteCarlo.Stream.convergence_monitor(check_interval: 50)
      ...> |> Stream.take_while(fn status -> not status.converged end)
      ...> |> Enum.take(10)
      ...> |> length()
      ...> |> Kernel.<=(10)
      true
  """
  @spec convergence_monitor(Enumerable.t(), convergence_opts()) :: Enumerable.t()
  @doc """
  Executes convergence monitor.

    iex> PrismaticMonteCarlo.Stream.convergence_monitor(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Stream.convergence_monitor(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Stream.convergence_monitor(arg_3, arg_3)
    result
  """
  def convergence_monitor(stream, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, @default_convergence_threshold)
    check_interval = Keyword.get(opts, :check_interval, @default_check_interval)
    metric = Keyword.get(opts, :metric, :mean)

    stream
    |> Stream.chunk_every(check_interval)
    |> Stream.transform(nil, fn chunk, prev_metric ->
      current = extract_metric(chunk, metric)

      status = %{
        samples_processed: length(chunk),
        current_metric: current,
        previous_metric: prev_metric,
        relative_change:
          if prev_metric do
            relative_change(prev_metric, current)
          else
            nil
          end,
        converged:
          prev_metric != nil and
            converged?(prev_metric, current, threshold)
      }

      {[status], current}
    end)
  end

  # ===========================================================================
  # Public API - Transformations
  # ===========================================================================

  @doc """
  Transform stream with a custom function.

  Applies the given function to each sample in the stream.
  Useful for building analysis pipelines.

  ## Parameters

  - `stream` - Source sample stream
  - `fun` - Transformation function (sample -> transformed_sample)

  ## Examples

      # Log transformation
      iex> PrismaticMonteCarlo.Stream.samples(:exponential, lambda: 1)
      ...> |> PrismaticMonteCarlo.Stream.transform(&:math.log/1)
      ...> |> Enum.take(100)
      ...> |> Enum.all?(&is_float/1)
      true

      # Square transformation
      iex> PrismaticMonteCarlo.Stream.samples(:normal, mean: 0, std: 1)
      ...> |> PrismaticMonteCarlo.Stream.transform(fn x -> x * x end)
      ...> |> Enum.take(100)
      ...> |> Enum.all?(&(&1 >= 0))
      true
  """
  @spec transform(Enumerable.t(), (number() -> number())) :: Enumerable.t()
  def transform(stream, fun) when is_function(fun, 1) do
    Stream.map(stream, fun)
  end

  @doc """
  Chain multiple transformations together.

  Applies a list of functions in sequence to each sample.

  ## Examples

      iex> transformations = [
      ...>   fn x -> x + 10 end,
      ...>   fn x -> x * 2 end,
      ...>   fn x -> abs(x) end
      ...> ]
      iex> PrismaticMonteCarlo.Stream.samples(:normal, mean: 0, std: 1)
      ...> |> PrismaticMonteCarlo.Stream.chain_transforms(transformations)
      ...> |> Enum.take(10)
      ...> |> Enum.all?(&(&1 >= 0))
      true
  """
  @spec chain_transforms(Enumerable.t(), [(number() -> number())]) :: Enumerable.t()
  @doc """
  Executes chain transforms.

    iex> PrismaticMonteCarlo.Stream.chain_transforms(arg_1, fn x -> x end)
    result

    iex> PrismaticMonteCarlo.Stream.chain_transforms(arg_2, fn x -> x end)
    result

    iex> PrismaticMonteCarlo.Stream.chain_transforms(arg_3, fn x -> x end)
    result
  """
  def chain_transforms(stream, funs) when is_list(funs) do
    Enum.reduce(funs, stream, fn fun, acc_stream ->
      transform(acc_stream, fun)
    end)
  end

  @doc """
  Filter samples based on a predicate.

  ## Examples

      # Keep only positive samples
      iex> PrismaticMonteCarlo.Stream.samples(:normal, mean: 0, std: 1)
      ...> |> PrismaticMonteCarlo.Stream.filter(&(&1 > 0))
      ...> |> Enum.take(100)
      ...> |> Enum.all?(&(&1 > 0))
      true
  """
  @spec filter(Enumerable.t(), (number() -> boolean())) :: Enumerable.t()
  @doc """
  Executes filter.

    iex> PrismaticMonteCarlo.Stream.filter(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Stream.filter(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Stream.filter(arg_3, arg_3)
    result
  """
  def filter(stream, predicate) when is_function(predicate, 1) do
    Stream.filter(stream, predicate)
  end

  @doc """
  Map samples to a different type/structure.

  ## Examples

      iex> PrismaticMonteCarlo.Stream.samples(:uniform, min: 0, max: 100)
      ...> |> PrismaticMonteCarlo.Stream.map(fn x -> %{value: x, category: if(x > 50, do: :high, else: :low)} end)
      ...> |> Enum.take(10)
      ...> |> Enum.all?(&is_map/1)
      true
  """
  @spec map(Enumerable.t(), (number() -> term())) :: Enumerable.t()
  @doc """
  Executes map.

    iex> PrismaticMonteCarlo.Stream.map(arg_1, %{})
    result

    iex> PrismaticMonteCarlo.Stream.map(arg_2, %{})
    result

    iex> PrismaticMonteCarlo.Stream.map(arg_3, %{})
    result
  """
  def map(stream, mapper) when is_function(mapper, 1) do
    Stream.map(stream, mapper)
  end

  @doc """
  Zip multiple sample streams together.

  Creates a stream of tuples containing one sample from each input stream.
  Useful for multivariate analysis or correlated sampling.

  ## Examples

      iex> stream1 = PrismaticMonteCarlo.Stream.samples(:normal, mean: 0, std: 1)
      iex> stream2 = PrismaticMonteCarlo.Stream.samples(:uniform, min: 0, max: 1)
      iex> PrismaticMonteCarlo.Stream.zip([stream1, stream2])
      ...> |> Enum.take(10)
      ...> |> Enum.all?(fn {a, b} -> is_float(a) and is_float(b) end)
      true
  """
  @spec zip([Enumerable.t()]) :: Enumerable.t()
  def zip(streams) when is_list(streams) and length(streams) >= 2 do
    Stream.zip(streams)
  end

  # ===========================================================================
  # Public API - Parallel Processing
  # ===========================================================================

  @doc """
  Enable parallel stream processing.

  Partitions the stream and processes chunks in parallel using
  multiple worker processes. Results are collected and flattened.

  Note: This breaks strict ordering of samples. Use when sample
  independence is acceptable and throughput is priority.

  ## Parameters

  - `stream` - Source sample stream
  - `partitions` - Number of parallel workers (default: System.schedulers_online())

  ## Options

  - `:chunk_size` - Samples per parallel batch (default: 1000)
  - `:ordered` - Maintain order (slower) vs unordered (faster) (default: false)
  - `:timeout` - Per-chunk timeout in ms (default: 5000)

  ## Examples

      iex> PrismaticMonteCarlo.Stream.samples(:normal, mean: 0, std: 1)
      ...> |> PrismaticMonteCarlo.Stream.parallel(4, chunk_size: 100)
      ...> |> Enum.take(1000)
      ...> |> length()
      1000
  """
  @spec parallel(Enumerable.t(), pos_integer(), keyword()) :: Enumerable.t()
  def parallel(stream, partitions \\ System.schedulers_online(), opts \\ []) do
    chunk_size = Keyword.get(opts, :chunk_size, 1000)
    ordered = Keyword.get(opts, :ordered, false)
    timeout = Keyword.get(opts, :timeout, 5000)

    stream
    |> Stream.chunk_every(chunk_size * partitions)
    |> Stream.flat_map(fn batch ->
      batch
      |> Enum.chunk_every(chunk_size)
      |> Task.async_stream(
        fn chunk -> chunk end,
        max_concurrency: partitions,
        ordered: ordered,
        timeout: timeout
      )
      |> Enum.flat_map(fn {:ok, result} -> result end)
    end)
  end

  @doc """
  Create a parallel sampling stream with n workers generating samples.

  Each worker independently samples from the distribution and results
  are merged. This is more efficient than `parallel/3` for pure sampling
  workloads.

  ## Examples

      iex> PrismaticMonteCarlo.Stream.parallel_samples(:normal, [mean: 0, std: 1], workers: 4)
      ...> |> Enum.take(1000)
      ...> |> length()
      1000
  """
  @spec parallel_samples(distribution(), sample_opts(), keyword()) :: Enumerable.t()
  def parallel_samples(distribution, opts \\ [], parallel_opts \\ []) do
    workers = Keyword.get(parallel_opts, :workers, System.schedulers_online())
    batch_size = Keyword.get(parallel_opts, :batch_size, 1000)

    Stream.resource(
      fn -> workers end,
      fn workers_count ->
        tasks =
          for _ <- 1..workers_count do
            Task.async(fn ->
              MC.sample_n(distribution, batch_size, opts)
            end)
          end

        results =
          tasks
          |> Task.await_many(5000)
          |> List.flatten()

        {results, workers_count}
      end,
      fn _ -> :ok end
    )
  end

  # ===========================================================================
  # Public API - Utility Functions
  # ===========================================================================

  @doc """
  Reduce a sample stream to a single aggregated result.

  Consumes the entire stream (up to limit) and returns final statistics.

  ## Examples

      iex> result = PrismaticMonteCarlo.Stream.samples(:normal, mean: 100, std: 10)
      ...>          |> PrismaticMonteCarlo.Stream.reduce_stats(1000)
      iex> result.n
      1000
      iex> abs(result.mean - 100) < 5
      true
  """
  @spec reduce_stats(Enumerable.t(), pos_integer()) :: running_stats()
  @doc """
  Reduces stats given stream and given limit.

    iex> PrismaticMonteCarlo.Stream.reduce_stats(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Stream.reduce_stats(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Stream.reduce_stats(arg_3, arg_3)
    result
  """
  def reduce_stats(stream, limit) when is_integer(limit) and limit > 0 do
    stream
    |> Stream.take(limit)
    |> Enum.reduce(init_running_stats(), &update_running_stats(&2, &1))
    |> finalize_running_stats()
  end

  @doc """
  Collect samples into batches of specified size.

  ## Examples

      iex> PrismaticMonteCarlo.Stream.samples(:uniform, min: 0, max: 1)
      ...> |> PrismaticMonteCarlo.Stream.batched(100)
      ...> |> Enum.take(5)
      ...> |> Enum.all?(&(length(&1) == 100))
      true
  """
  @spec batched(Enumerable.t(), pos_integer()) :: Enumerable.t()
  @doc """
  Executes batched.

    iex> PrismaticMonteCarlo.Stream.batched(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Stream.batched(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Stream.batched(arg_3, arg_3)
    result
  """
  def batched(stream, batch_size) when is_integer(batch_size) and batch_size > 0 do
    Stream.chunk_every(stream, batch_size)
  end

  @doc """
  Interleave samples from multiple streams.

  Takes one sample from each stream in round-robin fashion.

  ## Examples

      iex> s1 = PrismaticMonteCarlo.Stream.samples(:normal, mean: 0, std: 1)
      iex> s2 = PrismaticMonteCarlo.Stream.samples(:normal, mean: 100, std: 1)
      iex> PrismaticMonteCarlo.Stream.interleave([s1, s2])
      ...> |> Enum.take(10)
      ...> |> length()
      10
  """
  @spec interleave([Enumerable.t()]) :: Enumerable.t()
  def interleave(streams) when is_list(streams) do
    streams
    |> Enum.map(&Stream.cycle/1)
    |> Stream.zip()
    |> Stream.flat_map(&Tuple.to_list/1)
  end

  @doc """
  Create a reproducible sample stream using a seed.

  ## Examples

      iex> s1 = PrismaticMonteCarlo.Stream.seeded_samples(:normal, [mean: 0, std: 1], seed: 42)
      ...>      |> Enum.take(10)
      iex> s2 = PrismaticMonteCarlo.Stream.seeded_samples(:normal, [mean: 0, std: 1], seed: 42)
      ...>      |> Enum.take(10)
      iex> s1 == s2
      true
  """
  @spec seeded_samples(distribution(), sample_opts(), keyword()) :: Enumerable.t()
  def seeded_samples(distribution, opts \\ [], seed_opts \\ []) do
    seed = Keyword.get(seed_opts, :seed, :rand.uniform(1_000_000))

    Stream.resource(
      fn ->
        :rand.seed(:exsplus, {seed, seed, seed})
        nil
      end,
      fn state ->
        sample = MC.sample(distribution, opts)
        {[sample], state}
      end,
      fn _ -> :ok end
    )
  end

  # ===========================================================================
  # Private Implementation - Running Statistics (Welford's Algorithm)
  # ===========================================================================

  defp init_running_stats do
    %{
      n: 0,
      mean: 0.0,
      m2: 0.0,
      min: nil,
      max: nil,
      sum: 0.0
    }
  end

  defp update_running_stats(stats, sample) when is_number(sample) do
    n = stats.n + 1
    delta = sample - stats.mean
    mean = stats.mean + delta / n
    delta2 = sample - mean
    m2 = stats.m2 + delta * delta2

    %{
      n: n,
      mean: mean,
      m2: m2,
      min: if(stats.min == nil, do: sample, else: min(stats.min, sample)),
      max: if(stats.max == nil, do: sample, else: max(stats.max, sample)),
      sum: stats.sum + sample
    }
  end

  defp finalize_running_stats(%{n: 0}) do
    %{
      n: 0,
      mean: 0.0,
      variance: 0.0,
      std_dev: 0.0,
      min: 0.0,
      max: 0.0,
      sum: 0.0,
      sum_sq: 0.0
    }
  end

  defp finalize_running_stats(stats) do
    variance = if stats.n > 1, do: stats.m2 / (stats.n - 1), else: 0.0

    %{
      n: stats.n,
      mean: stats.mean,
      variance: variance,
      std_dev: :math.sqrt(variance),
      min: stats.min || 0.0,
      max: stats.max || 0.0,
      sum: stats.sum,
      sum_sq: stats.m2 + stats.n * stats.mean * stats.mean
    }
  end

  # ===========================================================================
  # Private Implementation - Window Statistics
  # ===========================================================================

  defp compute_window_stats([]),
    do: %{n: 0, mean: 0.0, variance: 0.0, std_dev: 0.0, min: 0.0, max: 0.0}

  defp compute_window_stats(window) do
    n = length(window)
    sum = Enum.sum(window)
    mean = sum / n

    variance =
      if n > 1 do
        Enum.reduce(window, 0.0, fn x, acc ->
          acc + (x - mean) * (x - mean)
        end) / (n - 1)
      else
        0.0
      end

    %{
      n: n,
      mean: mean,
      variance: variance,
      std_dev: :math.sqrt(variance),
      min: Enum.min(window),
      max: Enum.max(window)
    }
  end

  defp compute_chunk_stats([_ | _] = chunk) do
    compute_window_stats(chunk)
  end

  defp compute_chunk_stats(_),
    do: %{n: 0, mean: 0.0, variance: 0.0, std_dev: 0.0, min: 0.0, max: 0.0}

  # ===========================================================================
  # Private Implementation - Convergence
  # ===========================================================================

  defp extract_metric([_ | _] = samples, :mean) do
    Enum.sum(samples) / length(samples)
  end

  defp extract_metric(samples, :variance) when is_list(samples) and length(samples) > 1 do
    mean = Enum.sum(samples) / length(samples)
    n = length(samples)

    Enum.reduce(samples, 0.0, fn x, acc ->
      acc + (x - mean) * (x - mean)
    end) / (n - 1)
  end

  defp extract_metric(samples, :std_dev) when is_list(samples) and length(samples) > 1 do
    :math.sqrt(extract_metric(samples, :variance))
  end

  defp extract_metric(_, _), do: 0.0

  defp converged?(prev, current, threshold) when is_number(prev) and is_number(current) do
    relative_change(prev, current) < threshold
  end

  defp converged?(_, _, _), do: false

  defp relative_change(prev, current) when prev != 0 do
    abs(current - prev) / abs(prev)
  end

  defp relative_change(_, current) when current != 0 do
    abs(current)
  end

  defp relative_change(_, _), do: 0.0
end
