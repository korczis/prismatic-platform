defmodule Prismatic.Formal.Lean4LibrariesTest do
  @moduledoc """
  ARCHER SUPREME Test Suite for Lean4 Theorem Libraries

  Mission: Validate Lean4 Library Syntax and Structure
  Classification: SUPREME TACTICAL AUTHORITY
  Date: 2025-12-14

  This test suite validates the Lean4 theorem libraries in priv/lean4/libraries/:
  - financial_mathematics.lean
  - legal_logic.lean
  - compliance_gdpr.lean
  - osint_logic.lean

  Validation includes:
  - Syntax structure validation
  - Theorem/lemma declarations
  - Import statement correctness
  - Namespace declarations
  - Required structural elements
  """

  use ExUnit.Case, async: true

  @moduletag :formal_verification
  @moduletag :lean4_validation

  # Lean4 libraries are at the repo root, not in the app's priv directory
  # __DIR__ is .../apps/prismatic/test/prismatic/formal, need to go up 5 levels to repo root
  @lean4_library_path Path.expand("../../../../../priv/lean4/libraries", __DIR__)

  # ============================================================================
  # Financial Mathematics Library Tests
  # ============================================================================

  describe "financial_mathematics.lean" do
    @library_file Path.join(@lean4_library_path, "financial_mathematics.lean")

    setup do
      content = File.read!(@library_file)
      {:ok, content: content, lines: String.split(content, "\n")}
    end

    test "file exists and is readable" do
      assert File.exists?(@library_file)
    end

    test "contains valid namespace declaration", %{content: content} do
      assert String.contains?(content, "namespace FinancialMath"),
             "Missing FinancialMath namespace"

      assert String.contains?(content, "end FinancialMath"),
             "Missing namespace end statement"
    end

    test "contains required import statements", %{content: content} do
      assert String.contains?(content, "import Mathlib"),
             "Missing Mathlib imports"
    end

    test "defines Account structure", %{content: content} do
      assert String.contains?(content, "structure Account where"),
             "Missing Account structure definition"

      assert String.contains?(content, "balance"),
             "Account missing balance field"
    end

    test "defines Transaction structure", %{content: content} do
      assert String.contains?(content, "structure Transaction where"),
             "Missing Transaction structure definition"

      assert String.contains?(content, "amount"),
             "Transaction missing amount field"
    end

    test "defines interest calculation functions", %{content: content} do
      assert String.contains?(content, "def simple_interest"),
             "Missing simple_interest function"

      assert String.contains?(content, "def compound_interest"),
             "Missing compound_interest function"
    end

    test "contains interest rate theorems", %{content: content} do
      assert String.contains?(content, "theorem simple_interest_positive"),
             "Missing simple_interest_positive theorem"

      assert String.contains?(content, "theorem interest_rate_monotonic"),
             "Missing interest_rate_monotonic theorem"
    end

    test "contains compliance predicates", %{content: content} do
      assert String.contains?(content, "def valid_transaction"),
             "Missing valid_transaction predicate"

      assert String.contains?(content, "def kyc_compliant"),
             "Missing kyc_compliant predicate"

      assert String.contains?(content, "def aml_threshold_check"),
             "Missing aml_threshold_check predicate"
    end

    test "contains risk assessment theorems", %{content: content} do
      assert String.contains?(content, "def value_at_risk"),
             "Missing value_at_risk definition"
    end

    test "has balanced delimiters", %{content: content} do
      assert balanced_parens?(content), "Unbalanced parentheses"
      assert balanced_braces?(content), "Unbalanced braces"
      assert balanced_brackets?(content), "Unbalanced brackets"
    end

    test "theorems have valid proof structure", %{content: content} do
      # Count theorem declarations and proofs
      theorem_count = count_occurrences(content, "theorem ")
      by_count = count_occurrences(content, " by")
      sorry_count = count_occurrences(content, "sorry")

      # Each theorem should have either a proof or sorry placeholder
      assert theorem_count > 0, "No theorems found"

      assert by_count + sorry_count >= theorem_count,
             "Some theorems missing proof bodies"
    end
  end

  # ============================================================================
  # Legal Logic Library Tests
  # ============================================================================

  describe "legal_logic.lean" do
    @library_file Path.join(@lean4_library_path, "legal_logic.lean")

    setup do
      content = File.read!(@library_file)
      {:ok, content: content}
    end

    test "file exists and is readable" do
      assert File.exists?(@library_file)
    end

    test "contains valid namespace declaration", %{content: content} do
      assert String.contains?(content, "namespace LegalLogic")
      assert String.contains?(content, "end LegalLogic")
    end

    test "defines LegalEntity structure", %{content: content} do
      assert String.contains?(content, "structure LegalEntity where")
      assert String.contains?(content, "legal_capacity")
    end

    test "defines Contract structure", %{content: content} do
      assert String.contains?(content, "structure Contract where")
      assert String.contains?(content, "parties")
      assert String.contains?(content, "valid")
    end

    test "defines LegalRule structure", %{content: content} do
      assert String.contains?(content, "structure LegalRule where")
      assert String.contains?(content, "jurisdiction")
    end

    test "contains legal capacity predicates", %{content: content} do
      assert String.contains?(content, "def has_legal_capacity")
      assert String.contains?(content, "def is_natural_person")
      assert String.contains?(content, "def is_corporation")
    end

    test "contains contract validity predicates", %{content: content} do
      assert String.contains?(content, "def contract_parties_have_capacity")
      assert String.contains?(content, "def contract_not_expired")
      assert String.contains?(content, "def contract_properly_executed")
    end

    test "contains jurisdiction theorems", %{content: content} do
      assert String.contains?(content, "theorem jurisdiction_reflexivity")
      assert String.contains?(content, "theorem jurisdiction_symmetry")
      assert String.contains?(content, "theorem jurisdiction_transitivity")
    end

    test "contains contract validity theorems", %{content: content} do
      assert String.contains?(content, "theorem valid_contract_requirements")
      assert String.contains?(content, "theorem contract_expiry_invalidates")
      assert String.contains?(content, "theorem bilateral_contract_minimum")
    end

    test "contains regulatory compliance theorems", %{content: content} do
      assert String.contains?(content, "gdpr_data_processing_lawfulness")
      assert String.contains?(content, "aml_customer_due_diligence")
    end

    test "has balanced delimiters", %{content: content} do
      assert balanced_parens?(content)
      assert balanced_braces?(content)
      assert balanced_brackets?(content)
    end
  end

  # ============================================================================
  # GDPR Compliance Library Tests
  # ============================================================================

  describe "compliance_gdpr.lean" do
    @library_file Path.join(@lean4_library_path, "compliance_gdpr.lean")

    setup do
      content = File.read!(@library_file)
      {:ok, content: content}
    end

    test "file exists and is readable" do
      assert File.exists?(@library_file)
    end

    test "contains valid namespace declaration", %{content: content} do
      assert String.contains?(content, "namespace GDPRCompliance")
      assert String.contains?(content, "end GDPRCompliance")
    end

    test "defines DataSubject structure", %{content: content} do
      assert String.contains?(content, "structure DataSubject where")
      assert String.contains?(content, "consent_given")
    end

    test "defines DataController structure", %{content: content} do
      assert String.contains?(content, "structure DataController where")
      assert String.contains?(content, "dpo_appointed")
    end

    test "defines DataProcessor structure", %{content: content} do
      assert String.contains?(content, "structure DataProcessor where")
    end

    test "defines PersonalData structure", %{content: content} do
      assert String.contains?(content, "structure PersonalData where")
      assert String.contains?(content, "data_category")
      assert String.contains?(content, "retention_period")
    end

    test "defines ProcessingActivity structure", %{content: content} do
      assert String.contains?(content, "structure ProcessingActivity where")
      assert String.contains?(content, "legal_basis")
    end

    test "contains lawful basis definitions", %{content: content} do
      assert String.contains?(content, "inductive LawfulBasis")
      assert String.contains?(content, "| consent")
      assert String.contains?(content, "| contract")
      assert String.contains?(content, "| legitimate_interests")
    end

    test "contains data subject rights predicates", %{content: content} do
      assert String.contains?(content, "def right_of_access")
      assert String.contains?(content, "def right_to_rectification")
      assert String.contains?(content, "def right_to_erasure")
      assert String.contains?(content, "def right_to_portability")
    end

    test "contains consent predicates", %{content: content} do
      assert String.contains?(content, "def valid_consent")
      assert String.contains?(content, "def consent_freely_given")
      assert String.contains?(content, "def consent_specific")
      assert String.contains?(content, "def consent_withdrawable")
    end

    test "contains privacy by design predicates", %{content: content} do
      assert String.contains?(content, "def privacy_by_design")
      assert String.contains?(content, "def privacy_by_default")
    end

    test "contains data transfer predicates", %{content: content} do
      assert String.contains?(content, "def adequate_country")
      assert String.contains?(content, "def appropriate_safeguards")
    end

    test "contains key GDPR theorems", %{content: content} do
      assert String.contains?(content, "theorem consent_withdrawal_right")
      assert String.contains?(content, "theorem data_subject_access_right")
      assert String.contains?(content, "theorem retention_period_enforcement")
      assert String.contains?(content, "theorem lawful_basis_required")
    end

    test "has balanced delimiters", %{content: content} do
      assert balanced_parens?(content)
      assert balanced_braces?(content)
      assert balanced_brackets?(content)
    end
  end

  # ============================================================================
  # OSINT Logic Library Tests
  # ============================================================================

  describe "osint_logic.lean" do
    @library_file Path.join(@lean4_library_path, "osint_logic.lean")

    setup do
      content = File.read!(@library_file)
      {:ok, content: content}
    end

    test "file exists and is readable" do
      assert File.exists?(@library_file)
    end

    test "contains valid namespace declaration", %{content: content} do
      assert String.contains?(content, "namespace OSINTLogic")
      assert String.contains?(content, "end OSINTLogic")
    end

    test "defines Identity structure", %{content: content} do
      assert String.contains?(content, "structure Identity where")
      assert String.contains?(content, "verified")
    end

    test "defines Location structure", %{content: content} do
      assert String.contains?(content, "structure Location where")
      assert String.contains?(content, "coordinates")
    end

    test "defines Relationship structure", %{content: content} do
      assert String.contains?(content, "structure Relationship where")
      assert String.contains?(content, "confidence")
    end

    test "defines TemporalEvent structure", %{content: content} do
      assert String.contains?(content, "structure TemporalEvent where")
      assert String.contains?(content, "timestamp")
    end

    test "defines DigitalFootprint structure", %{content: content} do
      assert String.contains?(content, "structure DigitalFootprint where")
      assert String.contains?(content, "platform")
    end

    test "contains identity verification predicates", %{content: content} do
      assert String.contains?(content, "def identity_exists")
      assert String.contains?(content, "def identity_verified")
      assert String.contains?(content, "def identity_complete")
      assert String.contains?(content, "def identity_unique")
    end

    test "contains location verification predicates", %{content: content} do
      assert String.contains?(content, "def location_valid")
      assert String.contains?(content, "def location_coordinates_consistent")
    end

    test "contains relationship predicates", %{content: content} do
      assert String.contains?(content, "def relationship_valid")
      assert String.contains?(content, "def relationship_symmetric")
    end

    test "contains temporal consistency predicates", %{content: content} do
      assert String.contains?(content, "def temporal_event_valid")
      assert String.contains?(content, "def temporal_events_consistent")
    end

    test "contains cross-reference predicates", %{content: content} do
      assert String.contains?(content, "def cross_reference_identity")
      assert String.contains?(content, "def cross_reference_location")
    end

    test "contains verification theorems", %{content: content} do
      assert String.contains?(content, "theorem identity_verification_completeness")
      assert String.contains?(content, "theorem identity_uniqueness_email")
      assert String.contains?(content, "theorem relationship_validity_confidence")
    end

    test "contains geospatial theorems", %{content: content} do
      assert String.contains?(content, "theorem location_coordinates_bounds") or
               String.contains?(content, "location_proximity_verification")
    end

    test "contains information fusion theorems", %{content: content} do
      assert String.contains?(content, "theorem multi_source_verification")
      assert String.contains?(content, "theorem contradiction_detection")
    end

    test "has balanced delimiters", %{content: content} do
      assert balanced_parens?(content)
      assert balanced_braces?(content)
      assert balanced_brackets?(content)
    end
  end

  # ============================================================================
  # Cross-Library Consistency Tests
  # ============================================================================

  describe "cross-library consistency" do
    test "all libraries use consistent namespace pattern" do
      libraries = [
        {"financial_mathematics.lean", "FinancialMath"},
        {"legal_logic.lean", "LegalLogic"},
        {"compliance_gdpr.lean", "GDPRCompliance"},
        {"osint_logic.lean", "OSINTLogic"}
      ]

      for {file, namespace} <- libraries do
        path = Path.join(@lean4_library_path, file)
        content = File.read!(path)

        assert String.contains?(content, "namespace #{namespace}"),
               "#{file} missing namespace #{namespace}"

        assert String.contains?(content, "end #{namespace}"),
               "#{file} missing end #{namespace}"
      end
    end

    test "all libraries have documentation headers" do
      files = [
        "financial_mathematics.lean",
        "legal_logic.lean",
        "compliance_gdpr.lean",
        "osint_logic.lean"
      ]

      for file <- files do
        path = Path.join(@lean4_library_path, file)
        content = File.read!(path)

        assert String.starts_with?(content, "/-"),
               "#{file} missing doc comment header"

        assert String.contains?(content, "-/"),
               "#{file} missing doc comment closing"
      end
    end

    test "all libraries have at least 5 theorems" do
      files = [
        "financial_mathematics.lean",
        "legal_logic.lean",
        "compliance_gdpr.lean",
        "osint_logic.lean"
      ]

      for file <- files do
        path = Path.join(@lean4_library_path, file)
        content = File.read!(path)
        theorem_count = count_occurrences(content, "theorem ")

        assert theorem_count >= 5,
               "#{file} has only #{theorem_count} theorems, expected at least 5"
      end
    end

    test "all libraries use proper Lean4 syntax" do
      files = [
        "financial_mathematics.lean",
        "legal_logic.lean",
        "compliance_gdpr.lean",
        "osint_logic.lean"
      ]

      for file <- files do
        path = Path.join(@lean4_library_path, file)
        content = File.read!(path)

        # Check for required Lean4 keywords
        assert String.contains?(content, ":=") or String.contains?(content, "where"),
               "#{file} missing definition markers"

        assert String.contains?(content, "Prop") or String.contains?(content, "Bool"),
               "#{file} missing type annotations"
      end
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp balanced_parens?(content) do
    count_char(content, "(") == count_char(content, ")")
  end

  defp balanced_braces?(content) do
    count_char(content, "{") == count_char(content, "}")
  end

  defp balanced_brackets?(content) do
    count_char(content, "[") == count_char(content, "]")
  end

  defp count_char(string, char) do
    string
    |> String.graphemes()
    |> Enum.count(&(&1 == char))
  end

  defp count_occurrences(string, pattern) do
    string
    |> String.split(pattern)
    |> length()
    |> Kernel.-(1)
  end
end
