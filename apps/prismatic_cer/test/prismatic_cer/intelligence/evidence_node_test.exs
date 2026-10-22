defmodule PrismaticCer.Intelligence.EvidenceNodeTest do
  @moduledoc """
  Comprehensive test suite for EvidenceNode module.

  Tests cover:
  - Node creation and validation
  - Finding conversion
  - Contribution calculation
  - Display formatting
  - JSON serialization
  - Source confidence calibration
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Intelligence.EvidenceNode

  describe "new/1 - basic creation" do
    test "creates evidence node with all required attributes" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "ISIR search found no insolvency proceedings"
      }

      assert {:ok, node} = EvidenceNode.new(attrs)
      assert node.source == :isir
      assert node.evidence_type == :insolvency_check
      assert node.confidence == 0.92
      assert node.weight == 0.35
      assert node.reasoning == "ISIR search found no insolvency proceedings"
      assert is_binary(node.id)
      assert %DateTime{} = node.timestamp
    end

    test "generates unique node IDs" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "Test reasoning"
      }

      {:ok, node1} = EvidenceNode.new(attrs)
      {:ok, node2} = EvidenceNode.new(attrs)

      assert node1.id != node2.id
    end

    test "includes source and evidence_type in node ID" do
      attrs = %{
        source: :ares,
        evidence_type: :company_verification,
        confidence: 0.95,
        weight: 0.20,
        reasoning: "ARES verification complete"
      }

      {:ok, node} = EvidenceNode.new(attrs)
      assert String.contains?(node.id, "ares")
      assert String.contains?(node.id, "company_verification")
    end

    test "sets timestamp automatically" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "Test"
      }

      {:ok, node} = EvidenceNode.new(attrs)

      # Verify timestamp is set and is a valid DateTime
      assert %DateTime{} = node.timestamp

      # Timestamp should be recent (within last minute)
      now = DateTime.utc_now()
      diff_seconds = DateTime.diff(now, node.timestamp, :second)
      assert diff_seconds >= 0 and diff_seconds < 60, "Timestamp should be recent"
    end

    test "handles optional metadata" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "Test",
        metadata: %{custom_key: "custom_value"}
      }

      {:ok, node} = EvidenceNode.new(attrs)
      assert node.metadata == %{custom_key: "custom_value"}
    end

    test "handles optional raw_data" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "Test",
        raw_data: %{case_number: "KSBR 28 INS 12345/2020"}
      }

      {:ok, node} = EvidenceNode.new(attrs)
      assert node.raw_data == %{case_number: "KSBR 28 INS 12345/2020"}
    end

    test "handles optional dependencies" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "Test",
        dependencies: ["node_1", "node_2"]
      }

      {:ok, node} = EvidenceNode.new(attrs)
      assert node.dependencies == ["node_1", "node_2"]
    end

    test "defaults raw_data to empty map" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "Test"
      }

      {:ok, node} = EvidenceNode.new(attrs)
      assert node.raw_data == %{}
    end

    test "defaults dependencies to empty list" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "Test"
      }

      {:ok, node} = EvidenceNode.new(attrs)
      assert node.dependencies == []
    end
  end

  describe "new/1 - validation errors" do
    test "returns error when source is missing" do
      attrs = %{
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "Test"
      }

      assert {:error, {:missing_required, :source}} = EvidenceNode.new(attrs)
    end

    test "returns error when evidence_type is missing" do
      attrs = %{
        source: :isir,
        confidence: 0.92,
        weight: 0.35,
        reasoning: "Test"
      }

      assert {:error, {:missing_required, :evidence_type}} = EvidenceNode.new(attrs)
    end

    test "returns error when confidence is missing" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        weight: 0.35,
        reasoning: "Test"
      }

      assert {:error, :confidence_required} = EvidenceNode.new(attrs)
    end

    test "returns error when confidence is below zero" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: -0.1,
        weight: 0.35,
        reasoning: "Test"
      }

      assert {:error, :confidence_below_zero} = EvidenceNode.new(attrs)
    end

    test "returns error when confidence is above one" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 1.5,
        weight: 0.35,
        reasoning: "Test"
      }

      assert {:error, :confidence_above_one} = EvidenceNode.new(attrs)
    end

    test "returns error when weight is missing" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        reasoning: "Test"
      }

      assert {:error, :weight_required} = EvidenceNode.new(attrs)
    end

    test "returns error when weight is below zero" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: -0.1,
        reasoning: "Test"
      }

      assert {:error, :weight_below_zero} = EvidenceNode.new(attrs)
    end

    test "returns error when weight is above one" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 1.5,
        reasoning: "Test"
      }

      assert {:error, :weight_above_one} = EvidenceNode.new(attrs)
    end

    test "returns error when reasoning is missing" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35
      }

      assert {:error, :reasoning_required} = EvidenceNode.new(attrs)
    end

    test "returns error when reasoning is empty string" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 0.35,
        reasoning: ""
      }

      assert {:error, :reasoning_empty} = EvidenceNode.new(attrs)
    end

    test "returns error for invalid attributes type" do
      assert {:error, :invalid_attributes} = EvidenceNode.new("not a map")
      assert {:error, :invalid_attributes} = EvidenceNode.new(123)
      assert {:error, :invalid_attributes} = EvidenceNode.new(nil)
    end
  end

  describe "new/1 - edge cases" do
    test "accepts confidence at exact boundaries 0.0 and 1.0" do
      base_attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        weight: 0.35,
        reasoning: "Test"
      }

      {:ok, node_zero} = EvidenceNode.new(Map.put(base_attrs, :confidence, 0.0))
      assert node_zero.confidence == 0.0

      {:ok, node_one} = EvidenceNode.new(Map.put(base_attrs, :confidence, 1.0))
      assert node_one.confidence == 1.0
    end

    test "accepts weight at exact boundaries 0.0 and 1.0" do
      base_attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        reasoning: "Test"
      }

      {:ok, node_zero} = EvidenceNode.new(Map.put(base_attrs, :weight, 0.0))
      assert node_zero.weight == 0.0

      {:ok, node_one} = EvidenceNode.new(Map.put(base_attrs, :weight, 1.0))
      assert node_one.weight == 1.0
    end

    test "converts integer confidence to float" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 1,
        weight: 0.35,
        reasoning: "Test"
      }

      {:ok, node} = EvidenceNode.new(attrs)
      assert is_float(node.confidence)
    end

    test "converts integer weight to float" do
      attrs = %{
        source: :isir,
        evidence_type: :insolvency_check,
        confidence: 0.92,
        weight: 1,
        reasoning: "Test"
      }

      {:ok, node} = EvidenceNode.new(attrs)
      assert is_float(node.weight)
    end
  end

  describe "from_finding/2" do
    test "creates node from insolvency finding" do
      finding = %{
        source: :isir,
        type: :insolvency,
        severity: :warning,
        data: %{case_number: "KSBR 28 INS 12345/2020"}
      }

      {:ok, node} = EvidenceNode.from_finding(finding, "ISIR found insolvency proceeding")
      assert node.source == :isir
      assert node.finding_type == :insolvency
      assert node.severity == :warning
      assert node.evidence_type == :insolvency_check
      assert node.reasoning == "ISIR found insolvency proceeding"
      assert node.raw_data == %{case_number: "KSBR 28 INS 12345/2020"}
    end

    test "creates node from court_case finding" do
      finding = %{
        source: :court_cases,
        type: :court_case,
        severity: :warning,
        data: %{court: "OS Praha 1"}
      }

      {:ok, node} = EvidenceNode.from_finding(finding, "Court case found")
      assert node.source == :court_cases
      assert node.finding_type == :court_case
      assert node.evidence_type == :court_record_search
    end

    test "creates node from breach_exposure finding" do
      finding = %{
        source: :osint_breach,
        type: :breach_exposure,
        severity: :info,
        data: %{breach_name: "Adobe"}
      }

      {:ok, node} = EvidenceNode.from_finding(finding, "Email found in Adobe breach")
      assert node.source == :osint_breach
      assert node.finding_type == :breach_exposure
      assert node.evidence_type == :breach_database_check
    end

    test "calculates source confidence correctly" do
      finding = %{source: :isir, type: :insolvency, severity: :warning, data: %{}}
      {:ok, node} = EvidenceNode.from_finding(finding, "Test")
      assert node.confidence == 0.95

      finding = %{source: :osint_breach, type: :breach_exposure, severity: :info, data: %{}}
      {:ok, node} = EvidenceNode.from_finding(finding, "Test")
      assert node.confidence == 0.85
    end

    test "calculates weight based on finding type and severity" do
      # Critical insolvency - high weight
      finding = %{source: :isir, type: :insolvency, severity: :critical, data: %{}}
      {:ok, node} = EvidenceNode.from_finding(finding, "Test")
      # base_weight * severity_multiplier
      assert node.weight == 0.40 * 1.0

      # Warning insolvency - reduced weight
      finding = %{source: :isir, type: :insolvency, severity: :warning, data: %{}}
      {:ok, node} = EvidenceNode.from_finding(finding, "Test")
      assert node.weight == Float.round(0.40 * 0.7, 3)

      # Info breach - low weight
      finding = %{source: :osint_breach, type: :breach_exposure, severity: :info, data: %{}}
      {:ok, node} = EvidenceNode.from_finding(finding, "Test")
      assert node.weight == Float.round(0.25 * 0.3, 3)
    end

    test "handles finding with nil data field" do
      finding = %{source: :isir, type: :insolvency, severity: :warning, data: nil}
      {:ok, node} = EvidenceNode.from_finding(finding, "Test")
      # raw_data can be nil or empty map depending on implementation
      assert node.raw_data in [nil, %{}]
    end

    test "returns error for invalid finding" do
      assert {:error, :invalid_finding} = EvidenceNode.from_finding(nil, "Test")
      assert {:error, :invalid_finding} = EvidenceNode.from_finding(%{}, 123)
      assert {:error, :invalid_finding} = EvidenceNode.from_finding("not a map", "Test")
    end

    test "maps supplier risk finding types correctly" do
      finding = %{
        source: :osint_company_affiliation,
        type: :company_affiliation_risk,
        severity: :warning,
        data: %{}
      }

      {:ok, node} = EvidenceNode.from_finding(finding, "Test")
      assert node.evidence_type == :company_affiliation_analysis

      finding = %{
        source: :osint_supplier_risk,
        type: :supplier_verification_risk,
        severity: :warning,
        data: %{}
      }

      {:ok, node} = EvidenceNode.from_finding(finding, "Test")
      assert node.evidence_type == :supplier_verification

      finding = %{
        source: :osint_outsourcing_risk,
        type: :outsourcing_risk,
        severity: :info,
        data: %{}
      }

      {:ok, node} = EvidenceNode.from_finding(finding, "Test")
      assert node.evidence_type == :outsourcing_pattern_detection
    end
  end

  describe "effective_contribution/1" do
    test "calculates weight * confidence correctly" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.92,
          weight: 0.35,
          reasoning: "Test"
        })

      contribution = EvidenceNode.effective_contribution(node)
      expected = Float.round(0.92 * 0.35, 4)
      assert contribution == expected
    end

    test "handles edge case with zero weight" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.92,
          weight: 0.0,
          reasoning: "Test"
        })

      assert EvidenceNode.effective_contribution(node) == 0.0
    end

    test "handles edge case with zero confidence" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.0,
          weight: 0.35,
          reasoning: "Test"
        })

      assert EvidenceNode.effective_contribution(node) == 0.0
    end

    test "handles maximum values" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 1.0,
          weight: 1.0,
          reasoning: "Test"
        })

      assert EvidenceNode.effective_contribution(node) == 1.0
    end

    test "rounds to 4 decimal places" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.333333,
          weight: 0.333333,
          reasoning: "Test"
        })

      contribution = EvidenceNode.effective_contribution(node)
      # Check that it's rounded to 4 decimal places
      assert contribution == Float.round(0.333333 * 0.333333, 4)
    end
  end

  describe "format_display/1" do
    test "formats critical severity correctly" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.95,
          weight: 0.40,
          reasoning: "Found active insolvency",
          severity: :critical
        })

      display = EvidenceNode.format_display(node)
      assert String.contains?(display, "🔴")
      assert String.contains?(display, "isir")
      assert String.contains?(display, "insolvency_check")
      assert String.contains?(display, "Found active insolvency")
    end

    test "formats warning severity correctly" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :ares,
          evidence_type: :company_verification,
          confidence: 0.90,
          weight: 0.30,
          reasoning: "Company in liquidation",
          severity: :warning
        })

      display = EvidenceNode.format_display(node)
      assert String.contains?(display, "🟡")
    end

    test "formats info severity correctly" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :osint_breach,
          evidence_type: :breach_check,
          confidence: 0.85,
          weight: 0.20,
          reasoning: "Email found in breach",
          severity: :info
        })

      display = EvidenceNode.format_display(node)
      assert String.contains?(display, "🟢")
    end

    test "formats nil severity correctly" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.95,
          weight: 0.40,
          reasoning: "No findings"
        })

      display = EvidenceNode.format_display(node)
      assert String.contains?(display, "⚪")
    end

    test "includes confidence bar visualization" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.80,
          weight: 0.35,
          reasoning: "Test"
        })

      display = EvidenceNode.format_display(node)
      # Should contain filled and empty bar characters
      assert String.contains?(display, "█")
      assert String.contains?(display, "░")
      assert String.contains?(display, "80.0%")
    end

    test "includes reasoning text" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.95,
          weight: 0.40,
          reasoning: "Custom reasoning text here"
        })

      display = EvidenceNode.format_display(node)
      assert String.contains?(display, "Custom reasoning text here")
    end
  end

  describe "to_map/1" do
    test "converts all fields to map" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          finding_type: :insolvency,
          severity: :warning,
          confidence: 0.92,
          weight: 0.35,
          reasoning: "Test reasoning",
          raw_data: %{case_number: "123"},
          dependencies: ["node_1"],
          metadata: %{key: "value"}
        })

      map = EvidenceNode.to_map(node)

      assert map.id == node.id
      assert map.source == "isir"
      assert map.evidence_type == "insolvency_check"
      assert map.finding_type == "insolvency"
      assert map.severity == "warning"
      assert map.confidence == 0.92
      assert map.weight == 0.35
      assert map.reasoning == "Test reasoning"
      assert map.raw_data == %{case_number: "123"}
      assert map.dependencies == ["node_1"]
    end

    test "converts atoms to strings" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :osint_breach,
          evidence_type: :breach_database_check,
          confidence: 0.85,
          weight: 0.25,
          reasoning: "Test"
        })

      map = EvidenceNode.to_map(node)

      assert is_binary(map.source)
      assert is_binary(map.evidence_type)
    end

    test "includes effective_contribution in map" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.92,
          weight: 0.35,
          reasoning: "Test"
        })

      map = EvidenceNode.to_map(node)

      expected_contribution = Float.round(0.92 * 0.35, 4)
      assert map.effective_contribution == expected_contribution
    end

    test "formats timestamp as ISO8601" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.92,
          weight: 0.35,
          reasoning: "Test"
        })

      map = EvidenceNode.to_map(node)

      assert is_binary(map.timestamp)
      # ISO8601 format check
      assert String.contains?(map.timestamp, "T")
      assert String.contains?(map.timestamp, "Z") or String.contains?(map.timestamp, "+")
    end

    test "handles nil finding_type and severity" do
      {:ok, node} =
        EvidenceNode.new(%{
          source: :isir,
          evidence_type: :insolvency_check,
          confidence: 0.92,
          weight: 0.35,
          reasoning: "Test"
        })

      map = EvidenceNode.to_map(node)

      assert is_nil(map.finding_type)
      assert is_nil(map.severity)
    end
  end

  describe "calculate_source_confidence/1" do
    test "returns 0.95 for official Czech registries" do
      assert EvidenceNode.calculate_source_confidence(:isir) == 0.95
      assert EvidenceNode.calculate_source_confidence(:ares) == 0.95
      assert EvidenceNode.calculate_source_confidence(:commercial_register) == 0.95
    end

    test "returns 0.92 for court cases" do
      assert EvidenceNode.calculate_source_confidence(:court_cases) == 0.92
    end

    test "returns 0.90 for executors" do
      assert EvidenceNode.calculate_source_confidence(:executors) == 0.90
    end

    test "returns appropriate confidence for OSINT security sources" do
      assert EvidenceNode.calculate_source_confidence(:osint_breach) == 0.85
      assert EvidenceNode.calculate_source_confidence(:osint_dark_web) == 0.70
      assert EvidenceNode.calculate_source_confidence(:osint_password) == 0.75
      assert EvidenceNode.calculate_source_confidence(:osint_account_correlation) == 0.72
    end

    test "returns appropriate confidence for OSINT profile sources" do
      assert EvidenceNode.calculate_source_confidence(:osint_email) == 0.80
      assert EvidenceNode.calculate_source_confidence(:osint_social) == 0.65
      assert EvidenceNode.calculate_source_confidence(:osint_media) == 0.70
    end

    test "returns appropriate confidence for OSINT business sources" do
      assert EvidenceNode.calculate_source_confidence(:osint_legal) == 0.85
      assert EvidenceNode.calculate_source_confidence(:osint_economic) == 0.80
      assert EvidenceNode.calculate_source_confidence(:osint_connections) == 0.75
    end

    test "returns appropriate confidence for supplier risk sources" do
      assert EvidenceNode.calculate_source_confidence(:osint_supplier_risk) == 0.78
      assert EvidenceNode.calculate_source_confidence(:osint_company_affiliation) == 0.82
      assert EvidenceNode.calculate_source_confidence(:osint_outsourcing_risk) == 0.70
    end

    test "returns 0.50 for unknown sources" do
      assert EvidenceNode.calculate_source_confidence(:unknown_source) == 0.50
      assert EvidenceNode.calculate_source_confidence(:random_source) == 0.50
    end
  end
end
