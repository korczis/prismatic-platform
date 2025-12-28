defmodule PrismaticCzechAutocrawler.L1Pattern.LanguageProcessor do
  @moduledoc """
  L1 Czech Language Processing for Czech Registry Autocrawler.

  Provides specialized Czech language processing capabilities for business registry data.
  Handles diacritics normalization, language detection, entity extraction, and
  Czech-specific text analysis patterns.

  ## Features

  - Czech diacritics normalization and handling
  - Language detection and confidence scoring
  - Named entity recognition for Czech business terms
  - Text quality assessment and encoding validation
  - Legal form extraction and normalization
  - Address parsing and standardization
  - Czech-specific stop word filtering

  ## Usage

      {:ok, result} = LanguageProcessor.process_text("Společnost ACME s.r.o.")
      %{
        language: :czech,
        confidence: 0.95,
        entities: [%{type: :legal_form, value: "s.r.o."}],
        normalized: "Společnost ACME s.r.o.",
        has_diacritics: true
      }

  """

  @type processing_result :: %{
          language: atom(),
          confidence: float(),
          entities: [map()],
          normalized: String.t(),
          has_diacritics: boolean(),
          encoding: atom(),
          quality_score: float(),
          word_count: non_neg_integer(),
          char_count: non_neg_integer(),
          features: map()
        }

  @type language_config :: %{
          normalize_diacritics: boolean(),
          extract_entities: boolean(),
          sentiment_analysis: boolean(),
          language_detection: boolean()
        }

  # Czech diacritics mapping
  @czech_diacritics %{
    "á" => "a",
    "č" => "c",
    "ď" => "d",
    "é" => "e",
    "ě" => "e",
    "í" => "i",
    "ň" => "n",
    "ó" => "o",
    "ř" => "r",
    "š" => "s",
    "ť" => "t",
    "ú" => "u",
    "ů" => "u",
    "ý" => "y",
    "ž" => "z",
    "Á" => "A",
    "Č" => "C",
    "Ď" => "D",
    "É" => "E",
    "Ě" => "E",
    "Í" => "I",
    "Ň" => "N",
    "Ó" => "O",
    "Ř" => "R",
    "Š" => "S",
    "Ť" => "T",
    "Ú" => "U",
    "Ů" => "U",
    "Ý" => "Y",
    "Ž" => "Z"
  }

  # Czech legal forms and their variations
  @czech_legal_forms [
    # Limited liability companies
    {"s.r.o.", ["s. r. o.", "spol. s r.o.", "společnost s ručením omezeným"]},
    {"a.s.", ["a. s.", "akciová společnost"]},
    {"v.o.s.", ["v. o. s.", "veřejná obchodní společnost"]},
    {"k.s.", ["k. s.", "komanditní společnost"]},
    {"družstvo", []},
    {"o.p.s.", ["o. p. s.", "obecně prospěšná společnost"]},
    {"se", ["evropská společnost"]},
    {"e.z.s.", ["evropské hospodářské zájmové sdružení"]}
  ]

  # Czech business-related terms
  @czech_business_terms [
    "společnost",
    "firma",
    "podnik",
    "organizace",
    "sdružení",
    "ústav",
    "institut",
    "centrum",
    "agentura",
    "služby",
    "obchod",
    "výroba",
    "technologie",
    "consulting",
    "holding"
  ]

  # Czech stop words for business context
  @czech_stop_words [
    "a",
    "i",
    "o",
    "u",
    "v",
    "z",
    "s",
    "k",
    "na",
    "do",
    "od",
    "po",
    "při",
    "pro",
    "bez",
    "než",
    "aby",
    "když",
    "pokud",
    "který",
    "která",
    "které",
    "tento",
    "tato",
    "toto",
    "jeho",
    "její",
    "jejich"
  ]

  ## Public API

  @spec process_text(String.t()) :: {:ok, processing_result()} | {:error, term()}
  def process_text(text) when is_binary(text) do
    default_config = %{
      normalize_diacritics: true,
      extract_entities: true,
      sentiment_analysis: false,
      language_detection: true
    }

    process_text(text, default_config)
  end

  def process_text(_), do: {:error, :invalid_input}

  @spec process_text(String.t(), language_config()) ::
          {:ok, processing_result()} | {:error, term()}
  def process_text(text, config) when is_binary(text) and is_map(config) do
    try do
      result = %{
        language: detect_language(text),
        confidence: calculate_language_confidence(text),
        entities: if(config.extract_entities, do: extract_entities(text), else: []),
        normalized: if(config.normalize_diacritics, do: normalize_diacritics(text), else: text),
        has_diacritics: has_diacritics?(text),
        encoding: detect_encoding(text),
        quality_score: assess_text_quality(text),
        word_count: count_words(text),
        char_count: String.length(text),
        features: extract_language_features(text)
      }

      {:ok, result}
    rescue
      error ->
        {:error, {:text_processing_failed, error}}
    end
  end

  def process_text(_, _), do: {:error, :invalid_input}

  @spec normalize_diacritics(String.t()) :: String.t()
  def normalize_diacritics(text) when is_binary(text) do
    @czech_diacritics
    |> Enum.reduce(text, fn {accented, base}, acc ->
      String.replace(acc, accented, base)
    end)
  end

  def normalize_diacritics(_), do: ""

  @spec has_diacritics?(String.t()) :: boolean()
  def has_diacritics?(text) when is_binary(text) do
    czech_chars = Map.keys(@czech_diacritics)
    Enum.any?(czech_chars, &String.contains?(text, &1))
  end

  def has_diacritics?(_), do: false

  @spec extract_legal_forms(String.t()) :: [map()]
  def extract_legal_forms(text) when is_binary(text) do
    text_lower = String.downcase(text)

    @czech_legal_forms
    |> Enum.flat_map(fn {canonical, variations} ->
      all_forms = [canonical | variations]

      Enum.filter(all_forms, fn form ->
        String.contains?(text_lower, form)
      end)
      |> Enum.map(fn found_form ->
        %{
          type: :legal_form,
          value: canonical,
          found_as: found_form,
          position: find_position(text_lower, found_form)
        }
      end)
    end)
  end

  def extract_legal_forms(_), do: []

  @spec extract_company_identifiers(String.t()) :: [map()]
  def extract_company_identifiers(text) when is_binary(text) do
    identifiers = []

    # Extract IČO patterns
    ico_matches = Regex.scan(~r/IČO?[:\s]*(\d{8})/i, text)

    ico_identifiers =
      Enum.map(ico_matches, fn [full_match, ico] ->
        %{
          type: :ico,
          value: ico,
          full_match: full_match,
          position: find_position(text, full_match)
        }
      end)

    # Extract DIČ patterns
    dic_matches = Regex.scan(~r/DIČ[:\s]*(CZ\d{8,11})/i, text)

    dic_identifiers =
      Enum.map(dic_matches, fn [full_match, dic] ->
        %{
          type: :dic,
          value: dic,
          full_match: full_match,
          position: find_position(text, full_match)
        }
      end)

    identifiers ++ ico_identifiers ++ dic_identifiers
  end

  def extract_company_identifiers(_), do: []

  @spec standardize_address(String.t()) :: String.t()
  def standardize_address(address) when is_binary(address) do
    address
    |> String.trim()
    # Normalize whitespace
    |> String.replace(~r/\s+/, " ")
    # Standardize postal code format
    |> String.replace(~r/(\d{3})\s*(\d{2})/, "\\1 \\2")
    # Capitalize words properly
    |> standardize_capitalization()
  end

  def standardize_address(_), do: ""

  @spec filter_stop_words(String.t()) :: String.t()
  def filter_stop_words(text) when is_binary(text) do
    text
    |> String.split(~r/\s+/)
    |> Enum.reject(fn word ->
      String.downcase(word) in @czech_stop_words
    end)
    |> Enum.join(" ")
  end

  def filter_stop_words(_), do: ""

  @spec extract_business_terms(String.t()) :: [String.t()]
  def extract_business_terms(text) when is_binary(text) do
    text_lower = String.downcase(text)

    @czech_business_terms
    |> Enum.filter(fn term ->
      String.contains?(text_lower, term)
    end)
  end

  def extract_business_terms(_), do: []

  ## Private Functions

  @spec detect_language(String.t()) :: atom()
  defp detect_language(text) do
    # Simple heuristic-based Czech detection
    czech_indicators = [
      has_diacritics?(text),
      contains_czech_words?(text),
      contains_czech_patterns?(text)
    ]

    czech_score = Enum.count(czech_indicators, & &1) / length(czech_indicators)

    cond do
      czech_score >= 0.5 -> :czech
      has_latin_chars?(text) -> :latin_based
      true -> :unknown
    end
  end

  @spec calculate_language_confidence(String.t()) :: float()
  defp calculate_language_confidence(text) do
    confidence_factors = []

    # Diacritics presence
    diacritics_score = if has_diacritics?(text), do: 0.3, else: 0.0
    confidence_factors = [diacritics_score | confidence_factors]

    # Czech word presence
    czech_words_score = length(extract_business_terms(text)) * 0.1
    confidence_factors = [czech_words_score | confidence_factors]

    # Legal form presence
    legal_forms_score = length(extract_legal_forms(text)) * 0.2
    confidence_factors = [legal_forms_score | confidence_factors]

    # Text length factor (more text = more confidence)
    length_score = min(String.length(text) / 100, 0.3)
    confidence_factors = [length_score | confidence_factors]

    # Character encoding quality
    encoding_score = if valid_utf8?(text), do: 0.1, else: 0.0
    confidence_factors = [encoding_score | confidence_factors]

    # Sum and normalize to 0.0-1.0 range
    total_score = Enum.sum(confidence_factors)
    min(total_score, 1.0)
  end

  @spec extract_entities(String.t()) :: [map()]
  defp extract_entities(text) do
    legal_forms = extract_legal_forms(text)
    identifiers = extract_company_identifiers(text)

    business_terms =
      extract_business_terms(text)
      |> Enum.map(fn term ->
        %{
          type: :business_term,
          value: term,
          position: find_position(String.downcase(text), term)
        }
      end)

    legal_forms ++ identifiers ++ business_terms
  end

  @spec detect_encoding(String.t()) :: atom()
  defp detect_encoding(text) do
    cond do
      valid_utf8?(text) -> :utf8
      String.valid?(text) -> :latin1
      true -> :unknown
    end
  end

  @spec assess_text_quality(String.t()) :: float()
  defp assess_text_quality(text) do
    quality_factors = []

    # Encoding quality
    encoding_score = if valid_utf8?(text), do: 0.3, else: 0.0
    quality_factors = [encoding_score | quality_factors]

    # Length appropriateness (not too short, not too long)
    length = String.length(text)

    length_score =
      cond do
        length == 0 -> 0.0
        length < 5 -> 0.2
        length > 500 -> 0.7
        true -> 1.0
      end

    quality_factors = [length_score * 0.2 | quality_factors]

    # Character diversity (not just repeated characters)
    unique_chars = text |> String.graphemes() |> Enum.uniq() |> length()
    total_chars = String.length(text)

    diversity_score =
      if total_chars > 0 do
        min(unique_chars / total_chars * 2, 1.0) * 0.2
      else
        0.0
      end

    quality_factors = [diversity_score | quality_factors]

    # Word structure (contains proper word boundaries)
    word_boundary_score = if Regex.match?(~r/\w+\s+\w+/, text), do: 0.15, else: 0.05
    quality_factors = [word_boundary_score | quality_factors]

    # Special character balance (not too many special chars)
    special_char_count = Regex.scan(~r/[^\w\s]/, text) |> length()
    special_char_ratio = special_char_count / max(total_chars, 1)
    special_char_score = if special_char_ratio < 0.3, do: 0.15, else: 0.05
    quality_factors = [special_char_score | quality_factors]

    Enum.sum(quality_factors)
  end

  @spec count_words(String.t()) :: non_neg_integer()
  defp count_words(text) do
    text
    |> String.split(~r/\s+/)
    |> Enum.reject(&(&1 == ""))
    |> length()
  end

  @spec extract_language_features(String.t()) :: map()
  defp extract_language_features(text) do
    %{
      has_diacritics: has_diacritics?(text),
      legal_form_count: length(extract_legal_forms(text)),
      business_term_count: length(extract_business_terms(text)),
      identifier_count: length(extract_company_identifiers(text)),
      avg_word_length: calculate_avg_word_length(text),
      capitalization_pattern: analyze_capitalization_pattern(text),
      punctuation_density: calculate_punctuation_density(text),
      numeric_content: has_numeric_content?(text)
    }
  end

  ## Helper Functions

  defp contains_czech_words?(text) do
    text_lower = String.downcase(text)
    match?([_ | _], extract_business_terms(text_lower))
  end

  defp contains_czech_patterns?(text) do
    # Check for common Czech letter combinations
    czech_patterns = [~r/ová/, ~r/ský/, ~r/ček/, ~r/ník/]
    Enum.any?(czech_patterns, &Regex.match?(&1, text))
  end

  defp has_latin_chars?(text) do
    Regex.match?(~r/[a-zA-Z]/, text)
  end

  defp valid_utf8?(text) do
    String.valid?(text) and not String.contains?(text, <<0xFFFD::utf8>>)
  end

  defp find_position(text, pattern) do
    case String.split(text, pattern, parts: 2) do
      [before, _] -> String.length(before)
      _ -> -1
    end
  end

  defp standardize_capitalization(text) do
    text
    |> String.split(" ")
    |> Enum.map(fn word ->
      if String.length(word) > 0 do
        first_char = String.first(word) |> String.upcase()
        rest_chars = String.slice(word, 1..-1//1) |> String.downcase()
        first_char <> rest_chars
      else
        word
      end
    end)
    |> Enum.join(" ")
  end

  defp calculate_avg_word_length(text) do
    words = String.split(text, ~r/\s+/) |> Enum.reject(&(&1 == ""))

    case words do
      [_ | _] ->
        total_length = words |> Enum.map(&String.length/1) |> Enum.sum()
        total_length / length(words)

      [] ->
        0.0
    end
  end

  defp analyze_capitalization_pattern(text) do
    cond do
      String.upcase(text) == text -> :all_caps
      String.downcase(text) == text -> :all_lowercase
      String.capitalize(text) == text -> :title_case
      true -> :mixed_case
    end
  end

  defp calculate_punctuation_density(text) do
    punctuation_count = Regex.scan(~r/[[:punct:]]/, text) |> length()
    total_chars = String.length(text)

    if total_chars > 0 do
      punctuation_count / total_chars
    else
      0.0
    end
  end

  defp has_numeric_content?(text) do
    Regex.match?(~r/\d/, text)
  end
end
