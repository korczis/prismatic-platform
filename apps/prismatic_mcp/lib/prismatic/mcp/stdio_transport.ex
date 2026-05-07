defmodule Prismatic.MCP.StdioTransport do
  @moduledoc """
  MCP stdio transport for Claude Code integration.

  Reads JSON-RPC 2.0 requests from stdin, dispatches to the MCP server,
  and writes responses to stdout. All logging goes to stderr.

  ## Protocol

  Uses line-delimited JSON (one JSON object per line).
  Each request is a JSON-RPC 2.0 message, each response is written
  as a single line of JSON to stdout.
  """

  require Logger

  @doc """
  Starts the stdio transport loop. Blocks until stdin closes.

  ## Options

    * `:handler` - Function that handles a JSON-RPC request map and returns
      a response map. Defaults to `&Prismatic.MCP.Server.handle_request/1`.

  ## Examples

      iex> Prismatic.MCP.StdioTransport.run(handler: fn _req -> %{"jsonrpc" => "2.0", "result" => "ok", "id" => 1} end)
      :ok

  """
  @spec run(keyword()) :: :ok
  def run(opts \\ []) do
    handler = Keyword.get(opts, :handler, &Prismatic.MCP.Server.handle_request/1)

    configure_stderr_logging()

    Logger.info("MCP stdio transport started")

    read_loop(handler)
  end

  @spec read_loop((map() -> map())) :: :ok
  defp read_loop(handler) do
    case IO.read(:stdio, :line) do
      :eof ->
        Logger.info("MCP stdio transport: stdin closed")
        :ok

      {:error, reason} ->
        Logger.error("MCP stdio transport: read error: #{inspect(reason)}")
        :ok

      line when is_binary(line) ->
        line
        |> String.trim()
        |> handle_line(handler)

        read_loop(handler)
    end
  end

  @spec handle_line(String.t(), (map() -> map())) :: :ok
  defp handle_line("", _handler), do: :ok

  defp handle_line(line, handler) do
    case Jason.decode(line) do
      {:ok, request} when is_map(request) ->
        response = handler.(request)
        write_response(response)

      {:ok, requests} when is_list(requests) ->
        responses = Enum.map(requests, handler)
        Enum.each(responses, &write_response/1)

      {:error, _decode_error} ->
        error = %{
          "jsonrpc" => "2.0",
          "error" => %{"code" => -32_700, "message" => "Parse error"},
          "id" => nil
        }

        write_response(error)
    end
  end

  @spec write_response(map() | nil) :: :ok
  defp write_response(nil), do: :ok

  defp write_response(response) when is_map(response) do
    json = Jason.encode!(response)
    IO.puts(json)
    :ok
  end

  @spec configure_stderr_logging() :: :ok
  defp configure_stderr_logging do
    # Redirect Logger to stderr so log output doesn't pollute the JSON-RPC
    # protocol on stdout. Without this, any Logger.info/warning/error call
    # would inject non-JSON text into stdout, breaking the MCP protocol.
    :logger.update_handler_config(:default, :config, %{type: :standard_error})
    Logger.configure(level: :warning)
    :ok
  end
end
