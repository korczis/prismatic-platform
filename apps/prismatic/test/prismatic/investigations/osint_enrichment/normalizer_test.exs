defmodule Prismatic.Investigations.OsintEnrichment.NormalizerTest do
  @moduledoc """
  Comprehensive tests for OSINT data normalization.

  Tests cover:
  - ISIR data normalization (success and error cases)
  - Text cleaning and format extraction
  - IČO validation with checksum verification
  - Entity consistency validation
  - Error handling and edge cases
  """

  use ExUnit.Case, async: true
  # doctest  Prismatic.Investigations.OsintEnrichment.Normalizer
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.Investigations.OsintEnrichment.Normalizer

  # Test fixtures
  defmodule Fixtures do
    @moduledoc "Test data fixtures for normalization tests"

    def valid_isir_data do
      %{
        case_number: "KSPH 45 INS 12345/2023",
        debtor: "ACME s.r.o.",
        status: "Probíhá",
        court: "Krajský soud v Praze"
      }
    end

    def minimal_isir_data do
      %{
        case_number: "KSPH 45 INS 67890/2024",
        debtor: "Jan Novák",
        status: "Ukončeno",
        court: "Krajský soud v Brně"
      }
    end

    def incomplete_isir_data do
      %{
        case_number: "KSPH 45 INS 99999/2023",
        debtor: "Test Company"
        # Missing status and court
      }
    end

    def company_with_legal_form do
      %{
        case_number: "KSPH 45 INS 11111/2023",
        debtor: "Moderní technologie a.s.",
        status: "Probíhá",
        court: "Krajský soud v Ostravě"
      }
    end

    def company_with_unicode do
      %{
        case_number: "KSPH 45 INS 22222/2023",
        debtor: "Česká společnost s.r.o.",
        status: "Pozastaveno",
        court: "Krajský soud v Hradci Králové"
      }
    end

    def terminated_case do
      %{
        case_number: "KSPH 45 INS 33333/2022",
        debtor: "Ukončená firma v.o.s.",
        status: "Ukončeno",
        court: "Krajský soud v Plzni"
      }
    end
  end

  describe "normalize_isir_entity/3 - SUCCESS cases" do
    test "successfully normalizes valid ISIR data" do
      raw_data = Fixtures.valid_isir_data()
      case_id = "550e8400-e29b-41d4-a716-446655440000"
      source = "isir"

      {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, source, case_id)

      assert normalized.case_id == case_id
      assert normalized.identifier == "KSPH 45 INS 12345/2023"
      assert normalized.name == "ACME s.r.o."
      assert normalized.status == "active"
      assert normalized.source == "isir"

      # Check legal form extraction
      assert normalized.legal_form == %{code: "sro", name: "Společnost s ručením omezeným"}

      # Check metadata
      assert normalized.metadata.court == "Krajský soud v Praze"
      assert normalized.metadata.original_status == "Probíhá"
      assert normalized.metadata.case_type == "insolvency"
      assert normalized.metadata.normalized_at != nil
    end

    test "normalizes minimal data correctly" do
      raw_data = Fixtures.minimal_isir_data()
      case_id = "550e8400-e29b-41d4-a716-446655440001"
      source = "isir"

      {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, source, case_id)

      assert normalized.identifier == "KSPH 45 INS 67890/2024"
      assert normalized.name == "Jan Novák"
      assert normalized.status == "terminated"
      # No legal form in personal name
      assert normalized.legal_form == nil
      assert normalized.source == "isir"
    end

    test "extracts legal forms correctly" do
      raw_data = Fixtures.company_with_legal_form()
      case_id = "550e8400-e29b-41d4-a716-446655440002"

      {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, "isir", case_id)

      assert normalized.legal_form == %{code: "as", name: "Akciová společnost"}
      assert normalized.name == "Moderní technologie a.s."
    end

    test "handles Unicode characters properly" do
      raw_data = Fixtures.company_with_unicode()
      case_id = "550e8400-e29b-41d4-a716-446655440003"

      {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, "isir", case_id)

      assert normalized.name == "Česká společnost s.r.o."
      assert normalized.status == "suspended"
      assert normalized.metadata.court == "Krajský soud v Hradci Králové"
    end

    test "handles all Czech status values" do
      status_mappings = [
        {"Probíhá", "active"},
        {"Ukončeno", "terminated"},
        {"Zrušeno", "cancelled"},
        {"Pozastaveno", "suspended"},
        {"Unknown status", "unknown"}
      ]

      case_id = "550e8400-e29b-41d4-a716-446655440004"

      Enum.each(status_mappings, fn {original_status, expected_status} ->
        raw_data = %{Fixtures.valid_isir_data() | status: original_status}

        {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, "isir", case_id)

        assert normalized.status == expected_status
        assert normalized.metadata.original_status == original_status
      end)
    end
  end

  describe "normalize_isir_entity/3 - ERROR cases" do
    test "fails with missing required fields" do
      incomplete_data = Fixtures.incomplete_isir_data()
      case_id = "550e8400-e29b-41d4-a716-446655440005"

      {:error, :missing_required_fields} =
        Normalizer.normalize_isir_entity(incomplete_data, "isir", case_id)
    end

    test "fails with invalid input type" do
      {:error, :invalid_input} = Normalizer.normalize_isir_entity("not a map", "isir", "case_id")
      {:error, :invalid_input} = Normalizer.normalize_isir_entity(nil, "isir", "case_id")
      {:error, :invalid_input} = Normalizer.normalize_isir_entity([], "isir", "case_id")
    end

    test "handles nil values in required fields" do
      invalid_data = %{
        case_number: nil,
        debtor: "Test Company",
        status: "Probíhá",
        court: "Test Court"
      }

      {:error, :missing_required_fields} =
        Normalizer.normalize_isir_entity(invalid_data, "isir", "case_id")
    end

    test "handles empty string values" do
      invalid_data = %{
        case_number: "",
        debtor: "Test Company",
        status: "Probíhá",
        court: "Test Court"
      }

      case_id = "550e8400-e29b-41d4-a716-446655440006"

      # Should normalize with empty string cleaned to nil
      {:ok, normalized} = Normalizer.normalize_isir_entity(invalid_data, "isir", case_id)
      assert normalized.identifier == nil
    end
  end

  describe "clean_text/1" do
    test "removes HTML entities and normalizes whitespace" do
      assert Normalizer.clean_text("&nbsp;ACME&nbsp;s.r.o.&nbsp;") == "ACME s.r.o."
      assert Normalizer.clean_text("Test&amp;Company") == "Test&Company"
      assert Normalizer.clean_text("&lt;script&gt;") == "<script>"
      assert Normalizer.clean_text("&gt;end&gt;") == ">end>"
    end

    test "normalizes multiple whitespace characters" do
      assert Normalizer.clean_text("  Multiple   spaces  \t\n  ") == "Multiple spaces"
      assert Normalizer.clean_text("\t\nTabbed\n\nText\t") == "Tabbed Text"
    end

    test "handles nil and empty values" do
      assert Normalizer.clean_text(nil) == nil
      assert Normalizer.clean_text("") == nil
      assert Normalizer.clean_text("   ") == nil
      assert Normalizer.clean_text("\t\n\r ") == nil
    end

    test "handles non-string input gracefully" do
      assert Normalizer.clean_text(123) == nil
      assert Normalizer.clean_text([]) == nil
      assert Normalizer.clean_text(%{}) == nil
    end

    test "preserves valid text unchanged" do
      assert Normalizer.clean_text("Normal text") == "Normal text"
      assert Normalizer.clean_text("ACME s.r.o.") == "ACME s.r.o."
    end
  end

  describe "extract_ico/1" do
    test "extracts IČO from formatted strings" do
      # Use valid IČO with correct checksum
      assert {:ok, "25596641"} = Normalizer.extract_ico("ACME s.r.o. (IČO: 25596641)")
      assert {:ok, "25596641"} = Normalizer.extract_ico("Company IČO 25596641")
      assert {:ok, "25596641"} = Normalizer.extract_ico("IČ: 25596641")
    end

    test "validates IČO format (8 digits)" do
      # Use valid IČO with correct checksum (25596641)
      assert {:ok, "25596641"} = Normalizer.extract_ico("25596641")
      # Too short
      assert {:error, :invalid_ico} = Normalizer.extract_ico("1234567")
      # Too long
      assert {:error, :invalid_ico} = Normalizer.extract_ico("123456789")
      # Non-numeric
      assert {:error, :invalid_ico} = Normalizer.extract_ico("abcd1234")
    end

    test "validates Czech IČO checksum" do
      # Valid IČO with correct checksum
      # Real Czech IČO
      assert {:ok, "25596641"} = Normalizer.extract_ico("25596641")

      # Invalid checksum (last digit wrong)
      assert {:error, :invalid_ico} = Normalizer.extract_ico("25596640")
      assert {:error, :invalid_ico} = Normalizer.extract_ico("25596642")
    end

    test "handles nil and invalid input" do
      assert {:error, :invalid_ico} = Normalizer.extract_ico(nil)
      assert {:error, :invalid_ico} = Normalizer.extract_ico("")
      assert {:error, :invalid_ico} = Normalizer.extract_ico("no numbers here")
      assert {:error, :invalid_ico} = Normalizer.extract_ico(123)
    end

    test "extracts from various text patterns" do
      test_cases = [
        {"Text with IČO: 25596641 inside", {:ok, "25596641"}},
        {"IČO 25596641", {:ok, "25596641"}},
        {"ičo: 25596641", {:ok, "25596641"}},
        # Variation
        {"IĆO: 25596641", {:ok, "25596641"}},
        {"Registration 25596641", {:ok, "25596641"}},
        # Should find first valid
        {"Multiple 12345678 and 25596641", {:ok, "25596641"}},
        {"No valid IČO here 1234567", {:error, :invalid_ico}}
      ]

      Enum.each(test_cases, fn {input, expected} ->
        assert Normalizer.extract_ico(input) == expected, "Failed for input: #{input}"
      end)
    end
  end

  describe "validate_entities/2" do
    test "validates consistent entities successfully" do
      entities = [
        %{name: "ACME s.r.o.", status: "active", source: "ares"},
        %{name: "ACME s.r.o.", status: "active", source: "isir"}
      ]

      {:ok, validated} = Normalizer.validate_entities(entities)

      assert length(validated) == 2
      assert Enum.all?(validated, &(&1.consistency_score >= 0.7))
    end

    test "handles single entity" do
      entities = [%{name: "Single Company", status: "active"}]

      {:ok, validated} = Normalizer.validate_entities(entities)

      assert length(validated) == 1
      assert List.first(validated).consistency_score == 1.0
    end

    test "filters out low-confidence entities in strict mode" do
      entities = [
        %{name: "ACME s.r.o.", status: "active"},
        # Inconsistent
        %{name: "Different Company", status: "terminated"}
      ]

      {:error, :validation_failed, details} =
        Normalizer.validate_entities(entities, strict: true, min_confidence: 0.9)

      # Both rejected for low consistency
      assert details.rejected_entities == 2
      assert details.min_confidence == 0.9
    end

    test "handles empty entity list" do
      {:ok, []} = Normalizer.validate_entities([])
    end

    test "handles validation exceptions gracefully" do
      # Invalid entity structure that could cause exceptions
      entities = [%{invalid: :structure}, nil]

      {:error, :validation_failed, %{error: _}} = Normalizer.validate_entities(entities)
    end
  end

  describe "normalize_commercial_entity/3" do
    test "returns not implemented error" do
      {:error, :not_implemented} =
        Normalizer.normalize_commercial_entity(%{}, "commercial", "case_id")
    end
  end

  describe "integration scenarios" do
    test "end-to-end normalization of realistic ISIR data" do
      # Simulate realistic data with HTML artifacts
      raw_data = %{
        case_number: "&nbsp;KSPH 45 INS 54321/2024&nbsp;",
        debtor: "  Česká\t\ninovace   s.r.o.  ",
        status: "Probíhá",
        court: "Krajský&nbsp;soud&nbsp;v&nbsp;Praze"
      }

      case_id = "550e8400-e29b-41d4-a716-446655440007"
      source = "isir"

      {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, source, case_id)

      # Verify cleaning applied correctly
      assert normalized.identifier == "KSPH 45 INS 54321/2024"
      assert normalized.name == "Česká inovace s.r.o."
      assert normalized.metadata.court == "Krajský soud v Praze"

      # Verify legal form extraction
      assert normalized.legal_form.code == "sro"

      # Verify status normalization
      assert normalized.status == "active"

      # Verify metadata structure
      assert normalized.metadata.case_type == "insolvency"
      assert normalized.metadata.normalized_at != nil
    end

    test "handles edge case with multiple legal forms" do
      raw_data = %{
        case_number: "KSPH 45 INS 98765/2024",
        debtor: "Old a.s. merged with New s.r.o.",
        status: "Ukončeno",
        court: "Krajský soud v Brně"
      }

      case_id = "550e8400-e29b-41d4-a716-446655440008"

      {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, "isir", case_id)

      # Should extract first found legal form
      assert normalized.legal_form.code in ["as", "sro"]
    end

    test "preserves all input data in metadata for audit trail" do
      raw_data = Fixtures.valid_isir_data()
      case_id = "550e8400-e29b-41d4-a716-446655440009"

      {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, "isir", case_id)

      # All original values should be preserved in metadata
      assert normalized.metadata.court == raw_data.court
      assert normalized.metadata.original_status == raw_data.status
      assert normalized.metadata.case_type == "insolvency"

      # Timestamp should be recent
      assert DateTime.diff(DateTime.utc_now(), normalized.metadata.normalized_at, :second) < 5
    end
  end

  describe "legal form extraction edge cases" do
    test "handles case-insensitive legal form matching" do
      test_cases = [
        {"Company S.R.O.", "sro"},
        {"Firm s.r.o.", "sro"},
        {"Business A.S.", "as"},
        {"Enterprise a.s.", "as"},
        {"Partnership V.O.S.", "vos"},
        {"Družstvo members", "druzstvo"}
      ]

      Enum.each(test_cases, fn {company_name, expected_code} ->
        raw_data = %{Fixtures.valid_isir_data() | debtor: company_name}
        case_id = "test-case-id"

        {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, "isir", case_id)

        assert normalized.legal_form.code == expected_code,
               "Failed to extract #{expected_code} from #{company_name}"
      end)
    end

    test "handles no legal form in personal names" do
      personal_names = [
        "Jan Novák",
        "Marie Svobodová",
        "Ing. Pavel Dvořák",
        "MUDr. Anna Krásná"
      ]

      Enum.each(personal_names, fn name ->
        raw_data = %{Fixtures.valid_isir_data() | debtor: name}
        case_id = "test-case-id"

        {:ok, normalized} = Normalizer.normalize_isir_entity(raw_data, "isir", case_id)

        assert normalized.legal_form == nil,
               "Should not extract legal form from personal name: #{name}"
      end)
    end
  end
end
