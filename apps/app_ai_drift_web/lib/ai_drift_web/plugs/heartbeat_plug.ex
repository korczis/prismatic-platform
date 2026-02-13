defmodule AppAiDriftWeb.Plugs.HeartbeatPlug do
  @moduledoc """
  Heartbeat plug that logs every incoming request for verification purposes.

  Placed at the top of the plug pipeline to prove request reaches endpoint.
  """
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    Logger.info("HEARTBEAT: #{conn.method} #{conn.request_path} from #{get_peer_ip(conn)}")
    conn
  end

  defp get_peer_ip(conn) do
    case conn.remote_ip do
      {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}"
      _ -> "unknown"
    end
  end
end
