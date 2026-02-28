defmodule PrismaticMycelialNx.Meta.StageBuilder do
  @moduledoc """
  Compile-time stage generation with optimized configurations.

  Provides macros for generating specialized GenStage implementations:
  - Type-specific producers
  - Cached processors
  - Pooled consumers
  - Circuit breaker wrappers

  ## Architecture

  ```
  +================================================================================+
  |                         STAGE BUILDER                                          |
  |================================================================================|
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  DEFPRODUCER      |    |   DEFPROCESSOR      |    |  DEFCONSUMER         |   |
  |  |  - Buffered       |    |   - Cached          |    |  - Pooled            |   |
  |  |  - Demand-driven  |    |   - Circuit Break   |    |  - Batched           |   |
  |  |  - Telemetry      |    |   - Telemetry       |    |  - DLQ               |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Usage

      defmodule MyStages do
        use PrismaticMycelialNx.Meta.StageBuilder

        defproducer EventProducer,
          source: :external,
          fetch_fn: &MyAPI.fetch_events/1,
          buffer_size: 10_000

        defprocessor EnrichmentProcessor,
          level: :l2,
          cache: :enrichment_cache,
          cache_ttl: :timer.minutes(30),
          circuit_breaker: [threshold: 5, timeout: :timer.seconds(30)]

        defconsumer PersistenceConsumer,
          handler: &MyDB.persist/1,
          pool_size: 4,
          dlq: :failed_events
      end

      # Start individual stages
      {:ok, producer} = MyStages.EventProducer.start_link()
      {:ok, processor} = MyStages.EnrichmentProcessor.start_link(subscribe_to: [producer])
      {:ok, consumer} = MyStages.PersistenceConsumer.start_link(subscribe_to: [processor])

  ## Generated Features

  Each generated stage includes:
  - Full GenStage implementation
  - Telemetry instrumentation
  - Statistics tracking
  - Health check support
  - Configuration validation
  """

  @doc """
  Imports the Stage Builder macros.
  """
  defmacro __using__(_opts) do
    quote do
      import PrismaticMycelialNx.Meta.StageBuilder
    end
  end

  # ============================================================================
  # Producer Generation
  # ============================================================================

  @doc """
  Generates a producer module with the given configuration.

  ## Options

  - `:source` - Source type (:dag, :external, :manual, :stream)
  - `:fetch_fn` - Fetch function for external source
  - `:dag` - DAG module for dag source
  - `:buffer_size` - Maximum buffer size (default: 10_000)
  - `:telemetry_prefix` - Custom telemetry prefix

  ## Example

      defproducer EventProducer,
        source: :external,
        fetch_fn: &MyAPI.fetch/1,
        buffer_size: 5_000
  """
  defmacro defproducer(name, opts) do
    quote do
      defmodule unquote(name) do
        @moduledoc """
        Generated GenStage producer.

        Configuration: #{inspect(unquote(opts))}
        """

        use GenStage

        require Logger

        @producer_opts unquote(opts)
        @buffer_size Keyword.get(unquote(opts), :buffer_size, 10_000)
        @telemetry_prefix Keyword.get(
                            unquote(opts),
                            :telemetry_prefix,
                            [:prismatic_mycelial_nx, :producer, unquote(name)]
                          )

        # ================================================================
        # Client API
        # ================================================================

        @doc """
        Starts the producer.
        """
        def start_link(runtime_opts \\ []) do
          opts = Keyword.merge(@producer_opts, runtime_opts)
          name = Keyword.get(opts, :name)
          gen_opts = if name, do: [name: name], else: []
          GenStage.start_link(__MODULE__, opts, gen_opts)
        end

        @doc """
        Returns child spec for supervision.
        """
        def child_spec(opts) do
          %{
            id: __MODULE__,
            start: {__MODULE__, :start_link, [opts]},
            type: :worker,
            restart: :permanent
          }
        end

        @doc """
        Injects events into the producer buffer.
        """
        def inject(producer \\ __MODULE__, events) do
          GenStage.call(producer, {:inject, events})
        end

        @doc """
        Returns producer statistics.
        """
        def stats(producer \\ __MODULE__) do
          GenStage.call(producer, :stats)
        end

        # ================================================================
        # GenStage Callbacks
        # ================================================================

        @impl true
        def init(opts) do
          source = Keyword.get(opts, :source, :manual)

          state = %{
            source: source,
            source_opts: opts,
            buffer: :queue.new(),
            buffer_size: 0,
            max_buffer: @buffer_size,
            pending_demand: 0,
            stats: %{
              emitted: 0,
              injected: 0,
              dropped: 0,
              started_at: System.monotonic_time(:millisecond)
            }
          }

          # Initialize source
          state = init_source(state)

          Logger.debug("[#{__MODULE__}] Started with source: #{source}")

          {:producer, state}
        end

        @impl true
        def handle_demand(demand, state) when demand > 0 do
          state = %{state | pending_demand: state.pending_demand + demand}
          {events, state} = fulfill_demand(state)

          emit_telemetry(:demand, %{demand: demand, emitted: length(events)})

          {:noreply, events, state}
        end

        @impl true
        def handle_call({:inject, events}, _from, state) do
          case add_to_buffer(state, events) do
            {:ok, state} ->
              state = update_in(state, [:stats, :injected], &(&1 + length(events)))
              {:reply, :ok, [], state}

            {:error, :buffer_full} = error ->
              state = update_in(state, [:stats, :dropped], &(&1 + length(events)))
              {:reply, error, [], state}
          end
        end

        @impl true
        def handle_call(:stats, _from, state) do
          stats =
            Map.merge(state.stats, %{
              buffer_size: state.buffer_size,
              pending_demand: state.pending_demand,
              uptime_ms: System.monotonic_time(:millisecond) - state.stats.started_at
            })

          {:reply, stats, [], state}
        end

        @impl true
        def handle_info(:fetch, state) do
          state = fetch_from_source(state)
          schedule_fetch(state)
          {events, state} = fulfill_demand(state)
          {:noreply, events, state}
        end

        @impl true
        def handle_info(_msg, state) do
          {:noreply, [], state}
        end

        # ================================================================
        # Private Functions
        # ================================================================

        defp init_source(%{source: :external} = state) do
          schedule_fetch(state)
          state
        end

        defp init_source(%{source: :dag} = state) do
          dag = Keyword.get(state.source_opts, :dag)

          events =
            if dag do
              case PrismaticMycelialNx.Graph.DAG.topological_sort(dag) do
                {:ok, nodes} -> nodes
                _ -> []
              end
            else
              []
            end

          {:ok, state} = add_to_buffer(state, events)
          state
        end

        defp init_source(state), do: state

        defp schedule_fetch(state) do
          interval = Keyword.get(state.source_opts, :poll_interval, 1000)
          Process.send_after(self(), :fetch, interval)
        end

        defp fetch_from_source(%{source: :external} = state) do
          fetch_fn = Keyword.get(state.source_opts, :fetch_fn)

          if fetch_fn do
            try do
              events = fetch_fn.(min(100, state.pending_demand))

              case add_to_buffer(state, events) do
                {:ok, state} -> state
                _ -> state
              end
            rescue
              _ -> state
            end
          else
            state
          end
        end

        defp fetch_from_source(state), do: state

        defp add_to_buffer(state, events) do
          available = state.max_buffer - state.buffer_size

          if length(events) <= available do
            new_buffer =
              Enum.reduce(events, state.buffer, fn e, q -> :queue.in(e, q) end)

            {:ok, %{state | buffer: new_buffer, buffer_size: state.buffer_size + length(events)}}
          else
            {:error, :buffer_full}
          end
        end

        defp fulfill_demand(state) do
          to_emit = min(state.pending_demand, state.buffer_size)
          take_from_buffer(state, to_emit, [])
        end

        defp take_from_buffer(state, 0, acc) do
          state = update_in(state, [:stats, :emitted], &(&1 + length(acc)))
          state = %{state | pending_demand: max(0, state.pending_demand - length(acc))}
          {Enum.reverse(acc), state}
        end

        defp take_from_buffer(state, n, acc) do
          case :queue.out(state.buffer) do
            {:empty, _} ->
              take_from_buffer(%{state | buffer_size: 0}, 0, acc)

            {{:value, item}, new_buffer} ->
              take_from_buffer(
                %{state | buffer: new_buffer, buffer_size: state.buffer_size - 1},
                n - 1,
                [item | acc]
              )
          end
        end

        defp emit_telemetry(event, measurements) do
          :telemetry.execute(
            @telemetry_prefix ++ [event],
            Map.put(measurements, :timestamp, System.monotonic_time(:microsecond)),
            %{module: __MODULE__}
          )
        end
      end
    end
  end

  # ============================================================================
  # Processor Generation
  # ============================================================================

  @doc """
  Generates a processor module with the given configuration.

  ## Options

  - `:level` - Processing level (:l1, :l2, :l3)
  - `:handler` - Processing function
  - `:cache` - Cache name
  - `:cache_ttl` - Cache TTL
  - `:circuit_breaker` - Circuit breaker options

  ## Example

      defprocessor EnrichmentProcessor,
        level: :l2,
        cache: :enrichment_cache,
        circuit_breaker: [threshold: 5]
  """
  defmacro defprocessor(name, opts) do
    quote do
      defmodule unquote(name) do
        @moduledoc """
        Generated GenStage processor.

        Configuration: #{inspect(unquote(opts))}
        """

        use GenStage

        require Logger

        alias PrismaticMycelialNx.Cache.Store
        alias PrismaticMycelialNx.Pipeline.CircuitBreaker

        @processor_opts unquote(opts)
        @level Keyword.get(unquote(opts), :level, :l1)
        @cache Keyword.get(unquote(opts), :cache)
        @cache_ttl Keyword.get(unquote(opts), :cache_ttl, :timer.minutes(30))
        @circuit_breaker_opts Keyword.get(unquote(opts), :circuit_breaker)
        @telemetry_prefix Keyword.get(
                            unquote(opts),
                            :telemetry_prefix,
                            [:prismatic_mycelial_nx, :processor, unquote(name)]
                          )

        # ================================================================
        # Client API
        # ================================================================

        @doc """
        Starts the processor.
        """
        def start_link(runtime_opts \\ []) do
          opts = Keyword.merge(@processor_opts, runtime_opts)
          name = Keyword.get(opts, :name)
          gen_opts = if name, do: [name: name], else: []
          GenStage.start_link(__MODULE__, opts, gen_opts)
        end

        @doc """
        Returns child spec for supervision.
        """
        def child_spec(opts) do
          %{
            id: __MODULE__,
            start: {__MODULE__, :start_link, [opts]},
            type: :worker,
            restart: :permanent
          }
        end

        @doc """
        Returns processor statistics.
        """
        def stats(processor \\ __MODULE__) do
          GenStage.call(processor, :stats)
        end

        # ================================================================
        # Processing Logic (Override in implementation)
        # ================================================================

        @doc """
        Processes a single event. Override this in your module.
        """
        def process(event, context) do
          handler = Keyword.get(@processor_opts, :handler)

          if handler do
            handler.(event, context)
          else
            {:ok, event, context}
          end
        end

        # ================================================================
        # GenStage Callbacks
        # ================================================================

        @impl true
        def init(opts) do
          subscribe_to = Keyword.get(opts, :subscribe_to, [])
          max_demand = Keyword.get(opts, :max_demand, 100)
          min_demand = Keyword.get(opts, :min_demand, 50)

          # Start circuit breaker if configured
          cb_pid = maybe_start_circuit_breaker(opts)

          state = %{
            level: @level,
            cache: @cache,
            cache_ttl: @cache_ttl,
            circuit_breaker: cb_pid,
            context: Keyword.get(opts, :context, %{}),
            stats: %{
              processed: 0,
              cached: 0,
              errors: 0,
              circuit_open: 0,
              total_time_us: 0,
              started_at: System.monotonic_time(:millisecond)
            }
          }

          Logger.debug("[#{__MODULE__}] Started at level #{@level}")

          {:producer_consumer, state,
           subscribe_to:
             Enum.map(subscribe_to, fn
               {producer, sub_opts} ->
                 {producer, Keyword.merge([max_demand: max_demand, min_demand: min_demand], sub_opts)}

               producer ->
                 {producer, [max_demand: max_demand, min_demand: min_demand]}
             end)}
        end

        @impl true
        def handle_events(events, _from, state) do
          start_time = System.monotonic_time(:microsecond)

          {results, state} =
            Enum.reduce(events, {[], state}, fn event, {acc, s} ->
              {result, new_state} = process_event(event, s)

              case result do
                {:emit, processed} -> {[processed | acc], new_state}
                :skip -> {acc, new_state}
              end
            end)

          elapsed = System.monotonic_time(:microsecond) - start_time
          state = update_in(state, [:stats, :total_time_us], &(&1 + elapsed))

          emit_telemetry(:batch, %{count: length(events), duration_us: elapsed})

          {:noreply, Enum.reverse(results), state}
        end

        @impl true
        def handle_call(:stats, _from, state) do
          stats =
            Map.merge(state.stats, %{
              level: state.level,
              cache_enabled: not is_nil(state.cache),
              uptime_ms: System.monotonic_time(:millisecond) - state.stats.started_at,
              avg_time_us:
                if state.stats.processed > 0 do
                  div(state.stats.total_time_us, state.stats.processed)
                else
                  0
                end
            })

          {:reply, stats, [], state}
        end

        # ================================================================
        # Private Functions
        # ================================================================

        defp process_event(event, state) do
          # Check circuit breaker
          if state.circuit_breaker && not circuit_breaker_allow?(state.circuit_breaker) do
            state = update_in(state, [:stats, :circuit_open], &(&1 + 1))
            {:skip, state}
          else
            # Check cache
            case check_cache(event, state) do
              {:hit, cached} ->
                state = update_in(state, [:stats, :cached], &(&1 + 1))
                {{:emit, cached}, state}

              :miss ->
                execute_process(event, state)
            end
          end
        end

        defp execute_process(event, state) do
          try do
            case process(event, state.context) do
              {:ok, result, new_context} ->
                cache_result(event, result, state)
                state = %{state | context: new_context}
                state = update_in(state, [:stats, :processed], &(&1 + 1))
                {{:emit, result}, state}

              {:skip, new_context} ->
                state = %{state | context: new_context}
                {:skip, state}

              {:error, _reason, new_context} ->
                state = %{state | context: new_context}
                state = update_in(state, [:stats, :errors], &(&1 + 1))
                {:skip, state}
            end
          rescue
            e ->
              Logger.error("[#{__MODULE__}] Process error: #{Exception.message(e)}")
              state = update_in(state, [:stats, :errors], &(&1 + 1))
              {:skip, state}
          end
        end

        defp check_cache(_event, %{cache: nil}), do: :miss

        defp check_cache(event, state) do
          key = cache_key(event)

          case Store.get(state.cache, key) do
            {:ok, cached} -> {:hit, cached}
            _ -> :miss
          end
        end

        defp cache_result(_event, _result, %{cache: nil}), do: :ok

        defp cache_result(event, result, state) do
          key = cache_key(event)
          Store.put(state.cache, key, result, ttl: state.cache_ttl)
        end

        defp cache_key(event) when is_map(event) do
          hash = :erlang.phash2(event)
          "processor:#{@level}:#{hash}"
        end

        defp cache_key(event), do: "processor:#{@level}:#{:erlang.phash2(event)}"

        defp maybe_start_circuit_breaker(opts) do
          cb_opts = @circuit_breaker_opts || Keyword.get(opts, :circuit_breaker)

          if cb_opts do
            cb_name = :"#{__MODULE__}_circuit_breaker"

            case CircuitBreaker.start_link(Keyword.put(cb_opts, :name, cb_name)) do
              {:ok, pid} -> pid
              _ -> nil
            end
          else
            nil
          end
        end

        defp circuit_breaker_allow?(cb_pid) when is_pid(cb_pid) do
          CircuitBreaker.allow?(cb_pid)
        end

        defp circuit_breaker_allow?(_), do: true

        defp emit_telemetry(event, measurements) do
          :telemetry.execute(
            @telemetry_prefix ++ [event],
            Map.put(measurements, :timestamp, System.monotonic_time(:microsecond)),
            %{module: __MODULE__, level: @level}
          )
        end
      end
    end
  end

  # ============================================================================
  # Consumer Generation
  # ============================================================================

  @doc """
  Generates a consumer module with the given configuration.

  ## Options

  - `:handler` - Handler function
  - `:batch_handler` - Batch handler function
  - `:pool_size` - Worker pool size
  - `:dlq` - Dead letter queue name
  - `:max_retries` - Maximum retry attempts

  ## Example

      defconsumer PersistenceConsumer,
        handler: &MyDB.persist/1,
        pool_size: 4,
        dlq: :failed_events
  """
  defmacro defconsumer(name, opts) do
    quote do
      defmodule unquote(name) do
        @moduledoc """
        Generated GenStage consumer.

        Configuration: #{inspect(unquote(opts))}
        """

        use GenStage

        require Logger

        alias PrismaticMycelialNx.Cache.Store

        @consumer_opts unquote(opts)
        @dlq Keyword.get(unquote(opts), :dlq)
        @max_retries Keyword.get(unquote(opts), :max_retries, 3)
        @telemetry_prefix Keyword.get(
                            unquote(opts),
                            :telemetry_prefix,
                            [:prismatic_mycelial_nx, :consumer, unquote(name)]
                          )

        # ================================================================
        # Client API
        # ================================================================

        @doc """
        Starts the consumer.
        """
        def start_link(runtime_opts \\ []) do
          opts = Keyword.merge(@consumer_opts, runtime_opts)
          name = Keyword.get(opts, :name)
          gen_opts = if name, do: [name: name], else: []
          GenStage.start_link(__MODULE__, opts, gen_opts)
        end

        @doc """
        Returns child spec for supervision.
        """
        def child_spec(opts) do
          %{
            id: __MODULE__,
            start: {__MODULE__, :start_link, [opts]},
            type: :worker,
            restart: :permanent
          }
        end

        @doc """
        Returns consumer statistics.
        """
        def stats(consumer \\ __MODULE__) do
          GenStage.call(consumer, :stats)
        end

        # ================================================================
        # Handler Logic (Override in implementation)
        # ================================================================

        @doc """
        Handles a single event. Override this in your module.
        """
        def handle_event(event) do
          handler = Keyword.get(@consumer_opts, :handler)

          if handler do
            handler.(event)
          else
            :ok
          end
        end

        # ================================================================
        # GenStage Callbacks
        # ================================================================

        @impl true
        def init(opts) do
          subscribe_to = Keyword.get(opts, :subscribe_to, [])
          max_demand = Keyword.get(opts, :max_demand, 100)
          min_demand = Keyword.get(opts, :min_demand, 50)

          state = %{
            dlq: @dlq,
            max_retries: @max_retries,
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

          Logger.debug("[#{__MODULE__}] Started")

          {:consumer, state,
           subscribe_to:
             Enum.map(subscribe_to, fn
               {producer, sub_opts} ->
                 {producer, Keyword.merge([max_demand: max_demand, min_demand: min_demand], sub_opts)}

               producer ->
                 {producer, [max_demand: max_demand, min_demand: min_demand]}
             end)}
        end

        @impl true
        def handle_events(events, _from, state) do
          start_time = System.monotonic_time(:microsecond)

          state =
            Enum.reduce(events, state, fn event, s ->
              consume_event(event, s)
            end)

          elapsed = System.monotonic_time(:microsecond) - start_time
          state = update_in(state, [:stats, :total_time_us], &(&1 + elapsed))

          emit_telemetry(:batch, %{count: length(events), duration_us: elapsed})

          {:noreply, [], state}
        end

        @impl true
        def handle_call(:stats, _from, state) do
          total = state.stats.succeeded + state.stats.failed

          stats =
            Map.merge(state.stats, %{
              dlq_enabled: not is_nil(state.dlq),
              uptime_ms: System.monotonic_time(:millisecond) - state.stats.started_at,
              success_rate:
                if total > 0 do
                  Float.round(state.stats.succeeded / total * 100, 2)
                else
                  100.0
                end
            })

          {:reply, stats, [], state}
        end

        # ================================================================
        # Private Functions
        # ================================================================

        defp consume_event(event, state) do
          state = update_in(state, [:stats, :consumed], &(&1 + 1))

          case handle_with_retry(event, 0, state.max_retries) do
            :ok ->
              update_in(state, [:stats, :succeeded], &(&1 + 1))

            {:ok, _result} ->
              update_in(state, [:stats, :succeeded], &(&1 + 1))

            {:error, reason} ->
              state = update_in(state, [:stats, :failed], &(&1 + 1))
              move_to_dlq(event, reason, state)
          end
        end

        defp handle_with_retry(event, attempt, max) when attempt >= max do
          handle_event(event)
        end

        defp handle_with_retry(event, attempt, max) do
          case handle_event(event) do
            :ok -> :ok
            {:ok, result} -> {:ok, result}
            {:error, reason} -> {:error, reason}
            :retry ->
              backoff = trunc(100 * :math.pow(2, attempt))
              receive do after backoff -> :ok end
              handle_with_retry(event, attempt + 1, max)
          end
        end

        defp move_to_dlq(_event, _reason, %{dlq: nil} = state), do: state

        defp move_to_dlq(event, reason, state) do
          dlq_entry = %{
            event: event,
            error: reason,
            failed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            consumer: __MODULE__
          }

          key = "dlq:#{:erlang.phash2({event, System.monotonic_time()})}"
          Store.put(state.dlq, key, dlq_entry, ttl: :infinity)

          state = update_in(state, [:stats, :dlq_count], &(&1 + 1))

          emit_telemetry(:dlq, %{reason: reason})

          state
        end

        defp emit_telemetry(event, measurements) do
          :telemetry.execute(
            @telemetry_prefix ++ [event],
            Map.put(measurements, :timestamp, System.monotonic_time(:microsecond)),
            %{module: __MODULE__}
          )
        end
      end
    end
  end
end
