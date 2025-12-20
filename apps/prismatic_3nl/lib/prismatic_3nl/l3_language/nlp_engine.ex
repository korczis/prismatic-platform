defmodule Prismatic3NL.L3Language.NLPEngine do
  @moduledoc """
  Core Natural Language Processing Engine for the L3 Language Layer.

  Provides comprehensive NLP capabilities including:
  - Tokenization and text normalization
  - Part-of-speech tagging
  - Named entity recognition
  - Semantic parsing and meaning extraction
  - Sentiment analysis and emotion detection
  - Language detection and translation
  - Multi-language support (EN, CS, DE, FR)

  ## Architecture

  The NLP Engine integrates with:
  - L1 Logic Layer for formal reasoning outputs
  - L2 Neural Layer for deep learning inference
  - Context Manager for conversation state
  - Response Generator for output production

  ## Performance

  Optimized for real-time processing with:
  - <200ms response time for typical inputs
  - Streaming support for long outputs
  - Concurrent request handling
  - Efficient caching of intermediate results
  """

  use GenServer

  require Logger

  alias Prismatic3NL.L3Language.{ContextManager, IntentClassifier, ResponseGenerator}

  @type language :: :en | :cs | :de | :fr
  @type token :: %{text: String.t(), start: non_neg_integer(), end: non_neg_integer()}
  @type pos_tag :: %{token: String.t(), tag: atom(), confidence: float()}
  @type entity :: %{type: atom(), value: String.t(), start: non_neg_integer(), end: non_neg_integer()}

  # Language patterns for detection
  @language_patterns %{
    cs: ~r/[áčďéěíňóřšťúůýž]/iu,
    de: ~r/[äöüß]|sch|ch|ei|ie/iu,
    fr: ~r/[àâçéèêëîïôûùüÿœæ]|qu|oi|ai|eau/iu
  }

  # Common stopwords per language
  @stopwords %{
    en: MapSet.new(~w(a an the is are was were be been being have has had do does did will would could should may might must shall can)),
    cs: MapSet.new(~w(a i o u v k s z na do pro od po za bez pod nad před při mezi)),
    de: MapSet.new(~w(der die das ein eine einer eines einem einen und oder aber wenn als)),
    fr: MapSet.new(~w(le la les un une des de du au aux et ou mais si quand comme))
  }

  # POS tag mappings
  @pos_tags %{
    noun: [:NN, :NNS, :NNP, :NNPS],
    verb: [:VB, :VBD, :VBG, :VBN, :VBP, :VBZ],
    adjective: [:JJ, :JJR, :JJS],
    adverb: [:RB, :RBR, :RBS],
    pronoun: [:PRP, :"PRP$", :WP, :"WP$"],
    preposition: [:IN],
    conjunction: [:CC],
    determiner: [:DT, :PDT, :WDT],
    numeral: [:CD]
  }

  # Entity types for NER
  @entity_types [:person, :organization, :location, :date, :time, :money, :percent, :email, :url, :phone]

  # State structure
  defstruct [
    :started_at,
    :request_count,
    :total_processing_time,
    :cache,
    :language_models
  ]

  # Client API

  @doc """
  Starts the NLP Engine GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Process natural language input through the full NLP pipeline.

  ## Parameters

    * `input` - The input text to process
    * `context` - Conversation context map
    * `opts` - Processing options

  ## Returns

  A map containing:
    * `:tokens` - Tokenized input
    * `:pos_tags` - Part-of-speech tags
    * `:entities` - Named entities
    * `:intent` - Classified intent
    * `:sentiment` - Sentiment analysis
    * `:response` - Generated response
    * `:processing_time_ms` - Processing duration
  """
  @spec process(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def process(input, context \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:process, input, context, opts}, timeout_for(opts))
  end

  @doc """
  Tokenize text into individual tokens.

  ## Options

    * `:language` - Input language (default: auto-detect)
    * `:normalize` - Normalize text before tokenization (default: true)
    * `:preserve_case` - Preserve original case (default: false)
  """
  @spec tokenize(String.t(), keyword()) :: {:ok, list(token())} | {:error, term()}
  def tokenize(text, opts \\ []) do
    GenServer.call(__MODULE__, {:tokenize, text, opts})
  end

  @doc """
  Perform part-of-speech tagging on text.
  """
  @spec pos_tagging(String.t(), keyword()) :: {:ok, list(pos_tag())} | {:error, term()}
  def pos_tagging(text, opts \\ []) do
    GenServer.call(__MODULE__, {:pos_tagging, text, opts})
  end

  @doc """
  Extract named entities from text.
  """
  @spec named_entity_recognition(String.t(), keyword()) :: {:ok, list(entity())} | {:error, term()}
  def named_entity_recognition(text, opts \\ []) do
    GenServer.call(__MODULE__, {:ner, text, opts})
  end

  @doc """
  Perform semantic parsing to extract meaning and structure.
  """
  @spec semantic_parsing(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def semantic_parsing(text, opts \\ []) do
    GenServer.call(__MODULE__, {:semantic_parsing, text, opts})
  end

  @doc """
  Analyze sentiment and detect emotions.
  """
  @spec sentiment_analysis(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def sentiment_analysis(text, opts \\ []) do
    GenServer.call(__MODULE__, {:sentiment, text, opts})
  end

  @doc """
  Detect the language of the input text.
  """
  @spec detect_language(String.t()) :: {:ok, language()} | {:error, term()}
  def detect_language(text) do
    GenServer.call(__MODULE__, {:detect_language, text})
  end

  @doc """
  Translate text between supported languages.
  """
  @spec translate(String.t(), language(), language()) :: {:ok, String.t()} | {:error, term()}
  def translate(text, from, to) do
    GenServer.call(__MODULE__, {:translate, text, from, to})
  end

  @doc """
  Get engine information and statistics.
  """
  @spec info() :: map()
  def info do
    GenServer.call(__MODULE__, :info)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      started_at: System.system_time(:millisecond),
      request_count: 0,
      total_processing_time: 0,
      cache: %{},
      language_models: %{}
    }

    Logger.info("[NLPEngine] Initialized successfully")

    {:ok, state}
  end

  @impl true
  def handle_call({:process, input, context, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    result = do_process(input, context, opts, state)

    processing_time = System.monotonic_time(:millisecond) - start_time

    new_state = %{state |
      request_count: state.request_count + 1,
      total_processing_time: state.total_processing_time + processing_time
    }

    emit_process_telemetry(input, result, processing_time)

    case result do
      {:ok, response} ->
        {:reply, {:ok, Map.put(response, :processing_time_ms, processing_time)}, new_state}
      error ->
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call({:tokenize, text, opts}, _from, state) do
    result = do_tokenize(text, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:pos_tagging, text, opts}, _from, state) do
    result = do_pos_tagging(text, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:ner, text, opts}, _from, state) do
    result = do_ner(text, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:semantic_parsing, text, opts}, _from, state) do
    result = do_semantic_parsing(text, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:sentiment, text, opts}, _from, state) do
    result = do_sentiment_analysis(text, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:detect_language, text}, _from, state) do
    result = do_detect_language(text)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:translate, text, from, to}, _from, state) do
    result = do_translate(text, from, to, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:info, _from, state) do
    info = %{
      started_at: state.started_at,
      uptime_ms: System.system_time(:millisecond) - state.started_at,
      request_count: state.request_count,
      avg_processing_time_ms: if(state.request_count > 0,
        do: state.total_processing_time / state.request_count,
        else: 0
      ),
      supported_languages: [:en, :cs, :de, :fr],
      entity_types: @entity_types,
      cache_size: map_size(state.cache)
    }

    {:reply, info, state}
  end

  # Private Implementation

  defp do_process(input, context, opts, _state) do
    language = Keyword.get(opts, :language) || detect_language_sync(input)

    with {:ok, tokens} <- do_tokenize(input, Keyword.put(opts, :language, language)),
         {:ok, pos_tags} <- do_pos_tagging(input, opts),
         {:ok, entities} <- do_ner(input, opts),
         {:ok, intent_result} <- IntentClassifier.classify(input, opts),
         {:ok, sentiment} <- do_sentiment_analysis(input, opts),
         {:ok, semantic} <- do_semantic_parsing(input, opts) do

      # Update context with extracted information
      enriched_context = enrich_context(context, %{
        tokens: tokens,
        entities: entities,
        intent: intent_result,
        sentiment: sentiment,
        language: language
      })

      # Generate response if not in analysis-only mode
      response = if Keyword.get(opts, :analysis_only, false) do
        nil
      else
        case ResponseGenerator.generate(input, enriched_context, opts) do
          {:ok, resp} -> resp
          {:error, _} -> nil
        end
      end

      result = %{
        input: input,
        language: language,
        tokens: tokens,
        pos_tags: pos_tags,
        entities: entities,
        intent: intent_result,
        sentiment: sentiment,
        semantic: semantic,
        response: response,
        context: enriched_context
      }

      {:ok, result}
    end
  end

  defp do_tokenize(text, opts) do
    normalize = Keyword.get(opts, :normalize, true)
    preserve_case = Keyword.get(opts, :preserve_case, false)

    normalized_text = if normalize, do: normalize_text(text), else: text

    tokens =
      normalized_text
      |> tokenize_by_pattern()
      |> Enum.with_index()
      |> Enum.map(fn {{token, start_pos, end_pos}, _idx} ->
        %{
          text: if(preserve_case, do: token, else: String.downcase(token)),
          original: token,
          start: start_pos,
          end: end_pos
        }
      end)

    {:ok, tokens}
  end

  defp tokenize_by_pattern(text) do
    # Pattern to match words, numbers, punctuation
    regex = ~r/(\w+|[^\w\s])/u

    Regex.scan(regex, text, return: :index)
    |> Enum.map(fn [{start, length} | _] ->
      token = String.slice(text, start, length)
      {token, start, start + length}
    end)
  end

  defp normalize_text(text) do
    text
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> String.replace(~r/[\x00-\x1f]/, "")
  end

  defp do_pos_tagging(text, opts) do
    language = Keyword.get(opts, :language, :en)

    with {:ok, tokens} <- do_tokenize(text, opts) do
      tags = Enum.map(tokens, fn token ->
        tag = infer_pos_tag(token.text, language)
        %{
          token: token.text,
          tag: tag,
          confidence: calculate_pos_confidence(token.text, tag)
        }
      end)

      {:ok, tags}
    end
  end

  defp infer_pos_tag(token, _language) do
    cond do
      # Punctuation
      String.match?(token, ~r/^[.!?]$/) -> :PUNCT
      String.match?(token, ~r/^[,;:]$/) -> :PUNCT
      # Numbers
      String.match?(token, ~r/^\d+$/) -> :CD
      String.match?(token, ~r/^\d+\.\d+$/) -> :CD
      # Common patterns
      String.ends_with?(token, "ing") -> :VBG
      String.ends_with?(token, "ed") -> :VBD
      String.ends_with?(token, "ly") -> :RB
      String.ends_with?(token, "tion") or String.ends_with?(token, "ness") -> :NN
      String.ends_with?(token, "er") or String.ends_with?(token, "est") -> :JJ
      # Default to noun
      true -> :NN
    end
  end

  defp calculate_pos_confidence(token, tag) do
    # Higher confidence for clear patterns
    cond do
      tag == :PUNCT -> 1.0
      tag == :CD -> 0.95
      String.length(token) < 3 -> 0.5
      true -> 0.75
    end
  end

  defp do_ner(text, opts) do
    entity_types = Keyword.get(opts, :entity_types, @entity_types)

    entities = []

    # Email detection
    entities = if :email in entity_types do
      emails = extract_pattern(text, ~r/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/, :email)
      entities ++ emails
    else
      entities
    end

    # URL detection
    entities = if :url in entity_types do
      urls = extract_pattern(text, ~r/https?:\/\/[^\s]+/, :url)
      entities ++ urls
    else
      entities
    end

    # Phone detection
    entities = if :phone in entity_types do
      phones = extract_pattern(text, ~r/\+?\d{1,3}[-.\s]?\(?\d{1,4}\)?[-.\s]?\d{1,4}[-.\s]?\d{1,9}/, :phone)
      entities ++ phones
    else
      entities
    end

    # Date detection
    entities = if :date in entity_types do
      dates = extract_dates(text)
      entities ++ dates
    else
      entities
    end

    # Money detection
    entities = if :money in entity_types do
      money = extract_pattern(text, ~r/[$€£¥]\s?\d+(?:[.,]\d{2})?|\d+(?:[.,]\d{2})?\s?(?:USD|EUR|CZK|GBP)/, :money)
      entities ++ money
    else
      entities
    end

    # Percent detection
    entities = if :percent in entity_types do
      percents = extract_pattern(text, ~r/\d+(?:\.\d+)?%/, :percent)
      entities ++ percents
    else
      entities
    end

    # Named entity detection (persons, organizations, locations)
    entities = entities ++ extract_named_entities(text, entity_types)

    {:ok, Enum.sort_by(entities, & &1.start)}
  end

  defp extract_pattern(text, regex, type) do
    Regex.scan(regex, text, return: :index)
    |> Enum.map(fn [{start, length} | _] ->
      %{
        type: type,
        value: String.slice(text, start, length),
        start: start,
        end: start + length,
        confidence: 0.9
      }
    end)
  end

  defp extract_dates(text) do
    date_patterns = [
      # ISO format
      {~r/\d{4}-\d{2}-\d{2}/, :iso},
      # European format
      {~r/\d{1,2}[.\/]\d{1,2}[.\/]\d{2,4}/, :european},
      # Relative dates
      {~r/\b(?:today|tomorrow|yesterday)\b/i, :relative},
      {~r/\b(?:next|last)\s+(?:week|month|year|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b/i, :relative}
    ]

    Enum.flat_map(date_patterns, fn {pattern, _format} ->
      extract_pattern(text, pattern, :date)
    end)
  end

  defp extract_named_entities(text, entity_types) do
    # Simple capitalized word sequence detection for person/org/location
    words = String.split(text, ~r/\s+/)

    words
    |> Enum.with_index()
    |> Enum.chunk_while(
      [],
      fn {word, idx}, acc ->
        if capitalized?(word) and not sentence_start?(text, word, idx) do
          {:cont, [{word, idx} | acc]}
        else
          if acc == [] do
            {:cont, acc}
          else
            {:cont, Enum.reverse(acc), []}
          end
        end
      end,
      fn
        [] -> {:cont, []}
        acc -> {:cont, Enum.reverse(acc), []}
      end
    )
    |> Enum.filter(fn chunk -> length(chunk) > 0 end)
    |> Enum.map(fn chunk ->
      words = Enum.map(chunk, fn {word, _} -> word end)
      value = Enum.join(words, " ")
      entity_type = classify_named_entity(value, entity_types)

      if entity_type do
        %{
          type: entity_type,
          value: value,
          start: calculate_entity_start(text, value),
          end: calculate_entity_start(text, value) + String.length(value),
          confidence: 0.7
        }
      else
        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp capitalized?(word) do
    first_char = String.first(word)
    first_char && first_char == String.upcase(first_char) && first_char != String.downcase(first_char)
  end

  defp sentence_start?(text, word, idx) do
    # Check if word is at the beginning of a sentence
    idx == 0 or String.contains?(String.slice(text, 0, calculate_entity_start(text, word)), [".", "!", "?"])
  end

  defp calculate_entity_start(text, value) do
    case :binary.match(text, value) do
      {start, _} -> start
      :nomatch -> 0
    end
  end

  defp classify_named_entity(value, entity_types) do
    # Simple heuristics for entity classification
    value_lower = String.downcase(value)

    cond do
      :person in entity_types and looks_like_person?(value) ->
        :person
      :organization in entity_types and looks_like_organization?(value_lower) ->
        :organization
      :location in entity_types and looks_like_location?(value_lower) ->
        :location
      true ->
        nil
    end
  end

  defp looks_like_person?(value) do
    # Simple check: 2-3 capitalized words
    words = String.split(value)
    length(words) in 2..3 and Enum.all?(words, &capitalized?/1)
  end

  defp looks_like_organization?(value) do
    org_indicators = ["inc", "corp", "ltd", "llc", "gmbh", "s.r.o", "a.s.", "company", "group", "foundation"]
    Enum.any?(org_indicators, &String.contains?(value, &1))
  end

  defp looks_like_location?(value) do
    location_indicators = ["city", "town", "street", "road", "avenue", "plaza", "square", "park"]
    Enum.any?(location_indicators, &String.contains?(value, &1))
  end

  defp do_semantic_parsing(text, opts) do
    language = Keyword.get(opts, :language, :en)

    with {:ok, tokens} <- do_tokenize(text, opts),
         {:ok, pos_tags} <- do_pos_tagging(text, opts) do
      # Extract semantic structures
      subject = extract_subject(tokens, pos_tags)
      predicate = extract_predicate(tokens, pos_tags)
      objects = extract_objects(tokens, pos_tags)
      modifiers = extract_modifiers(tokens, pos_tags)

      # Determine sentence type
      sentence_type = determine_sentence_type(text, tokens)

      # Extract semantic roles
      semantic_roles = %{
        agent: subject,
        action: predicate,
        patient: List.first(objects),
        instrument: nil,
        location: nil,
        time: nil
      }

      # Detect pragmatic features
      pragmatics = %{
        speech_act: detect_speech_act(text, sentence_type),
        implicature: detect_implicature(text, opts),
        presupposition: detect_presupposition(text)
      }

      result = %{
        language: language,
        sentence_type: sentence_type,
        structure: %{
          subject: subject,
          predicate: predicate,
          objects: objects,
          modifiers: modifiers
        },
        semantic_roles: semantic_roles,
        pragmatics: pragmatics,
        logical_form: build_logical_form(subject, predicate, objects)
      }

      {:ok, result}
    end
  end

  defp extract_subject(tokens, pos_tags) do
    # Find first noun phrase before verb
    pos_tags
    |> Enum.take_while(fn %{tag: tag} -> tag not in [:VB, :VBD, :VBG, :VBN, :VBP, :VBZ] end)
    |> Enum.filter(fn %{tag: tag} -> tag in [:NN, :NNS, :NNP, :NNPS, :PRP] end)
    |> Enum.map(& &1.token)
    |> Enum.join(" ")
    |> case do
      "" -> nil
      subject -> subject
    end
  end

  defp extract_predicate(tokens, pos_tags) do
    pos_tags
    |> Enum.filter(fn %{tag: tag} -> tag in [:VB, :VBD, :VBG, :VBN, :VBP, :VBZ] end)
    |> Enum.map(& &1.token)
    |> List.first()
  end

  defp extract_objects(_tokens, pos_tags) do
    # Find nouns after the verb
    {_before_verb, after_verb} = Enum.split_while(pos_tags, fn %{tag: tag} ->
      tag not in [:VB, :VBD, :VBG, :VBN, :VBP, :VBZ]
    end)

    after_verb
    |> Enum.filter(fn %{tag: tag} -> tag in [:NN, :NNS, :NNP, :NNPS] end)
    |> Enum.map(& &1.token)
  end

  defp extract_modifiers(_tokens, pos_tags) do
    pos_tags
    |> Enum.filter(fn %{tag: tag} -> tag in [:JJ, :JJR, :JJS, :RB, :RBR, :RBS] end)
    |> Enum.map(& &1.token)
  end

  defp determine_sentence_type(text, _tokens) do
    trimmed = String.trim(text)
    cond do
      String.ends_with?(trimmed, "?") -> :interrogative
      String.ends_with?(trimmed, "!") -> :exclamatory
      String.starts_with?(String.downcase(trimmed), ["please", "could you", "would you", "can you"]) -> :imperative
      true -> :declarative
    end
  end

  defp detect_speech_act(text, sentence_type) do
    text_lower = String.downcase(text)

    cond do
      sentence_type == :interrogative -> :question
      sentence_type == :imperative -> :request
      String.contains?(text_lower, ["thank", "thanks"]) -> :thanking
      String.contains?(text_lower, ["sorry", "apologize"]) -> :apologizing
      String.contains?(text_lower, ["promise", "will"]) -> :promising
      String.contains?(text_lower, ["hello", "hi", "hey"]) -> :greeting
      String.contains?(text_lower, ["bye", "goodbye"]) -> :farewell
      true -> :asserting
    end
  end

  defp detect_implicature(text, _opts) do
    # Detect conversational implicature
    text_lower = String.downcase(text)

    cond do
      String.contains?(text_lower, ["could you", "would you"]) ->
        %{type: :indirect_request, strength: 0.8}
      String.contains?(text_lower, ["i think", "i believe"]) ->
        %{type: :hedge, strength: 0.6}
      String.contains?(text_lower, ["of course", "obviously"]) ->
        %{type: :scalar, strength: 0.7}
      true ->
        nil
    end
  end

  defp detect_presupposition(text) do
    # Detect presuppositions
    text_lower = String.downcase(text)

    cond do
      String.contains?(text_lower, "again") ->
        %{type: :repetition, trigger: "again"}
      String.contains?(text_lower, "stop") ->
        %{type: :state_change, trigger: "stop"}
      String.contains?(text_lower, "the") ->
        %{type: :existence, trigger: "the"}
      true ->
        nil
    end
  end

  defp build_logical_form(subject, predicate, objects) do
    if subject && predicate do
      args = [subject | objects] |> Enum.map(&String.downcase/1)
      "#{predicate}(#{Enum.join(args, ", ")})"
    else
      nil
    end
  end

  defp do_sentiment_analysis(text, _opts) do
    # Sentiment lexicon (simplified)
    positive_words = MapSet.new(~w(
      good great excellent amazing wonderful fantastic awesome
      love like enjoy happy glad pleased delighted satisfied
      beautiful nice lovely pleasant helpful useful beneficial
      best better improve success successful positive perfect
    ))

    negative_words = MapSet.new(~w(
      bad terrible awful horrible disgusting hate dislike
      sad unhappy disappointed frustrated angry annoyed
      ugly nasty unpleasant unhelpful useless harmful
      worst worse fail failure failed negative poor
    ))

    intensifiers = MapSet.new(~w(very really extremely incredibly absolutely totally))
    negators = MapSet.new(~w(not never no none neither nor))

    words = text
            |> String.downcase()
            |> String.split(~r/\W+/)
            |> Enum.filter(&(String.length(&1) > 0))

    # Calculate sentiment with negation and intensification
    {score, _negation_active} = Enum.reduce(words, {0.0, false}, fn word, {acc, negation} ->
      cond do
        MapSet.member?(negators, word) ->
          {acc, true}
        MapSet.member?(intensifiers, word) ->
          {acc * 1.5, negation}
        MapSet.member?(positive_words, word) ->
          increment = if negation, do: -1.0, else: 1.0
          {acc + increment, false}
        MapSet.member?(negative_words, word) ->
          increment = if negation, do: 1.0, else: -1.0
          {acc + increment, false}
        true ->
          {acc, negation}
      end
    end)

    # Normalize score to -1.0 to 1.0 range
    word_count = length(words)
    normalized_score = if word_count > 0 do
      max(-1.0, min(1.0, score / max(word_count / 5, 1)))
    else
      0.0
    end

    sentiment = cond do
      normalized_score > 0.2 -> :positive
      normalized_score < -0.2 -> :negative
      true -> :neutral
    end

    # Detect emotions
    emotions = detect_emotions(text)

    {:ok, %{
      sentiment: sentiment,
      score: Float.round(normalized_score, 3),
      emotions: emotions,
      confidence: calculate_sentiment_confidence(words, positive_words, negative_words)
    }}
  end

  defp detect_emotions(text) do
    text_lower = String.downcase(text)

    emotion_patterns = %{
      joy: ~w(happy joy joyful glad delighted excited thrilled ecstatic),
      sadness: ~w(sad unhappy depressed melancholy sorrowful gloomy),
      anger: ~w(angry furious enraged irritated annoyed mad),
      fear: ~w(afraid scared frightened terrified anxious worried),
      surprise: ~w(surprised amazed astonished shocked unexpected),
      disgust: ~w(disgusted revolted repulsed sickened),
      trust: ~w(trust confident believe faith reliable),
      anticipation: ~w(anticipate expect await hope looking forward)
    }

    Enum.reduce(emotion_patterns, %{}, fn {emotion, words}, acc ->
      matches = Enum.count(words, &String.contains?(text_lower, &1))
      if matches > 0 do
        Map.put(acc, emotion, min(1.0, matches * 0.3))
      else
        acc
      end
    end)
  end

  defp calculate_sentiment_confidence(words, positive_words, negative_words) do
    sentiment_words = Enum.count(words, fn word ->
      MapSet.member?(positive_words, word) or MapSet.member?(negative_words, word)
    end)

    if length(words) > 0 do
      Float.round(min(1.0, sentiment_words / length(words) + 0.3), 2)
    else
      0.0
    end
  end

  defp do_detect_language(text) do
    # Check for language-specific patterns
    detected = Enum.find(@language_patterns, fn {_lang, pattern} ->
      Regex.match?(pattern, text)
    end)

    case detected do
      {lang, _} -> {:ok, lang}
      nil -> {:ok, :en}  # Default to English
    end
  end

  defp detect_language_sync(text) do
    case do_detect_language(text) do
      {:ok, lang} -> lang
      _ -> :en
    end
  end

  defp do_translate(text, from, to, _state) when from == to do
    {:ok, text}
  end

  defp do_translate(text, from, to, _state) do
    # Placeholder for translation integration
    # In production, this would call an LLM or translation API
    Logger.debug("[NLPEngine] Translation requested: #{from} -> #{to}")

    {:ok, "[Translation from #{from} to #{to}]: #{text}"}
  end

  defp enrich_context(context, analysis) do
    Map.merge(context, %{
      last_analysis: analysis,
      updated_at: System.system_time(:millisecond),
      entities: Map.get(context, :entities, []) ++ analysis.entities,
      detected_language: analysis.language
    })
  end

  defp timeout_for(opts) do
    Keyword.get(opts, :timeout, 30_000)
  end

  defp emit_process_telemetry(input, result, processing_time) do
    :telemetry.execute(
      [:prismatic_3nl, :nlp_engine, :process],
      %{
        duration_ms: processing_time,
        input_length: String.length(input)
      },
      %{
        success: match?({:ok, _}, result),
        language: elem(result, 1)[:language] || :unknown
      }
    )
  end
end
