defmodule PrismaticMonteCarlo.Pipeline.Processor do
  @moduledoc """
  Generic GenStage producer-consumer for Monte Carlo sample transformations.

  This processor applies transformations to samples flowing through the pipeline,
  supporting chaining of multiple processors for complex transformation workflows.

  ## Features

  - Stateless and stateful transformations
  - Filter support for sample selection
  - Batch transformations for efficiency
  - Running statistics computation
  - Error handling with configurable strategies

  ## Usage

      # Simple transformation
      {:ok, processor} = Processor.start_link(
        transform: fn sample -> Map.update!(sample, :value, &(&1 * 2)) end,
        subscribe_to: [{producer, max_demand: 100}]
      )

      # Stateful transformation with running mean
      {:ok, processor} = Processor.start_link(
        transform: fn sample, state ->
          new_count = state.count + 1
          new_sum = state.sum + sample.value
          running_mean = new_sum / new_count

          transformed = Map.put(sample, :running_mean, running_mean)
          new_state = %{state | count: new_count, sum: new_sum}

          {transformed, new_state}
        end,
        initial_state: %{count: 0, sum: 0.0},
        subscribe_to: [producer]
      )

      # With filtering
      {:ok, processor} = Processor.start_link(
        transform: &identity/1,
        filter: fn sample -> sample.value > 0 end,
        subscribe_to: [producer]
      )

  ## Options

  - `:transform` - Transform function (required unless using `:transforms`)
  - `:transforms` - List of transform functions to apply in sequence
  - `:filter` - Filter function to select samples
  - `:initial_state` - Initial state for stateful transforms
  - `:error_strategy` - `:skip`, `:propagate`, or `:log` (default: `:log`)
  - `:subscribe_to` - List of producer stages to subscribe to
  - `:name` - GenServer name for registration
  """

  use GenStage

  require Logger

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Processor state"
  @type t :: %__MODULE__{
          transform: transform_fn(),
          filter: filter_fn() | nil,
          transform_state: term(),
          error_strategy: error_strategy(),
          stats: processor_stats()
        }

  @typedoc "Stateless transform function"
  @type stateless_transform :: (term() -> term())

  @typedoc "Stateful transform function"
  @type stateful_transform :: (term(), term() -> {term(), term()})

  @typedoc "Transform function (stateless or stateful)"
  @type transform_fn :: stateless_transform() | stateful_transform()

  @typedoc "Filter function"
  @type filter_fn :: (term() -> boolean())

  @typedoc "Error handling strategy"
  @type error_strategy :: :skip | :propagate | :log

  @typedoc "Processor statistics"
  @type processor_stats :: %{
          total_received: non_neg_integer(),
          total_emitted: non_neg_integer(),
          total_filtered: non_neg_integer(),
          total_errors: non_neg_integer(),
          start_time: integer()
        }

  @typedoc "Start options"
  @type start_opts :: [
          transform: transform_fn(),
          transforms: [stateless_transform()],
          filter: filter_fn(),
          initial_state: term(),
          error_strategy: error_strategy(),
          subscribe_to: [GenStage.stage() | {GenStage.stage(), keyword()}],
          name: GenServer.name()
        ]

  defstruct [
    :transform,
    :filter,
    :transform_state,
    :error_strategy,
    :stats
  ]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Starts a processor linked to the current process.

  ## Examples

      iex> {:ok, producer} = PrismaticMonteCarlo.Pipeline.Producer.start_link(
      ...>   distribution: :normal,
      ...>   params: [mean: 0, std: 1]
      ...> )
      iex> {:ok, processor} = PrismaticMonteCarlo.Pipeline.Processor.start_link(
      ...>   transform: fn sample -> Map.update!(sample, :value, &abs/1) end,
      ...>   subscribe_to: [producer]
      ...> )
      iex> is_pid(processor)
      true
  """
  @spec start_link(start_opts()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts a processor without linking.
  """
  @spec start(start_opts()) :: GenServer.on_start()
  def start(opts) do
    name = Keyword.get(opts, :name)
    GenStage.start(__MODULE__, opts, name: name)
  end

  @doc """
  Gets the current processor statistics.
  """
  @spec get_stats(GenServer.server()) :: processor_stats()
  @doc """
  Gets stats given processor.

    iex> PrismaticMonteCarlo.Pipeline.Processor.get_stats(arg_1)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Processor.get_stats(arg_2)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Processor.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(processor) do
    GenStage.call(processor, :get_stats)
  end

  @doc """
  Gets the current transform state (for stateful processors).
  """
  @spec get_state(GenServer.server()) :: term()
  @doc """
  Gets state given processor.

    iex> PrismaticMonteCarlo.Pipeline.Processor.get_state(arg_1)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Processor.get_state(arg_2)
    {:ok, result}

    iex> PrismaticMonteCarlo.Pipeline.Processor.get_state(arg_3)
    {:ok, result}
  """
  def get_state(processor) do
    GenStage.call(processor, :get_state)
  end

  @doc """
  Resets the processor state and statistics.
  """
  @spec reset(GenServer.server(), keyword()) :: :ok
  @doc """
  Executes reset.

    iex> PrismaticMonteCarlo.Pipeline.Processor.reset(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Pipeline.Processor.reset(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Pipeline.Processor.reset(arg_3, arg_3)
    result
  """
  def reset(processor, opts \\ []) do
    GenStage.call(processor, {:reset, opts})
  end

  @doc """
  Updates the transform function at runtime.
  """
  @spec update_transform(GenServer.server(), transform_fn()) :: :ok
  @doc """
  Updates transform given processor and given transform.

    iex> PrismaticMonteCarlo.Pipeline.Processor.update_transform(arg_1, arg_1)
    {:ok, updated}

    iex> PrismaticMonteCarlo.Pipeline.Processor.update_transform(arg_2, arg_2)
    {:ok, updated}

    iex> PrismaticMonteCarlo.Pipeline.Processor.update_transform(arg_3, arg_3)
    {:ok, updated}
  """
  def update_transform(processor, transform) do
    GenStage.call(processor, {:update_transform, transform})
  end

  @doc """
  Updates the filter function at runtime.
  """
  @spec update_filter(GenServer.server(), filter_fn() | nil) :: :ok
  @doc """
  Updates filter given processor and given filter.

    iex> PrismaticMonteCarlo.Pipeline.Processor.update_filter(arg_1, arg_1)
    {:ok, updated}

    iex> PrismaticMonteCarlo.Pipeline.Processor.update_filter(arg_2, arg_2)
    {:ok, updated}

    iex> PrismaticMonteCarlo.Pipeline.Processor.update_filter(arg_3, arg_3)
    {:ok, updated}
  """
  def update_filter(processor, filter) do
    GenStage.call(processor, {:update_filter, filter})
  end

  # ===========================================================================
  # GenStage Callbacks
  # ===========================================================================

  @impl true
  @spec init(start_opts()) :: {:producer_consumer, t(), [subscribe_to: list()]}
  @doc """
  Initializes  given opts.

    iex> PrismaticMonteCarlo.Pipeline.Processor.init([])
    result

    iex> PrismaticMonteCarlo.Pipeline.Processor.init([])
    result

    iex> PrismaticMonteCarlo.Pipeline.Processor.init([])
    result
  """
  def init(opts) do
    transform = build_transform(opts)
    filter = Keyword.get(opts, :filter)
    initial_state = Keyword.get(opts, :initial_state)
    error_strategy = Keyword.get(opts, :error_strategy, :log)
    subscribe_to = Keyword.get(opts, :subscribe_to, [])

    state = %__MODULE__{
      transform: transform,
      filter: filter,
      transform_state: initial_state,
      error_strategy: error_strategy,
      stats: %{
        total_received: 0,
        total_emitted: 0,
        total_filtered: 0,
        total_errors: 0,
        start_time: System.monotonic_time(:microsecond)
      }
    }

    Logger.debug("[Pipeline.Processor] Initialized")
    {:producer_consumer, state, subscribe_to: subscribe_to}
  end

  @impl true
  @spec handle_events(list(), term(), map() | term()) :: {:noreply, Phoenix.LiveView.Socket.t()}
  @doc """
  Handles events given events and given  from and given state.

    iex> PrismaticMonteCarlo.Pipeline.Processor.handle_events(arg_1, arg_1, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Processor.handle_events(arg_2, arg_2, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Processor.handle_events(arg_3, arg_3, %{})
    result
  """
  def handle_events(events, _from, state) do
    {processed, new_state} = process_events(events, state)
    {:noreply, processed, new_state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticMonteCarlo.Pipeline.Processor.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Processor.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticMonteCarlo.Pipeline.Processor.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    elapsed_us = System.monotonic_time(:microsecond) - state.stats.start_time

    extended_stats =
      Map.merge(state.stats, %{
        elapsed_microseconds: elapsed_us,
        throughput:
          if(elapsed_us > 0,
            do: Float.round(state.stats.total_emitted / (elapsed_us / 1_000_000), 2),
            else: 0.0
          ),
        filter_rate:
          if(state.stats.total_received > 0,
            do:
              Float.round(
                state.stats.total_filtered / state.stats.total_received * 100,
                2
              ),
            else: 0.0
          )
      })

    {:reply, extended_stats, [], state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state.transform_state, [], state}
  end

  @impl true
  def handle_call({:reset, opts}, _from, state) do
    new_initial = Keyword.get(opts, :initial_state, state.transform_state)

    new_state = %{
      state
      | transform_state: new_initial,
        stats: %{
          total_received: 0,
          total_emitted: 0,
          total_filtered: 0,
          total_errors: 0,
          start_time: System.monotonic_time(:microsecond)
        }
    }

    {:reply, :ok, [], new_state}
  end

  @impl true
  def handle_call({:update_transform, transform}, _from, state) do
    {:reply, :ok, [], %{state | transform: transform}}
  end

  @impl true
  def handle_call({:update_filter, filter}, _from, state) do
    {:reply, :ok, [], %{state | filter: filter}}
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  @spec build_transform(keyword()) :: transform_fn()
  defp build_transform(opts) do
    transform = Keyword.get(opts, :transform)
    transforms = Keyword.get(opts, :transforms)

    cond do
      # Single transform function takes precedence
      is_function(transform) ->
        transform

      # List of transforms to compose
      is_list(transforms) and transforms != [] ->
        fn sample ->
          Enum.reduce(transforms, sample, fn t, acc -> t.(acc) end)
        end

      # Default identity transform
      true ->
        fn sample -> sample end
    end
  end

  @spec process_events([term()], t()) :: {[term()], t()}
  defp process_events(events, state) do
    {processed, new_transform_state, filtered_count, error_count} =
      Enum.reduce(
        events,
        {[], state.transform_state, 0, 0},
        fn event, {acc, ts, fc, ec} ->
          # Apply filter if present
          if state.filter && !state.filter.(event) do
            {acc, ts, fc + 1, ec}
          else
            # Apply transform
            case apply_transform(state.transform, event, ts, state.error_strategy) do
              {:ok, transformed, new_ts} ->
                {[transformed | acc], new_ts, fc, ec}

              {:skip, new_ts} ->
                {acc, new_ts, fc, ec + 1}

              {:error, _reason, new_ts} ->
                {acc, new_ts, fc, ec + 1}
            end
          end
        end
      )

    new_stats = %{
      state.stats
      | total_received: state.stats.total_received + length(events),
        total_emitted: state.stats.total_emitted + length(processed),
        total_filtered: state.stats.total_filtered + filtered_count,
        total_errors: state.stats.total_errors + error_count
    }

    new_state = %{
      state
      | transform_state: new_transform_state,
        stats: new_stats
    }

    # Reverse to maintain order
    {Enum.reverse(processed), new_state}
  end

  @spec apply_transform(transform_fn(), term(), term(), error_strategy()) ::
          {:ok, term(), term()} | {:skip, term()} | {:error, term(), term()}
  defp apply_transform(transform, event, transform_state, error_strategy) do
    try do
      # Detect if transform is stateful (arity 2) or stateless (arity 1)
      result =
        case :erlang.fun_info(transform, :arity) do
          {:arity, 1} ->
            {transform.(event), transform_state}

          {:arity, 2} ->
            transform.(event, transform_state)

          _ ->
            # Try stateless first, fall back to stateful
            try do
              {transform.(event), transform_state}
            rescue
              _ -> transform.(event, transform_state)
            end
        end

      case result do
        {transformed, new_state} ->
          {:ok, transformed, new_state}

        transformed ->
          {:ok, transformed, transform_state}
      end
    rescue
      e ->
        handle_transform_error(e, event, transform_state, error_strategy)
    catch
      kind, reason ->
        handle_transform_error({kind, reason}, event, transform_state, error_strategy)
    end
  end

  @spec handle_transform_error(term(), term(), term(), error_strategy()) ::
          {:skip, term()} | {:error, term(), term()}
  defp handle_transform_error(error, event, transform_state, strategy) do
    case strategy do
      :skip ->
        {:skip, transform_state}

      :propagate ->
        {:error, error, transform_state}

      :log ->
        Logger.warning(
          "[Pipeline.Processor] Transform error: #{inspect(error)} for event: #{inspect(event)}"
        )

        {:skip, transform_state}
    end
  end
end
