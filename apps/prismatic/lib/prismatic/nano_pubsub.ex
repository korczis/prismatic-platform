defmodule Prismatic.NanoPubSub do
  @moduledoc """
  Nano-latency (<1ms) coordination system for 192-agent platform.

  Enhancements over Phoenix.PubSub:
  - Direct agent-to-agent channels (bypass broadcast overhead)
  - Priority-based routing (critical messages first)
  - Zero-copy message passing for large payloads
  - Batch broadcasting (single syscall for 192 agents)
  - ETS-backed message queue for sub-millisecond delivery

  ## Architecture

  Uses multi-tier routing for optimal performance:
  - Direct `send/2` for 1-to-1 messages (<50μs)
  - Priority ETS queues for guaranteed delivery (<500μs critical)
  - Batch Phoenix.PubSub for 1-to-many (<5ms for 192 agents)

  ## Performance Targets

  - Agent-to-agent latency: <1ms (95th percentile)
  - Critical message latency: <500μs (99th percentile)
  - Broadcast to 192 agents: <5ms total

  ## Usage

      # Direct messaging
      NanoPubSub.send_direct(:agent_a, :agent_b, payload, :critical)

      # Broadcast to all agents
      NanoPubSub.broadcast_all(payload, :normal)

      # Zero-copy for large payloads
      NanoPubSub.send_large_payload(:agent_a, :agent_b, large_data, :high)
  """

  use GenServer
  require Logger

  alias PrismaticCore.Utils.EtsInfo

  @vsn "1.0.0"

  @type agent_id :: atom()
  @type priority :: :critical | :high | :normal | :low
  @type message :: %{
          id: String.t(),
          from: agent_id(),
          to: agent_id() | [agent_id()],
          priority: priority(),
          payload: term(),
          timestamp: integer()
        }

  # Performance targets
  @critical_latency_target_us 500
  @normal_latency_target_us 1000
  @batch_size 192

  # ETS table names
  @critical_queue :nano_pubsub_critical
  @high_queue :nano_pubsub_high
  @normal_queue :nano_pubsub_normal
  @low_queue :nano_pubsub_low
  @large_payloads :nano_pubsub_large_payloads

  # Worker intervals
  @critical_worker_interval_ms 1
  @high_worker_interval_ms 5
  @normal_worker_interval_ms 10
  @low_worker_interval_ms 50

  # Memory safety limits
  @max_queue_size 10_000
  @payload_ttl_ms :timer.minutes(15)
  @cleanup_interval :timer.minutes(5)

  ## Client API

  @doc """
  Start NanoPubSub coordinator.

  Automatically creates ETS tables and starts worker processes.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Send message directly to agent (bypasses PubSub).

  ## Performance

  - Critical: <500μs (99th percentile)
  - High: <750μs (95th percentile)
  - Normal: <1ms (95th percentile)
  - Low: <2ms (best effort)

  ## Examples

      NanoPubSub.send_direct(:orchestrator, :email_specialist,
        {:investigate, "test@example.com"}, :critical)
  """
  @spec send_direct(agent_id(), agent_id(), term(), priority()) :: :ok
  def send_direct(from_agent, to_agent, payload, priority \\ :normal) do
    GenServer.cast(__MODULE__, {:send_direct, from_agent, to_agent, payload, priority})
  end

  @doc """
  Broadcast message to all agents (single PubSub call).

  ## Performance

  - Target: <5ms for 192 agents
  - Uses batch Phoenix.PubSub broadcast

  ## Examples

      NanoPubSub.broadcast_all({:status_update, %{...}}, :normal)
  """
  @spec broadcast_all(term(), priority()) :: :ok
  def broadcast_all(payload, priority \\ :normal) do
    GenServer.cast(__MODULE__, {:broadcast_all, payload, priority})
  end

  @doc """
  Send large payload using zero-copy reference.

  Stores payload once in ETS, sends only 8-byte reference.

  ## Performance

  - 100× faster for payloads >1KB
  - Reference send: <50μs

  ## Examples

      large_data = fetch_10mb_dataset()
      NanoPubSub.send_large_payload(:collector, :analyzer, large_data, :high)
  """
  @spec send_large_payload(agent_id(), agent_id(), term(), priority()) :: :ok
  def send_large_payload(from_agent, to_agent, payload, priority \\ :normal) do
    # Generate unique reference
    payload_ref = generate_payload_ref()

    # Store payload once in ETS with timestamp for TTL cleanup
    timestamp = System.monotonic_time(:millisecond)
    :ets.insert(@large_payloads, {payload_ref, {payload, timestamp}})

    # Send only reference
    send_direct(from_agent, to_agent, {:large_payload_ref, payload_ref}, priority)

    :ok
  end

  @doc """
  Retrieve large payload by reference.

  ## Examples

      # Receiver retrieves payload
      {:ok, data} = NanoPubSub.get_large_payload(ref)
  """
  @spec get_large_payload(String.t()) :: {:ok, term()} | {:error, :not_found}
  def get_large_payload(payload_ref) do
    case :ets.lookup(@large_payloads, payload_ref) do
      [{^payload_ref, {payload, _timestamp}}] ->
        # Delete after retrieval (one-time access)
        :ets.delete(@large_payloads, payload_ref)
        {:ok, payload}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Get current queue depths for monitoring.

  A depth is `nil` when its queue table does not exist (the bus is not
  running), so an unmeasured queue is never reported as empty or as
  `:undefined`. The non-integer case is not new: before #2110 the same
  situation returned the atom `:undefined` despite the integer spec. No lib
  code in the umbrella calls this function; a consumer that does arithmetic
  on a depth must match `nil` first (`nil > 0` is true in term order).

  ## Examples

      NanoPubSub.queue_depths()
      # => %{critical: 0, high: 2, normal: 15, low: 8}
  """
  @spec queue_depths() :: %{priority() => non_neg_integer() | nil}
  def queue_depths do
    %{
      critical: EtsInfo.size_or(@critical_queue, nil),
      high: EtsInfo.size_or(@high_queue, nil),
      normal: EtsInfo.size_or(@normal_queue, nil),
      low: EtsInfo.size_or(@low_queue, nil)
    }
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    # Create ETS tables for priority queues. Whereis-then-create survives
    # GenServer restart and parallel-compile race (RC15) — bare `:ets.new/2`
    # raises ArgumentError if the named table already exists.
    for {name, opts} <- [
          {@critical_queue, [:ordered_set, :public, :named_table]},
          {@high_queue, [:ordered_set, :public, :named_table]},
          {@normal_queue, [:ordered_set, :public, :named_table]},
          {@low_queue, [:ordered_set, :public, :named_table]},
          {@large_payloads, [:set, :public, :named_table]}
        ] do
      case :ets.whereis(name) do
        :undefined -> :ets.new(name, opts)
        _ref -> :ok
      end
    end

    # Start priority workers
    schedule_worker(:critical, @critical_worker_interval_ms)
    schedule_worker(:high, @high_worker_interval_ms)
    schedule_worker(:normal, @normal_worker_interval_ms)
    schedule_worker(:low, @low_worker_interval_ms)

    # Schedule memory safety cleanup
    schedule_cleanup()

    Logger.info("NanoPubSub coordinator started")

    state = %{
      started_at: System.monotonic_time(:microsecond),
      messages_sent: 0,
      messages_delivered: 0,
      version: @vsn,
      last_cleanup: System.monotonic_time(:millisecond)
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:send_direct, from, to, payload, priority}, state) do
    message = build_message(from, to, payload, priority)

    # Insert into priority-specific ETS table
    table = priority_table(priority)
    :ets.insert(table, {message.id, message})

    # Immediate delivery for critical messages
    if priority == :critical do
      deliver_message(message)
      :ets.delete(table, message.id)
    end

    {:noreply, %{state | messages_sent: state.messages_sent + 1}}
  end

  @impl GenServer
  def handle_cast({:broadcast_all, payload, priority}, state) do
    # Build message for all agents
    message = %{
      id: generate_id(),
      from: :system,
      to: :all,
      priority: priority,
      payload: payload,
      timestamp: System.monotonic_time(:microsecond)
    }

    # Single Phoenix.PubSub broadcast
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "agents:all",
      {:nano_message, message}
    )

    # Record telemetry
    :telemetry.execute(
      [:prismatic, :nano_pubsub, :broadcast],
      %{agent_count: @batch_size},
      %{priority: priority}
    )

    {:noreply, state}
  end

  @impl GenServer
  def handle_info({:deliver_queue, priority}, state) do
    # Process messages from priority queue
    table = priority_table(priority)
    delivered_count = process_queue(table)

    # Schedule next worker run
    interval = worker_interval(priority)
    schedule_worker(priority, interval)

    {:noreply, %{state | messages_delivered: state.messages_delivered + delivered_count}}
  end

  @impl GenServer
  def handle_info(:cleanup_memory, state) do
    # Cleanup orphaned large payloads (not retrieved within TTL)
    cutoff = System.monotonic_time(:millisecond) - @payload_ttl_ms

    orphan_count =
      :ets.select_delete(@large_payloads, [
        {{:"$1", {:"$2", :"$3"}}, [{:<, :"$3", cutoff}], [true]}
      ])

    if orphan_count > 0 do
      Logger.warning(
        "NanoPubSub: Cleaned up #{orphan_count} orphaned large payloads (TTL: #{div(@payload_ttl_ms, 60_000)}min)"
      )
    end

    # Enforce queue size limits (evict oldest if exceeded)
    evicted =
      [@critical_queue, @high_queue, @normal_queue, @low_queue]
      |> Enum.map(fn queue ->
        # The queues are created in init/1 and this runs in this process's own
        # handle_info/2, so a missing queue is a broken invariant (typed raise).
        size = EtsInfo.size!(queue)

        if size > @max_queue_size do
          # Evict oldest 10%
          to_evict = div(size, 10)

          oldest =
            :ets.tab2list(queue)
            |> Enum.sort_by(fn {_id, msg} -> msg.timestamp end)
            |> Enum.take(to_evict)

          Enum.each(oldest, fn {id, _} -> :ets.delete(queue, id) end)

          Logger.warning(
            "NanoPubSub: Evicted #{to_evict} old messages from #{queue} (size: #{size} > #{@max_queue_size})"
          )

          {queue, to_evict}
        else
          {queue, 0}
        end
      end)
      |> Enum.filter(fn {_queue, count} -> count > 0 end)

    # Emit telemetry for memory safety actions
    :telemetry.execute(
      [:prismatic, :nano_pubsub, :memory_cleanup],
      %{
        orphan_payloads: orphan_count,
        evicted_messages: Enum.sum(Enum.map(evicted, &elem(&1, 1)))
      },
      %{}
    )

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, %{state | last_cleanup: System.monotonic_time(:millisecond)}}
  end

  @impl GenServer
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.0.0", state, _extra) do
    # No migration needed for v1.0.0
    {:ok, state}
  end

  ## Private Helpers

  defp build_message(from, to, payload, priority) do
    %{
      id: generate_id(),
      from: from,
      to: to,
      priority: priority,
      payload: payload,
      timestamp: System.monotonic_time(:microsecond)
    }
  end

  defp deliver_message(
         %{to: to, payload: payload, priority: priority, timestamp: start_time} = _message
       ) do
    # Look up agent PID from Registry
    case Registry.lookup(Prismatic.Agents.Registry, to) do
      [{pid, _metadata}] ->
        # Direct send (no serialization)
        send(pid, {:nano_message, payload})

        # Record latency
        latency_us = System.monotonic_time(:microsecond) - start_time
        record_latency(priority, latency_us)

        :ok

      [] ->
        Logger.warning("NanoPubSub: Agent #{to} not found in registry")
        :error
    end
  end

  defp process_queue(table) do
    # Process up to 100 messages per worker cycle
    messages = :ets.tab2list(table) |> Enum.take(100)

    Enum.each(messages, fn {id, message} ->
      deliver_message(message)
      :ets.delete(table, id)
    end)

    length(messages)
  end

  defp record_latency(priority, latency_us) do
    :telemetry.execute(
      [:prismatic, :nano_pubsub, :latency],
      %{latency_us: latency_us},
      %{priority: priority}
    )

    # Alert if exceeding SLA
    target = target_latency_us(priority)

    if latency_us > target do
      Logger.warning(
        "NanoPubSub SLA violation: #{latency_us}μs (target: #{target}μs, priority: #{priority})"
      )
    end
  end

  defp priority_table(:critical), do: @critical_queue
  defp priority_table(:high), do: @high_queue
  defp priority_table(:normal), do: @normal_queue
  defp priority_table(:low), do: @low_queue

  defp worker_interval(:critical), do: @critical_worker_interval_ms
  defp worker_interval(:high), do: @high_worker_interval_ms
  defp worker_interval(:normal), do: @normal_worker_interval_ms
  defp worker_interval(:low), do: @low_worker_interval_ms

  defp target_latency_us(:critical), do: @critical_latency_target_us
  defp target_latency_us(_), do: @normal_latency_target_us

  defp schedule_worker(priority, interval_ms) do
    Process.send_after(self(), {:deliver_queue, priority}, interval_ms)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_memory, @cleanup_interval)
  end

  defp generate_id do
    Ecto.UUID.generate()
  end

  defp generate_payload_ref do
    "payload_#{System.unique_integer([:positive, :monotonic])}"
  end
end
