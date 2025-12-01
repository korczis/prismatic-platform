defmodule AIAD.Network.Protocol do
  @moduledoc """
  AIAD Agent Network message protocol definition.

  Defines the message structure, types, and quality-of-service levels for
  agent-to-agent communication in the AIAD ecosystem.

  ## Message Types

  - `:task_request` - Request agent to perform task
  - `:task_response` - Response to task request
  - `:task_delegation` - Delegate task to another agent
  - `:coordination_request` - Request coordination for multi-agent task
  - `:coordination_response` - Response to coordination request
  - `:status_query` - Query agent status
  - `:status_update` - Agent status update
  - `:health_check` - Health check ping
  - `:health_response` - Health check response
  - `:broadcast` - Network-wide broadcast

  ## QoS Levels

  - `:critical` - System failures, security (60s timeout, 5 retries)
  - `:high` - Investigation tasks, user requests (300s timeout, 3 retries)
  - `:normal` - Background processing (600s timeout, 1 retry)
  - `:low` - Logging, telemetry (1200s timeout, no retry)

  ## Examples

      # Create task request
      message = AIAD.Network.Protocol.Message.new(
        type: :task_request,
        sender: "orchestrator.v1",
        receiver: "email-intel.v1",
        priority: :high,
        payload: %{
          task: "fetch_email_intelligence",
          params: %{email: "target@example.com"}
        }
      )

      # Validate message
      {:ok, validated} = AIAD.Network.Protocol.validate_message(message)

      # Serialize for transmission
      json = AIAD.Network.Protocol.serialize(message)

      # Deserialize received message
      {:ok, received} = AIAD.Network.Protocol.deserialize(json)
  """

  defmodule Message do
    @moduledoc """
    Agent network message structure.

    All messages must have: id, type, sender, timestamp, payload.
    Optional fields enable advanced routing and correlation.
    """

    @enforce_keys [:id, :type, :sender, :timestamp, :payload]
    defstruct [
      :id,                 # UUID v4 - unique message identifier
      :type,               # message_type() - routing key
      :sender,             # agent_id() - originating agent
      :receiver,           # agent_id() | nil - target agent (nil = broadcast)
      :timestamp,          # DateTime.t() - UTC timestamp
      :correlation_id,     # UUID | nil - link related messages
      :reply_to,           # agent_id() | nil - response destination
      :ttl,                # integer() | nil - time-to-live in seconds
      :priority,           # qos_level() - delivery priority
      :payload,            # map() - message-specific data
      :metadata            # map() - routing metadata
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      type: message_type(),
      sender: agent_id(),
      receiver: agent_id() | nil,
      timestamp: DateTime.t(),
      correlation_id: String.t() | nil,
      reply_to: agent_id() | nil,
      ttl: pos_integer() | nil,
      priority: qos_level(),
      payload: map(),
      metadata: map()
    }

    @type message_type ::
      :task_request
      | :task_response
      | :task_delegation
      | :coordination_request
      | :coordination_response
      | :status_query
      | :status_update
      | :health_check
      | :health_response
      | :broadcast

    @type qos_level :: :critical | :high | :normal | :low

    @type agent_id :: String.t()

    @doc """
    Create a new message with required fields.

    ## Options

    - `:type` - Message type (required)
    - `:sender` - Sending agent ID (required)
    - `:receiver` - Target agent ID (optional, nil for broadcast)
    - `:priority` - QoS level (default: :normal)
    - `:payload` - Message payload (required)
    - `:correlation_id` - Link to another message (optional)
    - `:reply_to` - Response destination (optional)
    - `:ttl` - Time-to-live in seconds (optional)
    - `:metadata` - Additional routing metadata (default: %{})

    ## Examples

        Message.new(
          type: :task_request,
          sender: "orchestrator.v1",
          receiver: "email-intel.v1",
          priority: :high,
          payload: %{task: "fetch_data", params: %{email: "test@example.com"}}
        )
    """
    @spec new(keyword()) :: t()
    def new(opts) do
      %__MODULE__{
        id: generate_id(),
        type: Keyword.fetch!(opts, :type),
        sender: Keyword.fetch!(opts, :sender),
        receiver: Keyword.get(opts, :receiver),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        correlation_id: Keyword.get(opts, :correlation_id),
        reply_to: Keyword.get(opts, :reply_to),
        ttl: Keyword.get(opts, :ttl),
        priority: Keyword.get(opts, :priority, :normal),
        payload: Keyword.fetch!(opts, :payload),
        metadata: Keyword.get(opts, :metadata, %{})
      }
    end

    @doc """
    Create a response message for a given request.

    Automatically sets correlation_id and receiver based on request.
    """
    @spec reply(t(), keyword()) :: t()
    def reply(%__MODULE__{} = request, opts) do
      new(
        type: Keyword.get(opts, :type, :task_response),
        sender: Keyword.fetch!(opts, :sender),
        receiver: request.reply_to || request.sender,
        correlation_id: request.id,
        priority: request.priority,
        payload: Keyword.fetch!(opts, :payload),
        metadata: Keyword.get(opts, :metadata, %{})
      )
    end

    @doc """
    Check if message has expired based on TTL.
    """
    @spec expired?(t()) :: boolean()
    def expired?(%__MODULE__{ttl: nil}), do: false
    def expired?(%__MODULE__{timestamp: timestamp, ttl: ttl}) do
      expiration_time = DateTime.add(timestamp, ttl, :second)
      DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), expiration_time) == :gt
    end

    # Private helpers

    defp generate_id do
      UUID.uuid4()
    end
  end

  @doc """
  Validate message structure and required fields.

  Returns {:ok, message} if valid, {:error, reason} otherwise.
  """
  @spec validate_message(Message.t()) :: {:ok, Message.t()} | {:error, String.t()}
  def validate_message(%Message{} = message) do
    with :ok <- validate_agent_id(message.sender),
         :ok <- validate_agent_id_optional(message.receiver),
         :ok <- validate_message_type(message.type),
         :ok <- validate_qos_level(message.priority),
         :ok <- validate_payload(message.payload),
         :ok <- validate_ttl(message.ttl) do
      {:ok, message}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Serialize message to JSON for transmission.
  """
  @spec serialize(Message.t()) :: String.t()
  def serialize(%Message{} = message) do
    message
    |> Map.from_struct()
    |> Map.update!(:timestamp, &DateTime.to_iso8601/1)
    |> Jason.encode!()
  end

  @doc """
  Deserialize message from JSON.
  """
  @spec deserialize(String.t()) :: {:ok, Message.t()} | {:error, term()}
  def deserialize(json) when is_binary(json) do
    with {:ok, data} <- Jason.decode(json, keys: :atoms),
         {:ok, timestamp} <- parse_timestamp(data[:timestamp]) do
      message = %Message{
        id: data[:id],
        type: String.to_existing_atom(to_string(data[:type])),
        sender: data[:sender],
        receiver: data[:receiver],
        timestamp: timestamp,
        correlation_id: data[:correlation_id],
        reply_to: data[:reply_to],
        ttl: data[:ttl],
        priority: String.to_existing_atom(to_string(data[:priority])),
        payload: data[:payload] || %{},
        metadata: data[:metadata] || %{}
      }

      validate_message(message)
    end
  rescue
    error -> {:error, {:deserialization_error, error}}
  end

  @doc """
  Get default timeout for QoS level (in milliseconds).
  """
  @spec qos_timeout(Message.qos_level()) :: pos_integer()
  def qos_timeout(:critical), do: 60_000      # 60 seconds
  def qos_timeout(:high), do: 300_000         # 5 minutes
  def qos_timeout(:normal), do: 600_000       # 10 minutes
  def qos_timeout(:low), do: 1_200_000        # 20 minutes

  @doc """
  Get max retries for QoS level.
  """
  @spec qos_retries(Message.qos_level()) :: non_neg_integer()
  def qos_retries(:critical), do: 5
  def qos_retries(:high), do: 3
  def qos_retries(:normal), do: 1
  def qos_retries(:low), do: 0

  @doc """
  Calculate exponential backoff with jitter for retry attempts.

  ## Examples

      calculate_backoff(1)  # => 750-1250ms
      calculate_backoff(2)  # => 1500-2500ms
      calculate_backoff(3)  # => 3000-5000ms
  """
  @spec calculate_backoff(pos_integer(), pos_integer(), pos_integer()) :: pos_integer()
  def calculate_backoff(attempt, base_ms \\ 1000, max_ms \\ 32_000) do
    # Exponential: 1s, 2s, 4s, 8s, 16s, 32s
    exponential_ms = base_ms * :math.pow(2, attempt - 1)
    capped_ms = min(exponential_ms, max_ms)

    # Add jitter (±25%) to prevent thundering herd
    jitter = :rand.uniform() * 0.5 - 0.25  # -25% to +25%
    final_ms = capped_ms * (1 + jitter)

    trunc(final_ms)
  end

  # Private validation helpers

  defp validate_agent_id(agent_id) when is_binary(agent_id) do
    # Format: "agent-name.version" (e.g., "estimator.v1")
    if String.match?(agent_id, ~r/^[a-z0-9-]+\.[a-z0-9]+$/) do
      :ok
    else
      {:error, "Invalid agent_id format: #{agent_id}. Expected: 'name.version'"}
    end
  end
  defp validate_agent_id(agent_id) do
    {:error, "agent_id must be string, got: #{inspect(agent_id)}"}
  end

  defp validate_agent_id_optional(nil), do: :ok
  defp validate_agent_id_optional(agent_id), do: validate_agent_id(agent_id)

  defp validate_message_type(type) when type in [
    :task_request, :task_response, :task_delegation,
    :coordination_request, :coordination_response,
    :status_query, :status_update,
    :health_check, :health_response,
    :broadcast
  ], do: :ok
  defp validate_message_type(type) do
    {:error, "Invalid message type: #{inspect(type)}"}
  end

  defp validate_qos_level(level) when level in [:critical, :high, :normal, :low], do: :ok
  defp validate_qos_level(level) do
    {:error, "Invalid QoS level: #{inspect(level)}"}
  end

  defp validate_payload(payload) when is_map(payload), do: :ok
  defp validate_payload(payload) do
    {:error, "Payload must be map, got: #{inspect(payload)}"}
  end

  defp validate_ttl(nil), do: :ok
  defp validate_ttl(ttl) when is_integer(ttl) and ttl > 0, do: :ok
  defp validate_ttl(ttl) do
    {:error, "TTL must be positive integer, got: #{inspect(ttl)}"}
  end

  defp parse_timestamp(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _offset} -> {:ok, dt}
      {:error, reason} -> {:error, {:invalid_timestamp, reason}}
    end
  end
  defp parse_timestamp(timestamp) do
    {:error, {:invalid_timestamp, "Expected ISO8601 string, got: #{inspect(timestamp)}"}}
  end
end
