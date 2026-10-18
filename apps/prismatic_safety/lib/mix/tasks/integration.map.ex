defmodule Mix.Tasks.Integration.Map do
  @moduledoc """
  Mix task for Cross-App Integration Mapper operations.

  Provides CLI access to the integration mapping system for analyzing
  inter-app dependencies, detecting circular dependencies, and generating
  health reports.

  ## Usage

      # Show integration status
      mix integration.map

      # Full integration map
      mix integration.map --full

      # Detect circular dependencies
      mix integration.map --cycles

      # Get coupling hotspots
      mix integration.map --hotspots

      # Analyze impact of changes to an app
      mix integration.map --impact prismatic_core

      # Generate health report
      mix integration.map --health

      # Export for GraphQL (JSON output)
      mix integration.map --graphql

      # Force rescan
      mix integration.map --rescan

      # Scan a different apps directory
      mix integration.map --apps-path /path/to/umbrella/apps

  The mapper is not part of the `prismatic_safety` supervision tree, so the task
  starts it itself (one scan of the apps directory) when it is not already running.

  ## Options

      --full      Show complete integration map
      --cycles    Detect and display circular dependencies
      --hotspots  Show coupling hotspots
      --impact    Analyze impact of changes to specified app
      --health    Generate comprehensive health report
      --graphql   Export in GraphQL-compatible JSON format
      --rescan    Force immediate rescan of all dependencies
      --apps-path Apps directory to scan when the task starts the mapper
                  (default: the umbrella's apps directory)
      --json      Output in JSON format (for scripting)
      --quiet     Suppress informational messages

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Complete system visibility without compromise.
  """

  use Mix.Task
  require Logger

  # The implementation, not the Prismatic.Safety.* namespace delegate: the process
  # registers under this name, so Process.whereis/1 on the delegate is always nil.
  alias PrismaticSafety.CrossAppIntegrationMapper

  @shortdoc "Analyze cross-app integration patterns and dependencies"

  @switches [
    full: :boolean,
    cycles: :boolean,
    hotspots: :boolean,
    impact: :string,
    health: :boolean,
    graphql: :boolean,
    rescan: :boolean,
    apps_path: :string,
    json: :boolean,
    quiet: :boolean
  ]

  # A CLI run needs one scan; the periodic rescan only matters for a long-lived mapper.
  @cli_scan_interval :timer.hours(24)

  @impl Mix.Task
  def run(args) do
    {parsed, _rest, _invalid} = OptionParser.parse(args, switches: @switches)
    # Every handler reads options with Map.get/2, which raises BadMapError on the
    # keyword list OptionParser returns.
    opts = Map.new(parsed)

    # Ensure application is started
    Mix.Task.run("app.start")

    with {:ok, _pid} <- ensure_mapper(Map.get_lazy(opts, :apps_path, &default_apps_path/0)),
         :ok <- ensure_complete_scan() do
      execute_command(opts)
    else
      {:error, {:incomplete_scan, status}} ->
        report_incomplete_scan(status)
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Could not start CrossAppIntegrationMapper: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  @doc false
  # An unreadable or empty apps directory, or apps this VM cannot name, gives a map
  # with no cycles and no coupling, which every report below would print as HEALTHY
  # with exit status 0. Refuse instead: a scan of nothing is not a verdict.
  @spec ensure_complete_scan() :: :ok | {:error, {:incomplete_scan, map()}}
  def ensure_complete_scan do
    case CrossAppIntegrationMapper.get_status() do
      {:ok, %{complete_scan: true}} -> :ok
      {:ok, status} -> {:error, {:incomplete_scan, status}}
    end
  end

  defp report_incomplete_scan(status) do
    Mix.shell().error(
      "CrossAppIntegrationMapper did not complete a scan of #{status.apps_path}: " <>
        "#{status.apps_count} app(s) scanned."
    )

    if status.scan_error do
      Mix.shell().error("  The apps directory could not be read: #{status.scan_error}")
    end

    if status.unresolved_apps != [] do
      Mix.shell().error(
        "  Not loaded in this VM, so not scanned: #{Enum.join(status.unresolved_apps, ", ")}. " <>
          "Run the task from the umbrella root."
      )
    end
  end

  @doc false
  # Returns the running mapper, or starts one scanning `apps_path`. No application
  # supervises the mapper, so a lookup alone could never succeed in a mix VM.
  @spec ensure_mapper(Path.t()) :: {:ok, pid()} | {:error, term()}
  def ensure_mapper(apps_path) do
    case Process.whereis(CrossAppIntegrationMapper) do
      nil ->
        case CrossAppIntegrationMapper.start_link(
               apps_path: apps_path,
               scan_interval: @cli_scan_interval
             ) do
          {:ok, pid} -> {:ok, pid}
          {:error, {:already_started, pid}} -> {:ok, pid}
          {:error, reason} -> {:error, reason}
        end

      pid ->
        {:ok, pid}
    end
  end

  # From the umbrella root the apps live under its :apps_path; from inside an
  # umbrella app they are its siblings.
  defp default_apps_path do
    if Mix.Project.umbrella?() do
      Mix.Project.config() |> Keyword.get(:apps_path, "apps") |> Path.expand()
    else
      Path.expand("..")
    end
  end

  defp execute_command(opts) do
    cond do
      Map.get(opts, :rescan) ->
        handle_rescan(opts)

      Map.get(opts, :full) ->
        handle_full_map(opts)

      Map.get(opts, :cycles) ->
        handle_cycles(opts)

      Map.get(opts, :hotspots) ->
        handle_hotspots(opts)

      Map.get(opts, :impact) ->
        handle_impact(Map.get(opts, :impact), opts)

      Map.get(opts, :health) ->
        handle_health(opts)

      Map.get(opts, :graphql) ->
        handle_graphql(opts)

      true ->
        handle_status(opts)
    end
  end

  defp handle_status(opts) do
    {:ok, status} = CrossAppIntegrationMapper.get_status()

    if Map.get(opts, :json) do
      status
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Cross-App Integration Mapper Status")

      table_data = [
        ["Apps Discovered", to_string(status.apps_count)],
        ["Last Scan", format_datetime(status.last_scan)],
        ["Total Scans", to_string(status.scan_count)],
        ["Uptime", format_duration(status.uptime_seconds)],
        ["ETS: Dependencies", to_string(status.ets_tables.dependency_graph)],
        ["ETS: Data Flows", to_string(status.ets_tables.data_flow)],
        ["ETS: Metrics", to_string(status.ets_tables.metrics)]
      ]

      print_table(table_data)

      unless Map.get(opts, :quiet) do
        Mix.shell().info("")

        Mix.shell().info(
          "Use --full, --cycles, --hotspots, --health, or --impact <app> for detailed analysis."
        )
      end
    end
  end

  defp handle_full_map(opts) do
    {:ok, map} = CrossAppIntegrationMapper.get_integration_map()

    if Map.get(opts, :json) do
      map
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Full Integration Map")

      # Apps
      Mix.shell().info("\n#{color(:cyan)}Applications (#{length(map.apps)}):#{color(:reset)}")

      map.apps
      |> Enum.chunk_every(6)
      |> Enum.each(fn chunk ->
        Mix.shell().info("  " <> Enum.join(chunk, ", "))
      end)

      # Dependencies summary
      Mix.shell().info(
        "\n#{color(:cyan)}Dependencies (#{length(map.dependencies)}):#{color(:reset)}"
      )

      deps_by_type = Enum.group_by(map.dependencies, & &1.type)

      for {type, deps} <- deps_by_type do
        Mix.shell().info("  #{type}: #{length(deps)}")
      end

      # Metrics
      if map_size(map.metrics) > 0 do
        Mix.shell().info("\n#{color(:cyan)}Metrics:#{color(:reset)}")

        table_data = [
          ["Total Apps", to_string(map.metrics.total_apps)],
          ["Total Dependencies", to_string(map.metrics.total_dependencies)],
          ["Compile Dependencies", to_string(map.metrics.compile_dependencies)],
          ["Runtime Dependencies", to_string(map.metrics.runtime_dependencies)],
          ["Data Dependencies", to_string(map.metrics.data_dependencies)],
          ["Average Coupling", Float.to_string(map.metrics.average_coupling)],
          ["Dependency Density", Float.to_string(map.metrics.dependency_density)]
        ]

        print_table(table_data)
      end
    end
  end

  defp handle_cycles(opts) do
    {:ok, cycles} = CrossAppIntegrationMapper.detect_circular_dependencies()

    if Map.get(opts, :json) do
      %{circular_dependencies: cycles, count: length(cycles)}
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Circular Dependency Analysis")

      if Enum.empty?(cycles) do
        Mix.shell().info("#{color(:green)}No circular dependencies detected.#{color(:reset)}")
      else
        Mix.shell().info(
          "#{color(:red)}#{length(cycles)} circular dependencies detected:#{color(:reset)}\n"
        )

        cycles
        |> Enum.with_index(1)
        |> Enum.each(fn {cycle, idx} ->
          cycle_str = Enum.join(cycle, " -> ")
          Mix.shell().info("  #{idx}. #{color(:yellow)}#{cycle_str}#{color(:reset)}")
        end)

        Mix.shell().info("")

        Mix.shell().info(
          "#{color(:red)}ACTION REQUIRED:#{color(:reset)} Break cycles by introducing interfaces or dependency inversion."
        )
      end
    end
  end

  defp handle_hotspots(opts) do
    {:ok, hotspots} = CrossAppIntegrationMapper.get_coupling_hotspots()

    if Map.get(opts, :json) do
      %{coupling_hotspots: hotspots, count: length(hotspots)}
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Coupling Hotspots")

      if Enum.empty?(hotspots) do
        Mix.shell().info("#{color(:green)}No coupling hotspots detected.#{color(:reset)}")
      else
        Mix.shell().info("#{length(hotspots)} coupling hotspots detected:\n")

        table_data =
          hotspots
          |> Enum.map(fn h ->
            status_color =
              case h.status do
                :critical -> color(:red)
                :warning -> color(:yellow)
                _ -> color(:green)
              end

            [
              to_string(h.app),
              Float.to_string(h.coupling_score),
              to_string(h.outgoing_dependencies),
              to_string(h.incoming_dependencies),
              "#{status_color}#{h.status}#{color(:reset)}"
            ]
          end)

        headers = ["App", "Coupling Score", "Out", "In", "Status"]
        print_table_with_headers(headers, table_data)
      end
    end
  end

  defp handle_impact(app_name, opts) do
    app_atom = String.to_existing_atom(app_name)
    {:ok, impact} = CrossAppIntegrationMapper.analyze_impact(app_atom)

    if Map.get(opts, :json) do
      impact
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Impact Analysis: #{app_name}")

      risk_color =
        case impact.risk_level do
          :critical -> color(:red)
          :high -> color(:red)
          :medium -> color(:yellow)
          :low -> color(:green)
        end

      table_data = [
        ["Target App", to_string(impact.target)],
        ["Risk Level", "#{risk_color}#{impact.risk_level}#{color(:reset)}"],
        ["Direct Dependents", to_string(length(impact.direct_dependents))],
        ["Transitive Dependents", to_string(length(impact.transitive_dependents))],
        ["Total Affected", to_string(impact.total_affected)],
        ["Impact Percentage", "#{impact.impact_percentage}%"]
      ]

      print_table(table_data)

      if impact.direct_dependents != [] do
        Mix.shell().info("\n#{color(:cyan)}Direct Dependents:#{color(:reset)}")
        Mix.shell().info("  " <> Enum.join(impact.direct_dependents, ", "))
      end

      if impact.transitive_dependents != [] do
        Mix.shell().info("\n#{color(:cyan)}Transitive Dependents:#{color(:reset)}")
        Mix.shell().info("  " <> Enum.join(impact.transitive_dependents, ", "))
      end
    end
  end

  defp handle_health(opts) do
    {:ok, report} = CrossAppIntegrationMapper.generate_health_report()

    if Map.get(opts, :json) do
      report
      |> Map.update!(:generated_at, &DateTime.to_iso8601/1)
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Integration Health Report")

      health_color =
        case report.overall_health do
          :critical -> color(:red)
          :warning -> color(:yellow)
          :healthy -> color(:green)
        end

      Mix.shell().info(
        "#{color(:bold)}Overall Health: #{health_color}#{String.upcase(to_string(report.overall_health))}#{color(:reset)}\n"
      )

      table_data = [
        ["Total Apps", to_string(report.total_apps)],
        ["Total Dependencies", to_string(report.total_dependencies)],
        ["Circular Dependencies", status_value(report.circular_dependency_count, 0, 1)],
        ["Coupling Hotspots", status_value(report.coupling_hotspot_count, 0, 2)],
        ["Orphan Apps", status_value(report.orphan_app_count, 0, 3)],
        ["Integration Failures", "#{report.integration_failures}%"],
        ["Generated At", format_datetime(report.generated_at)]
      ]

      print_table(table_data)

      # Recommendations
      if report.recommendations != [] do
        Mix.shell().info("\n#{color(:cyan)}Recommendations:#{color(:reset)}")

        Enum.each(report.recommendations, fn rec ->
          prefix =
            cond do
              String.starts_with?(rec, "CRITICAL") -> "#{color(:red)}!#{color(:reset)}"
              String.starts_with?(rec, "WARNING") -> "#{color(:yellow)}!#{color(:reset)}"
              String.starts_with?(rec, "INFO") -> "#{color(:blue)}i#{color(:reset)}"
              true -> " "
            end

          Mix.shell().info("  #{prefix} #{rec}")
        end)
      end
    end
  end

  defp handle_graphql(opts) do
    {:ok, export} = CrossAppIntegrationMapper.export_for_graphql()

    export
    |> Jason.encode!(pretty: not Map.get(opts, :quiet))
    |> Mix.shell().info()
  end

  defp handle_rescan(opts) do
    unless Map.get(opts, :quiet) do
      Mix.shell().info("Triggering rescan...")
    end

    :ok = CrossAppIntegrationMapper.rescan()

    # Wait for scan to complete
    receive do
    after
      2000 -> :ok
    end

    unless Map.get(opts, :quiet) do
      Mix.shell().info("#{color(:green)}Rescan complete.#{color(:reset)}")
    end

    handle_status(opts)
  end

  # ==========================================================================
  # Formatting Helpers
  # ==========================================================================

  defp print_header(title) do
    Mix.shell().info("")
    Mix.shell().info("#{color(:bold)}#{color(:blue)}=== #{title} ===#{color(:reset)}")
    Mix.shell().info("")
  end

  defp print_table(rows) do
    max_key_len =
      rows
      |> Enum.map(fn [key, _] -> String.length(key) end)
      |> Enum.max(fn -> 0 end)

    Enum.each(rows, fn [key, value] ->
      padding = String.duplicate(" ", max_key_len - String.length(key))
      Mix.shell().info("  #{key}#{padding}  #{value}")
    end)
  end

  defp print_table_with_headers(headers, rows) do
    # Calculate column widths
    all_rows = [headers | rows]

    widths =
      Enum.reduce(all_rows, List.duplicate(0, length(headers)), fn row, acc ->
        row
        |> Enum.with_index()
        |> Enum.map(fn {cell, idx} ->
          max(String.length(strip_ansi(to_string(cell))), Enum.at(acc, idx))
        end)
      end)

    # Print header
    header_str =
      headers
      |> Enum.with_index()
      |> Enum.map(fn {h, idx} ->
        String.pad_trailing(h, Enum.at(widths, idx))
      end)
      |> Enum.join("  ")

    Mix.shell().info("  #{color(:bold)}#{header_str}#{color(:reset)}")
    Mix.shell().info("  " <> String.duplicate("-", String.length(header_str)))

    # Print rows
    Enum.each(rows, fn row ->
      row_str =
        row
        |> Enum.with_index()
        |> Enum.map(fn {cell, idx} ->
          cell_str = to_string(cell)
          # Account for ANSI codes in padding
          visible_len = String.length(strip_ansi(cell_str))
          padding = Enum.at(widths, idx) - visible_len
          cell_str <> String.duplicate(" ", max(padding, 0))
        end)
        |> Enum.join("  ")

      Mix.shell().info("  #{row_str}")
    end)
  end

  defp strip_ansi(str) do
    Regex.replace(~r/\e\[[0-9;]*m/, str, "")
  end

  defp status_value(value, good_threshold, warning_threshold) do
    color_code =
      cond do
        value <= good_threshold -> color(:green)
        value <= warning_threshold -> color(:yellow)
        true -> color(:red)
      end

    "#{color_code}#{value}#{color(:reset)}"
  end

  defp format_datetime(nil), do: "Never"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_duration(seconds) when is_integer(seconds) do
    cond do
      seconds < 60 -> "#{seconds}s"
      seconds < 3600 -> "#{div(seconds, 60)}m #{rem(seconds, 60)}s"
      true -> "#{div(seconds, 3600)}h #{div(rem(seconds, 3600), 60)}m"
    end
  end

  defp color(:reset), do: "\e[0m"
  defp color(:bold), do: "\e[1m"
  defp color(:red), do: "\e[31m"
  defp color(:green), do: "\e[32m"
  defp color(:yellow), do: "\e[33m"
  defp color(:blue), do: "\e[34m"
  defp color(:cyan), do: "\e[36m"
end
