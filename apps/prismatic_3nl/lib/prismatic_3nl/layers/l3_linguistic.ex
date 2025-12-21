defmodule Prismatic3NL.Layers.L3Linguistic do
  @moduledoc """
  L3 Linguistic Layer - Language Understanding and Generation.

  The Linguistic Layer provides:
  - Natural language understanding
  - Semantic parsing and analysis
  - Context management
  - Language generation
  - Multi-language support

  ## Architecture

  ```
  Input -> [Tokenizer] -> [Parser] -> [Semantic Analyzer] -> [Generator] -> Output
               |              |              |                    |
               v              v              v                    v
           [Tokens]       [AST]        [Concepts]            [Response]
  ```

  ## Supported Languages

  - English (EN) - Primary
  - Czech (CS) - Full support
  - German (DE) - Full support
  - French (FR) - Full support

  ## Usage

      {:ok, result} = L3Linguistic.process(query, context)
      {:ok, concepts} = L3Linguistic.extract_concepts(text)
      {:ok, response} = L3Linguistic.generate(prompt, context)
  """

  require Logger

  @type query :: String.t() | map()
  @type context :: map()
  @type language :: :en | :cs | :de | :fr
  @type concept :: %{type: atom(), value: term(), confidence: float()}
  @type entity :: %{type: atom(), value: String.t(), start: integer(), stop: integer()}

  # Supported languages
  @supported_languages [:en, :cs, :de, :fr]

  # Stop words by language
  @stop_words %{
    en: ~w(a an the is are was were be been being have has had do does did will would could should may might must shall can),
    cs: ~w(a i v k s z u o na po za od do pro pri po pred pod nad),
    de: ~w(der die das ein eine einer eines einem einen ist sind war waren sein wurde haben hat hatte),
    fr: ~w(le la les un une des est sont etait etaient etre avoir a eu)
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Process a query through the L3 Linguistic layer.

  Performs semantic analysis, concept extraction, and generates linguistic features.
  """
  @spec process(query(), context()) :: {:ok, map()} | {:error, term()}
  def process(query, context \\ %{}) do
    Logger.debug("[L3Linguistic] Processing query: #{inspect(query)}")

    start_time = System.monotonic_time(:microsecond)

    # Detect language
    language = detect_language(query, context)

    # Tokenize and parse
    tokens = tokenize(query, language)
    parsed = parse(tokens, language)

    # Extract concepts and entities (unwrap {:ok, result} tuples)
    {:ok, concepts} = extract_concepts(query, language)
    {:ok, entities} = extract_entities(query, language)

    # Build semantic context
    semantic_context = build_semantic_context(concepts, entities, context)

    # Apply accumulated features from L2
    accumulated = Map.get(context, :accumulated_features, %{})
    enhanced_context = enhance_with_l2_patterns(semantic_context, accumulated)

    # Generate response features
    response_features = generate_response_features(query, enhanced_context)

    duration_us = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(:process_complete, %{duration_us: duration_us}, %{
      language: language,
      concept_count: length(concepts),
      entity_count: length(entities)
    })

    {:ok, %{
      language: language,
      tokens: tokens,
      parsed: parsed,
      concepts: concepts,
      entities: entities,
      context: enhanced_context,
      response_features: response_features,
      confidence: calculate_confidence(concepts, entities),
      metadata: %{
        layer: :l3,
        duration_us: duration_us,
        supported_languages: @supported_languages
      }
    }}
  rescue
    error ->
      Logger.error("[L3Linguistic] Processing error: #{inspect(error)}")
      {:error, {:processing_error, error}}
  end

  @doc """
  Extract concepts from natural language text.
  """
  @spec extract_concepts(String.t(), language()) :: {:ok, [concept()]} | {:error, term()}
  def extract_concepts(text, language \\ :en) when is_binary(text) do
    concepts = do_extract_concepts(text, language)
    {:ok, concepts}
  end

  @doc """
  Extract named entities from text.
  """
  @spec extract_entities(String.t(), language()) :: {:ok, [entity()]} | {:error, term()}
  def extract_entities(text, language \\ :en) when is_binary(text) do
    entities = do_extract_entities(text, language)
    {:ok, entities}
  end

  @doc """
  Detect the language of the given text.
  """
  @spec detect_language(String.t()) :: {:ok, language()} | {:error, term()}
  def detect_language(text) when is_binary(text) do
    language = do_detect_language(text)
    {:ok, language}
  end

  @doc """
  Generate a response based on context.
  """
  @spec generate(String.t(), context()) :: {:ok, String.t()} | {:error, term()}
  def generate(prompt, context \\ %{}) do
    response = do_generate(prompt, context)
    {:ok, response}
  end

  @doc """
  Analyze sentiment of the text.
  """
  @spec analyze_sentiment(String.t(), language()) :: {:ok, map()} | {:error, term()}
  def analyze_sentiment(text, language \\ :en) do
    sentiment = do_analyze_sentiment(text, language)
    {:ok, sentiment}
  end

  @doc """
  Summarize a longer text.
  """
  @spec summarize(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def summarize(text, opts \\ []) do
    max_sentences = Keyword.get(opts, :max_sentences, 3)
    summary = do_summarize(text, max_sentences)
    {:ok, summary}
  end

  # ============================================================================
  # Private Functions - Language Detection
  # ============================================================================

  defp detect_language(query, context) when is_binary(query) do
    explicit_lang = Map.get(context, :language)

    if explicit_lang && explicit_lang in @supported_languages do
      explicit_lang
    else
      {:ok, detected} = detect_language(query)
      detected
    end
  end

  defp detect_language(query, context) when is_map(query) do
    text = Map.get(query, :text, "") || Map.get(query, :content, "") || Jason.encode!(query)
    detect_language(text, context)
  end

  defp detect_language(_query, _context), do: :en

  defp do_detect_language(text) do
    # Simple language detection based on character patterns and common words
    text_lower = String.downcase(text)

    scores =
      @supported_languages
      |> Enum.map(fn lang ->
        score = calculate_language_score(text_lower, lang)
        {lang, score}
      end)
      |> Enum.sort_by(fn {_, score} -> score end, :desc)

    case scores do
      [{lang, _} | _] -> lang
      _ -> :en
    end
  end

  defp calculate_language_score(text, lang) do
    stop_words = Map.get(@stop_words, lang, [])
    words = String.split(text)

    match_count = Enum.count(words, fn w -> w in stop_words end)

    # Add character-based scoring
    char_score =
      case lang do
        :cs -> if String.match?(text, ~r/[zcd]\z|ov|sk|ck|[aeiou]/), do: 0.2, else: 0
        :de -> if String.match?(text, ~r/sch|[aou]u|ung|heit|keit/), do: 0.2, else: 0
        :fr -> if String.match?(text, ~r/tion|ment|que|eux|eau/), do: 0.2, else: 0
        _ -> 0
      end

    match_count / max(length(words), 1) + char_score
  end

  # ============================================================================
  # Private Functions - Tokenization and Parsing
  # ============================================================================

  defp tokenize(query, language) when is_binary(query) do
    query
    |> String.downcase()
    |> String.replace(~r/[^\w\s\p{L}'-]/u, " ")
    |> String.split()
    |> Enum.reject(fn word ->
      stop_words = Map.get(@stop_words, language, [])
      word in stop_words or String.length(word) < 2
    end)
    |> Enum.with_index()
    |> Enum.map(fn {word, idx} ->
      %{token: word, index: idx, type: classify_token(word)}
    end)
  end

  defp tokenize(query, language) when is_map(query) do
    text = Map.get(query, :text, "") || Map.get(query, :content, "") || ""
    tokenize(text, language)
  end

  defp tokenize(_query, _language), do: []

  defp classify_token(word) do
    cond do
      String.match?(word, ~r/^\d+$/) -> :number
      String.match?(word, ~r/^[A-Z]/) -> :proper_noun
      String.match?(word, ~r/(ing|ed|tion|ness|ment)$/) -> :derived
      true -> :word
    end
  end

  defp parse(tokens, _language) do
    # Simple chunking-based parsing
    chunks = chunk_tokens(tokens)

    %{
      tokens: tokens,
      chunks: chunks,
      structure: infer_structure(chunks)
    }
  end

  defp chunk_tokens(tokens) do
    tokens
    |> Enum.chunk_by(fn t -> t.type end)
    |> Enum.map(fn chunk ->
      %{
        type: hd(chunk).type,
        tokens: Enum.map(chunk, & &1.token),
        span: {hd(chunk).index, List.last(chunk).index}
      }
    end)
  end

  defp infer_structure(chunks) do
    chunk_types = Enum.map(chunks, & &1.type)

    cond do
      :proper_noun in chunk_types -> :entity_focused
      :number in chunk_types -> :data_focused
      length(chunks) > 5 -> :complex
      true -> :simple
    end
  end

  # ============================================================================
  # Private Functions - Concept Extraction
  # ============================================================================

  defp do_extract_concepts(text, language) do
    tokens = tokenize(text, language)

    # Extract different types of concepts
    topic_concepts = extract_topic_concepts(tokens)
    action_concepts = extract_action_concepts(tokens)
    attribute_concepts = extract_attribute_concepts(tokens)

    topic_concepts ++ action_concepts ++ attribute_concepts
  end

  defp extract_topic_concepts(tokens) do
    # Nouns and noun phrases as topic concepts
    tokens
    |> Enum.filter(fn t -> t.type in [:word, :proper_noun] end)
    |> Enum.take(5)
    |> Enum.map(fn t ->
      %{
        type: :topic,
        value: t.token,
        confidence: 0.7 + :rand.uniform() * 0.2
      }
    end)
  end

  defp extract_action_concepts(tokens) do
    # Verbs and action words
    action_patterns = ~w(analyze find search get create update delete check verify process)

    tokens
    |> Enum.filter(fn t -> t.token in action_patterns end)
    |> Enum.map(fn t ->
      %{
        type: :action,
        value: t.token,
        confidence: 0.8
      }
    end)
  end

  defp extract_attribute_concepts(tokens) do
    # Adjectives and qualifiers
    tokens
    |> Enum.filter(fn t -> String.match?(t.token, ~r/(able|ible|ful|less|ive|ous)$/) end)
    |> Enum.map(fn t ->
      %{
        type: :attribute,
        value: t.token,
        confidence: 0.6
      }
    end)
  end

  # ============================================================================
  # Private Functions - Entity Extraction
  # ============================================================================

  defp do_extract_entities(text, _language) do
    entities = []

    # Extract different entity types
    entities = entities ++ extract_person_entities(text)
    entities = entities ++ extract_location_entities(text)
    entities = entities ++ extract_organization_entities(text)
    entities = entities ++ extract_date_entities(text)
    entities = entities ++ extract_number_entities(text)

    entities
  end

  defp extract_person_entities(text) do
    # Simple person name pattern (capitalized words)
    ~r/\b([A-Z][a-z]+(?:\s+[A-Z][a-z]+)+)\b/
    |> Regex.scan(text, return: :index)
    |> Enum.map(fn [{start, len} | _] ->
      %{
        type: :person,
        value: String.slice(text, start, len),
        start: start,
        stop: start + len
      }
    end)
  end

  defp extract_location_entities(text) do
    # Common location indicators
    location_patterns = ~r/\b(in|at|from|to)\s+([A-Z][a-z]+(?:\s+[A-Z][a-z]+)*)\b/

    location_patterns
    |> Regex.scan(text, return: :index)
    |> Enum.flat_map(fn matches ->
      case matches do
        [_, _, {start, len}] ->
          [%{
            type: :location,
            value: String.slice(text, start, len),
            start: start,
            stop: start + len
          }]

        _ ->
          []
      end
    end)
  end

  defp extract_organization_entities(text) do
    # Organization suffixes
    org_pattern = ~r/\b([A-Z][a-z]+(?:\s+[A-Z][a-z]+)*)\s+(Inc|Corp|LLC|Ltd|Company|Organization|Foundation)\b/

    org_pattern
    |> Regex.scan(text)
    |> Enum.map(fn [full | _] ->
      case :binary.match(text, full) do
        {start, len} ->
          %{
            type: :organization,
            value: full,
            start: start,
            stop: start + len
          }

        :nomatch ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_date_entities(text) do
    date_patterns = [
      ~r/\b(\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4})\b/,
      ~r/\b(January|February|March|April|May|June|July|August|September|October|November|December)\s+\d{1,2},?\s+\d{4}\b/i,
      ~r/\b(\d{4}[\/\-]\d{2}[\/\-]\d{2})\b/
    ]

    date_patterns
    |> Enum.flat_map(fn pattern ->
      pattern
      |> Regex.scan(text, return: :index)
      |> Enum.map(fn [{start, len} | _] ->
        %{
          type: :date,
          value: String.slice(text, start, len),
          start: start,
          stop: start + len
        }
      end)
    end)
  end

  defp extract_number_entities(text) do
    ~r/\b(\d+(?:\.\d+)?(?:\s*(?:percent|%|dollars|\$|euros))?)\b/i
    |> Regex.scan(text, return: :index)
    |> Enum.map(fn [{start, len} | _] ->
      %{
        type: :number,
        value: String.slice(text, start, len),
        start: start,
        stop: start + len
      }
    end)
  end

  # ============================================================================
  # Private Functions - Context and Response Generation
  # ============================================================================

  defp build_semantic_context(concepts, entities, context) do
    %{
      concepts: concepts,
      entities: entities,
      topic: infer_topic(concepts),
      intent: infer_intent(concepts, entities),
      previous_context: Map.get(context, :previous_context, %{}),
      domain: Map.get(context, :domain, :general)
    }
  end

  defp enhance_with_l2_patterns(semantic_context, accumulated) do
    patterns = Map.get(accumulated, :patterns, [])
    embeddings = Map.get(accumulated, :embeddings, nil)

    case {patterns, embeddings} do
      {[], nil} ->
        semantic_context

      _ ->
        Map.merge(semantic_context, %{
          pattern_hints: patterns,
          embedding_context: if(embeddings, do: :available, else: :none)
        })
    end
  end

  defp infer_topic(concepts) do
    topic_concepts = Enum.filter(concepts, fn c -> c.type == :topic end)

    case topic_concepts do
      [] ->
        :unknown

      _ ->
        best = Enum.max_by(topic_concepts, & &1.confidence)
        best.value
    end
  end

  defp infer_intent(concepts, _entities) do
    action_concepts = Enum.filter(concepts, fn c -> c.type == :action end)

    case action_concepts do
      [] ->
        :query

      [action | _] ->
        case action.value do
          v when v in ~w(create add new) -> :create
          v when v in ~w(update modify change) -> :update
          v when v in ~w(delete remove) -> :delete
          v when v in ~w(find search get) -> :query
          v when v in ~w(analyze check verify) -> :analyze
          _ -> :query
        end
    end
  end

  defp generate_response_features(query, context) do
    %{
      query_type: infer_query_type(query),
      response_format: suggest_response_format(context),
      tone: suggest_tone(context),
      detail_level: suggest_detail_level(query)
    }
  end

  defp infer_query_type(query) when is_binary(query) do
    cond do
      String.contains?(query, "?") -> :question
      String.match?(query, ~r/^(please|can you|would you)/i) -> :request
      String.match?(query, ~r/^(tell|show|explain)/i) -> :command
      true -> :statement
    end
  end

  defp infer_query_type(_), do: :statement

  defp suggest_response_format(context) do
    intent = Map.get(context, :intent, :query)

    case intent do
      :query -> :text
      :analyze -> :structured
      :create -> :confirmation
      :update -> :confirmation
      :delete -> :confirmation
      _ -> :text
    end
  end

  defp suggest_tone(context) do
    domain = Map.get(context, :domain, :general)

    case domain do
      :technical -> :formal
      :casual -> :friendly
      :business -> :professional
      _ -> :neutral
    end
  end

  defp suggest_detail_level(query) when is_binary(query) do
    word_count = query |> String.split() |> length()

    cond do
      word_count > 50 -> :comprehensive
      word_count > 20 -> :detailed
      word_count > 10 -> :standard
      true -> :brief
    end
  end

  defp suggest_detail_level(_), do: :standard

  # ============================================================================
  # Private Functions - Response Generation
  # ============================================================================

  defp do_generate(prompt, context) do
    # Simple template-based generation
    topic = Map.get(context, :topic, "the topic")
    intent = Map.get(context, :intent, :query)

    template =
      case intent do
        :query -> "Based on the analysis of #{topic}, the following information is relevant: #{prompt}"
        :analyze -> "Analysis of #{topic} reveals: #{prompt}"
        :create -> "Successfully created #{topic}."
        :update -> "Successfully updated #{topic}."
        :delete -> "Successfully deleted #{topic}."
        _ -> prompt
      end

    template
  end

  defp do_analyze_sentiment(text, _language) do
    # Simple keyword-based sentiment analysis
    positive_words = ~w(good great excellent amazing wonderful fantastic love like best happy)
    negative_words = ~w(bad terrible awful horrible hate dislike worst sad angry)

    words = text |> String.downcase() |> String.split()

    positive_count = Enum.count(words, fn w -> w in positive_words end)
    negative_count = Enum.count(words, fn w -> w in negative_words end)

    score =
      if positive_count + negative_count > 0 do
        (positive_count - negative_count) / (positive_count + negative_count)
      else
        0.0
      end

    sentiment =
      cond do
        score > 0.3 -> :positive
        score < -0.3 -> :negative
        true -> :neutral
      end

    %{
      sentiment: sentiment,
      score: score,
      positive_count: positive_count,
      negative_count: negative_count
    }
  end

  defp do_summarize(text, max_sentences) do
    sentences =
      text
      |> String.split(~r/[.!?]+/)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(fn s -> String.length(s) < 10 end)

    sentences
    |> score_sentences()
    |> Enum.take(max_sentences)
    |> Enum.join(". ")
    |> Kernel.<>(".")
  end

  defp score_sentences(sentences) do
    # Score by position and length
    sentences
    |> Enum.with_index()
    |> Enum.map(fn {s, idx} ->
      position_score = 1.0 / (idx + 1)
      length_score = min(String.length(s) / 100, 1.0)
      {s, position_score + length_score}
    end)
    |> Enum.sort_by(fn {_, score} -> score end, :desc)
    |> Enum.map(fn {s, _} -> s end)
  end

  defp calculate_confidence(concepts, entities) do
    concept_conf =
      case concepts do
        [] ->
          0.5

        _ ->
          Enum.sum(Enum.map(concepts, & &1.confidence)) / length(concepts)
      end

    entity_conf =
      case entities do
        [] ->
          0.5

        _ ->
          min(length(entities) * 0.1, 0.5) + 0.5
      end

    (concept_conf + entity_conf) / 2
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_3nl, :l3_linguistic, event],
      Map.merge(measurements, %{system_time: System.system_time(:millisecond)}),
      metadata
    )
  end
end
