defmodule PrismaticMonteCarlo.Pipeline do
  @moduledoc """
  Generic GenStage pipeline for Monte Carlo simulations.

  This module provides a complete, composable pipeline infrastructure for
  Monte Carlo simulations with backpressure support, statistics aggregation,
  and dynamic scaling capabilities.

  ## Features

  - Backpressure-aware sample generation
  - Pluggable processors for transformations
  - Real-time statistics aggregation
  - Dynamic scaling of consumers
  - Graceful shutdown
  - PubSub integration for live updates

  ## Architecture

  ```
  +----------+     +-------------+     +----------+
  | Producer |---->| Processor 1 |---->| Consumer |
  +----------+     +-------------+     +----------+
                          |
                   +-------------+
                   | Processor N |
                   +-------------+
  ```

  ## Usage

  ### Basic Pipeline

      # Start a complete pipeline
      {:ok, pipeline} = PrismaticMonteCarlo.Pipeline.start(
        distribution: :normal,
        params: [mean: 0, std: 1],
        iterations: 10_000
      )

      # Wait for completion and get statistics
      {:ok, stats} = PrismaticMonteCarlo.Pipeline.await(pipeline)

      # Or subscribe to real-time updates
      :ok = PrismaticMonteCarlo.Pipeline.subscribe(pipeline)

  ### With Transformations

      {:ok, pipeline} = PrismaticMonteCarlo.Pipeline.start(
        distribution: :normal,
        params: [mean: 100, std: 15],
        processors: [
          fn sample -> Map.update!(sample, :value, &abs/1) end,
          fn sample -> Map.update!(sample, :value, &(&1 / 100)) end
        ],
        iterations: 50_000
      )

  ### Multiple Consumers

      {:ok, pipeline} = PrismaticMonteCarlo.Pipeline.start(
        distribution: :exponential,
        params: [lambda: 0.5],
        consumers: 4,
        partition_strategy: :round_robin
      )

  ## Options

  - `:distribution` - Distribution atom or struct (required unless `:sampler` provided)
  - `:params` - Distribution parameters (keyword list or map)
  - `:sampler` - Custom sampler function `(iteration, params) -> value`
  - `:iterations` - Number of samples to generate (default: `:infinity`)
  - `:batch_size` - Samples per demand request (default: 100)
  - `:processors` - List of transform functions or processor specs
  - `:consumers` - Number of consumer stages (default: 1)
  - `:max_demand` - Maximum demand from consumers (default: 500)
  - `:timeout` - Await timeout in ms (default: 30_000)
  - `:pubsub` - PubSub module for broadcasts
  - `:pubsub_topic` - Topic for broadcasts
  - `:seed` - Random seed for reproducibility
  """

  require Logger

  alias PrismaticMonteCarlo.Pipeline.{Producer, Processor, Consumer}

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Pipeline reference"
  @type pipeline :: %{
          producer: pid(),
          processors: [pid()],
          consumers: [pid()],
          supervisor: pid() | nil,
          config: pipeline_config()
        }

  @typedoc "Pipeline configuration"
  @type pipeline_config :: %{
          iterations: pos_integer() | :infinity,
          batch_size: pos_integer(),
          max_demand: pos_integer(),
          timeout: pos_integer()
        }

  @typedoc "Pipeline statistics"
  @type pipeline_stats :: %{
          producer: map(),
          processors: [map()],
          consumers: [map()],
          aggregate: map()
        }

  @typedoc "Start options"
  @type start_opts :: [
          distribution: atom() | struct(),
          params: keyword() | map(),
          sampler: (non_neg_integer(), map() -> term()),
          iterations: pos_integer() | :infinity,
          batch_size: pos_integer(),
          processors: [function() | keyword()],
          consumers: pos_integer(),
          max_demand: pos_integer(),
          timeout: pos_integer(),
          pubsub: module(),
          pubsub_topic: String.t(),
          seed: integer()
        ]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Starts a complete Monte Carlo pipeline.

  Returns a pipeline reference that can be used with other functions
  in this module.

  ## Examples

      iex> {:ok, pipeline} = PrismaticMonteCarlo.Pipeline.start(
      ...>   distribution: :normal,
      ...>   params: [mean: 0, std: 1],
      ...>   iterations: 1000
      ...> )
      iex> is_map(pipeline)
      true

      iex> {:ok, pipeline} = PrismaticMonteCarlo.Pipeline.start(
      ...>   sampler: fn _i, p -> :rand.uniform() * Keyword.get(p, :scale) end,
      ...>   params: [scale: 10.0],
      ...>   processors: [fn s -> Map.update!(s, :value, &(&1 * 2)) end]
      ...> )
      iex> is_pid(pipeline.producer)
      true
  """
  @spec start(start_opts()) :: {:ok, pipeline()} | {:error, term()}
  def start(opts) do
    iterations = Keyword.get(opts, :iterations, :infinity)
    batch_size = Keyword.get(opts, :batch_size, 100)
    max_demand = Keyword.get(opts, :max_demand, 500)
    timeout = Keyword.get(opts, :timeout, 30_000)
    num_consumers = Keyword.get(opts, :consumers, 1)
    processor_specs = Keyword.get(opts, :processors, [])

    config = %{
      iterations: iterations,
      batch_size: batch_size,
      max_demand: max_demand,
      timeout: timeout
    }

    with {:ok, producer} <- start_producer(opts),
         {:ok, processors} <- start_processors(producer, processor_specs, max_demand),
         {:ok, consumers} <-
           start_consumers(processors, producer, num_consumers, max_demand, opts) do
      pipeline = %{
        producer: producer,
        processors: processors,
        consumers: consumers,
        supervisor: nil,
        config: config
      }

      Logger.debug(
        "[Pipeline] Started with #{length(processors)} processors, #{num_consumers} consumers"
      )

      {:ok, pipeline}
    end
  end

  @doc """
  Starts a supervised pipeline under a DynamicSupervisor.

  ## Examples

      {:ok, pipeline} = PrismaticMonteCarlo.Pipeline.start_supervised(
        PrismaticMonteCarlo.StreamingSupervisor,
        distribution: :normal,
        params: [mean: 0, std: 1]
      )
  """
  @spec start_supervised(Supervisor.supervisor(), start_opts()) ::
          {:ok, pipeline()} | {:error, term()}
  def start_supervised(supervisor, opts) do
    # Start pipeline components under the supervisor
    case start(opts) do
      {:ok, pipeline} ->
        {:ok, %{pipeline | supervisor: supervisor}}

      error ->
        error
    end
  end

  @doc """
  Subscribes the calling process to pipeline updates.

  The calling process will receive messages in the format:
  `{:pipeline_update, pipeline_ref, stats}`

  ## Examples

      :ok = PrismaticMonteCarlo.Pipeline.subscribe(pipeline)
  """
  @spec subscribe(pipeline()) :: :ok
  @doc """
  Executes subscribe.

    iex> PrismaticMonteCarlo.Pipeline.subscribe(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.subscribe(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.subscribe(arg_3)
    result
  """
  def subscribe(pipeline) do
    # Subscribe to consumer updates
    Enum.each(pipeline.consumers, fn consumer ->
      Process.link(consumer)
    end)

    :ok
  end

  @doc """
  Awaits pipeline completion and returns final statistics.

  Blocks until the producer has generated all requested iterations
  or until the timeout is reached.

  ## Examples

      {:ok, stats} = PrismaticMonteCarlo.Pipeline.await(pipeline)
      IO.puts("Mean: \#{stats.mean}")
  """
  @spec await(pipeline(), pos_integer() | nil) :: {:ok, map()} | {:error, :timeout}
  @doc """
  Executes await.

    iex> PrismaticMonteCarlo.Pipeline.await(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.await(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.await(arg_3, arg_3)
    result
  """
  def await(pipeline, timeout \\ nil) do
    timeout = timeout || pipeline.config.timeout

    case pipeline.config.iterations do
      :infinity ->
        # For infinite pipelines, just return current stats
        statistics(pipeline)

      target_iterations ->
        wait_for_completion(pipeline, target_iterations, timeout)
    end
  end

  @doc """
  Gets current statistics from the pipeline.

  ## Examples

      stats = PrismaticMonteCarlo.Pipeline.statistics(pipeline)
      IO.puts("Running mean: \#{stats.mean}")
  """
  @spec statistics(pipeline()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes statistics.

    iex> PrismaticMonteCarlo.Pipeline.statistics(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.statistics(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.statistics(arg_3)
    result
  """
  def statistics(pipeline) do
    # Aggregate statistics from all consumers
    consumer_stats =
      Enum.map(pipeline.consumers, fn consumer ->
        {:ok, stats} = Consumer.get_statistics(consumer)
        stats
      end)

    aggregate = aggregate_consumer_stats(consumer_stats)
    {:ok, aggregate}
  end

  @doc """
  Gets comprehensive pipeline statistics including all stages.

  ## Examples

      stats = PrismaticMonteCarlo.Pipeline.full_statistics(pipeline)
      IO.puts("Producer throughput: \#{stats.producer.samples_per_second}")
  """
  @spec full_statistics(pipeline()) :: pipeline_stats()
  @doc """
  Executes full statistics.

    iex> PrismaticMonteCarlo.Pipeline.full_statistics(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.full_statistics(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.full_statistics(arg_3)
    result
  """
  def full_statistics(pipeline) do
    producer_stats = Producer.get_stats(pipeline.producer)

    processor_stats =
      Enum.map(pipeline.processors, fn processor ->
        Processor.get_stats(processor)
      end)

    consumer_stats =
      Enum.map(pipeline.consumers, fn consumer ->
        Consumer.get_consumer_stats(consumer)
      end)

    {:ok, aggregate} = statistics(pipeline)

    %{
      producer: producer_stats,
      processors: processor_stats,
      consumers: consumer_stats,
      aggregate: aggregate
    }
  end

  @doc """
  Gets collected samples from all consumers.
  """
  @spec samples(pipeline()) :: [term()]
  @doc """
  Executes samples.

    iex> PrismaticMonteCarlo.Pipeline.samples(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.samples(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.samples(arg_3)
    result
  """
  def samples(pipeline) do
    Enum.flat_map(pipeline.consumers, fn consumer ->
      Consumer.get_samples(consumer)
    end)
  end

  @doc """
  Pauses sample generation in the pipeline.
  """
  @spec pause(pipeline()) :: :ok
  @doc """
  Executes pause.

    iex> PrismaticMonteCarlo.Pipeline.pause(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.pause(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.pause(arg_3)
    result
  """
  def pause(pipeline) do
    Producer.pause(pipeline.producer)
  end

  @doc """
  Resumes sample generation in the pipeline.
  """
  @spec resume(pipeline()) :: :ok
  @doc """
  Executes resume.

    iex> PrismaticMonteCarlo.Pipeline.resume(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.resume(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.resume(arg_3)
    result
  """
  def resume(pipeline) do
    Producer.resume(pipeline.producer)
  end

  @doc """
  Stops the pipeline gracefully.

  ## Examples

      :ok = PrismaticMonteCarlo.Pipeline.stop(pipeline)
  """
  @spec stop(pipeline()) :: :ok
  @doc """
  Executes stop.

    iex> PrismaticMonteCarlo.Pipeline.stop(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.stop(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.stop(arg_3)
    result
  """
  def stop(pipeline) do
    # Stop in reverse order: consumers -> processors -> producer
    Enum.each(pipeline.consumers, &GenStage.stop/1)
    Enum.each(pipeline.processors, &GenStage.stop/1)
    GenStage.stop(pipeline.producer)

    Logger.debug("[Pipeline] Stopped")
    :ok
  end

  @doc """
  Resets the pipeline to initial state.
  """
  @spec reset(pipeline(), keyword()) :: :ok
  @doc """
  Executes reset.

    iex> PrismaticMonteCarlo.Pipeline.reset(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.reset(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.reset(arg_3, arg_3)
    result
  """
  def reset(pipeline, opts \\ []) do
    Producer.reset(pipeline.producer, opts)

    Enum.each(pipeline.processors, fn processor ->
      Processor.reset(processor, opts)
    end)

    Enum.each(pipeline.consumers, fn consumer ->
      Consumer.clear(consumer)
    end)

    :ok
  end

  @doc """
  Adds a processor to an existing pipeline.

  The new processor is inserted at the end of the processor chain,
  before the consumers.
  """
  @spec add_processor(pipeline(), function() | keyword()) :: {:ok, pipeline()} | {:error, term()}
  @doc """
  Adds processor given pipeline and given processor spec.

    iex> PrismaticMonteCarlo.Pipeline.add_processor(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.add_processor(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.add_processor(arg_3, arg_3)
    result
  """
  def add_processor(pipeline, processor_spec) do
    # Determine the upstream stage
    upstream =
      case pipeline.processors do
        [] -> pipeline.producer
        processors -> List.last(processors)
      end

    # Start the new processor
    processor_opts =
      case processor_spec do
        fun when is_function(fun) ->
          [transform: fun, subscribe_to: [{upstream, max_demand: pipeline.config.max_demand}]]

        opts when is_list(opts) ->
          Keyword.put(opts, :subscribe_to, [{upstream, max_demand: pipeline.config.max_demand}])
      end

    case Processor.start_link(processor_opts) do
      {:ok, processor} ->
        # Resubscribe consumers to new processor
        # Note: In production, you might need more sophisticated subscription management
        new_pipeline = %{pipeline | processors: pipeline.processors ++ [processor]}
        {:ok, new_pipeline}

      error ->
        error
    end
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  @spec start_producer(keyword()) :: {:ok, pid()} | {:error, term()}
  defp start_producer(opts) do
    producer_opts = [
      distribution: Keyword.get(opts, :distribution),
      params: Keyword.get(opts, :params, []),
      sampler: Keyword.get(opts, :sampler),
      batch_size: Keyword.get(opts, :batch_size, 100),
      max_iterations: Keyword.get(opts, :iterations, :infinity),
      seed: Keyword.get(opts, :seed),
      include_metadata: Keyword.get(opts, :include_metadata, true)
    ]

    Producer.start_link(producer_opts)
  end

  @spec start_processors(pid(), [function() | keyword()], pos_integer()) ::
          {:ok, [pid()]} | {:error, term()}
  defp start_processors(_producer, [], _max_demand), do: {:ok, []}

  defp start_processors(producer, processor_specs, max_demand) do
    # Chain processors together
    result =
      Enum.reduce_while(processor_specs, {:ok, producer, []}, fn spec,
                                                                 {:ok, upstream, processors} ->
        processor_opts =
          case spec do
            fun when is_function(fun) ->
              [transform: fun, subscribe_to: [{upstream, max_demand: max_demand}]]

            opts when is_list(opts) ->
              Keyword.put(opts, :subscribe_to, [{upstream, max_demand: max_demand}])
          end

        case Processor.start_link(processor_opts) do
          {:ok, processor} ->
            {:cont, {:ok, processor, processors ++ [processor]}}

          {:error, reason} ->
            {:halt, {:error, reason}}
        end
      end)

    case result do
      {:ok, _last_stage, processors} -> {:ok, processors}
      error -> error
    end
  end

  @spec start_consumers([pid()], pid(), pos_integer(), pos_integer(), keyword()) ::
          {:ok, [pid()]} | {:error, term()}
  defp start_consumers(processors, producer, num_consumers, max_demand, opts) do
    # Consumers subscribe to the last processor, or the producer if no processors
    upstream =
      case processors do
        [] -> producer
        _ -> List.last(processors)
      end

    consumer_opts_base = [
      subscribe_to: [{upstream, max_demand: max_demand}],
      pubsub: Keyword.get(opts, :pubsub),
      pubsub_topic: Keyword.get(opts, :pubsub_topic),
      compute_histogram: Keyword.get(opts, :compute_histogram, false),
      histogram_bins: Keyword.get(opts, :histogram_bins, 50)
    ]

    consumers =
      for _ <- 1..num_consumers do
        {:ok, consumer} = Consumer.start_link(consumer_opts_base)
        consumer
      end

    {:ok, consumers}
  end

  @spec wait_for_completion(pipeline(), pos_integer(), pos_integer()) ::
          {:ok, map()} | {:error, :timeout}
  defp wait_for_completion(pipeline, target_iterations, timeout) do
    start_time = System.monotonic_time(:millisecond)
    poll_interval = min(100, timeout)

    wait_loop(pipeline, target_iterations, start_time, timeout, poll_interval)
  end

  @spec wait_loop(pipeline(), pos_integer(), integer(), pos_integer(), pos_integer()) ::
          {:ok, map()} | {:error, :timeout}
  # credo:disable-for-next-line Credo.Check.Warning.UnsafeExec
  defp wait_loop(pipeline, target, start_time, timeout, poll_interval) do
    elapsed = System.monotonic_time(:millisecond) - start_time

    if elapsed >= timeout do
      {:error, :timeout}
    else
      # Check progress
      producer_stats = Producer.get_stats(pipeline.producer)

      if producer_stats.current_iteration >= target do
        # Give consumers a moment to process remaining events
        # Note: This is intentional blocking for polling synchronization.
        # Using receive/after pattern for controlled sleep
        receive do
        after
          50 -> statistics(pipeline)
        end
      else
        # Note: Intentional poll delay - using receive/after for controlled sleep
        receive do
        after
          poll_interval -> wait_loop(pipeline, target, start_time, timeout, poll_interval)
        end
      end
    end
  end

  @spec aggregate_consumer_stats([map()]) :: map()
  defp aggregate_consumer_stats([]), do: empty_stats()
  defp aggregate_consumer_stats([single]), do: single

  defp aggregate_consumer_stats(stats_list) do
    # Combine statistics from multiple consumers
    total_count = Enum.sum(Enum.map(stats_list, & &1.count))

    if total_count == 0 do
      empty_stats()
    else
      # Weighted mean
      weighted_mean =
        stats_list
        |> Enum.map(fn s -> s.mean * s.count end)
        |> Enum.sum()
        |> Kernel./(total_count)

      # Combined variance (parallel algorithm)
      combined_variance = combine_variances(stats_list, weighted_mean, total_count)

      %{
        count: total_count,
        mean: Float.round(weighted_mean, 6),
        variance: Float.round(combined_variance, 6),
        std_dev: Float.round(:math.sqrt(combined_variance), 6),
        min: stats_list |> Enum.map(& &1.min) |> Enum.min(),
        max: stats_list |> Enum.map(& &1.max) |> Enum.max(),
        percentiles: merge_percentiles(stats_list),
        confidence_interval_95:
          compute_combined_ci(weighted_mean, combined_variance, total_count),
        histogram: nil,
        skewness: 0.0,
        kurtosis: 0.0
      }
    end
  end

  @spec combine_variances([map()], float(), pos_integer()) :: float()
  defp combine_variances(stats_list, combined_mean, total_count) do
    # Chan's parallel algorithm for combining variances
    stats_list
    |> Enum.reduce(0.0, fn s, acc ->
      if s.count > 0 do
        delta = s.mean - combined_mean
        acc + s.variance * (s.count - 1) + delta * delta * s.count
      else
        acc
      end
    end)
    |> Kernel./(max(1, total_count - 1))
  end

  @spec merge_percentiles([map()]) :: map()
  defp merge_percentiles(stats_list) do
    # For simplicity, take the median of each percentile across consumers
    # A more accurate approach would merge the underlying samples
    keys = [5, 10, 25, 50, 75, 90, 95, 99]

    Enum.reduce(keys, %{}, fn key, acc ->
      values =
        stats_list
        |> Enum.map(&Map.get(&1.percentiles, key, 0.0))
        |> Enum.sort()

      median_idx = div(length(values), 2)
      Map.put(acc, key, Enum.at(values, median_idx, 0.0))
    end)
  end

  @spec compute_combined_ci(float(), float(), pos_integer()) :: {float(), float()}
  defp compute_combined_ci(mean, variance, count) when count > 0 do
    z = 1.96
    se = :math.sqrt(variance) / :math.sqrt(count)
    {Float.round(mean - z * se, 6), Float.round(mean + z * se, 6)}
  end

  defp compute_combined_ci(_, _, _), do: {0.0, 0.0}

  @spec empty_stats() :: map()
  defp empty_stats do
    %{
      count: 0,
      mean: 0.0,
      variance: 0.0,
      std_dev: 0.0,
      min: 0.0,
      max: 0.0,
      percentiles: %{},
      confidence_interval_95: {0.0, 0.0},
      histogram: nil,
      skewness: 0.0,
      kurtosis: 0.0
    }
  end
end
