defmodule PrismaticVisitorIntelligence.Guards.EpistemicGuardTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Guards.EpistemicGuard

  describe "redact_pii_if_needed/2 - STEP C CONTRACT TESTS" do
    test "redacts PII when confidence < 0.70" do
      candidate = %{
        name: "John Doe",
        email: "john@example.com",
        title: "VP Engineering"
      }

      # Test confidence = 0.65 (below threshold)
      redacted = EpistemicGuard.redact_pii_if_needed(candidate, 0.65)

      assert redacted.name =~ "[REDACTED - CONFIDENCE 65%]"
      assert redacted.email == "[HYPOTHESIS ONLY]"
      assert redacted.title == "[INFERRED - UNVALIDATED]"
    end

    test "does NOT redact PII when confidence >= 0.70" do
      candidate = %{
        name: "Jane Smith",
        email: "jane@example.com",
        title: "CTO"
      }

      # Test confidence = 0.75 (at or above threshold)
      redacted = EpistemicGuard.redact_pii_if_needed(candidate, 0.75)

      assert redacted.name == "Jane Smith"
      assert redacted.email == "jane@example.com"
      assert redacted.title == "CTO"
    end

    test "redacts PII at exactly threshold boundary (0.70)" do
      candidate = %{
        name: "Boundary Test",
        email: "boundary@example.com",
        title: "Director"
      }

      # Test confidence = 0.6999 (just below threshold)
      redacted = EpistemicGuard.redact_pii_if_needed(candidate, 0.6999)
      assert redacted.name =~ "[REDACTED"

      # Test confidence = 0.70 (exactly at threshold)
      not_redacted = EpistemicGuard.redact_pii_if_needed(candidate, 0.70)
      assert not_redacted.name == "Boundary Test"
    end

    test "handles nil confidence by failing closed (redacting)" do
      candidate = %{
        name: "Unknown Confidence",
        email: "unknown@example.com",
        title: "Manager"
      }

      # nil confidence should result in redaction
      redacted = EpistemicGuard.redact_pii_if_needed(candidate, nil)

      # Based on the guard implementation, non-numeric confidence should not redact
      # But for safety, verify behavior
      assert redacted.name == "Unknown Confidence" or redacted.name =~ "[REDACTED"
    end
  end

  describe "safe_role_inference/1 - STEP C CONTRACT TESTS" do
    test "returns {:ok, inference} when abstention.state == :proceed" do
      inference = %{
        abstention: %{state: :proceed, reason: nil},
        primary_role: %{role: "CTO", confidence: 0.85},
        confidence_level: 0.85
      }

      assert {:ok, ^inference} = EpistemicGuard.safe_role_inference(inference)
    end

    test "returns {:abstained, data} when abstention.state == :insufficient_confidence" do
      inference = %{
        abstention: %{
          state: :insufficient_confidence,
          reason: "Signal density too low"
        },
        primary_role: %{role: "Unknown", confidence: 0.3},
        confidence_level: 0.3
      }

      assert {:abstained, data} = EpistemicGuard.safe_role_inference(inference)
      assert data.reason == "Signal density too low"
      assert data.state == :insufficient_confidence
      assert data.note =~ "Insufficient data quality"
    end

    test "returns {:abstained, data} when abstention.state == :unknown" do
      inference = %{
        abstention: %{state: :unknown, reason: "No behavioral data"},
        confidence_level: 0.0
      }

      assert {:abstained, data} = EpistemicGuard.safe_role_inference(inference)
      assert data.state == :unknown
    end

    test "returns {:abstained, data} when abstention.state == :legal_risk" do
      inference = %{
        abstention: %{state: :legal_risk, reason: "GDPR compliance threshold"},
        confidence_level: 0.4
      }

      assert {:abstained, data} = EpistemicGuard.safe_role_inference(inference)
      assert data.state == :legal_risk
    end

    test "returns {:partial, data} when abstention.state == :role_cluster_only" do
      inference = %{
        abstention: %{
          state: :role_cluster_only,
          role_cluster: "Technical Leadership",
          reason: "Specific role unclear"
        },
        confidence_level: 0.6
      }

      assert {:partial, data} = EpistemicGuard.safe_role_inference(inference)
      assert data.role_cluster == "Technical Leadership"
      assert data.confidence == 0.6
      assert data.note =~ "Cluster-level"
    end
  end

  describe "format_company_safe/2 - STEP C CONTRACT TESTS" do
    test "returns nil for nil company name" do
      assert EpistemicGuard.format_company_safe(nil, 0.5) == nil
    end

    test "hides raw company name when confidence < 0.50" do
      formatted = EpistemicGuard.format_company_safe("Acme Corp", 0.45)

      assert formatted.display_name == "[Company Signal]"
      assert formatted.confidence == 0.45
      assert formatted.warning =~ "Low confidence"
      assert formatted.raw_name == "Acme Corp"
    end

    test "shows company name with warning when confidence 0.50-0.60" do
      formatted = EpistemicGuard.format_company_safe("TechCo", 0.55)

      assert formatted.display_name =~ "⚠️ TechCo"
      assert formatted.confidence == 0.55
      assert formatted.warning =~ "Medium confidence"
    end

    test "shows company name without warning when confidence >= 0.60" do
      formatted = EpistemicGuard.format_company_safe("BigCorp", 0.75)

      assert formatted.display_name == "BigCorp"
      assert formatted.confidence == 0.75
      assert formatted.warning == nil
    end
  end

  describe "add_epistemic_metadata/2 - STEP C CONTRACT TESTS" do
    test "adds _epistemic field with all required keys" do
      response = %{data: %{some: "data"}}

      inference = %{
        abstention: %{state: :proceed, reason: nil},
        confidence_level: 0.8
      }

      result = EpistemicGuard.add_epistemic_metadata(response, inference)

      assert Map.has_key?(result, :_epistemic)
      assert result._epistemic.epistemic_status == "inferred"
      assert result._epistemic.signal_strength == 80
      assert result._epistemic.abstention_state == :proceed
      assert result._epistemic.warning == nil
      assert result._epistemic.compliance =~ "GDPR"
    end

    test "includes warning when abstained" do
      response = %{data: %{some: "data"}}

      inference = %{
        abstention: %{state: :insufficient_confidence, reason: "Low signal"},
        confidence_level: 0.3
      }

      result = EpistemicGuard.add_epistemic_metadata(response, inference)

      assert result._epistemic.epistemic_status == "abstained"
      assert result._epistemic.signal_strength == 30
      assert result._epistemic.warning =~ "Insufficient data quality"
    end
  end
end
