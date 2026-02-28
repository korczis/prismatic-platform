defmodule SparklineWeb.Plugs.AuditLogger do
  @moduledoc """
  Audit logging plug for tracking API requests and security events.
  """
  import Plug.Conn
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    start_time = System.monotonic_time()

    conn
    |> register_before_send(fn conn ->
      duration = System.monotonic_time() - start_time
      log_request(conn, duration)
      conn
    end)
  end

  defp log_request(conn, duration) do
    metadata = %{
      method: conn.method,
      path: conn.request_path,
      status: conn.status,
      duration_ms: System.convert_time_unit(duration, :native, :millisecond),
      ip: get_ip_address(conn),
      user_agent: get_user_agent(conn),
      user_id: get_user_id(conn),
      request_id: get_request_id(conn)
    }

    # Log based on status code
    case conn.status do
      status when status >= 500 ->
        Logger.error("API request failed", metadata)

      status when status >= 400 ->
        Logger.warning("API request client error", metadata)

      _ ->
        Logger.info("API request completed", metadata)
    end

    # Log security events
    log_security_events(conn, metadata)
  end

  defp log_security_events(conn, metadata) do
    cond do
      conn.status == 401 ->
        Logger.warning("Authentication failed", metadata)

      conn.status == 403 ->
        Logger.warning("Authorization denied", metadata)

      conn.status == 429 ->
        Logger.warning("Rate limit exceeded", metadata)

      conn.request_path =~ ~r/auth\/(login|register)/ && conn.status == 200 ->
        Logger.info("Authentication successful", metadata)

      true ->
        :ok
    end
  end

  defp get_ip_address(conn) do
    forwarded_for = get_req_header(conn, "x-forwarded-for")

    case forwarded_for do
      [h | _] -> h |> String.split(",") |> List.first() |> String.trim()
      [] -> to_string(:inet.ntoa(conn.remote_ip))
    end
  end

  defp get_user_agent(conn) do
    case get_req_header(conn, "user-agent") do
      [ua | _] -> ua
      [] -> "Unknown"
    end
  end

  defp get_user_id(conn) do
    case Guardian.Plug.current_resource(conn) do
      %{id: id} -> id
      _ -> nil
    end
  end

  defp get_request_id(conn) do
    case get_resp_header(conn, "x-request-id") do
      [id | _] -> id
      [] -> nil
    end
  end
end
