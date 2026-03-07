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
            url = "http://localhost:4000/api/mcp/#{endpoint}"

            case Finch.build(:get, url)
                 |> Finch.request(Prismatic.Finch, receive_timeout: 5000) do
              {:ok, %{status: 200}} ->
                Mix.shell().info("#{IO.ANSI.green()}✓#{IO.ANSI.reset()} /api/mcp/#{endpoint}")

              {:ok, %{status: status}} ->
                Mix.shell().info(
                  "#{IO.ANSI.yellow()}⚠#{IO.ANSI.reset()} /api/mcp/#{endpoint} (HTTP #{status})"
                )

              {:error, _} ->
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

  defp check_health do
    # Start Finch if not already started
    {:ok, _} = Application.ensure_all_started(:finch)

    # Start our Finch pool if not started
    unless Process.whereis(Prismatic.Finch) do
      {:ok, _} =
        Finch.start_link(
          name: Prismatic.Finch,
          pools: %{default: [size: 10, count: 1]}
        )
    end

    case Finch.build(:get, get_mcp_health_url())
         |> Finch.request(Prismatic.Finch, receive_timeout: 5000) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e -> {:error, e}
  end
end
