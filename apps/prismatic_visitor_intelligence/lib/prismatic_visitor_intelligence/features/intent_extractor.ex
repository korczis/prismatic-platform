defmodule PrismaticVisitorIntelligence.Features.IntentExtractor do
  @moduledoc """
  Advanced Intent Feature Extraction for Visitor Intelligence (Issue #172).

  Extracts comprehensive intent signals from visitor behavior to enable:
  - Page intent classification (pricing, demo, product, support, etc.)
  - Multi-dimensional engagement scoring
  - Real-time intent signal detection
  - Behavioral pattern analysis

  ## Intent Categories

  - **Transactional**: Ready to buy/convert (pricing, demo, signup)
  - **Investigational**: Researching solutions (features, comparisons)
  - **Informational**: Learning about product (docs, blog, guides)
  - **Navigational**: Looking for specific pages (login, support)
  - **Support**: Need help (contact, help center, docs)

  ## Advanced Features

  - Sequential pattern analysis (pricing → demo → signup)
  - Dwell time weighting (longer on high-intent pages)
  - Scroll depth correlation (deep scrolls on key pages)
  - Cross-session intent evolution tracking
  - Real-time intent classification
  """

  require Logger
  alias PrismaticVisitorIntelligence.Scoring.IntentAnalyzer

  # Intent category definitions with weights and patterns
  @intent_categories %{
    transactional: %{
      weight: 1.0,
      patterns: [
        {~r/\/pricing/i, 0.35},
        {~r/\/demo/i, 0.40},
        {~r/\/trial/i, 0.40},
        {~r/\/signup/i, 0.45},
        {~r/\/quote/i, 0.35},
        {~r/\/schedule/i, 0.35},
        {~r/\/buy/i, 0.50},
        {~r/\/purchase/i, 0.50},
        {~r/\/checkout/i, 0.50},
        {~r/\/enterprise/i, 0.30}
      ],
      min_dwell_time: 30,
      min_scroll_depth: 50
    },
    investigational: %{
      weight: 0.7,
      patterns: [
        {~r/\/features/i, 0.20},
        {~r/\/compare/i, 0.25},
        {~r/\/vs/i, 0.25},
        {~r/\/case-stud/i, 0.20},
        {~r/\/testimonial/i, 0.20},
        {~r/\/review/i, 0.20},
        {~r/\/integration/i, 0.15},
        {~r/\/api/i, 0.15},
        {~r/\/solution/i, 0.15}
      ],
      min_dwell_time: 20,
      min_scroll_depth: 40
    },
    informational: %{
      weight: 0.4,
      patterns: [
        {~r/\/blog/i, 0.10},
        {~r/\/resources/i, 0.10},
        {~r/\/guide/i, 0.10},
        {~r/\/tutorial/i, 0.10},
        {~r/\/docs/i, 0.10},
        {~r/\/about/i, 0.05},
        {~r/\/team/i, 0.05},
        {~r/\/career/i, 0.05}
      ],
      min_dwell_time: 10,
      min_scroll_depth: 30
    },
    navigational: %{
      weight: 0.3,
      patterns: [
        {~r/\/login/i, 0.15},
        {~r/\/signin/i, 0.15},
        {~r/\/dashboard/i, 0.15},
        {~r/\/account/i, 0.15},
        {~r/\/profile/i, 0.10}
      ],
      min_dwell_time: 5,
      min_scroll_depth: 20
    },
    support: %{
      weight: 0.5,
      patterns: [
        {~r/\/contact/i, 0.25},
        {~r/\/support/i, 0.25},
        {~r/\/help/i, 0.20},
        {~r/\/faq/i, 0.15},
        {~r/\/ticket/i, 0.20}
      ],
      min_dwell_time: 15,
      min_scroll_depth: 35
    }
  }

  # High-value intent sequences (ordered page visits that signal strong intent)
  @intent_sequences [
    {["home", "features", "pricing", "demo"], 0.9, "discovery_to_trial"},
    {["pricing", "demo", "signup"], 0.95, "high_conversion_path"},
    {["case-study", "pricing", "contact"], 0.85, "research_to_contact"},
    {["features", "compare", "pricing"], 0.8, "comparison_shopping"},
    {["blog", "features", "pricing"], 0.7, "content_to_interest"},
    {["docs", "api", "signup"], 0.85, "technical_evaluation"},
    {["enterprise", "contact", "schedule"], 0.9, "enterprise_interest"}
  ]

  @doc """
  Extract comprehensive intent features from visitor event data.

  Returns a map containing:
  - intent_score: Overall intent score (0.0-1.0)
  - intent_category: Primary intent category
  - intent_signals: Detected intent signals with weights
  - page_intents: Classification of visited pages
  - sequence_patterns: Detected sequential patterns
  - recommendations: Suggested actions based on intent

  ## Examples

      iex> IntentExtractor.extract(%{
      ...>   page_url: "/pricing",
      ...>   pages_visited: ["/features", "/pricing"],
      ...>   time_on_page: 45,
      ...>   scroll_depth_percent: 80
      ...> })
      %{
        intent_score: 0.75,
        intent_category: "transactional",
        intent_signals: [
          %{signal: "pricing_page", weight: 0.35, detected: true},
          %{signal: "features_page", weight: 0.20, detected: true}
        ],
        page_intents: %{
          "/pricing" => "transactional",
          "/features" => "investigational"
        },
        sequence_patterns: [
          %{pattern: "comparison_shopping", confidence: 0.8}
        ],
        recommendations: ["Schedule demo", "Send pricing info"]
      }
  """
  @spec extract(map()) :: map()
  def extract(event) when is_map(event) do
    # Extract all visited pages
    pages = extract_pages(event)

    # Classify page intents
    page_intents = classify_page_intents(pages)

    # Detect intent signals
    intent_signals = detect_intent_signals(event, pages)

    # Analyze sequential patterns
    sequence_patterns = analyze_sequence_patterns(pages)

    # Calculate behavioral modifiers
    behavioral_score = calculate_behavioral_score(event)

    # Determine primary category
    {primary_category, category_scores} = determine_primary_category(intent_signals, page_intents)

    # Calculate overall intent score
    intent_score = calculate_intent_score(
      intent_signals,
      sequence_patterns,
      behavioral_score,
      category_scores
    )

    # Get action recommendations
    recommendations = generate_recommendations(intent_score, primary_category, sequence_patterns)

    # Build complete feature map
    %{
      intent_score: Float.round(intent_score, 3),
      intent_category: primary_category,
      intent_phase: classify_intent_phase(intent_score),
      intent_signals: intent_signals,
      page_intents: page_intents,
      sequence_patterns: sequence_patterns,
      category_scores: category_scores,
      behavioral_indicators: %{
        dwell_time: Map.get(event, :time_on_page, 0),
        scroll_depth: Map.get(event, :scroll_depth_percent, 0),
        interaction_count: Map.get(event, :interaction_count, 0),
        is_returning: Map.get(event, :is_returning, false)
      },
      recommendations: recommendations,
      extracted_at: DateTime.utc_now()
    }
  end

  @doc """
  Extract intent features for an entire session.
  Aggregates intent across multiple events.
  """
  @spec extract_session_intent(list(map())) :: map()
  def extract_session_intent(events) when is_list(events) do
    # Extract features for each event
    event_intents = Enum.map(events, &extract/1)

    # Aggregate pages across session
    all_pages = events
      |> Enum.flat_map(&extract_pages/1)
      |> Enum.uniq()

    # Find strongest intent signals
    strongest_signals = event_intents
      |> Enum.flat_map(& &1.intent_signals)
      |> Enum.group_by(& &1.signal)
      |> Enum.map(fn {signal, instances} ->
        max_weight = instances |> Enum.map(& &1.weight) |> Enum.max()
        %{signal: signal, weight: max_weight, count: length(instances)}
      end)
      |> Enum.sort_by(& &1.weight, :desc)

    # Track intent evolution
    intent_evolution = track_intent_evolution(event_intents)

    # Calculate session-level score
    session_score = event_intents
      |> Enum.map(& &1.intent_score)
      |> Enum.max(fn -> 0.0 end)

    # Find dominant category
    category_frequencies = event_intents
      |> Enum.frequencies_by(& &1.intent_category)

    dominant_category = category_frequencies
      |> Enum.max_by(fn {_cat, count} -> count end, fn -> {"unknown", 0} end)
      |> elem(0)

    %{
      session_intent_score: Float.round(session_score * 1.1, 3) |> min(1.0),
      dominant_category: dominant_category,
      intent_evolution: intent_evolution,
      strongest_signals: Enum.take(strongest_signals, 5),
      pages_analyzed: length(all_pages),
      events_analyzed: length(events),
      session_recommendations: generate_session_recommendations(
        session_score,
        dominant_category,
        intent_evolution
      )
    }
  end

  @doc """
  Real-time intent classification for streaming events.
  Returns simplified intent assessment for fast processing.
  """
  @spec classify_realtime(map()) :: map()
  def classify_realtime(event) do
    page_url = Map.get(event, :page_url, "")

    # Quick pattern matching for intent category
    category = detect_quick_category(page_url)

    # Quick scoring based on category
    quick_score = case category do
      :transactional -> 0.8
      :investigational -> 0.6
      :support -> 0.5
      :informational -> 0.3
      _ -> 0.2
    end

    %{
      intent_category: category,
      intent_score: quick_score,
      is_high_intent: quick_score >= 0.6,
      requires_followup: category in [:transactional, :support]
    }
  end

  # Private functions

  defp extract_pages(event) do
    current = [Map.get(event, :page_url)]
    visited = Map.get(event, :pages_visited, [])

    (current ++ List.wrap(visited))
    |> Enum.filter(&is_binary/1)
    |> Enum.uniq()
  end

  defp classify_page_intents(pages) do
    pages
    |> Enum.map(fn page ->
      category = detect_page_category(page)
      {page, Atom.to_string(category)}
    end)
    |> Map.new()
  end

  defp detect_page_category(page) do
    @intent_categories
    |> Enum.find_value(:unknown, fn {category, config} ->
      if Enum.any?(config.patterns, fn {pattern, _weight} ->
        Regex.match?(pattern, page)
      end) do
        category
      end
    end)
  end

  defp detect_quick_category(page) do
    cond do
      Regex.match?(~r/\/(pricing|demo|trial|signup|buy)/i, page) -> :transactional
      Regex.match?(~r/\/(features|compare|case-stud)/i, page) -> :investigational
      Regex.match?(~r/\/(contact|support|help)/i, page) -> :support
      Regex.match?(~r/\/(blog|docs|guide)/i, page) -> :informational
      Regex.match?(~r/\/(login|dashboard)/i, page) -> :navigational
      true -> :unknown
    end
  end

  defp detect_intent_signals(event, pages) do
    @intent_categories
    |> Enum.flat_map(fn {category, config} ->
      config.patterns
      |> Enum.map(fn {pattern, weight} ->
        detected = Enum.any?(pages, &Regex.match?(pattern, &1))

        # Apply behavioral modifiers
        adjusted_weight = if detected do
          adjust_weight_for_behavior(weight, event, config)
        else
          0.0
        end

        %{
          signal: extract_signal_name(pattern),
          category: category,
          weight: adjusted_weight,
          detected: detected
        }
      end)
    end)
    |> Enum.filter(& &1.detected)
    |> Enum.sort_by(& &1.weight, :desc)
  end

  defp adjust_weight_for_behavior(base_weight, event, config) do
    dwell_time = Map.get(event, :time_on_page, 0)
    scroll_depth = Map.get(event, :scroll_depth_percent, 0)

    dwell_modifier = if dwell_time >= config.min_dwell_time, do: 1.2, else: 0.8
    scroll_modifier = if scroll_depth >= config.min_scroll_depth, do: 1.1, else: 0.9

    base_weight * dwell_modifier * scroll_modifier
    |> Float.round(3)
    |> min(1.0)
  end

  defp extract_signal_name(pattern) do
    # Extract the core pattern text from the regex
    pattern_str = inspect(pattern)

    # Extract the main word from the pattern (e.g., "pricing" from ~r/\/pricing/i)
    case Regex.run(~r/\\\/(\w+)/, pattern_str) do
      [_, word] -> word <> "_page"
      _ ->
        # Fallback: clean up the pattern string
        pattern_str
        |> String.replace(~r/[~r\/\\i"()]/, "")
        |> String.downcase()
        |> then(fn s -> if s == "", do: "unknown_page", else: s <> "_page" end)
    end
  end

  defp analyze_sequence_patterns(pages) do
    # Normalize pages to simple tokens
    normalized = Enum.map(pages, &normalize_page/1)

    @intent_sequences
    |> Enum.filter(fn {sequence, _weight, _name} ->
      sequence_matches?(normalized, sequence)
    end)
    |> Enum.map(fn {_sequence, weight, name} ->
      %{
        pattern: name,
        confidence: weight,
        detected_at: DateTime.utc_now()
      }
    end)
  end

  defp normalize_page(page) do
    page
    |> String.downcase()
    |> String.split("/")
    |> List.last()
    |> String.replace(~r/[^\w]/, "")
  end

  defp sequence_matches?(pages, sequence) do
    # Check if sequence appears in order (not necessarily consecutive)
    Enum.reduce_while(sequence, pages, fn pattern, remaining ->
      case Enum.find_index(remaining, &String.contains?(&1, pattern)) do
        nil -> {:halt, false}
        index -> {:cont, Enum.drop(remaining, index + 1)}
      end
    end) != false
  end

  defp calculate_behavioral_score(event) do
    # Extract behavioral metrics
    dwell_time = Map.get(event, :time_on_page, 0) || 0
    scroll_depth = Map.get(event, :scroll_depth_percent, 0) || 0
    interactions = Map.get(event, :interaction_count, 0) || 0
    is_returning = Map.get(event, :is_returning, false)

    # Calculate component scores (handle nil values)
    dwell_score = if is_number(dwell_time), do: min(1.0, dwell_time / 60), else: 0.0
    scroll_score = if is_number(scroll_depth), do: scroll_depth / 100, else: 0.0
    interaction_score = if is_number(interactions), do: min(1.0, interactions / 5), else: 0.0
    return_bonus = if is_returning, do: 0.2, else: 0.0

    # Weighted average
    (dwell_score * 0.4 + scroll_score * 0.3 + interaction_score * 0.3 + return_bonus)
    |> Float.round(3)
  end

  defp determine_primary_category(signals, _page_intents) do
    # Count signals by category
    category_weights = signals
      |> Enum.group_by(& &1.category)
      |> Enum.map(fn {category, sigs} ->
        total_weight = sigs |> Enum.map(& &1.weight) |> Enum.sum()
        {category, total_weight}
      end)
      |> Map.new()

    # Find dominant category
    primary = category_weights
      |> Enum.max_by(fn {_cat, weight} -> weight end, fn -> {:unknown, 0} end)
      |> elem(0)

    {Atom.to_string(primary), category_weights}
  end

  defp calculate_intent_score(signals, patterns, behavioral_score, category_scores) do
    # Calculate signal score
    signal_score = signals
      |> Enum.map(& &1.weight)
      |> Enum.sum()
      |> then(&(&1 / max(1.0, length(signals))))

    # Calculate pattern bonus
    pattern_bonus = patterns
      |> Enum.map(& &1.confidence)
      |> Enum.max(fn -> 0.0 end)
      |> Kernel.*(0.2)

    # Get category multiplier
    category_multiplier = category_scores
      |> Map.values()
      |> Enum.max(fn -> 0.0 end)
      |> then(fn max_score ->
        cond do
          max_score >= 1.0 -> 1.2
          max_score >= 0.5 -> 1.0
          true -> 0.8
        end
      end)

    # Combine all scores
    base_score = signal_score * 0.5 + behavioral_score * 0.3 + pattern_bonus

    (base_score * category_multiplier)
    |> Float.round(3)
    |> min(1.0)
  end

  defp classify_intent_phase(score) do
    cond do
      score >= 0.8 -> "ready_to_buy"
      score >= 0.6 -> "decision"
      score >= 0.4 -> "consideration"
      score >= 0.2 -> "awareness"
      true -> "research"
    end
  end

  defp generate_recommendations(score, category, patterns) do
    base_recs = IntentAnalyzer.recommended_actions(score)

    # Add category-specific recommendations
    category_recs = case category do
      "transactional" -> ["Trigger sales alert", "Prepare personalized offer"]
      "investigational" -> ["Share comparison guide", "Offer expert consultation"]
      "support" -> ["Route to support team", "Provide self-service resources"]
      _ -> []
    end

    # Add pattern-specific recommendations
    pattern_recs = patterns
      |> Enum.flat_map(fn %{pattern: pattern} ->
        case pattern do
          "high_conversion_path" -> ["Fast-track to sales", "Offer immediate assistance"]
          "enterprise_interest" -> ["Connect with enterprise team", "Schedule executive briefing"]
          "technical_evaluation" -> ["Provide API documentation", "Offer technical demo"]
          _ -> []
        end
      end)

    (base_recs ++ category_recs ++ pattern_recs)
    |> Enum.uniq()
    |> Enum.take(5)
  end

  defp track_intent_evolution(event_intents) do
    event_intents
    |> Enum.with_index()
    |> Enum.map(fn {intent, index} ->
      %{
        position: index + 1,
        score: intent.intent_score,
        category: intent.intent_category,
        phase: intent.intent_phase
      }
    end)
  end

  defp generate_session_recommendations(score, category, evolution) do
    # Check if intent is increasing
    intent_trending = is_intent_increasing?(evolution)

    base_recs = generate_recommendations(score, category, [])

    trend_recs = if intent_trending do
      ["Intent increasing - prioritize engagement", "Consider proactive outreach"]
    else
      []
    end

    (base_recs ++ trend_recs) |> Enum.uniq() |> Enum.take(7)
  end

  defp is_intent_increasing?(evolution) do
    scores = Enum.map(evolution, & &1.score)

    if length(scores) >= 2 do
      recent = Enum.take(scores, -3)
      avg_recent = Enum.sum(recent) / length(recent)
      avg_all = Enum.sum(scores) / length(scores)

      avg_recent > avg_all
    else
      false
    end
  end
end