defmodule PrismaticWeb.PeopleIntelligence.CandidateScorer do
  @moduledoc """
  Advanced candidate scoring engine for People Intelligence Pipeline.

  Implements multi-factor scoring algorithm that evaluates candidates based on:
  - Behavioral signals (engagement, intent)
  - Professional attributes (title, seniority)
  - Company fit (industry, size, tech stack)
  - Timing patterns (buying signals)

  ARCHER SUPREME Implementation #178
  """

  alias PrismaticVisitorIntelligence.Features.IntentExtractor
  alias PrismaticVisitorIntelligence.Features.TimingExtractor
  alias PrismaticVisitorIntelligence.Scoring.EngagementScorer

  @doc """
  Calculate comprehensive candidate score.

  Returns a score between 0.0 and 1.0 with breakdown by category.
  """
  @spec score_candidate(map()) :: map()
  def score_candidate(candidate_data) do
    scores = %{
      behavior_score: calculate_behavior_score(candidate_data),
      professional_score: calculate_professional_score(candidate_data),
      company_fit_score: calculate_company_fit_score(candidate_data),
      timing_score: calculate_timing_score(candidate_data),
      engagement_score: calculate_engagement_score(candidate_data)
    }

    # Calculate weighted overall score
    overall = calculate_weighted_score(scores)

    Map.merge(scores, %{
      overall_score: overall,
      grade: score_to_grade(overall),
      recommendation: generate_recommendation(overall, scores)
    })
  end

  @doc """
  Score multiple candidates and rank them.
  """
  @spec rank_candidates(list(map())) :: list(map())
  def rank_candidates(candidates) do
    candidates
    |> Enum.map(fn candidate ->
      scoring = score_candidate(candidate)
      Map.put(candidate, :scoring, scoring)
    end)
    |> Enum.sort_by(& &1.scoring.overall_score, :desc)
    |> add_percentile_ranks()
  end

  @doc """
  Calculate match score between candidate and job requirements.
  """
  @spec calculate_match_score(map(), map()) :: float()
  def calculate_match_score(candidate, requirements) do
    factors = [
      {0.3, skill_match_score(candidate, requirements)},
      {0.25, experience_match_score(candidate, requirements)},
      {0.20, industry_match_score(candidate, requirements)},
      {0.15, seniority_match_score(candidate, requirements)},
      {0.10, score_location_match(candidate, requirements)}
    ]

    Enum.reduce(factors, 0.0, fn {weight, score}, acc ->
      acc + weight * score
    end)
  end

  # Behavior scoring
  defp calculate_behavior_score(data) do
    intent_signals = IntentExtractor.extract(data)

    factors = %{
      high_value_pages: score_high_value_pages(intent_signals),
      content_depth: score_content_depth(data),
      return_visits: score_return_visits(data),
      form_interactions: score_form_interactions(data)
    }

    # Weight the factors
    weights = %{
      high_value_pages: 0.35,
      content_depth: 0.25,
      return_visits: 0.25,
      form_interactions: 0.15
    }

    weighted_average(factors, weights)
  end

  # Professional scoring
  defp calculate_professional_score(data) do
    factors = %{
      title_relevance: score_title_relevance(data),
      seniority_level: score_seniority_level(data),
      department_fit: score_department_fit(data),
      decision_authority: score_decision_authority(data)
    }

    weights = %{
      title_relevance: 0.30,
      seniority_level: 0.30,
      department_fit: 0.20,
      decision_authority: 0.20
    }

    weighted_average(factors, weights)
  end

  # Company fit scoring
  defp calculate_company_fit_score(data) do
    factors = %{
      company_size: score_company_size(data),
      industry_fit: score_industry_fit(data),
      tech_stack: score_tech_stack_match(data),
      growth_stage: score_growth_stage(data)
    }

    weights = %{
      company_size: 0.25,
      industry_fit: 0.35,
      tech_stack: 0.25,
      growth_stage: 0.15
    }

    weighted_average(factors, weights)
  end

  # Timing scoring
  defp calculate_timing_score(data) do
    timing_features = TimingExtractor.extract(data)

    factors = %{
      recency: score_recency(timing_features),
      frequency: score_frequency(timing_features),
      buying_signals: score_buying_signals(timing_features),
      urgency: score_urgency_indicators(data)
    }

    weights = %{
      recency: 0.30,
      frequency: 0.25,
      buying_signals: 0.30,
      urgency: 0.15
    }

    weighted_average(factors, weights)
  end

  # Engagement scoring
  defp calculate_engagement_score(data) do
    engagement_data = %{
      page_views: get_in(data, [:session, :page_count]) || 0,
      time_on_site_seconds: get_in(data, [:session, :duration]) || 0,
      scroll_depth_percent: get_in(data, [:behavior, :avg_scroll_depth]) || 0
    }

    EngagementScorer.calculate(engagement_data)
  end

  # Individual scoring functions

  defp score_high_value_pages(signals) do
    high_value_views = Map.get(signals, :high_value_page_views, 0)

    cond do
      high_value_views >= 5 -> 1.0
      high_value_views >= 3 -> 0.8
      high_value_views >= 2 -> 0.6
      high_value_views >= 1 -> 0.4
      true -> 0.2
    end
  end

  defp score_content_depth(data) do
    avg_scroll = get_in(data, [:behavior, :avg_scroll_depth]) || 0
    pages_per_session = get_in(data, [:behavior, :pages_per_session]) || 0

    scroll_score = min(avg_scroll / 80, 1.0) * 0.5
    pages_score = min(pages_per_session / 5, 1.0) * 0.5

    scroll_score + pages_score
  end

  defp score_return_visits(data) do
    visits = get_in(data, [:visitor, :total_visits]) || 1

    cond do
      visits >= 5 -> 1.0
      visits >= 3 -> 0.7
      visits >= 2 -> 0.4
      true -> 0.1
    end
  end

  defp score_form_interactions(data) do
    form_starts = get_in(data, [:behavior, :form_starts]) || 0
    form_submits = get_in(data, [:behavior, :form_submits]) || 0

    start_score = min(form_starts * 0.2, 0.5)
    submit_score = min(form_submits * 0.5, 0.5)

    start_score + submit_score
  end

  defp score_title_relevance(data) do
    title = get_in(data, [:profile, :title]) || ""
    target_role = get_in(data, [:target, :role]) || ""

    cond do
      String.downcase(title) =~ String.downcase(target_role) -> 1.0
      similar_title?(title, target_role) -> 0.7
      related_title?(title, target_role) -> 0.4
      true -> 0.1
    end
  end

  defp score_seniority_level(data) do
    title = String.downcase(get_in(data, [:profile, :title]) || "")

    cond do
      title =~ ~r/\b(ceo|cto|cfo|president|founder)\b/ -> 1.0
      title =~ ~r/\b(vp|vice president|director|head of)\b/ -> 0.8
      title =~ ~r/\b(senior|lead|principal|manager)\b/ -> 0.6
      title =~ ~r/\b(specialist|analyst|coordinator)\b/ -> 0.4
      true -> 0.2
    end
  end

  defp score_department_fit(data) do
    department = get_in(data, [:profile, :department]) || ""
    target_dept = get_in(data, [:target, :department]) || ""

    if String.downcase(department) == String.downcase(target_dept) do
      1.0
    else
      0.3
    end
  end

  defp score_decision_authority(data) do
    seniority = score_seniority_level(data)
    company_size = get_in(data, [:company, :employee_count]) || 0

    # Smaller companies = more decision authority at lower levels
    size_factor =
      cond do
        company_size < 50 -> 1.2
        company_size < 200 -> 1.0
        company_size < 1000 -> 0.8
        true -> 0.6
      end

    min(seniority * size_factor, 1.0)
  end

  defp score_company_size(data) do
    actual_size = get_in(data, [:company, :employee_count]) || 0
    target_size = get_in(data, [:target, :company_size]) || {1, 100_000}

    {min_size, max_size} = target_size

    if actual_size >= min_size && actual_size <= max_size do
      1.0
    else
      # Calculate proximity score
      if actual_size < min_size do
        max(0.2, actual_size / min_size)
      else
        max(0.2, max_size / actual_size)
      end
    end
  end

  defp score_industry_fit(data) do
    industry = get_in(data, [:company, :industry]) || ""
    target_industries = get_in(data, [:target, :industries]) || []

    cond do
      industry in target_industries -> 1.0
      similar_industry?(industry, target_industries) -> 0.6
      true -> 0.2
    end
  end

  defp score_tech_stack_match(data) do
    company_tech = get_in(data, [:company, :technologies]) || []
    required_tech = get_in(data, [:target, :required_tech]) || []
    preferred_tech = get_in(data, [:target, :preferred_tech]) || []

    required_matches = Enum.count(required_tech, &(&1 in company_tech))
    preferred_matches = Enum.count(preferred_tech, &(&1 in company_tech))

    required_score =
      if length(required_tech) > 0 do
        required_matches / length(required_tech) * 0.7
      else
        0.7
      end

    preferred_score =
      if length(preferred_tech) > 0 do
        preferred_matches / length(preferred_tech) * 0.3
      else
        0.3
      end

    required_score + preferred_score
  end

  defp score_growth_stage(data) do
    funding = get_in(data, [:company, :funding_stage]) || ""
    target_stages = get_in(data, [:target, :funding_stages]) || []

    if funding in target_stages do
      1.0
    else
      0.3
    end
  end

  defp score_recency(timing_features) do
    days_since_visit = Map.get(timing_features, :days_since_last_visit, 999)

    cond do
      days_since_visit <= 1 -> 1.0
      days_since_visit <= 7 -> 0.8
      days_since_visit <= 14 -> 0.6
      days_since_visit <= 30 -> 0.4
      true -> 0.1
    end
  end

  defp score_frequency(timing_features) do
    visit_frequency = Map.get(timing_features, :visit_frequency, 0)

    min(visit_frequency / 5, 1.0)
  end

  defp score_buying_signals(timing_features) do
    signals = Map.get(timing_features, :buying_signals, [])

    signal_scores = %{
      "viewed_pricing" => 0.3,
      "requested_demo" => 0.5,
      "downloaded_whitepaper" => 0.2,
      "visited_case_studies" => 0.2,
      "compared_plans" => 0.4,
      "started_trial" => 0.6
    }

    signals
    |> Enum.reduce(0.0, fn signal, acc ->
      acc + Map.get(signal_scores, signal, 0.1)
    end)
    |> min(1.0)
  end

  defp score_urgency_indicators(data) do
    indicators = get_in(data, [:behavior, :urgency_indicators]) || []

    urgency_scores = %{
      "multiple_sessions_same_day" => 0.4,
      "weekend_visit" => 0.3,
      "after_hours_visit" => 0.2,
      "competitor_comparison" => 0.5,
      "budget_page_view" => 0.3
    }

    indicators
    |> Enum.reduce(0.0, fn indicator, acc ->
      acc + Map.get(urgency_scores, indicator, 0.1)
    end)
    |> min(1.0)
  end

  defp score_location_match(candidate, requirements) do
    candidate_location = get_in(candidate, [:profile, :location])
    required_locations = Map.get(requirements, :locations, [])

    cond do
      Enum.empty?(required_locations) -> 1.0
      candidate_location in required_locations -> 1.0
      remote_acceptable?(requirements) -> 0.7
      true -> 0.2
    end
  end

  defp skill_match_score(candidate, requirements) do
    candidate_skills = get_in(candidate, [:profile, :skills]) || []
    required_skills = Map.get(requirements, :required_skills, [])

    if Enum.empty?(required_skills) do
      0.5
    else
      matches = Enum.count(required_skills, &(&1 in candidate_skills))
      matches / length(required_skills)
    end
  end

  defp experience_match_score(candidate, requirements) do
    years = get_in(candidate, [:profile, :years_experience]) || 0
    {min_years, max_years} = Map.get(requirements, :experience_range, {0, 100})

    if years >= min_years && years <= max_years do
      1.0
    else
      0.3
    end
  end

  defp industry_match_score(candidate, requirements) do
    candidate_industry = get_in(candidate, [:company, :industry])
    preferred_industries = Map.get(requirements, :industries, [])

    cond do
      Enum.empty?(preferred_industries) -> 0.5
      candidate_industry in preferred_industries -> 1.0
      true -> 0.2
    end
  end

  defp seniority_match_score(candidate, requirements) do
    candidate_level = detect_seniority_level(candidate)
    required_levels = Map.get(requirements, :seniority_levels, [])

    cond do
      Enum.empty?(required_levels) -> 0.5
      candidate_level in required_levels -> 1.0
      adjacent_level?(candidate_level, required_levels) -> 0.6
      true -> 0.2
    end
  end

  # Helper functions

  defp weighted_average(factors, weights) do
    Enum.reduce(factors, 0.0, fn {key, value}, acc ->
      weight = Map.get(weights, key, 0)
      acc + value * weight
    end)
  end

  defp calculate_weighted_score(scores) do
    weights = %{
      behavior_score: 0.25,
      professional_score: 0.30,
      company_fit_score: 0.20,
      timing_score: 0.15,
      engagement_score: 0.10
    }

    weighted_average(scores, weights)
  end

  defp score_to_grade(score) do
    cond do
      score >= 0.9 -> "A+"
      score >= 0.85 -> "A"
      score >= 0.80 -> "A-"
      score >= 0.75 -> "B+"
      score >= 0.70 -> "B"
      score >= 0.65 -> "B-"
      score >= 0.60 -> "C+"
      score >= 0.55 -> "C"
      score >= 0.50 -> "C-"
      true -> "D"
    end
  end

  defp generate_recommendation(score, _scores) do
    cond do
      score >= 0.8 ->
        "Highly qualified candidate - immediate outreach recommended"

      score >= 0.6 ->
        "Qualified candidate - worth pursuing"

      score >= 0.4 ->
        "Potential candidate - needs further evaluation"

      true ->
        "Low match - consider only if other factors compensate"
    end
  end

  defp add_percentile_ranks(ranked_candidates) do
    total = length(ranked_candidates)

    ranked_candidates
    |> Enum.with_index(1)
    |> Enum.map(fn {candidate, rank} ->
      percentile = Float.round((total - rank + 1) / total * 100, 1)

      candidate
      |> put_in([:scoring, :rank], rank)
      |> put_in([:scoring, :percentile], percentile)
    end)
  end

  defp similar_title?(title1, title2) do
    # Implement title similarity logic
    String.jaro_distance(
      String.downcase(title1),
      String.downcase(title2)
    ) > 0.7
  end

  defp related_title?(title1, title2) do
    # Check if titles are in related fields
    title_relations = %{
      "engineer" => ["developer", "programmer", "architect"],
      "sales" => ["business development", "account executive"],
      "marketing" => ["growth", "demand generation"]
    }

    Enum.any?(title_relations, fn {key, related} ->
      String.contains?(String.downcase(title1), key) &&
        Enum.any?(related, &String.contains?(String.downcase(title2), &1))
    end)
  end

  defp similar_industry?(industry, target_industries) do
    # Check for industry similarity
    industry_groups = %{
      "tech" => ["software", "saas", "technology", "internet"],
      "finance" => ["banking", "fintech", "insurance", "investment"],
      "healthcare" => ["medical", "pharma", "biotech", "health tech"]
    }

    Enum.any?(industry_groups, fn {_group, members} ->
      industry in members &&
        Enum.any?(target_industries, &(&1 in members))
    end)
  end

  defp remote_acceptable?(requirements) do
    Map.get(requirements, :remote_ok, false)
  end

  defp detect_seniority_level(candidate) do
    title = String.downcase(get_in(candidate, [:profile, :title]) || "")

    cond do
      title =~ ~r/\b(ceo|cto|cfo|president)\b/ -> "executive"
      title =~ ~r/\b(vp|vice president|director)\b/ -> "director"
      title =~ ~r/\b(senior|lead|principal)\b/ -> "senior"
      title =~ ~r/\b(manager|head)\b/ -> "manager"
      title =~ ~r/\b(junior|associate|entry)\b/ -> "junior"
      true -> "individual"
    end
  end

  defp adjacent_level?(level, required_levels) do
    level_hierarchy = [
      "junior",
      "individual",
      "senior",
      "manager",
      "director",
      "executive"
    ]

    level_index = Enum.find_index(level_hierarchy, &(&1 == level))

    Enum.any?(required_levels, fn req_level ->
      req_index = Enum.find_index(level_hierarchy, &(&1 == req_level))
      req_index && level_index && abs(req_index - level_index) <= 1
    end)
  end
end
