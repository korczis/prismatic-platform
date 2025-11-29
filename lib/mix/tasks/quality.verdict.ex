defmodule Mix.Tasks.Quality.Verdict do
  @moduledoc """
  Run PrismaticTooling unified quality verdict check.

  This task provides a simple binary verdict (`:ok` or `:error`) for CI/CD pipelines
  and local development. It aggregates results from all quality subsystems:

  - Quality gates (compilation, Credo, tests, TODOs, etc.)
  - MCP infrastructure health
  - Context management health

  ## Usage

      mix quality.verdict              # Run verdict check
      mix quality.verdict --verbose    # Show detailed health information
      mix quality.verdict --json       # Output as JSON

  ## Exit Codes

  - 0: All quality gates passed (`:ok` verdict)
  - 1: One or more quality gates failed (`:error` verdict)

  ## Examples

      # CI/CD integration
      mix quality.verdict || exit 1

      # Local development with details
      mix quality.verdict --verbose

      # JSON output for tooling integration
      mix quality.verdict --json | jq .
  """

  use Mix.Task

  @shortdoc "Run unified quality verdict check"

  @impl Mix.Task
  def run(args) do
    # Ensure applications are loaded
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [verbose: :boolean, json: :boolean],
        aliases: [v: :verbose, j: :json]
      )

    verbose? = opts[:verbose] || false
    json? = opts[:json] || false

    # Run verdict check
    verdict = PrismaticTooling.verdict()

    # Get detailed health if verbose or error
    health_result =
      if verbose? || verdict == :error do
        case PrismaticTooling.health() do
          {:ok, health} -> health
          {:error, reason} -> %{error: reason}
        end
      else
        nil
      end

    # Output results
    if json? do
      output_json(verdict, health_result)
    else
      output_text(verdict, health_result, verbose?)
    end

    # Exit with appropriate code
    if verdict == :ok do
      Mix.shell().info("\n✅ Quality verdict: :ok")
      System.halt(0)
    else
      Mix.shell().error("\n❌ Quality verdict: :error")
      System.halt(1)
    end
  end

  defp output_json(verdict, health) do
    result = %{
      verdict: verdict,
      health: health
    }

    Mix.shell().info(Jason.encode!(result, pretty: true))
  end

  defp output_text(:ok, nil, _verbose?) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏆 QUALITY VERDICT: PASS")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("All quality gates passed")
  end

  defp output_text(:ok, health, true) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏆 QUALITY VERDICT: PASS")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    output_health_details(health)
  end

  defp output_text(:error, health, _verbose?) do
    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().error("❌ QUALITY VERDICT: FAIL")
    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().error("")

    if health do
      output_health_details(health)
      output_failed_gates(health)
    end
  end

  defp output_health_details(health) do
    Mix.shell().info("📊 Platform Health Overview")
    Mix.shell().info("   Overall Status: #{health.overall_status}")
    Mix.shell().info("   Quality Score: #{health.quality_score}/100")
    Mix.shell().info("   Quality Verdict: #{health.quality_verdict}")
    Mix.shell().info("   MCP Status: #{health.mcp_status}")
    Mix.shell().info("   MCP Servers Healthy: #{health.mcp_servers_healthy}")
    Mix.shell().info("   Context Health: #{health.context_health}")
    Mix.shell().info("   Active Sessions: #{health.active_sessions}")
    Mix.shell().info("")
  end

  defp output_failed_gates(health) do
    Mix.shell().error("❌ Failed Subsystems:")

    if health.quality_verdict == :error do
      Mix.shell().error("   • Quality Gates - Score: #{health.quality_score}/100")

      if quality_details = Map.get(health.details, :quality) do
        failed_gates =
          quality_details
          |> Enum.filter(fn {_gate, result} -> Map.get(result, :status) == :fail end)
          |> Enum.map(fn {gate, result} ->
            violations = Map.get(result, :violations) || Map.get(result, :count, 0)
            "     - #{gate}: #{violations} violations"
          end)

        if length(failed_gates) > 0 do
          Mix.shell().error("     Failed gates:")
          Enum.each(failed_gates, &Mix.shell().error/1)
        end
      end
    end

    if health.mcp_status not in [:healthy, :degraded] do
      Mix.shell().error("   • MCP Infrastructure - Status: #{health.mcp_status}")

      if mcp_details = Map.get(health.details, :mcp) do
        Mix.shell().error(
          "     Healthy: #{Map.get(mcp_details, :healthy_servers)}/#{Map.get(mcp_details, :total_servers)}"
        )
      end
    end

    if health.context_health not in [:healthy, :degraded] do
      Mix.shell().error("   • Context Management - Status: #{health.context_health}")

      if context_details = Map.get(health.details, :context) do
        Mix.shell().error("     Active sessions: #{Map.get(context_details, :active_sessions)}")
        Mix.shell().error("     Stale sessions: #{Map.get(context_details, :stale_sessions, 0)}")
      end
    end
  end
end
