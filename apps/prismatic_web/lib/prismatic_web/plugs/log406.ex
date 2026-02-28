defmodule PrismaticWeb.Plugs.Log406 do
  @moduledoc """
  Plug for logging HTTP 406 Not Acceptable responses.

  Registers a before_send callback to capture and log detailed
  information about 406 responses for debugging content negotiation issues.
  """

  import Plug.Conn

  require Logger

  def init(opts), do: opts

  @spec call(term(), term()) :: term()
  def call(conn, _opts) do
    register_before_send(conn, fn conn ->
      if conn.status == 406 do
        Logger.error("""
        406 Not Acceptable:
        Path: #{conn.request_path}
        Method: #{conn.method}
        Headers: #{inspect(conn.req_headers)}
        """)
      end

      conn
    end)
  end
end
