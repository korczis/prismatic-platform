defmodule PrismaticCzechAutocrawler.L1Pattern.LanguageProcessorTest do
  @moduledoc """
  Comprehensive test suite for Czech language processing and text analysis.

  Tests Czech-specific text processing including diacritic handling,
  language detection, and business entity name normalization.
  """

  use ExUnit.Case, async: true
  alias PrismaticCzechAutocrawler.L1Pattern.LanguageProcessor

  describe "process_text/2" do
    test "processes typical Czech business text" do
      text = "České dráhy, a.s. je největší česká společnost v oblasti železniční dopravy."

      context = %{
        entity_type: :business,
        expected_language: :czech
      }

      result = LanguageProcessor.process_text(text, context)

      assert %{
        language: :czech,
        confidence: confidence,
        normalized_text: normalized,
        diacritics: diacritics,
        business_terms: terms,
        quality_score: score
      } = result

      assert confidence >= 0.9
      assert String.contains?(normalized, "české dráhy")
      assert diacritics.count > 0
      assert "a.s." in terms
      assert score >= 0.8
    end

    test "processes mixed Czech-English business text" do
      text = "Microsoft Česká republika s.r.o. poskytuje software a technologie."

      result = LanguageProcessor.process_text(text, %{})

      assert result.language == :mixed
      assert result.confidence >= 0.7
      assert result.languages.czech >= 0.6
      assert result.languages.english >= 0.3
      assert "s.r.o." in result.business_terms
      assert "microsoft" in result.foreign_terms
    end

    test "processes text with legal forms and addresses" do
      text = "Škoda Auto a.s., Tř. Václava Klementa 869, 293 60 Mladá Boleslav"

      result = LanguageProcessor.process_text(text, %{entity_type: :address})

      assert result.language == :czech
      assert result.extracted_info.legal_form == "a.s."
      assert String.contains?(result.extracted_info.address, "Mladá Boleslav")
      assert result.diacritics.contains_specific_chars == true
      assert result.location_indicators.czech_cities == ["Mladá Boleslav"]
    end

    test "handles text with excessive diacritics or formatting" do
      text = "ČČČČŘŘŘŘ ŠŠŠŠ ŽŽŽŽ nesmyslný text s přílišnými diakritiky!!!"

      result = LanguageProcessor.process_text(text, %{})

      assert result.language == :czech
      assert result.confidence < 0.5  # Low confidence due to unusual pattern
      assert result.diacritics.excessive == true
      assert result.quality_score < 0.4
      assert "unusual_diacritic_pattern" in result.warnings
    end

    test "processes empty or invalid text" do
      assert LanguageProcessor.process_text("", %{}) == %{
        language: :unknown,
        confidence: 0.0,
        error: "empty_text"
      }

      assert LanguageProcessor.process_text(nil, %{}) == %{
        language: :unknown,
        confidence: 0.0,
        error: "nil_text"
      }
    end
  end

  describe "detect_language/1" do
    test "detects Czech language from common words" do
      czech_texts = [
        "společnost s ručením omezeným",
        "akciová společnost",
        "obchodní rejstřík",
        "daňové identifikační číslo"
      ]

      for text <- czech_texts do
        result = LanguageProcessor.detect_language(text)
        assert result.language == :czech
        assert result.confidence >= 0.8
      end
    end

    test "detects English language from common words" do
      english_texts = [
        "limited liability company",
        "incorporated business",
        "corporate registration"
      ]

      for text <- english_texts do
        result = LanguageProcessor.detect_language(text)
        assert result.language == :english
        assert result.confidence >= 0.8
      end
    end

    test "detects mixed language content" do
      mixed_text = "Google Czech Republic s.r.o. is a limited liability company"

      result = LanguageProcessor.detect_language(mixed_text)

      assert result.language == :mixed
      assert result.languages.czech > 0.0
      assert result.languages.english > 0.0
    end

    test "returns unknown for unrecognizable text" do
      gibberish = "xkjhfalksjdhf alksdjf alksjdf"

      result = LanguageProcessor.detect_language(gibberish)

      assert result.language == :unknown
      assert result.confidence < 0.3
    end
  end

  describe "analyze_diacritics/1" do
    test "analyzes Czech diacritics correctly" do
      text = "Český Krumlov, Brněnská, Žižkov, Říčany"

      result = LanguageProcessor.analyze_diacritics(text)

      assert %{
        count: count,
        types: types,
        positions: positions,
        density: density,
        contains_specific_chars: true
      } = result

      assert count >= 6  # ý, ě, ň, ž, í, ř, č
      assert :acute in types      # ý, í
      assert :caron in types      # č, ř, ž, ň
      assert :circle in types     # ů (if present)
      assert density > 0.1
      assert length(positions) == count
    end

    test "identifies absence of diacritics" do
      text = "Microsoft Corporation Limited"

      result = LanguageProcessor.analyze_diacritics(text)

      assert result.count == 0
      assert result.types == []
      assert result.density == 0.0
      assert result.contains_specific_chars == false
    end

    test "calculates diacritic density correctly" do
      # Text with known character count and diacritics
      text = "Příliš žluťoučký kůň úpěl ďábelské ódy"  # 9 diacritics in 32 chars (excluding spaces)

      result = LanguageProcessor.analyze_diacritics(text)

      expected_density = result.count / (String.length(String.replace(text, " ", "")))
      assert_in_delta result.density, expected_density, 0.01
    end
  end

  describe "extract_business_terms/1" do
    test "extracts Czech legal forms" do
      text = "Testovací společnost s ručením omezeným (s.r.o.) a Druhá akciová společnost a.s."

      result = LanguageProcessor.extract_business_terms(text)

      assert "s.r.o." in result.legal_forms
      assert "a.s." in result.legal_forms
      assert "společnost s ručením omezeným" in result.full_legal_forms
      assert "akciová společnost" in result.full_legal_forms
    end

    test "extracts business-related keywords" do
      text = "obchodní rejstřík, živnostenský rejstřík, daň z příjmu, DIČ, IČO"

      result = LanguageProcessor.extract_business_terms(text)

      assert "obchodní rejstřík" in result.business_keywords
      assert "živnostenský rejstřík" in result.business_keywords
      assert "DIČ" in result.abbreviations
      assert "IČO" in result.abbreviations
    end

    test "extracts foreign terms in Czech context" do
      text = "Microsoft Corporation, Apple Inc., Google LLC působí v České republice"

      result = LanguageProcessor.extract_business_terms(text)

      assert "Corporation" in result.foreign_terms
      assert "Inc." in result.foreign_legal_forms
      assert "LLC" in result.foreign_legal_forms
    end

    test "handles text without business terms" do
      text = "Obyčejný text bez obchodních termínů a firemních označení"

      result = LanguageProcessor.extract_business_terms(text)

      assert result.legal_forms == []
      assert result.business_keywords == []
      assert result.foreign_terms == []
    end
  end

  describe "normalize_text/2" do
    test "normalizes Czech text with standard options" do
      text = "  PŘÍLIŠ ŽLUŤOUČKÝ   kůň úpěl ďábelské ódy!!!  "

      result = LanguageProcessor.normalize_text(text, %{
        lowercase: true,
        trim: true,
        remove_extra_spaces: true,
        remove_punctuation: true
      })

      assert result == "příliš žluťoučký kůň úpěl ďábelské ódy"
    end

    test "normalizes text without removing diacritics" do
      text = "Škoda Auto a.s."

      result = LanguageProcessor.normalize_text(text, %{
        lowercase: true,
        preserve_diacritics: true
      })

      assert result == "škoda auto a.s."
      assert String.contains?(result, "š")  # Diacritics preserved
    end

    test "removes diacritics when requested" do
      text = "Škoda Auto a.s."

      result = LanguageProcessor.normalize_text(text, %{
        remove_diacritics: true,
        lowercase: true
      })

      assert result == "skoda auto a.s."
      refute String.contains?(result, "š")  # Diacritics removed
    end

    test "preserves legal form formatting" do
      text = "Test Company  s.r.o.  "

      result = LanguageProcessor.normalize_text(text, %{
        preserve_legal_forms: true,
        trim: true,
        remove_extra_spaces: true
      })

      assert result == "Test Company s.r.o."
      assert String.contains?(result, "s.r.o.")
    end
  end

  describe "extract_location_info/1" do
    test "extracts Czech cities and regions" do
      text = "Praha, Brno, Ostrava, Plzeň, České Budějovice"

      result = LanguageProcessor.extract_location_info(text)

      assert "Praha" in result.cities
      assert "Brno" in result.cities
      assert "Ostrava" in result.cities
      assert length(result.cities) >= 4
    end

    test "extracts postal codes" do
      text = "Adresa: Václavské náměstí 1, 110 00 Praha 1, PSČ 602 00"

      result = LanguageProcessor.extract_location_info(text)

      assert "110 00" in result.postal_codes
      assert "602 00" in result.postal_codes
    end

    test "identifies street patterns" do
      text = "Wenceslas Square 1, Karlovo náměstí 32, Křižíkova ulice 68"

      result = LanguageProcessor.extract_location_info(text)

      assert length(result.street_patterns) >= 2
      assert Enum.any?(result.street_patterns, &String.contains?(&1, "náměstí"))
      assert Enum.any?(result.street_patterns, &String.contains?(&1, "ulice"))
    end
  end

  describe "calculate_text_quality/2" do
    test "calculates high quality for well-formed Czech business text" do
      text = "České dráhy, a.s. je přední česká společnost působící v oblasti železniční dopravy."

      context = %{
        expected_language: :czech,
        entity_type: :business
      }

      score = LanguageProcessor.calculate_text_quality(text, context)

      assert score >= 0.8
    end

    test "calculates medium quality for mixed language text" do
      text = "Microsoft Czech s.r.o. provides software solutions"

      context = %{
        expected_language: :czech,
        allow_mixed: true
      }

      score = LanguageProcessor.calculate_text_quality(text, context)

      assert score >= 0.5 and score < 0.8
    end

    test "calculates low quality for poor text" do
      text = "xjkhf   alksjd!!! AAAAAA???"

      score = LanguageProcessor.calculate_text_quality(text, %{})

      assert score < 0.3
    end

    test "penalizes text that doesn't match expected language" do
      english_text = "This is a purely English business text"

      context = %{
        expected_language: :czech,
        allow_mixed: false
      }

      score = LanguageProcessor.calculate_text_quality(english_text, context)

      assert score < 0.4
    end
  end

  # Performance tests
  @tag :benchmark
  test "language processing performance" do
    text = "Škoda Auto a.s. je česká automobilka se sídlem v Mladé Boleslavi. " <>
           "Společnost byla založena v roce 1895 a v současnosti patří do koncernu Volkswagen Group."

    start_time = System.monotonic_time()

    Enum.each(1..1000, fn _ ->
      LanguageProcessor.process_text(text, %{})
    end)

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :microsecond)

    # Should process 1000 texts in reasonable time
    assert duration < 2_000_000, "Language processing took #{duration}μs for 1000 texts"
  end

  # Property-based tests
  @tag :property
  test "language processing properties" do
    import StreamData

    text_generator = string(:printable, min_length: 5, max_length: 200)

    check all text <- text_generator, max_runs: 50 do
      result = LanguageProcessor.process_text(text, %{})

      # Should always return a map with required keys
      assert is_map(result)

      # Language should be a valid atom
      assert result.language in [:czech, :english, :mixed, :unknown]

      # Confidence should be between 0.0 and 1.0
      assert result.confidence >= 0.0 and result.confidence <= 1.0

      # If normalized_text exists, it should be a string
      if Map.has_key?(result, :normalized_text) do
        assert is_binary(result.normalized_text)
      end

      # Quality score should be between 0.0 and 1.0 if present
      if Map.has_key?(result, :quality_score) do
        assert result.quality_score >= 0.0 and result.quality_score <= 1.0
      end
    end
  end

  # Edge cases and error handling
  describe "edge cases" do
    test "handles very long text" do
      long_text = String.duplicate("České dráhy a.s. ", 1000)

      result = LanguageProcessor.process_text(long_text, %{})

      assert result.language == :czech
      assert is_number(result.confidence)
      assert Map.has_key?(result, :truncated) and result.truncated == true
    end

    test "handles text with only punctuation" do
      punct_text = "!@#$%^&*()_+-=[]{}|;':\",./<>?"

      result = LanguageProcessor.process_text(punct_text, %{})

      assert result.language == :unknown
      assert result.confidence <= 0.1
    end

    test "handles text with numbers only" do
      number_text = "123456789 987654321 555444333"

      result = LanguageProcessor.process_text(number_text, %{})

      assert result.language == :unknown
      assert result.quality_score < 0.3
    end

    test "handles mixed scripts (Cyrillic, Latin)" do
      mixed_script = "Škoda Auto а.с. русский текст"

      result = LanguageProcessor.process_text(mixed_script, %{})

      assert result.language == :mixed
      assert "mixed_scripts" in Map.get(result, :warnings, [])
    end
  end
end