defmodule PrismaticCompliance.Controls.NetworkSecurity do
  @moduledoc """
  Network Security Controls Evaluator.

  Validates network security measures according to NIS2/ZKB requirements.
  This control checks for:

  - Network segmentation and isolation
  - Firewall and perimeter security
  - Intrusion detection/prevention
  - Secure communications (TLS/encryption)
  - Access control and authentication

  ## NIS2 Reference

  Article 21(2)(e) - Network and information systems security:
  - Security in network acquisition, development, maintenance
  - Vulnerability handling and disclosure

  ## Evidence Requirements

  - Network architecture data
  - Security controls configuration
  - Vulnerability scan results
  - SSL/TLS certificate status

  ## Usage

      {:ok, result} = NetworkSecurity.evaluate(evidence, opts)

  """

  alias PrismaticCompliance.Schema.Control

  @behaviour PrismaticCompliance.Controls.ControlBehaviour

  @control_id "NIS2-NS-CONTROLS-001"
  @control_name "Network Security Controls"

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
      Validates network security measures including:
      - Network segmentation and isolation controls
      - Firewall and perimeter security
      - Intrusion detection and prevention systems
      - Secure communications with proper encryption
      - Network access control and authentication
      """,
      evidence_types: [:osint_data, :analysis, :verification],
      evidence_matchers: [
        %{field: "data.technical_security", exists: true},
        %{field: "data.encryption", exists: true},
        %{field: "data.certificates", exists: true}
      ],
      weight: 1.0,
      automation_level: :fully_automated
    )
  end

  @impl true
  @spec evaluate(term(), list()) :: term()
  @doc """
  Executes evaluate.

iex> PrismaticCompliance.Controls.NetworkSecurity.evaluate("id_1", arg_1)
    result

iex> PrismaticCompliance.Controls.NetworkSecurity.evaluate("id_2", arg_2)
    result

