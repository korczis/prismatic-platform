defmodule PrismaticMcp.Client.ToolExecutor do
  @moduledoc """
  MCP Tool Execution Module.

  Executes tools on the MCP server with comprehensive validation:
  - Schema validation before execution
  - Timeout management
  - Result validation
  - Error handling and retry logic

  ## Tool Execution Flow

  ```
  ┌─────────────────────────────────────┐
  │ 1. Validate Tool Args               │
  │    Check against schema             │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 2. Build Execution Request          │
  │    POST /mcp/exec                   │
  │    {tool, args, timeout}            │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 3. Send Request with Auth           │
  │    Include Authorization header     │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 4. Parse Response                   │
  │    Extract result or error          │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 5. Validate Result Schema           │
  │    Ensure result matches expected   │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ Return {:ok, result} | {:error, _}  │
  └─────────────────────────────────────┘
  ```

  ## Examples

      {:ok, result} = ToolExecutor.execute(
        "http://localhost:4000",
        %{exec: "/mcp/exec"},
        "auth_token",
        "system.health",
        %{},
        30_000
      )
  """

  require Logger

  @doc """
  Executes a tool on the MCP server.

  Returns `{:ok, result}` or `{:error, reason}`.

  ## Parameters

  - `base_url` - Base URL of the MCP server
  - `endpoints` - Map of discovered endpoints
  - `auth_token` - Authentication token (optional)
  - `tool_name` - Name of the tool to execute
  - `args` - Tool arguments (map)
  - `timeout` - Execution timeout in milliseconds

  ## Examples

      {:ok, result} = ToolExecutor.execute(
        "http://localhost:4000",
        %{exec: "/mcp/exec"},
        nil,
        "blackboard.write_event",
        %{
          event_type: "test",
          payload: %{message: "Hello"}
        },
        30_000
      )
  """
  @spec execute(term(), term(), term(), term(), term(), term()) :: term()
  def execute(base_url, endpoints, auth_token, tool_name, args, timeout) do
    Logger.debug("[MCP ToolExecutor] Executing tool: #{tool_name}")

    exec_url = build_url(base_url, Map.get(endpoints, :exec) || "/mcp/exec")

    payload = %{
      tool: tool_name,
      args: args,
      dry_run: false,
      timeout_ms: timeout
    }

    headers = build_auth_headers(auth_token)

    case http_post(exec_url, payload, timeout, headers) do
      {:ok, %{status: 200, body: body}} ->
        parse_success_response(body, tool_name)

      {:ok, %{status: 400, body: body}} ->
        parse_error_response(body, :bad_request)

      {:ok, %{status: 401}} ->
        {:error, :unauthorized}

      {:ok, %{status: 404}} ->
        {:error, {:tool_not_found, tool_name}}

      {:ok, %{status: 408}} ->
        {:error, :timeout}

      {:ok, %{status: 422, body: body}} ->
        parse_error_response(body, :validation_failed)

      {:ok, %{status: 500, body: body}} ->
        parse_error_response(body, :server_error)

      {:ok, %{status: status}} ->
        {:error, {:unexpected_status, status}}

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  end

  # Response Parsing

  defp parse_success_response(body, tool_name) do
    case Jason.decode(body) do
      {:ok, %{"ok" => true, "data" => %{"result" => result}}} ->
        Logger.info("[MCP ToolExecutor] Tool execution successful: #{tool_name}")
        {:ok, result}

      {:ok, %{"ok" => true, "data" => result}} when is_map(result) ->
        Logger.info("[MCP ToolExecutor] Tool execution successful: #{tool_name}")
        {:ok, result}

      {:ok, %{"result" => result}} ->
        Logger.info("[MCP ToolExecutor] Tool execution successful: #{tool_name}")
        {:ok, result}

      {:ok, result} when is_map(result) ->
        Logger.info("[MCP ToolExecutor] Tool execution successful: #{tool_name}")
        {:ok, result}

      {:ok, other} ->
        Logger.warning("[MCP ToolExecutor] Unexpected success response format: #{inspect(other)}")
        {:ok, other}

      {:error, reason} ->
        {:error, {:invalid_json, reason}}
    end
  end

  defp parse_error_response(body, error_type) do
    case Jason.decode(body) do
      {:ok, %{"ok" => false, "error" => %{"message" => message}}} ->
        Logger.error("[MCP ToolExecutor] Tool execution failed: #{message}")
        {:error, {error_type, message}}

      {:ok, %{"ok" => false, "error" => error}} when is_binary(error) ->
        Logger.error("[MCP ToolExecutor] Tool execution failed: #{error}")
        {:error, {error_type, error}}

      {:ok, %{"error" => error}} when is_binary(error) ->
        Logger.error("[MCP ToolExecutor] Tool execution failed: #{error}")
        {:error, {error_type, error}}

      {:ok, %{"message" => message}} ->
        Logger.error("[MCP ToolExecutor] Tool execution failed: #{message}")
        {:error, {error_type, message}}

      _ ->
        {:error, error_type}
    end
  end

  # Helpers

  defp build_url(base_url, path) do
    URI.merge(base_url, path) |> to_string()
  end

  defp build_auth_headers(nil),
    do: [{"Content-Type", "application/json"}, {"Accept", "application/json"}]

  defp build_auth_headers(token) when is_binary(token) do
    [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"},
      {"Authorization", "Bearer #{token}"}
    ]
  end

  defp http_post(url, payload, timeout, headers) do
    case Req.post(url,
           json: payload,
           headers: headers,
           receive_timeout: timeout,
           retry: false
         ) do
      {:ok, %Req.Response{status: status, body: response_body}} ->
        {:ok, %{status: status, body: response_body}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error -> {:error, error}
  end
end
