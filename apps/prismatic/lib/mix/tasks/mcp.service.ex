defmodule Mix.Tasks.Mcp.Service do
  @moduledoc """
  Manage the Prismatic MCP server as a macOS service.

  This task provides control over the MCP server running as a LaunchAgent
  service on macOS, enabling persistent operation for Claude Code cooperation
  and multi-instance development coordination.

  ## Commands

      # Show service status
      mix mcp.service
      mix mcp.service status

      # Install the service (first-time setup)
      mix mcp.service install

      # Start/stop/restart the service
      mix mcp.service start
      mix mcp.service stop
      mix mcp.service restart

      # Uninstall the service
      mix mcp.service uninstall

      # View logs
      mix mcp.service logs
      mix mcp.service logs --lines 50
      mix mcp.service tail

      # Health check
      mix mcp.service health

      # Show service information
      mix mcp.service info

  ## Service Features

  - **Automatic startup**: Service starts on user login
  - **Auto-restart**: Service restarts automatically on crash
  - **Health monitoring**: Built-in health check endpoints
  - **Log management**: Centralized logging with rotation
  - **MCP coordination**: Enables multi-instance Claude Code cooperation

  ## Service Endpoints (when running)

  - `GET /api/mcp/health` - Health check
  - `GET /api/mcp/describe` - System manifest
  - `GET /api/mcp/state` - Runtime state
  - `GET /api/mcp/tools` - Available tools
  - `POST /api/mcp/jsonrpc` - JSON-RPC 2.0 endpoint
  - `GET /api/mcp/events` - Server-Sent Events stream

  ## Configuration

  The service is configured via the plist file at:
  `~/Library/LaunchAgents/com.prismatic.mcp-server.plist`

  Environment variables can be set in `.envrc.local` at the project root.
  """

  use Mix.Task
  require Logger

  @shortdoc "Manage MCP server as macOS service"

  @service_script "scripts/mcp-service/prismatic-mcp-service.sh"

  # Probe defaults: a 5 s budget per request, no retries and no redirects (a
  # health probe must report the first answer, not mask a flapping server or
  # report a page it was redirected to), and the raw body so the health payload
  # is decoded explicitly with a typed error.
  @probe_req_options [receive_timeout: 5_000, retry: false, redirect: false, decode_body: false]

  @impl Mix.Task
  def run(args) do
    {opts, args, _} =
      OptionParser.parse(args,
        strict: [
          lines: :integer,
          json: :boolean,
          verbose: :boolean
        ],
        aliases: [
          n: :lines,
          j: :json,
          v: :verbose
        ]
      )

    command = List.first(args) || "status"

    project_root = File.cwd!()
    script_path = Path.join(project_root, @service_script)

    unless File.exists?(script_path) do
      Mix.raise("""
      MCP service script not found at: #{script_path}

      Please ensure the script exists by running:
        cd #{project_root}
        ls -la scripts/mcp-service/
      """)
    end

    case command do
      "status" -> cmd_status(script_path, opts)
      "start" -> cmd_run(script_path, "start", opts)
      "stop" -> cmd_run(script_path, "stop", opts)
      "restart" -> cmd_run(script_path, "restart", opts)
      "install" -> cmd_run(script_path, "install", opts)
      "uninstall" -> cmd_run(script_path, "uninstall", opts)
      "logs" -> cmd_logs(script_path, opts)
      "tail" -> cmd_tail(script_path, opts)
      "health" -> cmd_health(opts)
      "info" -> cmd_info(script_path, opts)
      "help" -> cmd_help()
      _ -> cmd_help_unknown(command)
    end
  end

  defp get_mcp_health_url do
    Application.get_env(:prismatic, :mcp_health_url) ||
      System.get_env("MCP_HEALTH_URL") ||
      "http://localhost:4000/api/mcp/health"
  end

  defp cmd_status(script_path, opts) do
    if Map.get(opts, :json) do
      cmd_status_json()
    else
      run_script(script_path, ["status"])
    end
  end

  defp cmd_status_json do
    status = %{
      installed: service_installed?(),
      loaded: service_loaded?(),
      running: service_running?(),
      healthy: mcp_healthy?(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    IO.puts(Jason.encode!(status, pretty: true))
  end

  defp cmd_run(script_path, command, _opts) do
    run_script(script_path, [command])
  end

  defp cmd_logs(script_path, opts) do
    lines = Map.get(opts, :lines, 100)
    run_script(script_path, ["logs", to_string(lines)])
  end

  defp cmd_tail(script_path, _opts) do
    # Use System.cmd with :into to stream output
    port =
      Port.open({:spawn_executable, script_path}, [
        :binary,
        :exit_status,
        :use_stdio,
        args: ["tail"]
      ])

    tail_loop(port)
  end

  defp tail_loop(port) do
    receive do
      {^port, {:data, data}} ->
        IO.write(data)
        tail_loop(port)

      {^port, {:exit_status, _status}} ->
        :ok

      :stop ->
        Port.close(port)
        :ok
    end
  end

  defp cmd_health(opts) do
    Mix.shell().info("\n#{IO.ANSI.blue()}Checking MCP Server Health...#{IO.ANSI.reset()}\n")

    case check_health() do
      {:ok, response} ->
        Mix.shell().info("#{IO.ANSI.green()}✓#{IO.ANSI.reset()} MCP server is healthy\n")

        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(response, pretty: true))
        else
          Mix.shell().info("Response:")
          IO.puts(Jason.encode!(response, pretty: true))
        end

        # Check additional endpoints
        unless Map.get(opts, :json) do
          Mix.shell().info(
            "\n#{IO.ANSI.cyan()}ℹ#{IO.ANSI.reset()} Checking additional endpoints...\n"
          )

          endpoints = ["describe", "state", "tools"]

          for endpoint <- endpoints do
            case probe_endpoint(endpoint) do
              :ok ->
                Mix.shell().info("#{IO.ANSI.green()}✓#{IO.ANSI.reset()} /api/mcp/#{endpoint}")

              {:error, {:http_error, status}} ->
                Mix.shell().info(
                  "#{IO.ANSI.yellow()}⚠#{IO.ANSI.reset()} /api/mcp/#{endpoint} (HTTP #{status})"
                )

              {:error, _reason} ->
                Mix.shell().info(
                  "#{IO.ANSI.red()}✗#{IO.ANSI.reset()} /api/mcp/#{endpoint} (failed)"
                )
            end
          end
        end

      {:error, reason} ->
        Mix.shell().error("#{IO.ANSI.red()}✗#{IO.ANSI.reset()} MCP server is not healthy")
        Mix.shell().error("Error: #{inspect(reason)}")

        Mix.shell().info("""

        Troubleshooting:
          1. Check if the service is running: mix mcp.service status
          2. View logs: mix mcp.service logs
          3. Try starting the service: mix mcp.service start
        """)
    end
  end

  defp cmd_info(script_path, _opts) do
    run_script(script_path, ["info"])
  end

  defp cmd_help do
    Mix.shell().info("""
    #{IO.ANSI.blue()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}
    #{IO.ANSI.blue()}  #{IO.ANSI.bright()}Prismatic MCP Service Manager#{IO.ANSI.reset()}
    #{IO.ANSI.blue()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}

    #{IO.ANSI.bright()}Usage:#{IO.ANSI.reset()}
      mix mcp.service [command] [options]

    #{IO.ANSI.bright()}Commands:#{IO.ANSI.reset()}
      status      Show service status (default)
      start       Start the MCP service
      stop        Stop the MCP service
      restart     Restart the MCP service
      install     Install the service (first-time setup)
      uninstall   Uninstall the service
      logs        Show recent logs
      tail        Tail logs in real-time
      health      Check MCP server health
      info        Show service configuration info
      help        Show this help message

    #{IO.ANSI.bright()}Options:#{IO.ANSI.reset()}
      --lines, -n   Number of log lines to show (default: 100)
      --json, -j    Output in JSON format
      --verbose, -v Verbose output

    #{IO.ANSI.bright()}Examples:#{IO.ANSI.reset()}
      mix mcp.service install       # First-time setup
      mix mcp.service start         # Start the service
      mix mcp.service status --json # Get status as JSON
      mix mcp.service logs -n 50    # Show last 50 log lines
      mix mcp.service health        # Check server health

    #{IO.ANSI.bright()}Service Features:#{IO.ANSI.reset()}
      - Automatic startup on user login
      - Auto-restart on crash
      - Health monitoring with endpoints
      - Centralized logging
      - Multi-instance Claude Code coordination
    """)
  end

  defp cmd_help_unknown(command) do
    Mix.shell().error("Unknown command: #{command}\n")
    cmd_help()
  end

  # Helper functions

  defp run_script(script_path, args) do
    case System.cmd(script_path, args, into: IO.stream(:stdio, :line)) do
      {_, 0} -> :ok
      {_, code} -> Mix.raise("Command failed with exit code #{code}")
    end
  end

  defp service_installed? do
    plist_path =
      Path.join([
        System.get_env("HOME"),
        "Library",
        "LaunchAgents",
        "com.prismatic.mcp-server.plist"
      ])

    File.exists?(plist_path)
  end

  defp service_loaded? do
    case System.cmd("launchctl", ["list"], stderr_to_stdout: true) do
      {output, 0} ->
        String.contains?(output, "com.prismatic.mcp-server")

      _ ->
        false
    end
  end

  defp service_running? do
    case System.cmd("launchctl", ["list"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> Enum.any?(fn line ->
          String.contains?(line, "com.prismatic.mcp-server") and
            not String.starts_with?(String.trim(line), "-")
        end)

      _ ->
        false
    end
  end

  defp mcp_healthy? do
    case check_health() do
      {:ok, _} -> true
      _ -> false
    end
  end

  @doc false
  # Seam for tests: `req_options` are merged over the probe defaults, so a test
  # can inject `plug: {Req.Test, stub_name}` without a live server, and an
  # optional `:url` overrides the configured health URL.
  #
  # This task probes an MCP server running in another OS process; it does not
  # boot the :prismatic application. It must therefore neither start nor dial
  # `Prismatic.Finch`: that pool belongs to the application's supervision tree,
  # and lazily starting a Finch instance under that name here made this task a
  # second, unsupervised owner of the name with different pool options. Req
  # brings its own supervised `Req.Finch` pool once the :req application runs.
  @spec check_health(keyword()) :: {:ok, term()} | {:error, term()}
  def check_health(req_options \\ []) when is_list(req_options) do
    case probe_get(Keyword.put_new_lazy(req_options, :url, &get_mcp_health_url/0)) do
      {:ok, %Req.Response{status: 200, body: body}} -> decode_health_body(body)
      {:ok, %Req.Response{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc false
  # Seam for tests, like check_health/1: probes one of the additional
  # /api/mcp/<endpoint> routes listed by `mix mcp.service health`.
  @spec probe_endpoint(String.t(), keyword()) :: :ok | {:error, term()}
  def probe_endpoint(endpoint, req_options \\ [])
      when is_binary(endpoint) and is_list(req_options) do
    url = "http://localhost:4000/api/mcp/#{endpoint}"

    case probe_get(Keyword.put_new(req_options, :url, url)) do
      {:ok, %Req.Response{status: 200}} -> :ok
      {:ok, %Req.Response{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  # Every probe goes through here, so each one validates its URL and starts the
  # :req application itself instead of relying on an earlier call having done so.
  defp probe_get(req_options) do
    {url, req_options} = Keyword.pop!(req_options, :url)

    with {:ok, uri} <- validate_probe_url(url),
         :ok <- ensure_req_started() do
      Req.get(uri, Keyword.merge(@probe_req_options, req_options))
    end
  end

  # Finch.build/4 raises ArgumentError on a URL without an http(s) scheme or a
  # host (e.g. MCP_HEALTH_URL=localhost:4000/api/mcp/health). Reject it here as
  # a typed error, so `status --json` still reports `"healthy": false` instead
  # of aborting with a stack trace. The URL itself is not echoed: it may carry
  # userinfo credentials, and the reason is printed by `mix mcp.service health`.
  defp validate_probe_url(url) when is_binary(url) do
    case URI.new(url) do
      {:ok, %URI{scheme: scheme, host: host} = uri}
      when scheme in ["http", "https"] and is_binary(host) and host != "" ->
        {:ok, uri}

      _invalid ->
        {:error, :invalid_url}
    end
  end

  defp validate_probe_url(_url), do: {:error, :invalid_url}

  defp ensure_req_started do
    case Application.ensure_all_started(:req) do
      {:ok, _started} -> :ok
      {:error, reason} -> {:error, {:req_not_started, reason}}
    end
  end

  defp decode_health_body(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, %Jason.DecodeError{} = error} -> {:error, {:invalid_json, error}}
    end
  end
end
