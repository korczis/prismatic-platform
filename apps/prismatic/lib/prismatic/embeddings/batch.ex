defmodule Prismatic.Embeddings.Batch do
  @moduledoc """
  GenStage-based batch processing pipeline for embedding generation with backpressure.

  Provides efficient parallel processing of large document volumes while respecting
  API rate limits and system resource constraints.

  ## Architecture

      Producer (Queue) → Consumer (Batch Generator) → Meilisearch Indexer
           ↓                      ↓                          ↓
      Documents           Embeddings Generated      Indexed & Searchable

  ## Features
  - Backpressure handling via GenStage
  - Configurable batch sizes
  - Parallel processing with concurrency control
  - Dead letter queue for failed items
  - Comprehensive metrics and monitoring
  - Graceful degradation

  ## Configuration

      config :prismatic, Prismatic.Embeddings,
        performance: %{
          batch_size: 100,
          max_concurrency: 4
        }

  ## Examples

      # Enqueue documents for processing
      Batch.enqueue([
        %{id: "doc-1", text: "Content 1"},
        %{id: "doc-2", text: "Content 2"}
      ])

      # Get pipeline statistics
      stats = Batch.stats()
  """

  use GenStage
  require Logger

  alias Prismatic.Embeddings.Client

  @default_batch_size 50
  @default_max_concurrency 4
  @default_buffer_size 1000

  # Client API

  @doc """
  Starts the batch processing pipeline.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enqueues documents for batch processing.

  Documents should have `:id` and `:text` fields at minimum.

  ## Examples

      Batch.enqueue([
        %{id: "1", text: "Document content", metadata: %{...}},
        %{id: "2", text: "Another document", metadata: %{...}}
      ])
  """
  @spec enqueue([map()]) :: :ok
  def enqueue(documents) when is_list(documents) do
    GenStage.cast(__MODULE__, {:enqueue, documents})
  end

  @doc """
  Returns current pipeline statistics.
  """
  @spec stats() :: map()
  def stats do
    GenStage.call(__MODULE__, :stats)
  end

  @doc """
  Returns dead letter queue entries (failed documents).
  """
  @spec dead_letters() :: [map()]
  def dead_letters do
    GenStage.call(__MODULE__, :dead_letters)
  end

  @doc """
  Retries failed documents from dead letter queue.
  """
  @spec retry_failed() :: :ok
  def retry_failed do
    GenStage.cast(__MODULE__, :retry_failed)
  end

  # GenStage Callbacks

  @impl true
  def init(opts) do
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    max_concurrency = Keyword.get(opts, :max_concurrency, @default_max_concurrency)
    buffer_size = Keyword.get(opts, :buffer_size, @default_buffer_size)

    state = %{
      queue: :queue.new(),
      buffer_size: buffer_size,
      batch_size: batch_size,
      max_concurrency: max_concurrency,
      pending: [],
      stats: %{
        enqueued: 0,
        processed: 0,
        failed: 0,
        retries: 0
      },
      dead_letters: [],
      demand: 0
    }

    Logger.info(
      "[Embeddings.Batch] Pipeline started with batch_size=#{batch_size}, max_concurrency=#{max_concurrency}"
    )

    {:producer, state}
  end

  @impl true
  def handle_cast({:enqueue, documents}, state) do
    # Add documents to queue
    new_queue =
      Enum.reduce(documents, state.queue, fn doc, queue ->
        :queue.in(doc, queue)
      end)

    new_stats = update_in(state.stats.enqueued, &(&1 + length(documents)))

    emit_telemetry(:enqueue, %{count: length(documents), queue_size: :queue.len(new_queue)})

    # Dispatch events if there's demand
    {events, new_state} = dispatch_events(%{state | queue: new_queue, stats: new_stats}, [])

    {:noreply, events, new_state}
  end

  @impl true
  def handle_cast(:retry_failed, state) do
    # Move dead letters back to queue
    new_queue =
      Enum.reduce(state.dead_letters, state.queue, fn doc, queue ->
        :queue.in(doc, queue)
      end)

    retry_count = length(state.dead_letters)
    new_stats = update_in(state.stats.retries, &(&1 + retry_count))

    Logger.info("[Embeddings.Batch] Retrying #{retry_count} failed documents")

    {events, new_state} =
      dispatch_events(%{state | queue: new_queue, dead_letters: [], stats: new_stats}, [])

    {:noreply, events, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        queue_size: :queue.len(state.queue),
        dead_letter_count: length(state.dead_letters),
        pending_count: length(state.pending)
      })

    {:reply, stats, [], state}
  end

  @impl true
  def handle_call(:dead_letters, _from, state) do
    {:reply, state.dead_letters, [], state}
  end

  @impl true
  @spec handle_demand(term(), term()) :: term()
  @impl true
  def handle_demand(incoming_demand, state) do
    # Update demand and dispatch events
    new_demand = state.demand + incoming_demand
    {events, new_state} = dispatch_events(%{state | demand: new_demand}, [])

    {:noreply, events, new_state}
  end

  @impl true
  def handle_info({:process_result, batch_id, results}, state) do
    # Process results from async task
    {successful, failed} = partition_results(results)

    # Update stats
    new_stats =
      state.stats
      |> update_in([:processed], &(&1 + length(successful)))
      |> update_in([:failed], &(&1 + length(failed)))

    # Add failed items to dead letter queue
    new_dead_letters = state.dead_letters ++ failed

    # Remove from pending
    new_pending = List.delete(state.pending, batch_id)

    emit_telemetry(:batch_complete, %{
      batch_id: batch_id,
      successful: length(successful),
      failed: length(failed),
      dead_letters: length(new_dead_letters)
    })

    if length(failed) > 0 do
      Logger.warning(
        "[Embeddings.Batch] Batch #{batch_id} completed with #{length(failed)} failures"
      )
    end

    {:noreply, [],
     %{state | stats: new_stats, dead_letters: new_dead_letters, pending: new_pending}}
  end

  # Private Functions

  defp dispatch_events(%{demand: 0} = state, events) do
    {Enum.reverse(events), state}
  end

  defp dispatch_events(state, events) do
    case :queue.out(state.queue) do
      {{:value, doc}, new_queue} ->
        # Emit document as event
        new_events = [doc | events]
        new_demand = state.demand - 1

        # Continue dispatching if there's more demand
        dispatch_events(%{state | queue: new_queue, demand: new_demand}, new_events)

      {:empty, _queue} ->
        # No more items in queue
        {Enum.reverse(events), state}
    end
  end

  defp partition_results(results) do
    Enum.split_with(results, fn
      {:ok, _doc} -> true
      {:error, _doc, _reason} -> false
    end)
  end

  # Telemetry

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :embeddings, :batch, event],
      measurements,
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end
end

