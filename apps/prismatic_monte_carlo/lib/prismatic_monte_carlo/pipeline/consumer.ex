defmodule PrismaticMonteCarlo.Pipeline.Consumer do
  @moduledoc """
  Generic GenStage consumer for Monte Carlo statistics aggregation.

  This consumer collects samples from the pipeline and computes comprehensive
  statistics including running statistics, histograms, and risk metrics.

  ## Features

  - Real-time running statistics (mean, variance, min, max)
  - Configurable sample collection with memory limits
  - Histogram computation
  - Risk metrics (VaR, CVaR)
  - Callback support for real-time notifications
  - Batch processing for efficiency

  ## Usage

      # Basic consumer
      {:ok, consumer} = Consumer.start_link(
        subscribe_to: [{producer, max_demand: 100}]
      )

      # Get results
      {:ok, stats} = Consumer.get_statistics(consumer)

      # With callback for real-time updates
      {:ok, consumer} = Consumer.start_link(
        subscribe_to: [producer],
        callback: fn batch, stats ->
          IO.puts("Received \#{length(batch)} samples, mean: \#{stats.mean}")
        end
      )

      # With PubSub broadcasting
      {:ok, consumer} = Consumer.start_link(
        subscribe_to: [producer],
        pubsub: Prismatic.PubSub,
        pubsub_topic: "monte_carlo:results"
      )

  ## Options

  - `:subscribe_to` - List of producer stages to subscribe to
  - `:max_samples` - Maximum samples to keep in memory (default: 100_000)
  - `:callback` - Function called with each batch and current stats
  - `:pubsub` - PubSub module for broadcasting
  - `:pubsub_topic` - Topic for PubSub broadcasts
  - `:compute_histogram` - Compute histogram on-the-fly (default: false)
  - `:histogram_bins` - Number of histogram bins (default: 50)
  - `:name` - GenServer name for registration
  """

  use GenStage

  require Logger

  alias PrismaticMonteCarlo, as: MC

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Consumer state"
  @type t :: %__MODULE__{
          samples: [term()],
          max_samples: pos_integer(),
          callback: callback_fn() | nil,
          pubsub: module() | nil,
          pubsub_topic: String.t() | nil,
          compute_histogram: boolean(),
          histogram_bins: pos_integer(),
          running_stats: running_stats(),
          stats: consumer_stats()
        }

  @typedoc "Callback function"
  @type callback_fn :: ([term()], running_stats() -> term())

  @typedoc "Running statistics (Welford's algorithm)"
  @type running_stats :: %{
          count: non_neg_integer(),
          mean: float(),
          m2: float(),
          min: float() | nil,
          max: float() | nil
        }

  @typedoc "Consumer statistics"
  @type consumer_stats :: %{
          total_received: non_neg_integer(),
          batches_received: non_neg_integer(),
          start_time: integer()
        }

  @typedoc "Full statistics result"
  @type statistics :: %{
          count: non_neg_integer(),
          mean: float(),
          variance: float(),
          std_dev: float(),
          min: float(),
          max: float(),
          percentiles: map(),
          confidence_interval_95: {float(), float()},
          histogram: [map()] | nil
        }

  @typedoc "Start options"
  @type start_opts :: [
          subscribe_to: [GenStage.stage() | {GenStage.stage(), keyword()}],
          max_samples: pos_integer(),
          callback: callback_fn(),
          pubsub: module(),
          pubsub_topic: String.t(),
          compute_histogram: boolean(),
          histogram_bins: pos_integer(),
          name: GenServer.name()
        ]

  defstruct [
    :samples,
    :max_samples,
    :callback,
    :pubsub,
    :pubsub_topic,
    :compute_histogram,
    :histogram_bins,
    :running_stats,
    :stats
  ]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Starts a consumer linked to the current process.

  ## Examples

      iex> {:ok, producer} = PrismaticMonteCarlo.Pipeline.Producer.start_link(
      ...>   distribution: :normal, params: [mean: 0, std: 1]
      ...> )
      iex> {:ok, consumer} = PrismaticMonteCarlo.Pipeline.Consumer.start_link(
      ...>   subscribe_to: [{producer, max_demand: 50}]
      ...> )
      iex> is_pid(consumer)
      true
  """
  @spec start_link(start_opts()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts a consumer without linking.
  """
  @spec start(start_opts()) :: GenServer.on_start()
  def start(opts) do
    name = Keyword.get(opts, :name)
    GenStage.start(__MODULE__, opts, name: name)
  end

  @doc """
  Gets collected samples.

  ## Examples

      iex> samples = Consumer.get_samples(consumer)
      iex> is_list(samples)
      true
  """
  @spec get_samples(GenServer.server()) :: [term()]
  def get_samples(consumer) do
    GenStage.call(consumer, :get_samples)
  end

  @doc """
  Gets current running statistics.
  """
  @spec get_running_stats(GenServer.server()) :: running_stats()
  @doc """
  Gets running stats given consumer.

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_running_stats(arg_1)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_running_stats(arg_2)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_running_stats(arg_3)
    {:ok, result}
  """
  def get_running_stats(consumer) do
    GenStage.call(consumer, :get_running_stats)
  end

  @doc """
  Gets comprehensive statistics including percentiles.

  ## Examples

      iex> {:ok, stats} = Consumer.get_statistics(consumer)
      iex> is_float(stats.mean)
      true
  """
  @spec get_statistics(GenServer.server()) :: {:ok, statistics()}
  def get_statistics(consumer) do
    GenStage.call(consumer, :get_statistics, :infinity)
  end

  @doc """
  Gets consumer performance statistics.
  """
  @spec get_consumer_stats(GenServer.server()) :: consumer_stats()
  @doc """
  Gets consumer stats given consumer.

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_consumer_stats(arg_1)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_consumer_stats(arg_2)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_consumer_stats(arg_3)
    {:ok, result}
  """
  def get_consumer_stats(consumer) do
    GenStage.call(consumer, :get_consumer_stats)
  end

  @doc """
  Clears collected samples and resets statistics.
  """
  @spec clear(GenServer.server()) :: :ok
  @doc """
  Executes clear.

    iex> PrismaticMonteCarlo.Pipeline.Consumer.clear(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.Consumer.clear(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.Consumer.clear(arg_3)
    result
  """
  def clear(consumer) do
    GenStage.call(consumer, :clear)
  end

  @doc """
  Computes histogram from collected samples.
  """
  @spec get_histogram(GenServer.server(), pos_integer()) :: [map()]
  @doc """
  Gets histogram given consumer.

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_histogram(arg_1, arg_1)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_histogram(arg_2, arg_2)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_histogram(arg_3, arg_3)
    {:ok, result}
  """
  def get_histogram(consumer, bins \\ 50) do
    GenStage.call(consumer, {:get_histogram, bins})
  end

  @doc """
  Computes Value at Risk.
  """
  @spec get_var(GenServer.server(), float()) :: float()
  @doc """
  Gets var given consumer.

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_var(arg_1, arg_1)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_var(arg_2, arg_2)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_var(arg_3, arg_3)
    {:ok, result}
  """
  def get_var(consumer, confidence_level \\ 0.95) do
    GenStage.call(consumer, {:get_var, confidence_level})
  end

  @doc """
  Computes Expected Shortfall (CVaR).
  """
  @spec get_cvar(GenServer.server(), float()) :: float()
  @doc """
  Gets cvar given consumer.

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_cvar(arg_1, arg_1)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_cvar(arg_2, arg_2)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Consumer.get_cvar(arg_3, arg_3)
    {:ok, result}
  """
  def get_cvar(consumer, confidence_level \\ 0.95) do
    GenStage.call(consumer, {:get_cvar, confidence_level})
  end

  # ===========================================================================
  # GenStage Callbacks
  # ===========================================================================

  @impl true
  @spec init(start_opts()) :: {:consumer, t(), [subscribe_to: list()]}
  @doc """
  Initializes  given opts.

    iex> PrismaticMonteCarlo.Pipeline.Consumer.init([])
    result

    iex> PrismaticMonteCarlo.Pipeline.Consumer.init([])
    result

    iex> PrismaticMonteCarlo.Pipeline.Consumer.init([])
    result
  """
  def init(opts) do
    max_samples = Keyword.get(opts, :max_samples, 100_000)
    callback = Keyword.get(opts, :callback)
    pubsub = Keyword.get(opts, :pubsub)
    pubsub_topic = Keyword.get(opts, :pubsub_topic)
    compute_histogram = Keyword.get(opts, :compute_histogram, false)
    histogram_bins = Keyword.get(opts, :histogram_bins, 50)
    subscribe_to = Keyword.get(opts, :subscribe_to, [])

    state = %__MODULE__{
      samples: [],
      max_samples: max_samples,
      callback: callback,
      pubsub: pubsub,
      pubsub_topic: pubsub_topic,
      compute_histogram: compute_histogram,
      histogram_bins: histogram_bins,
      running_stats: initial_running_stats(),
      stats: %{
        total_received: 0,
        batches_received: 0,
        start_time: System.monotonic_time(:microsecond)
      }
    }

    Logger.debug("[Pipeline.Consumer] Initialized with max_samples=#{max_samples}")
    {:consumer, state, subscribe_to: subscribe_to}
  end

  @impl true
  @spec handle_events(list(), term(), map() | term()) :: {:noreply, Phoenix.LiveView.Socket.t()}
  @doc """
  Handles events given events and given  from and given state.

    iex> PrismaticMonteCarlo.Pipeline.Consumer.handle_events(arg_1, arg_1, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Consumer.handle_events(arg_2, arg_2, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Consumer.handle_events(arg_3, arg_3, %{})
    result
  """
  def handle_events(events, _from, state) do
    # Extract values from events
    values = extract_values(events)

    # Update running statistics
    new_running_stats = update_running_stats(state.running_stats, values)

    # Update samples (with limit)
    new_samples = update_samples(state.samples, events, state.max_samples)

    # Update consumer stats
    new_stats = %{
      state.stats
      | total_received: state.stats.total_received + length(events),
        batches_received: state.stats.batches_received + 1
    }

    new_state = %{
      state
      | samples: new_samples,
        running_stats: new_running_stats,
        stats: new_stats
    }

    # Invoke callback if present
    if state.callback do
      current_stats = running_stats_to_map(new_running_stats)
      state.callback.(events, current_stats)
    end

    # Broadcast via PubSub if configured
    if state.pubsub && state.pubsub_topic do
      broadcast_update(state.pubsub, state.pubsub_topic, events, new_running_stats)
    end

    {:noreply, [], new_state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticMonteCarlo.Pipeline.Consumer.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Consumer.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Consumer.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_samples, _from, state) do
    {:reply, state.samples, [], state}
  end

  @impl true
  def handle_call(:get_running_stats, _from, state) do
    {:reply, running_stats_to_map(state.running_stats), [], state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = compute_full_statistics(state)
    {:reply, {:ok, stats}, [], state}
  end

  @impl true
  def handle_call(:get_consumer_stats, _from, state) do
    elapsed_us = System.monotonic_time(:microsecond) - state.stats.start_time

    extended_stats =
      Map.merge(state.stats, %{
        elapsed_microseconds: elapsed_us,
        samples_per_second:
          if(elapsed_us > 0,
            do: Float.round(state.stats.total_received / (elapsed_us / 1_000_000), 2),
            else: 0.0
          ),
        memory_usage_samples: length(state.samples)
      })

    {:reply, extended_stats, [], state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    new_state = %{
      state
      | samples: [],
        running_stats: initial_running_stats(),
        stats: %{
          total_received: 0,
          batches_received: 0,
          start_time: System.monotonic_time(:microsecond)
        }
    }

    {:reply, :ok, [], new_state}
  end

  @impl true
  def handle_call({:get_histogram, bins}, _from, state) do
    values = extract_values(state.samples)
    histogram = MC.histogram(values, bins)
    {:reply, histogram, [], state}
  end

  @impl true
  def handle_call({:get_var, confidence}, _from, state) do
    values = extract_values(state.samples)
    var = MC.value_at_risk(values, confidence)
    {:reply, var, [], state}
  end

  @impl true
  def handle_call({:get_cvar, confidence}, _from, state) do
    values = extract_values(state.samples)
    cvar = MC.expected_shortfall(values, confidence)
    {:reply, cvar, [], state}
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  @spec initial_running_stats() :: running_stats()
  defp initial_running_stats do
    %{
      count: 0,
      mean: 0.0,
      m2: 0.0,
      min: nil,
      max: nil
    }
  end

  @spec extract_values([term()]) :: [number()]
  defp extract_values(events) do
    Enum.flat_map(events, fn
      %{value: value} when is_number(value) -> [value]
      value when is_number(value) -> [value]
      _ -> []
    end)
  end

  @spec update_running_stats(running_stats(), [number()]) :: running_stats()
  defp update_running_stats(stats, []), do: stats

  defp update_running_stats(stats, values) do
    # Welford's online algorithm for mean and variance
    Enum.reduce(values, stats, fn value, acc ->
      new_count = acc.count + 1
      delta = value - acc.mean
      new_mean = acc.mean + delta / new_count
      delta2 = value - new_mean
      new_m2 = acc.m2 + delta * delta2

      new_min =
        case acc.min do
          nil -> value
          min -> min(min, value)
        end

      new_max =
        case acc.max do
          nil -> value
          max -> max(max, value)
        end

      %{
        acc
        | count: new_count,
          mean: new_mean,
          m2: new_m2,
          min: new_min,
          max: new_max
      }
    end)
  end

  @spec update_samples([term()], [term()], pos_integer()) :: [term()]
  defp update_samples(samples, new_events, max_samples) do
    combined = samples ++ new_events
    excess = length(combined) - max_samples

    if excess > 0 do
      Enum.drop(combined, excess)
    else
      combined
    end
  end

  @spec running_stats_to_map(running_stats()) :: map()
  defp running_stats_to_map(stats) do
    variance =
      if stats.count > 1 do
        stats.m2 / (stats.count - 1)
      else
        0.0
      end

    %{
      count: stats.count,
      mean: Float.round(stats.mean, 6),
      variance: Float.round(variance, 6),
      std_dev: Float.round(:math.sqrt(variance), 6),
      min: stats.min || 0.0,
      max: stats.max || 0.0
    }
  end

  @spec compute_full_statistics(t()) :: statistics()
  defp compute_full_statistics(state) do
    values = extract_values(state.samples)
    base_stats = running_stats_to_map(state.running_stats)

    if values != [] do
      sorted = Enum.sort(values)
      n = length(sorted)

      percentiles = %{
        5 => percentile(sorted, 5),
        10 => percentile(sorted, 10),
        25 => percentile(sorted, 25),
        50 => percentile(sorted, 50),
        75 => percentile(sorted, 75),
        90 => percentile(sorted, 90),
        95 => percentile(sorted, 95),
        99 => percentile(sorted, 99)
      }

      # 95% confidence interval for mean
      z = 1.96
      se = base_stats.std_dev / :math.sqrt(n)
      ci_95 = {Float.round(base_stats.mean - z * se, 6), Float.round(base_stats.mean + z * se, 6)}

      histogram =
        if state.compute_histogram do
          MC.histogram(values, state.histogram_bins)
        else
          nil
        end

      Map.merge(base_stats, %{
        percentiles: percentiles,
        confidence_interval_95: ci_95,
        histogram: histogram,
        skewness: compute_skewness(values, base_stats.mean, base_stats.std_dev),
        kurtosis: compute_kurtosis(values, base_stats.mean, base_stats.std_dev)
      })
    else
      Map.merge(base_stats, %{
        percentiles: %{},
        confidence_interval_95: {0.0, 0.0},
        histogram: nil,
        skewness: 0.0,
        kurtosis: 0.0
      })
    end
  end

  @spec percentile([number()], number()) :: float()
  defp percentile(sorted, p) do
    n = length(sorted)

    if n == 0 do
      0.0
    else
      k = p / 100 * (n - 1)
      f = floor(k)
      c = ceil(k)

      if f == c do
        Enum.at(sorted, trunc(f))
      else
        lower = Enum.at(sorted, trunc(f))
        upper = Enum.at(sorted, min(trunc(c), n - 1))
        lower + (upper - lower) * (k - f)
      end
    end
  end

  @spec compute_skewness([number()], float(), float()) :: float()
  defp compute_skewness(values, mean, std_dev) when std_dev > 0 do
    n = length(values)

    if n < 3 do
      0.0
    else
      sum_cubed =
        Enum.reduce(values, 0.0, fn x, acc ->
          acc + :math.pow((x - mean) / std_dev, 3)
        end)

      Float.round(n / ((n - 1) * (n - 2)) * sum_cubed, 4)
    end
  end

  defp compute_skewness(_, _, _), do: 0.0

  @spec compute_kurtosis([number()], float(), float()) :: float()
  defp compute_kurtosis(values, mean, std_dev) when std_dev > 0 do
    n = length(values)

    if n < 4 do
      0.0
    else
      sum_fourth =
        Enum.reduce(values, 0.0, fn x, acc ->
          acc + :math.pow((x - mean) / std_dev, 4)
        end)

      excess =
        n * (n + 1) / ((n - 1) * (n - 2) * (n - 3)) * sum_fourth -
          3 * (n - 1) * (n - 1) / ((n - 2) * (n - 3))

      Float.round(excess, 4)
    end
  end

  defp compute_kurtosis(_, _, _), do: 0.0

  @spec broadcast_update(module(), String.t(), [term()], running_stats()) :: :ok
  defp broadcast_update(pubsub, topic, events, running_stats) do
    message = %{
      type: :monte_carlo_update,
      batch_size: length(events),
      running_stats: running_stats_to_map(running_stats),
      timestamp: System.monotonic_time(:microsecond)
    }

    pubsub.broadcast(topic, "update", message)
    :ok
  rescue
    _ -> :ok
  end
end
