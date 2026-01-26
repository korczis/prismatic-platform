defmodule PrismaticMycelialNx.Pipeline.Event do
  @moduledoc """
  Event structure for the mycelial processing pipeline.

  Events are the fundamental unit of processing in the pipeline,
  carrying data through producer-consumer stages with full
  traceability and metadata.

  ## Event Structure

  ```
  %Event{
    id: "evt-abc123",
    type: :osint_result,
    data: %{findings: [...], confidence: 0.85},
    metadata: %{
      source: "osint-agent",
      correlation_id: "inv-001",
      priority: :high
    },
    timestamp: ~U[2025-01-26 10:30:00Z],
    trace_id: "trace-xyz"
  }
  ```

  ## Event Types

  - `:graph_node` - Event from DAG node processing
  - `:osint_result` - OSINT data collection result
  - `:analysis_result` - Analysis/reasoning result
  - `:signal` - Mycelial network signal
  - `:batch` - Batched events for efficiency
  - `:error` - Error event for DLQ
  - `:custom` - User-defined event type

  ## Usage

      # Create event
      event = Event.new(
        type: :osint_result,
        data: %{findings: findings},
        metadata: %{source: "agent-1"}
      )

      # Update event
      updated = Event.update_data(event, fn data ->
        Map.put(data, :processed, true)
      end)

      # Add metadata
      event = Event.add_metadata(event, :processed_at, DateTime.utc_now())

  ## Protocols

  This module implements:
  - `PrismaticMycelialNx.Core.Protocols.Cacheable`
  - `PrismaticMycelialNx.Core.Protocols.Graphable`
  - `PrismaticMycelialNx.Core.Protocols.Hashable`
  """

  alias PrismaticMycelialNx.Cache.Hasher

  @type event_type ::
          :graph_node
          | :osint_result
          | :analysis_result
          | :signal
          | :batch
          | :error
          | :custom

  @type priority :: :low | :normal | :high | :critical

  @type t :: %__MODULE__{
          id: String.t(),
          type: event_type(),
          data: term(),
          metadata: map(),
          timestamp: DateTime.t(),
          trace_id: String.t() | nil,
          correlation_id: String.t() | nil,
          priority: priority(),
          version: non_neg_integer()
        }

  @enforce_keys [:id, :type, :data]
  defstruct [
    :id,
    :type,
    :data,
    :trace_id,
    :correlation_id,
    metadata: %{},
    timestamp: nil,
    priority: :normal,
    version: 1
  ]

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Creates a new event with the given attributes.

  ## Parameters

  - `attrs` - Keyword list or map of attributes:
    - `:type` - Event type (required)
    - `:data` - Event payload (required)
    - `:id` - Event ID (auto-generated if not provided)
    - `:metadata` - Event metadata (default: %{})
    - `:priority` - Event priority (default: :normal)
    - `:trace_id` - Distributed tracing ID
    - `:correlation_id` - Request correlation ID

  ## Returns

  `%Event{}` struct

  ## Examples

      event = Event.new(
        type: :osint_result,
        data: %{findings: []},
        metadata: %{source: "agent-1"}
      )

      event = Event.new(%{
        type: :signal,
        data: %{strength: 0.8},
        priority: :high
      })
  """
  @spec new(keyword() | map()) :: t()
  def new(attrs) when is_list(attrs) do
    new(Map.new(attrs))
  end

  def new(attrs) when is_map(attrs) do
    id = Map.get(attrs, :id) || generate_id()
    type = Map.fetch!(attrs, :type)
    data = Map.fetch!(attrs, :data)

    %__MODULE__{
      id: id,
      type: type,
      data: data,
      metadata: Map.get(attrs, :metadata, %{}),
      timestamp: Map.get(attrs, :timestamp) || DateTime.utc_now() |> DateTime.truncate(:second),
      trace_id: Map.get(attrs, :trace_id),
      correlation_id: Map.get(attrs, :correlation_id),
      priority: Map.get(attrs, :priority, :normal),
      version: Map.get(attrs, :version, 1)
    }
  end

  # ============================================================================
  # Transformations
  # ============================================================================

  @doc """
  Updates the event data using the given function.

  ## Parameters

  - `event` - Event to update
  - `fun` - Transformation function (data -> data)

  ## Returns

  Updated event with incremented version.

  ## Examples

      updated = Event.update_data(event, fn data ->
        Map.put(data, :processed, true)
      end)
  """
  @spec update_data(t(), (term() -> term())) :: t()
  def update_data(%__MODULE__{} = event, fun) when is_function(fun, 1) do
    %{event | data: fun.(event.data), version: event.version + 1}
  end

  @doc """
  Adds or updates a metadata key.

  ## Examples

      event = Event.add_metadata(event, :processed_by, "stage-1")
  """
  @spec add_metadata(t(), atom(), term()) :: t()
  def add_metadata(%__MODULE__{} = event, key, value) when is_atom(key) do
    %{event | metadata: Map.put(event.metadata, key, value)}
  end

  @doc """
  Merges multiple metadata entries.

  ## Examples

      event = Event.merge_metadata(event, %{stage: "L2", processor: "enhanced"})
  """
  @spec merge_metadata(t(), map()) :: t()
  def merge_metadata(%__MODULE__{} = event, metadata) when is_map(metadata) do
    %{event | metadata: Map.merge(event.metadata, metadata)}
  end

  @doc """
  Sets the trace ID for distributed tracing.

  ## Examples

      event = Event.set_trace_id(event, "trace-abc123")
  """
  @spec set_trace_id(t(), String.t()) :: t()
  def set_trace_id(%__MODULE__{} = event, trace_id) when is_binary(trace_id) do
    %{event | trace_id: trace_id}
  end

  @doc """
  Sets the correlation ID for request tracking.

  ## Examples

      event = Event.set_correlation_id(event, "req-xyz789")
  """
  @spec set_correlation_id(t(), String.t()) :: t()
  def set_correlation_id(%__MODULE__{} = event, correlation_id) when is_binary(correlation_id) do
    %{event | correlation_id: correlation_id}
  end

  @doc """
  Changes the event priority.

  ## Examples

      event = Event.set_priority(event, :critical)
  """
  @spec set_priority(t(), priority()) :: t()
  def set_priority(%__MODULE__{} = event, priority)
      when priority in [:low, :normal, :high, :critical] do
    %{event | priority: priority}
  end

  # ============================================================================
  # Queries
  # ============================================================================

  @doc """
  Returns the event age in milliseconds.

  ## Examples

      age_ms = Event.age_ms(event)
  """
  @spec age_ms(t()) :: non_neg_integer()
  def age_ms(%__MODULE__{timestamp: timestamp}) do
    DateTime.diff(DateTime.utc_now(), timestamp, :millisecond)
  end

  @doc """
  Checks if event is of a specific type.

  ## Examples

      true = Event.type?(event, :osint_result)
  """
  @spec type?(t(), event_type()) :: boolean()
  def type?(%__MODULE__{type: type}, expected_type), do: type == expected_type

  @doc """
  Checks if event has a specific metadata key.

  ## Examples

      true = Event.has_metadata?(event, :source)
  """
  @spec has_metadata?(t(), atom()) :: boolean()
  def has_metadata?(%__MODULE__{metadata: metadata}, key), do: Map.has_key?(metadata, key)

  @doc """
  Gets a metadata value with optional default.

  ## Examples

      source = Event.get_metadata(event, :source, "unknown")
  """
  @spec get_metadata(t(), atom(), term()) :: term()
  def get_metadata(%__MODULE__{metadata: metadata}, key, default \\ nil) do
    Map.get(metadata, key, default)
  end

  @doc """
  Checks if event is high priority (high or critical).

  ## Examples

      true = Event.high_priority?(event)
  """
  @spec high_priority?(t()) :: boolean()
  def high_priority?(%__MODULE__{priority: priority}), do: priority in [:high, :critical]

  # ============================================================================
  # Hashing
  # ============================================================================

  @doc """
  Computes a content-based hash for the event.

  The hash is based on type, data, and stable metadata,
  making it suitable for caching and deduplication.

  ## Examples

      hash = Event.content_hash(event)
  """
  @spec content_hash(t()) :: binary()
  def content_hash(%__MODULE__{type: type, data: data}) do
    Hasher.hash({type, data})
  end

  @doc """
  Computes a short hash for display purposes.

  ## Examples

      "a1b2c3d4" = Event.short_hash(event)
  """
  @spec short_hash(t()) :: String.t()
  def short_hash(%__MODULE__{} = event) do
    event
    |> content_hash()
    |> Base.encode16(case: :lower)
    |> String.slice(0, 8)
  end

  # ============================================================================
  # Serialization
  # ============================================================================

  @doc """
  Converts event to a map suitable for JSON encoding.

  ## Examples

      map = Event.to_map(event)
      json = Jason.encode!(map)
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = event) do
    %{
      id: event.id,
      type: event.type,
      data: event.data,
      metadata: event.metadata,
      timestamp: DateTime.to_iso8601(event.timestamp),
      trace_id: event.trace_id,
      correlation_id: event.correlation_id,
      priority: event.priority,
      version: event.version
    }
  end

  @doc """
  Creates an event from a map.

  ## Examples

      {:ok, event} = Event.from_map(map)
  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  def from_map(map) when is_map(map) do
    try do
      timestamp =
        case Map.get(map, "timestamp") || Map.get(map, :timestamp) do
          nil -> DateTime.utc_now() |> DateTime.truncate(:second)
          ts when is_binary(ts) -> DateTime.from_iso8601(ts) |> elem(1)
          %DateTime{} = dt -> dt
        end

      event = %__MODULE__{
        id: Map.get(map, "id") || Map.get(map, :id) || generate_id(),
        type: parse_type(Map.get(map, "type") || Map.get(map, :type)),
        data: Map.get(map, "data") || Map.get(map, :data),
        metadata: Map.get(map, "metadata") || Map.get(map, :metadata, %{}),
        timestamp: timestamp,
        trace_id: Map.get(map, "trace_id") || Map.get(map, :trace_id),
        correlation_id: Map.get(map, "correlation_id") || Map.get(map, :correlation_id),
        priority: parse_priority(Map.get(map, "priority") || Map.get(map, :priority)),
        version: Map.get(map, "version") || Map.get(map, :version, 1)
      }

      {:ok, event}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  # ============================================================================
  # Batching
  # ============================================================================

  @doc """
  Creates a batch event containing multiple events.

  ## Examples

      batch = Event.batch([event1, event2, event3])
  """
  @spec batch([t()]) :: t()
  def batch(events) when is_list(events) do
    new(
      type: :batch,
      data: %{
        events: events,
        count: length(events)
      },
      metadata: %{
        batched_at: DateTime.utc_now() |> DateTime.truncate(:second),
        event_types: events |> Enum.map(& &1.type) |> Enum.uniq()
      },
      priority: events |> Enum.map(& &1.priority) |> highest_priority()
    )
  end

  @doc """
  Unbatches a batch event into individual events.

  ## Examples

      events = Event.unbatch(batch_event)
  """
  @spec unbatch(t()) :: [t()]
  def unbatch(%__MODULE__{type: :batch, data: %{events: events}}), do: events
  def unbatch(%__MODULE__{} = event), do: [event]

  # ============================================================================
  # Error Handling
  # ============================================================================

  @doc """
  Creates an error event wrapping a failed event.

  ## Examples

      error_event = Event.error(original, :processing_failed, "Timeout exceeded")
  """
  @spec error(t(), atom(), String.t()) :: t()
  def error(%__MODULE__{} = original, error_type, message) do
    new(
      type: :error,
      data: %{
        original_event: original,
        error_type: error_type,
        error_message: message,
        failed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      metadata: Map.merge(original.metadata, %{
        original_type: original.type,
        original_id: original.id
      }),
      trace_id: original.trace_id,
      correlation_id: original.correlation_id,
      priority: original.priority
    )
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp generate_id do
    "evt-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp parse_type(type) when is_atom(type), do: type
  defp parse_type(type) when is_binary(type), do: String.to_existing_atom(type)
  defp parse_type(_), do: :custom

  defp parse_priority(nil), do: :normal
  defp parse_priority(p) when is_atom(p), do: p
  defp parse_priority(p) when is_binary(p), do: String.to_existing_atom(p)
  defp parse_priority(_), do: :normal

  defp highest_priority(priorities) do
    priority_order = [:low, :normal, :high, :critical]

    priorities
    |> Enum.max_by(&Enum.find_index(priority_order, fn p -> p == &1 end), fn -> :normal end)
  end
end

# ============================================================================
# Protocol Implementations
# ============================================================================

defimpl Inspect, for: PrismaticMycelialNx.Pipeline.Event do
  def inspect(event, _opts) do
    "#Event<#{event.id} type=#{event.type} priority=#{event.priority}>"
  end
end

if Code.ensure_loaded?(Jason.Encoder) do
  defimpl Jason.Encoder, for: PrismaticMycelialNx.Pipeline.Event do
    def encode(event, opts) do
      event
      |> PrismaticMycelialNx.Pipeline.Event.to_map()
      |> Jason.Encode.map(opts)
    end
  end
end
