defmodule Prismatic.AutoCrawler.ML.CzechNLPService do
  @moduledoc """
  Czech Natural Language Processing Service for AutoCrawler.

  Provides advanced Czech-specific text processing capabilities:
  - Text normalization and diacritics handling
  - Company name extraction and normalization
  - Czech entity recognition (IČO, DIČ, dates, addresses)
  - Text quality and completeness assessment
  - Business-relevant keyword extraction
  - Czech legal terminology detection

  ## Architecture

  The service uses a combination of:
  - Rule-based pattern matching for structured entities
  - Statistical methods for text quality assessment
  - Nx tensors for vectorization and similarity computation

  ## Usage

      alias Prismatic.AutoCrawler.ML.CzechNLPService, as: NLP

      # Start the service
      {:ok, _pid} = NLP.start_link()

      # Normalize Czech text
      {:ok, normalized} = NLP.normalize_text("Společnost s.r.o.")

      # Extract entities
      {:ok, entities} = NLP.extract_entities("IČO: 25596641, sídlo Praha")

      # Assess text quality
      {:ok, quality} = NLP.assess_text_quality("Complete company description...")

  """

  use GenServer

  require Logger

  @type entity_type ::
          :ico | :dic | :date | :address | :company_name | :person_name | :phone | :email
  @type entity :: %{
          type: entity_type(),
          value: String.t(),
          confidence: float(),
          position: {integer(), integer()}
        }
  @type quality_score :: %{
          completeness: float(),
          validity: float(),
          consistency: float(),
          overall: float()
        }

  # Czech diacritics mappings
  @diacritics_map %{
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

  # Czech legal forms
  @legal_forms [
    {"s.r.o.", "společnost s ručením omezeným"},
    {"a.s.", "akciová společnost"},
    {"v.o.s.", "veřejná obchodní společnost"},
    {"k.s.", "komanditní společnost"},
    {"s.p.", "státní podnik"},
    {"o.p.s.", "obecně prospěšná společnost"},
    {"z.s.", "zapsaný spolek"},
    {"s.v.j.", "společenství vlastníků jednotek"},
    {"z.ú.", "zapsaný ústav"}
  ]

  # Czech stopwords
  @stopwords MapSet.new([
               "a",
               "aby",
               "aj",
               "ale",
               "ani",
               "ano",
               "asi",
               "až",
               "bez",
               "bude",
               "budem",
               "budeš",
               "by",
               "byl",
               "byla",
               "byli",
               "bylo",
               "být",
               "co",
               "což",
               "cz",
               "či",
               "další",
               "do",
               "ho",
               "i",
               "jak",
               "jako",
               "je",
               "jeho",
               "její",
               "jen",
               "jenž",
               "již",
               "jsem",
               "jsi",
               "jsme",
               "jsou",
               "jste",
               "k",
               "kam",
               "kde",
               "kdo",
               "když",
               "ke",
               "která",
               "které",
               "který",
               "kvůli",
               "má",
               "mají",
               "máme",
               "máte",
               "mě",
               "mezi",
               "mí",
               "mít",
               "mně",
               "mnou",
               "moje",
               "můj",
               "musí",
               "my",
               "na",
               "nad",
               "nám",
               "námi",
               "naše",
               "ne",
               "nebo",
               "neboť",
               "něco",
               "něj",
               "není",
               "nám",
               "než",
               "ní",
               "nic",
               "o",
               "od",
               "on",
               "ona",
               "oni",
               "ono",
               "pak",
               "po",
               "pod",
               "podle",
               "pokud",
               "potom",
               "pouze",
               "právě",
               "pro",
               "proč",
               "proto",
               "protože",
               "před",
               "přes",
               "při",
               "s",
               "se",
               "si",
               "sice",
               "svůj",
               "ta",
               "tak",
               "také",
               "tato",
               "te",
               "tedy",
               "ten",
               "tím",
               "tímto",
               "to",
               "toho",
               "tohoto",
               "tom",
               "tomto",
               "tou",
               "tu",
               "tuto",
               "tvůj",
               "ty",
               "tyto",
               "u",
               "už",
               "v",
               "vám",
               "vámi",
               "vaše",
               "váš",
               "ve",
               "více",
               "však",
               "všechen",
               "vy",
               "z",
               "za",
               "zde",
               "ze",
               "že"
             ])

  # Business-relevant keywords
  @business_keywords [
    "podnikání",
    "obchod",
    "firma",
    "společnost",
    "jednatel",
    "ředitel",
    "předseda",
    "člen",
    "představenstvo",
    "dozorčí",
    "rada",
    "majetek",
    "kapitál",
    "výnos",
    "zisk",
    "ztráta",
    "účetní",
    "daňový",
    "závěrka",
    "smlouva",
    "faktura",
    "platba",
    "dluh",
    "pohledávka",
    "závazek",
    "exekuce",
    "insolvence",
    "konkurz",
    "likvidace"
  ]

  # Entity patterns
  @ico_pattern ~r/\b(\d{8})\b/
  @dic_pattern ~r/\bCZ(\d{8,10})\b/i
  @date_pattern ~r/\b(\d{1,2})\.(\d{1,2})\.(\d{4})\b/
  @phone_pattern ~r/(?:\+420\s?)?(\d{3})\s?(\d{3})\s?(\d{3})/
  @email_pattern ~r/\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b/i
  # Reserved for future address parsing
  # @postal_code_pattern ~r/\b(\d{3})\s?(\d{2})\b/

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Normalize Czech text for processing.

  Handles:
  - Diacritics normalization (optional)
  - Whitespace normalization
  - Case normalization (optional)
  - Legal form standardization

  ## Options

    * `:remove_diacritics` - Remove Czech diacritics (default: false)
    * `:lowercase` - Convert to lowercase (default: false)
    * `:normalize_whitespace` - Normalize whitespace (default: true)
    * `:standardize_legal_forms` - Standardize legal forms like s.r.o. (default: true)

  """
  @spec normalize_text(String.t(), keyword()) :: {:ok, String.t()}
  def normalize_text(text, opts \\ []) do
    GenServer.call(__MODULE__, {:normalize_text, text, opts}, 5_000)
  end

  @doc """
  Extract Czech entities from text.

  Returns a list of entities with their types, values, confidence scores,
  and positions in the original text.

  Supported entity types:
  - `:ico` - Business identification number (8 digits)
  - `:dic` - Tax identification number (CZ + 8-10 digits)
  - `:date` - Czech date format (DD.MM.YYYY)
  - `:phone` - Czech phone numbers
  - `:email` - Email addresses
  - `:company_name` - Company names with legal forms
  - `:address` - Czech addresses

  """
  @spec extract_entities(String.t()) :: {:ok, [entity()]}
  def extract_entities(text) do
    GenServer.call(__MODULE__, {:extract_entities, text}, 5_000)
  end

  @doc """
  Validate Czech IČO (business identification number).

  Uses the official Czech modulo-11 checksum algorithm.
  """
  @spec validate_ico(String.t()) :: {:ok, boolean()} | {:error, :invalid_format}
  def validate_ico(ico) do
    GenServer.call(__MODULE__, {:validate_ico, ico}, 5_000)
  end

  @doc """
  Validate Czech DIČ (tax identification number).
  """
  @spec validate_dic(String.t()) :: {:ok, boolean()} | {:error, :invalid_format}
  def validate_dic(dic) do
    GenServer.call(__MODULE__, {:validate_dic, dic}, 5_000)
  end

  @doc """
  Assess text quality for business data extraction.

  Returns quality scores for:
  - Completeness - How complete the information appears
  - Validity - How valid/well-formed the data is
  - Consistency - Internal consistency of the text
  - Overall - Weighted combination

  """
  @spec assess_text_quality(String.t()) :: {:ok, quality_score()}
  def assess_text_quality(text) do
    GenServer.call(__MODULE__, {:assess_text_quality, text}, 5_000)
  end

  @doc """
  Extract business-relevant keywords from Czech text.

  Returns keywords with their frequency and relevance scores.
  """
  @spec extract_keywords(String.t(), keyword()) ::
          {:ok, [%{keyword: String.t(), frequency: integer(), relevance: float()}]}
  def extract_keywords(text, opts \\ []) do
    GenServer.call(__MODULE__, {:extract_keywords, text, opts}, 5_000)
  end

  @doc """
  Normalize a Czech company name.

  Standardizes legal form abbreviations and cleans the name.
  """
  @spec normalize_company_name(String.t()) :: {:ok, String.t()}
  def normalize_company_name(name) do
    GenServer.call(__MODULE__, {:normalize_company_name, name}, 5_000)
  end

  @doc """
  Detect the language of text (Czech vs other).

  Returns confidence score for Czech language detection.
  """
  @spec detect_czech(String.t()) :: {:ok, %{is_czech: boolean(), confidence: float()}}
  def detect_czech(text) do
    GenServer.call(__MODULE__, {:detect_czech, text}, 5_000)
  end

  @doc """
  Tokenize Czech text with proper handling of Czech-specific patterns.
  """
  @spec tokenize(String.t(), keyword()) :: {:ok, [String.t()]}
  def tokenize(text, opts \\ []) do
    GenServer.call(__MODULE__, {:tokenize, text, opts}, 5_000)
  end

  @doc """
  Remove stopwords from tokenized text.
  """
  @spec remove_stopwords([String.t()]) :: {:ok, [String.t()]}
  def remove_stopwords(tokens) do
    GenServer.call(__MODULE__, {:remove_stopwords, tokens}, 5_000)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    Logger.info("Czech NLP Service started")

    state = %{
      cache: %{},
      stats: %{
        normalizations: 0,
        entity_extractions: 0,
        quality_assessments: 0
      }
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:normalize_text, text, opts}, _from, state) do
    result = do_normalize_text(text, opts)
    new_state = update_in(state, [:stats, :normalizations], &(&1 + 1))
    {:reply, {:ok, result}, new_state}
  end

  @impl GenServer
  def handle_call({:extract_entities, text}, _from, state) do
    entities = do_extract_entities(text)
    new_state = update_in(state, [:stats, :entity_extractions], &(&1 + 1))
    {:reply, {:ok, entities}, new_state}
  end

  @impl GenServer
  def handle_call({:validate_ico, ico}, _from, state) do
    result = do_validate_ico(ico)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:validate_dic, dic}, _from, state) do
    result = do_validate_dic(dic)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:assess_text_quality, text}, _from, state) do
    quality = do_assess_text_quality(text)
    new_state = update_in(state, [:stats, :quality_assessments], &(&1 + 1))
    {:reply, {:ok, quality}, new_state}
  end

  @impl GenServer
  def handle_call({:extract_keywords, text, opts}, _from, state) do
    keywords = do_extract_keywords(text, opts)
    {:reply, {:ok, keywords}, state}
  end

  @impl GenServer
  def handle_call({:normalize_company_name, name}, _from, state) do
    normalized = do_normalize_company_name(name)
    {:reply, {:ok, normalized}, state}
  end

  @impl GenServer
  def handle_call({:detect_czech, text}, _from, state) do
    result = do_detect_czech(text)
    {:reply, {:ok, result}, state}
  end

  @impl GenServer
  def handle_call({:tokenize, text, opts}, _from, state) do
    tokens = do_tokenize(text, opts)
    {:reply, {:ok, tokens}, state}
  end

  @impl GenServer
  def handle_call({:remove_stopwords, tokens}, _from, state) do
    filtered = do_remove_stopwords(tokens)
    {:reply, {:ok, filtered}, state}
  end

  ## Private Implementation

  defp do_normalize_text(text, opts) do
    remove_diacritics = Keyword.get(opts, :remove_diacritics, false)
    lowercase = Keyword.get(opts, :lowercase, false)
    normalize_whitespace = Keyword.get(opts, :normalize_whitespace, true)
    standardize_legal = Keyword.get(opts, :standardize_legal_forms, true)

    text
    |> then(fn t -> if normalize_whitespace, do: normalize_whitespace(t), else: t end)
    |> then(fn t -> if standardize_legal, do: standardize_legal_forms(t), else: t end)
    |> then(fn t -> if remove_diacritics, do: remove_czech_diacritics(t), else: t end)
    |> then(fn t -> if lowercase, do: String.downcase(t), else: t end)
  end

  defp normalize_whitespace(text) do
    text
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp remove_czech_diacritics(text) do
    Enum.reduce(@diacritics_map, text, fn {from, to}, acc ->
      String.replace(acc, from, to)
    end)
  end

  defp standardize_legal_forms(text) do
    Enum.reduce(@legal_forms, text, fn {abbrev, _full}, acc ->
      # Standardize variations - only match at word boundaries
      # Convert "s.r.o." to pattern that matches "s. r. o.", "s.r.o", etc.
      _escaped = abbrev |> String.replace(".", "\\.")
      # Create pattern with optional spaces around dots
      spaced = abbrev |> String.replace(".", "\\.\\s?") |> String.trim_trailing("\\s?")
      pattern = Regex.compile!("\\b#{spaced}", "i")
      String.replace(acc, pattern, abbrev)
    end)
  end

  defp do_extract_entities(text) do
    entities = []

    # Extract ICOs
    entities = entities ++ extract_icos(text)

    # Extract DICs
    entities = entities ++ extract_dics(text)

    # Extract dates
    entities = entities ++ extract_dates(text)

    # Extract phones
    entities = entities ++ extract_phones(text)

    # Extract emails
    entities = entities ++ extract_emails(text)

    # Extract company names
    entities = entities ++ extract_company_names(text)

    # Sort by position
    Enum.sort_by(entities, fn e -> elem(e.position, 0) end)
  end

  defp extract_icos(text) do
    @ico_pattern
    |> Regex.scan(text, return: :index)
    |> Enum.map(fn [{start, len} | _] ->
      # Use binary.part since regex returns byte positions, not grapheme positions
      value = :binary.part(text, start, len)

      valid =
        case do_validate_ico(value) do
          {:ok, true} -> 1.0
          _ -> 0.5
        end

      %{
        type: :ico,
        value: value,
        confidence: valid,
        position: {start, start + len}
      }
    end)
  end

  defp extract_dics(text) do
    @dic_pattern
    |> Regex.scan(text, return: :index)
    |> Enum.map(fn [{start, len} | _] ->
      # Use binary.part since regex returns byte positions
      value = :binary.part(text, start, len)

      %{
        type: :dic,
        value: value,
        confidence: 0.9,
        position: {start, start + len}
      }
    end)
  end

  defp extract_dates(text) do
    # Use Regex.scan to get both indices and values
    @date_pattern
    |> Regex.scan(text, return: :index)
    |> Enum.map(fn matches ->
      # First element is full match, rest are capture groups
      {start, len} = List.first(matches)
      # Use binary.part since regex returns byte positions
      value = :binary.part(text, start, len)
      # Validate date
      confidence = validate_date_value(value)

      %{
        type: :date,
        value: value,
        confidence: confidence,
        position: {start, start + len}
      }
    end)
  end

  defp validate_date_value(date_str) do
    case Regex.run(@date_pattern, date_str) do
      [_, day, month, year] ->
        day = String.to_integer(day)
        month = String.to_integer(month)
        year = String.to_integer(year)

        cond do
          month < 1 or month > 12 -> 0.3
          day < 1 or day > 31 -> 0.3
          year < 1900 or year > 2100 -> 0.5
          true -> 0.95
        end

      _ ->
        0.5
    end
  end

  defp extract_phones(text) do
    @phone_pattern
    |> Regex.scan(text, return: :index)
    |> Enum.map(fn [{start, len} | _] ->
      # Use binary.part since regex returns byte positions
      value = :binary.part(text, start, len)

      %{
        type: :phone,
        value: value,
        confidence: 0.85,
        position: {start, start + len}
      }
    end)
  end

  defp extract_emails(text) do
    @email_pattern
    |> Regex.scan(text, return: :index)
    |> Enum.map(fn [{start, len} | _] ->
      # Use binary.part since regex returns byte positions
      value = :binary.part(text, start, len)

      %{
        type: :email,
        value: value,
        confidence: 0.95,
        position: {start, start + len}
      }
    end)
  end

  defp extract_company_names(text) do
    # Look for patterns with legal forms
    @legal_forms
    |> Enum.flat_map(fn {abbrev, _full} ->
      pattern = ~r/([A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][A-Za-záčďéěíňóřšťúůýž\s]+)\s+#{Regex.escape(abbrev)}/u

      Regex.scan(pattern, text, return: :index)
      |> Enum.map(fn [{start, len} | _] ->
        # Use binary.part since regex returns byte positions
        value = :binary.part(text, start, len) |> String.trim()

        %{
          type: :company_name,
          value: value,
          confidence: 0.85,
          position: {start, start + len}
        }
      end)
    end)
  end

  defp do_validate_ico(ico) do
    # Clean the input
    cleaned = String.replace(ico, ~r/\s/, "")

    if Regex.match?(~r/^\d{8}$/, cleaned) do
      digits = cleaned |> String.graphemes() |> Enum.map(&String.to_integer/1)

      # Czech modulo-11 checksum
      weights = [8, 7, 6, 5, 4, 3, 2]

      checksum =
        digits
        |> Enum.take(7)
        |> Enum.zip(weights)
        |> Enum.map(fn {d, w} -> d * w end)
        |> Enum.sum()
        |> rem(11)

      expected =
        case checksum do
          0 -> 1
          1 -> 0
          n -> 11 - n
        end

      {:ok, Enum.at(digits, 7) == expected}
    else
      {:error, :invalid_format}
    end
  end

  defp do_validate_dic(dic) do
    # DIČ is CZ followed by IČO (8 digits) or 9-10 digits for individuals
    cleaned = String.upcase(dic) |> String.replace(~r/\s/, "")

    cond do
      Regex.match?(~r/^CZ\d{8}$/, cleaned) ->
        ico = String.slice(cleaned, 2, 8)
        do_validate_ico(ico)

      Regex.match?(~r/^CZ\d{9,10}$/, cleaned) ->
        # Individual DIČ - just format check
        {:ok, true}

      true ->
        {:error, :invalid_format}
    end
  end

  defp do_assess_text_quality(text) do
    # Completeness: based on presence of expected entities
    entities = do_extract_entities(text)
    entity_types = entities |> Enum.map(& &1.type) |> Enum.uniq()
    completeness = min(Enum.count(entity_types) / 5.0, 1.0)

    # Validity: based on entity confidence scores
    validity =
      if Enum.empty?(entities) do
        0.5
      else
        entities_count = Enum.count(entities)
        entities |> Enum.map(& &1.confidence) |> Enum.sum() |> Kernel./(entities_count)
      end

    # Consistency: based on text structure and patterns
    word_count = text |> String.split(~r/\s+/) |> Enum.count()
    sentence_count = text |> String.split(~r/[.!?]+/) |> Enum.count()
    avg_sentence_length = if sentence_count > 0, do: word_count / sentence_count, else: 0

    consistency =
      cond do
        avg_sentence_length < 3 -> 0.4
        avg_sentence_length > 50 -> 0.5
        avg_sentence_length >= 8 and avg_sentence_length <= 25 -> 0.95
        true -> 0.7
      end

    # Overall weighted score
    overall = completeness * 0.3 + validity * 0.4 + consistency * 0.3

    %{
      completeness: Float.round(completeness, 3),
      validity: Float.round(validity, 3),
      consistency: Float.round(consistency, 3),
      overall: Float.round(overall, 3)
    }
  end

  defp do_extract_keywords(text, opts) do
    max_keywords = Keyword.get(opts, :max_keywords, 20)
    min_frequency = Keyword.get(opts, :min_frequency, 1)

    # Tokenize and clean
    tokens =
      text
      |> do_tokenize([])
      |> do_remove_stopwords()
      |> Enum.filter(&(String.length(&1) > 2))

    # Count frequencies
    frequencies =
      tokens
      |> Enum.frequencies()
      |> Enum.filter(fn {_word, count} -> count >= min_frequency end)

    # Calculate relevance scores
    tokens_count = Enum.count(tokens)

    frequencies
    |> Enum.map(fn {word, count} ->
      relevance = calculate_keyword_relevance(word, count, tokens_count)
      %{keyword: word, frequency: count, relevance: Float.round(relevance, 3)}
    end)
    |> Enum.sort_by(& &1.relevance, :desc)
    |> Enum.take(max_keywords)
  end

  defp calculate_keyword_relevance(word, frequency, total_tokens_count) do
    # TF component
    tf = frequency / max(total_tokens_count, 1)

    # Business relevance bonus
    business_bonus = if String.downcase(word) in @business_keywords, do: 0.5, else: 0.0

    # Length bonus (longer words often more meaningful)
    length_bonus = min(String.length(word) / 15.0, 0.3)

    # Contains numbers (likely identifier)
    number_bonus = if Regex.match?(~r/\d/, word), do: 0.2, else: 0.0

    tf * 10 + business_bonus + length_bonus + number_bonus
  end

  defp do_normalize_company_name(name) do
    name
    |> normalize_whitespace()
    |> standardize_legal_forms()
    |> capitalize_words()
  end

  defp capitalize_words(text) do
    # Legal forms should stay lowercase
    legal_form_abbrevs = Enum.map(@legal_forms, fn {abbrev, _} -> String.downcase(abbrev) end)

    text
    |> String.split(" ")
    |> Enum.map(fn word ->
      lower = String.downcase(word)

      cond do
        # Don't capitalize legal form abbreviations
        lower in legal_form_abbrevs -> lower
        # Capitalize other words starting with letters
        String.match?(word, ~r/^[a-záčďéěíňóřšťúůýž]/i) -> String.capitalize(word)
        true -> word
      end
    end)
    |> Enum.join(" ")
  end

  defp do_detect_czech(text) do
    # Count Czech-specific characters
    czech_chars = Regex.scan(~r/[áčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ]/u, text) |> Enum.count()

    # Count Czech words
    words = do_tokenize(text, [])

    czech_word_count =
      words
      |> Enum.count(fn word ->
        String.downcase(word) in @stopwords or
          Regex.match?(~r/[áčďéěíňóřšťúůýž]/i, word)
      end)

    total_words = Enum.count(words)
    total_chars = String.length(text)

    czech_char_ratio = if total_chars > 0, do: czech_chars / total_chars, else: 0
    czech_word_ratio = if total_words > 0, do: czech_word_count / total_words, else: 0

    confidence = czech_char_ratio * 0.4 + czech_word_ratio * 0.6
    is_czech = confidence > 0.15

    %{is_czech: is_czech, confidence: Float.round(min(confidence * 2, 1.0), 3)}
  end

  defp do_tokenize(text, _opts) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, " ")
    |> String.split(~r/\s+/, trim: true)
  end

  defp do_remove_stopwords(tokens) do
    Enum.reject(tokens, fn token ->
      String.downcase(token) in @stopwords
    end)
  end
end
