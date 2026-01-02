defmodule PrismaticCompliance.Controls.ContinuousMonitoring do
  @moduledoc """
  Continuous Monitoring Control Evaluator.

  Validates that continuous monitoring of critical services and infrastructure
  is in place according to NIS2/ZKB requirements. This control checks for:

  - Monitoring coverage of critical assets
  - Real-time alerting capabilities
  - Monitoring frequency and intervals
  - Security event correlation
  - Anomaly detection systems

  ## NIS2 Reference

  Article 21(2)(g) - Security effectiveness assessment:
  - Continuous monitoring of security measures effectiveness
  - Regular security assessments
  - Monitoring of network and information systems

  ## Evidence Requirements

  - Monitoring system configurations
  - Alert configurations and thresholds
  - Coverage of critical assets
  - Event correlation data

  ## Usage

      {:ok, result} = ContinuousMonitoring.evaluate(evidence, opts)

  """

  alias PrismaticCompliance.Schema.Control

  @behaviour PrismaticCompliance.Controls.ControlBehaviour

  @control_id "NIS2-MON-001"
  @control_name "Continuous Monitoring"

  @impl true
  def control_id, do: @control_id

  @impl true
  def control_name, do: @control_name

  @impl true
  def control_definition do
    Control.new(
      id: @control_id,
      name: @control_name,
      description: """
      Validates continuous monitoring capabilities including:
      - Coverage of critical services and assets
      - Real-time alerting and notification
      - Security event monitoring and correlation
      - Anomaly detection and response
      """,
      evidence_types: [:analysis, :osint_data, :documentation],
      evidence_matchers: [
        %{field: "data.monitoring", exists: true},
        %{field: "data.alerts", exists: true},
        %{field: "data.security_metrics", exists: true}
      ],
      weight: 1.0,
      automation_level: :fully_automated
    )
  end

  @impl true
  @spec evaluate(term(), list()) :: term()
  @doc """
  Executes evaluate.

iex> PrismaticCompliance.Controls.ContinuousMonitoring.evaluate("id_1", arg_1)
    result

iex> PrismaticCompliance.Controls.ContinuousMonitoring.evaluate("id_2", arg_2)
    result

iex> PrismaticCompliance.Controls.ContinuousMonitoring.evaluate("id_3", arg_3)
    result
  """
  def evaluate(evidence, opts \\ []) when is_list(evidence) do
    # Extract monitoring-related evidence
    monitoring_evidence = extract_monitoring_evidence(evidence)

    # Evaluate different aspects
    coverage_score = evaluate_coverage(monitoring_evidence)
    alerting_score = evaluate_alerting(monitoring_evidence)
    frequency_score = evaluate_frequency(monitoring_evidence)
    correlation_score = evaluate_correlation(monitoring_evidence)

    # Calculate overall score (weighted average)
    weights = %{coverage: 0.3, alerting: 0.3, frequency: 0.2, correlation: 0.2}

    overall_score =
      (coverage_score * weights.coverage +
         alerting_score * weights.alerting +
         frequency_score * weights.frequency +
         correlation_score * weights.correlation)
      |> Float.round(3)

    # Determine status
    status = determine_compliance_status(overall_score, opts)

    # Identify gaps
    gaps = identify_gaps(coverage_score, alerting_score, frequency_score, correlation_score)

    # Generate recommendations
    recommendations = generate_recommendations(gaps)

    # Calculate confidence
    confidence = calculate_confidence(monitoring_evidence, evidence)

    result = %{
      control_id: @control_id,
      control_name: @control_name,
      status: status,
      score: overall_score,
      confidence: confidence,
      evidence: monitoring_evidence,
      gaps: gaps,
      recommendations: recommendations,
      details: %{
        coverage_score: Float.round(coverage_score, 3),
        alerting_score: Float.round(alerting_score, 3),
        frequency_score: Float.round(frequency_score, 3),
        correlation_score: Float.round(correlation_score, 3),
        monitored_services: count_monitored_services(monitoring_evidence),
        alert_rules_count: count_alert_rules(monitoring_evidence)
      }
    }

    {:ok, result}
  end

  @impl true
  def required_evidence_types do
    [:analysis, :osint_data, :documentation]
  end

  # Private Functions

  defp extract_monitoring_evidence(evidence) do
    evidence
    |> Enum.filter(fn ev ->
      has_monitoring_data?(ev) or
        String.contains?(to_string(ev.agent_id || ""), "monitor") or
        String.contains?(to_string(ev.agent_id || ""), "security")
    end)
  end

  defp has_monitoring_data?(evidence) do
    data = evidence.data || %{}

    Map.has_key?(data, :monitoring) or
      Map.has_key?(data, :alerts) or
      Map.has_key?(data, :security_metrics) or
      Map.has_key?(data, :uptime) or
      Map.has_key?(data, :service_health) or
      Map.has_key?(data, :anomalies)
  end

  defp evaluate_coverage(monitoring_evidence) do
    case monitoring_evidence do
      [] ->
        0.0

      [_ | _] ->
        # Check for monitoring coverage data
        coverage_data =
          monitoring_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :monitoring) or
              Map.has_key?(data, :monitored_services) or
              Map.has_key?(data, :coverage)
          end)

        case coverage_data do
          [] ->
            # Has some monitoring evidence but no explicit coverage data
            0.4

          [_ | _] ->
            # Calculate coverage based on evidence
            avg_confidence =
              coverage_data
              |> Enum.map(& &1.confidence)
              |> then(&(Enum.sum(&1) / max(length(&1), 1)))

            # Check for critical service coverage
            has_critical_coverage =
              Enum.any?(coverage_data, fn ev ->
                data = ev.data || %{}
                Map.get(data, :critical_services_monitored, false) or
                  Map.has_key?(data, :critical_assets)
              end)

            base_score = if has_critical_coverage, do: 0.8, else: 0.5
            min(base_score + avg_confidence * 0.2, 1.0)
        end
    end
  end

  defp evaluate_alerting(monitoring_evidence) do
    case monitoring_evidence do
      [] ->
        0.0

      [_ | _] ->
        alerting_data =
          monitoring_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :alerts) or
              Map.has_key?(data, :alert_rules) or
              Map.has_key?(data, :notification_config)
          end)

        case alerting_data do
          [] ->
            0.2

          [_ | _] ->
            # Check for real-time alerting
            has_realtime =
              Enum.any?(alerting_data, fn ev ->
                data = ev.data || %{}
                Map.get(data, :realtime_alerting, false) or
                  Map.has_key?(data, :alert_channels)
              end)

            # Check for threshold-based alerts
            has_thresholds =
              Enum.any?(alerting_data, fn ev ->
                data = ev.data || %{}
                Map.has_key?(data, :thresholds) or Map.has_key?(data, :alert_rules)
              end)

            score = 0.3
            score = if has_realtime, do: score + 0.4, else: score
            score = if has_thresholds, do: score + 0.3, else: score

            score
        end
    end
  end

  defp evaluate_frequency(monitoring_evidence) do
    case monitoring_evidence do
      [] ->
        0.0

      [_ | _] ->
        # Check for monitoring frequency data
        frequency_indicators =
          monitoring_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :monitoring_interval) or
              Map.has_key?(data, :frequency) or
              Map.has_key?(data, :continuous) or
              Map.get(data, :monitoring_type) == :continuous
          end)

        case frequency_indicators do
          [] ->
            # Has monitoring but no frequency data - assume periodic
            0.5

          [_ | _] ->
            # Check for continuous monitoring
            is_continuous =
              Enum.any?(frequency_indicators, fn ev ->
                data = ev.data || %{}
                Map.get(data, :continuous, false) or
                  Map.get(data, :monitoring_type) == :continuous or
                  Map.get(data, :monitoring_interval, 999_999) <= 60
              end)

            if is_continuous, do: 1.0, else: 0.6
        end
    end
  end

  defp evaluate_correlation(monitoring_evidence) do
    case monitoring_evidence do
      [] ->
        0.0

      [_ | _] ->
        correlation_data =
          monitoring_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :event_correlation) or
              Map.has_key?(data, :siem) or
              Map.has_key?(data, :anomaly_detection) or
              Map.has_key?(data, :threat_detection)
          end)

        case correlation_data do
          [] ->
            0.2

          [_ | _] ->
            # Check for specific correlation capabilities
            has_siem =
              Enum.any?(correlation_data, fn ev ->
                Map.has_key?(ev.data || %{}, :siem)
              end)

            has_anomaly_detection =
              Enum.any?(correlation_data, fn ev ->
                Map.has_key?(ev.data || %{}, :anomaly_detection)
              end)

            score = 0.3
            score = if has_siem, do: score + 0.4, else: score
            score = if has_anomaly_detection, do: score + 0.3, else: score

            score
        end
    end
  end

  defp determine_compliance_status(score, opts) do
    partial_threshold = Keyword.get(opts, :partial_threshold, 0.3)
    compliant_threshold = Keyword.get(opts, :compliant_threshold, 0.9)

    cond do
      score >= compliant_threshold -> :compliant
      score >= partial_threshold -> :partial
      score > 0 -> :non_compliant
      true -> :not_assessed
    end
  end

  defp identify_gaps(coverage, alerting, frequency, correlation) do
    gaps = []

    gaps =
      if coverage < 0.5,
        do: ["Monitoring coverage of critical services insufficient" | gaps],
        else: gaps

    gaps =
      if alerting < 0.5,
        do: ["Real-time alerting capabilities not evidenced" | gaps],
        else: gaps

    gaps =
      if frequency < 0.5,
        do: ["Monitoring frequency does not meet continuous monitoring requirements" | gaps],
        else: gaps

    gaps =
      if correlation < 0.5,
        do: ["Security event correlation and analysis capabilities missing" | gaps],
        else: gaps

    Enum.reverse(gaps)
  end

  defp generate_recommendations(gaps) do
    recommendations = []

    recommendations =
      if "Monitoring coverage of critical services insufficient" in gaps do
        ["Implement comprehensive monitoring for all critical services and infrastructure components" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Real-time alerting capabilities not evidenced" in gaps do
        ["Deploy real-time alerting system with configurable thresholds and multiple notification channels" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Monitoring frequency does not meet continuous monitoring requirements" in gaps do
        ["Increase monitoring frequency to continuous (sub-minute intervals) for critical services" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Security event correlation and analysis capabilities missing" in gaps do
        ["Implement SIEM or equivalent for security event correlation and anomaly detection" | recommendations]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp calculate_confidence(monitoring_evidence, _all_evidence) do
    case monitoring_evidence do
      [] ->
        0.0

      [_ | _] ->
        avg_confidence =
          monitoring_evidence
          |> Enum.map(& &1.confidence)
          |> then(&(Enum.sum(&1) / max(length(&1), 1)))

        coverage_factor = min(length(monitoring_evidence) / 3, 1.0)

        Float.round(avg_confidence * coverage_factor, 3)
    end
  end

  defp count_monitored_services(monitoring_evidence) do
    monitoring_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}

      cond do
        is_list(Map.get(data, :monitored_services)) -> data.monitored_services
        is_map(Map.get(data, :monitoring)) -> [data.monitoring]
        true -> []
      end
    end)
    |> length()
  end

  defp count_alert_rules(monitoring_evidence) do
    monitoring_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}

      cond do
        is_list(Map.get(data, :alert_rules)) -> data.alert_rules
        is_list(Map.get(data, :alerts)) -> data.alerts
        true -> []
      end
    end)
    |> length()
  end
end
