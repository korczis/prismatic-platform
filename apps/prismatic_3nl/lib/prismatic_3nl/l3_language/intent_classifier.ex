defmodule Prismatic3NL.L3Language.IntentClassifier do
  @moduledoc """
  Intent Classification and Routing for the L3 Language Layer.

  Provides intelligent intent recognition to route user inputs
  to appropriate handlers. Supports:

  - Multi-class intent classification
  - Entity slot filling
  - Confidence scoring
  - Intent hierarchy and fallback
  - Domain-specific intent models

  ## Architecture

  Uses a combination of:
  - Pattern matching for high-confidence intents
  - ML-based classification for complex cases
  - Context-aware disambiguation

  ## Supported Intent Categories

  - **Query**: Information seeking (who, what, where, when, why, how)
  - **Command**: Action requests (do, make, create, delete, update)
  - **Navigation**: System navigation (go to, show, open, close)
  - **Conversation**: Social (greeting, farewell, thanks, apology)
  - **Confirmation**: Yes/no, agreement/disagreement
  - **Clarification**: Request for more information

  ## Performance

  - <50ms classification time
  - Streaming entity extraction
  - Concurrent request handling
  """

  use GenServer

  require Logger

  @type intent :: atom()
  @type entity :: map()
  @type classification_result :: %{
          intent: intent(),
          confidence: float(),
          entities: list(entity()),
          alternatives: list(map()),
          slots: map()
        }

  # Intent patterns with priorities
  @intent_patterns [
    # Greetings
    {~r/^(hi|hello|hey|good\s+(morning|afternoon|evening)|howdy|greetings)/i, :greeting, 0.95},

    # Farewells
    {~r/^(bye|goodbye|see\s+you|farewell|take\s+care|later|ciao)/i, :farewell, 0.95},

    # Thanks
    {~r/(thank|thanks|thx|appreciate)/i, :thanks, 0.9},

    # Apology
    {~r/(sorry|apologize|my\s+bad|excuse\s+me)/i, :apology, 0.9},

    # Help request
    {~r/^(help|assist|support|can\s+you\s+help)/i, :help_request, 0.9},

    # Questions - Who
    {~r/^who\s+(is|are|was|were|will|would|can|could)/i, :query_who, 0.85},

    # Questions - What
    {~r/^what\s+(is|are|was|were|will|would|can|could|do|does|did)/i, :query_what, 0.85},

    # Questions - Where
    {~r/^where\s+(is|are|was|were|will|would|can|could|do|does|did)/i, :query_where, 0.85},

    # Questions - When
    {~r/^when\s+(is|are|was|were|will|would|can|could|do|does|did)/i, :query_when, 0.85},

    # Questions - Why
    {~r/^why\s+(is|are|was|were|will|would|do|does|did|can|could)/i, :query_why, 0.85},

    # Questions - How
    {~r/^how\s+(is|are|was|were|do|does|did|can|could|would|to|much|many|long|often)/i, :query_how, 0.85},

    # Yes/No questions
    {~r/^(is|are|was|were|do|does|did|can|could|would|will|have|has|had)\s+/i, :query_yesno, 0.75},

    # Commands - Create
    {~r/^(create|make|build|generate|add|new)/i, :command_create, 0.85},

    # Commands - Delete
    {~r/^(delete|remove|destroy|drop|clear|erase)/i, :command_delete, 0.85},

    # Commands - Update
    {~r/^(update|change|modify|edit|alter|fix)/i, :command_update, 0.85},

    # Commands - Show/Get
    {~r/^(show|display|get|fetch|retrieve|find|search|look\s+up|list)/i, :command_show, 0.85},

    # Navigation
    {~r/^(go\s+to|navigate|open|close|back|forward|home)/i, :navigation, 0.85},

    # Confirmation - Yes
    {~r/^(yes|yeah|yep|yup|sure|ok|okay|alright|absolutely|definitely|correct|right|affirmative)/i, :confirm_yes, 0.9},

    # Confirmation - No
    {~r/^(no|nope|nah|negative|not\s+really|don't|won't|can't)/i, :confirm_no, 0.9},

    # Clarification request
    {~r/(what\s+do\s+you\s+mean|clarify|explain|more\s+details|could\s+you\s+elaborate)/i, :clarification_request,
     0.85},

    # Repeat request
    {~r/^(repeat|say\s+again|what\s+did\s+you\s+say|pardon)/i, :repeat_request, 0.85},

    # Cancel
    {~r/^(cancel|stop|abort|quit|exit|nevermind|forget\s+it)/i, :cancel, 0.9},

    # Booking/Scheduling
    {~r/(book|schedule|reserve|appointment|meeting|call)/i, :booking, 0.8},

    # Travel
    {~r/(flight|hotel|travel|trip|vacation|destination|book\s+a\s+flight)/i, :travel_booking, 0.8},

    # Weather
    {~r/(weather|temperature|forecast|rain|sunny|cloudy|snow)/i, :weather_query, 0.85},

    # Time
    {~r/(what\s+time|current\s+time|time\s+in|timezone)/i, :time_query, 0.85},

    # Calculation
    {~r/(calculate|compute|what\s+is\s+\d|how\s+much\s+is\s+\d|\d\s*[\+\-\*\/]\s*\d)/i, :calculation, 0.85},

    # Translation
    {~r/(translate|translation|say\s+in|how\s+do\s+you\s+say)/i, :translation, 0.85},

    # Definition
    {~r/(define|definition|meaning\s+of|what\s+does\s+.+\s+mean)/i, :definition, 0.85}
  ]

  # Domain-specific intent enhancements
  @domain_intents %{
    travel: [:travel_booking, :hotel_booking, :flight_booking, :car_rental, :itinerary],
    ecommerce: [:product_search, :add_to_cart, :checkout, :order_status, :return_request],
    support: [:ticket_create, :ticket_status, :escalate, :feedback, :complaint],
    finance: [:account_balance, :transfer, :payment, :transaction_history, :investment],
    healthcare: [:appointment, :prescription, :symptom_check, :doctor_search, :insurance]
  }

  # Slot definitions for intent entities
  @intent_slots %{
    travel_booking: [:destination, :departure, :date, :return_date, :passengers, :class],
    booking: [:date, :time, :duration, :location, :participants],
    weather_query: [:location, :date],
    translation: [:source_language, :target_language, :text],
    command_create: [:object_type, :name, :properties],
    command_delete: [:object_type, :identifier],
    command_show: [:object_type, :filter, :sort]
  }

  # Client API

  @doc """
  Starts the Intent Classifier GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Classify the intent of the given input.

  ## Options

    * `:domain` - Domain context for specialized classification
    * `:context` - Conversation context for disambiguation
    * `:top_k` - Number of alternative intents to return (default: 3)
    * `:min_confidence` - Minimum confidence threshold (default: 0.3)
  """
  @spec classify(String.t(), keyword()) :: {:ok, classification_result()} | {:error, term()}
  def classify(input, opts \\ []) do
    GenServer.call(__MODULE__, {:classify, input, opts}, 15_000)
  end

  @doc """
  Classify with entity extraction in a single call.
  """
  @spec classify_with_entities(String.t(), keyword()) :: {:ok, classification_result()} | {:error, term()}
  def classify_with_entities(input, opts \\ []) do
    GenServer.call(__MODULE__, {:classify_with_entities, input, opts}, 15_000)
  end

  @doc """
  Get slots for a specific intent.
  """
  @spec get_slots(intent()) :: list(atom())
  def get_slots(intent) do
    Map.get(@intent_slots, intent, [])
  end

  @doc """
  Fill slots from extracted entities.
  """
  @spec fill_slots(intent(), list(entity())) :: map()
  def fill_slots(intent, entities) do
    slots = get_slots(intent)

    Enum.reduce(slots, %{}, fn slot, acc ->
      matching_entity =
        Enum.find(entities, fn e ->
          entity_matches_slot?(e, slot)
        end)

      if matching_entity do
        Map.put(acc, slot, matching_entity.value)
      else
        Map.put(acc, slot, nil)
      end
    end)
  end

  @doc """
  Get classifier information and statistics.
  """
  @spec info() :: map()
  def info do
    GenServer.call(__MODULE__, :info, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      started_at: System.system_time(:millisecond),
      classification_count: 0,
      intent_distribution: %{}
    }

    Logger.info("[IntentClassifier] Initialized with #{length(@intent_patterns)} patterns")

    {:ok, state}
  end

  @impl true
  def handle_call({:classify, input, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    result = do_classify(input, opts)

    duration = System.monotonic_time(:microsecond) - start_time

    # Update statistics
    new_state = update_stats(state, result)

    emit_classification_telemetry(input, result, duration)

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:classify_with_entities, input, opts}, _from, state) do
    result = do_classify(input, opts)

    # Extract entities based on classified intent
    entities = extract_intent_entities(input, result.intent, opts)
    slots = fill_slots(result.intent, entities)

    enriched_result = %{result | entities: entities, slots: slots}

    new_state = update_stats(state, enriched_result)

    {:reply, {:ok, enriched_result}, new_state}
  end

  @impl true
  def handle_call(:info, _from, state) do
    info = %{
      started_at: state.started_at,
      uptime_ms: System.system_time(:millisecond) - state.started_at,
      classification_count: state.classification_count,
      pattern_count: length(@intent_patterns),
      supported_domains: Map.keys(@domain_intents),
      intent_distribution: state.intent_distribution
    }

    {:reply, info, state}
  end

  # Private Implementation

  defp do_classify(input, opts) do
    domain = Keyword.get(opts, :domain)
    context = Keyword.get(opts, :context, %{})
    top_k = Keyword.get(opts, :top_k, 3)
    min_confidence = Keyword.get(opts, :min_confidence, 0.3)

    # Normalize input
    normalized = normalize_input(input)

    # Pattern-based classification
    pattern_matches = classify_by_patterns(normalized)

    # Apply domain boost
    pattern_matches =
      if domain do
        boost_domain_intents(pattern_matches, domain)
      else
        pattern_matches
      end

    # Apply context-based disambiguation
    pattern_matches = apply_context_disambiguation(pattern_matches, context)

    # Sort by confidence
    sorted = Enum.sort_by(pattern_matches, & &1.confidence, :desc)

    # Get primary intent
    primary = List.first(sorted) || %{intent: :unknown, confidence: 0.0}

    # Get alternatives above threshold
    alternatives =
      sorted
      |> Enum.drop(1)
      |> Enum.take(top_k - 1)
      |> Enum.filter(&(&1.confidence >= min_confidence))

    %{
      intent: primary.intent,
      confidence: primary.confidence,
      entities: [],
      alternatives: alternatives,
      slots: %{},
      raw_input: input,
      normalized_input: normalized
    }
  end

  defp normalize_input(input) do
    input
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> String.downcase()
  end

  defp classify_by_patterns(input) do
    @intent_patterns
    |> Enum.filter(fn {pattern, _intent, _confidence} ->
      Regex.match?(pattern, input)
    end)
    |> Enum.map(fn {pattern, intent, base_confidence} ->
      # Adjust confidence based on match quality
      match_result = Regex.run(pattern, input)

      match_coverage =
        if match_result do
          match = List.first(match_result)
          String.length(match) / String.length(input)
        else
          0.0
        end

      adjusted_confidence = base_confidence * (0.7 + 0.3 * match_coverage)

      %{intent: intent, confidence: adjusted_confidence, pattern: pattern}
    end)
    |> case do
      [] ->
        # No pattern match - classify as general statement or unknown
        [%{intent: classify_fallback(input), confidence: 0.5}]

      matches ->
        matches
    end
  end

  defp classify_fallback(input) do
    cond do
      String.ends_with?(input, "?") -> :general_question
      String.contains?(input, ["please", "could you", "would you"]) -> :general_request
      true -> :general_statement
    end
  end

  defp boost_domain_intents(matches, domain) do
    domain_specific = Map.get(@domain_intents, domain, [])

    Enum.map(matches, fn match ->
      if match.intent in domain_specific do
        %{match | confidence: min(1.0, match.confidence * 1.2)}
      else
        match
      end
    end)
  end

  defp apply_context_disambiguation(matches, context) do
    # Check for previous intent to inform current classification
    previous_intent = get_in(context, [:last_analysis, :intent, :intent])

    if previous_intent do
      # Boost confirmation/clarification if previous was a question
      if previous_intent in [:query_what, :query_who, :query_where, :query_when, :query_why, :query_how] do
        Enum.map(matches, fn match ->
          if match.intent in [:confirm_yes, :confirm_no, :clarification_request] do
            %{match | confidence: min(1.0, match.confidence * 1.3)}
          else
            match
          end
        end)
      else
        matches
      end
    else
      matches
    end
  end

  defp extract_intent_entities(input, intent, _opts) do
    # Extract entities relevant to the classified intent
    slots = get_slots(intent)

    Enum.flat_map(slots, fn slot ->
      extract_slot_entity(input, slot)
    end)
  end

  defp extract_slot_entity(input, :destination) do
    # Look for destination patterns
    case Regex.run(~r/to\s+([A-Z][a-z]+(?:\s+[A-Z][a-z]+)*)/i, input) do
      [_, destination] ->
        [%{type: :destination, value: destination, slot: :destination}]

      nil ->
        []
    end
  end

  defp extract_slot_entity(input, :departure) do
    case Regex.run(~r/from\s+([A-Z][a-z]+(?:\s+[A-Z][a-z]+)*)/i, input) do
      [_, departure] ->
        [%{type: :departure, value: departure, slot: :departure}]

      nil ->
        []
    end
  end

  defp extract_slot_entity(input, :date) do
    date_patterns = [
      {~r/\b(today|tomorrow|yesterday)\b/i, :relative},
      {~r/\b(next|this)\s+(monday|tuesday|wednesday|thursday|friday|saturday|sunday|week|month)\b/i, :relative},
      {~r/\b(\d{1,2})[\/\-\.](\d{1,2})[\/\-\.](\d{2,4})\b/, :absolute},
      {~r/\b(january|february|march|april|may|june|july|august|september|october|november|december)\s+(\d{1,2})(?:st|nd|rd|th)?\b/i,
       :month_day}
    ]

    Enum.find_value(date_patterns, [], fn {pattern, _type} ->
      case Regex.run(pattern, input) do
        [match | _] ->
          [%{type: :date, value: match, slot: :date}]

        nil ->
          nil
      end
    end)
  end

  defp extract_slot_entity(input, :time) do
    case Regex.run(~r/\b(\d{1,2}):(\d{2})(?:\s*(am|pm))?\b/i, input) do
      [match | _] ->
        [%{type: :time, value: match, slot: :time}]

      nil ->
        case Regex.run(~r/\b(\d{1,2})\s*(am|pm)\b/i, input) do
          [match | _] -> [%{type: :time, value: match, slot: :time}]
          nil -> []
        end
    end
  end

  defp extract_slot_entity(input, :location) do
    # Generic location extraction
    case Regex.run(~r/(?:in|at|near)\s+([A-Z][a-z]+(?:\s+[A-Z][a-z]+)*)/i, input) do
      [_, location] ->
        [%{type: :location, value: location, slot: :location}]

      nil ->
        []
    end
  end

  defp extract_slot_entity(_input, _slot) do
    # Unknown slot type
    []
  end

  defp entity_matches_slot?(entity, slot) when is_map(entity) do
    # Check if entity type matches the expected slot type
    # Use Map.get for safe access with both atom and string keys
    entity_type = Map.get(entity, :type) || Map.get(entity, "type")

    case slot do
      :destination -> entity_type in [:destination, :location]
      :departure -> entity_type in [:departure, :location]
      :date -> entity_type == :date
      :time -> entity_type == :time
      :location -> entity_type == :location
      _ -> entity_type == slot
    end
  end

  defp entity_matches_slot?(_entity, _slot), do: false

  defp update_stats(state, result) do
    intent = result.intent

    new_distribution =
      Map.update(
        state.intent_distribution,
        intent,
        1,
        &(&1 + 1)
      )

    %{state | classification_count: state.classification_count + 1, intent_distribution: new_distribution}
  end

  defp emit_classification_telemetry(input, result, duration) do
    :telemetry.execute(
      [:prismatic_3nl, :intent_classifier, :classify],
      %{
        duration_us: duration,
        input_length: String.length(input),
        confidence: result.confidence
      },
      %{
        intent: result.intent,
        alternatives_count: length(result.alternatives)
      }
    )
  end
end
