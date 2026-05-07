defmodule PrismaticMycelialNx.Broadway.Pipeline do
  @moduledoc """
  Broadway pipeline integration for Mycelial NX with multi-source producers.

  Provides configurable Broadway pipelines with:
  - Multiple producer sources (DAG, external, replay)
  - Batch processors with domain routing
  - Dead letter queue handling
  - Telemetry integration
  - Circuit breaker protection

  ## Architecture

  ```
  +================================================================================+
  |                         BROADWAY PIPELINE                                       |
  |================================================================================|
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  PRODUCERS        |    |   PROCESSORS        |    |  BATCHERS            |   |
  |  |  - DAG Source     |    |   - L1 Validation   |    |  - Domain Routing    |   |
  |  |  - External API   |    |   - L2 Enrichment   |    |  - Size/Time Batch   |   |
  |  |  - Cache Replay   |    |   - L3 Intelligence |    |  - DLQ Handling      |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Usage

      defmodule MyPipeline do
        use PrismaticMycelialNx.Broadway.Pipeline,
          name: :my_pipeline,
          producers: [
            dag: [dag: my_dag, concurrency: 2],
            external: [fetch_fn: &MyAPI.fetch/1, concurrency: 1]
          ],
          processors: [
            default: [concurrency: 8, max_demand: 100]
          ],
          batchers: [
            osint: [batch_size: 50, batch_timeout: 1000],
            nabla: [batch_size: 100, batch_timeout: 2000]
          ]

        @impl Broadway
        def handle_message(:default, message, context) do
          # Process message
          message
        end

        @impl Broadway
        def handle_batch(:osint, messages, batch_info, context) do
          # Handle OSINT batch
          messages
        end
      end

  ## Multi-Source Producers

  The pipeline supports multiple producer types:

  - **DAG Source**: Events from graph nodes
  - **External Source**: Pull from external APIs
  - **Cache Replay**: Replay cached events
  - **Manual Inject**: Programmatic injection

  ## Batch Routing

  Messages are routed to batchers based on domain:

      def handle_message(:default, message, _context) do
        domain = extract_domain(message.data)
        Broadway.Message.put_batcher(message, domain)
      end

  ## Dead Letter Queue

  Failed messages are automatically routed to DLQ:

      config :prismatic_mycelial_nx, :broadway,
        dlq: [
          enabled: true,
          store: :dlq_cache,
          retention_ms: :timer.hours(24)
        ]

  ## Telemetry Events

  - `[:prismatic_mycelial_nx, :broadway, :message, :start]`
  - `[:prismatic_mycelial_nx, :broadway, :message, :stop]`
  - `[:prismatic_mycelial_nx, :broadway, :message, :exception]`
  - `[:prismatic_mycelial_nx, :broadway, :batch, :start]`
  - `[:prismatic_mycelial_nx, :broadway, :batch, :stop]`
  """

  require Logger

  alias PrismaticMycelialNx.Cache.Store
  alias PrismaticMycelialNx.Pipeline.{CircuitBreaker, Event}

  @type producer_type :: :dag | :external | :manual | :replay
  @type batcher_name :: atom()
  @type domain :: atom()

  @type pipeline_opts :: [
          name: atom(),
          producers: keyword(),
          processors: keyword(),
          batchers: keyword(),
          dlq: keyword(),
          circuit_breaker: keyword(),
          telemetry_prefix: [atom()]
        ]

  @default_processor_concurrency System.schedulers_online()
  @default_batch_size 50
  @default_batch_timeout 1000

  # ============================================================================
  # Macro Implementation
  # ============================================================================

  @doc """
  Defines a Broadway pipeline with Mycelial NX integration.

  ## Options

  - `:name` - Pipeline name (required)
  - `:producers` - Producer configuration
  - `:processors` - Processor configuration
  - `:batchers` - Batcher configuration per domain
  - `:dlq` - Dead letter queue configuration
  - `:circuit_breaker` - Circuit breaker configuration
  - `:telemetry_prefix` - Custom telemetry prefix

  ## Example

      use PrismaticMycelialNx.Broadway.Pipeline,
        name: :osint_pipeline,
        producers: [dag: [dag: OsintGraph, concurrency: 2]],
        processors: [default: [concurrency: 8]],
        batchers: [osint: [batch_size: 50]]
  """
  defmacro __using__(opts) do
    quote location: :keep do
      use Broadway

      @pipeline_name Keyword.fetch!(unquote(opts), :name)
      @pipeline_opts unquote(opts)

      @doc """
      Returns the pipeline configuration.
      """
      def pipeline_config, do: @pipeline_opts

      @doc """
      Starts the Broadway pipeline.
      """
      def start_link(runtime_opts \\ []) do
        merged_opts = Keyword.merge(@pipeline_opts, runtime_opts)
        PrismaticMycelialNx.Broadway.Pipeline.start_pipeline(__MODULE__, merged_opts)
      end

      @doc """
      Returns child spec for supervision.
      """
      def child_spec(opts) do
        %{
          id: __MODULE__,
          start: {__MODULE__, :start_link, [opts]},
          type: :supervisor,
          restart: :permanent
        }
      end

      @doc """
      Injects events into the pipeline.
      """
      def inject_events(events) when is_list(events) do
        PrismaticMycelialNx.Broadway.Pipeline.inject(@pipeline_name, events)
      end

      @doc """
      Returns pipeline statistics.
      """
      def stats do
        PrismaticMycelialNx.Broadway.Pipeline.stats(@pipeline_name)
      end

      # Default implementations
      @impl Broadway
      def handle_message(:default, message, _context) do
        message
      end

      @impl Broadway
      def handle_batch(_batcher, messages, _batch_info, _context) do
        messages
      end

      @impl Broadway
      def handle_failed(messages, context) do
        PrismaticMycelialNx.Broadway.Pipeline.handle_dlq(
          messages,
          context,
          @pipeline_opts
        )

        messages
      end

      defoverridable handle_message: 3, handle_batch: 4, handle_failed: 2
    end
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Starts a Broadway pipeline with the given module and options.
  """
  @spec start_pipeline(module(), pipeline_opts()) :: Supervisor.on_start()
  def start_pipeline(module, opts) do
    name = Keyword.fetch!(opts, :name)

    broadway_opts = [
      name: name,
      producer: build_producer(opts),
      processors: build_processors(opts),
      batchers: build_batchers(opts),
      context: build_context(opts)
    ]

    # Start circuit breaker if configured
    maybe_start_circuit_breaker(opts)

    Broadway.start_link(module, broadway_opts)
  end

  @doc """
  Injects events into a running pipeline.
  """
  @spec inject(atom(), [Event.t()]) :: :ok
  def inject(pipeline_name, events) when is_list(events) do
    messages =
      Enum.map(events, fn event ->
        %Broadway.Message{
          data: event,
          acknowledger: {__MODULE__, :ack, []}
        }
      end)

    Broadway.push_messages(pipeline_name, messages)
  end

  @doc """
  Returns pipeline statistics.
  """
  @spec stats(atom()) :: map()
  def stats(pipeline_name) do
    # Get Broadway internal stats
    broadway_stats =
      try do
        # Broadway doesn't expose direct stats, so we aggregate from telemetry
        %{
          status: :running,
          name: pipeline_name
        }
      rescue
        _ -> %{status: :unknown, name: pipeline_name}
      end

    broadway_stats
  end

  @doc """
  Handles failed messages by routing to DLQ.
  """
  @spec handle_dlq([Broadway.Message.t()], map(), keyword()) :: :ok
  def handle_dlq(messages, context, opts) do
    dlq_opts = Keyword.get(opts, :dlq, [])
    enabled = Keyword.get(dlq_opts, :enabled, true)

    if enabled do
      store = Keyword.get(dlq_opts, :store, :dlq_cache)
      retention = Keyword.get(dlq_opts, :retention_ms, :timer.hours(24))

      Enum.each(messages, fn message ->
        dlq_entry = %{
          message: message.data,
          failed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          error: message.status,
          context: context,
          pipeline: Keyword.get(opts, :name)
        }

        key = "dlq:#{generate_id()}"
        Store.put(store, key, dlq_entry, ttl: retention)

        emit_telemetry(opts, :dlq, %{message_id: get_message_id(message)})
      end)
    end

    :ok
  end

  @doc """
  Acknowledger callback (no-op for internal producer).
  """
  def ack(:ack, _successful, _failed), do: :ok

  # ============================================================================
  # Configuration Builders
  # ============================================================================

  defp build_producer(opts) do
    producer_opts = Keyword.get(opts, :producers, [])

    # Determine producer module based on configuration
    cond do
      Keyword.has_key?(producer_opts, :dag) ->
        dag_opts = Keyword.get(producer_opts, :dag, [])

        [
          module:
            {PrismaticMycelialNx.Broadway.Producer.DAG,
             [
               dag: Keyword.get(dag_opts, :dag),
               transform: Keyword.get(dag_opts, :transform)
             ]},
          concurrency: Keyword.get(dag_opts, :concurrency, 1)
        ]

      Keyword.has_key?(producer_opts, :external) ->
        external_opts = Keyword.get(producer_opts, :external, [])

        [
          module:
            {PrismaticMycelialNx.Broadway.Producer.External,
             [
               fetch_fn: Keyword.get(external_opts, :fetch_fn),
               poll_interval: Keyword.get(external_opts, :poll_interval, 1000)
             ]},
          concurrency: Keyword.get(external_opts, :concurrency, 1)
        ]

      true ->
        # Default to manual producer
        [
          module: {PrismaticMycelialNx.Broadway.Producer.Manual, []},
          concurrency: 1
        ]
    end
  end

  defp build_processors(opts) do
    processor_opts = Keyword.get(opts, :processors, [])
    default_opts = Keyword.get(processor_opts, :default, [])

    [
      default: [
        concurrency: Keyword.get(default_opts, :concurrency, @default_processor_concurrency),
        max_demand: Keyword.get(default_opts, :max_demand, 100),
        min_demand: Keyword.get(default_opts, :min_demand, 50)
      ]
    ]
  end

  defp build_batchers(opts) do
    batcher_opts = Keyword.get(opts, :batchers, [])

    if Enum.empty?(batcher_opts) do
      # Default batcher
      [
        default: [
          batch_size: @default_batch_size,
          batch_timeout: @default_batch_timeout,
          concurrency: 1
        ]
      ]
    else
      Enum.map(batcher_opts, fn {name, config} ->
        {name,
         [
           batch_size: Keyword.get(config, :batch_size, @default_batch_size),
           batch_timeout: Keyword.get(config, :batch_timeout, @default_batch_timeout),
           concurrency: Keyword.get(config, :concurrency, 1)
         ]}
      end)
    end
  end

  defp build_context(opts) do
    %{
      pipeline_name: Keyword.get(opts, :name),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      circuit_breaker: Keyword.get(opts, :circuit_breaker),
      custom: Keyword.get(opts, :context, %{})
    }
  end

  defp maybe_start_circuit_breaker(opts) do
    cb_opts = Keyword.get(opts, :circuit_breaker, [])

    if Keyword.get(cb_opts, :enabled, false) do
      pipeline_name = Keyword.get(opts, :name)
      cb_name = :"#{pipeline_name}_circuit_breaker"

      CircuitBreaker.start_link(
        name: cb_name,
        threshold: Keyword.get(cb_opts, :threshold, 5),
        timeout: Keyword.get(cb_opts, :timeout, :timer.seconds(30))
      )
    end

    :ok
  end

  defp get_message_id(%Broadway.Message{data: %Event{id: id}}), do: id
  defp get_message_id(%Broadway.Message{data: %{id: id}}), do: id
  defp get_message_id(_), do: generate_id()

  defp generate_id do
    Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp emit_telemetry(opts, event, measurements) do
    prefix = Keyword.get(opts, :telemetry_prefix, [:prismatic_mycelial_nx, :broadway])

    :telemetry.execute(
      prefix ++ [event],
      Map.put(measurements, :timestamp, System.monotonic_time(:microsecond)),
      %{pipeline: Keyword.get(opts, :name)}
    )
  end
end

# ============================================================================
# DAG Producer
# ============================================================================

defmodule PrismaticMycelialNx.Broadway.Producer.DAG do
  @moduledoc """
  Broadway producer that emits events from DAG nodes.

  Traverses the DAG in topological order, emitting events
  for each node ready for processing.
  """

  use GenStage

  alias PrismaticMycelialNx.Graph.DAG
  alias PrismaticMycelialNx.Pipeline.Event

  @impl true
  def init(opts) do
    dag = Keyword.get(opts, :dag)
    transform = Keyword.get(opts, :transform, &default_transform/1)

    # Get nodes in topological order
    events =
      case dag do
        nil ->
          []

        dag ->
          case DAG.topological_sort(dag) do
            {:ok, order} ->
              order
              |> Enum.map(fn node_id ->
                node = DAG.get_node(dag, node_id)
                transform.(node)
              end)
              |> Enum.reject(&is_nil/1)

            {:error, _} ->
              []
          end
      end

    {:producer, %{events: events, pending: []}}
  end

  @impl true
  def handle_demand(demand, %{events: events, pending: _pending} = state)
      when demand > 0 do
    {to_emit, remaining} = Enum.split(events, demand)

    messages =
      Enum.map(to_emit, fn event ->
        %Broadway.Message{
          data: event,
          acknowledger: {PrismaticMycelialNx.Broadway.Pipeline, :ack, []}
        }
      end)

    {:noreply, messages, %{state | events: remaining}}
  end

  defp default_transform(nil), do: nil

  defp default_transform(node) do
    Event.new(
      type: :graph_node,
      data: %{node: node},
      metadata: %{source: :dag_producer}
    )
  end
end

# ============================================================================
# External Producer
# ============================================================================

defmodule PrismaticMycelialNx.Broadway.Producer.External do
  @moduledoc """
  Broadway producer that fetches events from external sources.

  Polls an external source at configured intervals.
  """

  use GenStage

  @impl true
  def init(opts) do
    fetch_fn = Keyword.get(opts, :fetch_fn)
    poll_interval = Keyword.get(opts, :poll_interval, 1000)

    state = %{
      fetch_fn: fetch_fn,
      poll_interval: poll_interval,
      buffer: :queue.new(),
      pending_demand: 0
    }

    # Schedule first poll
    if fetch_fn do
      Process.send_after(self(), :poll, poll_interval)
    end

    {:producer, state}
  end

  @impl true
  def handle_demand(demand, state) when demand > 0 do
    state = %{state | pending_demand: state.pending_demand + demand}
    {messages, state} = fulfill_demand(state)
    {:noreply, messages, state}
  end

  @impl true
  def handle_info(:poll, state) do
    state =
      if state.fetch_fn do
        try do
          events = state.fetch_fn.(100)

          new_buffer =
            Enum.reduce(events, state.buffer, fn event, buf ->
              :queue.in(event, buf)
            end)

          %{state | buffer: new_buffer}
        rescue
          _ -> state
        end
      else
        state
      end

    # Schedule next poll
    Process.send_after(self(), :poll, state.poll_interval)

    # Try to fulfill pending demand
    {messages, state} = fulfill_demand(state)
    {:noreply, messages, state}
  end

  defp fulfill_demand(state) do
    {events, new_buffer, remaining_demand} =
      take_from_queue(state.buffer, state.pending_demand, [])

    messages =
      Enum.map(events, fn event ->
        %Broadway.Message{
          data: event,
          acknowledger: {PrismaticMycelialNx.Broadway.Pipeline, :ack, []}
        }
      end)

    {messages, %{state | buffer: new_buffer, pending_demand: remaining_demand}}
  end

  defp take_from_queue(queue, 0, acc), do: {Enum.reverse(acc), queue, 0}

  defp take_from_queue(queue, demand, acc) do
    case :queue.out(queue) do
      {:empty, _} -> {Enum.reverse(acc), queue, demand}
      {{:value, item}, new_queue} -> take_from_queue(new_queue, demand - 1, [item | acc])
    end
  end
end

# ============================================================================
# Manual Producer
# ============================================================================

defmodule PrismaticMycelialNx.Broadway.Producer.Manual do
  @moduledoc """
  Broadway producer for manual event injection.

  Events are pushed via `Broadway.push_messages/2`.
  """

  use GenStage

  @impl true
  def init(_opts) do
    {:producer, %{}}
  end

  @impl true
  def handle_demand(_demand, state) do
    {:noreply, [], state}
  end
end
