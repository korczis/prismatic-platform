defmodule PrismaticCompliance.Controls.IncidentReporting do
  @moduledoc """
  Incident Reporting System Control Evaluator.

  Evaluates whether incidents are properly logged, classified, and reported
  according to NIS2 requirements. This control checks for:

  - Incident detection capabilities
  - Incident classification system
  - Incident logging and documentation
  - Reporting workflows and timelines
  - Notification mechanisms

  ## NIS2 Reference

  Article 23 - Notification obligations for significant incidents:
  - Early warning within 24 hours
  - Incident notification within 72 hours
  - Final report within one month

  ## Evidence Requirements

  - Incident logs with timestamps
  - Classification data (severity, type)
  - Response documentation
  - Notification records

  ## Usage

      {:ok, result} = IncidentReporting.evaluate(evidence, opts)

  """

  alias PrismaticCompliance.Schema.Control

  @behaviour PrismaticCompliance.Controls.ControlBehaviour

  @control_id "NIS2-IR-SYSTEM-001"
  @control_name "Incident Reporting System"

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
      Validates that an incident reporting system is in place with:
      - Incident detection and logging capabilities
      - Classification system (severity and type)
      - Documentation of incidents
      - Reporting workflows with timeline compliance
      """,
      evidence_types: [:analysis, :osint_data, :documentation],
      evidence_matchers: [
        %{field: "data.incidents", exists: true},
        %{field: "data.incident_classification", exists: true},
        %{field: "data.incident_response", exists: true}
      ],
      weight: 1.0,
      automation_level: :fully_automated
    )
  end

  @impl true
  @spec evaluate(term(), list()) :: term()
  @doc """
  Executes evaluate.

iex> PrismaticCompliance.Controls.IncidentReporting.evaluate("id_1", arg_1)
    result

iex> PrismaticCompliance.Controls.IncidentReporting.evaluate("id_2", arg_2)
    result

