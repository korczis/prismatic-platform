defmodule Prismatic.MCP.Server do
  @moduledoc """
  MCP (Model Context Protocol) Server implementation with JSON-RPC 2.0.

  Handles tool registration, request processing, and health monitoring.
  Supports both stdio and WebSocket transports.
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.{Schema, ToolRegistry}

  @version "1.0.0"
  @json_rpc_version "2.0"

  # Client API

  @doc """
  Starts the MCP server.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Handles a JSON-RPC request.
  """
  def handle_request(request) when is_binary(request) do
    GenServer.call(__MODULE__, {:handle_request, request})
  end

  @doc """
  Returns the list of available tools.
  """
  def tools do
    GenServer.call(__MODULE__, :tools)
  end

  @doc """
  Returns the server health status.
  """
  def health do
    GenServer.call(__MODULE__, :health)
  end

  @doc """
  Returns server capabilities.
  """
  def capabilities do
    %{
      version: @version,
      tools: true,
      resources: false,
      prompts: false,
      sampling: false,
      transport: ["stdio", "websocket"]
    }
  end

  # Server callbacks

  @impl true
  def init(opts) do
    Process.flag(:trap_exit, true)

    state = %{
      transport: opts[:transport] || :stdio,
      registry: ToolRegistry.new(),
      stats: %{
        requests_total: 0,
        requests_success: 0,
        requests_error: 0,
        start_time: DateTime.utc_now()
      },
      config: opts
    }

    # Register built-in tools
    state = register_builtin_tools(state)

    {:ok, state}
  end

  @impl true
  def handle_call({:handle_request, request}, _from, state) do
    {response, new_state} = process_request(request, state)
    {:reply, response, new_state}
  end

  @impl true
  def handle_call(:tools, _from, state) do
    tools = ToolRegistry.list_tools(state.registry)
    {:reply, {:ok, tools}, state}
  end

  @impl true
  def handle_call(:health, _from, state) do
    health_status = %{
      status: :healthy,
      version: @version,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.stats.start_time),
      stats: state.stats,
      tools_count: ToolRegistry.count(state.registry)
    }

    {:reply, {:ok, health_status}, state}
  end

  # Private functions

  defp process_request(request, state) do
    state = update_stats(state, :request)

    case Jason.decode(request) do
      {:ok, json} ->
        case validate_request(json) do
          {:ok, validated} ->
            case execute_request(validated, state) do
              {:ok, result} ->
                response = build_response(validated["id"], result)
                {Jason.encode!(response), update_stats(state, :success)}

              {:error, {:execution, reason}} ->
                error_response =
                  build_error_response(json["id"], -32603, "Internal error: #{inspect(reason)}")

                {Jason.encode!(error_response), update_stats(state, :error)}
            end

          {:error, {:validation, reason}} ->
            error_response =
              build_error_response(json["id"], -32600, "Invalid Request: #{reason}")

            {Jason.encode!(error_response), update_stats(state, :error)}
        end

      {:error, _} ->
        error_response = build_error_response(nil, -32700, "Parse error")
        {Jason.encode!(error_response), update_stats(state, :error)}
    end
  rescue
    e ->
      Logger.error("MCP Server error: #{inspect(e)}")
      error_response = build_error_response(nil, -32603, "Internal error")
      {Jason.encode!(error_response), update_stats(state, :error)}
  end

  defp validate_request(json) do
    cond do
      json["jsonrpc"] != @json_rpc_version ->
        {:error, {:validation, "Invalid JSON-RPC version"}}

      not is_binary(json["method"]) ->
        {:error, {:validation, "Method must be a string"}}

      not (is_nil(json["id"]) or is_binary(json["id"]) or is_integer(json["id"])) ->
        {:error, {:validation, "Invalid request ID"}}

      true ->
        {:ok, json}
    end
  end

  defp execute_request(%{"method" => method, "params" => params} = _request, state) do
    case method do
      "initialize" ->
        handle_initialize(params, state)

      "tools/list" ->
        handle_tools_list(state)

      "tools/call" ->
        handle_tool_call(params, state)

      "_internal/selftest" ->
        handle_selftest(state)

      _ ->
        {:error, {:method_not_found, method}}
    end
  end

  defp handle_initialize(_params, _state) do
    result = %{
      protocolVersion: @json_rpc_version,
      capabilities: capabilities(),
      serverInfo: %{
        name: "Prismatic MCP Server",
        version: @version
      }
    }

    {:ok, result}
  end

  defp handle_tools_list(state) do
    tools = ToolRegistry.list_tools(state.registry)
    {:ok, %{tools: tools}}
  end

  defp handle_tool_call(%{"name" => name, "arguments" => args} = _params, state) do
    case ToolRegistry.get_tool(state.registry, name) do
      {:ok, tool} ->
        # Validate arguments against schema
        case Schema.validate_tool_input(tool, args) do
          {:ok, _validated_args} ->
            # Execute tool
            execute_tool(tool, args, state)

          {:error, validation_errors} ->
            {:error, {:execution, "Invalid arguments: #{inspect(validation_errors)}"}}
        end

      {:error, :not_found} ->
        {:error, {:execution, "Tool not found: #{name}"}}
    end
  end

  defp handle_tool_call(_params, _state) do
    {:error, {:execution, "Missing tool name or arguments"}}
  end

  defp handle_selftest(state) do
    tests = [
      {"JSON parsing", fn -> Jason.decode!("{}") end},
      {"Tool registry", fn -> ToolRegistry.count(state.registry) > 0 end},
      {"Schema validation", fn -> Schema.validate_tool_input(%{schema: %{}}, %{}) == :ok end}
    ]

    results =
      Enum.map(tests, fn {name, test_fn} ->
        try do
          case test_fn.() do
            true -> %{test: name, status: "pass"}
            false -> %{test: name, status: "fail", error: "Test returned false"}
            _ -> %{test: name, status: "pass"}
          end
        rescue
          e -> %{test: name, status: "fail", error: inspect(e)}
        end
      end)

    all_passed = Enum.all?(results, &(&1.status == "pass"))

    {:ok,
     %{
       status: if(all_passed, do: "healthy", else: "unhealthy"),
       tests: results,
       timestamp: DateTime.utc_now()
     }}
  end

  defp execute_tool(tool, _args, state) do
    # This is where we'd actually execute the tool
    # For now, we'll implement specific built-in tools
    case tool.name do
      "ping" ->
        {:ok, %{pong: true, timestamp: DateTime.utc_now()}}

      "version" ->
        {:ok, %{version: @version, capabilities: capabilities()}}

      "health" ->
        # Build health status directly (can't call health() from within GenServer)
        {:ok,
         %{
           status: :healthy,
           version: @version,
           uptime_seconds: DateTime.diff(DateTime.utc_now(), state.stats.start_time),
           stats: state.stats,
           tools_count: ToolRegistry.count(state.registry)
         }}

      _ ->
        # Delegate to tool implementation module
        {:error, {:execution, "Tool execution not implemented: #{tool.name}"}}
    end
  end

  defp build_response(id, result) do
    %{
      jsonrpc: @json_rpc_version,
      id: id,
      result: result
    }
  end

  defp build_error_response(id, code, message) do
    %{
      jsonrpc: @json_rpc_version,
      id: id,
      error: %{
        code: code,
        message: message
      }
    }
  end

  defp update_stats(state, type) do
    stats =
      case type do
        :request -> Map.update!(state.stats, :requests_total, &(&1 + 1))
        :success -> Map.update!(state.stats, :requests_success, &(&1 + 1))
        :error -> Map.update!(state.stats, :requests_error, &(&1 + 1))
      end

    %{state | stats: stats}
  end

  defp register_builtin_tools(state) do
    tools = [
      %{
        name: "ping",
        description: "Test server connectivity",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "version",
        description: "Get server version and capabilities",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "health",
        description: "Get server health status",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "_internal/selftest",
        description: "Run internal self-test",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      }
    ]

    registry =
      Enum.reduce(tools, state.registry, fn tool, reg ->
        ToolRegistry.register_tool(reg, tool)
      end)

    %{state | registry: registry}
  end
end
