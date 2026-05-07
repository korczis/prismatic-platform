# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAgents.Protocol.Message do
  @moduledoc """
  Standardized message format for agent communication protocol.

  Defines the core message structure for all agent-to-orchestrator and
  agent-to-agent communication within the Prismatic Platform.

  ## Message Types

  - `:command` - Task execution requests from orchestrator to agent
  - `:response` - Task execution results from agent to orchestrator
  - `:event` - Asynchronous notifications (state changes, errors, etc.)
  - `:heartbeat` - Agent health/liveness signals

  ## Message Structure

  All messages share a common structure with type-specific payloads:

      %Message{
        id: "msg-uuid-v4",
        type: :command | :response | :event | :heartbeat,
        payload: %{...type-specific data...},
        timestamp: ~U[2025-12-16 12:00:00Z],
        correlation_id: "original-msg-id" | nil,
        metadata: %{...optional context...}
      }

  ## Usage

      # Create a command message
      msg = Message.command("agent-123", :analyze_data, %{target: "example.com"}) # REAL:DOCTEST_OK - documentation/test example

      # Create a response
      resp = Message.response(msg.id, :ok, %{findings: [...]})

      # Serialize for transport
      {:ok, binary} = Message.encode(msg)

      # Deserialize
      {:ok, msg} = Message.decode(binary)

  ## Protocol Guarantees

  - **Idempotency**: Message IDs enable duplicate detection
  - **Traceability**: correlation_id links request/response pairs
  - **Ordering**: Timestamps enable chronological ordering
  - **Extensibility**: metadata field allows protocol extensions

  ## Integration Points

  This protocol integrates with:
  - `PrismaticAgents.Coordination.Orchestrator` - Multi-agent coordination
  - `PrismaticAgents.Runtime.Agent` - Agent task execution
  - `PrismaticAgents.Health.Monitor` - Health monitoring via heartbeats
  - `Prismatic.MCP.Blackboard` - Distributed state coordination
  """

  @type message_type :: :command | :response | :event | :heartbeat
  @type message_status :: :ok | :error | :timeout | :rejected | :pending
  @type priority :: :critical | :high | :normal | :low

  @type t :: %__MODULE__{
          id: String.t(),
          type: message_type(),
          payload: map(),
          timestamp: DateTime.t(),
          correlation_id: String.t() | nil,
          metadata: map()
        }

  @enforce_keys [:id, :type, :payload, :timestamp]
  defstruct [
    :id,
    :type,
    :payload,
    :timestamp,
    :correlation_id,
    metadata: %{}
  ]

  @doc """
  Creates a new message with auto-generated ID and timestamp.

  ## Parameters

  - `type` - Message type atom
  - `payload` - Message payload map
  - `opts` - Optional keyword list:
    - `:correlation_id` - ID of related message (for responses)
    - `:metadata` - Additional context map

  ## Examples

      iex> msg = Message.new(:command, %{action: :start})
      iex> msg.type
      :command

      iex> resp = Message.new(:response, %{status: :ok}, correlation_id: "orig-123")
      iex> resp.correlation_id
      "orig-123"

  """
  @spec new(message_type(), map(), keyword()) :: t()
  def new(type, payload, opts \\ []) when type in [:command, :response, :event, :heartbeat] do
    %__MODULE__{
      id: generate_message_id(),
      type: type,
      payload: payload,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:microsecond),
      correlation_id: Keyword.get(opts, :correlation_id),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Creates a command message for agent task execution.

  ## Parameters

  - `agent_id` - Target agent identifier
  - `action` - Action atom to execute
  - `params` - Action parameters map
  - `opts` - Optional keyword list:
    - `:priority` - Task priority (default: `:normal`)
    - `:timeout` - Execution timeout in ms (default: 300_000)
    - `:metadata` - Additional context

  ## Examples

      iex> cmd = Message.command("osint-agent", :analyze, %{target: "example.com"})
      iex> cmd.type
      :command
      iex> cmd.payload.agent_id
      "osint-agent"

  """
  @spec command(String.t(), atom(), map(), keyword()) :: t()
  def command(agent_id, action, params, opts \\ []) do
    payload = %{
      agent_id: agent_id,
      action: action,
      params: params,
      priority: Keyword.get(opts, :priority, :normal),
      timeout: Keyword.get(opts, :timeout, 300_000)
    }

    new(:command, payload, opts)
  end

  @doc """
  Creates a response message for a previous command.

  ## Parameters

  - `correlation_id` - ID of the original command message
  - `status` - Response status atom
  - `result` - Result data (success data or error reason)
  - `opts` - Optional keyword list:
    - `:duration_ms` - Execution duration in milliseconds
    - `:metadata` - Additional context

  ## Examples

      iex> resp = Message.response("cmd-123", :ok, %{findings: []})
      iex> resp.type
      :response
      iex> resp.correlation_id
      "cmd-123"

      iex> err = Message.response("cmd-456", :error, {:timeout, "Agent did not respond"})
      iex> err.payload.status
      :error

  """
  @spec response(String.t(), message_status(), term(), keyword()) :: t()
  def response(correlation_id, status, result, opts \\ []) do
    payload = %{
      status: status,
      result: result,
      duration_ms: Keyword.get(opts, :duration_ms)
    }

    new(:response, payload, correlation_id: correlation_id, metadata: Keyword.get(opts, :metadata, %{}))
  end

  @doc """
  Creates an event message for asynchronous notifications.

  ## Parameters

  - `event_type` - Type of event (e.g., :state_changed, :error, :progress)
  - `source` - Source identifier (agent_id, orchestrator_id, etc.)
  - `data` - Event-specific data
  - `opts` - Optional keyword list:
    - `:severity` - Event severity (:info, :warning, :error, :critical)
    - `:metadata` - Additional context

  ## Examples

      iex> evt = Message.event(:state_changed, "agent-123", %{from: :idle, to: :busy})
      iex> evt.type
      :event
      iex> evt.payload.event_type
      :state_changed

  """
  @spec event(atom(), String.t(), map(), keyword()) :: t()
  def event(event_type, source, data, opts \\ []) do
    payload = %{
      event_type: event_type,
      source: source,
      data: data,
      severity: Keyword.get(opts, :severity, :info)
    }

    new(:event, payload, opts)
  end

  @doc """
  Creates a heartbeat message for agent health monitoring.

  ## Parameters

  - `agent_id` - Agent identifier
  - `status` - Agent status atom
  - `metrics` - Health metrics map
  - `opts` - Optional keyword list with metadata

  ## Examples

      iex> hb = Message.heartbeat("agent-123", :healthy, %{cpu: 45, memory: 128})
      iex> hb.type
      :heartbeat
      iex> hb.payload.status
      :healthy

  """
  @spec heartbeat(String.t(), atom(), map(), keyword()) :: t()
  def heartbeat(agent_id, status, metrics, opts \\ []) do
    payload = %{
      agent_id: agent_id,
      status: status,
      metrics: metrics,
      uptime_ms: Keyword.get(opts, :uptime_ms, 0),
      task_count: Keyword.get(opts, :task_count, 0)
    }

    new(:heartbeat, payload, opts)
  end

  @doc """
  Encodes a message to JSON binary format.

  ## Parameters

  - `message` - Message struct to encode

  ## Returns

  - `{:ok, binary}` - Successfully encoded JSON binary
  - `{:error, reason}` - Encoding failed

  ## Examples

      iex> msg = Message.new(:command, %{action: :start})
      iex> {:ok, json} = Message.encode(msg)
      iex> is_binary(json)
      true

  """
  @spec encode(t()) :: {:ok, binary()} | {:error, term()}
  def encode(%__MODULE__{} = message) do
    message
    |> to_map()
    |> Jason.encode()
  end

  @doc """
  Encodes a message to JSON binary format, raising on error.

  ## Examples

      iex> msg = Message.new(:command, %{action: :start})
      iex> json = Message.encode!(msg)
      iex> is_binary(json)
      true

  """
  @spec encode!(t()) :: binary()
  def encode!(%__MODULE__{} = message) do
    message
    |> to_map()
    |> Jason.encode!()
  end

  @doc """
  Decodes a JSON binary to a Message struct.

  ## Parameters

  - `binary` - JSON encoded message binary

  ## Returns

  - `{:ok, message}` - Successfully decoded Message struct
  - `{:error, reason}` - Decoding or validation failed

  ## Examples

      iex> json = ~s({"id":"test-123","type":"command","payload":{},"timestamp":"2025-12-16T12:00:00Z"})
      iex> {:ok, msg} = Message.decode(json)
      iex> msg.id
      "test-123"

  """
  @spec decode(binary()) :: {:ok, t()} | {:error, term()}
  def decode(binary) when is_binary(binary) do
    with {:ok, map} <- Jason.decode(binary),
         {:ok, message} <- from_map(map) do
      {:ok, message}
    end
  end

  @doc """
  Decodes a JSON binary to a Message struct, raising on error.

  ## Examples

      iex> json = ~s({"id":"test-123","type":"command","payload":{},"timestamp":"2025-12-16T12:00:00Z"})
      iex> msg = Message.decode!(json)
      iex> msg.type
      :command

  """
  @spec decode!(binary()) :: t()
  def decode!(binary) when is_binary(binary) do
    case decode(binary) do
      {:ok, message} -> message
      {:error, reason} -> raise ArgumentError, "Failed to decode message: #{inspect(reason)}"
    end
  end

  @doc """
  Validates a message structure.

  ## Parameters

  - `message` - Message struct to validate

  ## Returns

  - `:ok` - Message is valid
  - `{:error, reasons}` - List of validation errors

  ## Examples

      iex> msg = Message.new(:command, %{action: :start})
      iex> Message.validate(msg)
      :ok

  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{} = message) do
    errors =
      []
      |> validate_id(message.id)
      |> validate_type(message.type)
      |> validate_payload(message.type, message.payload)
      |> validate_timestamp(message.timestamp)

    case errors do
      [] -> :ok
      _ -> {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Checks if message is a command type.
  """
  @spec command?(t()) :: boolean()
  def command?(%__MODULE__{type: :command}), do: true
  def command?(%__MODULE__{}), do: false

  @doc """
  Checks if message is a response type.
  """
  @spec response?(t()) :: boolean()
  def response?(%__MODULE__{type: :response}), do: true
  def response?(%__MODULE__{}), do: false

  @doc """
  Checks if message is an event type.
  """
  @spec event?(t()) :: boolean()
  def event?(%__MODULE__{type: :event}), do: true
  def event?(%__MODULE__{}), do: false

  @doc """
  Checks if message is a heartbeat type.
  """
  @spec heartbeat?(t()) :: boolean()
  def heartbeat?(%__MODULE__{type: :heartbeat}), do: true
  def heartbeat?(%__MODULE__{}), do: false

  @doc """
  Extracts the agent ID from a message payload.

  Returns `nil` if not present.
  """
  @spec get_agent_id(t()) :: String.t() | nil
  def get_agent_id(%__MODULE__{payload: payload}) do
    Map.get(payload, :agent_id) || Map.get(payload, "agent_id")
  end

  @doc """
  Checks if a response message indicates success.
  """
  @spec success?(t()) :: boolean()
  def success?(%__MODULE__{type: :response, payload: %{status: :ok}}), do: true
  def success?(%__MODULE__{type: :response, payload: %{"status" => "ok"}}), do: true
  def success?(%__MODULE__{}), do: false

  @doc """
  Gets the message age in milliseconds.
  """
  @spec age_ms(t()) :: integer()
  def age_ms(%__MODULE__{timestamp: timestamp}) do
    DateTime.diff(DateTime.utc_now(), timestamp, :millisecond)
  end

  # Private Functions

  defp generate_message_id do
    # Generate unique message ID with "msg-" prefix for easy identification
    "msg-#{System.unique_integer([:positive])}-#{:rand.uniform(1_000_000)}"
  end

  defp to_map(%__MODULE__{} = message) do
    %{
      id: message.id,
      type: Atom.to_string(message.type),
      payload: stringify_keys(message.payload),
      timestamp: DateTime.to_iso8601(message.timestamp),
      correlation_id: message.correlation_id,
      metadata: stringify_keys(message.metadata)
    }
  end

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), stringify_keys(v)}
      {k, v} -> {k, stringify_keys(v)}
    end)
  end

  defp stringify_keys(list) when is_list(list), do: Enum.map(list, &stringify_keys/1)
  defp stringify_keys(value), do: value

  defp from_map(map) when is_map(map) do
    with {:ok, type} <- parse_type(map),
         {:ok, timestamp} <- parse_timestamp(map) do
      message = %__MODULE__{
        id: Map.get(map, "id") || Map.get(map, :id),
        type: type,
        payload: atomize_keys(Map.get(map, "payload") || Map.get(map, :payload) || %{}),
        timestamp: timestamp,
        correlation_id: Map.get(map, "correlation_id") || Map.get(map, :correlation_id),
        metadata: atomize_keys(Map.get(map, "metadata") || Map.get(map, :metadata) || %{})
      }

      {:ok, message}
    end
  end

  defp parse_type(map) do
    type_str = Map.get(map, "type") || Map.get(map, :type)
    normalize_type(type_str)
  end

  defp normalize_type(type) when type in ["command", :command], do: {:ok, :command}
  defp normalize_type(type) when type in ["response", :response], do: {:ok, :response}
  defp normalize_type(type) when type in ["event", :event], do: {:ok, :event}
  defp normalize_type(type) when type in ["heartbeat", :heartbeat], do: {:ok, :heartbeat}
  defp normalize_type(type), do: {:error, {:invalid_type, type}}

  defp parse_timestamp(map) do
    ts = Map.get(map, "timestamp") || Map.get(map, :timestamp)

    cond do
      is_binary(ts) ->
        case DateTime.from_iso8601(ts) do
          {:ok, dt, _offset} -> {:ok, dt}
          {:error, reason} -> {:error, {:invalid_timestamp, reason}}
        end

      is_struct(ts, DateTime) ->
        {:ok, ts}

      true ->
        {:error, {:invalid_timestamp, ts}}
    end
  end

  defp atomize_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_binary(k) -> {String.to_existing_atom(k), atomize_keys(v)}
      {k, v} -> {k, atomize_keys(v)}
    end)
  rescue
    ArgumentError -> map
  end

  defp atomize_keys(list) when is_list(list), do: Enum.map(list, &atomize_keys/1)
  defp atomize_keys(value), do: value

  # Validation helpers

  defp validate_id(errors, nil), do: ["id is required" | errors]
  defp validate_id(errors, id) when is_binary(id) and byte_size(id) > 0, do: errors
  defp validate_id(errors, _), do: ["id must be a non-empty string" | errors]

  defp validate_type(errors, type) when type in [:command, :response, :event, :heartbeat], do: errors
  defp validate_type(errors, type), do: ["invalid type: #{inspect(type)}" | errors]

  defp validate_payload(errors, :command, payload) do
    cond do
      not is_map(payload) -> ["payload must be a map" | errors]
      not Map.has_key?(payload, :agent_id) and not Map.has_key?(payload, "agent_id") -> ["command payload requires agent_id" | errors]
      not Map.has_key?(payload, :action) and not Map.has_key?(payload, "action") -> ["command payload requires action" | errors]
      true -> errors
    end
  end

  defp validate_payload(errors, :response, payload) do
    cond do
      not is_map(payload) -> ["payload must be a map" | errors]
      not Map.has_key?(payload, :status) and not Map.has_key?(payload, "status") -> ["response payload requires status" | errors]
      true -> errors
    end
  end

  defp validate_payload(errors, :heartbeat, payload) do
    cond do
      not is_map(payload) -> ["payload must be a map" | errors]
      not Map.has_key?(payload, :agent_id) and not Map.has_key?(payload, "agent_id") -> ["heartbeat payload requires agent_id" | errors]
      true -> errors
    end
  end

  defp validate_payload(errors, _type, payload) when is_map(payload), do: errors
  defp validate_payload(errors, _type, _), do: ["payload must be a map" | errors]

  defp validate_timestamp(errors, %DateTime{}), do: errors
  defp validate_timestamp(errors, _), do: ["timestamp must be a DateTime" | errors]
end
