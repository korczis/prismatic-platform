defmodule Prismatic.AgentCoordination.Protocol do
  @moduledoc """
  Communication protocol specification for agent coordination.

  Defines message formats, routing rules, and communication patterns
  for multi-agent coordination across the Prismatic Platform.

  ## Protocol Layers

  1. **Transport Layer**: GenServer call/cast, PubSub broadcast
  2. **Message Layer**: Structured messages with routing metadata
  3. **Session Layer**: Conversation state and context management
  4. **Application Layer**: Domain-specific coordination logic

  ## Message Types

  - `:task_request` - Request task execution from agent
  - `:task_response` - Task execution result
  - `:coordination_request` - Request multi-agent coordination
  - `:status_query` - Agent status inquiry
  - `:health_check` - Agent health verification
  - `:resource_allocation` - Resource allocation request
  - `:event_broadcast` - System-wide event notification
  - `:delegation` - Task delegation to subordinate agents

  ## Quality of Service Levels

  - `:critical` - Real-time, guaranteed delivery, max 100ms latency
  - `:high` - Priority, best-effort delivery, max 1s latency
  - `:normal` - Standard delivery, max 5s latency
  - `:low` - Background processing, max 30s latency
  """

  alias __MODULE__.{Message, Envelope, Routing}

  @type message_type ::
          :task_request
          | :task_response
          | :coordination_request
          | :status_query
          | :health_check
          | :resource_allocation
          | :event_broadcast
          | :delegation

  @type qos_level :: :critical | :high | :normal | :low
  @type agent_id :: String.t()
  @type correlation_id :: String.t()

  defmodule Message do
    @moduledoc """
    Core message structure for agent communication.
    """

    @enforce_keys [:id, :type, :sender, :timestamp, :payload]
    defstruct [
      :id,
      :type,
      :sender,
      :receiver,
      :timestamp,
      :correlation_id,
      :reply_to,
      :ttl,
      :priority,
      :payload,
      :metadata
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            type: Prismatic.AgentCoordination.Protocol.message_type(),
            sender: Prismatic.AgentCoordination.Protocol.agent_id(),
            receiver: Prismatic.AgentCoordination.Protocol.agent_id() | nil,
            timestamp: DateTime.t(),
            correlation_id: Prismatic.AgentCoordination.Protocol.correlation_id() | nil,
            reply_to: Prismatic.AgentCoordination.Protocol.agent_id() | nil,
            ttl: pos_integer() | nil,
            priority: Prismatic.AgentCoordination.Protocol.qos_level(),
            payload: map(),
            metadata: map()
          }
  end

  defmodule Envelope do
    @moduledoc """
    Message envelope for routing and delivery.
    """

    @enforce_keys [:message, :routing]
    defstruct [:message, :routing, :delivery_attempts, :delivery_log]

    @type t :: %__MODULE__{
            message: Message.t(),
            routing: Routing.t(),
            delivery_attempts: non_neg_integer(),
            delivery_log: [map()]
          }
  end

  defmodule Routing do
    @moduledoc """
    Routing information for message delivery.
    """

    @enforce_keys [:strategy, :destination]
    defstruct [
      :strategy,
      :destination,
      :broadcast_topic,
      :multicast_group,
      :failover_destinations,
      :retry_policy
    ]

    @type agent_id :: String.t()
    @type routing_strategy :: :direct | :broadcast | :multicast | :round_robin | :failover
    @type destination :: agent_id() | [agent_id()]

    @type t :: %__MODULE__{
            strategy: routing_strategy(),
            destination: destination(),
            broadcast_topic: String.t() | nil,
            multicast_group: String.t() | nil,
            failover_destinations: [agent_id()] | nil,
            retry_policy: map() | nil
          }
  end

  @doc """
  Creates a new message with default values.

  ## Examples

      iex> message = Protocol.create_message(:task_request, "agent-001", %{task: "analyze_data"})
      iex> message.type
      :task_request
  """
  @spec create_message(message_type(), agent_id(), map(), keyword()) :: Message.t()
  def create_message(type, sender, payload, opts \\ []) do
    %Message{
      id: generate_message_id(),
      type: type,
      sender: sender,
      receiver: Keyword.get(opts, :receiver),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      correlation_id: Keyword.get(opts, :correlation_id),
      reply_to: Keyword.get(opts, :reply_to),
      ttl: Keyword.get(opts, :ttl),
      priority: Keyword.get(opts, :priority, :normal),
      payload: payload,
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Wraps a message in an envelope for delivery.

  ## Examples

      iex> message = Protocol.create_message(:task_request, "agent-001", %{})
      iex> envelope = Protocol.wrap_message(message, destination: "agent-002")
      iex> envelope.routing.strategy
      :direct
  """
  @spec wrap_message(Message.t(), keyword()) :: Envelope.t()
  def wrap_message(message, routing_opts) do
    routing = build_routing(routing_opts)

    %Envelope{
      message: message,
      routing: routing,
      delivery_attempts: 0,
      delivery_log: []
    }
  end

  @doc """
  Sends a message through the appropriate communication channel.

  ## Routing Strategies

  - `:direct` - Point-to-point delivery to specific agent
  - `:broadcast` - Publish to all subscribers of a topic
  - `:multicast` - Deliver to specific group of agents
  - `:round_robin` - Distribute across agent pool
  - `:failover` - Attempt primary, fallback to alternatives
  """
  @spec send_message(Envelope.t()) :: {:ok, reference()} | {:error, term()}
  def send_message(%Envelope{} = envelope) do
    case envelope.routing.strategy do
      :direct ->
        send_direct(envelope)

      :broadcast ->
        send_broadcast(envelope)

      :multicast ->
        send_multicast(envelope)

      :round_robin ->
        send_round_robin(envelope)

      :failover ->
        send_with_failover(envelope)
    end
  end

  @doc """
  Creates a request-response pattern with timeout and correlation.

  ## Examples

      iex> Protocol.request("agent-001", "agent-002", :status_query, %{}, timeout: 5000)
      {:ok, %{status: :healthy, capacity: 0.7}}
  """
  @spec request(agent_id(), agent_id(), message_type(), map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec request(term(), term(), term(), term(), term()) :: term()
  def request(sender, receiver, type, payload, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    correlation_id = generate_correlation_id()

    message =
      create_message(type, sender, payload,
        receiver: receiver,
        correlation_id: correlation_id,
        reply_to: sender
      )

    envelope = wrap_message(message, destination: receiver, strategy: :direct)

    with {:ok, ref} <- send_message(envelope) do
      receive_response(ref, correlation_id, timeout)
    end
  end

  @doc """
  Broadcasts an event to all interested parties via PubSub.

  ## Examples

      iex> Protocol.broadcast_event("osint", :intelligence_gathered, %{target: "example.com"})
      :ok
  """
  @spec broadcast_event(String.t(), atom(), map()) :: :ok
  def broadcast_event(topic, event_type, payload) do
    message = create_message(:event_broadcast, "system", payload, metadata: %{event: event_type})

    envelope = wrap_message(message, strategy: :broadcast, topic: topic)

    send_message(envelope)
    :ok
  end

  # Private Functions

  defp build_routing(opts) do
    strategy = Keyword.get(opts, :strategy, :direct)

    %Routing{
      strategy: strategy,
      destination: Keyword.get(opts, :destination),
      broadcast_topic: Keyword.get(opts, :topic),
      multicast_group: Keyword.get(opts, :group),
      failover_destinations: Keyword.get(opts, :failover),
      retry_policy: build_retry_policy(opts)
    }
  end

  defp build_retry_policy(opts) do
    %{
      max_attempts: Keyword.get(opts, :max_attempts, 3),
      backoff_ms: Keyword.get(opts, :backoff_ms, 1000),
      backoff_multiplier: Keyword.get(opts, :backoff_multiplier, 2)
    }
  end

  defp send_direct(%Envelope{} = envelope) do
    # Use GenServer.call for direct agent-to-agent communication
    destination = envelope.routing.destination
    message = envelope.message

    try do
      response = GenServer.call(via_agent(destination), {:handle_message, message}, 5000)
      {:ok, response}
    catch
      :exit, reason -> {:error, {:agent_unreachable, reason}}
    end
  end

  defp send_broadcast(%Envelope{} = envelope) do
    # Use Phoenix.PubSub for broadcast communication
    topic = envelope.routing.broadcast_topic
    message = envelope.message

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:agent_message, message}
    )

    {:ok, :broadcast}
  end

  defp send_multicast(%Envelope{} = envelope) do
    # Send to multiple specific agents
    group = envelope.routing.multicast_group
    agents = get_group_members(group)

    results =
      Enum.map(agents, fn agent_id ->
        envelope_copy = %{envelope | routing: %{envelope.routing | destination: agent_id}}
        send_direct(envelope_copy)
      end)

    {:ok, results}
  end

  defp send_round_robin(%Envelope{} = envelope) do
    # Distribute across agent pool using round-robin
    destination_pool = envelope.routing.destination
    selected_agent = select_next_agent(destination_pool)

    envelope_with_dest = %{envelope | routing: %{envelope.routing | destination: selected_agent}}
    send_direct(envelope_with_dest)
  end

  defp send_with_failover(%Envelope{} = envelope) do
    primary = envelope.routing.destination
    failovers = envelope.routing.failover_destinations || []

    attempt_delivery([primary | failovers], envelope)
  end

  defp attempt_delivery([], _envelope), do: {:error, :all_agents_unreachable}

  defp attempt_delivery([agent | rest], envelope) do
    envelope_with_dest = %{envelope | routing: %{envelope.routing | destination: agent}}

    case send_direct(envelope_with_dest) do
      {:ok, response} -> {:ok, response}
      {:error, _} -> attempt_delivery(rest, envelope)
    end
  end

  defp receive_response(_ref, correlation_id, timeout) do
    receive do
      {:agent_response, ^correlation_id, response} ->
        {:ok, response}
    after
      timeout ->
        {:error, :timeout}
    end
  end

  defp via_agent(agent_id) do
    {:via, Registry, {Prismatic.AgentRegistry, agent_id}}
  end

  defp get_group_members(group) do
    # Query agent registry for group members
    Registry.select(Prismatic.AgentRegistry, [
      {{:"$1", :"$2", :"$3"}, [{:==, {:map_get, :group, :"$3"}, group}], [:"$1"]}
    ])
  end

  defp select_next_agent(pool) when is_list(pool) do
    # Simple round-robin selection
    # In production, use more sophisticated load balancing
    Enum.random(pool)
  end

  defp generate_message_id do
    "msg_#{:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)}"
  end

  defp generate_correlation_id do
    "corr_#{:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)}"
  end
end
