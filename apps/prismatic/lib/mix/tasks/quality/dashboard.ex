# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Quality dashboard mix task emits structured CLI report via IO.puts.
#
defmodule Mix.Tasks.Quality.Dashboard do
  @moduledoc """
  Real-time Quality Dashboard for ARCHER SUPREME Quality Infrastructure.

  Displays comprehensive quality metrics, trend analysis, predictive alerts,
  and domain health status in a visual dashboard format.

  ## Usage

      mix quality.dashboard              # One-time dashboard display
      mix quality.dashboard --watch      # Continuous monitoring mode
      mix quality.dashboard --json       # JSON output for integration
      mix quality.dashboard --brief      # Condensed summary only

  ## Features

  - Real-time quality score and enforcement level
  - Violation trend visualization with ASCII charts
  - Predictive regression risk analysis
  - Domain-specific health indicators
  - Quality ceiling enforcement status
  - Auto-evolution trigger history

  ## Integration

  This task integrates with the Quality Floor Guardian GenServer when available,
  falling back to static Quality DNA analysis when the server is not running.

  ## Part of Wave 3 Quality Infrastructure

  Deployed by ARCHER SUPREME ECHO Squad for quality-first infrastructure.
  """

  use Mix.Task

  @shortdoc "Display real-time quality dashboard"

  @quality_dna_path ".claude/quality-dna/current-state.json"

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [watch: :boolean, json: :boolean, brief: :boolean, interval: :integer],
        aliases: [w: :watch, j: :json, b: :brief, i: :interval]
      )

    if Map.get(opts, :watch) do
      run_watch_mode(opts)
    else
      display_dashboard(opts)
    end

    :ok
  end

  defp display_dashboard(opts) do
    metrics = gather_metrics()

    cond do
      Map.get(opts, :json) -> output_json(metrics)
      Map.get(opts, :brief) -> output_brief(metrics)
      true -> output_full_dashboard(metrics)
    end
  end

  defp run_watch_mode(opts) do
    interval = Map.get(opts, :interval, 30)

    Mix.shell().info("Starting continuous monitoring (interval: #{interval}s, Ctrl+C to stop)")

    loop_watch(opts, interval)
  end

  defp loop_watch(opts, interval) do
    clear_screen()
    display_dashboard(opts)

    Mix.shell().info("\nNext refresh in #{interval}s... (Ctrl+C to stop)")

    # Non-blocking delay for watch mode refresh
    receive do
    after
      :timer.seconds(interval) -> :ok
    end

    loop_watch(opts, interval)
  end

  defp clear_screen do
    IO.write("\e[2J\e[H")
  end

  defp gather_metrics do
    # Try to get metrics from Guardian GenServer first
    guardian_metrics = try_get_guardian_metrics()

    # Fallback to Quality DNA file
    dna_metrics = load_quality_dna()

    # Merge with priority to live Guardian data
    Map.merge(dna_metrics, guardian_metrics)
  end

  defp try_get_guardian_metrics do
    # Attempt to call the Guardian if it's running
    # Using apply/3 to defer module resolution to runtime
    guardian_module = Prismatic.Safety.QualityFloorGuardian

    case Process.whereis(guardian_module) do
      nil ->
        %{}

      _pid ->
        case apply(guardian_module, :get_status, []) do
          {:ok, status} -> status
          _ -> %{}
        end
    end
  rescue
    _ -> %{}
  catch
    :exit, _ -> %{}
  end

  defp load_quality_dna do
    case File.read(@quality_dna_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> atomize_keys(data)
          {:error, _} -> default_metrics()
        end

      {:error, _} ->
        default_metrics()
    end
  end

  defp atomize_keys(map) when is_map(map) do
    Map.new(map, fn
      {key, value} when is_binary(key) ->
        # Safe key atomization - use existing atom if it exists
        atom_key = safe_key_to_atom(key)
        {atom_key, atomize_keys(value)}

      {key, value} ->
        {key, atomize_keys(value)}
    end)
  end

  defp atomize_keys(list) when is_list(list) do
    Enum.map(list, &atomize_keys/1)
  end

  defp atomize_keys(value), do: value

  # Safe key to atom conversion - tries existing atom first to prevent table growth
  defp safe_key_to_atom(key) when is_binary(key) do
    String.to_existing_atom(key)
  rescue
    ArgumentError -> key
  end

  defp default_metrics do
    %{
      quality_score: 100,
      enforcement_level: "optimal",
      check_count: 0,
      auto_evolution_count: 0,
      emergency_blocks_active: false,
      quality_ceiling: 163,
      regression_risk_score: 0.0,
      trend_direction: "stable",
      violation_trend: [],
      predictive_alerts: [],
      domain_health: %{}
    }
  end

  defp output_json(metrics) do
    case Jason.encode(metrics, pretty: true) do
      {:ok, json} -> IO.puts(json)
      {:error, _} -> IO.puts("{\"error\": \"Failed to encode metrics\"}")
    end
  end

  defp output_brief(metrics) do
    score = Map.get(metrics, :quality_score, 100)
    level = Map.get(metrics, :enforcement_level, "optimal")
    ceiling = Map.get(metrics, :quality_ceiling, 163)
    violations = Map.get(metrics, :last_violation_count, 0)
    risk = Map.get(metrics, :regression_risk_score, 0.0)

    status_icon =
      case level do
        "optimal" -> "[OK]"
        :optimal -> "[OK]"
        "warning" -> "[!!]"
        :warning -> "[!!]"
        _ -> "[XX]"
      end

    IO.puts(
      "#{status_icon} Quality: #{score}/100 | Violations: #{violations}/#{ceiling} | Risk: #{Float.round(risk * 100, 1)}%"
    )
  end

  defp output_full_dashboard(metrics) do
    score = Map.get(metrics, :quality_score, 100)
    level = Map.get(metrics, :enforcement_level, "optimal")
    ceiling = Map.get(metrics, :quality_ceiling, 163)
    violations = Map.get(metrics, :last_violation_count, 0)
    risk = Float.round(Map.get(metrics, :regression_risk_score, 0.0) * 100, 1)
    trend = Map.get(metrics, :trend_direction, "stable")
    checks = Map.get(metrics, :check_count, 0)
    evolutions = Map.get(metrics, :auto_evolution_count, 0)
    emergency = Map.get(metrics, :emergency_blocks_active, false)
    alerts = Map.get(metrics, :predictive_alerts, [])

    # Header
    IO.puts("")
    IO.puts("============================================================")
    IO.puts("     ARCHER SUPREME QUALITY DASHBOARD - Wave 3 Infrastructure")
    IO.puts("============================================================")
    IO.puts("")

    # Quality Score Section
    score_bar = build_progress_bar(score, 100)

    score_status =
      if score >= 95, do: "EXCELLENT", else: if(score >= 80, do: "ACCEPTABLE", else: "CRITICAL")

    IO.puts("QUALITY SCORE")
    IO.puts("  #{score_bar} #{score}/100 (#{score_status})")
    IO.puts("")

    # Enforcement Status
    level_icon =
      case level do
        "optimal" -> "[OK]"
        :optimal -> "[OK]"
        "warning" -> "[!!]"
        :warning -> "[!!]"
        "critical" -> "[XX]"
        :critical -> "[XX]"
        _ -> "[??]"
      end

    emergency_status = if emergency, do: " [EMERGENCY ACTIVE]", else: ""
    IO.puts("ENFORCEMENT: #{level_icon} #{String.upcase(to_string(level))}#{emergency_status}")
    IO.puts("")

    # Violation Ceiling
    ceiling_used = min(100, round(violations / ceiling * 100))
    ceiling_bar = build_progress_bar(ceiling_used, 100)
    ceiling_margin = ceiling - violations

    IO.puts("QUALITY CEILING")
    IO.puts("  #{ceiling_bar} #{violations}/#{ceiling} violations")
    IO.puts("  Margin: #{ceiling_margin} violations remaining")
    IO.puts("")

    # Risk Assessment
    risk_level =
      cond do
        risk > 70 -> "HIGH"
        risk > 40 -> "MEDIUM"
        risk > 10 -> "LOW"
        true -> "MINIMAL"
      end

    risk_bar = build_progress_bar(round(risk), 100)
    IO.puts("REGRESSION RISK")
    IO.puts("  #{risk_bar} #{risk}% (#{risk_level})")
    IO.puts("")

    # Trend Direction
    trend_icon =
      case trend do
        "improving" -> "[^]"
        :improving -> "[^]"
        "stable" -> "[-]"
        :stable -> "[-]"
        "degrading" -> "[v]"
        :degrading -> "[v]"
        "critical" -> "[X]"
        :critical -> "[X]"
        _ -> "[?]"
      end

    IO.puts("TREND: #{trend_icon} #{String.upcase(to_string(trend))}")
    IO.puts("")

    # Statistics
    IO.puts("------------------------------------------------------------")
    IO.puts("STATISTICS")
    IO.puts("  Quality Checks:     #{checks}")
    IO.puts("  Auto-Evolutions:    #{evolutions}")
    IO.puts("  Predictive Alerts:  #{length(alerts)}")
    IO.puts("")

    # Alerts Section
    case alerts do
      [_ | _] ->
        IO.puts("------------------------------------------------------------")
        IO.puts("PREDICTIVE ALERTS")

        Enum.each(Enum.take(alerts, 5), fn alert ->
          severity = Map.get(alert, :severity) || Map.get(alert, "severity", "unknown")
          message = Map.get(alert, :message) || Map.get(alert, "message", "No message")

          severity_icon =
            case severity do
              "critical" -> "[!!!]"
              :critical -> "[!!!]"
              "high" -> "[!!]"
              :high -> "[!!]"
              "medium" -> "[!]"
              :medium -> "[!]"
              _ -> "[i]"
            end

          IO.puts("  #{severity_icon} #{message}")
        end)

        IO.puts("")

      [] ->
        :ok
    end

    # Trend Visualization (ASCII chart)
    violation_trend = Map.get(metrics, :violation_trend, [])

    case violation_trend do
      [_ | _] ->
        IO.puts("------------------------------------------------------------")
        IO.puts("VIOLATION TREND (last 20 checks)")
        output_trend_chart(Enum.take(violation_trend, 20), ceiling)
        IO.puts("")

      [] ->
        :ok
    end

    # Recommendation
    recommendation = generate_recommendation(metrics)
    IO.puts("------------------------------------------------------------")
    IO.puts("RECOMMENDATION")
    IO.puts("  #{recommendation}")
    IO.puts("")
    IO.puts("============================================================")
    IO.puts("  Generated: #{DateTime.utc_now() |> DateTime.truncate(:second)}")
    IO.puts("============================================================")
    IO.puts("")
  end

  defp build_progress_bar(value, max) do
    width = 30
    filled = round(value / max * width)
    filled = min(filled, width)
    empty = width - filled

    fill_char = if value >= max * 0.9, do: "#", else: if(value >= max * 0.7, do: "=", else: "-")

    "[#{String.duplicate(fill_char, filled)}#{String.duplicate(".", empty)}]"
  end

  defp output_trend_chart(trend, ceiling) do
    # Reverse to show oldest first
    trend = Enum.reverse(trend)

    # Normalize to 5 rows
    max_val = max(Enum.max(trend, fn -> ceiling end), ceiling)
    rows = 5

    # Build chart rows
    Enum.each(rows..1, fn row ->
      threshold = row / rows * max_val

      line =
        Enum.map(trend, fn val ->
          if val >= threshold, do: "#", else: " "
        end)
        |> Enum.join("")

      label =
        if row == rows,
          do: String.pad_leading("#{round(max_val)}", 4),
          else: String.duplicate(" ", 4)

      IO.puts("  #{label}|#{line}|")
    end)

    # Bottom axis
    IO.puts("       #{String.duplicate("-", length(trend))}")
    IO.puts("       ^oldest                   newest^")
  end

  defp generate_recommendation(metrics) do
    level = Map.get(metrics, :enforcement_level)
    risk = Map.get(metrics, :regression_risk_score, 0.0)
    trend = Map.get(metrics, :trend_direction)
    emergency = Map.get(metrics, :emergency_blocks_active, false)

    cond do
      emergency ->
        "IMMEDIATE: Emergency blocks active. Run 'mix autoevolve.mega' to restore quality"

      risk > 0.7 ->
        "URGENT: High regression risk. Review recent changes and run 'mix quality.gates'"

      trend in ["degrading", :degrading, "critical", :critical] ->
        "ACTION: Quality degrading. Prioritize 'mix quality.gates' before next commit"

      level in ["warning", :warning, "critical", :critical] ->
        "MONITOR: Quality at #{level} level. Consider proactive quality improvements"

      true ->
        "MAINTAIN: Quality optimal. Continue standard operations with confidence"
    end
  end
end
