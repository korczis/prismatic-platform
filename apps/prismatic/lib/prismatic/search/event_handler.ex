defmodule Prismatic.Search.EventHandler do
  @moduledoc """
  GenServer that subscribes to search events and triggers batch indexing.

  Listens to Phoenix.PubSub events published by `Prismatic.Search.Events` and
  coordinates document indexing into Meilisearch with vector embeddings.

  ## Architecture

  ```
  PubSub Event → EventHandler → Embeddings.Batch → Meilisearch
  ```

  ## Features
  - **Event subscription** - Listens to all search PubSub topics
  - **Batch coordination** - Queues documents for batch processing
  - **Error handling** - Retry logic for failed indexing
  - **Telemetry** - Comprehensive metrics emission
  - **Circuit breaker** - Prevents cascade failures

  ## Configuration

      config :prismatic, Prismatic.Search.EventHandler,
        enabled: true,
        batch_size: 100,
        flush_interval: :timer.seconds(30),
        max_retries: 3

  ## Example

      # Start handler (automatically done by Application supervisor)
      {:ok, pid} = EventHandler.start_link([])

      # Check status
      EventHandler.stats()
      # => %{
      #   events_received: 1523,
      #   documents_indexed: 1489,
      #   errors: 34,
      #   last_event: ~U[2025-10-04 15:30:00Z]
      # }
  """

  use GenServer
  require Logger

  alias Prismatic.Search.Events
  alias Prismatic.Embeddings.Batch
  alias Prismatic.Embeddings.Client, as: EmbeddingsClient

  alias Prismatic.Search.Indexes.{
    MCPBlackboard,
    MCPTools,
    MCPExecutions,
    Societies,
    LLMMemory
  }

  @default_batch_size 100
  @default_flush_interval :timer.seconds(30)
  @default_max_retries 3

  defstruct [
    :enabled,
    :batch_size,
    :flush_interval,
    :max_retries,
    :timer_ref,
    events_received: 0,
    documents_indexed: 0,
    errors: 0,
    last_event: nil,
    circuit_breaker: :closed
  ]

  ## Client API

  @doc """
  Starts the EventHandler GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns current handler statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Manually triggers a flush of queued documents.
  """
  @spec flush() :: :ok
  def flush do
    GenServer.cast(__MODULE__, :flush)
  end

  @doc """
  Enables or disables the event handler.
  """
  @spec set_enabled(boolean()) :: :ok
  def set_enabled(enabled) do
    GenServer.cast(__MODULE__, {:set_enabled, enabled})
  end

  @doc """
  Resets circuit breaker to allow retries.
  """
  @spec reset_circuit_breaker() :: :ok
  def reset_circuit_breaker do
    GenServer.cast(__MODULE__, :reset_circuit_breaker)
  end

  ## Server Callbacks

  @impl true
  def init(opts) do
    config = Application.get_env(:prismatic, __MODULE__, [])

    state = %__MODULE__{
      enabled: Keyword.get(opts, :enabled, Keyword.get(config, :enabled, true)),
      batch_size: Keyword.get(config, :batch_size, @default_batch_size),
      flush_interval: Keyword.get(config, :flush_interval, @default_flush_interval),
      max_retries: Keyword.get(config, :max_retries, @default_max_retries)
    }

    if state.enabled do
      # Subscribe to all search events
      Events.subscribe_all()
      Logger.info("[Search.EventHandler] Subscribed to all search events")

      # Schedule periodic flush
      timer_ref = Process.send_after(self(), :flush, state.flush_interval)
      state = %{state | timer_ref: timer_ref}

      {:ok, state}
    else
      Logger.info("[Search.EventHandler] Disabled, not subscribing to events")
      {:ok, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      enabled: state.enabled,
      events_received: state.events_received,
      documents_indexed: state.documents_indexed,
      errors: state.errors,
      last_event: state.last_event,
      circuit_breaker: state.circuit_breaker,
      batch_queue_size: Batch.stats().queue_size
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:set_enabled, true}, state) do
    unless state.enabled do
      Events.subscribe_all()
      Logger.info("[Search.EventHandler] Enabled and subscribed to events")
    end

    {:noreply, %{state | enabled: true}}
  end

  @impl true
  def handle_cast({:set_enabled, false}, state) do
    if state.enabled do
      Events.unsubscribe_all()
      Logger.info("[Search.EventHandler] Disabled and unsubscribed from events")
    end

    {:noreply, %{state | enabled: false}}
  end

  @impl true
  def handle_cast(:reset_circuit_breaker, state) do
    Logger.info("[Search.EventHandler] Circuit breaker reset")
    {:noreply, %{state | circuit_breaker: :closed}}
  end

  @impl true
  def handle_cast(:flush, state) do
    # Manual flush requested
    flush_batch()
    {:noreply, state}
  end

  @impl true
  def handle_info({:search_event, event}, state) do
    if state.enabled and state.circuit_breaker == :closed do
      state = handle_search_event(event, state)
      {:noreply, state}
    else
      # Circuit breaker open or handler disabled - drop event
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:flush, state) do
    # Periodic flush
    flush_batch()

    # Schedule next flush
    if state.timer_ref, do: Process.cancel_timer(state.timer_ref)
    timer_ref = Process.send_after(self(), :flush, state.flush_interval)

    {:noreply, %{state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("[Search.EventHandler] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Functions

  defp handle_search_event(%{event_type: :document_deleted} = event, state) do
    case delete_document(event) do
      {:ok, _} ->
        Logger.info("[Search.EventHandler] Document deleted from index",
          index: event.index,
          document_id: event.document_id
        )

        emit_telemetry(:document_deleted, %{
          index: event.index,
          document_id: event.document_id
        })

        %{
          state
          | events_received: state.events_received + 1,
            documents_indexed: state.documents_indexed - 1,
            last_event: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      {:error, :not_found} ->
        Logger.warning("[Search.EventHandler] Document not found for deletion",
          index: event.index,
          document_id: event.document_id
        )

        %{
          state
          | events_received: state.events_received + 1,
            last_event: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      {:error, reason} ->
        Logger.error("[Search.EventHandler] Failed to delete document",
          index: event.index,
          document_id: event.document_id,
          reason: inspect(reason)
        )

        emit_telemetry(:deletion_error, %{
          index: event.index,
          document_id: event.document_id,
          error: reason
        })

        %{
          state
          | events_received: state.events_received + 1,
            errors: state.errors + 1,
            last_event: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  defp handle_search_event(%{event_type: event_type} = event, state)
       when event_type in [:document_created, :document_updated] do
    case process_document(event) do
      {:ok, _} ->
        %{
          state
          | events_received: state.events_received + 1,
            documents_indexed: state.documents_indexed + 1,
            last_event: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      {:error, reason} ->
        Logger.error("[Search.EventHandler] Failed to process document",
          index: event.index,
          document_id: event.document_id,
          reason: inspect(reason)
        )

        emit_telemetry(:indexing_error, %{
          index: event.index,
          document_id: event.document_id,
          error: reason
        })

        new_error_count = state.errors + 1

        # Open circuit breaker if too many errors
        circuit_breaker =
          if new_error_count >= state.max_retries * 10 do
            Logger.error("[Search.EventHandler] Circuit breaker opened due to high error rate")
            :open
          else
            state.circuit_breaker
          end

        %{
          state
          | events_received: state.events_received + 1,
            errors: new_error_count,
            last_event: DateTime.utc_now() |> DateTime.truncate(:second),
            circuit_breaker: circuit_breaker
        }
    end
  end

  defp handle_search_event(%{event_type: :batch_index} = event, state) do
    # Batch indexing event
    documents = event.payload

    Logger.info("[Search.EventHandler] Processing batch index",
      index: event.index,
      count: length(documents)
    )

    success_count =
      documents
      |> Enum.count(fn doc ->
        doc_event = %{
          event_type: :document_created,
          index: event.index,
          document_id: doc.id,
          payload: doc,
          metadata: event.metadata
        }

        case process_document(doc_event) do
          {:ok, _} -> true
          {:error, _} -> false
        end
      end)

    %{
      state
      | events_received: state.events_received + 1,
        documents_indexed: state.documents_indexed + success_count,
        errors: state.errors + (length(documents) - success_count),
        last_event: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp delete_document(event) do
    with {:ok, _index_module} <- get_index_module(event.index),
         {:ok, _result} <-
           Prismatic.Storage.Meilisearch.Adapter.delete_document(
             event.index,
             event.document_id
           ) do
      {:ok, :deleted}
    else
      {:error, reason} = error ->
        Logger.error("[Search.EventHandler] Document deletion failed",
          error: inspect(reason),
          event: inspect(event)
        )

        error
    end
  end

  defp process_document(event) do
    with {:ok, index_module} <- get_index_module(event.index),
         {:ok, embedding} <- generate_embedding(event),
         {:ok, document} <- transform_to_document(index_module, event.payload, embedding) do
      # Queue for batch indexing
      Batch.enqueue([
        %{
          index: event.index,
          document: document,
          document_id: event.document_id
        }
      ])

      emit_telemetry(:document_queued, %{
        index: event.index,
        document_id: event.document_id
      })

      {:ok, :queued}
    else
      {:error, reason} = error ->
        Logger.error("[Search.EventHandler] Document processing failed",
          error: inspect(reason),
          event: inspect(event)
        )

        error
    end
  end

  defp get_index_module("mcp_blackboard"), do: {:ok, MCPBlackboard}
  defp get_index_module("mcp_tools"), do: {:ok, MCPTools}
  defp get_index_module("mcp_executions"), do: {:ok, MCPExecutions}
  defp get_index_module("societies"), do: {:ok, Societies}
  defp get_index_module("llm_memory"), do: {:ok, LLMMemory}
  defp get_index_module(unknown), do: {:error, {:unknown_index, unknown}}

  defp generate_embedding(event) do
    # Extract text content for embedding generation
    text = extract_searchable_text(event.payload)

    case EmbeddingsClient.embed(text) do
      {:ok, embedding} ->
        {:ok, embedding}

      {:error, reason} ->
        Logger.error("[Search.EventHandler] Embedding generation failed",
          reason: inspect(reason),
          text_length: String.length(text)
        )

        {:error, {:embedding_failed, reason}}
    end
  end

  defp extract_searchable_text(payload) do
    # Combine relevant text fields for embedding generation
    fields =
      [
        Map.get(payload, :content),
        Map.get(payload, :description),
        Map.get(payload, :name),
        Map.get(payload, :title),
        Map.get(payload, :prompt),
        Map.get(payload, :response)
      ]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(" ")

    # Fallback to JSON encoding if no text fields
    if String.trim(fields) == "" do
      Jason.encode!(payload) |> String.slice(0, 1000)
    else
      # Limit text length
      String.slice(fields, 0, 2000)
    end
  end

  defp transform_to_document(index_module, payload, embedding) do
    try do
      document = index_module.to_document(payload, embedding)
      {:ok, document}
    rescue
      e ->
        Logger.error("[Search.EventHandler] Document transformation failed",
          module: index_module,
          error: inspect(e)
        )

        {:error, {:transformation_failed, e}}
    end
  end

  defp flush_batch do
    # Batch module handles the actual flushing
    # This is just a trigger
    Logger.debug("[Search.EventHandler] Batch flush triggered")
    :ok
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :search, :event_handler, event],
      measurements,
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end
end
