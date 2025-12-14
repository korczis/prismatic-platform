defmodule PrismaticCrawler.LLMValidatorTest do
  use ExUnit.Case, async: true

  alias PrismaticCrawler.LLMValidator

  doctest LLMValidator

  describe "validate_and_enrich/3" do
    test "validates complete data without enrichment" do
      data = %{
        company_name: "ACME Corp s.r.o.",
        ico: "12345678",
        address: "Praha 1, Václavské náměstí 1"
      }

      schema = %{
        company_name: "Company name",
        ico: "Czech company ID",
        address: "Company address"
      }

      {:ok, result} =
        LLMValidator.validate_and_enrich(data, schema, enable_enrichment: false)

      assert result.validated_data == data
      assert result.validation_report.completeness == 1.0
      assert Enum.empty?(result.validation_report.fields_enriched)
    end

    test "identifies incomplete data" do
      data = %{
        company_name: "ACME Corp s.r.o.",
        ico: nil,
        address: ""
      }

      schema = %{
        company_name: "Company name",
        ico: "Czech company ID",
        address: "Company address"
      }

      {:ok, result} =
        LLMValidator.validate_and_enrich(data, schema, enable_enrichment: false)

      # Only 1 of 3 fields is complete
      assert result.validation_report.completeness < 0.4
    end

    test "respects required fields option" do
      data = %{
        company_name: "ACME",
        ico: nil
      }

      schema = %{
        company_name: "Company name",
        ico: "Company ID",
        optional_field: "Optional"
      }

      {:ok, result} =
        LLMValidator.validate_and_enrich(data, schema,
          required_fields: [:company_name, :ico],
          enable_enrichment: false
        )

      # 1 of 2 required fields present
      assert result.validation_report.completeness == 0.5
    end

    @tag :skip
    test "enriches missing fields with LLM" do
      data = %{
        company_name: "ACME Corp s.r.o.",
        ico: nil,
        address: nil
      }

      schema = %{
        company_name: "Company name",
        ico: "Czech company ID (IČO)",
        address: "Company address"
      }

      {:ok, result} = LLMValidator.validate_and_enrich(data, schema, enable_enrichment: true)

      # Should have enriched missing fields
      assert !Enum.empty?(result.validation_report.fields_enriched)
      assert result.validated_data.company_name == "ACME Corp s.r.o."
      # LLM might have enriched these fields
      # assert result.validated_data.ico != nil
      # assert result.validated_data.address != nil
    end
  end

  describe "is_valid?/3" do
    test "returns true for complete data" do
      data = %{
        company_name: "ACME",
        ico: "12345678"
      }

      schema = %{
        company_name: "Company",
        ico: "IČO"
      }

      assert LLMValidator.is_valid?(data, schema)
    end

    test "returns false for incomplete data" do
      data = %{
        company_name: "ACME",
        ico: nil
      }

      schema = %{
        company_name: "Company",
        ico: "IČO"
      }

      refute LLMValidator.is_valid?(data, schema)
    end

    test "respects required_fields option" do
      data = %{
        company_name: "ACME",
        ico: nil,
        optional: "value"
      }

      schema = %{
        company_name: "Company",
        ico: "IČO",
        optional: "Optional field"
      }

      # Only require company_name
      assert LLMValidator.is_valid?(data, schema, required_fields: [:company_name])

      # Require both company_name and ico
      refute LLMValidator.is_valid?(data, schema, required_fields: [:company_name, :ico])
    end
  end

  describe "validation report" do
    test "includes completeness score" do
      data = %{
        field1: "value",
        field2: nil,
        field3: "value"
      }

      schema = %{
        field1: "Field 1",
        field2: "Field 2",
        field3: "Field 3"
      }

      {:ok, result} =
        LLMValidator.validate_and_enrich(data, schema, enable_enrichment: false)

      # 2 of 3 fields present
      assert_in_delta result.validation_report.completeness, 0.67, 0.01
    end

    test "includes consistency score" do
      data = %{
        company_name: "Valid Company Name",
        ico: "12345678",
        address: "Praha 1, Street 123"
      }

      schema = %{
        company_name: "Company",
        ico: "IČO",
        address: "Address"
      }

      {:ok, result} =
        LLMValidator.validate_and_enrich(data, schema, enable_enrichment: false)

      # Should have high consistency for valid Czech data
      assert result.validation_report.consistency > 0.8
    end

    test "identifies anomalies in data" do
      data = %{
        company_name: "Test Example XXX",
        # Suspicious name
        ico: "123",
        # Invalid IČO format
        address: "Praha"
      }

      schema = %{
        company_name: "Company",
        ico: "IČO",
        address: "Address"
      }

      {:ok, result} =
        LLMValidator.validate_and_enrich(data, schema, enable_enrichment: false)

      # Should identify anomalies
      assert !Enum.empty?(result.validation_report.anomalies)
    end
  end

  describe "field confidence scoring" do
    test "assigns confidence scores to fields" do
      data = %{
        company_name: "ACME Corp",
        ico: "12345678"
      }

      schema = %{
        company_name: "Company",
        ico: "IČO"
      }

      {:ok, result} =
        LLMValidator.validate_and_enrich(data, schema, enable_enrichment: false)

      assert Map.has_key?(result.field_confidence, :company_name)
      assert Map.has_key?(result.field_confidence, :ico)
      assert result.field_confidence.company_name > 0.0
      assert result.field_confidence.ico > 0.0
    end

    test "lower confidence for empty fields" do
      data = %{
        company_name: "ACME",
        ico: nil
      }

      schema = %{
        company_name: "Company",
        ico: "IČO"
      }

      {:ok, result} =
        LLMValidator.validate_and_enrich(data, schema, enable_enrichment: false)

      assert result.field_confidence.company_name > result.field_confidence.ico
      assert result.field_confidence.ico == 0.0
    end
  end

  describe "telemetry events" do
    test "emits validation events" do
      test_pid = self()

      :telemetry.attach_many(
        "llm-validator-test",
        [
          [:prismatic_crawler, :llm_validation, :start],
          [:prismatic_crawler, :llm_validation, :stop]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      data = %{field: "value"}
      schema = %{field: "Field"}

      {:ok, _result} =
        LLMValidator.validate_and_enrich(data, schema, enable_enrichment: false)

      assert_receive {:telemetry_event, [:prismatic_crawler, :llm_validation, :start], _, _}
      assert_receive {:telemetry_event, [:prismatic_crawler, :llm_validation, :stop], _, _}

      :telemetry.detach("llm-validator-test")
    end
  end

  describe "Czech data validation" do
    test "validates Czech IČO format" do
      valid_data = %{
        ico: "12345678"
      }

      invalid_data = %{
        ico: "123"
      }

      schema = %{ico: "IČO"}

      {:ok, valid_result} =
        LLMValidator.validate_and_enrich(valid_data, schema, enable_enrichment: false)

      {:ok, invalid_result} =
        LLMValidator.validate_and_enrich(invalid_data, schema, enable_enrichment: false)

      # Valid IČO should have higher consistency
      assert valid_result.validation_report.consistency >
               invalid_result.validation_report.consistency
    end

    test "validates Czech address format" do
      valid_data = %{
        address: "Praha 1, Václavské náměstí 1"
      }

      invalid_data = %{
        address: "XYZ"
      }

      schema = %{address: "Address"}

      {:ok, valid_result} =
        LLMValidator.validate_and_enrich(valid_data, schema, enable_enrichment: false)

      {:ok, invalid_result} =
        LLMValidator.validate_and_enrich(invalid_data, schema, enable_enrichment: false)

      assert valid_result.validation_report.consistency >
               invalid_result.validation_report.consistency
    end
  end
end
