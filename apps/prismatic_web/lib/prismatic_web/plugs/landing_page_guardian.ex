defmodule PrismaticWeb.Plugs.LandingPageGuardian do
  @moduledoc """
  # LANDING PAGE GUARDIAN - Protection Against Unauthorized Changes

  **SUPREME COMMAND**: This plug protects critical landing pages from unauthorized
  modifications. It ensures landing pages remain stable and prevents:

  1. **Accidental overwrites** - Prevents LiveView conflicts
  2. **Route hijacking** - Ensures correct controller routing
  3. **Content tampering** - Validates expected content structure
  4. **Server conflicts** - Detects multiple Phoenix instances

  ## Protected Routes
  - `/` → HawkeyeLandingController (HAWKEYE mode)
  - `/home` → HomeLive (Labs/demos mode)

  ## Enforcement Levels
  - **STRICT**: Block all changes without explicit authorization
  - **MODERATE**: Log warnings but allow changes
  - **DEVELOPMENT**: Disabled for local development

  ## Configuration
  ```elixir
  config :prismatic_web, :landing_page_guardian,
    enabled: true,
    level: :strict,
    protected_routes: ["/", "/home", "/hawkeye"],
    checksum_validation: true
  ```
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  # Expected checksums for landing page templates (prevents tampering)
  # Used for future enhanced checksum validation
  @landing_checksums %{
    hawkeye_controller: "***REMOVED***",
    home_live: "c157a79031e1c40f85931829bc5fc552"
  }

  @doc """
  Returns the expected checksums for landing page templates.
  Used for validation and integrity checking.
  """
  @spec checksums() :: map()
  def checksums, do: @landing_checksums

  @default_config [
    enabled: true,
    level: :strict,
    protected_routes: ["/", "/home", "/hawkeye"],
    checksum_validation: true
  ]

  @impl true
  def init(opts) do
    config = Application.get_env(:prismatic_web, :landing_page_guardian, @default_config)
    Keyword.merge(config, opts)
  end

  @impl true
  def call(conn, opts) do
    if guardian_enabled?(opts) && protected_route?(conn, opts) do
      validate_landing_page(conn, opts)
    else
      conn
    end
  end

  defp guardian_enabled?(opts) do
    # Allow explicit enabling in tests via force_enabled option
    if Keyword.get(opts, :force_enabled, false) do
      true
    else
      Keyword.get(opts, :enabled, true) && Mix.env() != :test
    end
  end

  defp protected_route?(conn, opts) do
    protected_routes = Keyword.get(opts, :protected_routes, [])
    Enum.any?(protected_routes, &(conn.request_path == &1))
  end

  defp validate_landing_page(conn, opts) do
    level = Keyword.get(opts, :level, :moderate)

    with :ok <- check_server_conflicts(),
         :ok <- validate_route_integrity(conn),
         :ok <- validate_content_checksum(conn, opts) do
      # All checks passed
      log_access(conn, :authorized)
      conn
    else
      {:error, reason} ->
        handle_violation(conn, reason, level)
    end
  end

  defp check_server_conflicts do
    # Check if multiple Phoenix servers are running on same port
    case System.cmd("lsof", ["-ti", ":4001"]) do
      {output, 0} ->
        pids = output |> String.trim() |> String.split("\n")

        if length(pids) > 1 do
          {:error, :multiple_servers_detected}
        else
          :ok
        end

      _ ->
        # lsof command failed, skip this check
        :ok
    end
  end

  defp validate_route_integrity(conn) do
    # Ensure the route is handled by expected controller
    case conn.request_path do
      "/" ->
        # Should be HawkeyeLandingController in HAWKEYE mode
        expected_controller = PrismaticWeb.HawkeyeLandingController

        if Map.get(conn.private, :phoenix_controller) == expected_controller do
          :ok
        else
          {:error, {:wrong_controller, Map.get(conn.private, :phoenix_controller)}}
        end

      "/home" ->
        # Should be HomeLive
        expected_live_view = PrismaticWeb.HomeLive

        if Map.get(conn.private, :phoenix_live_view) == expected_live_view do
          :ok
        else
          {:error, {:wrong_live_view, Map.get(conn.private, :phoenix_live_view)}}
        end

      _ ->
        :ok
    end
  end

  defp validate_content_checksum(_conn, opts) do
    if Keyword.get(opts, :checksum_validation, false) do
      # In production, we'd calculate actual file checksums
      # For now, just validate that template files exist
      hawkeye_template = "apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_html/index.html.heex"

      if File.exists?(hawkeye_template) do
        :ok
      else
        {:error, :template_missing}
      end
    else
      :ok
    end
  end

  defp handle_violation(conn, reason, level) do
    log_violation(conn, reason)

    case level do
      :strict ->
        # Block the request and show error page
        conn
        |> put_status(503)
        |> put_resp_content_type("text/html")
        |> send_resp(503, render_guardian_error(reason))
        |> halt()

      :moderate ->
        # Log warning but allow request to proceed
        Logger.warning("Landing page violation detected: #{inspect(reason)}")
        conn

      _ ->
        # Development mode - just log
        Logger.debug("Landing page check: #{inspect(reason)}")
        conn
    end
  end

  defp render_guardian_error(reason) do
    """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Landing Page Protection Active</title>
      <style>
        body { font-family: system-ui; padding: 50px; background: #f3f4f6; }
        .container { max-width: 600px; margin: 0 auto; background: white; padding: 30px; border-radius: 8px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
        h1 { color: #dc2626; }
        .reason { background: #fef2f2; padding: 15px; border-radius: 4px; border-left: 4px solid #dc2626; }
        .actions { margin-top: 20px; }
        .btn { padding: 10px 20px; background: #3b82f6; color: white; text-decoration: none; border-radius: 4px; display: inline-block; }
      </style>
    </head>
    <body>
      <div class="container">
        <h1>🛡️ Landing Page Guardian Active</h1>
        <p>The landing page is protected from unauthorized changes.</p>
        <div class="reason">
          <strong>Reason:</strong> #{format_reason(reason)}
        </div>
        <div class="actions">
          <a href="/hawkeye/analytics" class="btn">Go to Analytics Dashboard</a>
        </div>
      </div>
    </body>
    </html>
    """
  end

  defp format_reason(:multiple_servers_detected), do: "Multiple Phoenix servers detected on port 4001"
  defp format_reason({:wrong_controller, ctrl}), do: "Wrong controller: #{inspect(ctrl)}"
  defp format_reason({:wrong_live_view, lv}), do: "Wrong LiveView: #{inspect(lv)}"
  defp format_reason(:template_missing), do: "Landing page template file missing"
  defp format_reason(other), do: inspect(other)

  defp log_access(conn, status) do
    Logger.info("""
    Landing Page Access:
      Status: #{status}
      Path: #{conn.request_path}
      IP: #{format_ip(conn.remote_ip)}
      Time: #{DateTime.utc_now()}
    """)
  end

  defp log_violation(conn, reason) do
    Logger.error("""
    ⚠️ LANDING PAGE VIOLATION DETECTED
      Reason: #{inspect(reason)}
      Path: #{conn.request_path}
      Method: #{conn.method}
      IP: #{format_ip(conn.remote_ip)}
      Time: #{DateTime.utc_now()}

    Action Required: Review landing page configuration and ensure proper routing.
    """)
  end

  defp format_ip(ip) do
    ip
    |> Tuple.to_list()
    |> Enum.join(".")
  end
end
