defmodule PrismaticMonteCarlo.Pipeline.Producer do
  @moduledoc """
  Generic GenStage producer for Monte Carlo simulations.

  This producer generates samples from any configured distribution with full
  backpressure support. It can be used as the source stage in a Monte Carlo
  simulation pipeline.

  ## Features

  - Generic distribution support via protocol or function
  - Configurable batch sizes for optimal throughput
  - Seed support for reproducible simulations
  - Automatic iteration tracking with optional limits
  - Metadata enrichment for each sample

  ## Usage

      # Start a producer for normal distribution
      {:ok, producer} = Producer.start_link(
        distribution: :normal,
        params: [mean: 0, std: 1],
        batch_size: 100
      )

      # Start with a custom sampler function
      {:ok, producer} = Producer.start_link(
        sampler: fn _iteration, params ->
          :rand.uniform() * params[:scale]
        end,
        params: [scale: 10.0]
      )

      # Start with a distribution struct
      dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      {:ok, producer} = Producer.start_link(
        distribution: dist,
        max_iterations: 10_000
      )

  ## Options

  - `:distribution` - Distribution atom (`:normal`, `:uniform`, etc.) or struct
  - `:params` - Parameters for the distribution (keyword list or map)
  - `:sampler` - Custom sampler function `(iteration, params) -> value`
  - `:batch_size` - Maximum samples per demand (default: 100)
  - `:max_iterations` - Stop after N iterations (default: `:infinity`)
  - `:seed` - Random seed for reproducibility
  - `:name` - GenServer name for registration
  - `:include_metadata` - Include timestamp and iteration in samples (default: true)
  """

  use GenStage

  require Logger

  alias PrismaticMonteCarlo, as: MC

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Producer state"
  @type t :: %__MODULE__{
          sampler: (non_neg_integer(), map() -> term()),
          params: map(),
          batch_size: pos_integer(),
          iteration: non_neg_integer(),
          max_iterations: pos_integer() | :infinity,
          seed: integer() | nil,
          include_metadata: boolean(),
          paused: boolean(),
          stats: producer_stats()
        }

  @typedoc "Producer statistics"
  @type producer_stats :: %{
          total_produced: non_neg_integer(),
          total_demand: non_neg_integer(),
          start_time: integer()
        }

  @typedoc "Sample with metadata"
  @type sample :: %{
          value: term(),
          iteration: non_neg_integer(),
          timestamp: integer()
        }

  @typedoc "Start options"
  @type start_opts :: [
          distribution: atom() | struct(),
          params: keyword() | map(),
          sampler: (non_neg_integer(), map() -> term()),
          batch_size: pos_integer(),
          max_iterations: pos_integer() | :infinity,
          seed: integer(),
          name: GenServer.name(),
          include_metadata: boolean()
        ]

  defstruct [
    :sampler,
    :params,
    :batch_size,
    :iteration,
    :max_iterations,
    :seed,
    :include_metadata,
    :paused,
    :stats
  ]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Starts a producer linked to the current process.

  ## Examples

      iex> {:ok, pid} = PrismaticMonteCarlo.Pipeline.Producer.start_link(
      ...>   distribution: :normal,
      ...>   params: [mean: 0, std: 1]
      ...> )
      iex> is_pid(pid)
      true
  """
  @spec start_link(start_opts()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts a producer without linking.
  """
  @spec start(start_opts()) :: GenServer.on_start()
  def start(opts) do
    name = Keyword.get(opts, :name)
    GenStage.start(__MODULE__, opts, name: name)
  end

  @doc """
  Gets the current producer statistics.

  ## Examples

      iex> {:ok, pid} = Producer.start_link(distribution: :uniform)
      iex> stats = Producer.get_stats(pid)
      iex> is_map(stats)
      true
  """
  @spec get_stats(GenServer.server()) :: producer_stats()
  def get_stats(producer) do
    GenStage.call(producer, :get_stats)
  end

  @doc """
  Pauses sample generation.
  """
  @spec pause(GenServer.server()) :: :ok
  @doc """
  Executes pause.

    iex> PrismaticMonteCarlo.Pipeline.Producer.pause(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.pause(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.pause(arg_3)
    result
  """
  def pause(producer) do
    GenStage.call(producer, :pause)
  end

  @doc """
  Resumes sample generation.
  """
  @spec resume(GenServer.server()) :: :ok
  @doc """
  Executes resume.

    iex> PrismaticMonteCarlo.Pipeline.Producer.resume(arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.resume(arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.resume(arg_3)
    result
  """
  def resume(producer) do
    GenStage.call(producer, :resume)
  end

  @doc """
  Resets the iteration counter and optionally sets a new seed.
  """
  @spec reset(GenServer.server(), keyword()) :: :ok
  @doc """
  Executes reset.

    iex> PrismaticMonteCarlo.Pipeline.Producer.reset(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.reset(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.reset(arg_3, arg_3)
    result
  """
  def reset(producer, opts \\ []) do
    GenStage.call(producer, {:reset, opts})
  end

  @doc """
  Updates distribution parameters at runtime.
  """
  @spec update_params(GenServer.server(), map() | keyword()) :: :ok
  @doc """
  Updates params given producer and given new params.

    iex> PrismaticMonteCarlo.Pipeline.Producer.update_params(arg_1, %{})
    {:ok, updated}

    iex> PrismaticMonteCarlo.Pipeline.Producer.update_params(arg_2, %{})
    {:ok, updated}

    iex> PrismaticMonteCarlo.Pipeline.Producer.update_params(arg_3, %{})
    {:ok, updated}
  """
  def update_params(producer, new_params) do
    GenStage.call(producer, {:update_params, new_params})
  end

  # ===========================================================================
  # GenStage Callbacks
  # ===========================================================================

  @impl true
  @spec init(start_opts()) :: {:producer, t()}
  @doc """
  Initializes  given opts.

    iex> PrismaticMonteCarlo.Pipeline.Producer.init([])
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.init([])
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.init([])
    result
  """
  def init(opts) do
    sampler = build_sampler(opts)
    params = normalize_params(Keyword.get(opts, :params, %{}))
    batch_size = Keyword.get(opts, :batch_size, 100)
    max_iterations = Keyword.get(opts, :max_iterations, :infinity)
    seed = Keyword.get(opts, :seed)
    include_metadata = Keyword.get(opts, :include_metadata, true)

    # Initialize random seed if provided
    if seed do
      :rand.seed(:exsplus, {seed, seed, seed})
    end

    state = %__MODULE__{
      sampler: sampler,
      params: params,
      batch_size: batch_size,
      iteration: 0,
      max_iterations: max_iterations,
      seed: seed,
      include_metadata: include_metadata,
      paused: false,
      stats: %{
        total_produced: 0,
        total_demand: 0,
        start_time: System.monotonic_time(:microsecond)
      }
    }

    Logger.debug("[Pipeline.Producer] Initialized with batch_size=#{batch_size}")
    {:producer, state}
  end

  @impl true
  @spec handle_demand(term(), map() | term()) :: term()
  @doc """
  Handles demand given  demand.

    iex> PrismaticMonteCarlo.Pipeline.Producer.handle_demand(arg_1, match_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.handle_demand(arg_2, match_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.handle_demand(arg_3, match_3)
    result
  """
  def handle_demand(_demand, %{paused: true} = state) do
    # When paused, don't produce anything
    {:noreply, [], state}
  end

  @impl true
  def handle_demand(demand, state) when demand > 0 do
    samples_to_generate = min(demand, state.batch_size)

    {samples, new_iteration} =
      generate_samples(
        state.sampler,
        state.params,
        state.iteration,
        samples_to_generate,
        state.max_iterations,
        state.include_metadata
      )

    new_stats = %{
      state.stats
      | total_produced: state.stats.total_produced + length(samples),
        total_demand: state.stats.total_demand + demand
    }

    new_state = %{state | iteration: new_iteration, stats: new_stats}

    {:noreply, samples, new_state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticMonteCarlo.Pipeline.Producer.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Producer.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    elapsed_us = System.monotonic_time(:microsecond) - state.stats.start_time

    extended_stats =
      Map.merge(state.stats, %{
        current_iteration: state.iteration,
        max_iterations: state.max_iterations,
        elapsed_microseconds: elapsed_us,
        samples_per_second:
          if(elapsed_us > 0,
            do: Float.round(state.stats.total_produced / (elapsed_us / 1_000_000), 2),
            else: 0.0
          ),
        paused: state.paused
      })

    {:reply, extended_stats, [], state}
  end

  @impl true
  def handle_call(:pause, _from, state) do
    {:reply, :ok, [], %{state | paused: true}}
  end

  @impl true
  def handle_call(:resume, _from, state) do
    {:reply, :ok, [], %{state | paused: false}}
  end

  @impl true
  def handle_call({:reset, opts}, _from, state) do
    new_seed = Keyword.get(opts, :seed, state.seed)

    if new_seed do
      :rand.seed(:exsplus, {new_seed, new_seed, new_seed})
    end

    new_state = %{
      state
      | iteration: 0,
        seed: new_seed,
        stats: %{
          total_produced: 0,
          total_demand: 0,
          start_time: System.monotonic_time(:microsecond)
        }
    }

    {:reply, :ok, [], new_state}
  end

  @impl true
  def handle_call({:update_params, new_params}, _from, state) do
    normalized = normalize_params(new_params)
    merged = Map.merge(state.params, normalized)
    {:reply, :ok, [], %{state | params: merged}}
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  @spec build_sampler(keyword()) :: (non_neg_integer(), map() -> term())
  defp build_sampler(opts) do
    sampler = Keyword.get(opts, :sampler)
    distribution = Keyword.get(opts, :distribution)

    cond do
      # Custom sampler function takes precedence
      is_function(sampler) ->
        sampler

      # Distribution struct (e.g., Normal, Uniform)
      is_struct(distribution) ->
        fn _iteration, _params ->
          PrismaticMonteCarlo.Distribution.sample(distribution, [])
        end

      # Distribution atom
      is_atom(distribution) and distribution != nil ->
        fn _iteration, params ->
          MC.sample(distribution, Map.to_list(params))
        end

      # Default to uniform distribution
      true ->
        fn _iteration, params ->
          MC.sample(:uniform, Map.to_list(params))
        end
    end
  end

  @spec normalize_params(keyword() | map()) :: map()
  defp normalize_params(params) when is_list(params), do: Map.new(params)
  defp normalize_params(params) when is_map(params), do: params

  @spec generate_samples(
          (non_neg_integer(), map() -> term()),
          map(),
          non_neg_integer(),
          pos_integer(),
          pos_integer() | :infinity,
          boolean()
        ) :: {[sample() | term()], non_neg_integer()}
  defp generate_samples(_sampler, _params, iteration, _count, max, _meta)
       when is_integer(max) and iteration >= max do
    {[], iteration}
  end

  defp generate_samples(sampler, params, iteration, count, max, include_metadata) do
    actual_count =
      case max do
        :infinity -> count
        max_val -> min(count, max_val - iteration)
      end

    samples =
      for i <- 1..actual_count do
        current_iteration = iteration + i
        value = sampler.(current_iteration, params)

        if include_metadata do
          %{
            value: value,
            iteration: current_iteration,
            timestamp: System.monotonic_time(:microsecond)
          }
        else
          value
        end
      end

    {samples, iteration + actual_count}
  end
end
