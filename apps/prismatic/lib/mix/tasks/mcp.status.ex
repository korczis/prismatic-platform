# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mix task — MCP status monitoring and reporting.
defmodule Mix.Tasks.Mcp.Status do
  @moduledoc """
  Shows comprehensive MCP infrastructure status.

  ARCHER SUPREME Mission 3: Full MCP Server Deployment

  ## Usage

      mix mcp.status                    # Full status report
      mix mcp.status --json             # JSON output
      mix mcp.status --servers          # Server status only
      mix mcp.status --health           # Health status only
      mix mcp.status --deploy           # Run deployment and show status

  ## Examples

      # Check all MCP servers
      mix mcp.status

      # Get JSON status for monitoring
      mix mcp.status --json

      # Deploy and verify
      mix mcp.status --deploy
  """

  use Mix.Task

  @shortdoc "Shows MCP infrastructure status"

  @switches [
    json: :boolean,
    servers: :boolean,
    health: :boolean,
    deploy: :boolean,
    verbose: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    # Start required applications
    Mix.Task.run("app.start")

    json_output = Keyword.get(opts, :json, false)
    deploy = Keyword.get(opts, :deploy, false)

    if deploy do
      run_deployment()
    end

    status = gather_status(opts)

    if json_output do
      IO.puts(Jason.encode!(status, pretty: true))
    else
      print_status(status, opts)
    end
  end

  defp run_deployment do
    IO.puts("\n#{IO.ANSI.cyan()}Deploying MCP Infrastructure...#{IO.ANSI.reset()}\n")

    case Prismatic.MCP.DeploymentCoordinator.deploy() do
      {:ok, report} ->
        IO.puts("#{IO.ANSI.green()}Deployment completed successfully#{IO.ANSI.reset()}")
        IO.puts("Duration: #{report.duration_ms}ms")
        IO.puts("Phases: #{length(report.phases_completed)} completed\n")

      {:error, report} ->
        IO.puts("#{IO.ANSI.red()}Deployment failed#{IO.ANSI.reset()}")
        IO.puts("Error: #{inspect(report.error)}")
        IO.puts("Failed phases: #{inspect(report.phases_failed)}\n")
    end
  end

  defp gather_status(opts) do
    servers_only = Keyword.get(opts, :servers, false)
    health_only = Keyword.get(opts, :health, false)

    base_status = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      mcp_version: "3.0.0"
    }

    cond do
      servers_only ->
        Map.merge(base_status, %{servers: get_server_status()})

      health_only ->
        Map.merge(base_status, %{health: get_health_status()})

      true ->
        Map.merge(base_status, %{
          deployment: get_deployment_status(),
          internal_servers: get_internal_server_status(),
          external_servers: get_external_server_status(),
          blackboard: get_blackboard_status(),
          telemetry: get_telemetry_status(),
          health: get_health_status()
        })
    end
  end

  defp get_deployment_status do
    if Process.whereis(Prismatic.MCP.DeploymentCoordinator) do
      Prismatic.MCP.DeploymentCoordinator.status()
    else
      %{status: :not_running}
    end
  end

  defp get_internal_server_status do
    if Process.whereis(Prismatic.MCP.ServerSupervisor) do
      Prismatic.MCP.ServerSupervisor.health_check()
    else
      %{status: :not_running}
    end
  end

  defp get_external_server_status do
    if Process.whereis(Prismatic.MCP.ExternalServerManager) do
      %{
        servers: Prismatic.MCP.ExternalServerManager.list_servers(),
        summary: Prismatic.MCP.ExternalServerManager.health_summary()
      }
    else
      %{status: :not_running}
    end
  end

  defp get_blackboard_status do
    case PrismaticKernel.MCPSafe.blackboard_stats() do
      {:ok, stats} ->
        case PrismaticKernel.MCPSafe.blackboard_list_frames() do
          {:ok, frames} ->
            %{
              status: :running,
              total_entries: stats.total_entries,
              total_frames: stats.total_frames,
              frames: frames,
              memory_bytes: stats.memory_bytes,
              uptime_seconds: stats.uptime_seconds
            }

          {:error, _} ->
            %{
              status: :running,
              total_entries: stats.total_entries,
              total_frames: stats.total_frames,
              frames: [],
              memory_bytes: stats.memory_bytes,
              uptime_seconds: stats.uptime_seconds
            }
        end

      {:error, :mcp_disabled} ->
        %{status: :mcp_disabled}

      {:error, :blackboard_not_running} ->
        %{status: :not_running}

      {:error, _} ->
        %{status: :error}
    end
  end

  defp get_telemetry_status do
    metrics = Prismatic.MCP.Telemetry.metrics()

    %{
      status: :running,
      client_metrics: metrics.client,
      worker_metrics: metrics.worker,
      cache_metrics: metrics.cache,
      discovery_metrics: metrics.discovery
    }
  end

  defp get_health_status do
    internal =
      if Process.whereis(Prismatic.MCP.ServerSupervisor) do
        Prismatic.MCP.ServerSupervisor.health_check()
      else
        %{overall: :unknown}
      end

    external =
      if Process.whereis(Prismatic.MCP.ExternalServerManager) do
        Prismatic.MCP.ExternalServerManager.health_summary()
      else
        %{overall: :unknown}
      end

    overall =
      cond do
        internal.overall == :healthy && external.overall == :healthy -> :healthy
        internal.overall == :unhealthy || external.overall == :unhealthy -> :unhealthy
        true -> :degraded
      end

    %{
      overall: overall,
      internal: internal.overall,
      external: external.overall
    }
  end

  defp get_server_status do
    internal = get_internal_server_status()
    external = get_external_server_status()

    %{
      internal: internal,
      external: external
    }
  end

  defp print_status(status, opts) do
    verbose = Keyword.get(opts, :verbose, false)

    IO.puts("")
    print_header("MCP INFRASTRUCTURE STATUS")
    IO.puts("Timestamp: #{status.timestamp}")
    IO.puts("Version: #{status.mcp_version}")

    # Health Overview
    if Map.has_key?(status, :health) do
      IO.puts("")
      print_section("OVERALL HEALTH")
      health = status.health
      health_color = health_to_color(health.overall)
      IO.puts("Overall: #{health_color}#{health.overall}#{IO.ANSI.reset()}")

      IO.puts(
        "Internal Servers: #{health_to_color(health.internal)}#{health.internal}#{IO.ANSI.reset()}"
      )

      IO.puts(
        "External Servers: #{health_to_color(health.external)}#{health.external}#{IO.ANSI.reset()}"
      )
    end

    # Deployment Status
    if Map.has_key?(status, :deployment) do
      IO.puts("")
      print_section("DEPLOYMENT STATUS")
      deployment = status.deployment
      status_color = status_to_color(deployment.deployment_status)
      IO.puts("Status: #{status_color}#{deployment.deployment_status}#{IO.ANSI.reset()}")

      if deployment.phases_completed do
        IO.puts("Phases Completed: #{length(deployment.phases_completed)}")
      end

      if deployment.uptime do
        IO.puts("Uptime: #{format_duration(deployment.uptime)}")
      end
    end

    # Internal Servers
    if Map.has_key?(status, :internal_servers) do
      IO.puts("")
      print_section("INTERNAL SERVERS")
      internal = status.internal_servers

      if Map.has_key?(internal, :servers) do
        Enum.each(internal.servers, fn {id, server} ->
          status_icon =
            if server.status == :online,
              do: "#{IO.ANSI.green()}OK#{IO.ANSI.reset()}",
              else: "#{IO.ANSI.red()}FAIL#{IO.ANSI.reset()}"

          IO.puts("  #{id}: #{status_icon}")
        end)

        IO.puts("")
        IO.puts("Online: #{internal.online_count}/#{internal.total_count}")
      end
    end

    # External Servers
    if Map.has_key?(status, :external_servers) && verbose do
      IO.puts("")
      print_section("EXTERNAL SERVERS")
      external = status.external_servers

      if Map.has_key?(external, :servers) do
        Enum.each(external.servers, fn server ->
          status_icon =
            case server.status do
              :online -> "#{IO.ANSI.green()}OK#{IO.ANSI.reset()}"
              :disabled -> "#{IO.ANSI.yellow()}DISABLED#{IO.ANSI.reset()}"
              _ -> "#{IO.ANSI.red()}OFFLINE#{IO.ANSI.reset()}"
            end

          IO.puts("  #{server.id}: #{status_icon} (priority: #{server.priority})")
        end)
      end

      if Map.has_key?(external, :summary) do
        IO.puts("")
        IO.puts("Summary: #{external.summary.online}/#{external.summary.enabled} online")
      end
    end

    # Blackboard
    if Map.has_key?(status, :blackboard) do
      IO.puts("")
      print_section("BLACKBOARD")
      bb = status.blackboard

      if bb.status == :running do
        IO.puts("Status: #{IO.ANSI.green()}Running#{IO.ANSI.reset()}")
        IO.puts("Entries: #{bb.total_entries}")
        IO.puts("Frames: #{bb.total_frames}")
        IO.puts("Memory: #{format_bytes(bb.memory_bytes)}")
        IO.puts("Uptime: #{format_duration(bb.uptime_seconds)}")
      else
        IO.puts("Status: #{IO.ANSI.red()}Not Running#{IO.ANSI.reset()}")
      end
    end

    # Telemetry Summary
    if Map.has_key?(status, :telemetry) && verbose do
      IO.puts("")
      print_section("TELEMETRY")
      telemetry = status.telemetry
      cache = telemetry.cache_metrics

      IO.puts("Cache Hit Ratio: #{Float.round(cache.hit_ratio * 100, 1)}%")
      IO.puts("Total Cache Hits: #{cache.hits}")
      IO.puts("Total Cache Misses: #{cache.misses}")
    end

    IO.puts("")
    print_footer()
  end

  defp print_header(title) do
    IO.puts("#{IO.ANSI.cyan()}#{String.duplicate("=", 60)}#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.cyan()}  #{title}#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.cyan()}#{String.duplicate("=", 60)}#{IO.ANSI.reset()}")
  end

  defp print_section(title) do
    IO.puts("#{IO.ANSI.yellow()}#{title}#{IO.ANSI.reset()}")
    IO.puts("#{IO.ANSI.yellow()}#{String.duplicate("-", 40)}#{IO.ANSI.reset()}")
  end

  defp print_footer do
    IO.puts("#{IO.ANSI.cyan()}#{String.duplicate("=", 60)}#{IO.ANSI.reset()}")
  end

  defp health_to_color(:healthy), do: IO.ANSI.green()
  defp health_to_color(:degraded), do: IO.ANSI.yellow()
  defp health_to_color(:unhealthy), do: IO.ANSI.red()
  defp health_to_color(_), do: IO.ANSI.white()

  defp status_to_color(:completed), do: IO.ANSI.green()
  defp status_to_color(:in_progress), do: IO.ANSI.yellow()
  defp status_to_color(:failed), do: IO.ANSI.red()
  defp status_to_color(_), do: IO.ANSI.white()

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_048_576, 1)} MB"

  defp format_duration(nil), do: "N/A"
  defp format_duration(seconds) when seconds < 60, do: "#{seconds}s"

  defp format_duration(seconds) when seconds < 3600,
    do: "#{div(seconds, 60)}m #{rem(seconds, 60)}s"

  defp format_duration(seconds), do: "#{div(seconds, 3600)}h #{div(rem(seconds, 3600), 60)}m"
end
