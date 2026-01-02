defmodule PrismaticCompliance.Controls.LogManagement do
  @moduledoc """
  Log Management Compliance Control Evaluator.

  Evaluates whether log retention and analysis practices meet NIS2/ZKB
  requirements. This control checks for:

  - Log retention policies and duration
  - Log integrity and tamper protection
  - Log analysis and review procedures
  - Audit trail completeness
  - Log storage security

  ## NIS2 Reference

  Article 21(2)(g) - Security effectiveness assessment:
  - Logging and monitoring capabilities
  - Audit trail maintenance
  - Security event recording

  ## Evidence Requirements

  - Log retention configurations
  - Audit log data
  - Log analysis reports
  - Storage security measures

  ## Usage

      {:ok, result} = LogManagement.evaluate(evidence, opts)

  """

  alias PrismaticCompliance.Schema.Control

  @behaviour PrismaticCompliance.Controls.ControlBehaviour

  @control_id "NIS2-LOG-001"
  @control_name "Log Management Compliance"

  # Minimum retention periods (in days)
  @min_retention_days 90
  @recommended_retention_days 365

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
      Validates log management practices including:
      - Retention policies meeting minimum requirements (90+ days)
      - Log integrity and tamper protection
      - Regular log analysis and review
      - Complete audit trail for security events
      - Secure log storage practices
      """,
      evidence_types: [:analysis, :documentation, :osint_data],
      evidence_matchers: [
        %{field: "data.logging", exists: true},
        %{field: "data.audit_trail", exists: true},
        %{field: "data.retention_policy", exists: true}
      ],
      weight: 1.0,
      automation_level: :semi_automated
    )
  end

  @impl true
  @spec evaluate(term(), list()) :: term()
  @doc """
  Executes evaluate.

iex> PrismaticCompliance.Controls.LogManagement.evaluate("id_1", arg_1)
    result

iex> PrismaticCompliance.Controls.LogManagement.evaluate("id_2", arg_2)
    result

