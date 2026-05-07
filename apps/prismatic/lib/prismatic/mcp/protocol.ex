defmodule Prismatic.MCP.Protocol do
  @moduledoc """
  Model Context Protocol (MCP) message types and JSON-RPC 2.0 implementation.

  MCP is a protocol for communication between LLM applications and external systems,
  enabling:
  - **Tools** - LLM-callable functions with structured inputs/outputs
  - **Resources** - Context data (files, database records, API responses)
  - **Prompts** - Reusable prompt templates
  - **Sampling** - LLM completions requested by servers

  This module implements the MCP protocol over JSON-RPC 2.0.

  ## JSON-RPC 2.0 Specification

  ### Request
  ```json
  {
    "jsonrpc": "2.0",
    "id": 1,
    "method": "tools/call",
    "params": {"name": "blackboard.list", "arguments": {}}
  }
  ```

  ### Response (Success)
  ```json
  {
    "jsonrpc": "2.0",
    "id": 1,
    "result": {"messages": [...], "total": 10}
  }
  ```

  ### Response (Error)
  ```json
  {
    "jsonrpc": "2.0",
    "id": 1,
    "error": {
      "code": -32601,
      "message": "Method not found",
      "data": {"method": "unknown/method"}
    }
  }
  ```

  ### Notification (no response expected)
  ```json
  {
    "jsonrpc": "2.0",
    "method": "notifications/tools/list_changed",
    "params": {}
  }
  ```

  ## MCP Protocol Methods

  ### Core Methods
  - `initialize` - Initialize MCP session with capabilities exchange
  - `ping` - Health check

  ### Tool Methods
  - `tools/list` - List all available tools
  - `tools/call` - Execute a tool

  ### Resource Methods
  - `resources/list` - List available resources
  - `resources/read` - Read resource content
  - `resources/subscribe` - Subscribe to resource updates

  ### Prompt Methods
  - `prompts/list` - List available prompts
  - `prompts/get` - Get specific prompt template

  ### Sampling Methods
  - `sampling/createMessage` - Request LLM completion (server → client)

  ## Error Codes (JSON-RPC 2.0 Standard)

  - `-32700` Parse error (Invalid JSON)
  - `-32600` Invalid Request
  - `-32601` Method not found
  - `-32602` Invalid params
  - `-32603` Internal error
  - `-32000 to -32099` Server error (implementation-defined)

  ## MCP-Specific Error Codes

  - `-32000` Tool execution failed
  - `-32001` Resource not found
  - `-32002` Resource read failed
  - `-32003` Sampling failed
  - `-32004` Rate limit exceeded
  - `-32005` Authentication required
  - `-32006` Permission denied
  """

  require Logger

  # JSON-RPC 2.0 version constant
  @jsonrpc_version "2.0"

  # Error codes (JSON-RPC 2.0 standard)
  @error_parse_error -32_700
  @error_invalid_request -32_600
  @error_method_not_found -32_601
  @error_invalid_params -32_602
  @error_internal_error -32_603

  # MCP-specific error codes
  @error_tool_execution_failed -32_000
  @error_resource_not_found -32_001
  @error_resource_read_failed -32_002
  @error_sampling_failed -32_003
  @error_rate_limit_exceeded -32_004
  @error_authentication_required -32_005
  @error_permission_denied -32_006

  # Type definitions
  @type request_id :: String.t() | integer() | nil
  @type method :: String.t()
  @type params :: map() | list() | nil
  @type result :: term()
  @type error_code :: integer()
  @type error_message :: String.t()
  @type error_data :: term()

  @type request :: %{
          jsonrpc: String.t(),
          id: request_id(),
          method: method(),
          params: params()
        }

  @type notification :: %{
          jsonrpc: String.t(),
          method: method(),
          params: params()
        }

  @type success_response :: %{
          jsonrpc: String.t(),
          id: request_id(),
          result: result()
        }

  @type error_response :: %{
          jsonrpc: String.t(),
          id: request_id(),
          error: %{
            code: error_code(),
            message: error_message(),
            data: error_data()
          }
        }

  @type response :: success_response() | error_response()

  @type message :: request() | notification() | response()

  # ============================================================================
  # Message Construction
  # ============================================================================

  @doc """
  Build a JSON-RPC 2.0 request.

  ## Examples

      iex> Protocol.request(1, "tools/list", %{})
      %{
        jsonrpc: "2.0",
        id: 1,
        method: "tools/list",
        params: %{}
      }
  """
  @spec request(request_id(), method(), params()) :: request()
  def request(id, method, params \\ %{}) do
    %{
      jsonrpc: @jsonrpc_version,
      id: id,
      method: method,
      params: params
    }
  end

  @doc """
  Build a JSON-RPC 2.0 notification (no response expected).

  ## Examples

      iex> Protocol.notification("notifications/tools/list_changed", %{})
      %{
        jsonrpc: "2.0",
        method: "notifications/tools/list_changed",
        params: %{}
      }
  """
  @spec notification(method(), params()) :: notification()
  def notification(method, params \\ %{}) do
    %{
      jsonrpc: @jsonrpc_version,
      method: method,
      params: params
    }
  end

  @doc """
  Build a JSON-RPC 2.0 success response.

  ## Examples

      iex> Protocol.success_response(1, %{tools: []})
      %{
        jsonrpc: "2.0",
        id: 1,
        result: %{tools: []}
      }
  """
  @spec success_response(request_id(), result()) :: success_response()
  def success_response(id, result) do
    %{
      jsonrpc: @jsonrpc_version,
      id: id,
      result: result
    }
  end

  @doc """
  Build a JSON-RPC 2.0 error response.

  ## Examples

      iex> Protocol.error_response(1, :method_not_found, "Unknown method", %{method: "test"})
      %{
        jsonrpc: "2.0",
        id: 1,
        error: %{
          code: -32601,
          message: "Unknown method",
          data: %{method: "test"}
        }
      }
  """
  @spec error_response(request_id(), atom() | integer(), error_message(), error_data()) ::
          error_response()
  @spec error_response(term(), term(), term(), term()) :: term()
  def error_response(id, error_code_or_atom, message, data \\ nil) do
    code = error_code(error_code_or_atom)

    error = %{
      code: code,
      message: message
    }

    error = if data, do: Map.put(error, :data, data), else: error

    %{
      jsonrpc: @jsonrpc_version,
      id: id,
      error: error
    }
  end

  @doc """
  Convert error atom to numeric error code.

  ## Examples

      iex> Protocol.error_code(:method_not_found)
      -32601

      iex> Protocol.error_code(-32601)
      -32601
  """
  @spec error_code(atom() | integer()) :: error_code()
  def error_code(:parse_error), do: @error_parse_error
  def error_code(:invalid_request), do: @error_invalid_request
  def error_code(:method_not_found), do: @error_method_not_found
  def error_code(:invalid_params), do: @error_invalid_params
  def error_code(:internal_error), do: @error_internal_error
  def error_code(:tool_execution_failed), do: @error_tool_execution_failed
  def error_code(:resource_not_found), do: @error_resource_not_found
  def error_code(:resource_read_failed), do: @error_resource_read_failed
  def error_code(:sampling_failed), do: @error_sampling_failed
  def error_code(:rate_limit_exceeded), do: @error_rate_limit_exceeded
  def error_code(:authentication_required), do: @error_authentication_required
  def error_code(:permission_denied), do: @error_permission_denied
  @spec error_code(term()) :: term()
  def error_code(code) when is_integer(code), do: code

  # ============================================================================
  # Message Parsing & Validation
  # ============================================================================

  @doc """
  Parse and validate JSON-RPC 2.0 message.

  ## Examples

      iex> Protocol.parse(%{"jsonrpc" => "2.0", "id" => 1, "method" => "ping", "params" => %{}})
      {:ok, %{jsonrpc: "2.0", id: 1, method: "ping", params: %{}, type: :request}}

      iex> Protocol.parse(%{"invalid" => "message"})
      {:error, :invalid_request}
  """
  @spec parse(map()) :: {:ok, map()} | {:error, atom()}
  def parse(message) when is_map(message) do
    with :ok <- validate_jsonrpc_version(message),
         {:ok, type} <- detect_message_type(message),
         {:ok, parsed} <- parse_by_type(message, type) do
      {:ok, Map.put(parsed, :type, type)}
    end
  end

  def parse(_), do: {:error, :invalid_request}

  @doc """
  Validate JSON-RPC 2.0 request structure.

  ## Examples

      iex> Protocol.validate_request(%{jsonrpc: "2.0", id: 1, method: "ping", params: %{}})
      :ok

      iex> Protocol.validate_request(%{jsonrpc: "2.0", method: "ping"})
      {:error, :missing_id}
  """
  @spec validate_request(map()) :: :ok | {:error, atom()}
  def validate_request(message) do
    cond do
      !Map.has_key?(message, :id) -> {:error, :missing_id}
      !Map.has_key?(message, :method) -> {:error, :missing_method}
      !is_binary(message.method) -> {:error, :invalid_method}
      !valid_params?(Map.get(message, :params)) -> {:error, :invalid_params}
      true -> :ok
    end
  end

  @doc """
  Encode message to JSON string.

  ## Examples

      iex> msg = Protocol.success_response(1, %{status: "ok"})
      iex> {:ok, json} = Protocol.encode(msg)
      iex> is_binary(json)
      true
  """
  @spec encode(message()) :: {:ok, String.t()} | {:error, term()}
  def encode(message) do
    Jason.encode(message)
  rescue
    e -> {:error, {:encode_failed, e}}
  end

  @doc """
  Decode JSON string to message.

  ## Examples

      iex> json = ~s({"jsonrpc":"2.0","id":1,"method":"ping","params":{}})
      iex> {:ok, msg} = Protocol.decode(json)
      iex> msg.method
      "ping"
  """
  @spec decode(String.t()) :: {:ok, map()} | {:error, term()}
  def decode(json) when is_binary(json) do
    case Jason.decode(json) do
      {:ok, data} when is_map(data) ->
        # Convert string keys to atoms for internal use
        atomized = atomize_keys(data)
        {:ok, atomized}

      {:ok, _} ->
        {:error, :invalid_json_structure}

      {:error, reason} ->
        {:error, {:json_decode_failed, reason}}
    end
  end

  # ============================================================================
  # MCP-Specific Message Builders
  # ============================================================================

  @doc """
  Build MCP initialize request.

  ## Examples

      iex> Protocol.initialize_request(1, %{client_info: %{name: "test"}})
      %{
        jsonrpc: "2.0",
        id: 1,
        method: "initialize",
        params: %{
          protocolVersion: "2024-11-05",
          capabilities: %{},
          clientInfo: %{name: "test"}
        }
      }
  """
  @spec initialize_request(request_id(), map()) :: request()
  def initialize_request(id, opts \\ %{}) do
    params = %{
      protocolVersion: "2024-11-05",
      capabilities: Map.get(opts, :capabilities, %{}),
      clientInfo: Map.get(opts, :client_info, %{name: "Prismatic MCP Client", version: "1.0.0"})
    }

    request(id, "initialize", params)
  end

  @doc """
  Build MCP initialize response.

  ## Examples

      iex> Protocol.initialize_response(1, %{tools: true})
      %{
        jsonrpc: "2.0",
        id: 1,
        result: %{
          protocolVersion: "2024-11-05",
          capabilities: %{tools: %{}},
          serverInfo: %{name: "Prismatic MCP Server", version: "1.0.0"}
        }
      }
  """
  @spec initialize_response(request_id(), map()) :: success_response()
  def initialize_response(id, capabilities \\ %{}) do
    result = %{
      protocolVersion: "2024-11-05",
      capabilities: build_capabilities(capabilities),
      serverInfo: %{
        name: "Prismatic MCP Server",
        version: "1.0.0"
      }
    }

    success_response(id, result)
  end

  @doc """
  Build tools/list request.
  """
  @spec tools_list_request(request_id()) :: request()
  def tools_list_request(id) do
    request(id, "tools/list", %{})
  end

  @doc """
  Build tools/call request.
  """
  @spec tools_call_request(request_id(), String.t(), map()) :: request()
  def tools_call_request(id, tool_name, arguments) do
    request(id, "tools/call", %{name: tool_name, arguments: arguments})
  end

  @doc """
  Build resources/list request.
  """
  @spec resources_list_request(request_id()) :: request()
  def resources_list_request(id) do
    request(id, "resources/list", %{})
  end

  @doc """
  Build resources/read request.
  """
  @spec resources_read_request(request_id(), String.t()) :: request()
  def resources_read_request(id, uri) do
    request(id, "resources/read", %{uri: uri})
  end

  @doc """
  Build prompts/list request.
  """
  @spec prompts_list_request(request_id()) :: request()
  def prompts_list_request(id) do
    request(id, "prompts/list", %{})
  end

  @doc """
  Build prompts/get request.
  """
  @spec prompts_get_request(request_id(), String.t(), map()) :: request()
  def prompts_get_request(id, prompt_name, arguments \\ %{}) do
    request(id, "prompts/get", %{name: prompt_name, arguments: arguments})
  end

  @doc """
  Build sampling/createMessage request (server → client).
  """
  @spec sampling_create_message_request(request_id(), list(), map()) :: request()
  def sampling_create_message_request(id, messages, opts \\ %{}) do
    params =
      %{
        messages: messages,
        modelPreferences: Map.get(opts, :model_preferences, %{}),
        systemPrompt: Map.get(opts, :system_prompt),
        includeContext: Map.get(opts, :include_context, "none"),
        temperature: Map.get(opts, :temperature),
        maxTokens: Map.get(opts, :max_tokens, 1000)
      }
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Map.new()

    request(id, "sampling/createMessage", params)
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp validate_jsonrpc_version(%{"jsonrpc" => @jsonrpc_version}), do: :ok
  defp validate_jsonrpc_version(%{jsonrpc: @jsonrpc_version}), do: :ok
  defp validate_jsonrpc_version(_), do: {:error, :invalid_jsonrpc_version}

  defp detect_message_type(message) do
    cond do
      # Response (has result or error)
      Map.has_key?(message, :result) or Map.has_key?(message, "result") ->
        {:ok, :response}

      Map.has_key?(message, :error) or Map.has_key?(message, "error") ->
        {:ok, :error_response}

      # Request (has id and method)
      (Map.has_key?(message, :id) or Map.has_key?(message, "id")) and
          (Map.has_key?(message, :method) or Map.has_key?(message, "method")) ->
        {:ok, :request}

      # Notification (has method but no id)
      Map.has_key?(message, :method) or Map.has_key?(message, "method") ->
        {:ok, :notification}

      true ->
        {:error, :unknown_message_type}
    end
  end

  defp parse_by_type(message, :request) do
    parsed = %{
      jsonrpc: @jsonrpc_version,
      id: get_key(message, :id),
      method: get_key(message, :method),
      params: get_key(message, :params, %{})
    }

    case validate_request(parsed) do
      :ok -> {:ok, parsed}
      error -> error
    end
  end

  defp parse_by_type(message, :notification) do
    {:ok,
     %{
       jsonrpc: @jsonrpc_version,
       method: get_key(message, :method),
       params: get_key(message, :params, %{})
     }}
  end

  defp parse_by_type(message, :response) do
    {:ok,
     %{
       jsonrpc: @jsonrpc_version,
       id: get_key(message, :id),
       result: get_key(message, :result)
     }}
  end

  defp parse_by_type(message, :error_response) do
    {:ok,
     %{
       jsonrpc: @jsonrpc_version,
       id: get_key(message, :id),
       error: get_key(message, :error)
     }}
  end

  defp valid_params?(nil), do: true
  defp valid_params?(params) when is_map(params), do: true
  defp valid_params?(params) when is_list(params), do: true
  defp valid_params?(_), do: false

  defp get_key(map, key, default \\ nil) do
    Map.get(map, key) || Map.get(map, Atom.to_string(key), default)
  end

  defp atomize_keys(map) when is_map(map) do
    Map.new(map, fn {k, v} ->
      key =
        if is_binary(k) do
          try do
            String.to_existing_atom(k)
          rescue
            ArgumentError -> k
          end
        else
          k
        end

      {key, atomize_keys(v)}
    end)
  end

  defp atomize_keys(list) when is_list(list) do
    Enum.map(list, &atomize_keys/1)
  end

  defp atomize_keys(value), do: value

  defp build_capabilities(opts) do
    capabilities = %{}

    capabilities =
      if Map.get(opts, :tools, true) do
        Map.put(capabilities, :tools, %{})
      else
        capabilities
      end

    capabilities =
      if Map.get(opts, :resources, true) do
        Map.put(capabilities, :resources, %{subscribe: true, listChanged: true})
      else
        capabilities
      end

    capabilities =
      if Map.get(opts, :prompts, true) do
        Map.put(capabilities, :prompts, %{listChanged: true})
      else
        capabilities
      end

    capabilities =
      if Map.get(opts, :sampling, true) do
        Map.put(capabilities, :sampling, %{})
      else
        capabilities
      end

    capabilities
  end
end