iex> PrismaticCompliance.Controls.NetworkSecurity.evaluate("id_3", arg_3)
    result
  """
  def evaluate(evidence, opts \\ []) when is_list(evidence) do
    # Extract network security evidence
    network_evidence = extract_network_evidence(evidence)

    # Evaluate different aspects
    segmentation_score = evaluate_segmentation(network_evidence)
    perimeter_score = evaluate_perimeter(network_evidence)
    ids_score = evaluate_intrusion_detection(network_evidence)
    encryption_score = evaluate_encryption(network_evidence)
    access_control_score = evaluate_access_control(network_evidence)

    # Calculate overall score (weighted average)
    weights = %{
      segmentation: 0.20,
      perimeter: 0.25,
      ids: 0.20,
      encryption: 0.20,
      access: 0.15
    }

    overall_score =
      (segmentation_score * weights.segmentation +
         perimeter_score * weights.perimeter +
         ids_score * weights.ids +
         encryption_score * weights.encryption +
         access_control_score * weights.access)
      |> Float.round(3)

    # Determine status
    status = determine_compliance_status(overall_score, opts)

    # Identify gaps
    gaps =
      identify_gaps(
        segmentation_score,
        perimeter_score,
        ids_score,
        encryption_score,
        access_control_score
      )

    # Generate recommendations
    recommendations = generate_recommendations(gaps)

    # Calculate confidence
    confidence = calculate_confidence(network_evidence, evidence)

    result = %{
      control_id: @control_id,
      control_name: @control_name,
      status: status,
      score: overall_score,
      confidence: confidence,
      evidence: network_evidence,
      gaps: gaps,
      recommendations: recommendations,
      details: %{
        segmentation_score: Float.round(segmentation_score, 3),
        perimeter_score: Float.round(perimeter_score, 3),
        ids_score: Float.round(ids_score, 3),
        encryption_score: Float.round(encryption_score, 3),
        access_control_score: Float.round(access_control_score, 3),
        vulnerabilities_found: count_vulnerabilities(network_evidence),
        certificates_valid: count_valid_certificates(network_evidence),
        tls_score: calculate_tls_score(network_evidence)
      }
    }

    {:ok, result}
  end

  @impl true
  def required_evidence_types do
    [:osint_data, :analysis, :verification]
  end

  # Private Functions

  defp extract_network_evidence(evidence) do
    evidence
    |> Enum.filter(fn ev ->
      has_network_data?(ev) or
        String.contains?(to_string(ev.agent_id || ""), "security") or
        String.contains?(to_string(ev.agent_id || ""), "network") or
        String.contains?(to_string(ev.agent_id || ""), "vulnerability")
    end)
  end

  defp has_network_data?(evidence) do
    data = evidence.data || %{}

    Map.has_key?(data, :technical_security) or
      Map.has_key?(data, :encryption) or
      Map.has_key?(data, :certificates) or
      Map.has_key?(data, :vulnerabilities) or
      Map.has_key?(data, :firewall) or
      Map.has_key?(data, :network_security) or
      Map.has_key?(data, :tls_config) or
      Map.has_key?(data, :ssl_grade)
  end

  defp evaluate_segmentation(network_evidence) do
    case network_evidence do
      [] ->
        0.0

      [_ | _] ->
        segmentation_data =
          network_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :network_segmentation) or
              Map.has_key?(data, :vlans) or
              Map.has_key?(data, :zones) or
              Map.has_key?(data, :isolation)
          end)

        case segmentation_data do
          [] ->
            # No explicit segmentation data - check for implicit indicators
            has_zones =
              Enum.any?(network_evidence, fn ev ->
                data = ev.data || %{}

                (is_map(Map.get(data, :network_security)) and
                   Map.has_key?(data.network_security, :zones)) or
                  Map.has_key?(data, :dmz)
              end)

            if has_zones, do: 0.5, else: 0.2

          [_ | _] ->
            # Has segmentation data
            has_proper_segmentation =
              Enum.any?(segmentation_data, fn ev ->
                data = ev.data || %{}

                Map.get(data, :network_segmentation, false) or
                  length(Map.get(data, :vlans, [])) > 1 or
                  length(Map.get(data, :zones, [])) > 1
              end)

            if has_proper_segmentation, do: 1.0, else: 0.6
        end
    end
  end

  defp evaluate_perimeter(network_evidence) do
    case network_evidence do
      [] ->
        0.0

      [_ | _] ->
        perimeter_data =
          network_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :firewall) or
              Map.has_key?(data, :waf) or
              Map.has_key?(data, :perimeter_security) or
              Map.has_key?(data, :edge_security)
          end)

        case perimeter_data do
          [] ->
            # Check for implicit indicators from OSINT
            has_protection =
              Enum.any?(network_evidence, fn ev ->
                data = ev.data || %{}
                # If services are not directly exposed, implies some protection
                not Map.get(data, :exposed_services, false)
              end)

            if has_protection, do: 0.4, else: 0.2

          [_ | _] ->
            # Has perimeter data
            has_firewall =
              Enum.any?(perimeter_data, fn ev ->
                data = ev.data || %{}
                Map.get(data, :firewall, false) or Map.has_key?(data, :firewall_rules)
              end)

            has_waf =
              Enum.any?(perimeter_data, fn ev ->
                Map.get(ev.data || %{}, :waf, false)
              end)

            score = 0.3
            score = if has_firewall, do: score + 0.4, else: score
            score = if has_waf, do: score + 0.3, else: score

            score
        end
    end
  end

  defp evaluate_intrusion_detection(network_evidence) do
    case network_evidence do
      [] ->
        0.0

      [_ | _] ->
        ids_data =
          network_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :ids) or
              Map.has_key?(data, :ips) or
              Map.has_key?(data, :intrusion_detection) or
              Map.has_key?(data, :threat_detection)
          end)

        case ids_data do
          [] ->
            0.2

          [_ | _] ->
            has_ids =
              Enum.any?(ids_data, fn ev ->
                data = ev.data || %{}
                Map.get(data, :ids, false) or Map.get(data, :intrusion_detection, false)
              end)

            has_ips =
              Enum.any?(ids_data, fn ev ->
                data = ev.data || %{}
                Map.get(data, :ips, false) or Map.get(data, :intrusion_prevention, false)
              end)

            has_threat_detection =
              Enum.any?(ids_data, fn ev ->
                Map.get(ev.data || %{}, :threat_detection, false)
              end)

            score = 0.2
            score = if has_ids, do: score + 0.3, else: score
            score = if has_ips, do: score + 0.3, else: score
            score = if has_threat_detection, do: score + 0.2, else: score

            score
        end
    end
  end

  defp evaluate_encryption(network_evidence) do
    case network_evidence do
      [] ->
        0.0

      [_ | _] ->
        encryption_data =
          network_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :encryption) or
              Map.has_key?(data, :certificates) or
              Map.has_key?(data, :tls_config) or
              Map.has_key?(data, :ssl_grade)
          end)

        case encryption_data do
          [] ->
            0.2

          [_ | _] ->
            # Check for TLS/SSL configuration
            tls_score = calculate_tls_score(encryption_data)

            # Check for valid certificates
            cert_status = evaluate_certificates(encryption_data)

            # Combined score
            (tls_score * 0.6 + cert_status * 0.4)
            |> Float.round(3)
        end
    end
  end

  defp calculate_tls_score(evidence) do
    tls_grades =
      evidence
      |> Enum.flat_map(fn ev ->
        data = ev.data || %{}

        cond do
          Map.has_key?(data, :ssl_grade) -> [data.ssl_grade]
          Map.has_key?(data, :tls_grade) -> [data.tls_grade]
          is_map(Map.get(data, :tls_config)) -> [Map.get(data.tls_config, :grade)]
          true -> []
        end
      end)
      |> Enum.reject(&is_nil/1)

    case tls_grades do
      [] ->
        0.5

      [_ | _] ->
        # Convert grades to scores
        grade_scores =
          Enum.map(tls_grades, fn grade ->
            grade_str = to_string(grade) |> String.upcase()

            cond do
              grade_str in ["A+", "A"] -> 1.0
              grade_str == "A-" -> 0.9
              grade_str in ["B+", "B"] -> 0.7
              grade_str == "B-" -> 0.6
              grade_str in ["C+", "C"] -> 0.5
              grade_str in ["C-", "D"] -> 0.3
              grade_str in ["F", "T"] -> 0.1
              true -> 0.5
            end
          end)

        Enum.sum(grade_scores) / length(grade_scores)
    end
  end

  defp evaluate_certificates(encryption_data) do
    cert_data =
      encryption_data
      |> Enum.filter(fn ev ->
        Map.has_key?(ev.data || %{}, :certificates)
      end)

    case cert_data do
      [] ->
        0.5

      [_ | _] ->
        valid_certs = count_valid_certificates(cert_data)

        total_certs =
          cert_data
          |> Enum.flat_map(fn ev ->
            Map.get(ev.data || %{}, :certificates, [])
          end)
          |> length()

        if total_certs > 0 do
          valid_certs / total_certs
        else
          0.5
        end
    end
  end

  defp evaluate_access_control(network_evidence) do
    case network_evidence do
      [] ->
        0.0

      [_ | _] ->
        access_data =
          network_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :access_control) or
              Map.has_key?(data, :authentication) or
              Map.has_key?(data, :mfa) or
              Map.has_key?(data, :network_access)
          end)

        case access_data do
          [] ->
            0.3

          [_ | _] ->
            has_auth =
              Enum.any?(access_data, fn ev ->
                Map.has_key?(ev.data || %{}, :authentication)
              end)

            has_mfa =
              Enum.any?(access_data, fn ev ->
                Map.get(ev.data || %{}, :mfa, false)
              end)

            has_nac =
              Enum.any?(access_data, fn ev ->
                data = ev.data || %{}
                Map.has_key?(data, :network_access) or Map.has_key?(data, :nac)
              end)

            score = 0.2
            score = if has_auth, do: score + 0.3, else: score
            score = if has_mfa, do: score + 0.3, else: score
            score = if has_nac, do: score + 0.2, else: score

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

  defp identify_gaps(segmentation, perimeter, ids, encryption, access) do
    gaps = []

    gaps =
      if segmentation < 0.5,
        do: ["Network segmentation not implemented or insufficient" | gaps],
        else: gaps

    gaps =
      if perimeter < 0.5,
        do: ["Perimeter security controls (firewall, WAF) not evidenced" | gaps],
        else: gaps

    gaps =
      if ids < 0.5,
        do: ["Intrusion detection/prevention systems not deployed" | gaps],
        else: gaps

    gaps =
      if encryption < 0.5,
        do: ["Network encryption (TLS) configuration inadequate" | gaps],
        else: gaps

    gaps =
      if access < 0.5,
        do: ["Network access control measures insufficient" | gaps],
        else: gaps

    Enum.reverse(gaps)
  end

  defp generate_recommendations(gaps) do
    recommendations = []

    recommendations =
      if "Network segmentation not implemented or insufficient" in gaps do
        ["Implement network segmentation with VLANs, DMZ, and zone-based architecture" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Perimeter security controls (firewall, WAF) not evidenced" in gaps do
        ["Deploy next-generation firewall and web application firewall for perimeter protection" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Intrusion detection/prevention systems not deployed" in gaps do
        ["Implement IDS/IPS with real-time threat detection and automated response" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Network encryption (TLS) configuration inadequate" in gaps do
        ["Upgrade TLS configuration to TLS 1.3, ensure A+ SSL grade, and maintain valid certificates" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Network access control measures insufficient" in gaps do
        ["Implement network access control (NAC) with MFA and role-based access" | recommendations]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp calculate_confidence(network_evidence, _all_evidence) do
    case network_evidence do
      [] ->
        0.0

      [_ | _] ->
        avg_confidence =
          network_evidence
          |> Enum.map(& &1.confidence)
          |> then(&(Enum.sum(&1) / max(length(&1), 1)))

        coverage_factor = min(length(network_evidence) / 3, 1.0)

        Float.round(avg_confidence * coverage_factor, 3)
    end
  end

  defp count_vulnerabilities(network_evidence) do
    network_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}
      if is_list(Map.get(data, :vulnerabilities)), do: data.vulnerabilities, else: []
    end)
    |> length()
  end

  defp count_valid_certificates(network_evidence) do
    network_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}

      if is_list(Map.get(data, :certificates)) do
        Enum.filter(data.certificates, fn cert ->
          is_map(cert) and Map.get(cert, :valid, false)
        end)
      else
        []
      end
    end)
    |> length()
  end
end
