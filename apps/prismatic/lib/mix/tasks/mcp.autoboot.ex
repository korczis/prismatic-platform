defmodule Mix.Tasks.Mcp.Autoboot do
  @moduledoc """
  Mix task for MCP Auto-Boot Orchestration.

  Provides command-line interface for automatic MCP server infrastructure
  management. Coordinates all 25+ MCP servers with dependency management
  and health validation.

  ## Usage

      # Start all servers with orchestration
      mix mcp.autoboot start --all-servers

      # Check status of orchestrator and all servers
      mix mcp.autoboot status

      # Comprehensive health check across entire ecosystem
      mix mcp.autoboot health

      # Attempt automatic recovery of failed servers
      mix mcp.autoboot recover

      # Stop all servers gracefully
      mix mcp.autoboot stop

      # Show detailed server information
      mix mcp.autoboot info --server context7

      # Quick status check for automation
      mix mcp.autoboot ready

  ## Options

      --all-servers    Start all enabled servers (default for start command)
      --server NAME    Target specific server for info/restart commands
      --timeout SEC    Override default timeout in seconds
      --verbose        Enable verbose output
      --quiet          Minimal output (status codes only)
      --format FORMAT  Output format: text (default), json, table

  ## Integration

  This task leverages existing infrastructure:
  - `Prismatic.MCP.Daemon` - Production daemon with health monitoring
  - `Prismatic.MCP.AutoBootOrchestrator` - 4-phase startup coordination
  - `Prismatic.MCP.ServerManager` - Individual server lifecycle
  - `Prismatic.MCP.HealthAggregator` - Unified health monitoring

  ## Examples

      # Standard startup sequence
      mix mcp.autoboot start

      # Check if everything is ready
      mix mcp.autoboot ready && echo "MCP infrastructure ready"

      # Health check with JSON output for monitoring
      mix mcp.autoboot health --format json

      # Restart specific failed server
      mix mcp.autoboot info --server context7
      mix mcp.autoboot recover --server context7

  ## Opt-in auto-boot

  The orchestrator is dormant unless auto-boot is enabled (#2089; see `config/runtime.exs`,
  `PRISMATIC_MCP_AUTOBOOT`). `start` enables it for this run, which boots the fleet when the
  orchestrator initialises, so running it is an explicit server deployment. Every other
  subcommand leaves it dormant: `restart --server` goes to `ServerManager` directly, and
  `recover` only ever recovers servers that this BEAM's orchestrator started, so on its own
  it is refused (`{:error, :not_enabled}`) and exits 1 instead of reporting a recovery that
  could not run.

  ## Exit Codes

  - 0: Success
  - 1: General error
  - 2: Server not ready/healthy
  - 3: Configuration error
  - 4: Timeout error

  ## Integration with Existing Commands

  This task complements existing `mix mcp.daemon` commands:
  - `mix mcp.daemon` - Controls the base daemon infrastructure
  - `mix mcp.autoboot` - Orchestrates all servers on top of daemon
  """

  use Mix.Task
  require Logger

  alias Prismatic.MCP.{AutoBootOrchestrator, HealthAggregator, ServerManager}

  @shortdoc "Orchestrate MCP auto-boot infrastructure"

  @startup_timeout 120_000

  # Commands that make this BEAM an explicit MCP server deployment (#2089). Enabling auto-boot
  # boots the fleet in AutoBootOrchestrator.init/1, so only `start` may do it.
  @autoboot_commands ~w(start)

  @impl Mix.Task
  def run(args) do
    {opts, args, invalid} =
      OptionParser.parse(args,
        switches: [
          all_servers: :boolean,
          server: :string,
          timeout: :integer,
          verbose: :boolean,
          quiet: :boolean,
          format: :string,
          help: :boolean
        ],
        aliases: [
          s: :server,
          t: :timeout,
          v: :verbose,
          q: :quiet,
          f: :format,
          h: :help
        ]
      )

    if Enum.any?(invalid) do
      Mix.shell().error("Invalid options: #{inspect(invalid)}")
      show_help()
      exit({:shutdown, 1})
    end

    if Keyword.get(opts, :help) do
      show_help()
      exit({:shutdown, 0})
    end

    enable_autoboot(args)

    # Ensure the MCP application is started
    ensure_mcp_application_started()

    # Configure output format
    format = Keyword.get(opts, :format, "text")
    verbose = Keyword.get(opts, :verbose, false)
    quiet = Keyword.get(opts, :quiet, false)

    output_config = %{
      format: format,
      verbose: verbose,
      quiet: quiet
    }

    # Execute the command
    case args do
      ["start" | _] -> handle_start_command(opts, output_config)
      ["stop" | _] -> handle_stop_command(opts, output_config)
      ["status" | _] -> handle_status_command(opts, output_config)
      ["health" | _] -> handle_health_command(opts, output_config)
      ["recover" | _] -> handle_recover_command(opts, output_config)
      ["info" | _] -> handle_info_command(opts, output_config)
      ["ready" | _] -> handle_ready_command(opts, output_config)
      ["restart" | _] -> handle_restart_command(opts, output_config)
      # Default to status
      [] -> handle_status_command(opts, output_config)
      _ -> show_help() && exit({:shutdown, 1})
    end
  end

  @doc """
  Returns `true` for the subcommands that enable MCP auto-boot for this run, which is only
  `start`. Every other subcommand leaves the orchestrator dormant.
  """
  @spec autoboot_command?([String.t()]) :: boolean()
  def autoboot_command?([command | _rest]), do: command in @autoboot_commands
  def autoboot_command?(_args), do: false

  @doc """
  Loads the runtime configuration, then enables MCP auto-boot when `args` is an
  `autoboot_command?/1`. Must run before the MCP application starts.

  Why in this order: the supervised orchestrator reads the setting in `init/1`, and
  ensure_orchestrator_started/0 never restarts an already-running one. `app.config` applies
  config/runtime.exs, which sets `autoboot` from PRISMATIC_MCP_AUTOBOOT; run after this
  call it would overwrite the `true`. Mix runs a task once per invocation, so loading it
  here first means no later `app.config` or `app.start` can apply it again. `load_config`
  replaces the `app.config` run (a test seam).
  """
  @spec enable_autoboot([String.t()], (-> term())) :: :ok
  def enable_autoboot(args, load_config \\ fn -> Mix.Task.run("app.config") end) do
    load_config.()
    if autoboot_command?(args), do: Application.put_env(:prismatic_mcp, :autoboot, true)
    :ok
  end

  # =============================================================================
  # Command Handlers
  # =============================================================================

  defp handle_start_command(opts, output_config) do
    timeout = Keyword.get(opts, :timeout, @startup_timeout)

    output_info("Starting MCP Auto-Boot Orchestrator...", output_config)

    # Ensure orchestrator is running
    case ensure_orchestrator_started() do
      :ok ->
        output_success("Orchestrator started", output_config)

      {:error, reason} ->
        output_error("Failed to start orchestrator: #{inspect(reason)}", output_config)
        exit({:shutdown, 1})
    end

    # Start all servers
    case AutoBootOrchestrator.start_all_servers() do
      :ok ->
        output_info("Server startup initiated...", output_config)
        wait_for_startup_completion(timeout, output_config)

      # The orchestrator booted on init because this task enabled auto-boot (#2089).
      {:error, {:already_starting, phase}} ->
        output_info("Server startup already in progress (#{phase})...", output_config)
        wait_for_startup_completion(timeout, output_config)

      {:error, reason} ->
        output_error("Failed to start servers: #{inspect(reason)}", output_config)
        exit({:shutdown, 1})
    end
  end

  defp handle_stop_command(_opts, output_config) do
    output_info("Stopping all MCP servers...", output_config)

    case AutoBootOrchestrator.stop_all_servers() do
      :ok ->
        output_success("All servers stopped successfully", output_config)

      {:error, reason} ->
        output_error("Error stopping servers: #{inspect(reason)}", output_config)
        exit({:shutdown, 1})
    end
  end

  defp handle_status_command(_opts, output_config) do
    case AutoBootOrchestrator.get_status() do
      %{} = status ->
        output_status(status, output_config)

      {:error, reason} ->
        output_error("Failed to get status: #{inspect(reason)}", output_config)
        exit({:shutdown, 1})
    end
  rescue
    error ->
      output_error("Orchestrator not available: #{inspect(error)}", output_config)
      suggest_start_command(output_config)
      exit({:shutdown, 2})
  end

  defp handle_health_command(_opts, output_config) do
    case HealthAggregator.get_health_overview() do
      {:ok, health} ->
        output_health(health, output_config)

        # Set appropriate exit code based on health
        case Map.get(health, :overall, %{}) do
          %{level: level} when level in [:critical, :degraded] ->
            exit({:shutdown, 2})

          _ ->
            exit({:shutdown, 0})
        end

      {:error, reason} ->
        output_error("Health check failed: #{inspect(reason)}", output_config)
        exit({:shutdown, 1})
    end
  rescue
    error ->
      output_error("Health aggregator not available: #{inspect(error)}", output_config)
      exit({:shutdown, 2})
  end

  defp handle_recover_command(opts, output_config) do
    server_name = Keyword.get(opts, :server)

    if server_name do
      output_info("Attempting recovery for server: #{server_name}", output_config)
      recover_specific_server(server_name, output_config)
    else
      output_info("Attempting recovery for all failed servers...", output_config)
      recover_all_servers(output_config)
    end
  end

  defp handle_info_command(opts, output_config) do
    server_name = Keyword.get(opts, :server)

    if server_name do
      show_server_info(server_name, output_config)
    else
      output_error("--server option is required for info command", output_config)
      exit({:shutdown, 1})
    end
  end

  defp handle_ready_command(_opts, output_config) do
    case AutoBootOrchestrator.ready?() do
      true ->
        output_success("MCP infrastructure is ready", output_config)
        exit({:shutdown, 0})

      false ->
        output_warning("MCP infrastructure is not ready", output_config)
        exit({:shutdown, 2})
    end
  rescue
    error ->
      output_error("Cannot determine readiness: #{inspect(error)}", output_config)
      exit({:shutdown, 2})
  end

  defp handle_restart_command(opts, output_config) do
    server_name = Keyword.get(opts, :server)

    if server_name do
      output_info("Restarting server: #{server_name}", output_config)

      case ServerManager.restart_server(server_name) do
        :ok ->
          output_success("Server #{server_name} restarted successfully", output_config)

        {:error, reason} ->
          output_error("Failed to restart #{server_name}: #{inspect(reason)}", output_config)
          exit({:shutdown, 1})
      end
    else
      output_error("--server option is required for restart command", output_config)
      exit({:shutdown, 1})
    end
  end

  # =============================================================================
  # Helper Functions
  # =============================================================================

  defp ensure_mcp_application_started do
    case Application.ensure_all_started(:prismatic_mcp) do
      {:ok, _} ->
        :ok

      {:error, reason} ->
        Mix.shell().error("Failed to start MCP application: #{inspect(reason)}")
        exit({:shutdown, 3})
    end
  end

  defp ensure_orchestrator_started do
    case Process.whereis(AutoBootOrchestrator) do
      nil ->
        # Start the orchestrator
        case AutoBootOrchestrator.start_link([]) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
          {:error, reason} -> {:error, reason}
        end

      _pid ->
        :ok
    end
  end

  defp wait_for_startup_completion(timeout, output_config) do
    start_time = System.monotonic_time(:millisecond)
    # Check every 2 seconds
    check_interval = 2_000

    wait_loop(start_time, timeout, check_interval, output_config)
  end

  defp wait_loop(start_time, timeout, check_interval, output_config) do
    elapsed = System.monotonic_time(:millisecond) - start_time

    if elapsed > timeout do
      output_error("Startup timeout after #{timeout}ms", output_config)
      exit({:shutdown, 4})
    end

    case AutoBootOrchestrator.get_status() do
      %{phase: :ready, essential_healthy: true} ->
        output_success("MCP infrastructure ready!", output_config)
        show_startup_summary(output_config)

      %{phase: :error, errors: errors} ->
        output_error("Startup failed with errors: #{inspect(errors)}", output_config)
        exit({:shutdown, 1})

      %{phase: phase} ->
        output_info("Startup phase: #{phase}... (#{elapsed}ms elapsed)", output_config)

        receive do
        after
          check_interval -> :ok
        end

        wait_loop(start_time, timeout, check_interval, output_config)
    end
  end

  defp recover_all_servers(output_config) do
    case AutoBootOrchestrator.recover_failed_servers() do
      :ok ->
        output_success("Recovery attempt completed", output_config)

        # Check if recovery was successful
        case HealthAggregator.get_health_overview() do
          {:ok, %{overall: %{level: level}}} when level in [:healthy, :warning] ->
            output_success("Recovery successful - infrastructure healthy", output_config)

          {:ok, health} ->
            output_warning("Recovery partially successful", output_config)
            show_recovery_recommendations(health, output_config)

          {:error, reason} ->
            output_error("Cannot verify recovery status: #{inspect(reason)}", output_config)
        end

      {:error, reason} ->
        output_error(
          "Recovery failed: #{AutoBootOrchestrator.refusal_message(reason)}",
          output_config
        )

        exit({:shutdown, 1})
    end
  end

  defp recover_specific_server(server_name, output_config) do
    case ServerManager.restart_server(server_name) do
      :ok ->
        output_success("Server #{server_name} recovery initiated", output_config)

        # Verify the server is now healthy
        # Give it time to start
        receive do
        after
          3000 -> :ok
        end

        case ServerManager.get_server_status(server_name) do
          {:ok, %{status: :running}} ->
            output_success("Server #{server_name} is now running", output_config)

          {:ok, %{status: status}} ->
            output_warning("Server #{server_name} status: #{status}", output_config)

          {:error, reason} ->
            output_error("Cannot verify #{server_name} status: #{inspect(reason)}", output_config)
        end

      {:error, reason} ->
        output_error("Failed to restart #{server_name}: #{inspect(reason)}", output_config)
        exit({:shutdown, 1})
    end
  end

  defp show_server_info(server_name, output_config) do
    case ServerManager.get_server_status(server_name) do
      {:ok, server_info} ->
        output_server_details(server_name, server_info, output_config)

      {:error, :server_not_found} ->
        output_error("Server '#{server_name}' not found", output_config)
        list_available_servers(output_config)
        exit({:shutdown, 1})

      {:error, reason} ->
        output_error("Failed to get server info: #{inspect(reason)}", output_config)
        exit({:shutdown, 1})
    end
  end

  defp show_startup_summary(output_config) do
    case AutoBootOrchestrator.get_status() do
      %{servers: servers} = status ->
        if output_config.format == "json" do
          output_json(status, output_config)
        else
          unless output_config.quiet do
            Mix.shell().info("")
            Mix.shell().info("📊 Startup Summary:")

            Mix.shell().info(
              "  Essential: #{servers.essential.healthy}/#{servers.essential.total}"
            )

            Mix.shell().info(
              "  Important: #{servers.important.healthy}/#{servers.important.total}"
            )

            Mix.shell().info("  Optional:  #{servers.optional.healthy}/#{servers.optional.total}")
          end
        end

      error ->
        output_error("Cannot get startup summary: #{inspect(error)}", output_config)
    end
  end

  defp show_recovery_recommendations(%{recommendations: recommendations}, output_config) do
    if output_config.format == "json" do
      output_json(%{recommendations: recommendations}, output_config)
    else
      unless output_config.quiet do
        Mix.shell().info("")
        Mix.shell().info("🔧 Recovery Recommendations:")

        recommendations
        # Show top 5 recommendations
        |> Enum.take(5)
        |> Enum.each(fn rec ->
          priority_color =
            case rec.priority do
              :critical -> IO.ANSI.red()
              :high -> IO.ANSI.yellow()
              _ -> IO.ANSI.white()
            end

          Mix.shell().info(
            "  #{priority_color}#{String.upcase(to_string(rec.priority))}#{IO.ANSI.reset()}: #{rec.description}"
          )

          if output_config.verbose do
            Enum.each(rec.commands, fn cmd ->
              Mix.shell().info("    $ #{cmd}")
            end)
          end
        end)
      end
    end
  end

  defp list_available_servers(output_config) do
    case ServerManager.list_servers() do
      servers when is_list(servers) ->
        output_info("Available servers:", output_config)

        servers
        # Show first 10
        |> Enum.take(10)
        |> Enum.each(fn server ->
          status_color =
            case server.status do
              :running -> IO.ANSI.green()
              :failed -> IO.ANSI.red()
              _ -> IO.ANSI.yellow()
            end

          Mix.shell().info("  #{status_color}#{server.name}#{IO.ANSI.reset()} (#{server.status})")
        end)

        if length(servers) > 10 do
          Mix.shell().info("  ... and #{length(servers) - 10} more")
        end

      [] ->
        output_warning("No servers configured", output_config)

      error ->
        output_error("Cannot list servers: #{inspect(error)}", output_config)
    end
  end

  defp suggest_start_command(output_config) do
    unless output_config.quiet do
      Mix.shell().info("")
      Mix.shell().info("💡 To start the MCP infrastructure:")
      Mix.shell().info("   mix mcp.autoboot start")
    end
  end

  # =============================================================================
  # Output Functions
  # =============================================================================

  defp output_status(status, output_config) do
    case output_config.format do
      "json" -> output_json(status, output_config)
      "table" -> output_status_table(status, output_config)
      _ -> output_status_text(status, output_config)
    end
  end

  defp output_health(health, output_config) do
    case output_config.format do
      "json" -> output_json(health, output_config)
      _ -> output_health_text(health, output_config)
    end
  end

  defp output_server_details(server_name, server_info, output_config) do
    case output_config.format do
      "json" -> output_json(%{server: server_name, details: server_info}, output_config)
      _ -> output_server_details_text(server_name, server_info, output_config)
    end
  end

  defp output_status_text(status, output_config) do
    if output_config.quiet, do: :ok, else: output_status_details(status, output_config)
  end

  defp output_status_details(status, output_config) do
    phase_color =
      case status.phase do
        :ready -> IO.ANSI.green()
        :error -> IO.ANSI.red()
        _ -> IO.ANSI.yellow()
      end

    Mix.shell().info("🚀 MCP Auto-Boot Orchestrator")

    Mix.shell().info(
      "Phase: #{phase_color}#{String.upcase(to_string(status.phase))}#{IO.ANSI.reset()}"
    )

    if status.started_at do
      Mix.shell().info("Started: #{status.started_at}")
      Mix.shell().info("Uptime: #{format_uptime(status.uptime_seconds)}")
    end

    if status.servers do
      Mix.shell().info("")
      Mix.shell().info("📊 Server Status:")
      output_server_tier_status("Essential", status.servers.essential)
      output_server_tier_status("Important", status.servers.important)
      output_server_tier_status("Optional", status.servers.optional)
    end

    if output_config.verbose and not Enum.empty?(status.errors || []) do
      Mix.shell().info("")
      Mix.shell().info("❌ Errors:")

      Enum.each(status.errors, fn error ->
        Mix.shell().info("  • #{inspect(error)}")
      end)
    end
  end

  defp output_server_tier_status(tier_name, %{total: total, healthy: healthy}) do
    health_color =
      if healthy == total and total > 0 do
        IO.ANSI.green()
      else
        IO.ANSI.yellow()
      end

    Mix.shell().info("  #{tier_name}: #{health_color}#{healthy}/#{total}#{IO.ANSI.reset()}")
  end

  defp output_health_text(health, output_config) do
    if output_config.quiet, do: :ok, else: output_health_details(health, output_config)
  end

  defp output_health_details(health, output_config) do
    overall = Map.get(health, :overall, %{})

    level_color =
      case Map.get(overall, :level) do
        :healthy -> IO.ANSI.green()
        :warning -> IO.ANSI.yellow()
        :degraded -> IO.ANSI.yellow()
        :critical -> IO.ANSI.red()
        _ -> IO.ANSI.white()
      end

    Mix.shell().info("🏥 MCP Health Overview")

    Mix.shell().info(
      "Overall: #{level_color}#{String.upcase(to_string(Map.get(overall, :level, :unknown)))}#{IO.ANSI.reset()} (Score: #{Map.get(overall, :score, 0)})"
    )

    if output_config.verbose do
      daemon = Map.get(health, :daemon, %{})
      servers = Map.get(health, :servers, %{})

      Mix.shell().info("")
      Mix.shell().info("Components:")
      Mix.shell().info("  Daemon: #{format_health_status(Map.get(daemon, :status))}")

      Mix.shell().info(
        "  Servers: #{Map.get(servers, :healthy, 0)}/#{Map.get(servers, :total, 0)} healthy"
      )

      recommendations = Map.get(health, :recommendations, [])

      if not Enum.empty?(recommendations) do
        Mix.shell().info("")
        Mix.shell().info("🔧 Top Recommendations:")

        recommendations
        |> Enum.take(3)
        |> Enum.each(fn rec ->
          Mix.shell().info("  • #{rec.description}")
        end)
      end
    end
  end

  defp output_server_details_text(server_name, server_info, output_config) do
    if output_config.quiet,
      do: :ok,
      else: output_server_details_content(server_name, server_info, output_config)
  end

  defp output_server_details_content(server_name, server_info, output_config) do
    status_color =
      case server_info.status do
        :running -> IO.ANSI.green()
        :failed -> IO.ANSI.red()
        _ -> IO.ANSI.yellow()
      end

    Mix.shell().info("📋 Server Info: #{server_name}")

    Mix.shell().info(
      "Status: #{status_color}#{String.upcase(to_string(server_info.status))}#{IO.ANSI.reset()}"
    )

    Mix.shell().info("Type: #{server_info.type}")

    if server_info.started_at do
      Mix.shell().info("Started: #{server_info.started_at}")
      Mix.shell().info("Uptime: #{format_uptime(server_info.uptime_seconds)}")
    end

    if server_info.last_health_check do
      Mix.shell().info("Last Health Check: #{server_info.last_health_check}")
    end

    if output_config.verbose do
      Mix.shell().info("Health Failures: #{server_info.health_failures}")
      Mix.shell().info("Restart Count: #{server_info.restart_count}")
    end
  end

  defp output_status_table(status, output_config) do
    if output_config.quiet, do: :ok, else: output_status_table_content(status, output_config)
  end

  defp output_status_table_content(status, _output_config) do
    # Simple table format for status
    Mix.shell().info("Phase\tEssential\tImportant\tOptional")

    essential = Map.get(status.servers || %{}, :essential, %{total: 0, healthy: 0})
    important = Map.get(status.servers || %{}, :important, %{total: 0, healthy: 0})
    optional = Map.get(status.servers || %{}, :optional, %{total: 0, healthy: 0})

    Mix.shell().info(
      "#{status.phase}\t#{essential.healthy}/#{essential.total}\t#{important.healthy}/#{important.total}\t#{optional.healthy}/#{optional.total}"
    )
  end

  defp output_json(data, _output_config) do
    case Jason.encode(data, pretty: true) do
      {:ok, json} -> Mix.shell().info(json)
      {:error, _} -> Mix.shell().info(inspect(data))
    end
  end

  defp output_info(message, output_config) do
    unless output_config.quiet do
      Mix.shell().info(message)
    end
  end

  defp output_success(message, output_config) do
    unless output_config.quiet do
      Mix.shell().info("#{IO.ANSI.green()}✅ #{message}#{IO.ANSI.reset()}")
    end
  end

  defp output_warning(message, output_config) do
    unless output_config.quiet do
      Mix.shell().info("#{IO.ANSI.yellow()}⚠️  #{message}#{IO.ANSI.reset()}")
    end
  end

  defp output_error(message, output_config) do
    unless output_config.quiet do
      Mix.shell().error("#{IO.ANSI.red()}❌ #{message}#{IO.ANSI.reset()}")
    end
  end

  defp format_health_status(:healthy), do: "#{IO.ANSI.green()}HEALTHY#{IO.ANSI.reset()}"
  defp format_health_status(:unhealthy), do: "#{IO.ANSI.red()}UNHEALTHY#{IO.ANSI.reset()}"

  defp format_health_status(status),
    do: "#{IO.ANSI.yellow()}#{String.upcase(to_string(status))}#{IO.ANSI.reset()}"

  defp format_uptime(seconds) when seconds < 60, do: "#{seconds}s"

  defp format_uptime(seconds) when seconds < 3600 do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}m #{secs}s"
  end

  defp format_uptime(seconds) when seconds < 86_400 do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end

  defp format_uptime(seconds) do
    days = div(seconds, 86_400)
    hours = div(rem(seconds, 86_400), 3600)
    "#{days}d #{hours}h"
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end
end
