defmodule Mix.Tasks.Health.Check.WebChecker do
  @moduledoc """
  Web interface health checker for the doctor task.

  Validates Phoenix web components:
  - Endpoint health
  - LiveView functionality
  - Session management
  - Asset compilation
  """

  def check_all(opts) do
    [
      check_endpoint(opts),
      check_liveview(opts),
      check_sessions(opts),
      check_assets(opts)
    ]
    |> List.flatten()
  end

  def check_endpoint(_opts) do
    try do
      case Process.whereis(PrismaticWeb.Endpoint) do
        nil ->
          %{
            name: "Phoenix Endpoint",
            status: :critical,
            message: "Web endpoint not running"
          }

        pid when is_pid(pid) ->
          # Check if endpoint is accepting connections
          port = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)[:http][:port] || 4000

          case :gen_tcp.connect('localhost', port, [], 1000) do
            {:ok, socket} ->
              :gen_tcp.close(socket)

              %{
                name: "Phoenix Endpoint",
                status: :ok,
                message: "Web endpoint accepting connections on port #{port}"
              }

            {:error, reason} ->
              %{
                name: "Phoenix Endpoint",
                status: :error,
                message: "Web endpoint not accepting connections",
                details: inspect(reason)
              }
          end
      end
    rescue
      error ->
        %{
          name: "Phoenix Endpoint",
          status: :critical,
          message: "Endpoint check failed",
          details: inspect(error)
        }
    end
  end

  def check_liveview(_opts) do
    try do
      # Check if LiveView supervision tree is running
      case Process.whereis(Phoenix.LiveView.Socket) do
        nil ->
          # LiveView socket might not be registered globally, check differently
          check_liveview_alternative()

        _pid ->
          %{
            name: "LiveView System",
            status: :ok,
            message: "LiveView system running"
          }
      end
    rescue
      error ->
        %{
          name: "LiveView System",
          status: :critical,
          message: "LiveView check failed",
          details: inspect(error)
        }
    end
  end

  defp check_liveview_alternative do
    # Check if LiveView is configured in the endpoint
    try do
      endpoint_config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint, [])
      live_view_config = endpoint_config[:live_view]

      if live_view_config do
        %{
          name: "LiveView System",
          status: :ok,
          message: "LiveView configured in endpoint"
        }
      else
        %{
          name: "LiveView System",
          status: :warning,
          message: "LiveView configuration not found"
        }
      end
    rescue
      error ->
        %{
          name: "LiveView System",
          status: :error,
          message: "LiveView configuration check failed",
          details: inspect(error)
        }
    end
  end

  def check_sessions(_opts) do
    try do
      # Check session storage configuration
      endpoint_config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint, [])
      session_config = get_in(endpoint_config, [:session_store])

      case session_config do
        nil ->
          %{
            name: "Session Management",
            status: :warning,
            message: "Session store not configured"
          }

        _store ->
          # Try to test session functionality
          check_session_store()
      end
    rescue
      error ->
        %{
          name: "Session Management",
          status: :critical,
          message: "Session check failed",
          details: inspect(error)
        }
    end
  end

  defp check_session_store do
    # This is a basic check - in production you might want to test actual session operations
    %{
      name: "Session Management",
      status: :ok,
      message: "Session store configured"
    }
  end

  def check_assets(_opts) do
    try do
      # Check if asset files exist
      asset_checks = [
        check_css_assets(),
        check_js_assets(),
        check_static_assets()
      ]

      asset_checks
    rescue
      error ->
        [
          %{
            name: "Asset Compilation",
            status: :critical,
            message: "Asset check failed",
            details: inspect(error)
          }
        ]
    end
  end

  defp check_css_assets do
    css_path = "priv/static/assets/app.css"

    if File.exists?(css_path) do
      file_stat = File.stat!(css_path)
      size_kb = div(file_stat.size, 1024)

      %{
        name: "CSS Assets",
        status: :ok,
        message: "CSS compiled (#{size_kb} KB)"
      }
    else
      %{
        name: "CSS Assets",
        status: :warning,
        message: "CSS assets not found - may need compilation"
      }
    end
  end

  defp check_js_assets do
    js_path = "priv/static/assets/app.js"

    if File.exists?(js_path) do
      file_stat = File.stat!(js_path)
      size_kb = div(file_stat.size, 1024)

      %{
        name: "JavaScript Assets",
        status: :ok,
        message: "JavaScript compiled (#{size_kb} KB)"
      }
    else
      %{
        name: "JavaScript Assets",
        status: :warning,
        message: "JavaScript assets not found - may need compilation"
      }
    end
  end

  defp check_static_assets do
    static_dir = "priv/static"

    if File.dir?(static_dir) do
      asset_count = Path.wildcard("#{static_dir}/**/*") |> length()

      %{
        name: "Static Assets",
        status: :ok,
        message: "#{asset_count} static assets available"
      }
    else
      %{
        name: "Static Assets",
        status: :error,
        message: "Static assets directory not found"
      }
    end
  end
end