defmodule Prismatic.Embeddings.Batch.Consumer do
  @moduledoc """
  Consumer stage that processes documents in batches and generates embeddings.
  """

  use GenStage
  require Logger

  alias Prismatic.Embeddings.Client

  @default_batch_size 50

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenStage.start_link(__MODULE__, opts)
  end

  @impl true
  def init(opts) do
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    producer = Keyword.get(opts, :producer, Prismatic.Embeddings.Batch)

    # Subscribe to producer
    {:consumer, %{batch_size: batch_size},
     subscribe_to: [{producer, max_demand: batch_size, min_demand: 1}]}
  end

  @impl true
  @spec handle_events(term(), term(), term()) :: term()
  @impl true
  def handle_events(documents, _from, state) do
    batch_id = generate_batch_id()

    Logger.debug(
      "[Embeddings.Batch.Consumer] Processing batch #{batch_id} with #{length(documents)} documents"
    )

    start_time = System.monotonic_time(:millisecond)

    # Process batch asynchronously
    Task.async(fn ->
      process_batch(batch_id, documents)
    end)

    duration = System.monotonic_time(:millisecond) - start_time

    emit_telemetry(:batch_started, %{
      batch_id: batch_id,
      document_count: length(documents),
      duration_ms: duration
    })

    {:noreply, [], state}
  end

  # Private Functions

  defp process_batch(batch_id, documents) do
    # Extract texts for embedding generation
    texts = Enum.map(documents, & &1.text)

    # Generate embeddings in batch
    case Client.embed_batch(texts) do
      {:ok, embeddings} ->
        # Combine documents with their embeddings
        results =
          documents
          |> Enum.zip(embeddings)
          |> Enum.map(fn {doc, embedding} ->
            {:ok, Map.put(doc, :embedding, embedding)}
          end)

        # Send results back to producer
        send(Prismatic.Embeddings.Batch, {:process_result, batch_id, results})

        results

      {:error, reason} ->
        Logger.error("[Embeddings.Batch.Consumer] Batch #{batch_id} failed: #{inspect(reason)}")

        # Mark all documents as failed
        results =
          Enum.map(documents, fn doc ->
            {:error, doc, reason}
          end)

        send(Prismatic.Embeddings.Batch, {:process_result, batch_id, results})

        results
    end
  end

  defp generate_batch_id do
    "batch-#{:erlang.system_time(:millisecond)}-#{:rand.uniform(10000)}"
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :embeddings, :batch, :consumer, event],
      measurements,
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end
end
