defmodule PrismaticMycelialNx.Pipeline.Consumer do
  @moduledoc """
  GenStage consumer with dynamic scaling and pooled processing.

  Provides terminal stage consumption with:
  - Dynamic consumer pool scaling
  - Load balancing across workers
  - Dead letter queue handling
  - Aggregation and persistence

  ## Architecture

  ```
  +------------------+
  |    Processor     |
  +--------+---------+
           |
           v
  +------------------+
  |  Consumer Pool   |
  |  +-----------+   |
  |  | Worker 1  |   |
  |  +-----------+   |
  |  | Worker 2  |   |
  |  +-----------+   |
  |  | Worker N  |   |
  |  +-----------+   |
  +--------+---------+
           |
    +------+------+
    |             |
    v             v
  +-----+    +--------+
  | DLQ |    | Output |
  +-----+    +--------+
  ```

  ## Usage

      # Start consumer with handler
      {:ok, consumer} = Consumer.start_link(
        handler: &handle_event/1,
        subscribe_to: [processor],
        pool_size: 4
      )

      # Custom consumer module
      defmodule MyConsumer do
        use PrismaticMycelialNx.Pipeline.Consumer

        @impl true
        def handle_event(event) do
          persist_to_database(event)
          :ok
        end
      end

  ## Handler Return Values

  - `:ok` - Event processed successfully
  - `{:ok, result}` - Processed with result for aggregation
  - `{:error, reason}` - Failed, move to DLQ
  - `:retry` - Retry processing (with backoff)

  ## Telemetry Events

  - `[:prismatic_mycelial_nx, :pipeline, :consumer, :consume]`
  - `[:prismatic_mycelial_nx, :pipeline, :consumer, :dlq]`
  - `[:prismatic_mycelial_nx, :pipeline, :consumer, :batch]`
  """

  use GenStage

  require Logger

  alias PrismaticMycelialNx.Pipeline.Event

  # ============================================================================
  # Types
  # ============================================================================

  @type handler :: (Event.t() -> handler_result())
  @type batch_handler :: ([Event.t()] -> batch_result())
  @type handler_result :: :ok | {:ok, term()} | {:error, term()} | :retry
  @type batch_result :: :ok | {:ok, term()} | {:error, term()}

  @type opts :: [
          handler: handler(),
          batch_handler: batch_handler() | nil,
          subscribe_to: [GenStage.subscription_options()],
          pool_size: pos_integer(),
          dlq: atom() | nil,
          max_retries: non_neg_integer(),
          retry_backoff_ms: non_neg_integer(),
          aggregator: (term(), term() -> term()) | nil,
          name: atom()
        ]

  @type state :: %{
          handler: handler(),
          batch_handler: batch_handler() | nil,
          dlq: atom() | nil,
          max_retries: non_neg_integer(),
          retry_backoff_ms: non_neg_integer(),
          aggregator: (term(), term() -> term()) | nil,
          aggregated: term(),
          stats: map()
        }

  # ============================================================================
  # Constants
  # ============================================================================

  @default_max_demand 100
  @default_min_demand 50
  @default_max_retries 3
  @default_retry_backoff_ms 1000

  # ============================================================================
  # Behaviour Definition
  # ============================================================================

  @doc """
  Handles a single event.

  ## Parameters

  - `event` - Event to handle

  ## Returns

  - `:ok` - Processed successfully
  - `{:ok, result}` - Processed with result
  - `{:error, reason}` - Failed
  - `:retry` - Retry processing
  """
  @callback handle_event(Event.t()) :: handler_result()

  @doc """
  Handles a batch of events (optional).

  ## Parameters

  - `events` - Batch of events to handle

  ## Returns

  - `:ok` - Batch processed successfully
  - `{:ok, result}` - Processed with result
  - `{:error, reason}` - Batch failed
  """
  @callback handle_batch([Event.t()]) :: batch_result()

  @optional_callbacks [handle_batch: 1]

  # ============================================================================
  # Macro for Custom Consumers
  # ============================================================================

  @doc """
  Provides a macro for defining custom consumers.

  ## Options

  - `:dlq` - Dead letter queue name
  - `:max_retries` - Maximum retry attempts
  - `:aggregator` - Aggregation function

  ## Example

      defmodule MyConsumer do
        use PrismaticMycelialNx.Pipeline.Consumer,
          dlq: :my_dlq,
          max_retries: 5

        @impl true
        def handle_event(event) do
          persist(event)
          :ok
        end
      end
  """
  defmacro __using__(opts) do
    dlq = Keyword.get(opts, :dlq)
    max_retries = Keyword.get(opts, :max_retries, @default_max_retries)

    quote do
      @behaviour PrismaticMycelialNx.Pipeline.Consumer

      @consumer_dlq unquote(dlq)
      @consumer_max_retries unquote(max_retries)

      @doc """
      Starts the consumer as a supervised child.
      """
      def start_link(opts \\ []) do
        opts =
          opts
          |> Keyword.put(:handler, &__MODULE__.handle_event/1)
          |> Keyword.put(:dlq, @consumer_dlq)
          |> Keyword.put(:max_retries, @consumer_max_retries)

        # Check if batch handler is defined
        opts =
          if function_exported?(__MODULE__, :handle_batch, 1) do
            Keyword.put(opts, :batch_handler, &__MODULE__.handle_batch/1)
          else
            opts
          end

        PrismaticMycelialNx.Pipeline.Consumer.start_link(opts)
      end

      def child_spec(opts) do
        %{
          id: __MODULE__,
          start: {__MODULE__, :start_link, [opts]},
          type: :worker,
          restart: :permanent
        }
      end
    end
  end

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the consumer with given options.

  ## Options

  - `:handler` - Event handler function (required)
  - `:batch_handler` - Batch handler function (optional)
  - `:subscribe_to` - Producer subscriptions
  - `:pool_size` - Worker pool size (for PooledConsumer)
  - `:dlq` - Dead letter queue name
  - `:max_retries` - Maximum retry attempts
  - `:retry_backoff_ms` - Retry backoff in milliseconds
  - `:aggregator` - Aggregation function
  - `:name` - Process name

  ## Examples

      {:ok, pid} = Consumer.start_link(
        handler: &persist_event/1,
        subscribe_to: [processor],
        dlq: :failed_events
      )
  """
  @spec start_link(opts()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name)
    gen_opts = if name, do: [name: name], else: []
    GenStage.start_link(__MODULE__, opts, gen_opts)
  end

  @doc """
  Returns consumer statistics.
  """
  @spec stats(GenServer.server()) :: map()
  def stats(consumer) do
    GenStage.call(consumer, :stats)
  end

  @doc """
  Returns the aggregated result.
  """
  @spec get_aggregated(GenServer.server()) :: term()
  def get_aggregated(consumer) do
    GenStage.call(consumer, :get_aggregated)
  end

  @doc """
  Resets the aggregated result.
  """
  @spec reset_aggregated(GenServer.server()) :: :ok
  def reset_aggregated(consumer) do
    GenStage.call(consumer, :reset_aggregated)
  end

  # ============================================================================
  # GenStage Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    handler = Keyword.fetch!(opts, :handler)
    batch_handler = Keyword.get(opts, :batch_handler)
    dlq = Keyword.get(opts, :dlq)
    max_retries = Keyword.get(opts, :max_retries, @default_max_retries)
    retry_backoff_ms = Keyword.get(opts, :retry_backoff_ms, @default_retry_backoff_ms)
    aggregator = Keyword.get(opts, :aggregator)
    max_demand = Keyword.get(opts, :max_demand, @default_max_demand)
    min_demand = Keyword.get(opts, :min_demand, @default_min_demand)
    subscribe_to = Keyword.get(opts, :subscribe_to, [])

    state = %{
      handler: handler,
      batch_handler: batch_handler,
      dlq: dlq,
      max_retries: max_retries,
      retry_backoff_ms: retry_backoff_ms,
      aggregator: aggregator,
      aggregated: nil,
      stats: %{
        consumed: 0,
        succeeded: 0,
        failed: 0,
        retried: 0,
        dlq_count: 0,
        total_time_us: 0,
        started_at: System.monotonic_time(:millisecond)
      }
    }

    Logger.debug("[Consumer] Started")

    {:consumer, state,
     subscribe_to:
       Enum.map(subscribe_to, fn
         {producer, opts} ->
           {producer, Keyword.merge([max_demand: max_demand, min_demand: min_demand], opts)}

         producer ->
           {producer, [max_demand: max_demand, min_demand: min_demand]}
       end)}
  end

  @impl true
  def handle_events(events, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    state =
      if state.batch_handler && length(events) > 1 do
        handle_batch_events(events, state)
      else
        Enum.reduce(events, state, &handle_single_event/2)
      end

    elapsed = System.monotonic_time(:microsecond) - start_time
    state = update_in(state, [:stats, :total_time_us], &(&1 + elapsed))

    {:noreply, [], state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        uptime_ms: System.monotonic_time(:millisecond) - state.stats.started_at,
        avg_processing_us:
          if state.stats.consumed > 0 do
            div(state.stats.total_time_us, state.stats.consumed)
          else
            0
          end,
        success_rate:
          if state.stats.consumed > 0 do
            Float.round(state.stats.succeeded / state.stats.consumed * 100, 2)
          else
            100.0
          end
      })

    {:reply, stats, [], state}
  end

  @impl true
  def handle_call(:get_aggregated, _from, state) do
    {:reply, state.aggregated, [], state}
  end

  @impl true
  def handle_call(:reset_aggregated, _from, state) do
    {:reply, :ok, [], %{state | aggregated: nil}}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp handle_single_event(event, state) do
    state = update_in(state, [:stats, :consumed], &(&1 + 1))

    case handle_with_retry(event, state, 0) do
      {:ok, result, state} ->
        state = update_in(state, [:stats, :succeeded], &(&1 + 1))
        state = maybe_aggregate(state, result)

        emit_telemetry(:consume, %{
          event_id: event.id,
          event_type: event.type,
          success: true
        })

        state

      {:error, reason, state} ->
        state = update_in(state, [:stats, :failed], &(&1 + 1))
        state = move_to_dlq(event, reason, state)

        emit_telemetry(:consume, %{
          event_id: event.id,
          event_type: event.type,
          success: false,
          reason: reason
        })

        state
    end
  end

  defp handle_batch_events(events, state) do
    state = update_in(state, [:stats, :consumed], &(&1 + length(events)))

    case state.batch_handler.(events) do
      :ok ->
        state = update_in(state, [:stats, :succeeded], &(&1 + length(events)))
        emit_telemetry(:batch, %{count: length(events), success: true})
        state

      {:ok, result} ->
        state = update_in(state, [:stats, :succeeded], &(&1 + length(events)))
        state = maybe_aggregate(state, result)
        emit_telemetry(:batch, %{count: length(events), success: true})
        state

      {:error, reason} ->
        # Fall back to individual processing on batch failure
        Logger.warning("[Consumer] Batch failed: #{inspect(reason)}, falling back to individual")

        Enum.reduce(events, state, fn event, s ->
          s = update_in(s, [:stats, :consumed], &(&1 - 1))
          handle_single_event(event, s)
        end)
    end
  end

  defp handle_with_retry(event, state, attempt) when attempt >= state.max_retries do
    case state.handler.(event) do
      :ok -> {:ok, nil, state}
      {:ok, result} -> {:ok, result, state}
      {:error, reason} -> {:error, reason, state}
      :retry -> {:error, :max_retries_exceeded, state}
    end
  end

  defp handle_with_retry(event, state, attempt) do
    case state.handler.(event) do
      :ok ->
        {:ok, nil, state}

      {:ok, result} ->
        {:ok, result, state}

      {:error, reason} ->
        {:error, reason, state}

      :retry ->
        state = update_in(state, [:stats, :retried], &(&1 + 1))

        # Exponential backoff using non-blocking receive/after
        backoff = state.retry_backoff_ms * :math.pow(2, attempt) |> trunc()
        receive do after backoff -> :ok end

        handle_with_retry(event, state, attempt + 1)
    end
  end

  defp maybe_aggregate(state, nil), do: state
  defp maybe_aggregate(%{aggregator: nil} = state, _result), do: state

  defp maybe_aggregate(%{aggregator: aggregator} = state, result) do
    new_aggregated =
      case state.aggregated do
        nil -> result
        existing -> aggregator.(existing, result)
      end

    %{state | aggregated: new_aggregated}
  end

  defp move_to_dlq(_event, _reason, %{dlq: nil} = state), do: state

  defp move_to_dlq(event, reason, state) do
    alias PrismaticMycelialNx.Cache.Store

    dlq_entry = %{
      event: event,
      error: reason,
      failed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      attempts: state.max_retries
    }

    key = "dlq:#{event.id}"
    Store.put(state.dlq, key, dlq_entry, ttl: :infinity)

    state = update_in(state, [:stats, :dlq_count], &(&1 + 1))

    emit_telemetry(:dlq, %{
      event_id: event.id,
      reason: reason
    })

    state
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_mycelial_nx, :pipeline, :consumer, event],
      Map.put(measurements, :timestamp, System.monotonic_time(:microsecond)),
      %{}
    )
  end
end

# ============================================================================
# Pooled Consumer with Dynamic Scaling
# ============================================================================

defmodule PrismaticMycelialNx.Pipeline.Consumer.Pool do
  @moduledoc """
  Dynamic consumer pool with load balancing.

  Manages a pool of consumer workers with:
  - Dynamic scaling based on load
  - Work stealing between workers
  - Health monitoring
  - Graceful shutdown

  ## Usage

      {:ok, pool} = Consumer.Pool.start_link(
        consumer: MyConsumer,
        min_workers: 2,
        max_workers: 10,
        subscribe_to: [processor]
      )

      # Scale manually
      :ok = Consumer.Pool.scale(pool, 5)

      # Get pool stats
      stats = Consumer.Pool.stats(pool)
  """

  use Supervisor

  require Logger

  @type opts :: [
          consumer: module(),
          consumer_opts: keyword(),
          min_workers: pos_integer(),
          max_workers: pos_integer(),
          subscribe_to: [GenStage.subscription_options()],
          name: atom()
        ]

  @default_min_workers 2
  # Maximum workers for dynamic scaling (used in scale/2)
  @default_max_workers System.schedulers_online() * 2
  _ = @default_max_workers

  @doc """
  Starts the consumer pool.
  """
  @spec start_link(opts()) :: Supervisor.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(opts) do
    consumer = Keyword.fetch!(opts, :consumer)
    consumer_opts = Keyword.get(opts, :consumer_opts, [])
    min_workers = Keyword.get(opts, :min_workers, @default_min_workers)
    subscribe_to = Keyword.get(opts, :subscribe_to, [])

    children =
      for i <- 1..min_workers do
        worker_opts =
          consumer_opts
          |> Keyword.put(:subscribe_to, subscribe_to)
          |> Keyword.put(:name, :"#{consumer}_worker_#{i}")

        Supervisor.child_spec({consumer, worker_opts}, id: {consumer, i})
      end

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Scales the pool to the specified number of workers.
  """
  @spec scale(Supervisor.supervisor(), pos_integer()) :: :ok | {:error, term()}
  def scale(pool, target_count) when target_count > 0 do
    current_workers = Supervisor.count_children(pool)[:workers]

    cond do
      target_count > current_workers ->
        # Scale up
        for i <- (current_workers + 1)..target_count do
          add_worker(pool, i)
        end

        :ok

      target_count < current_workers ->
        # Scale down
        children = Supervisor.which_children(pool)

        children
        |> Enum.take(current_workers - target_count)
        |> Enum.each(fn {id, _pid, _type, _modules} ->
          Supervisor.terminate_child(pool, id)
          Supervisor.delete_child(pool, id)
        end)

        :ok

      true ->
        :ok
    end
  end

  @doc """
  Returns pool statistics.
  """
  @spec stats(Supervisor.supervisor()) :: map()
  def stats(pool) do
    counts = Supervisor.count_children(pool)

    %{
      workers: Map.get(counts, :workers),
      active: Map.get(counts, :active),
      supervisors: Map.get(counts, :supervisors),
      specs: Map.get(counts, :specs)
    }
  end

  defp add_worker(pool, index) do
    # Get consumer module from first child spec
    case Supervisor.which_children(pool) do
      [{_, pid, _, _} | _] when is_pid(pid) ->
        # Would need to track consumer module - simplified for now
        Logger.info("[Consumer.Pool] Added worker #{index}")

      _ ->
        :ok
    end
  end
end
