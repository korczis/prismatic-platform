defmodule AIAD.Network.Router do
  @moduledoc """
  Message router for AIAD Agent Network.

  Handles message routing, delivery tracking, circuit breaker pattern,
  and retry logic with exponential backoff.

  ## Features

  - **Message Routing**: Route messages to target agents or broadcast
  - **Delivery Guarantees**: At-least-once delivery for critical/high priority
  - **Circuit Breaker**: Prevent cascading failures from overloaded agents
  - **Retry Logic**: Exponential backoff with jitter
  - **Telemetry**: Comprehensive routing metrics

  ## Usage

      # Start router
      {:ok, pid} = AIAD.Network.Router.start_link()

      # Route message
      {:ok, :delivered} = AIAD.Network.Router.route(message)

      # Broadcast message
      {:ok, delivered_count} = AIAD.Network.Router.broadcast(message)

      # Get routing stats
      stats = AIAD.Network.Router.get_stats()
  """

  use GenServer
  require Logger

  alias AIAD.Network.{Protocol, Manager}

  @circuit_breaker_table :aiad_network_circuit_breakers
  @delivery_tracking_table :aiad_network_delivery_tracking

  @type circuit_breaker_state :: :closed | :open | :half_open

  @type circuit_breaker :: %{
    agent_id: String.t(),
    state: circuit_breaker_state(),
    failure_count: non_neg_integer(),
    failure_threshold: pos_integer(),
    reset_timeout: pos_integer(),
    last_failure: DateTime.t() | nil,
    success_threshold: pos_integer(),
    success_count: non_neg_integer()
  }

  @type delivery_record :: %{
    message_id: String.t(),
    agent_id: String.t(),
    attempt: non_neg_integer(),
    max_attempts: pos_integer(),
    status: :pending | :delivered | :failed,
    last_attempt: DateTime.t(),
    next_retry: DateTime.t() | nil
  }

  @type state :: %{
    circuit_breakers: atom(),
    delivery_tracking: atom(),
    stats: map()
  }

  ## Client API

  @doc """
  Start the Router.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Route a message to its destination.

  Returns {:ok, :delivered} if successfully delivered,
  {:ok, :queued} if delivery will be retried,
  {:error, reason} on failure.
  """
  @spec route(Protocol.Message.t()) :: {:ok, :delivered | :queued} | {:error, term()}
  def route(%Protocol.Message{} = message) do
    # Use bounded timeout (60 seconds) for message routing instead of :infinity
    GenServer.call(__MODULE__, {:route, message}, 60_000)
  end

  @doc """
  Broadcast message to all agents matching criteria.

  Returns {:ok, delivered_count}.
  """
  @spec broadcast(Protocol.Message.t(), keyword()) :: {:ok, non_neg_integer()}
  def broadcast(%Protocol.Message{} = message, opts \\ []) do
    # Use bounded timeout (60 seconds) for broadcast operations instead of :infinity
    GenServer.call(__MODULE__, {:broadcast, message, opts}, 60_000)
  end

  @doc """
  Get circuit breaker status for agent.
  """
  @spec get_circuit_breaker(String.t()) :: {:ok, circuit_breaker()} | {:error, :not_found}
  def get_circuit_breaker(agent_id) do
    case :ets.lookup(@circuit_breaker_table, agent_id) do
      [{^agent_id, breaker}] -> {:ok, breaker}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Get routing statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    Logger.info("Starting AIAD Network Router")

    # Create ETS tables
    :ets.new(@circuit_breaker_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true
    ])

    :ets.new(@delivery_tracking_table, [
      :set,
      :named_table,
      :public
    ])

    # Schedule retry processing
    Process.send_after(self(), :process_retries, :timer.seconds(5))

    state = %{
      circuit_breakers: @circuit_breaker_table,
      delivery_tracking: @delivery_tracking_table,
      stats: %{
        messages_routed: 0,
        messages_delivered: 0,
        messages_failed: 0,
        broadcasts: 0,
        circuit_breaker_trips: 0,
        retries_attempted: 0
      }
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:route, message}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Validate message
    case Protocol.validate_message(message) do
      {:ok, validated_message} ->
        # Check if message expired
        if Protocol.Message.expired?(validated_message) do
          Logger.warning("Message #{message.id} expired, dropping")
          {:reply, {:error, :message_expired}, state}
        else
          # Route the message
          result = do_route(validated_message, state)

          # Emit telemetry
          duration = System.monotonic_time(:microsecond) - start_time
          :telemetry.execute(
            [:aiad, :network, :message, :routed],
            %{duration_us: duration},
            %{
              message_id: message.id,
              message_type: message.type,
              sender: message.sender,
              receiver: message.receiver,
              priority: message.priority,
              result: elem(result, 1)
            }
          )

          new_state = update_in(state.stats.messages_routed, &(&1 + 1))
          {reply, final_state} = case result do
            {:ok, :delivered} ->
              {{:ok, :delivered}, update_in(new_state.stats.messages_delivered, &(&1 + 1))}
            {:ok, :queued} ->
              {{:ok, :queued}, new_state}
            {:error, _reason} = error ->
              {error, update_in(new_state.stats.messages_failed, &(&1 + 1))}
          end

          {:reply, reply, final_state}
        end

      {:error, reason} ->
        Logger.error("Invalid message: #{inspect(reason)}")
        {:reply, {:error, {:invalid_message, reason}}, state}
    end
  end

  @impl GenServer
  def handle_call({:broadcast, message, opts}, _from, state) do
    # Find all matching agents
    capabilities = Keyword.get(opts, :capabilities, [])

    agents = if capabilities == [] do
      Manager.list_agents()
    else
      case Manager.find_agents_by_capabilities(capabilities) do
        {:ok, agent_ids} ->
          Enum.map(agent_ids, fn id ->
            {:ok, agent} = Manager.get_agent(id)
            agent
          end)
        {:error, :not_found} ->
          []
      end
    end

    # Route to each agent
    delivered_count = Enum.reduce(agents, 0, fn agent, acc ->
      broadcast_message = %{message | receiver: agent.agent_id}
      case do_route(broadcast_message, state) do
        {:ok, :delivered} -> acc + 1
        _ -> acc
      end
    end)

    # Emit telemetry
    :telemetry.execute(
      [:aiad, :network, :broadcast, :completed],
      %{delivered_count: delivered_count, total_agents: length(agents)},
      %{
        message_id: message.id,
        message_type: message.type,
        sender: message.sender
      }
    )

    new_state = update_in(state.stats.broadcasts, &(&1 + 1))
    {:reply, {:ok, delivered_count}, new_state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    # Add circuit breaker stats
    circuit_breaker_states = :ets.foldl(fn {_id, breaker}, acc ->
      Map.update(acc, breaker.state, 1, &(&1 + 1))
    end, %{}, @circuit_breaker_table)

    enhanced_stats = Map.put(state.stats, :circuit_breaker_states, circuit_breaker_states)
    {:reply, enhanced_stats, state}
  end

  @impl GenServer
  def handle_info(:process_retries, state) do
    # Process pending retries
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    retry_count = :ets.foldl(fn {_msg_id, record}, acc ->
      if record.status == :pending and record.next_retry != nil do
        if DateTime.compare(now, record.next_retry) != :lt do
          # Time to retry
          case Manager.get_agent(record.agent_id) do
            {:ok, agent} ->
              # Attempt delivery
              message = reconstruct_message_from_record(record)
              case deliver_to_agent(agent, message) do
                :ok ->
                  # Mark as delivered
                  :ets.insert(@delivery_tracking_table, {record.message_id, %{record | status: :delivered}})
                  acc + 1

                {:error, _reason} ->
                  # Check if we should retry again
                  max_retries = Protocol.qos_retries(message.priority)
                  if record.attempt < max_retries do
                    # Schedule next retry
                    backoff_ms = Protocol.calculate_backoff(record.attempt + 1)
                    next_retry = DateTime.add(now, div(backoff_ms, 1000), :second)

                    updated_record = %{record |
                      attempt: record.attempt + 1,
                      last_attempt: now,
                      next_retry: next_retry
                    }
                    :ets.insert(@delivery_tracking_table, {record.message_id, updated_record})
                    acc + 1
                  else
                    # Give up
                    :ets.insert(@delivery_tracking_table, {record.message_id, %{record | status: :failed}})
                    acc
                  end
              end

            {:error, :not_found} ->
              # Agent no longer exists, mark as failed
              :ets.insert(@delivery_tracking_table, {record.message_id, %{record | status: :failed}})
              acc
          end
        else
          acc
        end
      else
        acc
      end
    end, 0, @delivery_tracking_table)

    if retry_count > 0 do
      Logger.debug("Processed #{retry_count} retries")
    end

    # Schedule next retry processing
    Process.send_after(self(), :process_retries, :timer.seconds(5))

    new_state = update_in(state.stats.retries_attempted, &(&1 + retry_count))
    {:noreply, new_state}
  end

  ## Private Helpers

  defp do_route(%Protocol.Message{receiver: nil} = message, state) do
    # Broadcast message
    broadcast(message, [])
    {:ok, :delivered}
  end

  defp do_route(%Protocol.Message{receiver: receiver} = message, state) do
    # Get target agent
    case Manager.get_agent(receiver) do
      {:ok, agent} ->
        # Check circuit breaker
        case check_circuit_breaker(agent.agent_id) do
          :closed ->
            # Attempt delivery
            case deliver_to_agent(agent, message) do
              :ok ->
                # Record success
                record_circuit_breaker_success(agent.agent_id)
                {:ok, :delivered}

              {:error, reason} ->
                # Record failure
                record_circuit_breaker_failure(agent.agent_id)

                # Determine if we should retry
                max_retries = Protocol.qos_retries(message.priority)
                if max_retries > 0 do
                  # Queue for retry
                  queue_for_retry(message, agent.agent_id, max_retries)
                  {:ok, :queued}
                else
                  {:error, reason}
                end
            end

          :open ->
            Logger.warning("Circuit breaker open for agent #{agent.agent_id}, queuing message")

            # Queue for retry (circuit breaker will eventually go to half-open)
            max_retries = Protocol.qos_retries(message.priority)
            queue_for_retry(message, agent.agent_id, max_retries)
            {:ok, :queued}

          :half_open ->
            # Try delivery in half-open state
            case deliver_to_agent(agent, message) do
              :ok ->
                record_circuit_breaker_success(agent.agent_id)
                {:ok, :delivered}

              {:error, _reason} ->
                # Failed in half-open, reopen circuit
                trip_circuit_breaker(agent.agent_id)
                max_retries = Protocol.qos_retries(message.priority)
                queue_for_retry(message, agent.agent_id, max_retries)
                {:ok, :queued}
            end
        end

      {:error, :not_found} ->
        Logger.error("Agent not found: #{receiver}")
        {:error, :agent_not_found}
    end
  end

  defp deliver_to_agent(agent, message) do
    # Actual delivery implementation depends on network_address type
    case agent.network_address.type do
      :local ->
        # Local delivery (for MVP, just log)
        Logger.info("Delivering message #{message.id} to local agent #{agent.agent_id}")
        :ok

      :mcp ->
        # MCP delivery (integrate with Blackboard)
        Logger.info("Delivering message #{message.id} to MCP agent #{agent.agent_id}")
        :ok

      :remote ->
        # Remote delivery (future enhancement)
        Logger.info("Delivering message #{message.id} to remote agent #{agent.agent_id}")
        :ok
    end
  rescue
    error ->
      Logger.error("Delivery error: #{inspect(error)}")
      {:error, error}
  end

  defp check_circuit_breaker(agent_id) do
    case :ets.lookup(@circuit_breaker_table, agent_id) do
      [{^agent_id, breaker}] ->
        # Check if we should transition states
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        case breaker.state do
          :open ->
            if breaker.last_failure != nil do
              seconds_since_failure = DateTime.diff(now, breaker.last_failure, :second)
              if seconds_since_failure >= div(breaker.reset_timeout, 1000) do
                # Transition to half-open
                updated_breaker = %{breaker | state: :half_open, success_count: 0}
                :ets.insert(@circuit_breaker_table, {agent_id, updated_breaker})
                :half_open
              else
                :open
              end
            else
              :open
            end

          state ->
            state
        end

      [] ->
        # Initialize circuit breaker for agent
        breaker = %{
          agent_id: agent_id,
          state: :closed,
          failure_count: 0,
          failure_threshold: 5,
          reset_timeout: :timer.seconds(60),
          last_failure: nil,
          success_threshold: 2,
          success_count: 0
        }
        :ets.insert(@circuit_breaker_table, {agent_id, breaker})
        :closed
    end
  end

  defp record_circuit_breaker_failure(agent_id) do
    case :ets.lookup(@circuit_breaker_table, agent_id) do
      [{^agent_id, breaker}] ->
        updated_breaker = %{breaker |
          failure_count: breaker.failure_count + 1,
          last_failure: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Check if we should trip the circuit breaker
        if updated_breaker.failure_count >= breaker.failure_threshold do
          trip_circuit_breaker(agent_id)
        else
          :ets.insert(@circuit_breaker_table, {agent_id, updated_breaker})
        end

      [] ->
        :ok
    end
  end

  defp record_circuit_breaker_success(agent_id) do
    case :ets.lookup(@circuit_breaker_table, agent_id) do
      [{^agent_id, breaker}] ->
        case breaker.state do
          :half_open ->
            # Increment success count
            updated_breaker = %{breaker | success_count: breaker.success_count + 1}

            # Check if we should close the circuit
            if updated_breaker.success_count >= breaker.success_threshold do
              :ets.insert(@circuit_breaker_table, {agent_id, %{updated_breaker |
                state: :closed,
                failure_count: 0,
                success_count: 0
              }})

              Logger.info("Circuit breaker closed for agent #{agent_id}")
            else
              :ets.insert(@circuit_breaker_table, {agent_id, updated_breaker})
            end

          :closed ->
            # Reset failure count on success
            :ets.insert(@circuit_breaker_table, {agent_id, %{breaker | failure_count: 0}})

          :open ->
            :ok
        end

      [] ->
        :ok
    end
  end

  defp trip_circuit_breaker(agent_id) do
    case :ets.lookup(@circuit_breaker_table, agent_id) do
      [{^agent_id, breaker}] ->
        updated_breaker = %{breaker |
          state: :open,
          failure_count: 0,
          last_failure: DateTime.utc_now() |> DateTime.truncate(:second)
        }
        :ets.insert(@circuit_breaker_table, {agent_id, updated_breaker})

        Logger.warning("Circuit breaker opened for agent #{agent_id}")

        # Emit telemetry
        :telemetry.execute(
          [:aiad, :network, :circuit_breaker, :tripped],
          %{},
          %{agent_id: agent_id}
        )

      [] ->
        :ok
    end
  end

  defp queue_for_retry(message, agent_id, max_retries) do
    backoff_ms = Protocol.calculate_backoff(1)
    next_retry = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), div(backoff_ms, 1000), :second)

    record = %{
      message_id: message.id,
      agent_id: agent_id,
      attempt: 1,
      max_attempts: max_retries,
      status: :pending,
      last_attempt: DateTime.utc_now() |> DateTime.truncate(:second),
      next_retry: next_retry
    }

    :ets.insert(@delivery_tracking_table, {message.id, record})

    Logger.debug("Queued message #{message.id} for retry in #{backoff_ms}ms")
  end

  defp reconstruct_message_from_record(_record) do
    # For MVP, this is a placeholder
    # In production, would need to store full message and reconstruct
    %Protocol.Message{
      id: UUID.uuid4(),
      type: :task_request,
      sender: "router.v1",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      priority: :normal,
      payload: %{}
    }
  end
end
