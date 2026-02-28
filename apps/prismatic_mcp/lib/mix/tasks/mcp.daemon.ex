defmodule Mix.Tasks.Mcp.Daemon do
  @moduledoc """
  Mix task for controlling the MCP Daemon.

  ## Usage

      # Start the daemon
      mix mcp.daemon start

      # Stop the daemon
      mix mcp.daemon stop

      # Restart the daemon
      mix mcp.daemon restart

      # Check status
      mix mcp.daemon status

      # Check health
      mix mcp.daemon health

      # View metrics (Prometheus format)
      mix mcp.daemon metrics

      # Install xbar plugin
      mix mcp.daemon install-xbar

      # Install launchd service (macOS)
      mix mcp.daemon install-launchd

      # Install systemd service (Linux)
      mix mcp.daemon install-systemd

  ## Options

      --pid-file    Path to PID file (default: /tmp/prismatic-mcp.pid)
      --log-file    Path to log file (default: /tmp/prismatic-mcp.log)
      --port        API port (default: 4000)
      --detach      Run in background (for start command)
  """

  use Mix.Task
  require Logger

  @shortdoc "Control the MCP Daemon"

  @default_pid_file "/tmp/prismatic-mcp.pid"
  @default_log_file "/tmp/prismatic-mcp.log"
  @xbar_plugin_dir "#{System.user_home()}/Library/Application Support/xbar/plugins"
  # Reserved for macOS launchd agent management
  # @launchd_agents_dir "#{System.user_home()}/Library/LaunchAgents"

  @impl Mix.Task
  def run(args) do
    {opts, args, _} =
      OptionParser.parse(args,
        switches: [
          pid_file: :string,
          log_file: :string,
          port: :integer,
          detach: :boolean,
          verbose: :boolean
        ],
        aliases: [p: :pid_file, l: :log_file, d: :detach, v: :verbose]
      )

    pid_file = Keyword.get(opts, :pid_file, @default_pid_file)
    log_file = Keyword.get(opts, :log_file, @default_log_file)
    detach = Keyword.get(opts, :detach, false)

    case args do
      ["start" | _] -> start_daemon(pid_file, log_file, detach, opts)
      ["stop" | _] -> stop_daemon(pid_file)
      ["restart" | _] -> restart_daemon(pid_file, log_file, detach, opts)
      ["status" | _] -> show_status(pid_file)
      ["health" | _] -> check_health()
      ["metrics" | _] -> show_metrics()
      ["install-xbar" | _] -> install_xbar()
      ["install-launchd" | _] -> install_launchd(opts)
      ["install-systemd" | _] -> install_systemd(opts)
      ["uninstall-xbar" | _] -> uninstall_xbar()
      ["uninstall-launchd" | _] -> uninstall_launchd()
      [] -> show_help()
      _ -> show_help()
    end
  end

  defp start_daemon(pid_file, log_file, detach, _opts) do
    Mix.shell().info("Starting MCP Daemon...")

    if daemon_running?(pid_file) do
      Mix.shell().error("Daemon is already running (PID: #{get_pid(pid_file)})")
      exit({:shutdown, 1})
    end

    Application.ensure_all_started(:prismatic_mcp)

    daemon_opts = [
      pid_file: pid_file,
      log_file: log_file,
      auto_restart: true
    ]

    case Prismatic.MCP.Daemon.start_link(daemon_opts) do
      {:ok, pid} ->
        Mix.shell().info("Daemon started successfully")
        Mix.shell().info("  PID: #{inspect(pid)}")
        Mix.shell().info("  PID File: #{pid_file}")
        Mix.shell().info("  Log File: #{log_file}")

        unless detach do
          Mix.shell().info("\nRunning in foreground. Press Ctrl+C to stop.")
          # Non-blocking daemon foreground mode with receive-based wait
          receive do
          after
            :infinity -> :ok
          end
        end

      {:error, reason} ->
        Mix.shell().error("Failed to start daemon: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp stop_daemon(pid_file) do
    Mix.shell().info("Stopping MCP Daemon...")

    case get_pid(pid_file) do
      nil ->
        Mix.shell().info("Daemon is not running")

      pid_str ->
        case Integer.parse(pid_str) do
          {pid_int, ""} ->
            send_signal(pid_int, :sigterm)
            wait_for_stop(pid_file, 10)
            cleanup_pid_file(pid_file)
            Mix.shell().info("Daemon stopped")

          _ ->
            Mix.shell().error("Invalid PID in file: #{pid_str}")
        end
    end
  end

  defp restart_daemon(pid_file, log_file, detach, opts) do
    stop_daemon(pid_file)
    # EVOLUTION FIX: Non-blocking daemon restart delay using receive/after
    receive do
    after
      1000 -> :ok
    end

    start_daemon(pid_file, log_file, detach, opts)
  end

  defp show_status(pid_file) do
    case get_pid(pid_file) do
      nil ->
        Mix.shell().info("Status: #{IO.ANSI.red()}STOPPED#{IO.ANSI.reset()}")
        Mix.shell().info("PID File: #{pid_file} (not found)")

      pid_str ->
        show_status_for_pid(pid_str, pid_file)
    end
  end

  defp show_status_for_pid(pid_str, pid_file) do
    case Integer.parse(pid_str) do
      {pid_int, ""} ->
        show_status_for_valid_pid(pid_int, pid_file)

      _ ->
        Mix.shell().error("Invalid PID in file")
    end
  end

  defp show_status_for_valid_pid(pid_int, pid_file) do
    if process_alive?(pid_int) do
      Application.ensure_all_started(:prismatic_mcp)
      display_daemon_status(pid_int)
    else
      Mix.shell().info("Status: #{IO.ANSI.red()}STOPPED#{IO.ANSI.reset()} (stale PID file)")
      cleanup_pid_file(pid_file)
    end
  end

  defp display_daemon_status(pid_int) do
    case Prismatic.MCP.Daemon.status() do
      %{state: :not_running} ->
        Mix.shell().info(
          "Status: #{IO.ANSI.yellow()}PROCESS RUNNING, DAEMON NOT RESPONDING#{IO.ANSI.reset()}"
        )

        Mix.shell().info("PID: #{pid_int}")

      status ->
        display_running_status(status)
    end
  end

  defp display_running_status(status) do
    color = state_color(status.state)

    Mix.shell().info(
      "Status: #{color}#{String.upcase(to_string(status.state))}#{IO.ANSI.reset()}"
    )

    Mix.shell().info("PID: #{status.pid}")
    Mix.shell().info("Uptime: #{status.uptime_human}")
    Mix.shell().info("Started: #{status.started_at}")
    Mix.shell().info("")
    Mix.shell().info("Metrics:")
    Mix.shell().info("  Requests: #{status.metrics.requests_total}")
    Mix.shell().info("  Errors: #{status.metrics.errors_total}")
    Mix.shell().info("  Last Heartbeat: #{status.metrics.last_heartbeat}")
    Mix.shell().info("")
    Mix.shell().info("Health: #{status.health.overall}")

    display_subsystems(status.health.subsystems)
  end

  defp state_color(:running), do: IO.ANSI.green()
  defp state_color(:degraded), do: IO.ANSI.yellow()
  defp state_color(_), do: IO.ANSI.red()

  defp display_subsystems(nil), do: :ok

  defp display_subsystems(subsystems) do
    Mix.shell().info("Subsystems:")

    Enum.each(subsystems, fn {name, state} ->
      icon = if state == :up, do: "✓", else: "✗"
      color = if state == :up, do: IO.ANSI.green(), else: IO.ANSI.red()
      Mix.shell().info("  #{color}#{icon}#{IO.ANSI.reset()} #{name}")
    end)
  end

  defp check_health do
    Application.ensure_all_started(:prismatic_mcp)

    case Prismatic.MCP.Daemon.health() do
      {:ok, health} ->
        color =
          case health.overall do
            :healthy -> IO.ANSI.green()
            :degraded -> IO.ANSI.yellow()
            _ -> IO.ANSI.red()
          end

        Mix.shell().info(
          "Health: #{color}#{String.upcase(to_string(health.overall))}#{IO.ANSI.reset()}"
        )

        Mix.shell().info("Last Check: #{health.last_check}")
        Mix.shell().info("")

        if health.subsystems do
          Mix.shell().info("Subsystems:")

          Enum.each(health.subsystems, fn {name, state} ->
            icon = if state == :up, do: "✓", else: "✗"
            c = if state == :up, do: IO.ANSI.green(), else: IO.ANSI.red()
            Mix.shell().info("  #{c}#{icon}#{IO.ANSI.reset()} #{name}")
          end)
        end

      {:error, reason} ->
        Mix.shell().error("Health check failed: #{inspect(reason)}")
    end
  end

  defp show_metrics do
    Application.ensure_all_started(:prismatic_mcp)

    metrics = Prismatic.MCP.Daemon.metrics()
    Mix.shell().info(metrics)
  end

  defp install_xbar do
    Mix.shell().info("Installing xbar plugin...")

    source =
      Path.join([
        Mix.Project.app_path(),
        "priv",
        "xbar",
        "prismatic-mcp.30s.sh"
      ])

    source =
      if File.exists?(source) do
        source
      else
        Path.join([
          File.cwd!(),
          "apps",
          "prismatic_mcp",
          "priv",
          "xbar",
          "prismatic-mcp.30s.sh"
        ])
      end

    unless File.exists?(source) do
      Mix.shell().error("xbar plugin not found at: #{source}")
      exit({:shutdown, 1})
    end

    target_dir = @xbar_plugin_dir
    target = Path.join(target_dir, "prismatic-mcp.30s.sh")

    File.mkdir_p!(target_dir)
    File.cp!(source, target)
    File.chmod!(target, 0o755)

    Mix.shell().info("xbar plugin installed to: #{target}")
    Mix.shell().info("")
    Mix.shell().info("To activate:")
    Mix.shell().info("  1. Open xbar")
    Mix.shell().info("  2. Click 'Open plugin folder' and verify plugin is present")
    Mix.shell().info("  3. Click 'Refresh all' to load the plugin")
    Mix.shell().info("")
    Mix.shell().info("Or install xbar if you haven't:")
    Mix.shell().info("  brew install --cask xbar")
  end

  defp uninstall_xbar do
    target = Path.join(@xbar_plugin_dir, "prismatic-mcp.30s.sh")

    if File.exists?(target) do
      File.rm!(target)
      Mix.shell().info("xbar plugin removed from: #{target}")
    else
      Mix.shell().info("xbar plugin not installed")
    end
  end

  defp install_launchd(opts) do
    alias Prismatic.MCP.Service.Generator

    Mix.shell().info("Installing launchd service...")

    # Parse options
    port = Keyword.get(opts, :port) |> parse_port()
    run_at_load = Keyword.get(opts, :run_at_load, true)

    # Build extra env from system environment (for API keys etc.)
    extra_env = build_extra_env()

    generator_opts = [
      port: port,
      run_at_load: run_at_load,
      mix_env: "prod",
      extra_env: extra_env
    ]

    case Generator.install_launchd(generator_opts) do
      {:ok, target} ->
        Mix.shell().info("launchd plist installed to: #{target}")
        Mix.shell().info("")
        Mix.shell().info("Environment auto-detected:")

        env = Generator.detect_environment()
        Mix.shell().info("  Elixir: #{env.elixir_path}")
        Mix.shell().info("  Working Dir: #{env.working_directory}")
        Mix.shell().info("  Home: #{env.home}")
        Mix.shell().info("")
        Mix.shell().info("To activate:")
        Mix.shell().info("  launchctl load #{target}")
        Mix.shell().info("")
        Mix.shell().info("To start:")
        Mix.shell().info("  launchctl start com.prismatic.mcp")
        Mix.shell().info("")
        Mix.shell().info("To stop:")
        Mix.shell().info("  launchctl stop com.prismatic.mcp")
        Mix.shell().info("")
        Mix.shell().info("To unload:")
        Mix.shell().info("  launchctl unload #{target}")

      {:error, reason} ->
        Mix.shell().error("Failed to install launchd service: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp parse_port(nil), do: nil
  defp parse_port(port) when is_integer(port), do: port
  defp parse_port(port) when is_binary(port), do: String.to_integer(port)

  defp build_extra_env do
    # Include common API keys if they exist in environment
    env_vars = [
      "CONTEXT7_API_KEY",
      "GITHUB_TOKEN",
      "OPENAI_API_KEY",
      "ANTHROPIC_API_KEY",
      "MCP_API_TOKEN"
    ]

    env_vars
    |> Enum.map(fn key -> {key, System.get_env(key)} end)
    |> Enum.filter(fn {_key, value} -> value != nil end)
  end

  defp uninstall_launchd do
    alias Prismatic.MCP.Service.Generator

    case Generator.uninstall_launchd() do
      :ok ->
        Mix.shell().info("launchd service removed successfully")

      {:error, :not_installed} ->
        Mix.shell().info("launchd service not installed")

      {:error, reason} ->
        Mix.shell().error("Failed to uninstall: #{inspect(reason)}")
    end
  end

  defp install_systemd(opts) do
    alias Prismatic.MCP.Service.Generator

    Mix.shell().info("Installing systemd service...")

    # Build extra env from system environment
    extra_env = build_extra_env()

    generator_opts = [
      mix_env: "prod",
      restart: Keyword.get(opts, :restart, "on-failure"),
      restart_sec: Keyword.get(opts, :restart_sec, 5),
      extra_env: extra_env
    ]

    case Generator.install_systemd(generator_opts) do
      {:ok, target} ->
        env = Generator.detect_environment()

        Mix.shell().info("systemd service installed to: #{target}")
        Mix.shell().info("")
        Mix.shell().info("Environment auto-detected:")
        Mix.shell().info("  Elixir: #{env.elixir_path}")
        Mix.shell().info("  Working Dir: #{env.working_directory}")
        Mix.shell().info("  User: #{env.user}")
        Mix.shell().info("")
        Mix.shell().info("To enable and start (user service):")
        Mix.shell().info("  systemctl --user daemon-reload")
        Mix.shell().info("  systemctl --user enable prismatic-mcp")
        Mix.shell().info("  systemctl --user start prismatic-mcp")
        Mix.shell().info("")
        Mix.shell().info("To check status:")
        Mix.shell().info("  systemctl --user status prismatic-mcp")
        Mix.shell().info("")
        Mix.shell().info("For system-wide service (requires root):")
        Mix.shell().info("  sudo cp #{target} /etc/systemd/system/")
        Mix.shell().info("  sudo systemctl daemon-reload")
        Mix.shell().info("  sudo systemctl enable prismatic-mcp")

      {:error, reason} ->
        Mix.shell().error("Failed to install systemd service: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp daemon_running?(pid_file) do
    case get_pid(pid_file) do
      nil ->
        false

      pid_str ->
        case Integer.parse(pid_str) do
          {pid_int, ""} -> process_alive?(pid_int)
          _ -> false
        end
    end
  end

  defp get_pid(pid_file) do
    case File.read(pid_file) do
      {:ok, content} -> String.trim(content)
      {:error, _} -> nil
    end
  end

  defp process_alive?(pid_int) do
    case System.cmd("kill", ["-0", "#{pid_int}"], stderr_to_stdout: true) do
      {_, 0} -> true
      _ -> false
    end
  end

  defp send_signal(pid_int, :sigterm) do
    System.cmd("kill", ["-TERM", "#{pid_int}"], stderr_to_stdout: true)
  end

  defp wait_for_stop(pid_file, 0), do: force_stop(pid_file)

  defp wait_for_stop(pid_file, attempts) do
    # EVOLUTION FIX: Non-blocking daemon stop polling using receive/after
    receive do
    after
      500 -> :ok
    end

    if daemon_running?(pid_file) do
      wait_for_stop(pid_file, attempts - 1)
    end
  end

  defp force_stop(pid_file) do
    case get_pid(pid_file) do
      nil ->
        :ok

      pid_str ->
        case Integer.parse(pid_str) do
          {pid_int, ""} ->
            System.cmd("kill", ["-KILL", "#{pid_int}"], stderr_to_stdout: true)

          _ ->
            :ok
        end
    end
  end

  defp cleanup_pid_file(pid_file) do
    File.rm(pid_file)
  rescue
    _ -> :ok
  end
end