iex> PrismaticCompliance.Controls.IncidentReporting.evaluate("id_3", arg_3)
    result
  """
  def evaluate(evidence, opts \\ []) when is_list(evidence) do
    # Extract incident-related evidence
    incident_evidence = extract_incident_evidence(evidence)

    # Evaluate different aspects
    detection_score = evaluate_detection(incident_evidence)
    classification_score = evaluate_classification(incident_evidence)
    documentation_score = evaluate_documentation(incident_evidence)
    reporting_score = evaluate_reporting(incident_evidence)

    # Calculate overall score (weighted average)
    weights = %{detection: 0.25, classification: 0.25, documentation: 0.25, reporting: 0.25}

    overall_score =
      (detection_score * weights.detection +
         classification_score * weights.classification +
         documentation_score * weights.documentation +
         reporting_score * weights.reporting)
      |> Float.round(3)

    # Determine status
    status = determine_compliance_status(overall_score, opts)

    # Identify gaps
    gaps = identify_gaps(detection_score, classification_score, documentation_score, reporting_score)

    # Generate recommendations
    recommendations = generate_recommendations(gaps)

    # Calculate confidence based on evidence quality
    confidence = calculate_confidence(incident_evidence, evidence)

    result = %{
      control_id: @control_id,
      control_name: @control_name,
      status: status,
      score: overall_score,
      confidence: confidence,
      evidence: incident_evidence,
      gaps: gaps,
      recommendations: recommendations,
      details: %{
        detection_score: Float.round(detection_score, 3),
        classification_score: Float.round(classification_score, 3),
        documentation_score: Float.round(documentation_score, 3),
        reporting_score: Float.round(reporting_score, 3),
        incidents_found: count_incidents(incident_evidence),
        classification_coverage: classification_coverage(incident_evidence)
      }
    }

    {:ok, result}
  end

  @impl true
  def required_evidence_types do
    [:analysis, :osint_data, :documentation]
  end

  # Private Functions

  defp extract_incident_evidence(evidence) do
    evidence
    |> Enum.filter(fn ev ->
      has_incident_data?(ev) or
        String.contains?(to_string(ev.agent_id || ""), "incident") or
        String.contains?(to_string(ev.agent_id || ""), "security")
    end)
  end

  defp has_incident_data?(evidence) do
    data = evidence.data || %{}

    Map.has_key?(data, :incidents) or
      Map.has_key?(data, :incident_classification) or
      Map.has_key?(data, :incident_response) or
      Map.has_key?(data, :security_events) or
      Map.has_key?(data, :breaches)
  end

  defp evaluate_detection(incident_evidence) do
    case incident_evidence do
      [] ->
        0.0

      [_ | _] ->
        # Check for detection capabilities
        has_detection =
          Enum.any?(incident_evidence, fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :incidents) or
              Map.has_key?(data, :security_events) or
              Map.has_key?(data, :breaches) or
              Map.has_key?(data, :alerts)
          end)

        if has_detection do
          # Score based on evidence confidence
          avg_confidence =
            incident_evidence
            |> Enum.map(& &1.confidence)
            |> then(&(Enum.sum(&1) / max(length(&1), 1)))

          min(avg_confidence * 1.1, 1.0)
        else
          0.3
        end
    end
  end

  defp evaluate_classification(incident_evidence) do
    case incident_evidence do
      [] ->
        0.0

      [_ | _] ->
        # Look for classification data
        classification_data =
          incident_evidence
          |> Enum.flat_map(fn ev ->
            data = ev.data || %{}

            cond do
              Map.has_key?(data, :incident_classification) ->
                [data.incident_classification]

              Map.has_key?(data, :incidents) and is_list(data.incidents) ->
                Enum.map(data.incidents, &Map.get(&1, :classification, %{}))

              Map.has_key?(data, :severity) ->
                [%{severity: data.severity}]

              true ->
                []
            end
          end)
          |> Enum.reject(&is_nil/1)

        case classification_data do
          [] ->
            0.2

          [_ | _] ->
            # Check for severity and type classification
            has_severity = Enum.any?(classification_data, &Map.has_key?(&1, :severity))
            has_type = Enum.any?(classification_data, &Map.has_key?(&1, :type))

            score = 0.0
            score = if has_severity, do: score + 0.5, else: score
            score = if has_type, do: score + 0.5, else: score

            score
        end
    end
  end

  defp evaluate_documentation(incident_evidence) do
    case incident_evidence do
      [] ->
        0.0

      [_ | _] ->
        # Check for documentation of incidents
        documentation_indicators =
          incident_evidence
          |> Enum.count(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :description) or
              Map.has_key?(data, :timeline) or
              Map.has_key?(data, :incident_response) or
              Map.has_key?(data, :root_cause) or
              ev.evidence_type == :documentation
          end)

        # Score based on documentation coverage
        min(documentation_indicators / max(length(incident_evidence), 1), 1.0)
    end
  end

  defp evaluate_reporting(incident_evidence) do
    case incident_evidence do
      [] ->
        0.0

      [_ | _] ->
        # Check for reporting compliance
        reporting_indicators =
          incident_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :reported_at) or
              Map.has_key?(data, :notification_sent) or
              Map.has_key?(data, :report_status) or
              Map.has_key?(data, :early_warning)
          end)

        case reporting_indicators do
          [] ->
            # No explicit reporting data, but incidents exist - partial compliance
            0.4

          [_ | _] ->
            # Check NIS2 timeline compliance
            timeline_compliant =
              Enum.any?(reporting_indicators, fn ev ->
                data = ev.data || %{}
                # Check if early warning within 24h exists
                Map.has_key?(data, :early_warning) or Map.get(data, :timeline_compliant, false)
              end)

            if timeline_compliant, do: 1.0, else: 0.6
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

  defp identify_gaps(detection, classification, documentation, reporting) do
    gaps = []

    gaps = if detection < 0.5, do: ["Incident detection capabilities not evidenced" | gaps], else: gaps

    gaps =
      if classification < 0.5,
        do: ["Incident classification system incomplete or missing" | gaps],
        else: gaps

    gaps =
      if documentation < 0.5,
        do: ["Incident documentation practices insufficient" | gaps],
        else: gaps

    gaps =
      if reporting < 0.5,
        do: ["Incident reporting workflows not compliant with NIS2 timelines" | gaps],
        else: gaps

    Enum.reverse(gaps)
  end

  defp generate_recommendations(gaps) do
    recommendations = []

    recommendations =
      if "Incident detection capabilities not evidenced" in gaps do
        ["Implement automated incident detection and alerting system" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Incident classification system incomplete or missing" in gaps do
        [
          "Establish incident classification taxonomy with severity levels (critical/high/medium/low) and incident types"
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if "Incident documentation practices insufficient" in gaps do
        ["Create incident documentation templates including timeline, impact assessment, and root cause analysis" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Incident reporting workflows not compliant with NIS2 timelines" in gaps do
        [
          "Establish NIS2-compliant reporting workflow: early warning within 24h, notification within 72h, final report within 1 month"
          | recommendations
        ]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp calculate_confidence(incident_evidence, _all_evidence) do
    case incident_evidence do
      [] ->
        0.0

      [_ | _] ->
        # Base confidence on evidence quality and coverage
        avg_confidence =
          incident_evidence
          |> Enum.map(& &1.confidence)
          |> then(&(Enum.sum(&1) / max(length(&1), 1)))

        # Reduce confidence if limited evidence available
        coverage_factor = min(length(incident_evidence) / 3, 1.0)

        Float.round(avg_confidence * coverage_factor, 3)
    end
  end

  defp count_incidents(incident_evidence) do
    incident_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}

      cond do
        is_list(Map.get(data, :incidents)) -> data.incidents
        is_list(Map.get(data, :breaches)) -> data.breaches
        is_list(Map.get(data, :security_events)) -> data.security_events
        true -> []
      end
    end)
    |> length()
  end

  defp classification_coverage(incident_evidence) do
    total = count_incidents(incident_evidence)

    if total == 0 do
      0.0
    else
      classified =
        incident_evidence
        |> Enum.flat_map(fn ev ->
          data = ev.data || %{}

          cond do
            is_list(Map.get(data, :incidents)) ->
              Enum.filter(data.incidents, &(Map.has_key?(&1, :severity) or Map.has_key?(&1, :classification)))

            true ->
              []
          end
        end)
        |> length()

      Float.round(classified / total, 2)
    end
  end
end
