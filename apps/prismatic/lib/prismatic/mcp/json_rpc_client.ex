defmodule Prismatic.MCP.JsonRpcClient do
  @moduledoc """
  MCP JSON-RPC Client - JSON-RPC 2.0 client for MCP server communication.

  Provides comprehensive JSON-RPC 2.0 client functionality for:
  - Tool execution with timeout handling
  - Session context management
  - Execution history tracking
  - Event streaming subscription
  - Artifact storage and retrieval

  ## JSON-RPC 2.0 Protocol

  All requests follow the JSON-RPC 2.0 specification:

      {
        "jsonrpc": "2.0",
        "id": <request_id>,
        "method": "<method_name>",
        "params": <params_object>
      }

  ## Usage

      # Execute tool
      {:ok, result} = Client.execute_tool("system.health", %{})

      # Execute with session context
      {:ok, result} = Client.execute_tool("blackboard.get", %{
        frame: "agents",
        key: "agent-123"
      }, session_id: "session_abc")

      # Execute with timeout
      {:ok, result} = Client.execute_tool("long_running_task", %{},
        timeout: 60_000
      )
  """

  require Logger

  alias Prismatic.MCP.Session

  # 30 seconds
  @default_timeout 30_000
  # 5 minutes
  @max_timeout 300_000

  ## Public API

  @doc """
  Execute a tool via JSON-RPC 2.0.

  ## Parameters
  - `tool_name` - Tool identifier (e.g., "system.health", "blackboard.get")
  - `params` - Tool parameters as a map
  - `opts` - Options:
    - `:session_id` - Associate execution with session
    - `:timeout` - Execution timeout in milliseconds
    - `:async` - Execute asynchronously (returns execution ID)

  ## Returns
  - `{:ok, result}` - Tool executed successfully
  - `{:error, reason}` - Execution failed

  ## Examples

      # Simple synchronous execution
      {:ok, health} = Client.execute_tool("system.health", %{})

      # With session context
      {:ok, data} = Client.execute_tool("blackboard.get", %{
        frame: "agents",
        key: "task-123"
      }, session_id: "session_abc")

      # Async execution
      {:ok, exec_id} = Client.execute_tool("slow_task", %{
        data: large_dataset
      }, async: true, timeout: 120_000)
  """
  @spec execute_tool(String.t(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  def execute_tool(tool_name, params, opts \\ []) do
    session_id = Keyword.get(opts, :session_id)
    timeout = Keyword.get(opts, :timeout, @default_timeout) |> min(@max_timeout)
    async = Keyword.get(opts, :async, false)

    # Touch session if provided
    if session_id, do: Session.touch(session_id)

    execution_id = generate_execution_id()

    # Build JSON-RPC request
    request = build_jsonrpc_request(tool_name, params, execution_id)

    # Execute based on mode
    result =
      if async do
        execute_async(request, timeout, execution_id)
      else
        execute_sync(request, timeout)
      end

    # Add to session history if session provided
    if session_id && !async do
      Session.add_execution(session_id, execution_id, tool_name, result)
    end

    result
  end

  @doc """
  Get execution history for a session.

  ## Examples

      {:ok, history} = Client.get_execution_history("session_abc")
      # => [
      #      %{id: "exec_1", tool: "system.health", result: {:ok, ...}, timestamp: ...},
      #      ...
      #    ]
  """
  @spec get_execution_history(String.t()) :: {:ok, [map()]} | {:error, :not_found}
  def get_execution_history(session_id) do
    case Session.get(session_id) do
      {:ok, session} -> {:ok, session.executions}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Subscribe to MCP event stream.

  ## Parameters
  - `topics` - List of topics to subscribe to (e.g., ["mcp:system", "mcp:agents"])
  - `callback` - Function to call on each event
  - `opts` - Options:
    - `:session_id` - Associate subscription with session
    - `:filter` - Event filter criteria

  ## Returns
  - `{:ok, subscription_ref}` - Subscription active
  - `{:error, reason}` - Subscription failed

  ## Examples

      {:ok, ref} = Client.subscribe_events(
        ["mcp:system", "mcp:agents"],
        fn event -> IO.inspect(event, label: "MCP Event") end
      )
  """
  @spec subscribe_events([String.t()], function(), keyword()) ::
          {:ok, reference()} | {:error, term()}
  def subscribe_events(topics, callback, opts \\ [])
      when is_list(topics) and is_function(callback) do
    session_id = Keyword.get(opts, :session_id)

    # Touch session if provided
    if session_id, do: Session.touch(session_id)

    # Subscribe to Phoenix.PubSub topics
    subscription_ref = make_ref()

    Enum.each(topics, fn topic ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end)

    # Store subscription metadata
    if session_id do
      Session.update_context(session_id, %{
        subscriptions: [subscription_ref | get_session_subscriptions(session_id)]
      })
    end

    emit_telemetry(:event_subscription_created, %{
      topics: topics,
      session_id: session_id
    })

    {:ok, subscription_ref}
  end

  @doc """
  Unsubscribe from event stream.

  ## Examples

      Client.unsubscribe_events(subscription_ref)
  """
  @spec unsubscribe_events(reference()) :: :ok
  def unsubscribe_events(subscription_ref) do
    # Note: Phoenix.PubSub automatically handles unsubscribe on process termination
    # This is mainly for metadata cleanup

    emit_telemetry(:event_subscription_removed, %{
      subscription_ref: subscription_ref
    })

    :ok
  end

  @doc """
  Store artifact (execution result, file, etc.) for later retrieval.

  ## Examples

      {:ok, artifact_id} = Client.store_artifact(%{
        type: "execution_result",
        tool: "system.health",
        data: health_data,
        session_id: "session_abc"
      })
  """
  @spec store_artifact(map()) :: {:ok, String.t()} | {:error, term()}
  def store_artifact(artifact) do
    artifact_id = generate_artifact_id()

    # Store in Blackboard for persistence
    artifact_data =
      Map.merge(artifact, %{
        id: artifact_id,
        stored_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    case PrismaticKernel.MCPSafe.blackboard_put("artifacts", artifact_id, artifact_data) do
      {:ok, _} ->
        emit_telemetry(:artifact_stored, %{artifact_id: artifact_id})
        {:ok, artifact_id}

      {:error, :mcp_disabled} ->
        Logger.debug("[JsonRpcClient] MCP disabled, artifact storage unavailable")
        {:error, :mcp_disabled}

      {:error, :blackboard_not_running} ->
        Logger.debug("[JsonRpcClient] MCP Blackboard not running, artifact storage unavailable")
        {:error, :blackboard_not_running}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Retrieve stored artifact.

  ## Examples

      {:ok, artifact} = Client.get_artifact("artifact_abc123")
  """
  @spec get_artifact(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_artifact(artifact_id) do
    case PrismaticKernel.MCPSafe.blackboard_get("artifacts", artifact_id) do
      {:ok, blackboard_message} ->
        # Extract artifact data from blackboard message value
        {:ok, blackboard_message.value}

      {:error, :mcp_disabled} ->
        Logger.debug("[JsonRpcClient] MCP disabled, artifact retrieval unavailable")
        {:error, :mcp_disabled}

      {:error, :blackboard_not_running} ->
        Logger.debug("[JsonRpcClient] MCP Blackboard not running, artifact retrieval unavailable")
        {:error, :blackboard_not_running}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List artifacts for a session.

  ## Examples

      {:ok, artifacts} = Client.list_session_artifacts("session_abc")
  """
  @spec list_session_artifacts(String.t()) :: {:ok, [map()]}
  def list_session_artifacts(session_id) do
    # Query Blackboard for artifacts with matching session_id
    case PrismaticKernel.MCPSafe.blackboard_query("artifacts", %{tags: [session_id], limit: 100}) do
      {:ok, blackboard_messages} ->
        # Extract artifact data from blackboard messages
        artifacts = Enum.map(blackboard_messages, & &1.value)
        {:ok, artifacts}

      {:error, :mcp_disabled} ->
        Logger.debug("[JsonRpcClient] MCP disabled, artifact listing unavailable")
        {:ok, []}

      {:error, :blackboard_not_running} ->
        Logger.debug("[JsonRpcClient] MCP Blackboard not running, artifact listing unavailable")
        {:ok, []}

      {:error, reason} ->
        Logger.warning("[JsonRpcClient] Failed to list session artifacts: #{inspect(reason)}")
        {:ok, []}
    end
  end

  ## Private Functions

  defp build_jsonrpc_request(method, params, id) do
    %{
      "jsonrpc" => "2.0",
      "id" => id,
      "method" => method,
      "params" => params
    }
  end

  defp execute_sync(request, timeout) do
    # Execute via internal MCP.Server
    case execute_via_server(request, timeout) do
      {:ok, response} ->
        parse_jsonrpc_response(response)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_async(request, timeout, execution_id) do
    # Spawn async task
    task =
      Task.async(fn ->
        execute_via_server(request, timeout)
      end)

    # Return execution ID immediately
    emit_telemetry(:async_execution_started, %{execution_id: execution_id})

    {:ok, %{execution_id: execution_id, task_ref: task.ref}}
  end

  defp execute_via_server(request, timeout) do
    # Execute via MCP.Server with timeout
    # Note: Server.handle_request expects a map, not JSON string
    try do
      # Use Task with timeout
      task =
        Task.async(fn ->
          Prismatic.MCP.Server.handle_request(request)
        end)

      case Task.yield(task, timeout) || Task.shutdown(task) do
        {:ok, response} when is_map(response) ->
          {:ok, response}

        nil ->
          {:error, :timeout}

        {:exit, reason} ->
          {:error, {:execution_failed, reason}}
      end
    rescue
      error ->
        {:error, {:exception, error}}
    end
  end

  defp parse_jsonrpc_response(%{"result" => result}) do
    {:ok, result}
  end

  defp parse_jsonrpc_response(%{"error" => error}) do
    {:error,
     %{
       code: error["code"],
       message: error["message"],
       data: error["data"]
     }}
  end

  defp parse_jsonrpc_response(response) do
    {:error, {:invalid_response, response}}
  end

  defp generate_execution_id do
    "exec_" <> (12 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp generate_artifact_id do
    "artifact_" <> (16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp get_session_subscriptions(session_id) do
    case Session.get(session_id) do
      {:ok, session} -> Map.get(session.context, :subscriptions, [])
      {:error, _} -> []
    end
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :mcp, :client, event],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end
end
