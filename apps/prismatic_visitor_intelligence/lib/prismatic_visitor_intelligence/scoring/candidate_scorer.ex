defmodule PrismaticVisitorIntelligence.Scoring.CandidateScorer do
  @moduledoc """
  Advanced Candidate Scoring Algorithm for People Data (Issue #178).

  This module implements multi-factor scoring for B2B role match assessment,
  providing explainable AI scoring with high accuracy for business intelligence.

  ## Scoring Factors and Weights

  1. **Role Inference Confidence (40%)** - How well the candidate's role matches requirements
  2. **Experience Match (25%)** - Professional experience alignment
  3. **Company Size/Type Fit (20%)** - Organization compatibility
  4. **Contact Data Quality (10%)** - Reachability and data completeness
  5. **Social Presence Strength (5%)** - Professional network visibility

  ## Risk Assessment Approach

  The algorithm implements a comprehensive risk-based scoring system that:
  - Provides confidence intervals for each factor
  - Generates explainable match reasoning
  - Supports threshold-based shortlisting
  - Enables comparative ranking

  ## Output Format

  Each scored candidate includes:
  - Composite match score (0-100)
  - Individual factor scores
  - Confidence intervals
  - Match explanations
  - Risk indicators
  """

  require Logger

  alias PrismaticVisitorIntelligence.Guards.EpistemicGuard
  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine

  # Scoring weights (must sum to 1.0)
  @role_weight 0.40
  @experience_weight 0.25
  @company_fit_weight 0.20
  @contact_quality_weight 0.10
  @social_presence_weight 0.05

  # Confidence thresholds
  @high_confidence 0.8
  @medium_confidence 0.5
  @low_confidence_penalty 0.7

  # Risk indicators
  @risk_thresholds %{
    high: 0.75,
    medium: 0.50,
    low: 0.25
  }

  @type candidate :: %{
    id: String.t(),
    name: String.t(),
    role: String.t() | nil,
    company: map() | nil,
    experience: map() | nil,
    contact_data: map() | nil,
    social_profiles: list() | nil,
    behavioral_data: map() | nil
  }

  @type scoring_result :: %{
    candidate_id: String.t(),
    composite_score: float(),
    confidence_level: :high | :medium | :low,
    epistemic_confidence: float(),
    factor_scores: %{
      role_inference: float(),
      experience: float(),
      company_fit: float(),
      contact_quality: float(),
      social_presence: float()
    },
    confidence_intervals: %{
      lower_bound: float(),
      upper_bound: float()
    },
    match_explanations: list(String.t()),
    risk_indicators: list(atom()),
    recommendations: list(String.t()),
    timestamp: DateTime.t()
  }

  @type scoring_criteria :: %{
    target_role: String.t(),
    required_experience: map(),
    ideal_company_profile: map(),
    priority_factors: list(atom()),
    minimum_thresholds: map()
  }

  @doc """
  Scores a single candidate against the provided criteria.

  ## Examples

      iex> candidate = %{
      ...>   id: "cand_123",
      ...>   name: "John Doe",
      ...>   role: "VP Engineering",
      ...>   company: %{size: "mid_market", industry: "saas"},
      ...>   experience: %{years: 10, domains: ["cloud", "ai"]},
      ...>   contact_data: %{email: "john@example.com", phone: "+1234567890"},
      ...>   social_profiles: ["linkedin", "github"]
      ...> }
      iex> criteria = %{
      ...>   target_role: "Engineering Leader",
      ...>   required_experience: %{min_years: 8, domains: ["cloud"]},
      ...>   ideal_company_profile: %{size: "mid_market"},
      ...>   priority_factors: [:role_inference, :experience],
      ...>   minimum_thresholds: %{composite: 0.6}
      ...> }
      iex> CandidateScorer.score_candidate(candidate, criteria)
      {:ok, %{composite_score: 0.85, confidence_level: :high, ...}}
  """
  @spec score_candidate(candidate(), scoring_criteria()) :: {:ok, scoring_result()} | {:error, String.t()}
  def score_candidate(candidate, criteria) do
    with {:ok, role_score} <- calculate_role_inference_score(candidate, criteria),
         {:ok, exp_score} <- calculate_experience_score(candidate, criteria),
         {:ok, company_score} <- calculate_company_fit_score(candidate, criteria),
         {:ok, contact_score} <- calculate_contact_quality_score(candidate),
         {:ok, social_score} <- calculate_social_presence_score(candidate) do

      # STEP A FIX: Extract epistemic confidence from role inference (not business score)
      # This is the confidence from RoleHypothesisEngine about visitor identity, not match quality
      epistemic_confidence = extract_epistemic_confidence(candidate)

      # Calculate composite score
      composite = calculate_composite_score(%{
        role_inference: role_score,
        experience: exp_score,
        company_fit: company_score,
        contact_quality: contact_score,
        social_presence: social_score
      })

      # Generate confidence intervals
      confidence_intervals = calculate_confidence_intervals(composite, %{
        role_inference: role_score,
        experience: exp_score,
        company_fit: company_score,
        contact_quality: contact_score,
        social_presence: social_score
      })

      # Determine overall confidence level
      confidence_level = determine_confidence_level(composite, confidence_intervals)

      # Generate explanations
      explanations = generate_match_explanations(candidate, criteria, %{
        role_inference: role_score,
        experience: exp_score,
        company_fit: company_score,
        contact_quality: contact_score,
        social_presence: social_score
      })

      # Identify risks
      risk_indicators = identify_risk_indicators(candidate, composite, %{
        role_inference: role_score,
        experience: exp_score,
        company_fit: company_score,
        contact_quality: contact_score,
        social_presence: social_score
      })

      # Generate recommendations
      recommendations = generate_recommendations(candidate, criteria, composite, risk_indicators)

      {:ok, %{
        candidate_id: candidate.id,
        composite_score: Float.round(composite, 3),
        confidence_level: confidence_level,
        epistemic_confidence: Float.round(epistemic_confidence, 3),
        factor_scores: %{
          role_inference: Float.round(role_score, 3),
          experience: Float.round(exp_score, 3),
          company_fit: Float.round(company_score, 3),
          contact_quality: Float.round(contact_score, 3),
          social_presence: Float.round(social_score, 3)
        },
        confidence_intervals: confidence_intervals,
        match_explanations: explanations,
        risk_indicators: risk_indicators,
        recommendations: recommendations,
        timestamp: DateTime.utc_now()
      }}
    else
      {:error, reason} -> {:error, "Scoring failed: #{reason}"}
    end
  end

  @doc """
  Scores multiple candidates and returns a ranked shortlist.

  ## Examples

      iex> candidates = [candidate1, candidate2, candidate3]
      iex> criteria = %{target_role: "CTO", ...}
      iex> CandidateScorer.score_and_rank(candidates, criteria, top_n: 5)
      {:ok, [%{candidate_id: "1", composite_score: 0.92, rank: 1}, ...]}
  """
  @spec score_and_rank(list(candidate()), scoring_criteria(), keyword()) ::
    {:ok, list(scoring_result())} | {:error, String.t()}
  def score_and_rank(candidates, criteria, opts \\ []) do
    top_n = Keyword.get(opts, :top_n, 10)
    min_score = Keyword.get(opts, :min_score, 0.0)

    # Score all candidates in parallel for efficiency
    scored_results = candidates
    |> Task.async_stream(fn candidate ->
      score_candidate(candidate, criteria)
    end, max_concurrency: System.schedulers_online())
    |> Enum.reduce([], fn
      {:ok, {:ok, result}}, acc -> [result | acc]
      {:ok, {:error, _reason}}, acc -> acc
      {:exit, _reason}, acc -> acc
    end)
    |> Enum.filter(fn result -> result.composite_score >= min_score end)
    |> Enum.sort_by(& &1.composite_score, :desc)
    |> Enum.take(top_n)
    |> Enum.with_index(1)
    |> Enum.map(fn {result, rank} ->
      Map.put(result, :rank, rank)
    end)

    {:ok, scored_results}
  end

  # Private functions for individual scoring factors

  @spec calculate_role_inference_score(candidate(), scoring_criteria()) ::
    {:ok, float()} | {:error, String.t()}
  defp calculate_role_inference_score(candidate, criteria) do
    cond do
      # Use behavioral data if available
      Map.get(candidate, :behavioral_data, %{}) != nil ->
        infer_role_from_behavior(candidate, criteria)

      # Use explicit role if available
      Map.get(candidate, :role, nil) != nil ->
        match_explicit_role(candidate.role, criteria.target_role)

      # Fallback to basic inference
      true ->
        {:ok, 0.3}
    end
  end

  @spec infer_role_from_behavior(candidate(), scoring_criteria()) ::
    {:ok, float()} | {:error, String.t()}
  defp infer_role_from_behavior(candidate, criteria) do
    # Use RoleEngine for advanced inference
    result = RoleHypothesisEngine.infer_role(candidate.behavioral_data)

    # RoleEngine returns a map with primary_role field
    if Map.get(result, :primary_role) do
      inferred_role = Map.get(result.primary_role, :role, "Unknown")
      confidence_score = Map.get(result.primary_role, :confidence, 0.5)

      base_score = calculate_role_similarity(inferred_role, criteria.target_role)

      # Apply confidence penalty for low confidence inferences
      adjusted_score = if confidence_score < @medium_confidence do
        base_score * @low_confidence_penalty
      else
        base_score
      end

      {:ok, adjusted_score}
    else
      # Fallback to role title matching
      match_explicit_role(Map.get(candidate, :role, "Unknown"), criteria.target_role)
    end
  end

  # STEP A: Extract epistemic confidence from candidate data.
  #
  # This returns the RoleHypothesisEngine confidence about WHO the visitor is,
  # NOT the business match score. Used for PII redaction threshold.
  #
  # Returns:
  # - Role inference confidence from RoleHypothesisEngine if behavioral_data present
  # - 0.0 (fail closed) if no epistemic confidence available
  #
  # NOTE: This is different from composite_score (business match) or
  # factor_scores.role_inference (role similarity).
  @spec extract_epistemic_confidence(candidate()) :: float()
  defp extract_epistemic_confidence(candidate) do
    cond do
      # Best case: behavioral data available, run role inference
      Map.get(candidate, :behavioral_data, %{}) != nil ->
        result = RoleHypothesisEngine.infer_role(candidate.behavioral_data)
        get_in(result, [:primary_role, :confidence]) || 0.0

      # No behavioral data: fail closed
      true ->
        0.0
    end
  end

  @spec match_explicit_role(String.t(), String.t()) :: {:ok, float()} | {:error, String.t()}
  defp match_explicit_role(candidate_role, target_role) do
    score = calculate_role_similarity(candidate_role, target_role)
    {:ok, score}
  end

  @spec calculate_role_similarity(String.t(), String.t()) :: float()
  defp calculate_role_similarity(role1, role2) do
    # Normalize role titles
    norm_role1 = normalize_role_title(role1)
    norm_role2 = normalize_role_title(role2)

    cond do
      # Exact match
      norm_role1 == norm_role2 -> 1.0

      # Same category (e.g., both engineering leaders)
      same_role_category?(norm_role1, norm_role2) -> 0.85

      # Related roles (e.g., CTO and VP Engineering)
      related_roles?(norm_role1, norm_role2) -> 0.70

      # Same level but different function
      same_seniority_level?(norm_role1, norm_role2) -> 0.50

      # Default low score for unrelated roles
      true -> 0.20
    end
  end

  @spec normalize_role_title(String.t()) :: String.t()
  defp normalize_role_title(role) do
    role
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, "")
    |> String.trim()
  end

  @spec same_role_category?(String.t(), String.t()) :: boolean()
  defp same_role_category?(role1, role2) do
    categories = %{
      engineering: ~w[cto vp_engineering engineering_director engineering_manager developer engineer],
      product: ~w[cpo vp_product product_director product_manager],
      sales: ~w[cro vp_sales sales_director sales_manager account_executive],
      marketing: ~w[cmo vp_marketing marketing_director marketing_manager],
      finance: ~w[cfo vp_finance finance_director controller],
      operations: ~w[coo vp_operations operations_director operations_manager]
    }

    Enum.any?(categories, fn {_category, roles} ->
      String.contains?(role1, roles) and String.contains?(role2, roles)
    end)
  end

  @spec related_roles?(String.t(), String.t()) :: boolean()
  defp related_roles?(role1, role2) do
    related_pairs = [
      {"cto", "vp_engineering"},
      {"ceo", "president"},
      {"product_manager", "product_owner"},
      {"sales_manager", "account_manager"},
      {"data_scientist", "data_analyst"},
      {"devops", "sre"}
    ]

    Enum.any?(related_pairs, fn {r1, r2} ->
      (String.contains?(role1, r1) and String.contains?(role2, r2)) or
      (String.contains?(role1, r2) and String.contains?(role2, r1))
    end)
  end

  @spec same_seniority_level?(String.t(), String.t()) :: boolean()
  defp same_seniority_level?(role1, role2) do
    c_level = ~w[ceo cto cfo cmo coo cpo cro ciso]
    vp_level = ~w[vp vice_president evp svp]
    director_level = ~w[director senior_director]
    manager_level = ~w[manager senior_manager]
    ic_level = ~w[engineer analyst specialist associate]

    levels = [c_level, vp_level, director_level, manager_level, ic_level]

    Enum.any?(levels, fn level ->
      Enum.any?(level, &String.contains?(role1, &1)) and
      Enum.any?(level, &String.contains?(role2, &1))
    end)
  end

  @spec calculate_experience_score(candidate(), scoring_criteria()) ::
    {:ok, float()} | {:error, String.t()}
  defp calculate_experience_score(candidate, criteria) do
    experience = Map.get(candidate, :experience, %{})
    required = criteria.required_experience

    # Calculate years of experience score
    years_score = calculate_years_score(
      Map.get(experience, :years, 0),
      Map.get(required, :min_years, 0),
      Map.get(required, :ideal_years, Map.get(required, :min_years, 5))
    )

    # Calculate domain expertise score
    domain_score = calculate_domain_score(
      Map.get(experience, :domains, []),
      Map.get(required, :domains, [])
    )

    # Calculate skills match score
    skills_score = calculate_skills_score(
      Map.get(experience, :skills, []),
      Map.get(required, :skills, [])
    )

    # Calculate industry experience score
    industry_score = calculate_industry_score(
      Map.get(experience, :industries, []),
      Map.get(required, :industries, [])
    )

    # Weighted average of experience factors
    final_score =
      years_score * 0.3 +
      domain_score * 0.3 +
      skills_score * 0.25 +
      industry_score * 0.15

    {:ok, final_score}
  end

  @spec calculate_years_score(integer(), integer(), integer()) :: float()
  defp calculate_years_score(actual_years, min_years, ideal_years) do
    cond do
      min_years == 0 and ideal_years == 0 ->
        # No experience requirements
        1.0

      actual_years < min_years and min_years > 0 ->
        # Penalize for insufficient experience
        max(0.0, actual_years / min_years * 0.7)

      actual_years <= ideal_years and ideal_years > min_years ->
        # Full score within ideal range
        0.7 + (actual_years - min_years) / max(1, ideal_years - min_years) * 0.3

      actual_years <= ideal_years * 1.5 and ideal_years > 0 ->
        # Slight bonus for extra experience
        min(1.0, 1.0 + (actual_years - ideal_years) / ideal_years * 0.1)

      true ->
        # Plateau for very senior candidates
        1.0
    end
  end

  @spec calculate_domain_score(list(String.t()), list(String.t())) :: float()
  defp calculate_domain_score(candidate_domains, required_domains) do
    if required_domains == [] do
      1.0
    else
      matched = MapSet.intersection(
        MapSet.new(candidate_domains),
        MapSet.new(required_domains)
      )

      MapSet.size(matched) / length(required_domains)
    end
  end

  @spec calculate_skills_score(list(String.t()), list(String.t())) :: float()
  defp calculate_skills_score(candidate_skills, required_skills) do
    if required_skills == [] do
      1.0
    else
      # Normalize skills for better matching
      norm_candidate = Enum.map(candidate_skills, &String.downcase/1)
      norm_required = Enum.map(required_skills, &String.downcase/1)

      matched = MapSet.intersection(
        MapSet.new(norm_candidate),
        MapSet.new(norm_required)
      )

      # Calculate match percentage with partial credit for related skills
      base_score = MapSet.size(matched) / length(norm_required)

      # Add partial credit for related skills
      partial_matches = Enum.count(norm_required, fn req_skill ->
        Enum.any?(norm_candidate, fn cand_skill ->
          String.contains?(cand_skill, req_skill) or String.contains?(req_skill, cand_skill)
        end)
      end)

      partial_score = (partial_matches - MapSet.size(matched)) / length(norm_required) * 0.5

      min(1.0, base_score + partial_score)
    end
  end

  @spec calculate_industry_score(list(String.t()), list(String.t())) :: float()
  defp calculate_industry_score(candidate_industries, preferred_industries) do
    if preferred_industries == [] do
      1.0
    else
      matched = MapSet.intersection(
        MapSet.new(candidate_industries),
        MapSet.new(preferred_industries)
      )

      # Industry match is less strict - any match is good
      if MapSet.size(matched) > 0, do: 1.0, else: 0.5
    end
  end

  @spec calculate_company_fit_score(candidate(), scoring_criteria()) ::
    {:ok, float()} | {:error, String.t()}
  defp calculate_company_fit_score(candidate, criteria) do
    company = Map.get(candidate, :company, %{})
    ideal_profile = criteria.ideal_company_profile || %{}

    # Calculate company size match
    size_score = calculate_company_size_score(
      Map.get(company, :size, nil),
      Map.get(ideal_profile, :size, nil)
    )

    # Calculate industry match
    industry_score = calculate_company_industry_score(
      Map.get(company, :industry, nil),
      Map.get(ideal_profile, :industry, nil)
    )

    # Calculate company type match (startup, enterprise, etc.)
    type_score = calculate_company_type_score(
      Map.get(company, :type, nil),
      Map.get(ideal_profile, :type, nil)
    )

    # Calculate tech stack compatibility
    tech_score = calculate_tech_stack_score(
      Map.get(company, :tech_stack, []),
      Map.get(ideal_profile, :tech_stack, [])
    )

    # Weighted average
    final_score =
      size_score * 0.35 +
      industry_score * 0.30 +
      type_score * 0.20 +
      tech_score * 0.15

    {:ok, final_score}
  end

  @spec calculate_company_size_score(String.t() | nil, String.t() | nil) :: float()
  defp calculate_company_size_score(nil, _), do: 0.5
  defp calculate_company_size_score(_, nil), do: 1.0
  defp calculate_company_size_score(actual_size, ideal_size) do
    size_map = %{
      "startup" => 1,
      "small" => 2,
      "mid_market" => 3,
      "enterprise" => 4,
      "fortune_500" => 5
    }

    actual_val = size_map[actual_size] || 3
    ideal_val = size_map[ideal_size] || 3

    # Calculate proximity score
    distance = abs(actual_val - ideal_val)

    case distance do
      0 -> 1.0
      1 -> 0.8
      2 -> 0.6
      3 -> 0.4
      _ -> 0.2
    end
  end

  @spec calculate_company_industry_score(String.t() | nil, String.t() | nil) :: float()
  defp calculate_company_industry_score(nil, _), do: 0.5
  defp calculate_company_industry_score(_, nil), do: 1.0
  defp calculate_company_industry_score(actual_industry, ideal_industry) do
    if actual_industry == ideal_industry do
      1.0
    else
      # Check for related industries
      if related_industries?(actual_industry, ideal_industry) do
        0.75
      else
        0.5
      end
    end
  end

  @spec related_industries?(String.t(), String.t()) :: boolean()
  defp related_industries?(ind1, ind2) do
    related_groups = [
      ["saas", "software", "technology", "cloud"],
      ["finance", "fintech", "banking", "insurance"],
      ["healthcare", "healthtech", "medical", "pharma"],
      ["retail", "ecommerce", "consumer"],
      ["media", "entertainment", "advertising", "marketing"]
    ]

    Enum.any?(related_groups, fn group ->
      ind1 in group and ind2 in group
    end)
  end

  @spec calculate_company_type_score(String.t() | nil, String.t() | nil) :: float()
  defp calculate_company_type_score(nil, _), do: 0.5
  defp calculate_company_type_score(_, nil), do: 1.0
  defp calculate_company_type_score(actual_type, ideal_type) do
    if actual_type == ideal_type, do: 1.0, else: 0.6
  end

  @spec calculate_tech_stack_score(list(String.t()), list(String.t())) :: float()
  defp calculate_tech_stack_score(_, []), do: 1.0
  defp calculate_tech_stack_score([], _), do: 0.3
  defp calculate_tech_stack_score(company_stack, ideal_stack) do
    matched = MapSet.intersection(
      MapSet.new(company_stack),
      MapSet.new(ideal_stack)
    )

    MapSet.size(matched) / length(ideal_stack)
  end

  @spec calculate_contact_quality_score(candidate()) :: {:ok, float()} | {:error, String.t()}
  defp calculate_contact_quality_score(candidate) do
    contact_data = Map.get(candidate, :contact_data, %{})

    # Score components
    email_score = score_email_quality(Map.get(contact_data, :email, nil))
    phone_score = score_phone_quality(Map.get(contact_data, :phone, nil))
    linkedin_score = score_linkedin_quality(Map.get(contact_data, :linkedin, nil))
    verified_score = if Map.get(contact_data, :verified, nil), do: 1.0, else: 0.5

    # Check data freshness
    freshness_score = calculate_data_freshness(Map.get(contact_data, :last_updated, nil))

    # Weighted average
    final_score =
      email_score * 0.35 +
      phone_score * 0.20 +
      linkedin_score * 0.25 +
      verified_score * 0.10 +
      freshness_score * 0.10

    {:ok, final_score}
  end

  @spec score_email_quality(String.t() | nil) :: float()
  defp score_email_quality(nil), do: 0.0
  defp score_email_quality(email) do
    cond do
      # Professional email domain
      Regex.match?(~r/@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/, email) and
      not String.contains?(email, ["gmail", "yahoo", "hotmail", "outlook"]) -> 1.0

      # Valid personal email
      Regex.match?(~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/, email) -> 0.7

      # Invalid format
      true -> 0.2
    end
  end

  @spec score_phone_quality(String.t() | nil) :: float()
  defp score_phone_quality(nil), do: 0.0
  defp score_phone_quality(phone) do
    # Basic phone validation
    if Regex.match?(~r/^[\+]?[\d\s\-\(\)]+$/, phone) and String.length(phone) >= 10 do
      1.0
    else
      0.3
    end
  end

  @spec score_linkedin_quality(String.t() | nil) :: float()
  defp score_linkedin_quality(nil), do: 0.0
  defp score_linkedin_quality(linkedin) do
    if String.contains?(linkedin, "linkedin.com/in/") do
      1.0
    else
      0.3
    end
  end

  @spec calculate_data_freshness(DateTime.t() | nil) :: float()
  defp calculate_data_freshness(nil), do: 0.5
  defp calculate_data_freshness(last_updated) do
    days_old = DateTime.diff(DateTime.utc_now(), last_updated, :day)

    cond do
      days_old <= 30 -> 1.0
      days_old <= 90 -> 0.8
      days_old <= 180 -> 0.6
      days_old <= 365 -> 0.4
      true -> 0.2
    end
  end

  @spec calculate_social_presence_score(candidate()) :: {:ok, float()} | {:error, String.t()}
  defp calculate_social_presence_score(candidate) do
    profiles = Map.get(candidate, :social_profiles, [])

    # Professional networks
    professional_networks = ["linkedin", "github", "stackoverflow", "angel"]
    professional_score = Enum.count(profiles, &(&1 in professional_networks)) / 4

    # Activity indicators
    activity = Map.get(candidate, :social_activity, %{})
    activity_score = calculate_activity_score(activity)

    # Network size and influence
    influence_score = calculate_influence_score(Map.get(candidate, :social_metrics, %{}))

    # Weighted average
    final_score =
      professional_score * 0.5 +
      activity_score * 0.3 +
      influence_score * 0.2

    {:ok, final_score}
  end

  @spec calculate_activity_score(map()) :: float()
  defp calculate_activity_score(activity) do
    recent_posts = Map.get(activity, :recent_posts, 0)
    recent_engagement = Map.get(activity, :recent_engagement, 0)

    cond do
      recent_posts > 10 and recent_engagement > 50 -> 1.0
      recent_posts > 5 and recent_engagement > 20 -> 0.8
      recent_posts > 0 or recent_engagement > 0 -> 0.5
      true -> 0.2
    end
  end

  @spec calculate_influence_score(map()) :: float()
  defp calculate_influence_score(metrics) do
    followers = Map.get(metrics, :followers, 0)
    connections = Map.get(metrics, :connections, 0)

    cond do
      followers > 5000 or connections > 1000 -> 1.0
      followers > 1000 or connections > 500 -> 0.8
      followers > 500 or connections > 200 -> 0.6
      followers > 100 or connections > 50 -> 0.4
      true -> 0.2
    end
  end

  @spec calculate_composite_score(map()) :: float()
  defp calculate_composite_score(factor_scores) do
    factor_scores.role_inference * @role_weight +
    factor_scores.experience * @experience_weight +
    factor_scores.company_fit * @company_fit_weight +
    factor_scores.contact_quality * @contact_quality_weight +
    factor_scores.social_presence * @social_presence_weight
  end

  @spec calculate_confidence_intervals(float(), map()) :: map()
  defp calculate_confidence_intervals(composite_score, factor_scores) do
    # Calculate standard deviation across factors
    scores = Map.values(factor_scores)
    mean = Enum.sum(scores) / length(scores)

    variance = scores
    |> Enum.map(fn score -> :math.pow(score - mean, 2) end)
    |> Enum.sum()
    |> Kernel./(length(scores))

    std_dev = :math.sqrt(variance)

    # Calculate confidence interval (95% confidence)
    margin_of_error = std_dev * 1.96 / :math.sqrt(length(scores))

    %{
      lower_bound: Float.round(max(0.0, composite_score - margin_of_error), 3),
      upper_bound: Float.round(min(1.0, composite_score + margin_of_error), 3),
      margin_of_error: Float.round(margin_of_error, 3),
      standard_deviation: Float.round(std_dev, 3)
    }
  end

  @spec determine_confidence_level(float(), map()) :: :high | :medium | :low
  defp determine_confidence_level(composite_score, confidence_intervals) do
    margin = confidence_intervals.margin_of_error

    cond do
      margin < 0.1 and composite_score > @high_confidence -> :high
      margin < 0.2 and composite_score > @medium_confidence -> :medium
      true -> :low
    end
  end

  @spec generate_match_explanations(candidate(), scoring_criteria(), map()) :: list(String.t())
  defp generate_match_explanations(candidate, criteria, factor_scores) do
    explanations = []

    # Role explanation
    explanations = if factor_scores.role_inference > 0.8 do
      ["Strong role alignment with #{criteria.target_role}" | explanations]
    else
      explanations
    end

    # Experience explanation
    explanations = if factor_scores.experience > 0.8 do
      experience_years = get_in(candidate, [:experience, :years]) || 0
      ["#{experience_years} years of relevant experience" | explanations]
    else
      explanations
    end

    # Company fit explanation
    explanations = if factor_scores.company_fit > 0.8 do
      company_size = get_in(candidate, [:company, :size]) || "unknown"
      ["Excellent company profile match (#{company_size})" | explanations]
    else
      explanations
    end

    # Contact quality explanation
    explanations = if factor_scores.contact_quality > 0.8 do
      ["High-quality verified contact information" | explanations]
    else
      explanations
    end

    # Social presence explanation
    explanations = if factor_scores.social_presence > 0.7 do
      ["Strong professional network presence" | explanations]
    else
      explanations
    end

    # Add weaknesses if needed
    explanations = if factor_scores.role_inference < 0.5 do
      ["Role alignment needs verification" | explanations]
    else
      explanations
    end

    explanations = if factor_scores.experience < 0.5 do
      ["Limited experience match" | explanations]
    else
      explanations
    end

    Enum.reverse(explanations)
  end

  @spec identify_risk_indicators(candidate(), float(), map()) :: list(atom())
  defp identify_risk_indicators(candidate, composite_score, factor_scores) do
    risks = []

    # Data quality risks
    contact_data = Map.get(candidate, :contact_data, %{})
    risks = if contact_data == nil or contact_data == %{} do
      [:missing_contact_data | risks]
    else
      risks
    end

    # Role mismatch risk
    risks = if factor_scores.role_inference < @risk_thresholds.low do
      [:role_mismatch_high | risks]
    else
      risks
    end

    # Experience gap risk
    risks = if factor_scores.experience < @risk_thresholds.medium do
      [:experience_gap | risks]
    else
      risks
    end

    # Stale data risk
    risks = if Map.get(candidate, :contact_data, %{}) && get_in(candidate, [:contact_data, :last_updated]) do
      days_old = DateTime.diff(DateTime.utc_now(), get_in(candidate, [:contact_data, :last_updated]), :day)
      if days_old > 180 do
        [:stale_data | risks]
      else
        risks
      end
    else
      risks
    end

    # Low confidence risk
    risks = if composite_score < @risk_thresholds.medium do
      [:low_overall_match | risks]
    else
      risks
    end

    # Unverified candidate risk
    risks = if Map.get(candidate, :contact_data, %{}) && not get_in(candidate, [:contact_data, :verified]) do
      [:unverified_candidate | risks]
    else
      risks
    end

    risks
  end

  @spec generate_recommendations(candidate(), scoring_criteria(), float(), list(atom())) :: list(String.t())
  defp generate_recommendations(candidate, criteria, composite_score, risk_indicators) do
    recommendations = []

    # High-score recommendations
    recommendations = if composite_score > @risk_thresholds.high do
      ["Priority candidate - schedule immediate outreach" | recommendations]
    else
      recommendations
    end

    # Medium-score recommendations
    recommendations = if composite_score > @risk_thresholds.medium and composite_score <= @risk_thresholds.high do
      ["Good potential match - verify role alignment before outreach" | recommendations]
    else
      recommendations
    end

    # Risk-based recommendations
    recommendations = if :missing_contact_data in risk_indicators do
      ["Enrich contact data before outreach" | recommendations]
    else
      recommendations
    end

    recommendations = if :role_mismatch_high in risk_indicators do
      ["Conduct role verification through behavioral analysis" | recommendations]
    else
      recommendations
    end

    recommendations = if :stale_data in risk_indicators do
      ["Update candidate information from recent sources" | recommendations]
    else
      recommendations
    end

    recommendations = if :unverified_candidate in risk_indicators do
      ["Verify candidate identity and current position" | recommendations]
    else
      recommendations
    end

    # Experience-based recommendations
    recommendations = if Map.get(candidate, :experience, nil) && criteria.required_experience do
      years_gap = (Map.get(criteria.required_experience, :min_years, 0) - (get_in(candidate, [:experience, :years]) || 0))
      if years_gap > 2 do
        ["Consider for more junior position or mentorship program" | recommendations]
      else
        recommendations
      end
    else
      recommendations
    end

    Enum.reverse(recommendations)
  end

  @doc """
  Generates a detailed scoring report for a candidate.

  ## Examples

      iex> result = %{composite_score: 0.85, ...}
      iex> CandidateScorer.generate_scoring_report(result, candidate, criteria)
      {:ok, "# Candidate Scoring Report\\n\\n..."}
  """
  @spec generate_scoring_report(scoring_result(), candidate(), scoring_criteria()) ::
    {:ok, String.t()} | {:error, String.t()}
  def generate_scoring_report(result, candidate, criteria) do
    # STEP A FIX: Use epistemic_confidence (identity confidence) not composite_score (business match)
    # epistemic_confidence comes from RoleHypothesisEngine, indicates confidence in WHO visitor is
    # composite_score is business metric, indicates match quality for target role
    redacted_candidate = EpistemicGuard.redact_pii_if_needed(candidate, result.epistemic_confidence)

    # Extract complex expressions to avoid heredoc interpolation issues
    candidate_role = Map.get(redacted_candidate, :role, "Not specified")
    candidate_company_name = get_in(redacted_candidate, [:company, :name]) || "Not specified"
    candidate_company_size = get_in(redacted_candidate, [:company, :size]) || "Unknown size"
    candidate_experience_years = get_in(redacted_candidate, [:experience, :years]) || "Unknown"
    candidate_contact_verified = if get_in(redacted_candidate, [:company, :verified]), do: "Yes", else: "No"

    report = """
    # Candidate Scoring Report

    **Generated**: #{DateTime.to_iso8601(result.timestamp)}
    **Candidate ID**: #{result.candidate_id}
    **Target Role**: #{criteria.target_role}

    ## Executive Summary

    **Overall Match Score**: #{Float.round(result.composite_score * 100, 1)}%
    **Confidence Level**: #{result.confidence_level |> to_string() |> String.upcase()}
    **Recommendation**: #{if result.composite_score > 0.75, do: "PROCEED", else: "REVIEW"}

    ## Detailed Scoring Breakdown

    | Factor | Score | Weight | Contribution |
    |--------|-------|--------|--------------|
    | Role Inference | #{Float.round(result.factor_scores.role_inference * 100, 1)}% | #{@role_weight * 100}% | #{Float.round(result.factor_scores.role_inference * @role_weight * 100, 1)}% |
    | Experience Match | #{Float.round(result.factor_scores.experience * 100, 1)}% | #{@experience_weight * 100}% | #{Float.round(result.factor_scores.experience * @experience_weight * 100, 1)}% |
    | Company Fit | #{Float.round(result.factor_scores.company_fit * 100, 1)}% | #{@company_fit_weight * 100}% | #{Float.round(result.factor_scores.company_fit * @company_fit_weight * 100, 1)}% |
    | Contact Quality | #{Float.round(result.factor_scores.contact_quality * 100, 1)}% | #{@contact_quality_weight * 100}% | #{Float.round(result.factor_scores.contact_quality * @contact_quality_weight * 100, 1)}% |
    | Social Presence | #{Float.round(result.factor_scores.social_presence * 100, 1)}% | #{@social_presence_weight * 100}% | #{Float.round(result.factor_scores.social_presence * @social_presence_weight * 100, 1)}% |

    ## Statistical Confidence

    - **Confidence Interval**: #{Float.round(result.confidence_intervals.lower_bound * 100, 1)}% - #{Float.round(result.confidence_intervals.upper_bound * 100, 1)}%
    - **Margin of Error**: ±#{Float.round(result.confidence_intervals.margin_of_error * 100, 1)}%
    - **Standard Deviation**: #{Float.round(result.confidence_intervals.standard_deviation * 100, 1)}%

    ## Match Explanations

    #{result.match_explanations |> Enum.map(fn exp -> "- #{exp}" end) |> Enum.join("\n")}

    ## Risk Assessment

    #{if result.risk_indicators != [] do
      "**Identified Risks:**\n" <>
      (result.risk_indicators |> Enum.map(fn risk -> "- #{risk |> to_string() |> String.replace("_", " ") |> String.upcase()}" end) |> Enum.join("\n"))
    else
      "No significant risks identified."
    end}

    ## Recommendations

    #{result.recommendations |> Enum.map(fn rec -> "- #{rec}" end) |> Enum.join("\n")}

    ## Candidate Profile Summary

    - **Name**: #{redacted_candidate.name}
    - **Current Role**: #{candidate_role}
    - **Company**: #{candidate_company_name} (#{candidate_company_size})
    - **Experience**: #{candidate_experience_years} years
    - **Contact Verified**: #{candidate_contact_verified}

    ---

    *This report was generated using the Prismatic Visitor Intelligence Candidate Scoring Algorithm v1.0*
    *Scoring methodology implements risk-based multi-factor assessment with explainable AI principles*
    #{if result.epistemic_confidence < 0.70, do: "\n⚠️ **EPISTEMIC NOTICE**: PII redacted due to epistemic confidence below 70% threshold (current: #{round(result.epistemic_confidence * 100)}%). This is a hypothesis, not verified identification.", else: ""}
    """

    {:ok, report}
  end

  @doc """
  Performs batch scoring with optimized parallel processing.

  ## Examples

      iex> candidates = [candidate1, candidate2, ...]
      iex> criteria = %{target_role: "CTO", ...}
      iex> CandidateScorer.batch_score(candidates, criteria, batch_size: 100)
      {:ok, %{scored: 950, failed: 50, results: [...]}}
  """
  @spec batch_score(list(candidate()), scoring_criteria(), keyword()) ::
    {:ok, map()} | {:error, String.t()}
  def batch_score(candidates, criteria, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 50)
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online() * 2)

    start_time = System.monotonic_time(:millisecond)

    # Process in batches for memory efficiency
    results = candidates
    |> Stream.chunk_every(batch_size)
    |> Task.async_stream(
      fn batch ->
        batch
        |> Enum.map(fn candidate ->
          case score_candidate(candidate, criteria) do
            {:ok, result} -> {:ok, result}
            {:error, reason} -> {:error, candidate.id, reason}
          end
        end)
      end,
      max_concurrency: max_concurrency,
      timeout: 30_000
    )
    |> Enum.reduce({[], []}, fn
      {:ok, batch_results}, {success, failures} ->
        {scored, failed} = Enum.split_with(batch_results, fn
          {:ok, _} -> true
          {:error, _, _} -> false
        end)
        {success ++ scored, failures ++ failed}

      {:exit, reason}, {success, failures} ->
        Logger.error("Batch scoring failed: #{inspect(reason)}")
        {success, [{:error, :batch, reason} | failures]}
    end)

    {scored_results, failed_results} = results

    duration = System.monotonic_time(:millisecond) - start_time

    Logger.info("Batch scoring completed: #{length(scored_results)} scored, #{length(failed_results)} failed in #{duration}ms")

    {:ok, %{
      scored: length(scored_results),
      failed: length(failed_results),
      duration_ms: duration,
      results: Enum.map(scored_results, fn {:ok, r} -> r end),
      failures: failed_results
    }}
  end
end
