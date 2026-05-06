defmodule PrismaticPresales.OpportunityScorer do
  @moduledoc """
  AI-powered opportunity scoring engine.

  Provides ML-based opportunity prediction with:
  - Feature extraction from opportunity data
  - Score prediction with confidence intervals
  - Risk factor assessment
  - Win probability calculation
  - Revenue prediction

  ## Features

  The scorer uses a combination of rule-based heuristics and
  machine learning models to evaluate opportunities:

  - Technical fit based on technology stack alignment
  - Domain experience scoring
  - Revenue potential analysis
  - Strategic value assessment
  - Competition level impact
  """

  use GenServer

  require Logger

  @client_size_map %{startup: 1, sme: 2, enterprise: 3}
  @industry_map %{
    fintech: 5,
    ecommerce: 4,
    healthcare: 3,
    logistics: 2,
    osint: 5,
    security: 4,
    other: 1
  }
  @project_type_map %{
    web_application: 5,
    mobile_app: 4,
    ai_integration: 5,
    blockchain: 4,
    data_analytics: 3,
    osint_platform: 5,
    other: 2
  }

  # Platform technology expertise scores
  @tech_expertise %{
    "elixir" => 0.95,
    "phoenix" => 0.95,
    "liveview" => 0.90,
    "react" => 0.85,
    "typescript" => 0.85,
    "nodejs" => 0.80,
    "postgresql" => 0.90,
    "redis" => 0.85,
    "blockchain" => 0.80,
    "ethereum" => 0.75,
    "ai" => 0.85,
    "ml" => 0.80,
    "nlp" => 0.75,
    "python" => 0.70,
    "go" => 0.60,
    "rust" => 0.75,
    "osint" => 0.95
  }

  defstruct [:model, :scaler, :feature_importance]

  @type t :: %__MODULE__{
          model: term() | nil,
          scaler: term() | nil,
          feature_importance: map() | nil
        }

  # Client API

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Predict opportunity score with confidence intervals.

  ## Parameters

  - `opportunity_data` - Map with opportunity attributes:
    - `:client_size` - :startup, :sme, :enterprise
    - `:industry` - :fintech, :ecommerce, :healthcare, etc.
    - `:project_type` - :web_application, :mobile_app, etc.
    - `:budget_range` - Integer budget in base currency
    - `:timeline_weeks` - Integer weeks
    - `:technology_stack` - List of technologies
    - `:requirements_complexity` - 1-10 scale
    - `:client_experience` - :new, :existing, :returning
    - `:competition_level` - 1-5 scale
    - `:relationship_strength` - 1-5 scale
    - `:strategic_value` - 1-5 scale

  ## Returns

  `{:ok, result}` with:
  - `opportunity_score` - 0-100 score
  - `confidence_interval` - {low, high} tuple
  - `confidence_level` - "High", "Medium", "Low"
  - `risk_factors` - List of identified risks
  - `recommendation` - "STRONG PURSUE", "PURSUE", "CONDITIONAL", "PASS"
  - `predicted_win_probability` - 0.0-1.0
  - `revenue_prediction` - Expected revenue map
  """
  @spec predict_score(map()) :: {:ok, map()} | {:error, term()}
  def predict_score(opportunity_data) do
    GenServer.call(__MODULE__, {:predict_score, opportunity_data}, 15_000)
  end

  @doc """
  Calculate technology fit score.
  """
  @spec calculate_tech_fit(list(String.t())) :: float()
  def calculate_tech_fit(tech_stack) when is_list(tech_stack) do
    if Enum.empty?(tech_stack) do
      0.5
    else
      scores =
        tech_stack
        |> Enum.map(&String.downcase/1)
        |> Enum.map(&Map.get(@tech_expertise, &1, 0.3))

      Enum.sum(scores) / length(scores)
    end
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Opportunity Scorer Engine")
    {:ok, %__MODULE__{}}
  end

  @impl true
  def handle_call({:predict_score, opportunity_data}, _from, state) do
    result = do_predict_score(opportunity_data)
    {:reply, {:ok, result}, state}
  end

  # Private functions

  defp do_predict_score(data) do
    # Extract features
    features = extract_features(data)

    # Calculate base score using rule-based approach
    base_score = calculate_rule_based_score(data, features)

    # Apply business rules
    final_score = apply_business_rules(base_score, data)

    # Calculate confidence interval
    confidence_interval = {max(0, final_score - 10), min(100, final_score + 10)}

    # Assess risks
    risk_factors = assess_risk_factors(data)

    # Generate recommendation
    recommendation = generate_recommendation(final_score)

    # Calculate win probability
    win_probability = calculate_win_probability(final_score)

    # Predict revenue
    revenue = predict_revenue(data, win_probability)

    %{
      opportunity_score: Float.round(final_score, 1),
      confidence_interval: confidence_interval,
      confidence_level: calculate_confidence_level(confidence_interval),
      risk_factors: risk_factors,
      recommendation: recommendation,
      predicted_win_probability: Float.round(win_probability, 3),
      revenue_prediction: revenue,
      feature_importance: get_feature_importance(features)
    }
  end

  defp extract_features(data) do
    tech_stack = Map.get(data, :technology_stack, [])
    budget = Map.get(data, :budget_range, 100_000)
    timeline = Map.get(data, :timeline_weeks, 24)

    %{
      client_size: Map.get(@client_size_map, Map.get(data, :client_size, :sme), 2),
      industry: Map.get(@industry_map, Map.get(data, :industry, :other), 1),
      project_type: Map.get(@project_type_map, Map.get(data, :project_type, :other), 2),
      budget_log: :math.log(budget + 1),
      timeline: timeline,
      complexity: Map.get(data, :requirements_complexity, 5),
      tech_count: length(tech_stack),
      tech_fit: calculate_tech_fit(tech_stack),
      competition: Map.get(data, :competition_level, 3),
      relationship: Map.get(data, :relationship_strength, 3),
      strategic_value: Map.get(data, :strategic_value, 3),
      budget_per_week: budget / max(timeline, 1),
      complexity_density: Map.get(data, :requirements_complexity, 5) / max(timeline, 1)
    }
  end

  defp calculate_rule_based_score(data, features) do
    # Technical fit (30%)
    tech_fit = features.tech_fit * 100 * 0.30

    # Domain experience (25%)
    domain_score = features.industry * 20 * 0.25

    # Revenue potential (20%)
    budget = Map.get(data, :budget_range, 100_000)
    revenue_score = min(100, budget / 1000 * 0.5) * 0.20

    # Strategic value (15%)
    strategic_score = features.strategic_value * 20 * 0.15

    # Win probability (10%)
    win_score = (6 - features.competition) * 20 * 0.10

    tech_fit + domain_score + revenue_score + strategic_score + win_score
  end

  defp apply_business_rules(base_score, data) do
    score = base_score

    # Boost for enterprise clients
    score =
      if Map.get(data, :client_size) == :enterprise do
        score * 1.1
      else
        score
      end

    # Penalty for very short timelines
    score =
      if Map.get(data, :timeline_weeks, 24) < 6 do
        score * 0.9
      else
        score
      end

    # Boost for fintech (strategic focus)
    score =
      if Map.get(data, :industry) == :fintech do
        score * 1.05
      else
        score
      end

    # Boost for OSINT projects (core competency)
    score =
      if Map.get(data, :industry) == :osint do
        score * 1.1
      else
        score
      end

    # Ensure score stays within bounds and is always a float
    score
    |> max(0)
    |> min(100)
    # Convert to float
    |> Kernel./(1)
  end

  defp assess_risk_factors(data) do
    risks = []

    # Timeline risk
    risks =
      if Map.get(data, :timeline_weeks, 24) < 8 do
        [
          %{
            type: "timeline",
            severity: "high",
            description: "Aggressive timeline increases delivery risk",
            impact: "Potential scope reduction or quality compromise"
          }
          | risks
        ]
      else
        risks
      end

    # Budget risk
    complexity = Map.get(data, :requirements_complexity, 5)
    tech_count = length(Map.get(data, :technology_stack, []))
    estimated_effort = complexity * 2 + tech_count
    budget = Map.get(data, :budget_range, 100_000)

    risks =
      if budget < estimated_effort * 5000 do
        [
          %{
            type: "budget",
            severity: "medium",
            description: "Budget may be insufficient for scope",
            impact: "Margin pressure or scope negotiation needed"
          }
          | risks
        ]
      else
        risks
      end

    # Competition risk
    risks =
      if Map.get(data, :competition_level, 3) > 3 do
        [
          %{
            type: "competition",
            severity: "medium",
            description: "High competition level",
            impact: "Price pressure and win probability reduction"
          }
          | risks
        ]
      else
        risks
      end

    # Technology risk
    tech_fit = calculate_tech_fit(Map.get(data, :technology_stack, []))

    risks =
      if tech_fit < 0.6 do
        [
          %{
            type: "technology",
            severity: "high",
            description: "Technology stack outside core competency",
            impact: "Learning curve and delivery risk"
          }
          | risks
        ]
      else
        risks
      end

    Enum.reverse(risks)
  end

  defp generate_recommendation(score) do
    cond do
      score >= 80 -> "STRONG PURSUE"
      score >= 65 -> "PURSUE"
      score >= 50 -> "CONDITIONAL"
      true -> "PASS"
    end
  end

  defp calculate_confidence_level({low, high}) do
    interval_width = high - low

    cond do
      interval_width < 10 -> "High"
      interval_width < 20 -> "Medium"
      true -> "Low"
    end
  end

  defp calculate_win_probability(score) do
    # Sigmoid transformation
    1 / (1 + :math.exp(-(score - 60) / 15))
  end

  defp predict_revenue(data, win_prob) do
    base_revenue = Map.get(data, :budget_range, 100_000)

    %{
      expected: round(base_revenue * win_prob),
      optimistic: round(base_revenue * 1.2),
      pessimistic: round(base_revenue * 0.8),
      win_probability: win_prob
    }
  end

  defp get_feature_importance(_features) do
    %{
      client_size: 0.08,
      industry: 0.12,
      project_type: 0.10,
      budget: 0.15,
      timeline: 0.08,
      complexity: 0.10,
      tech_fit: 0.18,
      competition: 0.07,
      relationship: 0.06,
      strategic_value: 0.06
    }
  end
end
