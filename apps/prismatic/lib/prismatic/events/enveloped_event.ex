defmodule Prismatic.Events.EnvelopedEvent do
  @moduledoc """
  Universal envelope for all platform events (v1).

  Provides standardized event structure with correlation tracking,
  metadata, and payload encapsulation for event-driven architecture.

  ## Structure

  - `event_type` - Atom identifying the event type (e.g., `:user_registered`, `:payment_completed`)
  - `payload` - Map containing event-specific data
  - `metadata` - Map containing system metadata (source, user_id, tenant_id, etc.)
  - `timestamp` - UTC datetime when the event was created
  - `correlation_id` - UUID for tracing related events across the system
  - `version` - Contract version (semantic versioning)

  ## Examples

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:user_registered, %{user_id: "123", email: "test@example.com"})
      iex> event.event_type
      :user_registered
      iex> event.payload.user_id
      "123"
      iex> event.version
      "1.0.0"
      iex> is_binary(event.correlation_id)
      true

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(
      ...>   :payment_completed,
      ...>   %{amount: 1000, currency: "USD"},
      ...>   %{tenant_id: "org-123", user_id: "user-456"}
      ...> )
      iex> event.metadata.tenant_id
      "org-123"
      iex> event.payload.amount
      1000

  ## Validation

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:test_event, %{data: "valid"})
      iex> EnvelopedEvent.valid?(event)
      true

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> invalid_event = %EnvelopedEvent{event_type: nil, payload: %{}}
      iex> EnvelopedEvent.valid?(invalid_event)
      false

  """

  @type event_type :: atom()
  @type payload :: map()
  @type metadata :: map()
  @type correlation_id :: String.t()
  @type version :: String.t()

  @type t :: %__MODULE__{
          event_type: event_type(),
          payload: payload(),
          metadata: metadata(),
          timestamp: DateTime.t(),
          correlation_id: correlation_id(),
          version: version()
        }

  @enforce_keys [:event_type, :payload, :timestamp, :correlation_id]
  defstruct [
    :event_type,
    :payload,
    :timestamp,
    :correlation_id,
    metadata: %{},
    version: "1.0.0"
  ]

  @doc """
  Creates a new EnvelopedEvent with the given type and payload.

  ## Parameters

  - `event_type` - Atom identifying the event type
  - `payload` - Map containing event-specific data
  - `metadata` - Optional map containing system metadata (default: %{})
  - `correlation_id` - Optional correlation ID (default: auto-generated UUID)

  ## Examples

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:user_login, %{user_id: "123"})
      iex> is_atom(event.event_type)
      true
      iex> is_map(event.payload)
      true

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:order_created, %{order_id: "ord-123"}, %{tenant_id: "org-456"})
      iex> event.metadata.tenant_id
      "org-456"

  """
  @spec new(event_type(), payload(), metadata(), correlation_id() | nil) :: t()
  def new(event_type, payload, metadata \\ %{}, correlation_id \\ nil)
      when is_atom(event_type) and is_map(payload) and is_map(metadata) do
    correlation_id = correlation_id || generate_correlation_id()

    event = %__MODULE__{
      event_type: event_type,
      payload: payload,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      correlation_id: correlation_id,
      version: "1.0.0"
    }

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic, :events, :enveloped_event, :created],
      %{count: 1},
      %{
        event_type: event_type,
        has_metadata: map_size(metadata) > 0,
        correlation_id: correlation_id
      }
    )

    event
  end

  @doc """
  Validates an EnvelopedEvent struct.

  Returns `true` if the event is valid, `false` otherwise.

  ## Validation Rules

  - `event_type` must be a non-nil atom
  - `payload` must be a map
  - `metadata` must be a map
  - `timestamp` must be a DateTime struct
  - `correlation_id` must be a non-empty string
  - `version` must be a non-empty string

  ## Examples

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:valid_event, %{data: "test"})
      iex> EnvelopedEvent.valid?(event)
      true

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> invalid = %EnvelopedEvent{event_type: nil, payload: %{}, timestamp: DateTime.utc_now() |> DateTime.truncate(:second), correlation_id: "test"}
      iex> EnvelopedEvent.valid?(invalid)
      false

  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{} = event) do
    is_atom(event.event_type) and
      not is_nil(event.event_type) and
      is_map(event.payload) and
      is_map(event.metadata) and
      is_struct(event.timestamp, DateTime) and
      is_binary(event.correlation_id) and
      String.length(event.correlation_id) > 0 and
      is_binary(event.version) and
      String.length(event.version) > 0
  end

  def valid?(_), do: false

  @doc """
  Adds metadata to an existing event.

  Returns a new event with the merged metadata.

  ## Examples

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:test_event, %{data: "test"})
      iex> event_with_meta = EnvelopedEvent.add_metadata(event, %{user_id: "123"})
      iex> event_with_meta.metadata.user_id
      "123"

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:test_event, %{}, %{tenant_id: "org-1"})
      iex> event_with_meta = EnvelopedEvent.add_metadata(event, %{user_id: "user-1"})
      iex> event_with_meta.metadata.tenant_id
      "org-1"
      iex> event_with_meta.metadata.user_id
      "user-1"

  """
  @spec add_metadata(t(), metadata()) :: t()
  def add_metadata(%__MODULE__{} = event, additional_metadata) when is_map(additional_metadata) do
    %{event | metadata: Map.merge(event.metadata, additional_metadata)}
  end

  @doc """
  Extracts metadata value by key.

  Returns `{:ok, value}` if key exists, `{:error, :not_found}` otherwise.

  ## Examples

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:test_event, %{}, %{user_id: "123"})
      iex> EnvelopedEvent.get_metadata(event, :user_id)
      {:ok, "123"}

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:test_event, %{})
      iex> EnvelopedEvent.get_metadata(event, :missing_key)
      {:error, :not_found}

  """
  @spec get_metadata(t(), atom()) :: {:ok, term()} | {:error, :not_found}
  def get_metadata(%__MODULE__{} = event, key) when is_atom(key) do
    case Map.fetch(event.metadata, key) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, :not_found}
    end
  end

  @doc """
  Converts an EnvelopedEvent to a map suitable for JSON encoding.

  ## Examples

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> event = EnvelopedEvent.new(:test_event, %{data: "test"})
      iex> map = EnvelopedEvent.to_map(event)
      iex> is_map(map)
      true
      iex> map.event_type
      :test_event
      iex> is_binary(map.timestamp)
      true

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = event) do
    %{
      event_type: event.event_type,
      payload: event.payload,
      metadata: event.metadata,
      timestamp: DateTime.to_iso8601(event.timestamp),
      correlation_id: event.correlation_id,
      version: event.version
    }
  end

  @doc """
  Creates an EnvelopedEvent from a map.

  Returns `{:ok, event}` if successful, `{:error, reason}` otherwise.

  ## Examples

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> map = %{
      ...>   event_type: :test_event,
      ...>   payload: %{data: "test"},
      ...>   metadata: %{user_id: "123"},
      ...>   timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      ...>   correlation_id: "corr-123",
      ...>   version: "1.0.0"
      ...> }
      iex> {:ok, event} = EnvelopedEvent.from_map(map)
      iex> event.event_type
      :test_event

      iex> alias Prismatic.Events.EnvelopedEvent
      iex> invalid_map = %{event_type: "not_an_atom"}
      iex> EnvelopedEvent.from_map(invalid_map)
      {:error, :invalid_event_type}

  """
  @spec from_map(map()) :: {:ok, t()} | {:error, atom()}
  def from_map(map) when is_map(map) do
    with {:ok, event_type} <- parse_event_type(map),
         {:ok, timestamp} <- parse_timestamp(map),
         {:ok, payload} <- parse_payload(map),
         {:ok, metadata} <- parse_metadata(map),
         {:ok, correlation_id} <- parse_correlation_id(map) do
      event = %__MODULE__{
        event_type: event_type,
        payload: payload,
        metadata: metadata,
        timestamp: timestamp,
        correlation_id: correlation_id,
        version: Map.get(map, :version, "1.0.0")
      }

      {:ok, event}
    end
  end

  def from_map(_), do: {:error, :invalid_input}

  # Private Functions

  defp generate_correlation_id do
    Ecto.UUID.generate()
  end

  defp parse_event_type(%{event_type: event_type})
       when is_atom(event_type) and not is_nil(event_type) do
    {:ok, event_type}
  end

  defp parse_event_type(%{"event_type" => event_type}) when is_binary(event_type) do
    {:ok, String.to_existing_atom(event_type)}
  rescue
    ArgumentError -> {:error, :invalid_event_type}
  end

  defp parse_event_type(_), do: {:error, :invalid_event_type}

  defp parse_timestamp(%{timestamp: %DateTime{} = timestamp}), do: {:ok, timestamp}

  defp parse_timestamp(%{timestamp: timestamp}) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, datetime, _offset} -> {:ok, datetime}
      {:error, _} -> {:error, :invalid_timestamp}
    end
  end

  defp parse_timestamp(%{"timestamp" => timestamp}) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, datetime, _offset} -> {:ok, datetime}
      {:error, _} -> {:error, :invalid_timestamp}
    end
  end

  defp parse_timestamp(_), do: {:error, :invalid_timestamp}

  defp parse_payload(%{payload: payload}) when is_map(payload), do: {:ok, payload}
  defp parse_payload(%{"payload" => payload}) when is_map(payload), do: {:ok, payload}
  defp parse_payload(_), do: {:error, :invalid_payload}

  defp parse_metadata(%{metadata: metadata}) when is_map(metadata), do: {:ok, metadata}
  defp parse_metadata(%{"metadata" => metadata}) when is_map(metadata), do: {:ok, metadata}
  defp parse_metadata(_), do: {:ok, %{}}

  defp parse_correlation_id(%{correlation_id: id}) when is_binary(id) and byte_size(id) > 0 do
    {:ok, id}
  end

  defp parse_correlation_id(%{"correlation_id" => id}) when is_binary(id) and byte_size(id) > 0 do
    {:ok, id}
  end

  defp parse_correlation_id(_), do: {:error, :invalid_correlation_id}
end
