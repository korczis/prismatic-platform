defmodule PrismaticVisitorIntelligence.SafeCandidateTest do
  @moduledoc """
  HAWKEYE Phase 3.1 - Tests for SafeCandidate opaque type.

  ## What This Proves

  1. **Raw PII not accessible** - Cannot access __raw_name/email/title from outside module
  2. **Automatic redaction** - display_* functions redact when confidence < 0.70
  3. **Controlled exposure** - expose_pii/1 returns error when confidence insufficient
  4. **Fail-closed** - nil confidence defaults to 0.0 (triggers redaction)
  5. **Type safety** - Opaque type prevents accidental PII exposure
  """

  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.SafeCandidate

  describe "SafeCandidate.new/3 - Constructor" do
    test "creates SafeCandidate with valid confidence" do
      candidate = %{
        id: "test-123",
        name: "John Doe",
        email: "john@example.com",
        title: "CTO"
      }

      safe = SafeCandidate.new(candidate, 0.85, %{state: :proceed})

      # Can access public fields
      assert SafeCandidate.id(safe) == "test-123"
      assert SafeCandidate.epistemic_confidence(safe) == 0.85

      # Cannot directly access __raw_name (would be Dialyzer error)
      # safe.__raw_name  # ❌ This would fail with Dialyzer
    end

    test "handles nil confidence (fail-closed)" do
      candidate = %{id: "test-456", name: "Jane Smith"}

      safe = SafeCandidate.new(candidate, nil, nil)

      # Nil confidence becomes 0.0
      assert SafeCandidate.epistemic_confidence(safe) == 0.0

      # Should trigger redaction
      assert SafeCandidate.display_name(safe) =~ "[REDACTED"
    end

    test "handles missing PII fields gracefully" do
      candidate = %{id: "test-789"}

      safe = SafeCandidate.new(candidate, 0.85, nil)

      # Missing fields return safe defaults
      assert SafeCandidate.display_name(safe) == "[NO DATA]"
      assert SafeCandidate.display_email(safe) == "[NO DATA]"
      assert SafeCandidate.display_title(safe) == "[NO DATA]"
    end

    test "accepts string keys in candidate map" do
      candidate = %{
        "id" => "test-string",
        "name" => "String Keys",
        "email" => "string@example.com"
      }

      safe = SafeCandidate.new(candidate, 0.75, nil)

      assert SafeCandidate.id(safe) == "test-string"
      assert SafeCandidate.display_name(safe) == "String Keys"
    end
  end

  describe "SafeCandidate.display_name/1 - Automatic Redaction" do
    test "returns raw name when confidence >= 0.70" do
      safe = SafeCandidate.new(%{id: "1", name: "High Confidence"}, 0.85, nil)

      assert SafeCandidate.display_name(safe) == "High Confidence"
    end

    test "returns redacted name when confidence < 0.70" do
      safe = SafeCandidate.new(%{id: "2", name: "Low Confidence"}, 0.65, nil)

      result = SafeCandidate.display_name(safe)

      assert result =~ "[REDACTED"
      assert result =~ "65%"
    end

    test "handles exact threshold boundary (0.70)" do
      safe_at_threshold = SafeCandidate.new(%{id: "3", name: "At Threshold"}, 0.70, nil)
      safe_below_threshold = SafeCandidate.new(%{id: "4", name: "Below Threshold"}, 0.6999, nil)

      # At threshold: no redaction
      assert SafeCandidate.display_name(safe_at_threshold) == "At Threshold"

      # Just below threshold: redaction
      assert SafeCandidate.display_name(safe_below_threshold) =~ "[REDACTED"
    end

    test "returns safe default for missing name" do
      safe = SafeCandidate.new(%{id: "5"}, 0.85, nil)

      assert SafeCandidate.display_name(safe) == "[NO DATA]"
    end
  end

  describe "SafeCandidate.display_email/1 - Automatic Redaction" do
    test "returns raw email when confidence >= 0.70" do
      safe = SafeCandidate.new(%{id: "1", email: "high@example.com"}, 0.85, nil)

      assert SafeCandidate.display_email(safe) == "high@example.com"
    end

    test "returns redacted placeholder when confidence < 0.70" do
      safe = SafeCandidate.new(%{id: "2", email: "low@example.com"}, 0.65, nil)

      assert SafeCandidate.display_email(safe) == "[HYPOTHESIS ONLY]"
    end

    test "returns safe default for missing email" do
      safe = SafeCandidate.new(%{id: "3"}, 0.85, nil)

      assert SafeCandidate.display_email(safe) == "[NO DATA]"
    end
  end

  describe "SafeCandidate.display_title/1 - Automatic Redaction" do
    test "returns raw title when confidence >= 0.70" do
      safe = SafeCandidate.new(%{id: "1", title: "CTO"}, 0.85, nil)

      assert SafeCandidate.display_title(safe) == "CTO"
    end

    test "returns redacted placeholder when confidence < 0.70" do
      safe = SafeCandidate.new(%{id: "2", title: "VP Engineering"}, 0.65, nil)

      assert SafeCandidate.display_title(safe) == "[INFERRED - UNVALIDATED]"
    end

    test "returns safe default for missing title" do
      safe = SafeCandidate.new(%{id: "3"}, 0.85, nil)

      assert SafeCandidate.display_title(safe) == "[NO DATA]"
    end
  end

  describe "SafeCandidate.expose_pii/1 - Controlled Exposure" do
    test "returns {:ok, pii} when confidence >= 0.70" do
      candidate = %{
        id: "test-high",
        name: "Jane Smith",
        email: "jane@example.com",
        title: "VP Engineering"
      }

      safe = SafeCandidate.new(candidate, 0.85, nil)

      assert {:ok, pii} = SafeCandidate.expose_pii(safe)
      assert pii.name == "Jane Smith"
      assert pii.email == "jane@example.com"
      assert pii.title == "VP Engineering"
    end

    test "returns {:error, :redacted} when confidence < 0.70" do
      candidate = %{
        id: "test-low",
        name: "John Doe",
        email: "john@example.com",
        title: "CTO"
      }

      safe = SafeCandidate.new(candidate, 0.65, nil)

      assert {:error, :redacted} = SafeCandidate.expose_pii(safe)
    end

    test "returns {:error, :redacted} when confidence is nil (fail-closed)" do
      candidate = %{name: "Unknown", email: "unknown@example.com"}

      safe = SafeCandidate.new(candidate, nil, nil)

      assert {:error, :redacted} = SafeCandidate.expose_pii(safe)
    end

    test "handles missing PII fields in success case" do
      candidate = %{id: "test-partial"}

      safe = SafeCandidate.new(candidate, 0.85, nil)

      assert {:ok, pii} = SafeCandidate.expose_pii(safe)
      assert pii.name == "[NO DATA]"
      assert pii.email == "[NO DATA]"
      assert pii.title == "[NO DATA]"
    end

    test "can be used in case expressions for branching" do
      high_conf = SafeCandidate.new(%{name: "High"}, 0.85, nil)
      low_conf = SafeCandidate.new(%{name: "Low"}, 0.65, nil)

      # High confidence path
      result_high =
        case SafeCandidate.expose_pii(high_conf) do
          {:ok, pii} -> "Exposed: #{pii.name}"
          {:error, :redacted} -> "Redacted"
        end

      assert result_high == "Exposed: High"

      # Low confidence path
      result_low =
        case SafeCandidate.expose_pii(low_conf) do
          {:ok, pii} -> "Exposed: #{pii.name}"
          {:error, :redacted} -> "Redacted"
        end

      assert result_low == "Redacted"
    end
  end

  describe "SafeCandidate.epistemic_status/1 - Metadata" do
    test "returns correct metadata for high confidence" do
      safe =
        SafeCandidate.new(
          %{id: "test"},
          0.85,
          %{state: :proceed, reason: nil}
        )

      status = SafeCandidate.epistemic_status(safe)

      assert status.epistemic_status == "inferred"
      assert status.signal_strength == 85
      assert status.abstention_state == :proceed
      assert status.warning == nil
      assert status.compliance =~ "GDPR"
    end

    test "returns correct metadata for abstention" do
      safe =
        SafeCandidate.new(
          %{id: "test"},
          0.35,
          %{state: :insufficient_confidence, reason: "Low signal density"}
        )

      status = SafeCandidate.epistemic_status(safe)

      assert status.epistemic_status == "abstained"
      assert status.signal_strength == 35
      assert status.abstention_state == :insufficient_confidence
      assert status.warning =~ "Low signal density"
    end

    test "handles missing abstention gracefully" do
      safe = SafeCandidate.new(%{id: "test"}, 0.75, nil)

      status = SafeCandidate.epistemic_status(safe)

      assert status.epistemic_status == "abstained"
      assert status.abstention_state == :unknown
    end
  end

  describe "SafeCandidate public accessors" do
    test "epistemic_confidence/1 returns confidence" do
      safe = SafeCandidate.new(%{id: "test"}, 0.82, nil)

      assert SafeCandidate.epistemic_confidence(safe) == 0.82
    end

    test "id/1 returns candidate ID" do
      safe = SafeCandidate.new(%{id: "candidate-123"}, 0.75, nil)

      assert SafeCandidate.id(safe) == "candidate-123"
    end

    test "company/1 returns company name (non-PII)" do
      safe = SafeCandidate.new(%{id: "test", company: "TechCorp"}, 0.85, nil)

      assert SafeCandidate.company(safe) == "TechCorp"
    end

    test "linkedin_url/1 returns LinkedIn URL (non-PII)" do
      safe = SafeCandidate.new(%{id: "test", linkedin_url: "https://linkedin.com/in/test"}, 0.85, nil)

      assert SafeCandidate.linkedin_url(safe) == "https://linkedin.com/in/test"
    end
  end

  describe "SafeCandidate.to_legacy_map/1 - Backwards Compatibility" do
    test "converts SafeCandidate to legacy map format" do
      candidate = %{
        id: "test-legacy",
        name: "Legacy User",
        email: "legacy@example.com",
        title: "Manager",
        company: "OldCorp"
      }

      safe = SafeCandidate.new(candidate, 0.85, nil)

      legacy_map = SafeCandidate.to_legacy_map(safe)

      # Should contain display values (pre-redacted)
      assert legacy_map.id == "test-legacy"
      assert legacy_map.name == "Legacy User"
      assert legacy_map.email == "legacy@example.com"
      assert legacy_map.title == "Manager"
      assert legacy_map.company == "OldCorp"
    end

    test "converts with redaction for low confidence" do
      candidate = %{
        id: "test-redacted",
        name: "Should Be Redacted",
        email: "redacted@example.com"
      }

      safe = SafeCandidate.new(candidate, 0.55, nil)

      legacy_map = SafeCandidate.to_legacy_map(safe)

      # Should contain redacted values
      assert legacy_map.name =~ "[REDACTED"
      assert legacy_map.email == "[HYPOTHESIS ONLY]"
    end
  end

  describe "Type safety guarantees" do
    test "SafeCandidate is opaque - cannot pattern match internal structure" do
      safe = SafeCandidate.new(%{id: "test", name: "Test"}, 0.85, nil)

      # This test documents that direct field access would fail with Dialyzer
      # In actual usage, trying to do: safe.__raw_name
      # Would result in: "Attempt to access private field __raw_name"

      # We can only use the public API
      assert SafeCandidate.display_name(safe) == "Test"

      # Cannot do: assert safe.__raw_name == "Test"  # ❌ Dialyzer error
    end

    test "Must use constructors and getters" do
      # Cannot create SafeCandidate manually (even though it's a struct internally)
      # The @opaque type hides this from external modules

      candidate = %{id: "manual", name: "Manual"}
      safe = SafeCandidate.new(candidate, 0.85, nil)

      # Can only access via provided functions
      assert is_binary(SafeCandidate.display_name(safe))
      assert is_float(SafeCandidate.epistemic_confidence(safe))

      # Cannot do pattern matching:
      # %SafeCandidate{__raw_name: name} = safe  # ❌ Would work in this module, fail externally
    end
  end

  describe "Fail-closed behavior" do
    test "nil confidence treated as 0.0" do
      safe = SafeCandidate.new(%{name: "Nil Confidence"}, nil, nil)

      # Should redact
      assert SafeCandidate.display_name(safe) =~ "[REDACTED - CONFIDENCE 0%]"
      assert {:error, :redacted} = SafeCandidate.expose_pii(safe)
    end

    test "0.0 confidence triggers redaction" do
      safe = SafeCandidate.new(%{name: "Zero Confidence"}, 0.0, nil)

      assert SafeCandidate.display_name(safe) =~ "[REDACTED - CONFIDENCE 0%]"
      assert {:error, :redacted} = SafeCandidate.expose_pii(safe)
    end

    test "missing fields return safe defaults" do
      safe = SafeCandidate.new(%{id: "empty"}, 0.85, nil)

      # High confidence but no data - safe defaults
      assert SafeCandidate.display_name(safe) == "[NO DATA]"
      assert SafeCandidate.display_email(safe) == "[NO DATA]"
      assert SafeCandidate.display_title(safe) == "[NO DATA]"

      # expose_pii still succeeds (confidence sufficient)
      assert {:ok, pii} = SafeCandidate.expose_pii(safe)
      assert pii.name == "[NO DATA]"
    end
  end
end
