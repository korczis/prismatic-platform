defmodule PrismaticPerimeterWeb.Risk.ScoringEnginePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.Risk.ScoringEngine.

  Ensures scoring consistency and mathematical properties through
  randomly generated test cases.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Risk.ScoringEngine

  # ============================================================================
  # Generators
  # ============================================================================

  defp vulnerability_generator do
    gen all(
          id <- StreamData.string(:alphanumeric, min_length: 5, max_length: 15),
          severity <- StreamData.member_of([:critical, :high, :medium, :low]),
          cvss <- StreamData.float(min: 0.0, max: 10.0)
        ) do
      %{
        id: "CVE-#{id}",
        severity: severity,
        cvss: Float.round(cvss, 1)
      }
    end
  end

  defp service_generator do
    gen all(
          port <- StreamData.integer(1..65_535),
          state <- StreamData.member_of([:open, :closed, :filtered])
        ) do
      %{
        port: port,
        state: state,
        service: "service_#{port}"
      }
    end
  end

  defp dns_generator do
    gen all(
          dnssec <- StreamData.boolean(),
          zone_transfer <- StreamData.boolean(),
          has_spf <- StreamData.boolean(),
          has_dmarc <- StreamData.boolean()
        ) do
      txt_records = []
      txt_records = if has_spf, do: ["v=spf1 include:test.com ~all" | txt_records], else: txt_records
      txt_records = if has_dmarc, do: ["v=DMARC1; p=quarantine" | txt_records], else: txt_records

      %{
        dnssec_enabled: dnssec,
        zone_transfer_vulnerable: zone_transfer,
        txt_records: txt_records
      }
    end
  end

  defp compliance_gap_generator do
    gen all(
          id <- StreamData.string(:alphanumeric, min_length: 3, max_length: 10),
          framework <- StreamData.member_of([:nis2, :zkb]),
          severity <- StreamData.member_of([:critical, :high, :medium, :low])
        ) do
      %{
        id: id,
        framework: framework,
        severity: severity,
        name: "Gap #{id}"
      }
    end
  end

  defp assessment_data_generator do
    gen all(
          vuln_count <- StreamData.integer(0..10),
          service_count <- StreamData.integer(0..20),
          gap_count <- StreamData.integer(0..5),
          vulns <- StreamData.list_of(vulnerability_generator(), length: vuln_count),
          services <- StreamData.list_of(service_generator(), length: service_count),
          dns <- dns_generator(),
          gaps <- StreamData.list_of(compliance_gap_generator(), length: gap_count)
        ) do
      %{
        vulnerabilities: vulns,
        services: services,
        dns: dns,
        compliance_gaps: gaps
      }
    end
  end

  # ============================================================================
  # Properties
  # ============================================================================

  property "score is always between 0 and 1000" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      assert result.numeric_score >= 0
      assert result.numeric_score <= 1000
    end
  end

  property "grade is always valid" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      assert result.grade in [:A, :B, :C, :D, :F]
    end
  end

  property "risk level is always valid" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      assert result.risk_level in [:minimal, :low, :medium, :high, :critical]
    end
  end

  property "always returns exactly 7 factors" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      assert length(result.factors) == 7
    end
  end

  property "factor weights always sum to 1.0" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      total_weight = Enum.sum(Enum.map(result.factors, & &1.weight))

      assert_in_delta total_weight, 1.0, 0.001
    end
  end

  property "all factor raw scores are between 0.0 and 1.0" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      Enum.each(result.factors, fn factor ->
        assert factor.raw_score >= 0.0
        assert factor.raw_score <= 1.0
      end)
    end
  end

  property "weighted scores equal raw_score * weight" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      Enum.each(result.factors, fn factor ->
        expected = Float.round(factor.raw_score * factor.weight, 4)
        assert_in_delta factor.weighted_score, expected, 0.0001
      end)
    end
  end

  property "confidence is always between 0.0 and 1.0" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end
  end

  property "same input produces same output (determinism)" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result1} = ScoringEngine.calculate("test.example.com", assessment_data)
      {:ok, result2} = ScoringEngine.calculate("test.example.com", assessment_data)

      # Numeric score should be identical
      assert result1.numeric_score == result2.numeric_score

      # Grade should be identical
      assert result1.grade == result2.grade

      # Factor scores should be identical
      Enum.zip(result1.factors, result2.factors)
      |> Enum.each(fn {f1, f2} ->
        assert f1.raw_score == f2.raw_score
        assert f1.weighted_score == f2.weighted_score
      end)
    end
  end

  property "more critical vulnerabilities results in lower score" do
    check all(
            base_vulns <- StreamData.list_of(vulnerability_generator(), min_length: 0, max_length: 3),
            extra_critical_count <- StreamData.integer(1..5)
          ) do
      critical_vulns = Enum.map(1..extra_critical_count, fn i ->
        %{id: "CVE-CRIT-#{i}", severity: :critical, cvss: 9.5}
      end)

      base_data = %{vulnerabilities: base_vulns}
      worse_data = %{vulnerabilities: base_vulns ++ critical_vulns}

      {:ok, base_result} = ScoringEngine.calculate("test.example.com", base_data)
      {:ok, worse_result} = ScoringEngine.calculate("test.example.com", worse_data)

      # More critical vulnerabilities should result in equal or lower score
      assert worse_result.numeric_score <= base_result.numeric_score
    end
  end

  property "grade corresponds to score thresholds" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      # Verify grade matches score threshold
      expected_grade =
        cond do
          result.numeric_score >= 850 -> :A
          result.numeric_score >= 750 -> :B
          result.numeric_score >= 600 -> :C
          result.numeric_score >= 450 -> :D
          true -> :F
        end

      assert result.grade == expected_grade,
             "Grade #{result.grade} doesn't match score #{result.numeric_score}, expected #{expected_grade}"
    end
  end

  property "risk level corresponds to grade" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, result} = ScoringEngine.calculate("test.example.com", assessment_data)

      expected_risk =
        case result.grade do
          :A -> :minimal
          :B -> :low
          :C -> :medium
          :D -> :high
          :F -> :critical
        end

      assert result.risk_level == expected_risk,
             "Risk level #{result.risk_level} doesn't match grade #{result.grade}"
    end
  end

  property "explain_score always succeeds for valid score result" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, score_result} = ScoringEngine.calculate("test.example.com", assessment_data)
      {:ok, explanation} = ScoringEngine.explain_score(score_result)

      assert is_binary(explanation.summary)
      assert is_binary(explanation.grade_explanation)
      assert is_list(explanation.factor_explanations)
      assert is_list(explanation.top_risk_factors)
      assert is_map(explanation.improvement_potential)
    end
  end

  property "improvement potential score is always greater or equal to current" do
    check all(assessment_data <- assessment_data_generator()) do
      {:ok, score_result} = ScoringEngine.calculate("test.example.com", assessment_data)
      {:ok, explanation} = ScoringEngine.explain_score(score_result)

      assert explanation.improvement_potential.potential_score >=
               explanation.improvement_potential.current_score
    end
  end
end
