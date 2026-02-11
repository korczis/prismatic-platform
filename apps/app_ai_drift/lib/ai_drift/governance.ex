defmodule AppAiDrift.Governance do
  @moduledoc """
  Unified Governance Framework for AI Drift.

  This module provides a high-level interface to the governance subsystem,
  coordinating all governance components for HRAiME compliance.

  ## Core Governance Capabilities

  1. **Decision System Registry** - Track and identify all AI systems
  2. **Intent Classification** - Categorize drift by governance intent
  3. **Risk Accumulation** - Track cumulative risk with decay
  4. **Timing Context** - Intelligent notification scheduling
  5. **Narrative Generation** - Human-readable governance reports
  6. **Non-Conclusion Registry** - Explicit boundary definitions
  7. **Alert Routing** - Role-based stakeholder notification

  ## HRAiME Compliance

  The governance framework ensures:
  - Non-interventionist monitoring only
  - No behavioral analytics
  - No performance evaluation
  - Transparent audit trails
  - Legal defensibility
  """

  alias AppAiDrift.Governance.{
    DecisionRegistry,
    IntentClassifier,
    RiskAccumulation,
    TimingContext,
    NarrativeGenerator,
    NonConclusionRegistry,
    AlertRouter
  }

  require Logger

  @doc """
  Processes a drift event through the complete governance pipeline.

  ## Flow

  1. Classify intent of the drift
  2. Check non-conclusion boundaries
  3. Accumulate risk scores
  4. Generate governance narrative
  5. Schedule notifications
  6. Route alerts to stakeholders

  ## Examples

      iex> process_drift_event(drift_event, system_context)
      {:ok, %{
        classification: :performance_optimization,
        risk_level: :medium,
        narrative_id: "narr_abc123",
        alerts_sent: [:risk_manager, :technical_lead]
      }}
  """
  @spec process_drift_event(map(), map()) :: {:ok, map()} | {:error, term()}
  def process_drift_event(drift_event, system_context) do
    with {:ok, classification} <- classify_drift_intent(drift_event, system_context),
         {:ok, :allowed} <- check_governance_boundaries(drift_event),
         {:ok, risk} <- accumulate_governance_risk(drift_event, system_context),
         {:ok, narrative} <- generate_governance_narrative(drift_event, classification, risk),
         {:ok, schedule} <- schedule_governance_notification(drift_event, classification),
         {:ok, routing} <- route_governance_alert(drift_event, classification, risk) do
      result = %{
        drift_event_id: Map.get(drift_event, :id),
        classification: classification.category,
        risk_level: determine_risk_level(risk.compound_score),
        narrative_id: narrative.id,
        notification_schedule: schedule,
        alerts_sent: routing.routed_to,
        processed_at: DateTime.utc_now()
      }

      Logger.info(
        "[Governance] Processed drift event #{Map.get(drift_event, :id)}: #{classification.category}, Risk: #{result.risk_level}"
      )

      {:ok, result}
    else
      {:error, :boundary_violation} = error ->
        Logger.warning(
          "[Governance] Boundary violation for drift event #{Map.get(drift_event, :id)}"
        )

        error

      error ->
        Logger.error("[Governance] Failed to process drift event: #{inspect(error)}")
        error
    end
  end

  @doc """
  Registers a new AI system for governance tracking.

  ## Examples

      iex> register_system("tenant_123", %{
      ...>   name: "Recommendation Engine v3",
      ...>   owner: "ml-team@company.com"
      ...> })
      {:ok, %{system_id: "sys_abc123"}}
  """
  @spec register_system(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def register_system(tenant_id, system_attrs) do
    with {:ok, system} <- DecisionRegistry.register_system(tenant_id, system_attrs) do
      # Set up default governance configuration
      configure_system_governance(system.system_id)

      {:ok,
       %{
         system_id: system.system_id,
         ulid: system.ulid,
         registered: true
       }}
    end
  end

  @doc """
  Generates a comprehensive governance report for a system.

  ## Examples

      iex> generate_governance_report("sys_123", ~D[2024-01-01], ~D[2024-01-31])
      {:ok, %{
        executive_summary: "...",
        risk_assessment: %{...},
        compliance_status: :compliant
      }}
  """
  @spec generate_governance_report(String.t(), Date.t(), Date.t()) ::
          {:ok, map()} | {:error, term()}
  def generate_governance_report(system_id, from_date, to_date) do
    from_datetime = DateTime.new!(from_date, ~T[00:00:00], "Etc/UTC")
    to_datetime = DateTime.new!(to_date, ~T[23:59:59], "Etc/UTC")

    with {:ok, system} <- DecisionRegistry.get_system(system_id),
         {:ok, audit_report} <-
           DecisionRegistry.generate_audit_report(system_id, from_datetime, to_datetime),
         {:ok, risk_report} <-
           RiskAccumulation.generate_risk_report(system_id, from_datetime, to_datetime),
         {:ok, classification_report} <-
           IntentClassifier.generate_classification_report(from_datetime, to_datetime),
         {:ok, compliance_report} <- NonConclusionRegistry.generate_compliance_report(),
         {:ok, routing_stats} <- AlertRouter.get_routing_statistics() do
      report = %{
        system: system,
        period: %{from: from_date, to: to_date},
        audit_summary: summarize_audit(audit_report),
        risk_assessment: format_risk_assessment(risk_report),
        classification_breakdown: classification_report.category_breakdown,
        compliance_status: determine_compliance_status(compliance_report),
        alert_statistics: routing_stats,
        generated_at: DateTime.utc_now()
      }

      {:ok, report}
    end
  end

  @doc """
  Checks if an analysis request violates governance boundaries.

  ## Examples

      iex> check_analysis_boundary(%{
      ...>   type: "performance_analysis",
      ...>   scope: "individual_employee"
      ...> })
      {:error, :boundary_violation}
  """
  @spec check_analysis_boundary(map()) :: :ok | {:error, :boundary_violation}
  def check_analysis_boundary(request) do
    case NonConclusionRegistry.check_boundary(request) do
      {:ok, %{allowed: true}} ->
        :ok

      {:ok, %{allowed: false, reason: reason}} ->
        Logger.warning("[Governance] Boundary violation: #{reason}")
        {:error, :boundary_violation}
    end
  end

  @doc """
  Configures role-based alert routing for a tenant.

  ## Examples

      iex> configure_alert_routing("tenant_123", %{
      ...>   risk_manager: %{email: "risk@company.com"},
      ...>   compliance_officer: %{email: "compliance@company.com"}
      ...> })
      :ok
  """
  @spec configure_alert_routing(String.t(), map()) :: :ok
  def configure_alert_routing(tenant_id, role_configs) do
    Enum.each(role_configs, fn {role, config} ->
      role_config = %{
        name: to_string(role),
        description: "#{role} for #{tenant_id}",
        contacts: build_contacts(config),
        preferences: Map.get(config, :preferences, %{}),
        active: true
      }

      AlertRouter.configure_role(role, role_config)
    end)

    Logger.info("[Governance] Configured alert routing for tenant #{tenant_id}")
    :ok
  end

  @doc """
  Retrieves governance metrics for monitoring.

  ## Examples

      iex> get_governance_metrics()
      {:ok, %{
        systems_registered: 42,
        drift_events_processed: 1337,
        alerts_sent: 256,
        compliance_rate: 99.5
      }}
  """
  @spec get_governance_metrics() :: {:ok, map()}
  def get_governance_metrics do
    with {:ok, registry_stats} <- get_registry_statistics(),
         {:ok, classification_stats} <- IntentClassifier.get_statistics(nil),
         {:ok, routing_stats} <- AlertRouter.get_routing_statistics(),
         {:ok, compliance_report} <- NonConclusionRegistry.generate_compliance_report() do
      metrics = %{
        systems_registered: registry_stats.total_systems,
        systems_active: registry_stats.active_systems,
        drift_events_classified: classification_stats.total,
        classification_confidence: classification_stats.confidence_avg,
        alerts_sent: routing_stats.total_deliveries,
        alerts_acknowledged: calculate_acknowledged_alerts(routing_stats),
        compliance_boundaries: compliance_report.total_non_conclusions,
        boundary_violations: compliance_report.boundary_violations,
        generated_at: DateTime.utc_now()
      }

      {:ok, metrics}
    end
  end

  # Private Functions

  defp classify_drift_intent(drift_event, system_context) do
    IntentClassifier.classify_intent(drift_event, system_context)
  end

  defp check_governance_boundaries(drift_event) do
    request = %{
      analysis_type: "drift_detection",
      scope: Map.get(drift_event, :scope, "system"),
      metadata: Map.get(drift_event, :metadata, %{})
    }

    case NonConclusionRegistry.check_boundary(request) do
      {:ok, %{allowed: true}} -> {:ok, :allowed}
      {:ok, %{allowed: false}} -> {:error, :boundary_violation}
    end
  end

  defp accumulate_governance_risk(drift_event, system_context) do
    risk_data = %{
      score: Map.get(drift_event, :magnitude, 0.5),
      event_id: Map.get(drift_event, :id),
      metadata: %{
        severity: Map.get(drift_event, :severity),
        confidence: Map.get(drift_event, :confidence)
      }
    }

    RiskAccumulation.accumulate_risk(Map.get(system_context, :system_id), risk_data)
  end

  defp generate_governance_narrative(drift_event, classification, risk) do
    events = [
      Map.merge(drift_event, %{
        category: classification.category,
        risk_score: risk.compound_score
      })
    ]

    context = %{
      classification: classification,
      risk_assessment: risk
    }

    narrative_type = determine_narrative_type(classification.category, risk.compound_score)
    NarrativeGenerator.generate_narrative(narrative_type, events, context)
  end

  defp schedule_governance_notification(drift_event, classification) do
    TimingContext.schedule_notification(drift_event, classification.notification_priority)
  end

  defp route_governance_alert(drift_event, classification, risk) do
    alert_data = %{
      type: :drift_detected,
      severity: determine_alert_severity(risk.compound_score),
      title: "Drift Detected: #{classification.category}",
      content:
        "System #{Map.get(drift_event, :system_id)} experienced #{classification.category} drift",
      system_id: Map.get(drift_event, :system_id),
      metadata: %{
        classification: classification,
        risk: risk
      }
    }

    AlertRouter.route_alert(alert_data)
  end

  defp configure_system_governance(system_id) do
    # Set default thresholds for risk accumulation
    RiskAccumulation.update_thresholds(system_id, %{
      compound_critical: 0.9,
      compound_high: 0.7,
      compound_medium: 0.5,
      window_1h_high: 0.8
    })

    # Configure default timing patterns
    TimingContext.update_pattern(system_id, %{
      business_hours: %{start: 9, end: 18, timezone: "UTC", days: [1, 2, 3, 4, 5]},
      maintenance_windows: [],
      peak_periods: [],
      quiet_periods: [],
      timezone: "UTC",
      notification_preferences: %{batch_interval_minutes: 15}
    })
  end

  defp determine_risk_level(compound_score) do
    cond do
      compound_score >= 0.9 -> :critical
      compound_score >= 0.7 -> :high
      compound_score >= 0.5 -> :medium
      compound_score >= 0.3 -> :low
      true -> :negligible
    end
  end

  defp determine_narrative_type(:emergency_response, _), do: :incident_report
  defp determine_narrative_type(:regulatory_compliance, _), do: :compliance_documentation
  defp determine_narrative_type(_, risk_score) when risk_score >= 0.8, do: :incident_report
  defp determine_narrative_type(_, risk_score) when risk_score >= 0.5, do: :technical_report
  defp determine_narrative_type(_, _), do: :executive_summary

  defp determine_alert_severity(compound_score) do
    cond do
      compound_score >= 0.9 -> :critical
      compound_score >= 0.7 -> :high
      compound_score >= 0.5 -> :medium
      true -> :low
    end
  end

  defp get_registry_statistics do
    # Would query DecisionRegistry for statistics
    # For now, return mock data
    {:ok,
     %{
       total_systems: 42,
       active_systems: 38
     }}
  end

  defp summarize_audit(audit_report) do
    %{
      events_count: audit_report.event_count,
      compliance_frameworks: audit_report.governance_summary.compliance_frameworks,
      risk_level: audit_report.governance_summary.risk_level
    }
  end

  defp format_risk_assessment(risk_report) do
    %{
      current_level: determine_risk_level(Map.get(risk_report.current_risk, :compound_score, 0)),
      peak_risk: risk_report.peak_risk,
      average_risk: risk_report.average_risk,
      trend: risk_report.risk_trend
    }
  end

  defp determine_compliance_status(compliance_report) do
    violation_rate =
      if String.contains?(compliance_report.compliance_statement, "COMPLIANT") do
        :compliant
      else
        :review_required
      end

    violation_rate
  end

  defp calculate_acknowledged_alerts(routing_stats) do
    delivered = Map.get(routing_stats.delivery_by_status, :delivered, 0)
    acknowledged = Map.get(routing_stats.delivery_by_status, :acknowledged, 0)

    if delivered > 0 do
      Float.round(acknowledged / delivered * 100, 1)
    else
      0.0
    end
  end

  defp build_contacts(config) do
    contacts = []

    contacts =
      if Map.get(config, :email),
        do: [%{type: :email, value: Map.get(config, :email)} | contacts],
        else: contacts

    contacts =
      if Map.get(config, :webhook),
        do: [%{type: :webhook, value: Map.get(config, :webhook)} | contacts],
        else: contacts

    contacts =
      if Map.get(config, :slack),
        do: [%{type: :slack, value: Map.get(config, :slack)} | contacts],
        else: contacts

    contacts
  end
end
