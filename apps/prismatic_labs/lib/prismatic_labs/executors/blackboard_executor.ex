defmodule PrismaticLabs.Executors.BlackboardExecutor do
  @moduledoc """
  Executor for blackboard-based lab sessions.

  Supports:
  - Shared memory coordination
  - Multi-agent communication
  - Event-driven updates
  - State synchronization
  """

  require Logger

  @doc """
  Main execution loop for blackboard sandbox.
  """
  def run_loop(config) do
    Logger.info("Starting blackboard executor for session #{config.session_id}")

    # Initialize blackboard state
    state = %{
      session_id: config.session_id,
      config: config.config,
      blackboard: %{},
      agents: %{},
      events: []
    }

    execution_loop(state)
  end

  @doc """
  Executes blackboard operations.
  """
  def execute(input_data, _config) do
    case Map.get(input_data, "operation") do
      "read" ->
        execute_read(input_data)

      "write" ->
        execute_write(input_data)

      "subscribe" ->
        execute_subscribe(input_data)

      "notify" ->
        execute_notify(input_data)

      unknown ->
        {:error, "Unsupported blackboard operation: #{unknown}"}
    end
  end

  # Private functions

  defp execution_loop(state) do
    receive do
      {:execute, execution} ->
        case execute(execution.input_data, state.config) do
          {:ok, result} ->
            updated_state = apply_blackboard_operation(state, execution, result)
            send(execution.reply_to, {:execution_result, {:ok, result}})
            execution_loop(updated_state)

          {:error, reason} ->
            send(execution.reply_to, {:execution_result, {:error, reason}})
            execution_loop(state)
        end

      {:blackboard_event, event} ->
        updated_state = handle_blackboard_event(state, event)
        execution_loop(updated_state)

      :terminate ->
        Logger.info("Terminating blackboard executor for session #{state.session_id}")
        :ok

      unknown ->
        Logger.warning("Unknown message in blackboard executor: #{inspect(unknown)}")
        execution_loop(state)
    end
  end

  defp execute_read(input_data) do
    key = Map.get(input_data, "key")
    pattern = Map.get(input_data, "pattern")

    cond do
      key ->
        # Read specific key
        {:ok,
         %{
           "operation" => "read",
           "key" => key,
           "value" => get_blackboard_value(key),
           "timestamp" => DateTime.utc_now()
         }}

      pattern ->
        # Read by pattern
        {:ok,
         %{
           "operation" => "read",
           "pattern" => pattern,
           "matches" => find_blackboard_matches(pattern),
           "timestamp" => DateTime.utc_now()
         }}

      true ->
        {:error, "Read operation requires either 'key' or 'pattern'"}
    end
  end

  defp execute_write(input_data) do
    key = Map.get(input_data, "key")
    value = Map.get(input_data, "value")
    metadata = Map.get(input_data, "metadata", %{})

    if key do
      {:ok,
       %{
         "operation" => "write",
         "key" => key,
         "value" => value,
         "metadata" => metadata,
         "timestamp" => DateTime.utc_now(),
         "success" => true
       }}
    else
      {:error, "Write operation requires 'key'"}
    end
  end

  defp execute_subscribe(input_data) do
    pattern = Map.get(input_data, "pattern")
    agent_id = Map.get(input_data, "agent_id")

    if pattern and agent_id do
      {:ok,
       %{
         "operation" => "subscribe",
         "pattern" => pattern,
         "agent_id" => agent_id,
         "timestamp" => DateTime.utc_now(),
         "subscription_id" => generate_subscription_id()
       }}
    else
      {:error, "Subscribe operation requires 'pattern' and 'agent_id'"}
    end
  end

  defp execute_notify(input_data) do
    event_type = Map.get(input_data, "event_type")
    data = Map.get(input_data, "data", %{})
    targets = Map.get(input_data, "targets", "all")

    if event_type do
      {:ok,
       %{
         "operation" => "notify",
         "event_type" => event_type,
         "data" => data,
         "targets" => targets,
         "timestamp" => DateTime.utc_now(),
         "event_id" => generate_event_id()
       }}
    else
      {:error, "Notify operation requires 'event_type'"}
    end
  end

  defp apply_blackboard_operation(state, execution, result) do
    case result do
      %{"operation" => "write", "key" => key, "value" => value, "metadata" => metadata} ->
        # Update blackboard
        blackboard_entry = %{
          value: value,
          metadata: metadata,
          updated_at: DateTime.utc_now(),
          updated_by: execution.id
        }

        new_blackboard = Map.put(state.blackboard, key, blackboard_entry)

        # Create event
        event = %{
          type: :blackboard_write,
          key: key,
          value: value,
          timestamp: DateTime.utc_now(),
          execution_id: execution.id
        }

        %{
          state
          | blackboard: new_blackboard,
            # Keep last 100 events
            events: [event | Enum.take(state.events, 99)]
        }

      %{"operation" => "subscribe", "pattern" => pattern, "agent_id" => agent_id} ->
        # Add agent subscription
        agent_info = Map.get(state.agents, agent_id, %{subscriptions: []})
        new_subscriptions = [pattern | agent_info.subscriptions]
        updated_agent = %{agent_info | subscriptions: new_subscriptions}

        %{
          state
          | agents: Map.put(state.agents, agent_id, updated_agent)
        }

      %{"operation" => "notify", "event_type" => event_type, "data" => data} ->
        # Broadcast notification
        event = %{
          type: :notification,
          event_type: event_type,
          data: data,
          timestamp: DateTime.utc_now(),
          execution_id: execution.id
        }

        %{
          state
          | events: [event | Enum.take(state.events, 99)]
        }

      _ ->
        # No state change for read operations
        state
    end
  end

  defp handle_blackboard_event(state, event) do
    Logger.debug("Handling blackboard event: #{inspect(event)}")

    # In a full implementation, this would notify subscribed agents
    # and trigger any registered callbacks

    event_entry = %{
      type: :external_event,
      data: event,
      timestamp: DateTime.utc_now()
    }

    %{
      state
      | events: [event_entry | Enum.take(state.events, 99)]
    }
  end

  defp get_blackboard_value(key) do
    # In demo mode, return mock data
    case key do
      "system.status" -> "active"
      "agents.count" -> 3
      "last_update" -> DateTime.utc_now()
      _ -> nil
    end
  end

  defp find_blackboard_matches(pattern) do
    # Simple pattern matching for demo
    case pattern do
      "system.*" ->
        [
          {"system.status", "active"},
          {"system.uptime", "1h 23m"},
          {"system.version", "1.0.0"}
        ]

      "agents.*" ->
        [
          {"agents.count", 3},
          {"agents.active", 2},
          {"agents.last_seen", DateTime.utc_now()}
        ]

      _ ->
        []
    end
  end

  defp generate_subscription_id do
    "sub_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_event_id do
    "evt_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
