# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAgents.Protocol do
  @moduledoc """
  Standardized agent communication protocol for the Prismatic Platform.

  This module provides the primary interface for creating, encoding, decoding,
  and validating messages exchanged between agents and the orchestrator.

  ## Protocol Overview

  The Agent Communication Protocol defines a standardized message format for
  all inter-agent and agent-orchestrator communication:

  ```
  +-----------------+     +-------------------+     +-----------------+
  |   Orchestrator  | <-> |    Protocol       | <-> |     Agent       |
  |                 |     |  (encode/decode)  |     |                 |
  +-----------------+     +-------------------+     +-----------------+
         |                        |                        |
         v                        v                        v
    Commands               Message Struct            Responses
    Events                 Validation               Heartbeats
  ```

  ## Message Types

  | Type        | Direction           | Purpose                              |
  |-------------|---------------------|--------------------------------------|
  | `:command`  | Orchestrator->Agent | Task execution request               |
  | `:response` | Agent->Orchestrator | Task execution result                |
  | `:event`    | Any->Any            | Async notification (state, errors)   |
  | `:heartbeat`| Agent->Orchestrator | Health/liveness signal               |

  ## Quick Start

      alias PrismaticAgents.Protocol

      # Create a command
      cmd = Protocol.command("agent-123", :analyze, %{target: "example.com"}) # REAL:DOCTEST_OK - documentation/test example

      # Encode for transport
      {:ok, json} = Protocol.encode(cmd)

      # Decode received message
      {:ok, msg} = Protocol.decode(json)

      # Create response
      resp = Protocol.response(cmd.id, :ok, %{findings: []})

  ## Request/Response Pattern

      # Orchestrator sends command
      cmd = Protocol.command("agent-id", :execute_task, %{data: "..."})
      {:ok, json} = Protocol.encode(cmd)
      send_to_agent(json)

      # Agent receives, processes, responds
      {:ok, cmd} = Protocol.decode(received_json)
      result = process_command(cmd)
      resp = Protocol.response(cmd.id, :ok, result)
      {:ok, resp_json} = Protocol.encode(resp)
      send_to_orchestrator(resp_json)

      # Orchestrator correlates response
      {:ok, resp} = Protocol.decode(resp_json)
      original_cmd_id = resp.correlation_id  # Matches cmd.id

  ## Event Broadcasting

      # Agent emits state change event
      evt = Protocol.event(:state_changed, "agent-123", %{from: :idle, to: :busy})
      broadcast_event(evt)

      # Listener receives and handles
      case evt.payload.event_type do
        :state_changed -> handle_state_change(evt)
        :error -> handle_error(evt)
        _ -> :ignore
      end

  ## Health Monitoring

      # Agent sends periodic heartbeat
      metrics = %{cpu: 45.2, memory_mb: 128, queue_depth: 3}
      hb = Protocol.heartbeat("agent-123", :healthy, metrics)
      send_heartbeat(hb)

      # Monitor checks heartbeat age
      if Protocol.age_ms(hb) > 90_000 do
        mark_agent_stale("agent-123")
      end

  ## Protocol Guarantees

  - **Message IDs**: UUID-based, prefixed with "msg-" for identification
  - **Timestamps**: Microsecond precision, UTC timezone
  - **Correlation**: Response messages reference original command ID
  - **Validation**: Structural and type validation for all messages
  - **Serialization**: JSON encoding with atom-safe deserialization

  ## Integration

  This protocol integrates with:

  - `PrismaticAgents.Coordination.Orchestrator` - Uses protocol for coordination
  - `PrismaticAgents.Runtime.Agent` - Implements protocol message handling
  - `PrismaticAgents.Health.Monitor` - Processes heartbeat messages
  - `Prismatic.MCP.Blackboard` - Stores protocol messages for coordination
  """

  alias PrismaticAgents.Protocol.Message

  # Re-export Message type
  @type message :: Message.t()
  @type message_type :: Message.message_type()
  @type message_status :: Message.message_status()

  @doc """
  Creates a new protocol message.

  Delegates to `PrismaticAgents.Protocol.Message.new/3`.

  ## Examples

      iex> msg = Protocol.new(:command, %{action: :start})
      iex> msg.type
      :command

  """
  @spec new(message_type(), map(), keyword()) :: message()
  defdelegate new(type, payload, opts \\ []), to: Message

  @doc """
  Creates a command message for agent task execution.

  ## Parameters

  - `agent_id` - Target agent identifier
  - `action` - Action atom to execute
  - `params` - Action parameters map
  - `opts` - Optional keyword list:
    - `:priority` - Task priority (`:critical`, `:high`, `:normal`, `:low`)
    - `:timeout` - Execution timeout in milliseconds
    - `:metadata` - Additional context map

  ## Examples

      iex> cmd = Protocol.command("osint-agent", :analyze, %{target: "example.com"})
      iex> cmd.type
      :command
      iex> cmd.payload.action
      :analyze

      iex> cmd = Protocol.command("agent", :task, %{}, priority: :critical, timeout: 60_000)
      iex> cmd.payload.priority
      :critical

  """
  @spec command(String.t(), atom(), map(), keyword()) :: message()
  defdelegate command(agent_id, action, params, opts \\ []), to: Message

  @doc """
  Creates a response message for a previous command.

  The `correlation_id` links this response to the original command,
  enabling request/response tracking.

  ## Parameters

  - `correlation_id` - ID of the original command message
  - `status` - Response status (`:ok`, `:error`, `:timeout`, `:rejected`)
  - `result` - Result data or error information
  - `opts` - Optional keyword list:
    - `:duration_ms` - Execution duration in milliseconds
    - `:metadata` - Additional context map

  ## Examples

      iex> resp = Protocol.response("msg-123", :ok, %{findings: []})
      iex> resp.correlation_id
      "msg-123"

      iex> err = Protocol.response("msg-456", :error, {:validation_failed, "Invalid input"})
      iex> err.payload.status
      :error

  """
  @spec response(String.t(), message_status(), term(), keyword()) :: message()
  defdelegate response(correlation_id, status, result, opts \\ []), to: Message

  @doc """
  Creates an event message for asynchronous notifications.

  Events are used for broadcasting state changes, errors, progress updates,
  and other asynchronous notifications.

  ## Parameters

  - `event_type` - Type of event atom
  - `source` - Source identifier (agent_id, orchestrator_id, etc.)
  - `data` - Event-specific data map
  - `opts` - Optional keyword list:
    - `:severity` - Event severity (`:info`, `:warning`, `:error`, `:critical`)
    - `:metadata` - Additional context map

  ## Event Types

  Common event types include:

  - `:state_changed` - Agent state transition
  - `:task_started` - Task execution began
  - `:task_completed` - Task execution finished
  - `:task_failed` - Task execution failed
  - `:error` - Error occurred
  - `:warning` - Warning condition detected
  - `:metric` - Metric/telemetry data
  - `:discovery` - Agent discovery event

  ## Examples

      iex> evt = Protocol.event(:state_changed, "agent-123", %{from: :idle, to: :busy})
      iex> evt.payload.event_type
      :state_changed

      iex> err_evt = Protocol.event(:error, "agent-456", %{reason: "Connection lost"}, severity: :critical)
      iex> err_evt.payload.severity
      :critical

  """
  @spec event(atom(), String.t(), map(), keyword()) :: message()
  defdelegate event(event_type, source, data, opts \\ []), to: Message

  @doc """
  Creates a heartbeat message for agent health monitoring.

  Heartbeats should be sent periodically by agents to indicate liveness
  and report health metrics.

  ## Parameters

  - `agent_id` - Agent identifier
  - `status` - Health status (`:healthy`, `:degraded`, `:unhealthy`)
  - `metrics` - Health metrics map (cpu, memory, queue depth, etc.)
  - `opts` - Optional keyword list:
    - `:uptime_ms` - Agent uptime in milliseconds
    - `:task_count` - Total tasks executed
    - `:metadata` - Additional context map

  ## Examples

      iex> hb = Protocol.heartbeat("agent-123", :healthy, %{cpu: 45, memory_mb: 128})
      iex> hb.type
      :heartbeat

  """
  @spec heartbeat(String.t(), atom(), map(), keyword()) :: message()
  defdelegate heartbeat(agent_id, status, metrics, opts \\ []), to: Message

  @doc """
  Encodes a message to JSON binary format for transport.

  ## Examples

      iex> msg = Protocol.command("agent", :test, %{})
      iex> {:ok, json} = Protocol.encode(msg)
      iex> is_binary(json)
      true

  """
  @spec encode(message()) :: {:ok, binary()} | {:error, term()}
  defdelegate encode(message), to: Message

  @doc """
  Encodes a message to JSON binary, raising on error.

  ## Examples

      iex> msg = Protocol.command("agent", :test, %{})
      iex> json = Protocol.encode!(msg)
      iex> is_binary(json)
      true

  """
  @spec encode!(message()) :: binary()
  defdelegate encode!(message), to: Message

  @doc """
  Decodes a JSON binary to a Message struct.

  ## Examples

      iex> json = Protocol.encode!(Protocol.new(:command, %{action: :test, agent_id: "a"}))
      iex> {:ok, msg} = Protocol.decode(json)
      iex> msg.type
      :command

  """
  @spec decode(binary()) :: {:ok, message()} | {:error, term()}
  defdelegate decode(binary), to: Message

  @doc """
  Decodes a JSON binary to a Message struct, raising on error.
  """
  @spec decode!(binary()) :: message()
  defdelegate decode!(binary), to: Message

  @doc """
  Validates a message structure.

  Returns `:ok` if valid, or `{:error, reasons}` with a list of validation errors.

  ## Examples

      iex> msg = Protocol.command("agent", :test, %{})
      iex> Protocol.validate(msg)
      :ok

  """
  @spec validate(message()) :: :ok | {:error, [String.t()]}
  defdelegate validate(message), to: Message

  @doc """
  Checks if message is a command type.
  """
  @spec command?(message()) :: boolean()
  defdelegate command?(message), to: Message

  @doc """
  Checks if message is a response type.
  """
  @spec response?(message()) :: boolean()
  defdelegate response?(message), to: Message

  @doc """
  Checks if message is an event type.
  """
  @spec event?(message()) :: boolean()
  defdelegate event?(message), to: Message

  @doc """
  Checks if message is a heartbeat type.
  """
  @spec heartbeat?(message()) :: boolean()
  defdelegate heartbeat?(message), to: Message

  @doc """
  Extracts the agent ID from a message payload.
  """
  @spec get_agent_id(message()) :: String.t() | nil
  defdelegate get_agent_id(message), to: Message

  @doc """
  Checks if a response message indicates success.
  """
  @spec success?(message()) :: boolean()
  defdelegate success?(message), to: Message

  @doc """
  Gets the message age in milliseconds since creation.
  """
  @spec age_ms(message()) :: integer()
  defdelegate age_ms(message), to: Message

  # Batch Operations

  @doc """
  Encodes multiple messages to a JSON array.

  ## Examples

      iex> msgs = [Protocol.command("a1", :test, %{}), Protocol.command("a2", :test, %{})]
      iex> {:ok, json} = Protocol.encode_batch(msgs)
      iex> is_binary(json)
      true

  """
  @spec encode_batch([message()]) :: {:ok, binary()} | {:error, term()}
  def encode_batch(messages) when is_list(messages) do
    messages
    |> Enum.map(&message_to_map/1)
    |> Jason.encode()
  end

  @doc """
  Decodes a JSON array to a list of Message structs.
  """
  @spec decode_batch(binary()) :: {:ok, [message()]} | {:error, term()}
  def decode_batch(binary) when is_binary(binary) do
    with {:ok, list} when is_list(list) <- Jason.decode(binary) do
      results =
        Enum.reduce_while(list, {:ok, []}, fn map, {:ok, acc} ->
          case map_to_message(map) do
            {:ok, msg} -> {:cont, {:ok, [msg | acc]}}
            error -> {:halt, error}
          end
        end)

      case results do
        {:ok, msgs} -> {:ok, Enum.reverse(msgs)}
        error -> error
      end
    end
  end

  # Correlation Helpers

  @doc """
  Creates a response for a given command message.

  This is a convenience function that extracts the command ID
  and creates a properly correlated response.

  ## Examples

      iex> cmd = Protocol.command("agent", :test, %{})
      iex> resp = Protocol.respond_to(cmd, :ok, %{result: "done"})
      iex> resp.correlation_id == cmd.id
      true

  """
  @spec respond_to(message(), message_status(), term(), keyword()) :: message()
  def respond_to(%Message{id: command_id}, status, result, opts \\ []) do
    response(command_id, status, result, opts)
  end

  @doc """
  Checks if a response correlates to a specific command.

  ## Examples

      iex> cmd = Protocol.command("agent", :test, %{})
      iex> resp = Protocol.respond_to(cmd, :ok, %{})
      iex> Protocol.correlates?(cmd, resp)
      true

  """
  @spec correlates?(message(), message()) :: boolean()
  def correlates?(%Message{id: cmd_id}, %Message{correlation_id: corr_id}) do
    cmd_id == corr_id
  end

  # Protocol Version

  @protocol_version "1.0.0"

  @doc """
  Returns the protocol version string.
  """
  @spec version() :: String.t()
  def version, do: @protocol_version

  # Private Helpers

  defp message_to_map(%Message{} = msg) do
    %{
      id: msg.id,
      type: Atom.to_string(msg.type),
      payload: msg.payload,
      timestamp: DateTime.to_iso8601(msg.timestamp),
      correlation_id: msg.correlation_id,
      metadata: msg.metadata
    }
  end

  defp map_to_message(map) do
    Message.decode(Jason.encode!(map))
  end
end
