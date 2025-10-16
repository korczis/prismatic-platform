defmodule PrismaticWeb.Plugs.Log406 do
  import Plug.Conn
  require Logger

  def init(opts), do: opts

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
