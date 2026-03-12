defmodule Mix.Tasks.Deployment.Gate do
  @shortdoc "Zero-downtime deployment health gates"

  @moduledoc """
  Zero-downtime deployment health gate operations.

  Provides command-line interface for deployment health verification,
  traffic routing decisions, and post-deployment validation.

  ## Usage

      # Pre-deployment health check
      mix deployment.gate --check

      # Evaluate deployment readiness with detailed report
      mix deployment.gate --evaluate

      # Validate deployment after completion
      mix deployment.gate --validate DEPLOYMENT_ID

      # Check traffic routing decision
      mix deployment.gate --traffic

      # Get gate configuration
      mix deployment.gate --config

      # Continuous monitoring during deployment
      mix deployment.gate --monitor DEPLOYMENT_ID --duration 600

  ## Exit Codes

  - 0: Success (healthy/ready)
  - 1: Warning (caution/degraded)
  - 2: Error (blocked/failed)
  - 3: System error (cannot assess)

  ## Examples

      # CI/CD pipeline integration
      mix deployment.gate --evaluate
      if [ $? -eq 0 ]; then
        echo "Deploying..."
        deploy_application
        mix deployment.gate --validate $DEPLOYMENT_ID
      else
        echo "Deployment blocked due to health issues"
        exit 1
      fi

      # Load balancer health probe
      mix deployment.gate --traffic --json
  """

  use Mix.Task

  alias PrismaticHealth.DeploymentGate

  require Logger

  @switches [
    check: :boolean,
    evaluate: :boolean,
    validate: :string,
    traffic: :boolean,
    config: :boolean,
    monitor: :string,
    duration: :integer,
    json: :boolean,
    verbose: :boolean,
    quiet: :boolean
  ]

  def run(args) do
    {opts, remaining_args, []} = OptionParser.parse(args, switches: @switches)

    # Ensure application is started
    Application.ensure_all_started(:prismatic_health)
    Application.ensure_all_started(:prismatic_supervisor)

    verbose = Keyword.get(opts, :verbose, false)
    quiet = Keyword.get(opts, :quiet, false)
    json = Keyword.get(opts, :json, false)

    cond do
      Keyword.get(opts, :check) ->
        run_health_check(json, verbose, quiet)

      Keyword.get(opts, :evaluate) ->
        run_deployment_evaluation(json, verbose, quiet)

      validate_id = Keyword.get(opts, :validate) ->
        run_deployment_validation(validate_id, json, verbose, quiet)

      Keyword.get(opts, :traffic) ->
        run_traffic_routing_check(json, verbose, quiet)

      Keyword.get(opts, :config) ->
        run_config_display(json, verbose, quiet)

      monitor_id = Keyword.get(opts, :monitor) ->
        duration = Keyword.get(opts, :duration, 300)
        run_continuous_monitoring(monitor_id, duration, json, verbose, quiet)

      true ->
        show_help()
    end
  end

  ## Command Implementations

  defp run_health_check(json, verbose, quiet) do
    if DeploymentGate.ready_for_traffic?() do
      output_result(
        %{
          status: "ready",
          message: "Platform ready for traffic",
          timestamp: DateTime.utc_now()
        },
        json,
        verbose,
        quiet
      )

      System.halt(0)
    else
      output_result(
        %{
          status: "not_ready",
          message: "Platform not ready for traffic",
          timestamp: DateTime.utc_now()
        },
        json,
        verbose,
        quiet
      )

      System.halt(2)
    end
  end

  defp run_deployment_evaluation(json, verbose, quiet) do
    if !quiet, do: Mix.shell().info("🔍 Evaluating deployment readiness...")

    case DeploymentGate.evaluate_deployment() do
      {:ok, evaluation} ->
        exit_code =
          case evaluation.decision do
            :pass -> 0
            :caution -> 1
            :block -> 2
          end

        if !json do
          display_evaluation_summary(evaluation, verbose)
        end

        output_result(evaluation, json, verbose, quiet)
        System.halt(exit_code)

      {:error, reason} ->
        error_result = %{
          status: "error",
          message: "Failed to evaluate deployment readiness",
          error: inspect(reason),
          timestamp: DateTime.utc_now()
        }

        output_result(error_result, json, verbose, quiet)
        System.halt(3)
    end
  end

  defp run_deployment_validation(deployment_id, json, verbose, quiet) do
    if !quiet, do: Mix.shell().info("🔬 Validating deployment: #{deployment_id}")

    case DeploymentGate.validate_deployment(deployment_id) do
      {:ok, result} ->
        exit_code =
          case result.status do
            :passed -> 0
            :degraded -> 1
            :failed -> 2
            :unknown -> 3
          end

        if !json do
          display_validation_summary(result, verbose)
        end

        output_result(result, json, verbose, quiet)
        System.halt(exit_code)

      {:error, reason} ->
        error_result = %{
          status: "error",
          message: "Failed to validate deployment",
          deployment_id: deployment_id,
          error: inspect(reason),
          timestamp: DateTime.utc_now()
        }

        output_result(error_result, json, verbose, quiet)
        System.halt(3)
    end
  end

  defp run_traffic_routing_check(json, verbose, quiet) do
    case DeploymentGate.traffic_routing_decision() do
      {:ok, routing} ->
        exit_code = if routing.can_accept_traffic, do: 0, else: 2

        if !json do
          display_routing_summary(routing, verbose)
        end

        output_result(routing, json, verbose, quiet)
        System.halt(exit_code)

      {:error, reason} ->
        error_result = %{
          status: "error",
          message: "Failed to determine traffic routing",
          error: inspect(reason),
          timestamp: DateTime.utc_now()
        }

        output_result(error_result, json, verbose, quiet)
        System.halt(3)
    end
  end

  defp run_config_display(json, verbose, quiet) do
    config = DeploymentGate.get_gate_config()

    if !json do
      display_config(config, verbose)
    end

    output_result(config, json, verbose, quiet)
    System.halt(0)
  end

  defp run_continuous_monitoring(deployment_id, duration_seconds, json, verbose, quiet) do
    if !quiet, do: Mix.shell().info("📊 Monitoring deployment: #{deployment_id} for #{duration_seconds}s")

    start_time = System.monotonic_time(:second)
    end_time = start_time + duration_seconds

    monitoring_loop(deployment_id, end_time, json, verbose, quiet, [])
  end

  ## Display Functions

  defp display_evaluation_summary(evaluation, verbose) do
    Mix.shell().info("📋 Deployment Evaluation Summary")
    Mix.shell().info("═══════════════════════════════")

    # Overall decision
    decision_icon =
      case evaluation.decision do
        :pass -> "✅"
        :caution -> "⚠️"
        :block -> "❌"
      end

    Mix.shell().info("#{decision_icon} Decision: #{String.upcase(to_string(evaluation.decision))}")
    Mix.shell().info("Score: #{:erlang.float_to_binary(evaluation.overall_score * 100, decimals: 1)}%")

    # Tier breakdown
    if verbose and map_size(evaluation.tier_scores) > 0 do
      Mix.shell().info("\nTier Scores:")

      for {tier, score} <- evaluation.tier_scores do
        Mix.shell().info("  #{tier}: #{:erlang.float_to_binary(score * 100, decimals: 1)}%")
      end
    end

    # Blocking issues
    if evaluation.blocking_issues != [] do
      Mix.shell().info("\n🚫 Blocking Issues:")

      for issue <- evaluation.blocking_issues do
        severity_icon =
          case issue.severity do
            :blocking -> "🛑"
            :warning -> "⚠️"
            _ -> "ℹ️"
          end

        Mix.shell().info("  #{severity_icon} #{issue.message}")

        if verbose and Map.has_key?(issue, :action) do
          Mix.shell().info("    Action: #{issue.action}")
        end
      end
    end

    # Recommendations
    if evaluation.recommendations != [] do
      Mix.shell().info("\n💡 Recommendations:")

      for rec <- evaluation.recommendations do
        Mix.shell().info("  • #{rec}")
      end
    end

    Mix.shell().info("")
  end

  defp display_validation_summary(result, verbose) do
    Mix.shell().info("🔬 Deployment Validation Results")
    Mix.shell().info("═══════════════════════════════")

    status_icon =
      case result.status do
        :passed -> "✅"
        :degraded -> "⚠️"
        :failed -> "❌"
        :unknown -> "❓"
      end

    Mix.shell().info("#{status_icon} Status: #{String.upcase(to_string(result.status))}")
    Mix.shell().info("Average Score: #{:erlang.float_to_binary(result.average_score * 100, decimals: 1)}%")
    Mix.shell().info("Checks Performed: #{result.checks_performed}")

    if verbose do
      Mix.shell().info("\nDecision Breakdown:")
      Mix.shell().info("  Pass: #{result.decision_counts.pass}")
      Mix.shell().info("  Caution: #{result.decision_counts.caution}")
      Mix.shell().info("  Block: #{result.decision_counts.block}")
    end

    Mix.shell().info("\n💡 #{result.recommendation}")
    Mix.shell().info("")
  end

  defp display_routing_summary(routing, verbose) do
    Mix.shell().info("🚦 Traffic Routing Decision")
    Mix.shell().info("══════════════════════════")

    traffic_icon = if routing.can_accept_traffic, do: "✅", else: "🛑"
    Mix.shell().info("#{traffic_icon} Can Accept Traffic: #{routing.can_accept_traffic}")
    Mix.shell().info("Traffic Percentage: #{routing.percentage}%")

    if verbose do
      Mix.shell().info("Reason: #{routing.reason}")
    end

    Mix.shell().info("")
  end

  defp display_config(config, verbose) do
    Mix.shell().info("⚙️ Deployment Gate Configuration")
    Mix.shell().info("═══════════════════════════════")

    Mix.shell().info(
      "Tier 1 Block Threshold: #{:erlang.float_to_binary(config.tier1_block_threshold * 100, decimals: 1)}%"
    )

    Mix.shell().info(
      "Tier 1 Caution Threshold: #{:erlang.float_to_binary(config.tier1_caution_threshold * 100, decimals: 1)}%"
    )

    Mix.shell().info(
      "Tier 2 Caution Threshold: #{:erlang.float_to_binary(config.tier2_caution_threshold * 100, decimals: 1)}%"
    )

    Mix.shell().info(
      "Overall Pass Threshold: #{:erlang.float_to_binary(config.overall_pass_threshold * 100, decimals: 1)}%"
    )

    if verbose do
      Mix.shell().info("Validation Duration: #{div(config.validation_duration_ms, 1000)}s")
      Mix.shell().info("Check Interval: #{div(config.check_interval_ms, 1000)}s")
    end

    Mix.shell().info("")
  end

  defp monitoring_loop(deployment_id, end_time, json, verbose, quiet, history) do
    current_time = System.monotonic_time(:second)

    if current_time >= end_time do
      # Monitoring complete
      if !quiet, do: Mix.shell().info("📊 Monitoring complete for #{deployment_id}")

      summary = %{
        deployment_id: deployment_id,
        monitoring_duration: length(history),
        checks: history,
        completed_at: DateTime.utc_now()
      }

      output_result(summary, json, verbose, quiet)
      System.halt(0)
    else
      # Perform check
      case DeploymentGate.evaluate_deployment() do
        {:ok, evaluation} ->
          check_entry = %{
            timestamp: DateTime.utc_now(),
            decision: evaluation.decision,
            score: evaluation.overall_score,
            elapsed_seconds: current_time - (end_time - (length(history) + 1) * 30)
          }

          if !(quiet or json) do
            decision_icon =
              case evaluation.decision do
                :pass -> "✅"
                :caution -> "⚠️"
                :block -> "❌"
              end

            Mix.shell().info(
              "#{decision_icon} #{DateTime.to_string(check_entry.timestamp)} - #{evaluation.decision} (#{Float.round(evaluation.overall_score * 100, 1)}%)"
            )
          end

          # Non-blocking wait for 30 seconds between checks
          receive do
          after
            30_000 -> :continue
          end

          monitoring_loop(deployment_id, end_time, json, verbose, quiet, [check_entry | history])

        {:error, reason} ->
          if !quiet, do: Mix.shell().error("Health check failed: #{inspect(reason)}")
          # Non-blocking wait after error
          receive do
          after
            30_000 -> :continue
          end

          monitoring_loop(deployment_id, end_time, json, verbose, quiet, history)
      end
    end
  end

  defp output_result(result, json, _verbose, quiet) do
    cond do
      json ->
        Mix.shell().info(Jason.encode!(result, pretty: true))

      not quiet ->
        # Result already displayed in non-JSON mode
        :ok

      true ->
        :ok
    end
  end

  defp show_help do
    Mix.shell().info("""
    Zero-downtime deployment health gates

    Usage:
      mix deployment.gate [options]

    Options:
      --check                 Quick health check (exit 0 if ready)
      --evaluate              Evaluate deployment readiness
      --validate DEPLOYMENT   Validate completed deployment
      --traffic               Check traffic routing decision
      --config                Show gate configuration
      --monitor DEPLOYMENT    Continuous monitoring
      --duration SECONDS      Monitoring duration (default: 300)
      --json                  Output in JSON format
      --verbose               Verbose output
      --quiet                 Suppress non-essential output

    Exit Codes:
      0 - Success (healthy/ready/passed)
      1 - Warning (caution/degraded)
      2 - Error (blocked/failed)
      3 - System error (cannot assess)

    Examples:
      mix deployment.gate --evaluate
      mix deployment.gate --validate prod-deploy-1234
      mix deployment.gate --traffic --json
    """)
  end
end