iex> PrismaticCompliance.Controls.LogManagement.evaluate("id_3", arg_3)
    result
  """
  def evaluate(evidence, opts \\ []) when is_list(evidence) do
    # Extract log-related evidence
    log_evidence = extract_log_evidence(evidence)

    # Evaluate different aspects
    retention_score = evaluate_retention(log_evidence)
    integrity_score = evaluate_integrity(log_evidence)
    analysis_score = evaluate_analysis(log_evidence)
    audit_score = evaluate_audit_trail(log_evidence)
    storage_score = evaluate_storage(log_evidence)

    # Calculate overall score (weighted average)
    weights = %{
      retention: 0.25,
      integrity: 0.20,
      analysis: 0.20,
      audit: 0.20,
      storage: 0.15
    }

    overall_score =
      (retention_score * weights.retention +
         integrity_score * weights.integrity +
         analysis_score * weights.analysis +
         audit_score * weights.audit +
         storage_score * weights.storage)
      |> Float.round(3)

    # Determine status
    status = determine_compliance_status(overall_score, opts)

    # Identify gaps
    gaps =
      identify_gaps(
        retention_score,
        integrity_score,
        analysis_score,
        audit_score,
        storage_score
      )

    # Generate recommendations
    recommendations = generate_recommendations(gaps)

    # Calculate confidence
    confidence = calculate_confidence(log_evidence, evidence)

    result = %{
      control_id: @control_id,
      control_name: @control_name,
      status: status,
      score: overall_score,
      confidence: confidence,
      evidence: log_evidence,
      gaps: gaps,
      recommendations: recommendations,
      details: %{
        retention_score: Float.round(retention_score, 3),
        integrity_score: Float.round(integrity_score, 3),
        analysis_score: Float.round(analysis_score, 3),
        audit_trail_score: Float.round(audit_score, 3),
        storage_score: Float.round(storage_score, 3),
        retention_days: get_retention_days(log_evidence),
        log_sources_count: count_log_sources(log_evidence),
        has_siem: has_siem?(log_evidence)
      }
    }

    {:ok, result}
  end

  @impl true
  def required_evidence_types do
    [:analysis, :documentation, :osint_data]
  end

  # Private Functions

  defp extract_log_evidence(evidence) do
    evidence
    |> Enum.filter(fn ev ->
      has_log_data?(ev) or
        String.contains?(to_string(ev.agent_id || ""), "log") or
        String.contains?(to_string(ev.agent_id || ""), "audit") or
        String.contains?(to_string(ev.agent_id || ""), "siem")
    end)
  end

  defp has_log_data?(evidence) do
    data = evidence.data || %{}

    Map.has_key?(data, :logging) or
      Map.has_key?(data, :audit_trail) or
      Map.has_key?(data, :retention_policy) or
      Map.has_key?(data, :log_retention) or
      Map.has_key?(data, :siem) or
      Map.has_key?(data, :security_logs)
  end

  defp evaluate_retention(log_evidence) do
    case log_evidence do
      [] ->
        0.0

      [_ | _] ->
        retention_data =
          log_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :retention_policy) or
              Map.has_key?(data, :log_retention) or
              Map.has_key?(data, :retention_days)
          end)

        case retention_data do
          [] ->
            # Has log evidence but no retention data
            0.3

          [_ | _] ->
            # Check retention duration
            retention_days = get_retention_days(retention_data)

            cond do
              retention_days >= @recommended_retention_days -> 1.0
              retention_days >= @min_retention_days -> 0.8
              retention_days >= 30 -> 0.5
              retention_days > 0 -> 0.3
              true -> 0.2
            end
        end
    end
  end

  defp evaluate_integrity(log_evidence) do
    case log_evidence do
      [] ->
        0.0

      [_ | _] ->
        integrity_data =
          log_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :log_integrity) or
              Map.has_key?(data, :tamper_protection) or
              Map.has_key?(data, :immutable_logs) or
              Map.has_key?(data, :log_signing)
          end)

        case integrity_data do
          [] ->
            0.3

          [_ | _] ->
            # Check for specific integrity measures
            has_tamper_protection =
              Enum.any?(integrity_data, fn ev ->
                data = ev.data || %{}
                Map.get(data, :tamper_protection, false) or Map.get(data, :immutable_logs, false)
              end)

            has_signing =
              Enum.any?(integrity_data, fn ev ->
                Map.has_key?(ev.data || %{}, :log_signing)
              end)

            score = 0.3
            score = if has_tamper_protection, do: score + 0.4, else: score
            score = if has_signing, do: score + 0.3, else: score

            score
        end
    end
  end

  defp evaluate_analysis(log_evidence) do
    case log_evidence do
      [] ->
        0.0

      [_ | _] ->
        analysis_data =
          log_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :log_analysis) or
              Map.has_key?(data, :siem) or
              Map.has_key?(data, :analysis_frequency) or
              Map.has_key?(data, :automated_analysis)
          end)

        case analysis_data do
          [] ->
            0.2

          [_ | _] ->
            # Check for analysis capabilities
            has_siem =
              Enum.any?(analysis_data, fn ev ->
                Map.has_key?(ev.data || %{}, :siem)
              end)

            has_automated =
              Enum.any?(analysis_data, fn ev ->
                Map.get(ev.data || %{}, :automated_analysis, false)
              end)

            has_regular_review =
              Enum.any?(analysis_data, fn ev ->
                Map.has_key?(ev.data || %{}, :analysis_frequency)
              end)

            score = 0.2
            score = if has_siem, do: score + 0.4, else: score
            score = if has_automated, do: score + 0.2, else: score
            score = if has_regular_review, do: score + 0.2, else: score

            score
        end
    end
  end

  defp evaluate_audit_trail(log_evidence) do
    case log_evidence do
      [] ->
        0.0

      [_ | _] ->
        audit_data =
          log_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :audit_trail) or
              Map.has_key?(data, :audit_events) or
              Map.has_key?(data, :security_events)
          end)

        case audit_data do
          [] ->
            0.3

          [_ | _] ->
            # Check audit trail completeness
            has_security_events =
              Enum.any?(audit_data, fn ev ->
                Map.has_key?(ev.data || %{}, :security_events)
              end)

            has_user_activity =
              Enum.any?(audit_data, fn ev ->
                data = ev.data || %{}
                Map.has_key?(data, :user_activity) or Map.has_key?(data, :access_logs)
              end)

            has_system_events =
              Enum.any?(audit_data, fn ev ->
                data = ev.data || %{}
                Map.has_key?(data, :system_events) or Map.has_key?(data, :system_logs)
              end)

            score = 0.2
            score = if has_security_events, do: score + 0.3, else: score
            score = if has_user_activity, do: score + 0.25, else: score
            score = if has_system_events, do: score + 0.25, else: score

            score
        end
    end
  end

  defp evaluate_storage(log_evidence) do
    case log_evidence do
      [] ->
        0.0

      [_ | _] ->
        storage_data =
          log_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :log_storage) or
              Map.has_key?(data, :storage_security) or
              Map.has_key?(data, :backup) or
              Map.has_key?(data, :encryption)
          end)

        case storage_data do
          [] ->
            0.4

          [_ | _] ->
            # Check storage security
            has_encryption =
              Enum.any?(storage_data, fn ev ->
                data = ev.data || %{}
                Map.get(data, :encryption, false) or Map.get(data, :encrypted_storage, false)
              end)

            has_backup =
              Enum.any?(storage_data, fn ev ->
                Map.has_key?(ev.data || %{}, :backup)
              end)

            has_access_control =
              Enum.any?(storage_data, fn ev ->
                data = ev.data || %{}
                Map.has_key?(data, :access_control) or Map.has_key?(data, :storage_security)
              end)

            score = 0.3
            score = if has_encryption, do: score + 0.3, else: score
            score = if has_backup, do: score + 0.2, else: score
            score = if has_access_control, do: score + 0.2, else: score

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

  defp identify_gaps(retention, integrity, analysis, audit, storage) do
    gaps = []

    gaps =
      if retention < 0.5,
        do: ["Log retention does not meet minimum requirements (90 days)" | gaps],
        else: gaps

    gaps =
      if integrity < 0.5,
        do: ["Log integrity and tamper protection not evidenced" | gaps],
        else: gaps

    gaps =
      if analysis < 0.5,
        do: ["Log analysis and review procedures not established" | gaps],
        else: gaps

    gaps =
      if audit < 0.5,
        do: ["Audit trail incomplete for security events" | gaps],
        else: gaps

    gaps =
      if storage < 0.5,
        do: ["Log storage security measures insufficient" | gaps],
        else: gaps

    Enum.reverse(gaps)
  end

  defp generate_recommendations(gaps) do
    recommendations = []

    recommendations =
      if "Log retention does not meet minimum requirements (90 days)" in gaps do
        ["Implement log retention policy with minimum 90-day retention, recommend 365 days for security logs" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Log integrity and tamper protection not evidenced" in gaps do
        ["Implement log integrity measures including write-once storage, log signing, or blockchain-based verification" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Log analysis and review procedures not established" in gaps do
        ["Deploy SIEM or log management platform with automated analysis and regular review procedures" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Audit trail incomplete for security events" in gaps do
        ["Ensure comprehensive audit logging for security events, user activity, and system changes" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Log storage security measures insufficient" in gaps do
        ["Implement encrypted log storage with access controls and regular backups" | recommendations]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp calculate_confidence(log_evidence, _all_evidence) do
    case log_evidence do
      [] ->
        0.0

      [_ | _] ->
        avg_confidence =
          log_evidence
          |> Enum.map(& &1.confidence)
          |> then(&(Enum.sum(&1) / max(length(&1), 1)))

        coverage_factor = min(length(log_evidence) / 3, 1.0)

        Float.round(avg_confidence * coverage_factor, 3)
    end
  end

  defp get_retention_days(log_evidence) do
    log_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}

      cond do
        is_integer(Map.get(data, :retention_days)) -> [data.retention_days]
        is_map(Map.get(data, :retention_policy)) -> [Map.get(data.retention_policy, :days, 0)]
        is_integer(Map.get(data, :log_retention)) -> [data.log_retention]
        true -> []
      end
    end)
    |> Enum.max(fn -> 0 end)
  end

  defp count_log_sources(log_evidence) do
    log_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}

      cond do
        is_list(Map.get(data, :log_sources)) -> data.log_sources
        is_list(Map.get(data, :sources)) -> data.sources
        true -> []
      end
    end)
    |> length()
  end

  defp has_siem?(log_evidence) do
    Enum.any?(log_evidence, fn ev ->
      Map.has_key?(ev.data || %{}, :siem)
    end)
  end
end
