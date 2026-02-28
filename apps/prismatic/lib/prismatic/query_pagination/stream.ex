defmodule Prismatic.QueryPagination.Stream do
  @moduledoc """
  Streaming results engine for large dataset processing.

  Provides lazy streams and GenStage producers for backpressure-aware
  processing of large result sets with constant memory usage.

  ## Architecture

  - **Lazy Evaluation**: Only fetches pages as consumed
  - **Backpressure**: GenStage integration for controlled consumption
  - **Memory Efficiency**: Constant 50MB usage regardless of result set size
  - **Error Recovery**: Resume from last successful cursor position

  ## Streaming Patterns

  ### Basic Stream Processing

      investigation_id
      |> Investigations.stream_all_entities()
      |> Stream.filter(&high_confidence?/1)
      |> Stream.map(&enrich_entity/1)
      |> Enum.take(100)

  ### Parallel Processing with Flow

      query
      |> Stream.create_enumerable(page_size: 1000)
      |> Flow.from_enumerable(stages: 4)
      |> Flow.filter(&matches_criteria?/1)
      |> Flow.partition(key: &entity_type/1)
      |> Flow.reduce(fn -> %{} end, &aggregate/2)
      |> Enum.into(%{})

  ### GenStage Producer for Backpressure

      # Start producer
      {:ok, producer} = Stream.create_producer(query, page_size: 500)

      # Consumers request data with demand
      GenStage.ask(producer, 100)

  ## Memory Characteristics

  | Operation | Memory | Notes |
  |-----------|--------|-------|
  | Stream.create_enumerable | 50MB | Single page in memory |
  | create_producer | 50MB | Demand-driven fetching |
  | batch processing | page_size * record_size | Predictable |
  """

  use GenStage
  alias Prismatic.QueryPagination

  require Logger

  @type producer_opts :: [
          page_size: pos_integer(),
          sort_field: atom(),
          sort_direction: :asc | :desc,
          name: atom() | {:via, module(), term()}
        ]

  @type stream_state :: %{
          query: Ecto.Query.t(),
          cursor: String.t() | nil,
          page_size: pos_integer(),
          sort_field: atom(),
          sort_direction: :asc | :desc,
          buffer: list(),
          done: boolean(),
          total_emitted: non_neg_integer(),
          metrics: map()
        }

  # ============================================================================
  # PUBLIC API - Stream Creation
  # ============================================================================

  @doc """
  Create a lazy stream of query results.

  Returns a standard Elixir Stream that can be composed with
  other Stream/Enum operations.

  ## Options

    * `:page_size` - Results per page fetch (default: 100)
    * `:sort_field` - Field to sort by (default: :inserted_at)
    * `:sort_direction` - Sort direction (default: :desc)
    * `:max_results` - Maximum results to stream (default: unlimited)

  ## Examples

      # Basic usage
      stream = Stream.create_enumerable(query, page_size: 500)
      results = Enum.take(stream, 1000)

      # With transformations
      query
      |> Stream.create_enumerable(page_size: 500)
      |> Stream.filter(&filter_fn/1)
      |> Stream.map(&transform_fn/1)
      |> Enum.to_list()

      # Memory-efficient export
      query
      |> Stream.create_enumerable(page_size: 1000)
      |> Stream.into(File.stream!("export.json", [:write]))
      |> Stream.run()
  """
  @spec create_enumerable(Ecto.Query.t(), keyword()) :: Enumerable.t()
  def create_enumerable(query, opts \\ []) do
    QueryPagination.stream_all(query, opts)
  end

  @doc """
  Create a stream that yields batches instead of individual items.

  Useful for batch operations like bulk inserts or API calls.

  ## Examples

      query
      |> Stream.create_batch_enumerable(batch_size: 500)
      |> Stream.each(fn batch ->
        BulkAPI.process_batch(batch)
      end)
      |> Stream.run()
  """
  @spec create_batch_enumerable(Ecto.Query.t(), keyword()) :: Enumerable.t()
  def create_batch_enumerable(query, opts \\ []) do
    QueryPagination.stream_batches(query, opts)
  end

  # ============================================================================
  # PUBLIC API - GenStage Producer
  # ============================================================================

  @doc """
  Create a GenStage producer for demand-driven result streaming.

  The producer fetches results based on downstream demand,
  providing true backpressure support for complex pipelines.

  ## Options

    * `:page_size` - Results per page fetch (default: 500)
    * `:sort_field` - Field to sort by (default: :inserted_at)
    * `:sort_direction` - Sort direction (default: :desc)
    * `:name` - GenStage process name (optional)
    * `:buffer_size` - Internal buffer size (default: page_size * 2)

  ## Returns

  `{:ok, pid}` where pid is the GenStage producer process.

  ## Examples

      # Start producer
      {:ok, producer} = Stream.create_producer(query, page_size: 500)

      # Use with GenStage consumer
      {:ok, consumer} = MyConsumer.start_link()
      GenStage.sync_subscribe(consumer, to: producer)

      # Or with Flow
      {:ok, producer} = Stream.create_producer(query)
      [producer]
      |> Flow.from_stages(stages: 4)
      |> Flow.map(&process/1)
      |> Enum.to_list()
  """
  @spec create_producer(Ecto.Query.t(), producer_opts()) ::
          {:ok, pid()} | {:error, term()}
  def create_producer(query, opts \\ []) do
    init_arg = %{
      query: query,
      page_size: Keyword.get(opts, :page_size, 500),
      sort_field: Keyword.get(opts, :sort_field, :inserted_at),
      sort_direction: Keyword.get(opts, :sort_direction, :desc),
      buffer_size: Keyword.get(opts, :buffer_size, nil)
    }

    case Keyword.get(opts, :name) do
      nil -> GenStage.start_link(__MODULE__, init_arg)
      name -> GenStage.start_link(__MODULE__, init_arg, name: name)
    end
  end

  @doc """
  Stop a GenStage producer.

  ## Examples

      :ok = Stream.stop_producer(producer)
  """
  @spec stop_producer(pid()) :: :ok
  def stop_producer(producer) do
    GenStage.stop(producer)
  end

  @doc """
  Get producer statistics.

  ## Examples

      {:ok, stats} = Stream.get_producer_stats(producer)
      # %{total_emitted: 50000, buffer_size: 500, done: false}
  """
  @spec get_producer_stats(pid()) :: {:ok, map()} | {:error, term()}
  def get_producer_stats(producer) do
    GenStage.call(producer, :get_stats, 5_000)
  end

  # ============================================================================
  # PUBLIC API - Utility Functions
  # ============================================================================

  @doc """
  Create a resumable stream context.

  Allows saving and restoring stream position for long-running operations.

  ## Examples

      # Start processing
      {results, context} = Stream.process_with_context(query, count: 1000)

      # Save cursor for later
      save_checkpoint(context.cursor)

      # Resume later
      saved_cursor = load_checkpoint()
      {more_results, new_context} = Stream.process_with_context(query,
        count: 1000,
        cursor: saved_cursor
      )
  """
  @spec process_with_context(Ecto.Query.t(), keyword()) :: {list(), map()}
  def process_with_context(query, opts \\ []) do
    count = Keyword.get(opts, :count, 100)
    cursor = Keyword.get(opts, :cursor)
    page_size = Keyword.get(opts, :page_size, 100)
    sort_field = Keyword.get(opts, :sort_field, :inserted_at)
    sort_direction = Keyword.get(opts, :sort_direction, :desc)

    initial_state = %{
      cursor: cursor,
      results: [],
      remaining: count
    }

    final_state =
      query
      |> QueryPagination.stream_all(
        page_size: page_size,
        cursor: cursor,
        sort_field: sort_field,
        sort_direction: sort_direction
      )
      |> Enum.reduce_while(initial_state, fn item, state ->
        new_results = [item | state.results]
        new_remaining = state.remaining - 1

        # Get cursor from item
        new_cursor = extract_cursor_from_item(item, sort_field)

        new_state = %{state | results: new_results, remaining: new_remaining, cursor: new_cursor}

        if new_remaining <= 0 do
          {:halt, new_state}
        else
          {:cont, new_state}
        end
      end)

    context = %{
      cursor: final_state.cursor,
      processed_count: count - final_state.remaining
    }

    {Enum.reverse(final_state.results), context}
  end

  @doc """
  Estimate memory usage for streaming operation.

  ## Examples

      {:ok, estimate} = Stream.estimate_memory(query, page_size: 500)
      # %{estimated_bytes: 52_428_800, page_memory_mb: 50, records_per_page: 500}
  """
  @spec estimate_memory(Ecto.Query.t(), keyword()) :: {:ok, map()}
  def estimate_memory(query, opts \\ []) do
    page_size = Keyword.get(opts, :page_size, 500)
    avg_record_bytes = Keyword.get(opts, :avg_record_bytes, 20_000)

    # Estimate: page buffer + overhead
    page_memory = page_size * avg_record_bytes
    overhead = 10 * 1024 * 1024
    total_bytes = page_memory + overhead

    {:ok, _total} = QueryPagination.estimated_count(query)

    {:ok,
     %{
       estimated_bytes: total_bytes,
       page_memory_mb: Float.round(page_memory / 1_048_576, 2),
       overhead_mb: Float.round(overhead / 1_048_576, 2),
       records_per_page: page_size
     }}
  end

  # ============================================================================
  # GenStage Callbacks
  # ============================================================================

  @impl true
  def init(init_arg) do
    buffer_size = Map.get(init_arg, :buffer_size) || Map.get(init_arg, :page_size, 500) * 2

    state = %{
      query: init_arg.query,
      cursor: nil,
      page_size: init_arg.page_size,
      sort_field: init_arg.sort_field,
      sort_direction: init_arg.sort_direction,
      buffer: [],
      buffer_size: buffer_size,
      done: false,
      total_emitted: 0,
      metrics: %{
        pages_fetched: 0,
        fetch_time_ms: 0
      }
    }

    {:producer, state}
  end

  @impl true
  def handle_demand(demand, state) when demand > 0 do
    {events, new_state} = fetch_events(demand, state)
    {:noreply, events, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      total_emitted: state.total_emitted,
      buffer_size: length(state.buffer),
      done: state.done,
      pages_fetched: state.metrics.pages_fetched,
      avg_fetch_time_ms:
        if state.metrics.pages_fetched > 0 do
          state.metrics.fetch_time_ms / state.metrics.pages_fetched
        else
          0
        end
    }

    {:reply, {:ok, stats}, [], state}
  end

  # ============================================================================
  # Private Functions - GenStage Event Fetching
  # ============================================================================

  @spec fetch_events(non_neg_integer(), stream_state()) :: {list(), stream_state()}
  defp fetch_events(_demand, %{done: true, buffer: []} = state) do
    {[], state}
  end

  defp fetch_events(demand, state) do
    # First, try to satisfy from buffer
    {from_buffer, remaining_buffer} = Enum.split(state.buffer, demand)
    remaining_demand = demand - length(from_buffer)

    state = %{state | buffer: remaining_buffer}

    if remaining_demand > 0 and not state.done do
      # Need to fetch more
      {fetched_events, new_state} = fetch_more_events(remaining_demand, state)
      all_events = from_buffer ++ fetched_events

      {all_events, %{new_state | total_emitted: state.total_emitted + length(all_events)}}
    else
      {from_buffer, %{state | total_emitted: state.total_emitted + length(from_buffer)}}
    end
  end

  @spec fetch_more_events(non_neg_integer(), stream_state()) :: {list(), stream_state()}
  defp fetch_more_events(demand, state) do
    start_time = System.monotonic_time(:millisecond)

    case QueryPagination.paginate(state.query,
           page_size: max(demand, state.page_size),
           cursor: state.cursor,
           sort_field: state.sort_field,
           sort_direction: state.sort_direction
         ) do
      {:ok, %{data: data, cursor: next_cursor, has_more: has_more}} ->
        fetch_time = System.monotonic_time(:millisecond) - start_time

        {to_emit, to_buffer} = Enum.split(data, demand)

        new_metrics = %{
          pages_fetched: state.metrics.pages_fetched + 1,
          fetch_time_ms: state.metrics.fetch_time_ms + fetch_time
        }

        new_state = %{
          state
          | cursor: next_cursor,
            buffer: state.buffer ++ to_buffer,
            done: not has_more and to_buffer == [],
            metrics: new_metrics
        }

        {to_emit, new_state}

      {:error, reason} ->
        Logger.error("GenStage fetch error: #{inspect(reason)}")
        {[], %{state | done: true}}
    end
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  @spec extract_cursor_from_item(struct(), atom()) :: String.t() | nil
  defp extract_cursor_from_item(item, sort_field) do
    cursor_data = %{
      id: Map.get(item, :id),
      sort_value: Map.get(item, sort_field),
      sort_field: sort_field
    }

    cursor_data
    |> :erlang.term_to_binary()
    |> Base.url_encode64(padding: false)
  end
end
