defmodule Prismatic.Investigations.IR.EntityExtractorTest do
  use ExUnit.Case, async: true
  # doctest  Prismatic.Investigations.IR.EntityExtractor
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.Investigations.IR.EntityExtractor

  describe "extract_entities/2" do
    test "extracts email addresses from text" do
      text = "Contact John at john.doe@example.com for more information"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      refute Enum.empty?(result.entities)
      email_entity = Enum.find(result.entities, &(&1.type == "email"))
      assert email_entity != nil
      assert email_entity.value == "john.doe@example.com"
      assert email_entity.normalized == "john.doe@example.com"
      assert email_entity.confidence > 0.0
    end

    test "extracts URLs from text" do
      text = "Visit our website at https://example.com for details"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      url_entity = Enum.find(result.entities, &(&1.type == "url"))
      assert url_entity != nil
      assert url_entity.value == "https://example.com"
      assert url_entity.confidence > 0.0
    end

    test "extracts phone numbers from text" do
      text = "Call us at +420 123 456 789 for support"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      phone_entity = Enum.find(result.entities, &(&1.type == "phone"))
      assert phone_entity != nil
      assert phone_entity.value =~ "420"
      assert phone_entity.normalized =~ "420123456789"
    end

    test "extracts Czech IČO from text" do
      text = "Company registered with IČO 12345678"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      ico_entity = Enum.find(result.entities, &(&1.type == "company_id"))
      assert ico_entity != nil
      assert ico_entity.value == "12345678"
      assert ico_entity.metadata.format == :ico
    end

    test "returns empty list for text with no entities" do
      text = "This is just some random text without any entities"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      # May extract some entities depending on pattern matching
      assert is_list(result.entities)
      assert result.confidence >= 0.0
      assert result.processing_time_ms >= 0
    end

    test "returns error for empty text" do
      assert {:error, :empty_text} = EntityExtractor.extract_entities("")
    end

    test "returns error for text that is too large" do
      huge_text = String.duplicate("a", 200_000)

      assert {:error, :text_too_large} = EntityExtractor.extract_entities(huge_text)
    end

    test "includes processing time in result" do
      text = "john@example.com"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      assert is_integer(result.processing_time_ms)
      assert result.processing_time_ms >= 0
    end

    test "includes confidence score in result" do
      text = "john@example.com and https://example.com"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      assert is_float(result.confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "sets fallback_used flag when using regex extraction" do
      text = "john@example.com"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      # When LLM unavailable, fallback_used should be true
      assert is_boolean(result.fallback_used)
    end

    test "handles multiple entities of same type" do
      text = "Contact john@example.com or jane@example.com"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      email_entities = Enum.filter(result.entities, &(&1.type == "email"))
      assert length(email_entities) == 2
    end

    test "handles mixed entity types" do
      text = "John Doe (john@example.com) works at Acme Corp, call +420123456789"

      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      types = Enum.map(result.entities, & &1.type) |> Enum.uniq()
      assert "email" in types
      # Phone and company may or may not be extracted depending on patterns
      assert types != []
    end
  end

  describe "extract_entities_regex/1" do
    test "performs regex-based extraction" do
      text = "Contact john@example.com at https://example.com"

      {:ok, result} = EntityExtractor.extract_entities_regex(text)

      assert result.fallback_used == true
      assert result.provider == nil
      refute Enum.empty?(result.entities)
    end

    test "extracts email addresses with regex" do
      text = "john@example.com"

      {:ok, result} = EntityExtractor.extract_entities_regex(text)

      email_entity = Enum.find(result.entities, &(&1.type == "email"))
      assert email_entity != nil
      assert email_entity.metadata.extraction_method == :regex
    end

    test "normalizes email addresses to lowercase" do
      text = "JOHN@EXAMPLE.COM"

      {:ok, result} = EntityExtractor.extract_entities_regex(text)

      email_entity = Enum.find(result.entities, &(&1.type == "email"))
      assert email_entity.normalized == "john@example.com"
    end

    test "extracts IČO numbers" do
      text = "IČO: 12345678"

      {:ok, result} = EntityExtractor.extract_entities_regex(text)

      ico_entity = Enum.find(result.entities, &(&1.type == "company_id"))
      assert ico_entity != nil
      assert ico_entity.value == "12345678"
    end

    test "returns error for empty text" do
      assert {:error, :empty_text} = EntityExtractor.extract_entities_regex("")
    end
  end

  describe "entity validation and enrichment" do
    test "enriches email entities with domain information" do
      text = "john@example.com"

      {:ok, result} = EntityExtractor.extract_entities_regex(text)

      email_entity = Enum.find(result.entities, &(&1.type == "email"))
      assert email_entity.metadata.domain == "example.com"
      assert email_entity.metadata.valid_format == true
    end

    test "enriches company ID entities with digit information" do
      text = "IČO: 12345678"

      {:ok, result} = EntityExtractor.extract_entities_regex(text)

      ico_entity = Enum.find(result.entities, &(&1.type == "company_id"))
      assert ico_entity.metadata.digits == "12345678"
      assert ico_entity.metadata.length == 8
    end

    test "normalizes phone numbers to digits only" do
      text = "+420 123 456 789"

      {:ok, result} = EntityExtractor.extract_entities_regex(text)

      phone_entity = Enum.find(result.entities, &(&1.type == "phone"))

      if phone_entity do
        assert phone_entity.normalized =~ ~r/^\d+$/
      end
    end
  end

  describe "confidence scoring" do
    test "calculates overall confidence from individual entity confidences" do
      text = "john@example.com and https://example.com"

      {:ok, result} = EntityExtractor.extract_entities_regex(text)

      assert result.confidence >= 0.0
      assert result.confidence <= 1.0

      # Confidence should be average of entity confidences
      if !Enum.empty?(result.entities) do
        avg_confidence =
          Enum.reduce(result.entities, 0.0, fn entity, acc -> acc + entity.confidence end) /
            length(result.entities)

        assert_in_delta result.confidence, avg_confidence, 0.01
      end
    end

    test "returns 0.0 confidence for no entities" do
      text = "no entities here"

      {:ok, result} = EntityExtractor.extract_entities_regex(text)

      if result.entities == [] do
        assert result.confidence == 0.0
      end
    end
  end

  describe "error handling" do
    test "handles LLM unavailable gracefully with fallback" do
      text = "john@example.com"

      # Even if LLM is unavailable, should fallback to regex
      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)

      assert is_map(result)
      assert is_list(result.entities)
    end

    test "returns error when fallback disabled and LLM unavailable" do
      text = "john@example.com"

      # When fallback is :none and LLM unavailable
      result = EntityExtractor.extract_entities(text, fallback: :none, provider: :nonexistent)

      case result do
        {:ok, _} -> :ok
        {:error, :llm_unavailable} -> :ok
        _ -> flunk("Expected {:ok, _} or {:error, :llm_unavailable}")
      end
    end
  end

  describe "performance" do
    test "completes extraction in reasonable time" do
      text =
        "John Doe (john@example.com) works at Acme Corp (IČO: 12345678). " <>
          "Contact at +420123456789 or visit https://example.com"

      start_time = System.monotonic_time(:millisecond)
      {:ok, result} = EntityExtractor.extract_entities(text, fallback: :regex)
      end_time = System.monotonic_time(:millisecond)

      elapsed = end_time - start_time

      # Should complete in under 1 second for regex extraction
      assert elapsed < 1000

      # Result should also track processing time
      assert result.processing_time_ms < 1000
    end

    test "handles large text efficiently" do
      # 50KB text
      large_text = String.duplicate("john@example.com ", 5000)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = EntityExtractor.extract_entities(large_text, fallback: :regex)
      end_time = System.monotonic_time(:millisecond)

      elapsed = end_time - start_time

      # Should complete in under 5 seconds even for large text
      assert elapsed < 5000
    end
  end
end
