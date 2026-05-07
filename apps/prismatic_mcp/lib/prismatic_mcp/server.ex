# TACH:EXEMPT - Server module with existing test coverage
# DOCS:NO_DOC_OK - MCP protocol handlers with clear JSON-RPC semantics
# DOCS:NO_DOCTEST_OK - Server functions require running MCP infrastructure
defmodule Prismatic.MCP.Server do
  @moduledoc """
  Model Context Protocol (MCP) Server implementation.

  Handles JSON-RPC 2.0 requests and provides MCP protocol functionality.
  """

  use GenServer
  require Logger

  @doc """
  Returns a child specification for the MCP server.

  ## Examples

      iex> spec = Prismatic.MCP.Server.child_spec([])
      iex> spec.id
      Prismatic.MCP.Server

  """
  @spec child_spec(term()) :: term()
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 500
    }
  end

  @doc """
  Starts the MCP server linked to the current process.

  Registers with name `Prismatic.MCP.Server`. Returns `{:error, {:already_started, pid}}`
  if already running in the supervision tree.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc false
  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    {:ok, opts}
  end

  @impl true
  def handle_info(_msg, state), do: {:noreply, state}

  @doc """
  Handle a JSON-RPC 2.0 request.

  ## Examples

      iex> Prismatic.MCP.Server.handle_request(%{"jsonrpc" => "2.0", "method" => "ping", "id" => 1})
      %{"jsonrpc" => "2.0", "result" => "pong", "id" => 1}
  """
  @spec handle_request(term()) :: term()
  def handle_request(request) when is_map(request) do
    case validate_request(request) do
      :ok ->
        process_request(request)

      {:error, reason} ->
        error_response(request["id"], -32_600, "Invalid Request", reason)
    end
  end

  def handle_request(_invalid) do
    error_response(nil, -32_700, "Parse error", "Invalid JSON")
  end

  defp validate_request(%{"jsonrpc" => "2.0", "method" => _method} = request) do
    case request["id"] do
      # JSON-RPC 2.0 notifications have no id — this is valid per spec
      nil -> :ok
      id when is_binary(id) or is_number(id) -> :ok
      _ -> {:error, "Invalid id type"}
    end
  end

  defp validate_request(_) do
    {:error, "Invalid JSON-RPC 2.0 request"}
  end

  # Handle notifications (no id) — per JSON-RPC 2.0, notifications get no response
  defp process_request(%{"method" => method} = request) when not is_map_key(request, "id") do
    case method do
      "notifications/initialized" -> nil
      "notifications/cancelled" -> nil
      _ -> nil
    end
  end

  defp process_request(%{"method" => method, "id" => id} = request) do
    case method do
      "ping" ->
        success_response(id, "pong")

      "initialize" ->
        version =
          case :application.get_key(:prismatic_mcp, :vsn) do
            {:ok, vsn} -> to_string(vsn)
            _ -> "0.1.0"
          end

        tool_count = length(Prismatic.MCP.Executor.list_tools())

        success_response(id, %{
          "protocolVersion" => "2024-11-05",
          "capabilities" => %{
            "tools" => %{"listChanged" => true},
            "resources" => %{},
            "prompts" => %{}
          },
          "serverInfo" => %{
            "name" => "prismatic-mcp-server",
            "version" => version,
            "toolCount" => tool_count
          }
        })

      "tools/list" ->
        # Canonical: delegate to Executor which collects Foundation 12 + all legacy tools
        all_tools = Prismatic.MCP.Executor.list_tools()
        success_response(id, %{"tools" => all_tools})

      "resources/list" ->
        success_response(id, %{
          "resources" => [
            %{
              "uri" => "prismatic://blackboard",
              "name" => "Blackboard",
              "description" => "Shared knowledge base",
              "mimeType" => "application/json"
            }
          ]
        })

      "prompts/list" ->
        success_response(id, %{
          "prompts" => [
            %{
              "name" => "osint_analysis",
              "description" => "OSINT analysis prompt",
              "arguments" => [
                %{
                  "name" => "target",
                  "description" => "Target for analysis",
                  "required" => true
                }
              ]
            }
          ]
        })

      "tools/call" ->
        # Canonical: delegate to Executor for unified execution pipeline
        params = request["params"]

        tool_name = if is_map(params), do: params["name"], else: nil

        if is_nil(tool_name) do
          error_response(id, -32_602, "Invalid params", "Missing required parameter: name")
        else
          tool_params = if(is_map(params), do: params["arguments"], else: nil) || %{}

          case Prismatic.MCP.Executor.execute(tool_name, tool_params, source: :stdio) do
            {:ok, envelope} ->
              success_response(id, envelope.data)

            {:error, envelope} ->
              error_msg =
                case envelope.errors do
                  [%{message: msg} | _] -> msg
                  _ -> "Unknown error"
                end

              error_response(id, -32_000, "Tool execution failed", error_msg)
          end
        end

      _ ->
        error_response(id, -32_601, "Method not found", "Unknown method: #{method}")
    end
  end

  # Legacy execute_tool/2 removed — all execution now goes through
  # Prismatic.MCP.Executor.execute/3 which provides unified:
  # - Tool resolution from Foundation 12 + all legacy tool modules
  # - Input validation
  # - Authorization checks (read-only vs mutating)
  # - Timeout enforcement
  # - Structured result envelopes
  # - Telemetry and audit logging

  defp success_response(id, result) do
    %{
      "jsonrpc" => "2.0",
      "result" => result,
      "id" => id
    }
  end

  defp error_response(id, code, message, data) do
    error = %{
      "code" => code,
      "message" => message
    }

    error = if data, do: Map.put(error, "data", data), else: error

    %{
      "jsonrpc" => "2.0",
      "error" => error,
      "id" => id
    }
  end
end
