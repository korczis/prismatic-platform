defmodule Prismatic.MCP.Server do
  @moduledoc """
  Model Context Protocol (MCP) Server implementation.

  Handles JSON-RPC 2.0 requests and provides MCP protocol functionality.
  """

  use GenServer
  require Logger

  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 500
    }
  end

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    {:ok, opts}
  end

  @doc """
  Handle a JSON-RPC 2.0 request.

  ## Examples

      iex> Prismatic.MCP.Server.handle_request(%{"jsonrpc" => "2.0", "method" => "ping", "id" => 1})
      %{"jsonrpc" => "2.0", "result" => "pong", "id" => 1}
  """
  def handle_request(request) when is_map(request) do
    case validate_request(request) do
      :ok ->
        process_request(request)

      {:error, reason} ->
        error_response(request["id"], -32600, "Invalid Request", reason)
    end
  end

  def handle_request(_invalid) do
    error_response(nil, -32700, "Parse error", "Invalid JSON")
  end

  defp validate_request(%{"jsonrpc" => "2.0", "method" => _method} = request) do
    case request["id"] do
      nil -> {:error, "Missing id"}
      id when is_binary(id) or is_number(id) -> :ok
      _ -> {:error, "Invalid id type"}
    end
  end

  defp validate_request(_) do
    {:error, "Invalid JSON-RPC 2.0 request"}
  end

  defp process_request(%{"method" => method, "id" => id} = _request) do
    _params = %{}

    case method do
      "ping" ->
        success_response(id, "pong")

      "initialize" ->
        success_response(id, %{
          "protocolVersion" => "2024-11-05",
          "capabilities" => %{
            "tools" => %{},
            "resources" => %{},
            "prompts" => %{}
          },
          "serverInfo" => %{
            "name" => "prismatic-mcp-server",
            "version" => "0.1.0"
          }
        })

      "tools/list" ->
        success_response(id, %{
          "tools" => [
            %{
              "name" => "search_osint",
              "description" => "Search OSINT data sources",
              "inputSchema" => %{
                "type" => "object",
                "properties" => %{
                  "query" => %{"type" => "string", "description" => "Search query"},
                  "source" => %{"type" => "string", "description" => "Data source"}
                },
                "required" => ["query"]
              }
            }
          ]
        })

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

      _ ->
        error_response(id, -32601, "Method not found", "Unknown method: #{method}")
    end
  end

  defp success_response(id, result) do
    %{
      "jsonrpc" => "2.0",
      "result" => result,
      "id" => id
    }
  end

  defp error_response(id, code, message, data \\ nil) do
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
