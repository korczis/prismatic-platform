defmodule Prismatic.VisitorIntelligence.IntentExtractor do
  @moduledoc """
  Advanced Intent Extraction for 3NL Visitor Intelligence system.

  Provides three-layer (Logic, Neural, Linguistic) analysis for comprehensive
  visitor intent detection and behavioral pattern recognition.

  ## Architecture

  The IntentExtractor operates through three complementary analysis layers:

  1. **Logic Layer** - Rule-based pattern matching and categorical classification
  2. **Neural Layer** - Feature weighting and probability-based scoring
  3. **Linguistic Layer** - Semantic analysis and context interpretation

  Results from all three layers are fused using confidence-weighted aggregation.

  ## Usage

      iex> data = %{page_url: "/pricing", time_on_page: 45}
      iex> {:ok, intent} = IntentExtractor.analyze_intent(data)
      iex> intent.category
      :transactional
  """

  require Logger

  # Intent category patterns for Logic Layer
  @intent_patterns %{
    transactional: [
      {~r/\/pricing/i, 0.35},
      {~r/\/demo/i, 0.40},
      {~r/\/trial/i, 0.40},
      {~r/\/signup/i, 0.45},
      {~r/\/checkout/i, 0.50},
      {~r/\/buy/i, 0.50},
      {~r/\/purchase/i, 0.50},
      {~r/\/quote/i, 0.35},
      {~r/\/enterprise/i, 0.30}
    ],
    investigational: [
      {~r/\/features/i, 0.20},
      {~r/\/compare/i, 0.25},
      {~r/\/vs/i, 0.25},
      {~r/\/case-stud/i, 0.20},
      {~r/\/testimonial/i, 0.20},
      {~r/\/review/i, 0.20},
      {~r/\/integration/i, 0.15},
      {~r/\/api/i, 0.15}
    ],
    informational: [
      {~r/\/blog/i, 0.10},
      {~r/\/resources/i, 0.10},
      {~r/\/guide/i, 0.10},
      {~r/\/docs/i, 0.10},
      {~r/\/about/i, 0.05},
      {~r/\/team/i, 0.05}
    ],
    support: [
      {~r/\/contact/i, 0.25},
      {~r/\/support/i, 0.25},
      {~r/\/help/i, 0.20},
      {~r/\/faq/i, 0.15}
    ],
    navigational: [
      {~r/\/login/i, 0.15},
      {~r/\/signin/i, 0.15},
      {~r/\/dashboard/i, 0.15},
      {~r/\/account/i, 0.15}
    ]
  }

  # Behavioral weights for Neural Layer
  @behavioral_weights %{
    time_on_page: 0.3,
    scroll_depth: 0.25,
    interaction_count: 0.2,
    pages_visited: 0.15,
    is_returning: 0.1
  }

  # Linguistic signal patterns
  @linguistic_signals %{
    urgency: [~r/asap/i, ~r/urgent/i, ~r/now/i, ~r/today/i],
    comparison: [~r/compare/i, ~r/vs/i, ~r/versus/i, ~r/alternative/i],
    budget: [~r/price/i, ~r/cost/i, ~r/budget/i, ~r/quote/i],
    technical: [~r/api/i, ~r/sdk/i, ~r/integration/i, ~r/developer/i]
  }

  @doc """
  Analyze visitor intent using all three 3NL layers.

  Returns a comprehensive intent analysis combining Logic, Neural, and Linguistic layers.

  ## Parameters

  - `data` - Map containing visitor event data with keys:
    - `:page_url` - Current page URL (string)
    - `:pages_visited` - List of visited pages (optional)
    - `:time_on_page` - Seconds on current page (optional)
    - `:scroll_depth_percent` - Scroll depth 0-100 (optional)
    - `:interaction_count` - Number of interactions (optional)
    - `:is_returning` - Whether visitor is returning (optional)
    - `:search_query` - Search query if any (optional)

  ## Returns

  `{:ok, intent_result}` where `intent_result` is a map containing:
  - `:category` - Primary intent category
  - `:confidence` - Confidence score (0.0-1.0)
  - `:scores` - Per-category scores
  - `:signals` - Detected intent signals
  - `:recommendations` - Action recommendations
  """
  @spec analyze_intent(map()) :: {:ok, map()} | {:error, term()}
  def analyze_intent(data) when is_map(data) do
    with {:ok, logic_result} <- analyze_with_logic_layer(data, %{}),
         {:ok, neural_result} <- analyze_with_neural_layer(data, %{}),
         {:ok, linguistic_result} <- analyze_with_linguistic_layer(data, %{}) do
      fuse_3nl_results(logic_result, neural_result, linguistic_result, %{})
    end
  rescue
    e ->
      Logger.warning("Intent analysis failed: #{inspect(e)}")
      {:error, {:analysis_failed, e}}
  end

  def analyze_intent(_data) do
    {:error, :invalid_input}
  end

  @doc """
  Analyze intent using the Logic Layer (rule-based pattern matching).

  Uses predefined URL patterns to categorize intent into one of:
  - `:transactional` - Ready to convert (pricing, demo, signup)
  - `:investigational` - Researching solutions (features, comparisons)
  - `:informational` - Learning about product (docs, blog)
  - `:support` - Needs help (contact, help center)
  - `:navigational` - Looking for specific pages (login, dashboard)
  """
  @spec analyze_with_logic_layer(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_with_logic_layer(data, _opts) when is_map(data) do
    page_url = Map.get(data, :page_url, "")
    pages_visited = Map.get(data, :pages_visited, [])

    all_pages =
      [page_url | List.wrap(pages_visited)]
      |> Enum.filter(&is_binary/1)
      |> Enum.uniq()

    # Score each category based on URL patterns
    category_scores =
      Enum.map(@intent_patterns, fn {category, patterns} ->
        score =
          all_pages
          |> Enum.map(fn url ->
            patterns
            |> Enum.filter(fn {regex, _weight} -> Regex.match?(regex, url) end)
            |> Enum.map(fn {_regex, weight} -> weight end)
            |> Enum.sum()
          end)
          |> Enum.sum()
          |> min(1.0)

        {category, score}
      end)
      |> Enum.into(%{})

    # Find primary category
    {primary_category, primary_score} =
      Enum.max_by(category_scores, fn {_cat, score} -> score end)

    # Detect signals
    signals = detect_logic_signals(all_pages)

    {:ok,
     %{
       layer: :logic,
       category: primary_category,
       confidence: Float.round(primary_score, 3),
       category_scores: category_scores,
       signals: signals,
       pages_analyzed: length(all_pages)
     }}
  rescue
    e ->
      Logger.warning("Logic layer analysis failed: #{inspect(e)}")
      {:error, {:logic_layer_failed, e}}
  end

  def analyze_with_logic_layer(_data, _opts) do
    {:error, :invalid_input}
  end

  @doc """
  Analyze intent using the Neural Layer (feature-weighted scoring).

  Uses behavioral signals with learned weights to compute intent probability.
  Considers factors like time on page, scroll depth, and interaction patterns.
  """
  @spec analyze_with_neural_layer(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_with_neural_layer(data, _opts) when is_map(data) do
    # Extract behavioral features
    time_on_page = Map.get(data, :time_on_page, 0)
    scroll_depth = Map.get(data, :scroll_depth_percent, 0)
    interaction_count = Map.get(data, :interaction_count, 0)
    pages_count = length(Map.get(data, :pages_visited, []))
    is_returning = Map.get(data, :is_returning, false)

    # Normalize features
    normalized = %{
      time_on_page: normalize_time(time_on_page),
      scroll_depth: normalize_scroll(scroll_depth),
      interaction_count: normalize_interactions(interaction_count),
      pages_visited: normalize_pages(pages_count),
      is_returning: if(is_returning, do: 1.0, else: 0.0)
    }

    # Compute weighted score
    engagement_score =
      Enum.reduce(@behavioral_weights, 0.0, fn {feature, weight}, acc ->
        acc + Map.get(normalized, feature, 0.0) * weight
      end)

    # Map engagement to intent categories
    category_scores = %{
      transactional: engagement_score * 0.9,
      investigational: engagement_score * 0.7,
      informational: engagement_score * 0.4,
      support: engagement_score * 0.5,
      navigational: engagement_score * 0.3
    }

    {primary_category, primary_score} =
      Enum.max_by(category_scores, fn {_cat, score} -> score end)

    {:ok,
     %{
       layer: :neural,
       category: primary_category,
       confidence: Float.round(primary_score, 3),
       category_scores: category_scores,
       engagement_score: Float.round(engagement_score, 3),
       features: normalized
     }}
  rescue
    e ->
      Logger.warning("Neural layer analysis failed: #{inspect(e)}")
      {:error, {:neural_layer_failed, e}}
  end

  def analyze_with_neural_layer(_data, _opts) do
    {:error, :invalid_input}
  end

  @doc """
  Analyze intent using the Linguistic Layer (semantic analysis).

  Extracts meaning from text content like search queries, page titles,
  and other textual signals to understand visitor intent.
  """
  @spec analyze_with_linguistic_layer(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_with_linguistic_layer(data, _opts) when is_map(data) do
    search_query = Map.get(data, :search_query, "")
    page_title = Map.get(data, :page_title, "")
    referrer = Map.get(data, :referrer, "")

    # Combine text for analysis
    text =
      [search_query, page_title, referrer]
      |> Enum.filter(&is_binary/1)
      |> Enum.join(" ")

    # Detect linguistic signals
    signals =
      Enum.map(@linguistic_signals, fn {signal_type, patterns} ->
        detected = Enum.any?(patterns, &Regex.match?(&1, text))
        {signal_type, detected}
      end)
      |> Enum.into(%{})

    # Compute sentiment/urgency score
    urgency_score = if signals.urgency, do: 0.3, else: 0.0
    comparison_score = if signals.comparison, do: 0.2, else: 0.0
    budget_score = if signals.budget, do: 0.25, else: 0.0
    technical_score = if signals.technical, do: 0.15, else: 0.0

    linguistic_score = urgency_score + comparison_score + budget_score + technical_score

    # Map to categories
    category_scores = %{
      transactional: linguistic_score * 1.2,
      investigational: comparison_score + technical_score,
      informational: 0.1,
      support: urgency_score * 0.5,
      navigational: 0.05
    }

    {primary_category, primary_score} =
      Enum.max_by(category_scores, fn {_cat, score} -> score end)

    {:ok,
     %{
       layer: :linguistic,
       category: primary_category,
       confidence: Float.round(min(primary_score, 1.0), 3),
       category_scores: category_scores,
       signals: signals,
       text_analyzed: String.length(text)
     }}
  rescue
    e ->
      Logger.warning("Linguistic layer analysis failed: #{inspect(e)}")
      {:error, {:linguistic_layer_failed, e}}
  end

  def analyze_with_linguistic_layer(_data, _opts) do
    {:error, :invalid_input}
  end

  @doc """
  Fuse results from all three 3NL layers into a unified intent assessment.

  Uses confidence-weighted averaging to combine Logic, Neural, and Linguistic
  layer outputs into a single coherent intent classification.

  ## Parameters

  - `logic_result` - Result from Logic Layer analysis
  - `neural_result` - Result from Neural Layer analysis
  - `linguistic_result` - Result from Linguistic Layer analysis
  - `opts` - Fusion options (optional)
    - `:weights` - Custom layer weights (default: `%{logic: 0.4, neural: 0.35, linguistic: 0.25}`)

  ## Returns

  `{:ok, fused_result}` with comprehensive intent analysis.
  """
  @spec fuse_3nl_results(map(), map(), map(), map()) :: {:ok, map()} | {:error, term()}
  def fuse_3nl_results(logic_result, neural_result, linguistic_result, opts) do
    weights = Map.get(opts, :weights, %{logic: 0.4, neural: 0.35, linguistic: 0.25})

    # Extract categories and confidences
    layers = [
      {logic_result, weights.logic},
      {neural_result, weights.neural},
      {linguistic_result, weights.linguistic}
    ]

    # Compute weighted category scores
    weighted_scores =
      Enum.reduce(layers, %{}, fn {layer_result, weight}, acc ->
        case layer_result do
          %{category_scores: scores} ->
            Enum.reduce(scores, acc, fn {category, score}, inner_acc ->
              current = Map.get(inner_acc, category, 0.0)
              Map.put(inner_acc, category, current + score * weight)
            end)

          _ ->
            acc
        end
      end)

    # Find primary category
    {primary_category, _primary_score} =
      if Enum.empty?(weighted_scores) do
        {:unknown, 0.0}
      else
        Enum.max_by(weighted_scores, fn {_cat, score} -> score end)
      end

    # Compute overall confidence
    confidence =
      layers
      |> Enum.map(fn {layer, weight} ->
        Map.get(layer, :confidence, 0.0) * weight
      end)
      |> Enum.sum()
      |> Float.round(3)

    # Merge signals from all layers
    all_signals = %{
      logic: Map.get(logic_result, :signals, []),
      neural: Map.get(neural_result, :features, %{}),
      linguistic: Map.get(linguistic_result, :signals, %{})
    }

    # Generate recommendations
    recommendations = generate_recommendations(primary_category, confidence)

    {:ok,
     %{
       category: primary_category,
       confidence: confidence,
       scores: weighted_scores,
       signals: all_signals,
       recommendations: recommendations,
       layer_results: %{
         logic: logic_result,
         neural: neural_result,
         linguistic: linguistic_result
       },
       analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  rescue
    e ->
      Logger.warning("3NL fusion failed: #{inspect(e)}")
      {:error, {:fusion_failed, e}}
  end

  # Private helpers

  defp detect_logic_signals(pages) do
    Enum.flat_map(@intent_patterns, fn {category, patterns} ->
      matched =
        Enum.filter(patterns, fn {regex, _weight} ->
          Enum.any?(pages, &Regex.match?(regex, &1))
        end)

      if Enum.empty?(matched) do
        []
      else
        [%{category: category, matches: length(matched)}]
      end
    end)
  end

  defp normalize_time(seconds) when is_number(seconds) do
    # 0 seconds = 0.0, 120+ seconds = 1.0
    min(seconds / 120.0, 1.0)
  end

  defp normalize_time(_), do: 0.0

  defp normalize_scroll(depth) when is_number(depth) do
    # 0% = 0.0, 100% = 1.0
    min(depth / 100.0, 1.0)
  end

  defp normalize_scroll(_), do: 0.0

  defp normalize_interactions(count) when is_number(count) do
    # 0 interactions = 0.0, 20+ interactions = 1.0
    min(count / 20.0, 1.0)
  end

  defp normalize_interactions(_), do: 0.0

  defp normalize_pages(count) when is_number(count) do
    # 0 pages = 0.0, 10+ pages = 1.0
    min(count / 10.0, 1.0)
  end

  defp normalize_pages(_), do: 0.0

  defp generate_recommendations(category, confidence) do
    base_recommendations =
      case category do
        :transactional ->
          ["Prioritize for sales outreach", "Send pricing information", "Offer demo scheduling"]

        :investigational ->
          ["Provide comparison materials", "Share case studies", "Suggest feature highlights"]

        :informational ->
          ["Offer content recommendations", "Suggest blog posts", "Invite to newsletter"]

        :support ->
          ["Route to support queue", "Provide FAQ links", "Offer chat support"]

        :navigational ->
          ["Ensure easy navigation", "Provide login assistance"]

        _ ->
          ["Continue monitoring"]
      end

    if confidence >= 0.7 do
      ["High confidence: " <> hd(base_recommendations) | tl(base_recommendations)]
    else
      base_recommendations
    end
  end
end
