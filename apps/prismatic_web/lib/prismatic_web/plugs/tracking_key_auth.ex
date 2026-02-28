defmodule PrismaticWeb.Plugs.TrackingKeyAuth do
  @moduledoc """
  Plug for authenticating visitor intelligence beacon requests using workspace tracking keys.

  Validates the X-Hawkeye-Key header against database-stored tracking keys
  and sets the workspace_id in conn.assigns for downstream processing.

  Security features:
  - Database-backed key validation
  - Workspace isolation enforcement
  - Usage tracking (last_used_at)
  - Active/inactive key management
  """

  import Plug.Conn

  alias Prismatic.Accounts.TrackingKeys

  require Logger

  @header_name "x-hawkeye-key"

  def init(opts), do: opts

  def call(conn, opts) do
    # Allow bypassing in development/test if configured
    bypass? = Keyword.get(opts, :bypass_in_dev, false)
    env = Application.get_env(:prismatic, :environment, :prod)

    if bypass? and env in [:dev, :test] do
      # In dev/test mode, assign a default workspace_id if bypassing
      assign(conn, :workspace_id, "dev-workspace")
    else
      authenticate(conn)
    end
  end

  defp authenticate(conn) do
    case get_tracking_key(conn) do
      nil ->
        unauthorized(conn, "Missing tracking key")

      tracking_key ->
        case TrackingKeys.validate_and_track(tracking_key) do
          {:ok, workspace_id} ->
            conn
            |> assign(:workspace_id, workspace_id)
            |> assign(:tracking_key, tracking_key)
            |> put_private(:hawkeye_authenticated, true)

          {:error, :invalid_key} ->
            unauthorized(conn, "Invalid tracking key")
        end
    end
  end

  defp get_tracking_key(conn) do
    # Check header (case-insensitive)
    case get_req_header(conn, @header_name) do
      [key | _] when is_binary(key) and byte_size(key) > 0 ->
        String.trim(key)

      _ ->
        # Also check query params as fallback for GET requests (e.g., tracking pixel)
        conn.params["hawkeye_key"] || conn.params["key"]
    end
  end

  defp unauthorized(conn, reason) do
    Logger.warning("Tracking key authentication failed: #{reason}",
      remote_ip: to_string(:inet.ntoa(conn.remote_ip)),
      path: conn.request_path,
      method: conn.method
    )

    conn
    |> put_status(401)
    |> put_resp_header("content-type", "application/json")
    |> send_resp(
      401,
      Jason.encode!(%{
        error: "Unauthorized",
        message: "Valid tracking key required. Please include X-Hawkeye-Key header.",
        status: 401
      })
    )
    |> halt()
  end
end
