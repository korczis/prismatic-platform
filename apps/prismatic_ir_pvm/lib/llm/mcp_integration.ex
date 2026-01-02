defmodule LLM.MCPIntegration do
  @moduledoc """
  Integration layer between IR/PVM and MCP servers.

  Handles:
  - Tool discovery and selection from MCP servers
  - Input/output transformation between IR and MCP formats
  - Error handling and retry logic
  - Health checks and failover

  ## Architecture

  IR Node (with MCP tags)
      ↓
  PVM Executor detects MCP-tagged node
      ↓
  MCP Integration Layer
      ├── Tool Discovery (find MCP server for operation)
      ├── Input Transformation (IR inputs → MCP parameters)
      ├── Tool Invocation (call MCP server)
      ├── Output Transformation (MCP response → IR outputs)
      └── Error Handling (retry, fallback, logging)
      ↓
  PVM Runtime (continue execution)

  ## Tag Format

  MCP nodes must include specific tags to identify server and tool:
  - `mcp:[server-name]` - Which MCP server to use
  - `tool:[tool-name]` - Which tool to invoke
  - `server:[endpoint]` - Server URL (optional, uses registry default)

  ## Example

      node = %IR.Node{
        id: "n1",
        kind: :mcp_call,
        op: "compilation_status",
        tags: [
          "mcp:prismatic-mcp",
          "tool:compilation_status",
          "server:http://localhost:4000/mcp"
        ],
        inputs: ["input_ref"],
        outputs: ["o1"]
      }

      inputs = %{"project_path" => "/path/to/project"}
      {:ok, outputs} = LLM.MCPIntegration.execute(node, inputs)
  """

  require Logger

  @type mcp_result :: %{
          result: term(),
          node_id: String.t(),
          server: String.t(),
          tool: String.t(),
          duration_ms: non_neg_integer()
        }

  @doc """
  Execute an MCP tool call from an IR node.

  ## Parameters
  - `node` - IR.Node with MCP tags specifying server and tool
  - `inputs` - Map of input values from runtime

  ## Returns
  - `{:ok, outputs}` - Map of output values to store in runtime
  - `{:error, reason}` - Error message if execution fails
  """
  @spec execute(IR.Node.t(), map()) :: {:ok, mcp_result()} | {:error, String.t()}
  @doc """
  Executes execute.

    iex> LLM.MCPIntegration.execute(arg_1, arg_1)
    result

    iex> LLM.MCPIntegration.execute(arg_2, arg_2)
    result

    iex> LLM.MCPIntegration.execute(arg_3, arg_3)
    result
  """
  def execute(node, inputs) do
    Logger.debug("MCP Integration: Executing node #{node.id}")

    with {:ok, server_name} <- extract_server_name(node),
         {:ok, tool_name} <- extract_tool_name(node),
         {:ok, server_endpoint} <- lookup_server_endpoint(server_name, node),
         {:ok, tool_params} <- transform_inputs(inputs, tool_name),
         {:ok, response} <- invoke_tool(server_endpoint, tool_name, tool_params, node),
         {:ok, outputs} <- transform_outputs(response, node, server_name, tool_name) do
      {:ok, outputs}
    else
      {:error, reason} -> handle_error(node, reason)
    end
  end

  @doc """
  Extract MCP server name from node tags.

  Returns `{:ok, server_name}` if found, or `{:error, reason}` if missing or invalid.
  """
  @spec extract_server_name(IR.Node.t()) :: {:ok, String.t()} | {:error, String.t()}
  @doc """
  Executes extract server name.

    iex> LLM.MCPIntegration.extract_server_name(%IR.Node{})
    result

    iex> LLM.MCPIntegration.extract_server_name(%IR.Node{})
    result

    iex> LLM.MCPIntegration.extract_server_name(%IR.Node{})
    result
  """
  def extract_server_name(%IR.Node{tags: tags}) do
    case Enum.find(tags, &String.starts_with?(&1, "mcp:")) do
      "mcp:" <> server_name when server_name != "" ->
        {:ok, server_name}

      nil ->
        {:error, "No MCP server specified in tags"}

      _ ->
        {:error, "Invalid MCP server tag format"}
    end
  end

  @doc """
  Extract tool name from node tags.

  Returns `{:ok, tool_name}` if found, or `{:error, reason}` if missing or invalid.
  """
  @spec extract_tool_name(IR.Node.t()) :: {:ok, String.t()} | {:error, String.t()}
  @doc """
  Executes extract tool name.

    iex> LLM.MCPIntegration.extract_tool_name(%IR.Node{})
    result

    iex> LLM.MCPIntegration.extract_tool_name(%IR.Node{})
    result

    iex> LLM.MCPIntegration.extract_tool_name(%IR.Node{})
    result
  """
  def extract_tool_name(%IR.Node{tags: tags}) do
    case Enum.find(tags, &String.starts_with?(&1, "tool:")) do
      "tool:" <> tool_name when tool_name != "" ->
        {:ok, tool_name}

      nil ->
        {:error, "No MCP tool specified in tags"}

      _ ->
        {:error, "Invalid tool tag format"}
    end
  end

  # Lookup server endpoint from MCP registry.
  # First checks for explicit `server:` tag in node, then falls back to registry lookup.
  @spec lookup_server_endpoint(String.t(), IR.Node.t()) ::
          {:ok, String.t()} | {:error, String.t()}
  defp lookup_server_endpoint(server_name, node) do
    # First check for explicit server URL in tags
    case extract_server_url(node) do
      {:ok, url} ->
        {:ok, url}

      :error ->
        # Fall back to registry lookup
        case LLM.MCPRegistry.lookup(server_name) do
          {:ok, config} ->
            get_server_url(config)

          :error ->
            {:error, "MCP server '#{server_name}' not found in registry"}
        end
    end
  end

  # Extract explicit server URL from tags
  defp extract_server_url(%IR.Node{tags: tags}) do
    case Enum.find(tags, &String.starts_with?(&1, "server:")) do
      "server:" <> url when url != "" -> {:ok, url}
      _ -> :error
    end
  end

  # Get base URL from server config
  defp get_server_url(%{"baseUrl" => base_url}) when is_binary(base_url) do
    {:ok, base_url}
  end

  defp get_server_url(%{"type" => "http", "baseUrl" => base_url}) do
    {:ok, base_url}
  end

  defp get_server_url(_config) do
    {:error, "Server configuration missing baseUrl"}
  end

  # Transform IR inputs to MCP tool parameters.
  # Currently passes through inputs directly, but can be extended with schema validation.
  @spec transform_inputs(map(), String.t()) :: {:ok, map()} | {:error, String.t()}
  defp transform_inputs(inputs, _tool_name) when is_map(inputs) do
    # Future: Add schema validation and transformation based on tool
    {:ok, inputs}
  end

  defp transform_inputs(_inputs, _tool_name) do
    {:error, "Inputs must be a map"}
  end

  # Invoke MCP tool via HTTP JSON-RPC.
  # Sends a JSON-RPC 2.0 request to the MCP server with the tool name and parameters.
  @spec invoke_tool(String.t(), String.t(), map(), IR.Node.t()) ::
          {:ok, map()} | {:error, String.t()}
  defp invoke_tool(endpoint, tool_name, params, node) do
    request_id = generate_request_id()

    request = %{
      "jsonrpc" => "2.0",
      "id" => request_id,
      "method" => "tools/call",
      "params" => %{
        "name" => tool_name,
        "arguments" => params
      }
    }

    Logger.debug("MCP Request to #{endpoint}: #{inspect(request)}")

    start_time = System.monotonic_time(:millisecond)

    result =
      Req.post(endpoint <> "/jsonrpc",
        json: request,
        receive_timeout: get_timeout(node),
        retry: :transient,
        max_retries: get_max_retries(node)
      )

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, %{status: 200, body: response}} ->
        Logger.debug("MCP Response (#{duration}ms): #{inspect(response)}")
        process_mcp_response(response)

      {:ok, %{status: status, body: error}} ->
        Logger.error("MCP server returned HTTP #{status}: #{inspect(error)}")
        {:error, "MCP server returned HTTP #{status}: #{inspect(error)}"}

      {:error, reason} ->
        Logger.error("MCP request failed after #{duration}ms: #{inspect(reason)}")
        {:error, "MCP request failed: #{inspect(reason)}"}
    end
  end

  # Get timeout from node constraints
  defp get_timeout(%IR.Node{constraints: %{timeout_ms: timeout}}) do
    timeout
  end

  defp get_timeout(_node) do
    30_000
  end

  # Get max retries from node constraints
  defp get_max_retries(%IR.Node{constraints: %{max_retries: retries}}) do
    retries
  end

  defp get_max_retries(_node) do
    2
  end

  # Process MCP JSON-RPC response.
  # Extracts result from successful responses or error information from failures.
  @spec process_mcp_response(map()) :: {:ok, map()} | {:error, String.t()}
  defp process_mcp_response(%{"result" => result}) when is_map(result) do
    {:ok, result}
  end

  defp process_mcp_response(%{"error" => %{"message" => message, "code" => code}}) do
    {:error, "MCP tool error [#{code}]: #{message}"}
  end

  defp process_mcp_response(%{"error" => error}) when is_map(error) do
    message = Map.get(error, "message", inspect(error))
    {:error, "MCP tool error: #{message}"}
  end

  defp process_mcp_response(response) do
    {:error, "Invalid MCP response format: #{inspect(response)}"}
  end

  # Transform MCP response to IR outputs.
  # Wraps the MCP result with metadata for tracking and debugging.
  @spec transform_outputs(map(), IR.Node.t(), String.t(), String.t()) ::
          {:ok, mcp_result()} | {:error, String.t()}
  defp transform_outputs(mcp_result, node, server_name, tool_name) do
    outputs = %{
      result: mcp_result,
      node_id: node.id,
      server: server_name,
      tool: tool_name,
      duration_ms: 0
    }

    {:ok, outputs}
  end

  # Handle MCP errors with logging and structured error messages.
  @spec handle_error(IR.Node.t(), String.t()) :: {:error, String.t()}
  defp handle_error(node, reason) do
    Logger.error("MCP execution failed for node #{node.id}: #{reason}")
    {:error, "MCP integration error for node #{node.id}: #{reason}"}
  end

  # Generate unique request ID for JSON-RPC
  defp generate_request_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16()
  end
end
