defmodule Prismatic.IR.Packet do
  @moduledoc """
  Internal Routing Packet (IRPacket) v1 contract.

  Provides standardized packet structure for internal system routing,
  message passing, and request coordination across platform components.

  ## Structure

  - `id` - Unique packet identifier (UUID)
  - `source` - Source module/component sending the packet
  - `destination` - Target module/component (or :broadcast for pubsub)
  - `operation` - Operation to perform (e.g., :execute, :query, :notify)
  - `payload` - Operation-specific data
  - `metadata` - Routing metadata (priority, ttl, correlation_id, etc.)
  - `timestamp` - UTC datetime when packet was created
  - `version` - Contract version (semantic versioning)

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:llm_orchestrator, :openai_client, :chat, %{prompt: "Hello"})
      iex> packet.source
      :llm_orchestrator
      iex> packet.destination
      :openai_client
      iex> packet.operation
      :chat
      iex> is_binary(packet.id)
      true

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:event_producer, :broadcast, :notify, %{event: :system_ready})
      iex> packet.destination
      :broadcast

  ## Routing Metadata

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:source, :target, :execute, %{}, %{
      ...>   priority: :high,
      ...>   ttl: 5000,
      ...>   correlation_id: "request-123"
      ...> })
      iex> packet.metadata.priority
      :high
      iex> packet.metadata.ttl
      5000

  ## Priority Levels

  - `:critical` - System-critical operations (health checks, circuit breakers)
  - `:high` - High-priority operations (user requests, real-time events)
  - `:normal` - Normal priority operations (default)
  - `:low` - Background operations (cleanup, analytics, logging)
  """

  @type packet_id :: String.t()
  @type component :: atom()
  @type operation :: atom()
  @type payload :: map()
  @type priority :: :critical | :high | :normal | :low
  @type routing_metadata :: %{
          optional(:priority) => priority(),
          optional(:ttl) => non_neg_integer(),
          optional(:correlation_id) => String.t(),
          optional(:reply_to) => component(),
          optional(:timeout) => non_neg_integer(),
          optional(:retry_count) => non_neg_integer(),
          optional(:max_retries) => non_neg_integer()
        }

  @type t :: %__MODULE__{
          id: packet_id(),
          source: component(),
          destination: component() | :broadcast,
          operation: operation(),
          payload: payload(),
          metadata: routing_metadata(),
          timestamp: DateTime.t(),
          version: String.t()
        }

  @enforce_keys [:id, :source, :destination, :operation, :payload, :timestamp]
  defstruct [
    :id,
    :source,
    :destination,
    :operation,
    :payload,
    :timestamp,
    metadata: %{},
    version: "1.0.0"
  ]

  @doc """
  Creates a new IRPacket with the given routing information.

  ## Parameters

  - `source` - Source component sending the packet
  - `destination` - Target component (or `:broadcast` for pubsub)
  - `operation` - Operation to perform
  - `payload` - Operation-specific data
  - `metadata` - Optional routing metadata (default: %{})

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:orchestrator, :worker, :execute, %{task: "process_data"})
      iex> packet.source
      :orchestrator
      iex> packet.destination
      :worker
      iex> packet.operation
      :execute

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:system, :broadcast, :notify, %{event: :shutdown})
      iex> packet.destination
      :broadcast

  """
  @spec new(component(), component() | :broadcast, operation(), payload(), routing_metadata()) ::
          t()
  def new(source, destination, operation, payload, metadata \\ %{})
      when is_atom(source) and (is_atom(destination) or destination == :broadcast) and
             is_atom(operation) and is_map(payload) and is_map(metadata) do
    packet = %__MODULE__{
      id: Ecto.UUID.generate(),
      source: source,
      destination: destination,
      operation: operation,
      payload: payload,
      metadata: Map.put_new(metadata, :priority, :normal),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      version: "1.0.0"
    }

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic, :ir, :packet, :created],
      %{count: 1},
      %{
        source: source,
        destination: destination,
        operation: operation,
        priority: packet.metadata.priority
      }
    )

    packet
  end

  @doc """
  Creates a broadcast packet for publishing to all subscribers.

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.broadcast(:event_producer, :system_event, %{type: :startup})
      iex> packet.destination
      :broadcast
      iex> packet.operation
      :system_event

  """
  @spec broadcast(component(), operation(), payload(), routing_metadata()) :: t()
  def broadcast(source, operation, payload, metadata \\ %{}) do
    new(source, :broadcast, operation, payload, metadata)
  end

  @doc """
  Creates a reply packet from an existing packet.

  Automatically sets destination to the original source and includes correlation_id.

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> request = Packet.new(:client, :server, :query, %{query: "status"})
      iex> response = Packet.reply(request, :server, :response, %{status: "ok"})
      iex> response.destination
      :client
      iex> response.metadata.correlation_id == request.id
      true

  """
  @spec reply(t(), component(), operation(), payload(), routing_metadata()) :: t()
  def reply(%__MODULE__{} = original_packet, source, operation, payload, metadata \\ %{}) do
    reply_metadata =
      metadata
      |> Map.put(:correlation_id, original_packet.id)
      |> Map.put_new(:reply_to, original_packet.source)

    new(source, original_packet.source, operation, payload, reply_metadata)
  end

  @doc """
  Validates an IRPacket struct.

  Returns `true` if the packet is valid, `false` otherwise.

  ## Validation Rules

  - `id` must be a non-empty string
  - `source` must be a non-nil atom
  - `destination` must be a non-nil atom or `:broadcast`
  - `operation` must be a non-nil atom
  - `payload` must be a map
  - `metadata` must be a map
  - `timestamp` must be a DateTime struct
  - `version` must be a non-empty string

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:source, :target, :execute, %{})
      iex> Packet.valid?(packet)
      true

      iex> alias Prismatic.IR.Packet
      iex> invalid = %Packet{id: "", source: nil, destination: nil, operation: nil, payload: %{}, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
      iex> Packet.valid?(invalid)
      false

  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{} = packet) do
    is_binary(packet.id) and
      String.length(packet.id) > 0 and
      is_atom(packet.source) and
      not is_nil(packet.source) and
      (is_atom(packet.destination) or packet.destination == :broadcast) and
      not is_nil(packet.destination) and
      is_atom(packet.operation) and
      not is_nil(packet.operation) and
      is_map(packet.payload) and
      is_map(packet.metadata) and
      is_struct(packet.timestamp, DateTime) and
      is_binary(packet.version) and
      String.length(packet.version) > 0
  end

  def valid?(_), do: false

  @doc """
  Sets routing priority for a packet.

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:source, :target, :execute, %{})
      iex> packet = Packet.set_priority(packet, :high)
      iex> packet.metadata.priority
      :high

  """
  @spec set_priority(t(), priority()) :: t()
  def set_priority(%__MODULE__{} = packet, priority)
      when priority in [:critical, :high, :normal, :low] do
    %{packet | metadata: Map.put(packet.metadata, :priority, priority)}
  end

  @doc """
  Sets time-to-live (TTL) for a packet in milliseconds.

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:source, :target, :execute, %{})
      iex> packet = Packet.set_ttl(packet, 5000)
      iex> packet.metadata.ttl
      5000

  """
  @spec set_ttl(t(), non_neg_integer()) :: t()
  def set_ttl(%__MODULE__{} = packet, ttl_ms) when is_integer(ttl_ms) and ttl_ms > 0 do
    %{packet | metadata: Map.put(packet.metadata, :ttl, ttl_ms)}
  end

  @doc """
  Sets correlation ID for tracking related packets.

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:source, :target, :execute, %{})
      iex> packet = Packet.set_correlation_id(packet, "request-123")
      iex> packet.metadata.correlation_id
      "request-123"

  """
  @spec set_correlation_id(t(), String.t()) :: t()
  def set_correlation_id(%__MODULE__{} = packet, correlation_id) when is_binary(correlation_id) do
    %{packet | metadata: Map.put(packet.metadata, :correlation_id, correlation_id)}
  end

  @doc """
  Checks if packet has expired based on TTL.

  Returns `true` if packet has expired, `false` otherwise.
  If no TTL is set, packet never expires (returns `false`).

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:source, :target, :execute, %{})
      iex> packet = Packet.set_ttl(packet, 5000)
      iex> Packet.expired?(packet)
      false

      iex> alias Prismatic.IR.Packet
      iex> old_timestamp = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -10, :second)
      iex> packet = %Packet{
      ...>   id: Ecto.UUID.generate(),
      ...>   source: :source,
      ...>   destination: :target,
      ...>   operation: :execute,
      ...>   payload: %{},
      ...>   timestamp: old_timestamp,
      ...>   metadata: %{ttl: 5000}
      ...> }
      iex> Packet.expired?(packet)
      true

  """
  @spec expired?(t()) :: boolean()
  def expired?(%__MODULE__{} = packet) do
    case Map.get(packet.metadata, :ttl) do
      nil ->
        false

      ttl_ms ->
        age_ms =
          DateTime.diff(
            DateTime.utc_now() |> DateTime.truncate(:second),
            packet.timestamp,
            :millisecond
          )

        age_ms > ttl_ms
    end
  end

  @doc """
  Converts an IRPacket to a map suitable for JSON encoding.

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> packet = Packet.new(:source, :target, :execute, %{data: "test"})
      iex> map = Packet.to_map(packet)
      iex> is_map(map)
      true
      iex> map.source
      :source
      iex> is_binary(map.timestamp)
      true

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = packet) do
    %{
      id: packet.id,
      source: packet.source,
      destination: packet.destination,
      operation: packet.operation,
      payload: packet.payload,
      metadata: packet.metadata,
      timestamp: DateTime.to_iso8601(packet.timestamp),
      version: packet.version
    }
  end

  @doc """
  Creates an IRPacket from a map.

  Returns `{:ok, packet}` if successful, `{:error, reason}` otherwise.

  ## Examples

      iex> alias Prismatic.IR.Packet
      iex> map = %{
      ...>   id: Ecto.UUID.generate(),
      ...>   source: :source,
      ...>   destination: :target,
      ...>   operation: :execute,
      ...>   payload: %{data: "test"},
      ...>   metadata: %{priority: :high},
      ...>   timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      ...>   version: "1.0.0"
      ...> }
      iex> {:ok, packet} = Packet.from_map(map)
      iex> packet.source
      :source

      iex> alias Prismatic.IR.Packet
      iex> invalid_map = %{source: "not_an_atom"}
      iex> Packet.from_map(invalid_map)
      {:error, :invalid_source}

  """
  @spec from_map(map()) :: {:ok, t()} | {:error, atom()}
  def from_map(map) when is_map(map) do
    with {:ok, id} <- parse_id(map),
         {:ok, source} <- parse_source(map),
         {:ok, destination} <- parse_destination(map),
         {:ok, operation} <- parse_operation(map),
         {:ok, payload} <- parse_payload(map),
         {:ok, metadata} <- parse_metadata(map),
         {:ok, timestamp} <- parse_timestamp(map) do
      packet = %__MODULE__{
        id: id,
        source: source,
        destination: destination,
        operation: operation,
        payload: payload,
        metadata: metadata,
        timestamp: timestamp,
        version: Map.get(map, :version, "1.0.0")
      }

      {:ok, packet}
    end
  end

  def from_map(_), do: {:error, :invalid_input}

  # Private Functions

  defp parse_id(%{id: id}) when is_binary(id) and byte_size(id) > 0, do: {:ok, id}
  defp parse_id(%{"id" => id}) when is_binary(id) and byte_size(id) > 0, do: {:ok, id}
  defp parse_id(_), do: {:error, :invalid_id}

  defp parse_source(%{source: source}) when is_atom(source) and not is_nil(source) do
    {:ok, source}
  end

  defp parse_source(%{"source" => source}) when is_binary(source) do
    {:ok, String.to_existing_atom(source)}
  rescue
    ArgumentError -> {:error, :invalid_source}
  end

  defp parse_source(_), do: {:error, :invalid_source}

  defp parse_destination(%{destination: :broadcast}), do: {:ok, :broadcast}

  defp parse_destination(%{destination: destination})
       when is_atom(destination) and not is_nil(destination) do
    {:ok, destination}
  end

  defp parse_destination(%{"destination" => "broadcast"}), do: {:ok, :broadcast}

  defp parse_destination(%{"destination" => destination}) when is_binary(destination) do
    {:ok, String.to_existing_atom(destination)}
  rescue
    ArgumentError -> {:error, :invalid_destination}
  end

  defp parse_destination(_), do: {:error, :invalid_destination}

  defp parse_operation(%{operation: operation})
       when is_atom(operation) and not is_nil(operation) do
    {:ok, operation}
  end

  defp parse_operation(%{"operation" => operation}) when is_binary(operation) do
    {:ok, String.to_existing_atom(operation)}
  rescue
    ArgumentError -> {:error, :invalid_operation}
  end

  defp parse_operation(_), do: {:error, :invalid_operation}

  defp parse_payload(%{payload: payload}) when is_map(payload), do: {:ok, payload}
  defp parse_payload(%{"payload" => payload}) when is_map(payload), do: {:ok, payload}
  defp parse_payload(_), do: {:error, :invalid_payload}

  defp parse_metadata(%{metadata: metadata}) when is_map(metadata), do: {:ok, metadata}
  defp parse_metadata(%{"metadata" => metadata}) when is_map(metadata), do: {:ok, metadata}
  defp parse_metadata(_), do: {:ok, %{}}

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
end
