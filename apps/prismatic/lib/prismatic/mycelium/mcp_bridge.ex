defmodule Prismatic.Mycelium.MCPBridge do
  @moduledoc """
  MCP Integration Bridge for the Mycelial Network.

  This module provides bidirectional integration between the mycelial network and
  the MCP (Model Context Protocol) blackboard system, enabling seamless coordination
  between biological-inspired signaling and structured message passing.

  ## Architecture

      Mycelial Network          MCP Blackboard System
      ┌──────────────┐          ┌────────────────────┐
      │   Signals    │◄────────►│  MCP Topics        │
      │   Emergence  │          │  Blackboard Frames │
      │   AgentSociety│         │  Investigation Runs│
      └──────────────┘          └────────────────────┘
             ▲                           ▲
             │    MCPBridge Module       │
             │  - Signal translation     │
             │  - Topic subscription     │
             │  - Delivery guarantees    │
             │  - Error handling         │
             └───────────────────────────┘

  ## Features

  ### Signal-to-Topic Translation
  - Convert mycelial signals to MCP topics
  - Translate MCP messages to mycelial signals
  - Maintain signal metadata and priority
  - Preserve investigation context

  ### Topic Subscription
  - Subscribe to investigation-related MCP topics
  - Route MCP messages to appropriate mycelial components
  - Filter and prioritize messages
  - Handle topic lifecycle

  ### Delivery Guarantees
  - At-least-once delivery for critical signals
  - Idempotency handling
  - Message deduplication
  - Retry logic with exponential backoff

  ### Error Handling
  - MCP server failure detection
  - Graceful degradation
  - Signal buffering during outages
  - Automatic reconnection

  ## MCP Topics

  The bridge manages the following MCP topics:

  - `mcp:epistemic:init` - Investigation initialization
  - `mcp:epistemic:osint_collection` - OSINT data collection phase
  - `mcp:epistemic:ir_analysis` - IR analysis phase
  - `mcp:epistemic:validation` - Quality validation phase
  - `mcp:epistemic:synthesis` - Report synthesis phase
  - `mcp:epistemic:complete` - Investigation completion
  - `mcp:mycelium:signals` - Generic mycelium signal channel
  - `mcp:mycelium:emergence` - Emergent pattern notifications

  ## Usage

      # Start MCP bridge
      {:ok, _pid} = MCPBridge.start_link()

      # Subscribe to MCP topics
      :ok = MCPBridge.subscribe_mcp_topic("mcp:epistemic:init")

      # Emit mycelial signal to MCP
      :ok = MCPBridge.emit_signal_to_mcp(:investigation_init, :strong, %{
        run_id: "run-123",
        case_id: "case-456",
        priority: :high
      })

      # Handle MCP message in mycelium
      :ok = MCPBridge.handle_mcp_message(%{
        topic: "mcp:epistemic:init",
        payload: %{run_id: "run-123", ...}
      })

      # Check bridge health
      {:ok, health} = MCPBridge.bridge_health()
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.MCPClient
  alias Prismatic.Mycelium.Signals

  @mcp_topics [
    "mcp:epistemic:init",
    "mcp:epistemic:osint_collection",
    "mcp:epistemic:ir_analysis",
    "mcp:epistemic:validation",
    "mcp:epistemic:synthesis",
    "mcp:epistemic:complete",
    "mcp:mycelium:signals",
    "mcp:mycelium:emergence"
  ]

  @signal_to_topic_mapping %{
    investigation_init: "mcp:epistemic:init",
    agent_required: "mcp:mycelium:signals",
    data_discovered: "mcp:epistemic:osint_collection",
    correlation_found: "mcp:epistemic:ir_analysis",
    investigation_complete: "mcp:epistemic:complete",
    assembly_call: "mcp:mycelium:signals",
    priority_boost: "mcp:mycelium:signals"
  }

  @max_retries 5
  @message_buffer_size 1_000

  ## Client API

  @doc "Start the MCP bridge"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Subscribe to MCP topic.

  ## Examples

      iex> MCPBridge.subscribe_mcp_topic("mcp:epistemic:init")
      :ok
  """
  @spec subscribe_mcp_topic(String.t()) :: :ok | {:error, term()}
  def subscribe_mcp_topic(topic) when is_binary(topic) do
    GenServer.call(__MODULE__, {:subscribe_topic, topic}, 30_000)
  end

  @doc """
  Unsubscribe from MCP topic.

  ## Examples

      iex> MCPBridge.unsubscribe_mcp_topic("mcp:epistemic:init")
      :ok
  """
  @spec unsubscribe_mcp_topic(String.t()) :: :ok | {:error, term()}
  def unsubscribe_mcp_topic(topic) when is_binary(topic) do
    GenServer.call(__MODULE__, {:unsubscribe_topic, topic}, 30_000)
  end

  @doc """
  Emit mycelial signal to MCP topic.

  ## Parameters
    * `signal_type` - Mycelial signal type
    * `strength` - Signal strength
    * `metadata` - Signal metadata (must include investigation context)

  ## Examples

      iex> MCPBridge.emit_signal_to_mcp(:investigation_init, :strong, %{
      ...>   run_id: "run-123",
      ...>   case_id: "case-456"
      ...> })
      :ok
  """
  @spec emit_signal_to_mcp(atom(), atom(), map()) :: :ok | {:error, term()}
  def emit_signal_to_mcp(signal_type, strength, metadata) do
    GenServer.cast(__MODULE__, {:emit_signal_to_mcp, signal_type, strength, metadata})
  end

  @doc """
  Handle MCP message in mycelium.

  Translates MCP message to appropriate mycelial signal and routes it
  to the correct components.

  ## Examples

      iex> MCPBridge.handle_mcp_message(%{
      ...>   topic: "mcp:epistemic:init",
      ...>   payload: %{run_id: "run-123"}
      ...> })
      :ok
  """
  @spec handle_mcp_message(map()) :: :ok | {:error, term()}
  def handle_mcp_message(message) when is_map(message) do
    GenServer.cast(__MODULE__, {:handle_mcp_message, message})
  end

  @doc """
  Get bridge health and status.

  ## Examples

      iex> MCPBridge.bridge_health()
      {:ok, %{
        status: :healthy,
        subscribed_topics: 6,
        messages_sent: 150,
        messages_received: 200,
        buffered_messages: 0
      }}
  """
  @spec bridge_health() :: {:ok, map()}
  def bridge_health do
    GenServer.call(__MODULE__, :bridge_health, 30_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    bridge_id = "mcp_bridge_#{:rand.uniform(100_000)}"

    state = %{
      bridge_id: bridge_id,
      subscribed_topics: MapSet.new(),
      message_buffer: :queue.new(),
      buffer_size: 0,
      metrics: %{
        messages_sent: 0,
        messages_received: 0,
        signals_emitted: 0,
        mcp_failures: 0,
        retries: 0
      },
      mcp_available: true,
      last_mcp_check: DateTime.utc_now() |> DateTime.truncate(:second),
      dedup_cache: %{}
    }

    # Auto-subscribe to default topics
    new_state = auto_subscribe_topics(state)

    # Start MCP health monitoring
    {:ok, _timer} = :timer.send_interval(30_000, self(), :check_mcp_health)

    Logger.info("🔗 MCP Bridge initialized: #{bridge_id}")

    {:ok, new_state}
  end

  @impl true
  def handle_call({:subscribe_topic, topic}, _from, state) do
    if topic in @mcp_topics do
      new_subscribed = MapSet.put(state.subscribed_topics, topic)
      Logger.info("🔗 Subscribed to MCP topic: #{topic}")
      {:reply, :ok, %{state | subscribed_topics: new_subscribed}}
    else
      Logger.warning("🔗 Attempted to subscribe to invalid topic: #{topic}")
      {:reply, {:error, :invalid_topic}, state}
    end
  end

  @impl true
  def handle_call({:unsubscribe_topic, topic}, _from, state) do
    new_subscribed = MapSet.delete(state.subscribed_topics, topic)
    Logger.info("🔗 Unsubscribed from MCP topic: #{topic}")
    {:reply, :ok, %{state | subscribed_topics: new_subscribed}}
  end

  @impl true
  def handle_call(:bridge_health, _from, state) do
    health = %{
      status: if(state.mcp_available, do: :healthy, else: :degraded),
      bridge_id: state.bridge_id,
      subscribed_topics: MapSet.size(state.subscribed_topics),
      messages_sent: state.metrics.messages_sent,
      messages_received: state.metrics.messages_received,
      signals_emitted: state.metrics.signals_emitted,
      buffered_messages: state.buffer_size,
      mcp_failures: state.metrics.mcp_failures,
      retries: state.metrics.retries,
      last_mcp_check: state.last_mcp_check
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_cast({:emit_signal_to_mcp, signal_type, strength, metadata}, state) do
    # translate_signal_to_mcp always succeeds, go directly to success handling
    {:ok, mcp_message} = translate_signal_to_mcp(signal_type, strength, metadata)
    new_state = send_to_mcp(state, mcp_message)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:handle_mcp_message, message}, state) do
    # Check for duplicate message
    message_id = extract_message_id(message)

    if is_duplicate?(state, message_id) do
      Logger.debug("🔗 Duplicate MCP message ignored: #{message_id}")
      {:noreply, state}
    else
      new_state = process_mcp_message(state, message, message_id)
      {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:check_mcp_health, state) do
    mcp_available = check_mcp_availability()

    new_state = %{
      state
      | mcp_available: mcp_available,
        last_mcp_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Flush buffer if MCP is available and we have buffered messages
    new_state =
      if mcp_available and state.buffer_size > 0 do
        Logger.info("MCPBridge: Flushing #{state.buffer_size} buffered messages")
        flush_message_buffer(new_state)
      else
        new_state
      end

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:retry_buffered_messages, state) do
    new_state = flush_message_buffer(state)
    {:noreply, new_state}
  end

  ## Private Helper Functions

  defp auto_subscribe_topics(state) do
    subscribed = MapSet.new(@mcp_topics)
    Logger.info("🔗 Auto-subscribed to #{MapSet.size(subscribed)} MCP topics")
    %{state | subscribed_topics: subscribed}
  end

  defp translate_signal_to_mcp(signal_type, strength, metadata) do
    case Map.get(@signal_to_topic_mapping, signal_type) do
      nil ->
        # Use generic mycelium signals topic for unmapped signals
        topic = "mcp:mycelium:signals"
        create_mcp_message(topic, signal_type, strength, metadata)

      topic ->
        create_mcp_message(topic, signal_type, strength, metadata)
    end
  end

  defp create_mcp_message(topic, signal_type, strength, metadata) do
    message = %{
      topic: topic,
      signal_type: signal_type,
      strength: strength,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      message_id: generate_message_id()
    }

    {:ok, message}
  end

  defp send_to_mcp(state, message) do
    if state.mcp_available do
      case attempt_mcp_send(message, 0) do
        :ok ->
          new_metrics = Map.update!(state.metrics, :messages_sent, &(&1 + 1))
          %{state | metrics: new_metrics}

        {:error, _reason} ->
          # Buffer message for retry
          buffer_message(state, message)
      end
    else
      # MCP unavailable, buffer message
      buffer_message(state, message)
    end
  end

  defp attempt_mcp_send(message, retry_count) when retry_count < @max_retries do
    case do_mcp_send(message) do
      :ok ->
        :ok

      {:error, reason} when reason in [:timeout, :connection_refused] ->
        # Exponential backoff with interruptible delay
        sleep_time = (100 * :math.pow(2, retry_count)) |> round()
        Logger.debug("MCPBridge: Retry #{retry_count + 1}/#{@max_retries} after #{sleep_time}ms")

        receive do
        after
          sleep_time -> :ok
        end

        attempt_mcp_send(message, retry_count + 1)

      {:error, _} = error ->
        error
    end
  end

  defp attempt_mcp_send(_message, _retry_count) do
    {:error, :max_retries_exceeded}
  end

  defp do_mcp_send(message) do
    # Use real MCPClient for broadcasting
    topic = Map.get(message, :topic, "mcp:mycelium:signals")

    case MCPClient.broadcast(topic, message) do
      :ok ->
        Logger.debug("MCPBridge: Message sent to #{topic}")
        :ok

      {:error, reason} ->
        Logger.warning("MCPBridge: Failed to send message: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp buffer_message(state, message) do
    if state.buffer_size < @message_buffer_size do
      new_buffer = :queue.in(message, state.message_buffer)
      new_size = state.buffer_size + 1
      Logger.debug("🔗 Buffered MCP message (buffer size: #{new_size})")
      %{state | message_buffer: new_buffer, buffer_size: new_size}
    else
      Logger.error("🔗 Message buffer full, dropping message")
      new_metrics = Map.update!(state.metrics, :mcp_failures, &(&1 + 1))
      %{state | metrics: new_metrics}
    end
  end

  defp flush_message_buffer(state) do
    case :queue.out(state.message_buffer) do
      {{:value, message}, new_buffer} ->
        case do_mcp_send(message) do
          :ok ->
            new_metrics = Map.update!(state.metrics, :messages_sent, &(&1 + 1))

            new_state = %{
              state
              | message_buffer: new_buffer,
                buffer_size: state.buffer_size - 1,
                metrics: new_metrics
            }

            # Recursively flush remaining messages
            flush_message_buffer(new_state)

          {:error, _reason} ->
            # Put message back in buffer for later retry
            Logger.warning("MCPBridge: Failed to flush message, will retry later")
            state
        end

      {:empty, _buffer} ->
        state
    end
  end

  defp process_mcp_message(state, message, message_id) do
    topic = Map.get(message, :topic)
    payload = Map.get(message, :payload, %{})

    # Translate MCP message to mycelial signal
    case translate_mcp_to_signal(topic, payload) do
      {:ok, signal_type, strength, metadata} ->
        # Emit mycelial signal
        Signals.emit(signal_type, strength, metadata)

        # Update metrics
        new_metrics =
          state.metrics
          |> Map.update!(:messages_received, &(&1 + 1))
          |> Map.update!(:signals_emitted, &(&1 + 1))

        # Add to dedup cache
        new_dedup =
          Map.put(state.dedup_cache, message_id, DateTime.utc_now() |> DateTime.truncate(:second))

        # Clean old dedup entries (older than 5 minutes)
        cleaned_dedup = clean_dedup_cache(new_dedup)

        %{state | metrics: new_metrics, dedup_cache: cleaned_dedup}

      {:error, reason} ->
        Logger.error("🔗 Failed to translate MCP message: #{inspect(reason)}")
        state
    end
  end

  defp translate_mcp_to_signal(topic, payload) do
    case topic do
      "mcp:epistemic:init" ->
        {:ok, :investigation_init, :strong, payload}

      "mcp:epistemic:osint_collection" ->
        {:ok, :data_discovered, :moderate, payload}

      "mcp:epistemic:ir_analysis" ->
        {:ok, :correlation_found, :moderate, payload}

      "mcp:epistemic:complete" ->
        {:ok, :investigation_complete, :strong, payload}

      "mcp:mycelium:signals" ->
        # Extract signal type from payload
        signal_type = Map.get(payload, :signal_type, :assembly_call)
        strength = Map.get(payload, :strength, :moderate)
        {:ok, signal_type, strength, payload}

      _ ->
        {:error, :unknown_topic}
    end
  end

  defp check_mcp_availability do
    # Use real MCPClient health check
    MCPClient.healthy?()
  end

  defp generate_message_id do
    "msg_#{:rand.uniform(1_000_000_000)}_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)}"
  end

  defp extract_message_id(message) do
    Map.get(message, :message_id, Map.get(message, :id, generate_message_id()))
  end

  defp is_duplicate?(state, message_id) do
    Map.has_key?(state.dedup_cache, message_id)
  end

  defp clean_dedup_cache(dedup_cache) do
    cutoff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-300, :second)

    dedup_cache
    |> Enum.filter(fn {_id, timestamp} ->
      DateTime.compare(timestamp, cutoff) == :gt
    end)
    |> Map.new()
  end
end
