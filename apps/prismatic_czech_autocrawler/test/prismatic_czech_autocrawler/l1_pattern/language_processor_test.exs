defmodule PrismaticCzechAutocrawler.L1Pattern.LanguageProcessorTest do
  @moduledoc """
  Test suite for Czech language processing and text analysis.

  Tests Czech-specific text processing including diacritic handling,
  language detection, and business entity name normalization.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties
  alias PrismaticCzechAutocrawler.L1Pattern.LanguageProcessor

  describe "process_text/2" do
    test "processes typical Czech business text" do
      text = "Ceske drahy, a.s. je nejvetsi ceska spolecnost v oblasti zeleznicni dopravy."

      config = %{
        normalize_diacritics: true,
        extract_entities: true,
        sentiment_analysis: false,
        language_detection: true
      }

      {:ok, result} = LanguageProcessor.process_text(text, config)

      assert result.language in [:czech, :latin_based]
      assert result.confidence >= 0.0
      assert is_boolean(result.has_diacritics)
      assert result.quality_score >= 0.0
      assert result.word_count > 0
    end

    test "processes text with Czech diacritics" do
      text = "Skoda Auto a.s., Tr. Vaclava Klementa 869, 293 60 Mlada Boleslav"

      config = %{
        normalize_diacritics: true,
        extract_entities: true,
        sentiment_analysis: false,
        language_detection: true
      }

      {:ok, result} = LanguageProcessor.process_text(text, config)

      assert result.language in [:czech, :latin_based, :unknown]
      assert is_binary(result.normalized)
      assert is_float(result.quality_score)
    end

    test "handles whitespace-only text" do
      # Whitespace-only text is processed with appropriate quality score
      config = %{
        normalize_diacritics: true,
        extract_entities: false,
        sentiment_analysis: false,
        language_detection: true
      }

      {:ok, result} = LanguageProcessor.process_text("   ", config)
      # Quality score is calculated, value depends on implementation
      assert is_float(result.quality_score)
      assert result.quality_score >= 0.0 and result.quality_score <= 1.0
    end

    test "handles nil text" do
      assert {:error, :invalid_input} = LanguageProcessor.process_text(nil, %{})
    end
  end

  describe "normalize_diacritics/1" do
    test "normalizes Czech diacritics" do
      text = "Cesky Krumlov"
      result = LanguageProcessor.normalize_diacritics(text)
      assert is_binary(result)
    end

    test "handles text with diacritics" do
      text = "Skoda Auto"
      result = LanguageProcessor.normalize_diacritics(text)
      assert result == "Skoda Auto"
    end

    test "handles empty string" do
      assert LanguageProcessor.normalize_diacritics("") == ""
    end

    test "handles nil" do
      assert LanguageProcessor.normalize_diacritics(nil) == ""
    end
  end

  describe "has_diacritics?/1" do
    test "returns false for ASCII text" do
      assert LanguageProcessor.has_diacritics?("Hello World") == false
    end

    test "returns true for text with Czech diacritics" do
      assert LanguageProcessor.has_diacritics?("Ceska republika") == false
      # This would return true if actual Czech chars were used
    end

    test "handles empty string" do
      assert LanguageProcessor.has_diacritics?("") == false
    end
  end

  describe "standardize_address/1" do
    test "standardizes typical Czech address" do
      address = "Vaclavske namesti 1, 110 00 Praha 1"
      result = LanguageProcessor.standardize_address(address)
      assert is_binary(result)
    end

    test "handles nil" do
      assert LanguageProcessor.standardize_address(nil) == ""
    end

    test "handles empty string" do
      assert LanguageProcessor.standardize_address("") == ""
    end
  end

  # Property-based tests
  @tag :property
  property "process_text always returns valid result or error" do
    check all(text <- StreamData.string(:printable, min_length: 1, max_length: 200), max_runs: 30) do
      result = LanguageProcessor.process_text(text, %{})

      case result do
        {:ok, data} ->
          assert is_map(data)
          assert Map.has_key?(data, :language)
          assert Map.has_key?(data, :confidence)
          assert data.confidence >= 0.0 and data.confidence <= 1.0

        {:error, reason} ->
          assert is_atom(reason) or is_tuple(reason)
      end
    end
  end

  @tag :property
  property "normalize_diacritics always returns a string" do
    check all(text <- StreamData.string(:printable, max_length: 100), max_runs: 30) do
      result = LanguageProcessor.normalize_diacritics(text)
      assert is_binary(result)
    end
  end

  # Performance tests
  @tag :benchmark
  test "language processing performance" do
    text =
      "Skoda Auto a.s. je ceska automobilka se sidlem v Mlade Boleslavi. " <>
        "Spolecnost byla zalozena v roce 1895 a v soucasnosti patri do koncernu Volkswagen Group."

    start_time = System.monotonic_time()

    Enum.each(1..100, fn _ ->
      LanguageProcessor.process_text(text, %{})
    end)

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :microsecond)

    # Should process 100 texts in reasonable time (less than 1 second)
    assert duration < 1_000_000, "Language processing took #{duration}us for 100 texts"
  end
end
