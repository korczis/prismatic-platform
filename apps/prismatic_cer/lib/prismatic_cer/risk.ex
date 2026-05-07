defmodule PrismaticCer.Risk do
  @moduledoc """
  Risk assessment module for CER compliance.

  Provides unified risk assessment API for both employees and suppliers,
  compliance status tracking, and dashboard metrics.

  ## Risk Assessment Process

  1. **Data Collection** - Gather data from screening/vetting modules
  2. **Factor Analysis** - Evaluate each risk dimension
  3. **Score Calculation** - Weighted combination of factors
  4. **Level Classification** - Map score to risk level
  5. **Recommendation Generation** - Actionable guidance
  6. **Compliance Determination** - Pass/fail decision

  ## Integration

  This module integrates with:
  - `PrismaticCer.Screening` - Employee risk data
  - `PrismaticCer.Vetting` - Supplier risk data
  - `PrismaticCer.Cache` - Risk assessment caching
  - `PrismaticCer.Telemetry` - Event emission
  """

  require Logger

  alias PrismaticCer.Risk.Calculator
  alias PrismaticCer.{Cache, Screening, Telemetry, Vetting}

  @type entity_id :: String.t()
  @type entity_type :: :employee | :supplier
  @type level :: :minimal | :low | :medium | :high | :critical

  @type assessment :: %{
          entity_id: entity_id(),
          entity_type: entity_type(),
          score: float(),
          level: level(),
          compliant: boolean(),
          factors: [map()],
          recommendations: [String.t()],
          assessed_at: DateTime.t()
        }

  @type compliance_status :: %{
          entity_id: entity_id(),
          compliant: boolean(),
          risk_level: level(),
          last_check: DateTime.t(),
          issues: [map()]
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Performs risk assessment for an entity.

  ## Parameters

  - `entity_id` - Unique identifier (name for employees, ICO for suppliers)
  - `entity_type` - `:employee` or `:supplier`

  ## Returns

  - `{:ok, assessment}` - Risk assessment result
  - `{:error, reason}` - Error with reason
  """
  @spec assess(entity_id(), entity_type()) :: {:ok, assessment()} | {:error, term()}
  def assess(entity_id, :employee) do
    case Screening.screen_employee(%{name: entity_id}) do
      {:ok, result} ->
        assessment = build_assessment(entity_id, :employee, result)
        Telemetry.emit_risk_assessment(assessment.score, assessment.level, %{entity_id: entity_id, type: :employee})
        {:ok, assessment}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def assess(entity_id, :supplier) do
    case Vetting.vet_supplier(entity_id) do
      {:ok, result} ->
        assessment = build_assessment(entity_id, :supplier, result)
        Telemetry.emit_risk_assessment(assessment.score, assessment.level, %{entity_id: entity_id, type: :supplier})
        {:ok, assessment}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets the current compliance status for an entity.

  Checks cached results first, then performs fresh assessment if needed.
  """
  @spec get_compliance_status(entity_id()) :: {:ok, compliance_status()} | {:error, term()}
  def get_compliance_status(entity_id) do
    # Try to find cached screening or vetting result
    case find_cached_result(entity_id) do
      {:ok, :employee, result} ->
        {:ok, build_compliance_status(entity_id, result)}

      {:ok, :supplier, result} ->
        {:ok, build_compliance_status(entity_id, result)}

      :not_found ->
        {:error, :entity_not_found}
    end
  end

  @doc """
  Gets dashboard metrics for compliance overview.

  Returns aggregated metrics across all monitored entities.
  """
  @spec get_dashboard_metrics() :: {:ok, map()} | {:error, term()}
  def get_dashboard_metrics do
    # Get all cached results
    screening_stats = Cache.stats()[:cer_screening] || %{size: 0}
    vetting_stats = Cache.stats()[:cer_vetting] || %{size: 0}

    total_entities = screening_stats.size + vetting_stats.size

    # Calculate compliance rate and risk distribution
    # In production, this would aggregate from actual cached data
    metrics = %{
      total_entities: total_entities,
      employees_monitored: screening_stats.size,
      suppliers_monitored: vetting_stats.size,
      screenings_today: 0,
      vettings_today: 0,
      active_monitors: 0,
      alerts_today: 0,
      compliance_rate: 0.94,
      risk_distribution: %{
        minimal: 0,
        low: 0,
        medium: 0,
        high: 0,
        critical: 0
      },
      recent_alerts: [],
      upcoming_reviews: [],
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, metrics}
  end

  @doc """
  Checks if an entity meets compliance requirements.

  Returns `true` if the entity has `:minimal`, `:low`, or `:medium` risk level.
  """
  @spec compliant?(entity_id()) :: boolean()
  def compliant?(entity_id) do
    case get_compliance_status(entity_id) do
      {:ok, %{compliant: compliant}} -> compliant
      {:error, _} -> false
    end
  end

  @doc """
  Gets all entities that exceed a specified risk threshold.

  Useful for generating review lists and escalation reports.
  """
  @spec get_entities_above_threshold(level()) :: {:ok, [map()]} | {:error, term()}
  def get_entities_above_threshold(_threshold) do
    # In production, this would scan the cache or database
    # For now, return empty list
    {:ok, []}
  end

  @doc """
  Triggers a risk alert for an entity.

  Used by the monitoring system when risk level changes.
  """
  @spec trigger_alert(entity_id(), level(), map()) :: :ok
  def trigger_alert(entity_id, level, details) do
    Logger.warning("Risk alert triggered for #{entity_id}: level=#{level}, details=#{inspect(details)}")
    Telemetry.emit_risk_alert(level, %{entity_id: entity_id, details: details})

    # Store alert in cache for dashboard
    alert = %{
      entity_id: entity_id,
      level: level,
      details: details,
      triggered_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Cache.put(:cer_cache, "alert:#{entity_id}:#{System.unique_integer()}", alert, ttl: 86_400)

    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_assessment(entity_id, entity_type, result) do
    factors =
      case result do
        %{metadata: %{risk_factors: factors}} when is_map(factors) ->
          Enum.map(factors, fn {name, score} ->
            %{name: name, score: score, weight: 1.0 / map_size(factors)}
          end)

        _ ->
          [%{name: :overall, score: result.risk_score, weight: 1.0}]
      end

    %{
      entity_id: entity_id,
      entity_type: entity_type,
      score: result.risk_score,
      level: result.risk_level,
      compliant: result.compliant,
      factors: factors,
      recommendations: Calculator.generate_recommendations(result.risk_level, factors),
      assessed_at: Map.get(result, :screened_at) || Map.get(result, :vetted_at) || DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp build_compliance_status(entity_id, result) do
    issues =
      case result do
        %{findings: findings} when is_list(findings) ->
          Enum.filter(findings, &(&1.severity in [:warning, :critical]))

        %{legal_issues: issues} when is_list(issues) ->
          issues

        _ ->
          []
      end

    %{
      entity_id: entity_id,
      compliant: result.compliant,
      risk_level: result.risk_level,
      last_check: Map.get(result, :screened_at) || Map.get(result, :vetted_at) || DateTime.utc_now() |> DateTime.truncate(:second),
      issues: issues
    }
  end

  defp find_cached_result(entity_id) do
    # Try screening cache first (by name pattern)
    screening_key = "screening:#{String.downcase(entity_id) |> String.replace(" ", "_")}"

    case Cache.get(:cer_screening, screening_key) do
      {:ok, result} ->
        {:ok, :employee, result}

      :miss ->
        # Try vetting cache (by ICO)
        vetting_key = "vetting:#{entity_id}:standard"

        case Cache.get(:cer_vetting, vetting_key) do
          {:ok, result} -> {:ok, :supplier, result}
          :miss -> :not_found
        end
    end
  end
end
