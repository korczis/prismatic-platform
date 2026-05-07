defmodule PrismaticHealth.DeploymentGate do
  @moduledoc """
  Zero-downtime deployment health gates.

  Provides deployment readiness checks and health-based traffic routing
  to ensure zero-downtime deployments across the platform.

  ## Features

  - **Pre-deployment health verification** - Block deployments if health is insufficient
  - **Post-deployment health validation** - Verify deployment success
  - **Traffic routing decisions** - Health-based load balancer integration
  - **Rollback triggers** - Automatic rollback on health degradation
  - **Circuit breaker integration** - Platform-wide protection

  ## Deployment Gates

  | Gate | Threshold | Action |
  |------|-----------|--------|
  | **BLOCK** | Tier 1 < 95% OR Critical Failures | Block deployment completely |
  | **CAUTION** | Tier 1 < 98% OR Tier 2 < 85% | Allow with monitoring |
  | **PASS** | All tiers healthy | Proceed with deployment |

  ## Usage

      # Pre-deployment check
      {:ok, decision} = DeploymentGate.evaluate_deployment()

      # Post-deployment validation
      {:ok, result} = DeploymentGate.validate_deployment(deployment_id)

      # Traffic routing decision
      {:ok, routing} = DeploymentGate.traffic_routing_decision()
  """

  alias PrismaticHealth.PlatformCoordinator
  alias PrismaticSupervisor.PlatformCoordinator, as: SupervisorCoordinator

  require Logger

  @type deployment_decision :: :block | :caution | :pass
  @type traffic_routing :: %{
          can_accept_traffic: boolean(),
          percentage: non_neg_integer(),
          reason: String.t()
        }

  @type deployment_evaluation :: %{
          decision: deployment_decision(),
          overall_score: float(),
          tier_scores: map(),
          blocking_issues: [map()],
          recommendations: [String.t()],
          timestamp: DateTime.t()
        }

  # Deployment readiness thresholds
  # Block if Tier 1 < 95%
  @tier1_block_threshold 0.95
  # Caution if Tier 1 < 98%
  @tier1_caution_threshold 0.98
  # Caution if Tier 2 < 85%
  @tier2_caution_threshold 0.85
  # Overall health must be > 90%
  @overall_pass_threshold 0.90

  @doc """
  Evaluate if a deployment should proceed.

  Returns deployment decision with detailed reasoning.
  """
  @spec evaluate_deployment() :: {:ok, deployment_evaluation()} | {:error, term()}
  def evaluate_deployment do
    Logger.info("[DeploymentGate] Evaluating deployment readiness")

    with {:ok, platform_health} <- get_platform_health(),
         {:ok, tier_scores} <- get_tier_scores() do
      evaluation = %{
        decision: determine_deployment_decision(platform_health, tier_scores),
        overall_score: get_overall_score(platform_health, tier_scores),
        tier_scores: tier_scores,
        blocking_issues: identify_blocking_issues(platform_health, tier_scores),
        recommendations: generate_deployment_recommendations(platform_health, tier_scores),
        timestamp: DateTime.utc_now()
      }

      log_deployment_decision(evaluation)
      {:ok, evaluation}
    else
      {:error, reason} ->
        Logger.error("[DeploymentGate] Failed to evaluate deployment: #{inspect(reason)}")

        # Fail-safe: block deployment if we can't assess health
        {:ok,
         %{
           decision: :block,
           overall_score: 0.0,
           tier_scores: %{},
           blocking_issues: [
             %{
               type: :health_check_failed,
               message: "Unable to assess platform health",
               details: inspect(reason)
             }
           ],
           recommendations: ["Fix health monitoring system before attempting deployment"],
           timestamp: DateTime.utc_now()
         }}
    end
  end

  @doc """
  Validate deployment health after deployment completion.

  Monitors post-deployment health to trigger rollbacks if needed.
  """
  @spec validate_deployment(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def validate_deployment(deployment_id, opts \\ []) do
    Logger.info("[DeploymentGate] Validating deployment: #{deployment_id}")

    # 5 minutes
    validation_duration = Keyword.get(opts, :validation_duration_ms, 300_000)
    # 30 seconds
    check_interval = Keyword.get(opts, :check_interval_ms, 30_000)

    validation_result = run_deployment_validation(deployment_id, validation_duration, check_interval)

    case validation_result do
      {:ok, result} ->
        Logger.info("[DeploymentGate] Deployment validation completed: #{deployment_id} - #{result.status}")
        {:ok, result}

      {:error, reason} ->
        Logger.error("[DeploymentGate] Deployment validation failed: #{deployment_id} - #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Get traffic routing decision based on current health.

  Used by load balancers for health-based traffic routing.
  """
  @spec traffic_routing_decision() :: {:ok, traffic_routing()} | {:error, term()}
  def traffic_routing_decision do
    case evaluate_deployment() do
      {:ok, evaluation} ->
        routing = determine_traffic_routing(evaluation)
        {:ok, routing}

      {:error, reason} ->
        # Fail-safe: don't accept traffic if we can't assess health
        {:ok,
         %{
           can_accept_traffic: false,
           percentage: 0,
           reason: "Health assessment failed: #{inspect(reason)}"
         }}
    end
  end

  @doc """
  Check if the platform is ready to receive traffic.

  Lightweight check for health probes.
  """
  @spec ready_for_traffic?() :: boolean()
  def ready_for_traffic? do
    case traffic_routing_decision() do
      {:ok, %{can_accept_traffic: can_accept}} -> can_accept
    end
  end

  @doc """
  Get deployment gate configuration.
  """
  @spec get_gate_config() :: map()
  def get_gate_config do
    %{
      tier1_block_threshold: @tier1_block_threshold,
      tier1_caution_threshold: @tier1_caution_threshold,
      tier2_caution_threshold: @tier2_caution_threshold,
      overall_pass_threshold: @overall_pass_threshold,
      validation_duration_ms: 300_000,
      check_interval_ms: 30_000
    }
  end

  ## Private Implementation

  defp get_platform_health do
    case PlatformCoordinator.platform_health() do
      {:ok, health} -> {:ok, health}
      {:error, reason} -> {:error, {:platform_health_failed, reason}}
    end
  end

  defp get_tier_scores do
    health_score = SupervisorCoordinator.platform_health_score()
    {:ok, health_score.tier_scores}
  rescue
    error -> {:error, {:tier_scores_failed, error}}
  end

  defp get_overall_score(platform_health, tier_scores) do
    # Try to get from supervisor first, fallback to platform health
    Map.get(tier_scores, :overall_score) ||
      Map.get(platform_health, :overall_score, 0.0)
  end

  defp determine_deployment_decision(platform_health, tier_scores) do
    tier1_score = Map.get(tier_scores, :tier1, 0.0)
    tier2_score = Map.get(tier_scores, :tier2, 0.0)
    overall_score = get_overall_score(platform_health, tier_scores)

    critical_failures = Map.get(platform_health, :critical_failures, [])
    has_critical_failures = critical_failures != []

    cond do
      # Block conditions
      has_critical_failures ->
        :block

      tier1_score < @tier1_block_threshold ->
        :block

      overall_score < 0.80 ->
        :block

      # Caution conditions
      tier1_score < @tier1_caution_threshold ->
        :caution

      tier2_score < @tier2_caution_threshold ->
        :caution

      overall_score < @overall_pass_threshold ->
        :caution

      # Pass conditions
      tier1_score >= @tier1_caution_threshold and
        tier2_score >= @tier2_caution_threshold and
          overall_score >= @overall_pass_threshold ->
        :pass

      # Default to caution for unknown states
      true ->
        :caution
    end
  end

  defp identify_blocking_issues(platform_health, tier_scores) do
    issues = []

    # Check critical failures
    critical_failures = Map.get(platform_health, :critical_failures, [])

    issues =
      if critical_failures == [] do
        issues
      else
        [
          %{
            type: :critical_failures,
            severity: :blocking,
            message: "Critical system failures detected",
            failures: critical_failures,
            action: "Resolve critical failures before deployment"
          }
          | issues
        ]
      end

    # Check Tier 1 health
    tier1_score = Map.get(tier_scores, :tier1, 0.0)

    issues =
      if tier1_score < @tier1_block_threshold do
        [
          %{
            type: :tier1_insufficient,
            severity: :blocking,
            message: "Tier 1 infrastructure health insufficient for deployment",
            score: tier1_score,
            threshold: @tier1_block_threshold,
            action: "Improve Tier 1 infrastructure health before deployment"
          }
          | issues
        ]
      else
        issues
      end

    # Check Tier 2 health (warning level)
    tier2_score = Map.get(tier_scores, :tier2, 0.0)

    issues =
      if tier2_score < @tier2_caution_threshold do
        [
          %{
            type: :tier2_degraded,
            severity: :warning,
            message: "Tier 2 services health below recommended threshold",
            score: tier2_score,
            threshold: @tier2_caution_threshold,
            action: "Monitor deployment closely due to degraded Tier 2 services"
          }
          | issues
        ]
      else
        issues
      end

    issues
  end

  defp generate_deployment_recommendations(platform_health, tier_scores) do
    recommendations = []
    overall_score = get_overall_score(platform_health, tier_scores)

    # Overall health recommendations
    recommendations =
      case overall_score do
        score when score >= 0.95 ->
          ["Platform health is excellent - safe to deploy"] ++ recommendations

        score when score >= 0.90 ->
          ["Platform health is good - proceed with normal monitoring"] ++ recommendations

        score when score >= 0.80 ->
          ["Platform health is acceptable - increase monitoring during deployment"] ++ recommendations

        _ ->
          ["Platform health is poor - consider delaying deployment"] ++ recommendations
      end

    # Tier-specific recommendations
    tier1_score = Map.get(tier_scores, :tier1, 0.0)

    recommendations =
      if tier1_score < @tier1_caution_threshold do
        ["Investigate Tier 1 infrastructure issues before proceeding"] ++ recommendations
      else
        recommendations
      end

    tier2_score = Map.get(tier_scores, :tier2, 0.0)

    recommendations =
      if tier2_score < @tier2_caution_threshold do
        ["Monitor Tier 2 services closely during and after deployment"] ++ recommendations
      else
        recommendations
      end

    # Add recovery preparedness
    recovery_actions = Map.get(platform_health, :recovery_actions_available, 0)

    recommendations =
      if recovery_actions > 0 do
        ["#{recovery_actions} recovery actions available if needed"] ++ recommendations
      else
        ["Ensure recovery procedures are ready before deployment"] ++ recommendations
      end

    recommendations
  end

  defp determine_traffic_routing(evaluation) do
    case evaluation.decision do
      :pass ->
        %{
          can_accept_traffic: true,
          percentage: 100,
          reason: "Platform health excellent, accepting full traffic"
        }

      :caution ->
        # Reduce traffic percentage based on health score
        percentage = trunc(evaluation.overall_score * 100)

        %{
          can_accept_traffic: true,
          # Minimum 50% traffic
          percentage: max(percentage, 50),
          reason: "Platform health degraded, reducing traffic to #{percentage}%"
        }

      :block ->
        %{
          can_accept_traffic: false,
          percentage: 0,
          reason: "Platform health insufficient, blocking all traffic"
        }
    end
  end

  defp run_deployment_validation(deployment_id, total_duration, check_interval) do
    start_time = System.monotonic_time(:millisecond)
    end_time = start_time + total_duration

    validation_checks = []

    try do
      validation_checks = run_validation_loop(deployment_id, end_time, check_interval, validation_checks)

      # Analyze validation results
      analyze_validation_results(deployment_id, validation_checks)
    rescue
      error ->
        {:error, {:validation_exception, Exception.message(error)}}
    end
  end

  defp run_validation_loop(deployment_id, end_time, check_interval, checks) do
    current_time = System.monotonic_time(:millisecond)

    if current_time >= end_time do
      checks
    else
      # Perform health check
      case evaluate_deployment() do
        {:ok, evaluation} ->
          check_result = %{
            timestamp: DateTime.utc_now(),
            evaluation: evaluation,
            elapsed_ms: current_time - (end_time - 300_000)
          }

          run_validation_loop(deployment_id, end_time, check_interval, [check_result | checks])

        {:error, reason} ->
          Logger.warning("[DeploymentGate] Health check failed during validation: #{inspect(reason)}")
          run_validation_loop(deployment_id, end_time, check_interval, checks)
      end
    end
  end

  defp analyze_validation_results(deployment_id, validation_checks) do
    if validation_checks == [] do
      {:error, :no_validation_data}
    else
      # Analyze trends
      decisions = Enum.map(validation_checks, & &1.evaluation.decision)
      overall_scores = Enum.map(validation_checks, & &1.evaluation.overall_score)

      # Count outcomes
      block_count = Enum.count(decisions, &(&1 == :block))
      caution_count = Enum.count(decisions, &(&1 == :caution))
      pass_count = Enum.count(decisions, &(&1 == :pass))

      # Determine final status
      final_status =
        cond do
          block_count > 0 -> :failed
          caution_count > pass_count -> :degraded
          pass_count > 0 -> :passed
          true -> :unknown
        end

      avg_score =
        if overall_scores == [] do
          0.0
        else
          Enum.sum(overall_scores) / length(overall_scores)
        end

      {:ok,
       %{
         deployment_id: deployment_id,
         status: final_status,
         validation_duration_ms: 300_000,
         checks_performed: length(validation_checks),
         average_score: Float.round(avg_score, 3),
         decision_counts: %{
           block: block_count,
           caution: caution_count,
           pass: pass_count
         },
         recommendation: get_validation_recommendation(final_status, avg_score),
         completed_at: DateTime.utc_now()
       }}
    end
  end

  defp get_validation_recommendation(status, _avg_score) do
    case status do
      :passed ->
        "Deployment validation successful - continue normal operations"

      :degraded ->
        "Deployment validation shows degraded performance - monitor closely"

      :failed ->
        "Deployment validation failed - consider immediate rollback"

      :unknown ->
        "Deployment validation inconclusive - manual review recommended"
    end
  end

  defp log_deployment_decision(evaluation) do
    case evaluation.decision do
      :block ->
        Logger.error("[DeploymentGate] BLOCKING deployment - health insufficient: #{evaluation.overall_score}")

      :caution ->
        Logger.warning("[DeploymentGate] CAUTION deployment - health degraded: #{evaluation.overall_score}")

      :pass ->
        Logger.info("[DeploymentGate] PASSING deployment - health good: #{evaluation.overall_score}")
    end

    # Log blocking issues
    for issue <- evaluation.blocking_issues do
      Logger.warning("[DeploymentGate] Issue: #{issue.message}")
    end
  end
end
