defmodule PrismaticVisitorIntelligence.Features.IntentExtractor do
  @moduledoc """
  Intent Signal Extraction for Visitor Intelligence.

  Analyzes visitor session data to extract buying intent signals, engagement
  patterns, and behavioral indicators that inform sales intelligence.

  ## Features

  - Page visit pattern analysis
  - Time-based engagement scoring
  - Scroll depth analysis
  - Interaction counting
  - Return visit detection
  - Content interest classification

  ## Intent Signal Categories

  1. **High Intent**: Pricing page visits, demo requests, contact form interactions
  2. **Medium Intent**: Product page browsing, documentation reading, feature comparison
  3. **Low Intent**: General browsing, blog reading, social media referrals

  ## Usage

      iex> session = %{page_url: "/pricing", time_on_page: 120, scroll_depth_percent: 85}
      iex> features = IntentExtractor.extract(session)
      iex> features.intent_level
      :high
  """

  require Logger

  @type intent_level :: :high | :medium | :low | :unknown
  @type session_data :: map()

  @type features :: %{
          intent_level: intent_level(),
          intent_score: float(),
          signals: [atom()],
          page_category: atom(),
          engagement_score: float(),
          time_on_page: non_neg_integer(),
          scroll_depth: float(),
          interaction_count: non_neg_integer(),
          is_returning: boolean(),
          metadata: map()
        }

  # High intent page patterns
  @high_intent_patterns [
    ~r/pricing/i,
    ~r/demo/i,
    ~r/trial/i,
    ~r/contact/i,
    ~r/quote/i,
    ~r/request/i,
    ~r/buy/i,
    ~r/purchase/i,
    ~r/checkout/i,
    ~r/plans/i,
    ~r/signup/i,
    ~r/register/i
  ]

  # Medium intent page patterns
  @medium_intent_patterns [
    ~r/features/i,
    ~r/product/i,
    ~r/solutions/i,
    ~r/comparison/i,
    ~r/docs/i,
    ~r/documentation/i,
    ~r/api/i,
    ~r/integration/i,
    ~r/enterprise/i,
    ~r/case.?study/i
  ]

  # Low intent page patterns
  @low_intent_patterns [
    ~r/blog/i,
    ~r/about/i,
    ~r/careers/i,
    ~r/team/i,
    ~r/press/i,
    ~r/news/i,
    ~r/privacy/i,
    ~r/terms/i
  ]

  @doc """
  Extracts intent features from session data.

  ## Parameters

  - `session` - Session data map containing page URL, time on page, scroll depth, etc.

  ## Returns

  A features map containing:
  - `:intent_level` - :high, :medium, :low, or :unknown
  - `:intent_score` - Numeric score from 0.0 to 1.0
  - `:signals` - List of detected intent signals
  - `:page_category` - Category of the current page
  - `:engagement_score` - Engagement level based on time and interaction
  - Additional session metrics

  ## Examples

      iex> IntentExtractor.extract(%{page_url: "/pricing", time_on_page: 60})
      %{intent_level: :high, intent_score: 0.85, signals: [:pricing_page], ...}
  """
  @spec extract(session_data()) :: features()
  def extract(session) when is_map(session) do
    page_url = get_page_url(session)
    time_on_page = get_time_on_page(session)
    scroll_depth = get_scroll_depth(session)
    interaction_count = get_interaction_count(session)
    is_returning = get_is_returning(session)

    # Analyze page category
    page_category = classify_page(page_url)

    # Collect intent signals
    signals = collect_signals(session, page_category)

    # Calculate scores
    engagement_score = calculate_engagement_score(time_on_page, scroll_depth, interaction_count)
    intent_score = calculate_intent_score(page_category, signals, engagement_score, is_returning)
    intent_level = score_to_level(intent_score)

    %{
      intent_level: intent_level,
      intent_score: intent_score,
      signals: signals,
      page_category: page_category,
      engagement_score: engagement_score,
      time_on_page: time_on_page,
      scroll_depth: scroll_depth,
      interaction_count: interaction_count,
      is_returning: is_returning,
      metadata: %{
        extracted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        page_url: page_url
      }
    }
  end

  def extract(_session), do: default_features()

  @doc """
  Returns intent level for a given session.

  Convenience function that extracts and returns only the intent level.
  """
  @spec get_intent_level(session_data()) :: intent_level()
  def get_intent_level(session) do
    extract(session).intent_level
  end

  @doc """
  Returns the intent score for a session.

  Score ranges from 0.0 (no intent) to 1.0 (highest intent).
  """
  @spec get_intent_score(session_data()) :: float()
  def get_intent_score(session) do
    extract(session).intent_score
  end

  # Private helpers

  defp get_page_url(session) do
    Map.get(session, :page_url) ||
      Map.get(session, "page_url") ||
      Map.get(session, :url) ||
      Map.get(session, "url") ||
      ""
  end

  defp get_time_on_page(session) do
    val =
      Map.get(session, :time_on_page) ||
        Map.get(session, "time_on_page") ||
        Map.get(session, :duration) ||
        Map.get(session, "duration") ||
        0

    if is_number(val), do: round(val), else: 0
  end

  defp get_scroll_depth(session) do
    val =
      Map.get(session, :scroll_depth_percent) ||
        Map.get(session, "scroll_depth_percent") ||
        Map.get(session, :scroll_depth) ||
        Map.get(session, "scroll_depth") ||
        0.0

    if is_number(val), do: val / 1.0, else: 0.0
  end

  defp get_interaction_count(session) do
    val =
      Map.get(session, :interaction_count) ||
        Map.get(session, "interaction_count") ||
        Map.get(session, :interactions) ||
        Map.get(session, "interactions") ||
        0

    if is_integer(val), do: val, else: 0
  end

  defp get_is_returning(session) do
    Map.get(session, :is_returning) ||
      Map.get(session, "is_returning") ||
      Map.get(session, :returning_visitor) ||
      Map.get(session, "returning_visitor") ||
      false
  end

  defp classify_page(url) when is_binary(url) do
    cond do
      matches_any?(url, @high_intent_patterns) -> :high_intent
      matches_any?(url, @medium_intent_patterns) -> :medium_intent
      matches_any?(url, @low_intent_patterns) -> :low_intent
      true -> :general
    end
  end

  defp classify_page(_), do: :unknown

  defp matches_any?(url, patterns) do
    Enum.any?(patterns, &Regex.match?(&1, url))
  end

  defp collect_signals(session, page_category) do
    signals = []

    # Page-based signals
    signals =
      case page_category do
        :high_intent -> [:high_intent_page | signals]
        :medium_intent -> [:medium_intent_page | signals]
        _ -> signals
      end

    # Time-based signals
    time = get_time_on_page(session)

    signals =
      cond do
        time > 180 -> [:extended_engagement | signals]
        time > 60 -> [:engaged_visitor | signals]
        true -> signals
      end

    # Scroll-based signals
    scroll = get_scroll_depth(session)

    signals =
      cond do
        scroll > 80 -> [:deep_scroll | signals]
        scroll > 50 -> [:moderate_scroll | signals]
        true -> signals
      end

    # Interaction-based signals
    interactions = get_interaction_count(session)

    signals =
      cond do
        interactions > 5 -> [:high_interaction | signals]
        interactions > 2 -> [:moderate_interaction | signals]
        true -> signals
      end

    # Return visitor signal
    signals =
      if get_is_returning(session) do
        [:returning_visitor | signals]
      else
        signals
      end

    Enum.uniq(signals)
  end

  defp calculate_engagement_score(time_on_page, scroll_depth, interaction_count) do
    # Normalize each factor to 0-1 range
    time_score = min(time_on_page / 300.0, 1.0)
    scroll_score = scroll_depth / 100.0
    interaction_score = min(interaction_count / 10.0, 1.0)

    # Weighted average
    time_score * 0.4 + scroll_score * 0.35 + interaction_score * 0.25
  end

  defp calculate_intent_score(page_category, signals, engagement_score, is_returning) do
    # Base score from page category
    base_score =
      case page_category do
        :high_intent -> 0.7
        :medium_intent -> 0.4
        :low_intent -> 0.2
        _ -> 0.1
      end

    # Add engagement contribution
    engagement_contribution = engagement_score * 0.2

    # Add signal bonuses
    signal_bonus =
      signals
      |> Enum.map(&signal_weight/1)
      |> Enum.sum()
      |> min(0.15)

    # Returning visitor bonus
    returning_bonus = if is_returning, do: 0.1, else: 0.0

    # Calculate final score (capped at 1.0)
    min(base_score + engagement_contribution + signal_bonus + returning_bonus, 1.0)
    |> Float.round(3)
  end

  defp signal_weight(:high_intent_page), do: 0.0
  defp signal_weight(:extended_engagement), do: 0.05
  defp signal_weight(:deep_scroll), do: 0.03
  defp signal_weight(:high_interaction), do: 0.04
  defp signal_weight(:returning_visitor), do: 0.0
  defp signal_weight(_), do: 0.01

  defp score_to_level(score) when score >= 0.7, do: :high
  defp score_to_level(score) when score >= 0.4, do: :medium
  defp score_to_level(score) when score >= 0.2, do: :low
  defp score_to_level(_), do: :unknown

  defp default_features do
    %{
      intent_level: :unknown,
      intent_score: 0.0,
      signals: [],
      page_category: :unknown,
      engagement_score: 0.0,
      time_on_page: 0,
      scroll_depth: 0.0,
      interaction_count: 0,
      is_returning: false,
      metadata: %{
        extracted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        page_url: ""
      }
    }
  end
end
