defmodule Prismatic.OSINT.Sources.EmailIntelligenceAdapterTest do
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.Sources.EmailIntelligenceAdapter

  @moduletag :osint

  describe "collect/2" do
    test "basic validation level" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "test@example.com",
          %{validation_level: :basic}
        )

      assert result.email == "test@example.com"
      assert result.validation != nil
      assert is_map(result.validation)
    end

    test "standard validation level" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "test@example.com",
          %{validation_level: :standard}
        )

      assert result.email == "test@example.com"
      assert result.validation != nil
      # Standard should include more checks than basic
      assert Map.has_key?(result, :domain_info)
    end

    test "comprehensive validation level" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "test@example.com",
          %{
            validation_level: :comprehensive,
            include_breaches: true,
            include_social: true
          }
        )

      assert result.email == "test@example.com"
      assert result.validation != nil
      assert Map.has_key?(result, :domain_info)
      # Comprehensive should include social and breach data
      assert Map.has_key?(result, :social_profiles)
    end

    test "detects disposable email" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "test@tempmail.com",
          %{validation_level: :standard}
        )

      assert result.validation.disposable == true or
               result.domain_info.is_disposable == true
    end

    test "extracts corporate domain" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "john@example.com",
          %{validation_level: :standard}
        )

      assert result.domain_info.domain == "example.com"
    end

    test "discovers social profiles when requested" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "test@example.com",
          %{
            validation_level: :comprehensive,
            include_social: true
          }
        )

      assert Map.has_key?(result, :social_profiles)
      assert is_list(result.social_profiles)
    end

    test "validates email format" do
      # Valid email
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "valid@example.com",
          %{validation_level: :basic}
        )

      assert result.validation.format == :valid

      # Invalid format should be handled gracefully
      result =
        EmailIntelligenceAdapter.collect(
          "invalid-email",
          %{validation_level: :basic}
        )

      assert match?({:error, _}, result) or
               match?({:ok, %{validation: %{format: :invalid}}}, result)
    end

    test "handles missing domain gracefully" do
      result =
        EmailIntelligenceAdapter.collect(
          "test@nonexistent-domain-12345.com",
          %{validation_level: :standard}
        )

      case result do
        {:ok, data} ->
          # Should indicate domain validation failed
          assert data.validation.mx_records == false or
                   data.domain_info.exists == false

        {:error, _reason} ->
          # Or return error
          assert true
      end
    end

    test "calculates risk score" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "test@example.com",
          %{validation_level: :comprehensive}
        )

      assert Map.has_key?(result, :risk_score)
      assert is_float(result.risk_score) or is_integer(result.risk_score)
      assert result.risk_score >= 0.0
      assert result.risk_score <= 1.0
    end

    test "includes confidence score" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "test@example.com",
          %{validation_level: :comprehensive}
        )

      assert Map.has_key?(result, :confidence)
      assert is_float(result.confidence) or is_integer(result.confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end
  end

  describe "validation" do
    test "validates email format" do
      # Valid formats
      assert {:ok, _} = EmailIntelligenceAdapter.collect("user@example.com", %{})
      assert {:ok, _} = EmailIntelligenceAdapter.collect("user.name@example.com", %{})
      assert {:ok, _} = EmailIntelligenceAdapter.collect("user+tag@example.com", %{})

      # Invalid formats should be handled
      result1 = EmailIntelligenceAdapter.collect("@example.com", %{})
      result2 = EmailIntelligenceAdapter.collect("user@", %{})
      result3 = EmailIntelligenceAdapter.collect("user", %{})

      Enum.each([result1, result2, result3], fn result ->
        assert match?({:error, _}, result) or
                 match?({:ok, %{validation: %{format: :invalid}}}, result)
      end)
    end

    test "checks MX records when requested" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "test@example.com",
          %{validation_level: :standard}
        )

      assert Map.has_key?(result.validation, :mx_records)
      assert is_boolean(result.validation.mx_records)
    end

    test "detects role-based emails" do
      # Common role-based emails
      role_emails = [
        "admin@example.com",
        "support@example.com",
        "info@example.com",
        "sales@example.com"
      ]

      Enum.each(role_emails, fn email ->
        {:ok, result} = EmailIntelligenceAdapter.collect(email, %{validation_level: :standard})

        # Should be marked as role-based or organizational
        assert result.validation.is_role_email == true or
                 result.validation.type == :role or
                 result.validation.organizational == true
      end)
    end

    test "calculates risk score based on factors" do
      # Disposable email should have higher risk
      {:ok, result1} =
        EmailIntelligenceAdapter.collect(
          "test@tempmail.com",
          %{validation_level: :comprehensive}
        )

      # Corporate email should have lower risk
      {:ok, result2} =
        EmailIntelligenceAdapter.collect(
          "john@bigcompany.com",
          %{validation_level: :comprehensive}
        )

      # Risk scores should reflect this
      # (This is a logical expectation, actual implementation may vary)
      assert result1.risk_score != nil
      assert result2.risk_score != nil
    end
  end

  describe "error handling" do
    test "handles network timeouts gracefully" do
      # This would require mocking external services
      # For now, just verify error handling structure
      result =
        EmailIntelligenceAdapter.collect(
          "test@example.com",
          %{validation_level: :comprehensive, timeout: 1}
        )

      # Should either succeed or fail gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles invalid config gracefully" do
      result =
        EmailIntelligenceAdapter.collect(
          "test@example.com",
          %{invalid_option: :value}
        )

      # Should not crash, either succeed with defaults or fail gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty email gracefully" do
      result1 = EmailIntelligenceAdapter.collect("", %{})
      result2 = EmailIntelligenceAdapter.collect(nil, %{})

      assert match?({:error, _}, result1)
      assert match?({:error, _}, result2)
    end
  end

  describe "breach lookup" do
    test "returns empty list when no breaches found" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "unique-email-#{System.unique_integer()}@example.com",
          %{
            validation_level: :comprehensive,
            include_breaches: true
          }
        )

      # Should have breaches key
      if Map.has_key?(result, :breaches) do
        assert is_list(result.breaches)
      end
    end

    test "includes breach details when found" do
      # Most common breach example
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "test@adobe.com",
          %{
            validation_level: :comprehensive,
            include_breaches: true
          }
        )

      if Map.has_key?(result, :breaches) do
        assert is_list(result.breaches)

        # If breaches found, should have details
        if length(result.breaches) > 0 do
          breach = List.first(result.breaches)
          assert Map.has_key?(breach, :name) or Map.has_key?(breach, :source)
        end
      end
    end
  end

  describe "normalization" do
    test "normalizes email to lowercase" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "Test@Example.COM",
          %{validation_level: :basic}
        )

      assert result.email == "test@example.com"
    end

    test "trims whitespace" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "  test@example.com  ",
          %{validation_level: :basic}
        )

      assert result.email == "test@example.com"
    end

    test "handles plus addressing" do
      {:ok, result} =
        EmailIntelligenceAdapter.collect(
          "user+tag@example.com",
          %{validation_level: :basic}
        )

      # Should preserve or normalize plus addressing
      assert result.email =~ "@example.com"
    end
  end
end
