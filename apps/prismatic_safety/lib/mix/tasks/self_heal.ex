defmodule Mix.Tasks.SelfHeal do
  @moduledoc """
  Mix task for Self-Healing Infrastructure management.

  Provides CLI access to the self-healing system for monitoring,
  triggering healing, and managing healing operations.

  ## Usage

      # Show self-healing status
      mix self_heal

      # Show detailed health status
      mix self_heal --health

      # Force a health check
      mix self_heal --check

      # Trigger healing for a component
      mix self_heal --heal prismatic_core

      # Show pending issues
      mix self_heal --pending

      # Show healing history
      mix self_heal --history

      # Set healing mode
      mix self_heal --mode autonomous
      mix self_heal --mode supervised
      mix self_heal --mode manual

      # Circuit breaker status
      mix self_heal --circuits

      # Pattern engine status
      mix self_heal --patterns

      # Activate emergency mode
      mix self_heal --emergency "Critical failure detected"

      # Deactivate emergency mode
      mix self_heal --deactivate-emergency

  ## Options

      --health          Show detailed health status
      --check           Force immediate health check
      --heal            Trigger healing for specified component
      --pending         Show pending issues
      --history         Show healing history
      --mode            Set healing mode
      --circuits        Show circuit breaker status
      --patterns        Show failure pattern library
      --emergency       Activate emergency mode with reason
      --deactivate-emergency  Deactivate emergency mode
      --json            Output in JSON format
      --quiet           Suppress informational messages

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Platform resilience without compromise.
  """

  use Mix.Task
  require Logger

  alias Prismatic.Safety.SelfHealing.{
    CircuitBreakerRegistry,
    Coordinator,
    FailurePatternEngine
  }

  @shortdoc "Manage platform self-healing infrastructure"

  @switches [
    health: :boolean,
    check: :boolean,
    heal: :string,
    pending: :boolean,
    history: :boolean,
    mode: :string,
    circuits: :boolean,
    patterns: :boolean,
    emergency: :string,
    deactivate_emergency: :boolean,
    json: :boolean,
    quiet: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} = OptionParser.parse(args, switches: @switches)

    # Ensure application is started
    Mix.Task.run("app.start")

    # Check if coordinator is running
    unless Process.whereis(Coordinator) do
      Mix.shell().error("Self-Healing Coordinator is not running.")
      Mix.shell().error("Ensure prismatic_safety application is started.")
      exit({:shutdown, 1})
    end

    execute_command(opts)
  end

  defp execute_command(opts) do
    cond do
      Map.get(opts, :emergency) ->
        handle_emergency(Map.get(opts, :emergency), opts)

      Map.get(opts, :deactivate_emergency) ->
        handle_deactivate_emergency(opts)

      Map.get(opts, :mode) ->
        handle_set_mode(Map.get(opts, :mode), opts)

      Map.get(opts, :health) ->
        handle_health(opts)

      Map.get(opts, :check) ->
        handle_force_check(opts)

      Map.get(opts, :heal) ->
        handle_heal(Map.get(opts, :heal), opts)

      Map.get(opts, :pending) ->
        handle_pending(opts)

      Map.get(opts, :history) ->
        handle_history(opts)

      Map.get(opts, :circuits) ->
        handle_circuits(opts)

      Map.get(opts, :patterns) ->
        handle_patterns(opts)

      true ->
        handle_status(opts)
    end
  end

  defp handle_status(opts) do
    {:ok, status} = Coordinator.get_status()

    if Map.get(opts, :json) do
      status
      |> maybe_stringify_datetimes()
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Self-Healing Infrastructure Status")

      health_color = health_level_color(status.health_level)

      table_data = [
        [
          "Health Level",
          "#{health_color}#{String.upcase(to_string(status.health_level))}#{color(:reset)}"
        ],
        ["Health Score", "#{Float.round(status.health_score * 100, 1)}%"],
        ["Healing Mode", to_string(status.healing_mode)],
        ["Active Healings", to_string(status.active_healings)],
        ["Pending Issues", to_string(status.pending_issues_count)],
        ["Total Healings", to_string(status.healing_count)],
        ["Success Rate", "#{status.success_rate}%"],
        ["Components", to_string(status.component_count)],
        ["Uptime", format_duration(status.uptime_seconds)],
        ["Last Check", format_datetime(status.last_health_check)]
      ]

      print_table(table_data)

      unless Map.get(opts, :quiet) do
        Mix.shell().info("")
        Mix.shell().info("Use --health, --circuits, --patterns, --pending for detailed views.")
        Mix.shell().info("Use --heal <component> to trigger healing.")
      end
    end
  end

  defp handle_health(opts) do
    {:ok, health} = Coordinator.get_health_status()

    if Map.get(opts, :json) do
      health
      |> maybe_stringify_datetimes()
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Platform Health Status")

      health_color = health_level_color(health.level)

      Mix.shell().info(
        "#{color(:bold)}Overall Health: #{health_color}#{String.upcase(to_string(health.level))}#{color(:reset)} (#{Float.round(health.score * 100, 1)}%)"
      )

      Mix.shell().info("")

      # Components
      if map_size(health.components) > 0 do
        Mix.shell().info("#{color(:cyan)}Components:#{color(:reset)}")

        components = Map.to_list(health.components)

        for {name, comp} <- components do
          status_color = if Map.get(comp, :score) >= 0.9, do: color(:green), else: color(:yellow)
          score = Float.round(Map.get(comp, :score, 1.0) * 100, 1)
          Mix.shell().info("  #{name}: #{status_color}#{score}%#{color(:reset)}")
        end

        Mix.shell().info("")
      end

      # Active healings
      if health.active_healings > 0 do
        Mix.shell().info(
          "#{color(:yellow)}Active Healings: #{health.active_healings}#{color(:reset)}"
        )

        Mix.shell().info("")
      end

      # Pending issues summary
      if health.pending_issues != [] do
        Mix.shell().info(
          "#{color(:red)}Pending Issues: #{length(health.pending_issues)}#{color(:reset)}"
        )

        Mix.shell().info("Use --pending to see details.")
      end
    end
  end

  defp handle_force_check(opts) do
    unless Map.get(opts, :quiet) do
      Mix.shell().info("Forcing health check...")
    end

    {:ok, health} = Coordinator.force_health_check()

    if Map.get(opts, :json) do
      health
      |> maybe_stringify_datetimes()
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      health_color = health_level_color(health.level)
      Mix.shell().info("")
      Mix.shell().info("#{color(:green)}Health check complete.#{color(:reset)}")

      Mix.shell().info(
        "Level: #{health_color}#{String.upcase(to_string(health.level))}#{color(:reset)}"
      )

      Mix.shell().info("Score: #{Float.round(health.score * 100, 1)}%")
    end
  end

  defp handle_heal(component, opts) do
    component_atom = String.to_existing_atom(component)

    unless Map.get(opts, :quiet) do
      Mix.shell().info("Triggering healing for #{component}...")
    end

    case Coordinator.trigger_healing(component_atom) do
      {:ok, result} ->
        if Map.get(opts, :json) do
          result
          |> maybe_stringify_datetimes()
          |> Jason.encode!(pretty: true)
          |> Mix.shell().info()
        else
          status_color = status_color(Map.get(result, :status))

          Mix.shell().info("")
          Mix.shell().info("#{color(:green)}Healing triggered.#{color(:reset)}")
          Mix.shell().info("Status: #{status_color}#{Map.get(result, :status)}#{color(:reset)}")

          if Map.get(result, :duration_ms) do
            Mix.shell().info("Duration: #{Map.get(result, :duration_ms)}ms")
          end

          if Map.get(result, :strategy_id) do
            Mix.shell().info("Strategy: #{Map.get(result, :strategy_id)}")
          end
        end

      {:error, reason} ->
        Mix.shell().error("Healing failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp handle_pending(opts) do
    {:ok, issues} = Coordinator.get_pending_issues()

    if Map.get(opts, :json) do
      issues
      |> Enum.map(&maybe_stringify_datetimes/1)
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Pending Issues")

      if Enum.empty?(issues) do
        Mix.shell().info("#{color(:green)}No pending issues.#{color(:reset)}")
      else
        Mix.shell().info("#{length(issues)} pending issues:\n")

        for issue <- issues do
          event = Map.get(issue, :event, %{})
          severity = Map.get(event, :severity, :unknown)
          severity_color = severity_color(severity)

          Mix.shell().info("  #{color(:bold)}#{Map.get(issue, :id)}#{color(:reset)}")
          Mix.shell().info("    Component: #{Map.get(event, :component, "unknown")}")
          Mix.shell().info("    Severity: #{severity_color}#{severity}#{color(:reset)}")
          Mix.shell().info("    Reason: #{Map.get(issue, :reason, "N/A")}")
          Mix.shell().info("    Created: #{format_datetime(Map.get(issue, :created_at))}")
          Mix.shell().info("")
        end
      end
    end
  end

  defp handle_history(opts) do
    {:ok, history} = Coordinator.get_healing_history(limit: 20)

    if Map.get(opts, :json) do
      history
      |> Enum.map(&maybe_stringify_datetimes/1)
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Healing History")

      if Enum.empty?(history) do
        Mix.shell().info("No healing events recorded.")
      else
        Mix.shell().info("Recent healing events:\n")

        for event <- Enum.take(history, 10) do
          status_color = status_color(Map.get(event, :status))

          Mix.shell().info("  #{color(:bold)}#{Map.get(event, :id)}#{color(:reset)}")
          Mix.shell().info("    Type: #{Map.get(event, :type)}")

          Mix.shell().info(
            "    Status: #{status_color}#{Map.get(event, :status)}#{color(:reset)}"
          )

          if Map.get(event, :strategy_id) do
            Mix.shell().info("    Strategy: #{Map.get(event, :strategy_id)}")
          end

          Mix.shell().info("    Started: #{format_datetime(Map.get(event, :started_at))}")
          Mix.shell().info("")
        end
      end
    end
  end

  defp handle_set_mode(mode_str, opts) do
    mode =
      case mode_str do
        "autonomous" -> :autonomous
        "supervised" -> :supervised
        "manual" -> :manual
        "emergency" -> :emergency
        _ -> nil
      end

    unless mode do
      Mix.shell().error("Invalid mode: #{mode_str}")
      Mix.shell().error("Valid modes: autonomous, supervised, manual, emergency")
      exit({:shutdown, 1})
    end

    case Coordinator.set_healing_mode(mode) do
      :ok ->
        unless Map.get(opts, :quiet) do
          Mix.shell().info("#{color(:green)}Healing mode set to: #{mode}#{color(:reset)}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to set mode: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp handle_circuits(opts) do
    unless Process.whereis(CircuitBreakerRegistry) do
      Mix.shell().error("CircuitBreakerRegistry is not running.")
      exit({:shutdown, 1})
    end

    {:ok, circuits} = CircuitBreakerRegistry.get_all_circuits()
    {:ok, summary} = CircuitBreakerRegistry.get_health_summary()

    if Map.get(opts, :json) do
      %{circuits: circuits, summary: summary}
      |> maybe_stringify_datetimes()
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Circuit Breaker Status")

      status_color =
        case Map.get(summary, :status) do
          :healthy -> color(:green)
          :recovering -> color(:yellow)
          :degraded -> color(:yellow)
          :critical -> color(:red)
          _ -> color(:reset)
        end

      Mix.shell().info(
        "#{color(:bold)}Overall: #{status_color}#{String.upcase(to_string(Map.get(summary, :status)))}#{color(:reset)}"
      )

      Mix.shell().info("Health: #{Map.get(summary, :health_percentage)}%")
      Mix.shell().info("")

      if Enum.empty?(circuits) do
        Mix.shell().info("No circuits registered.")
      else
        table_data =
          circuits
          |> Enum.map(fn c ->
            state_color =
              case c.state do
                :closed -> color(:green)
                :half_open -> color(:yellow)
                :open -> color(:red)
              end

            [
              to_string(c.name),
              "#{state_color}#{c.state}#{color(:reset)}",
              to_string(c.error_count),
              to_string(c.success_count),
              to_string(c.total_count)
            ]
          end)

        headers = ["Circuit", "State", "Errors", "Successes", "Total"]
        print_table_with_headers(headers, table_data)
      end
    end
  end

  defp handle_patterns(opts) do
    unless Process.whereis(FailurePatternEngine) do
      Mix.shell().error("FailurePatternEngine is not running.")
      exit({:shutdown, 1})
    end

    {:ok, patterns} = FailurePatternEngine.get_pattern_library()
    {:ok, status} = FailurePatternEngine.get_status()

    if Map.get(opts, :json) do
      %{patterns: patterns, status: status}
      |> maybe_stringify_datetimes()
      |> Jason.encode!(pretty: true)
      |> Mix.shell().info()
    else
      print_header("Failure Pattern Engine")

      Mix.shell().info("Events Recorded: #{status.event_count}")
      Mix.shell().info("Patterns: #{status.pattern_count}")
      Mix.shell().info("Predictions Made: #{status.prediction_count}")
      Mix.shell().info("")

      if Enum.empty?(patterns) do
        Mix.shell().info("No patterns registered.")
      else
        Mix.shell().info("#{color(:cyan)}Pattern Library:#{color(:reset)}")

        for pattern <- Enum.take(patterns, 10) do
          Mix.shell().info("")
          Mix.shell().info("  #{color(:bold)}#{pattern.name}#{color(:reset)} (#{pattern.id})")
          Mix.shell().info("    Category: #{pattern.category}")
          Mix.shell().info("    Frequency: #{pattern.frequency}")
          Mix.shell().info("    Confidence: #{Float.round(pattern.confidence * 100, 1)}%")
          Mix.shell().info("    Recovery: #{pattern.recovery_strategy || "N/A"}")
        end
      end
    end
  end

  defp handle_emergency(reason, opts) do
    case Coordinator.activate_emergency_mode(reason) do
      :ok ->
        unless Map.get(opts, :quiet) do
          Mix.shell().info(
            "#{color(:red)}#{color(:bold)}EMERGENCY MODE ACTIVATED#{color(:reset)}"
          )

          Mix.shell().info("Reason: #{reason}")
        end

      {:error, error} ->
        Mix.shell().error("Failed to activate emergency mode: #{inspect(error)}")
        exit({:shutdown, 1})
    end
  end

  defp handle_deactivate_emergency(opts) do
    case Coordinator.deactivate_emergency_mode() do
      :ok ->
        unless Map.get(opts, :quiet) do
          Mix.shell().info("#{color(:green)}Emergency mode deactivated.#{color(:reset)}")
        end

      {:error, error} ->
        Mix.shell().error("Failed to deactivate emergency mode: #{inspect(error)}")
        exit({:shutdown, 1})
    end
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
    all_rows = [headers | rows]

    widths =
      Enum.reduce(all_rows, List.duplicate(0, length(headers)), fn row, acc ->
        row
        |> Enum.with_index()
        |> Enum.map(fn {cell, idx} ->
          max(String.length(strip_ansi(to_string(cell))), Enum.at(acc, idx))
        end)
      end)

    header_str =
      headers
      |> Enum.with_index()
      |> Enum.map(fn {h, idx} ->
        String.pad_trailing(h, Enum.at(widths, idx))
      end)
      |> Enum.join("  ")

    Mix.shell().info("  #{color(:bold)}#{header_str}#{color(:reset)}")
    Mix.shell().info("  " <> String.duplicate("-", String.length(header_str)))

    Enum.each(rows, fn row ->
      row_str =
        row
        |> Enum.with_index()
        |> Enum.map(fn {cell, idx} ->
          cell_str = to_string(cell)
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

  defp maybe_stringify_datetimes(map) when is_map(map) do
    Enum.reduce(map, %{}, fn {k, v}, acc ->
      new_v =
        case v do
          %DateTime{} = dt -> DateTime.to_iso8601(dt)
          m when is_map(m) -> maybe_stringify_datetimes(m)
          l when is_list(l) -> Enum.map(l, &maybe_stringify_datetimes/1)
          other -> other
        end

      Map.put(acc, k, new_v)
    end)
  end

  defp maybe_stringify_datetimes(other), do: other

  defp health_level_color(level) do
    case level do
      :optimal -> color(:green)
      :healthy -> color(:green)
      :degraded -> color(:yellow)
      :critical -> color(:red)
      :emergency -> color(:red)
      _ -> color(:reset)
    end
  end

  defp severity_color(severity) do
    case severity do
      :info -> color(:blue)
      :warning -> color(:yellow)
      :error -> color(:red)
      :critical -> color(:red)
      :fatal -> color(:red)
      _ -> color(:reset)
    end
  end

  defp status_color(status) do
    case status do
      :success -> color(:green)
      :partial_success -> color(:yellow)
      :failure -> color(:red)
      :rollback -> color(:red)
      :error -> color(:red)
      _ -> color(:reset)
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
