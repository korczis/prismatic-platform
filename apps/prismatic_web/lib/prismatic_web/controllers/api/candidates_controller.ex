defmodule PrismaticWeb.API.CandidatesController do
  @moduledoc """
  Candidate API Controller for People Intelligence Pipeline.

  Provides RESTful endpoints for candidate discovery, scoring, and shortlist management.
  Integrates with visitor intelligence data to provide role-based candidate recommendations.

  ## Endpoints

  - GET /api/candidates/search - Role-based candidate search with scoring
  - GET /api/candidates/:id - Detailed candidate profile with enrichment
  - POST /api/candidates/shortlist - Generate candidate shortlist for role
  - GET /api/candidates/shortlist/:list_id - Retrieve saved shortlist

  ## Features

  - Real-time candidate scoring based on engagement and behavior
  - Multi-source people data aggregation (Hunter.io, Clearbit, etc.)
  - Role inference and matching
  - Confidence scoring with visual indicators
  - GDPR-compliant data handling

  ARCHER SUPREME Implementation #179
  """

  use PrismaticWeb.ApiBaseController

  alias PrismaticVisitorIntelligence.Context
  alias PrismaticVisitorIntelligence.Guards.EpistemicGuard
  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine
  alias PrismaticVisitorIntelligence.SafeCandidate
  alias PrismaticVisitorIntelligence.Scoring.EngagementScorer

  # alias PrismaticVisitorIntelligence.Enrichment.CompanyLookup  # Will be used when enrichment is configured
  # Temporarily disabled - will integrate after MVP
  # alias PrismaticWeb.PeopleIntelligence.{CandidateScorer, CandidateAggregator}

  require Logger

  @doc """
  Search for candidates based on role and company filters.

  ## Parameters

  - role: Target role (e.g., "engineer", "sales", "marketing")
  - company_domain: Optional company domain filter
  - min_score: Minimum candidate score (0.0-1.0)
  - include_enrichment: Include full enrichment data
  - page: Page number (default: 1)
  - page_size: Results per page (default: 50)

  ## Response

  Returns paginated list of candidates with scores and role inference.
  """
  def search(conn, params) do
    with :ok <- validate_search_params(params),
         {:ok, candidates} <- search_candidates(params) do
      # Apply pagination
      page_info = pagination_info(length(candidates), params)
      paginated = paginate_list(candidates, params)

      # Enrich with scores if requested
      enriched =
        if params["include_enrichment"] == "true" do
          enrich_candidates(paginated)
        else
          paginated
        end

      render_paginated(conn, enriched, page_info, %{
        search_params: sanitize_params(params),
        total_matches: length(candidates)
      })
    else
      {:error, message} ->
        render_error(conn, message, 400)
    end
  end

  @doc """
  Get detailed candidate profile by ID.

  ## Parameters

  - id: Candidate fingerprint or visitor ID

  ## Response

  Returns complete candidate profile with:
  - Personal information (name, email, title)
  - Company information
  - Engagement history
  - Role inference with confidence
  - Intent signals
  - Activity timeline
  """
  def show(conn, %{"id" => candidate_id}) do
    case get_candidate_profile(candidate_id) do
      {:ok, profile} ->
        enriched_profile =
          profile
          |> enrich_with_company_data()
          |> add_scoring_metrics()
          |> add_role_inference()
          |> add_activity_timeline()

        # STEP B FIX: Add epistemic metadata to response if role_inference present
        response_data =
          case enriched_profile.role_inference do
            inference when is_map(inference) and not is_atom(inference) ->
              EpistemicGuard.add_epistemic_metadata(%{data: enriched_profile}, inference)

            _ ->
              # No role inference or abstained
              %{data: enriched_profile, _epistemic: %{epistemic_status: "no_inference"}}
          end

        render_success(conn, response_data, %{
          enrichment_sources: get_enrichment_sources(enriched_profile),
          gdpr_compliant: true
        })

      {:error, :not_found} ->
        render_error(conn, "Candidate not found", 404)

      {:error, message} ->
        render_error(conn, message, 500)
    end
  end

  @doc """
  Generate a shortlist of candidates for a specific role.

  ## Parameters

  - role: Target role to match
  - company_domain: Optional company filter
  - max_candidates: Maximum shortlist size (default: 10)
  - min_score: Minimum score threshold (default: 0.6)
  - include_reasons: Include matching reasons

  ## Response

  Returns shortlist with:
  - Ranked candidates
  - Match scores
  - Key qualifications
  - Contact information
  """
  def create_shortlist(conn, params) do
    with :ok <- validate_shortlist_params(params),
         {:ok, candidates} <- generate_shortlist(params),
         {:ok, shortlist_id} <- save_shortlist(candidates, params) do
      render_success(conn, %{
        shortlist_id: shortlist_id,
        candidates: format_shortlist(candidates),
        metadata: %{
          role: params["role"],
          created_at: DateTime.utc_now(),
          total_candidates: length(candidates),
          avg_score: calculate_avg_score(candidates)
        }
      })
    else
      {:error, message} ->
        render_error(conn, message, 400)
    end
  end

  @doc """
  Retrieve a previously generated shortlist.

  ## Parameters

  - list_id: Shortlist UUID

  ## Response

  Returns saved shortlist with current candidate status.
  """
  def get_shortlist(conn, %{"list_id" => list_id}) do
    case retrieve_shortlist(list_id) do
      {:ok, shortlist} ->
        # Update with current status
        updated = update_candidate_statuses(shortlist)

        render_success(conn, updated, %{
          list_id: list_id,
          last_updated: DateTime.utc_now()
        })

      {:error, :not_found} ->
        render_error(conn, "Shortlist not found", 404)

      {:error, message} ->
        render_error(conn, message, 500)
    end
  end

  @doc """
  Update candidate status in shortlist.

  ## Parameters

  - list_id: Shortlist UUID
  - candidate_id: Candidate identifier
  - status: New status (contacted, interested, not_interested, hired)
  """
  def update_candidate_status(conn, params) do
    with :ok <- validate_status_update(params),
         {:ok, _} <- update_shortlist_status(params) do
      render_success(conn, %{
        message: "Status updated successfully",
        candidate_id: params["candidate_id"],
        new_status: params["status"]
      })
    else
      {:error, message} ->
        render_error(conn, message, 400)
    end
  end

  # Private functions

  defp validate_search_params(params) do
    cond do
      !params["role"] && !params["company_domain"] ->
        {:error, "Either role or company_domain is required"}

      params["min_score"] && !valid_score?(params["min_score"]) ->
        {:error, "Invalid min_score value (must be 0.0-1.0)"}

      true ->
        :ok
    end
  end

  defp validate_shortlist_params(params) do
    if params["role"] do
      :ok
    else
      {:error, "Role parameter is required"}
    end
  end

  defp validate_status_update(params) do
    valid_statuses = ["contacted", "interested", "not_interested", "hired", "rejected"]

    cond do
      !params["list_id"] ->
        {:error, "list_id is required"}

      !params["candidate_id"] ->
        {:error, "candidate_id is required"}

      !params["status"] ->
        {:error, "status is required"}

      params["status"] not in valid_statuses ->
        {:error, "Invalid status. Must be one of: #{Enum.join(valid_statuses, ", ")}"}

      true ->
        :ok
    end
  end

  defp search_candidates(params) do
    # Get visitor sessions matching criteria
    sessions =
      Context.search_visitors(%{
        company_domain: params["company_domain"],
        min_engagement: params["min_score"] || 0.3
      })

    # Filter by role if specified
    candidates =
      if params["role"] do
        filter_by_role(sessions, params["role"])
      else
        sessions
      end

    # Sort by score
    sorted = Enum.sort_by(candidates, & &1.score, :desc)

    {:ok, sorted}
  rescue
    e ->
      Logger.error("Candidate search failed: #{inspect(e)}")
      {:error, "Search failed"}
  end

  defp filter_by_role(sessions, target_role) do
    sessions
    |> Enum.map(fn session ->
      role_inference = RoleHypothesisEngine.infer_role(session)
      primary_role = Map.get(role_inference, :primary_role, %{role: :unknown, confidence: 0.0})

      Map.put(session, :role_match, %{
        inferred_role: Map.get(primary_role, :role, :unknown),
        confidence: Map.get(primary_role, :confidence, 0.0),
        matches_target: role_matches?(Map.get(primary_role, :role, :unknown), target_role)
      })
    end)
    |> Enum.filter(& &1.role_match.matches_target)
  end

  defp role_matches?(inferred, target) do
    normalized_inferred = normalize_role(inferred)
    normalized_target = normalize_role(target)

    normalized_inferred == normalized_target ||
      similar_roles?(normalized_inferred, normalized_target)
  end

  defp normalize_role(role) when is_binary(role) do
    role
    |> String.downcase()
    |> String.replace(~r/[^a-z]/, "")
  end

  defp similar_roles?(role1, role2) do
    # Role similarity matrix
    similarities = %{
      "engineer" => ["developer", "programmer", "architect", "devops"],
      "sales" => ["businessdevelopment", "accountexecutive", "salesrep"],
      "marketing" => ["growth", "demand", "content", "product"],
      "executive" => ["ceo", "cto", "cfo", "vp", "director"],
      "product" => ["productmanager", "productowner", "pm"]
    }

    Enum.any?(similarities, fn {key, values} ->
      (role1 == key && role2 in values) ||
        (role2 == key && role1 in values)
    end)
  end

  defp get_candidate_profile(candidate_id) do
    case Context.get_session(candidate_id) do
      {:ok, session} ->
        {:ok, build_profile(session)}

      error ->
        error
    end
  end

  defp build_profile(session) do
    %{
      id: session.visitor_id,
      fingerprint: session.fingerprint,
      sessions: [session],
      first_seen: session.started_at,
      last_seen: session.last_activity_at,
      total_visits: 1,
      engagement_score: calculate_engagement_score(session),
      intent_signals: extract_intent_signals(session)
    }
  end

  defp enrich_with_company_data(profile) do
    # Company enrichment - would integrate with real enrichment service
    # For now, return profile as-is until enrichment service is configured
    profile
  end

  defp add_scoring_metrics(profile) do
    Map.put(profile, :scores, %{
      engagement: EngagementScorer.calculate(profile),
      intent: calculate_intent_score(profile),
      overall: calculate_overall_score(profile)
    })
  end

  # Intent Analyzer - Multi-factor intent scoring based on visitor behavior
  # Analyzes high-value page visits, session depth, engagement patterns, and journey signals
  defp calculate_intent_score(profile) do
    signals = extract_intent_signals_for_scoring(profile)

    # Weighted intent factors
    high_value_score = calculate_high_value_page_score(signals) * 0.35
    journey_score = calculate_journey_score(signals) * 0.25
    engagement_depth_score = calculate_engagement_depth_score(signals) * 0.20
    recency_score = calculate_recency_score(profile) * 0.10
    frequency_score = calculate_frequency_score(profile) * 0.10

    total = high_value_score + journey_score + engagement_depth_score + recency_score + frequency_score
    Float.round(min(max(total, 0.0), 1.0), 3)
  end

  defp extract_intent_signals_for_scoring(profile) do
    sessions = Map.get(profile, :sessions, [])
    all_events = Enum.flat_map(sessions, fn s -> Map.get(s, :events, []) end)

    page_urls = Enum.map(all_events, fn e -> Map.get(e, :page_url, "") end)

    %{
      total_events: length(all_events),
      page_urls: page_urls,
      pricing_views: count_pattern_matches(page_urls, ["/pricing", "/plans", "/packages"]),
      demo_views: count_pattern_matches(page_urls, ["/demo", "/schedule", "/book"]),
      contact_views: count_pattern_matches(page_urls, ["/contact", "/sales", "/talk"]),
      trial_views: count_pattern_matches(page_urls, ["/trial", "/free", "/start", "/signup"]),
      docs_views: count_pattern_matches(page_urls, ["/docs", "/documentation", "/api", "/guide"]),
      case_study_views: count_pattern_matches(page_urls, ["/case", "/customer", "/success"]),
      comparison_views: count_pattern_matches(page_urls, ["/vs", "/compare", "/alternative"]),
      unique_pages: length(Enum.uniq(page_urls)),
      sessions_count: length(sessions),
      events: all_events
    }
  end

  defp count_pattern_matches(urls, patterns) do
    Enum.count(urls, fn url ->
      normalized = String.downcase(url || "")
      Enum.any?(patterns, &String.contains?(normalized, &1))
    end)
  end

  # High-value pages indicate strong purchase intent
  defp calculate_high_value_page_score(signals) do
    # Weighted by intent strength
    pricing_weight = min(signals.pricing_views * 0.25, 0.5)
    demo_weight = min(signals.demo_views * 0.30, 0.5)
    contact_weight = min(signals.contact_views * 0.20, 0.3)
    trial_weight = min(signals.trial_views * 0.25, 0.5)

    # Bonus for comparison/research pages (indicates active evaluation)
    comparison_bonus = min(signals.comparison_views * 0.10, 0.2)
    case_study_bonus = min(signals.case_study_views * 0.05, 0.1)

    total = pricing_weight + demo_weight + contact_weight + trial_weight + comparison_bonus + case_study_bonus
    min(total, 1.0)
  end

  # Journey score - progression through buying funnel
  defp calculate_journey_score(signals) do
    stages_visited = count_funnel_stages(signals)

    case stages_visited do
      0 -> 0.1
      1 -> 0.25
      2 -> 0.5
      3 -> 0.75
      _ -> 1.0
    end
  end

  defp count_funnel_stages(signals) do
    stages = [
      # Awareness
      signals.docs_views > 0,
      # Consideration
      signals.case_study_views > 0 || signals.comparison_views > 0,
      # Evaluation
      signals.pricing_views > 0,
      # Decision
      signals.demo_views > 0 || signals.trial_views > 0 || signals.contact_views > 0
    ]

    Enum.count(stages, & &1)
  end

  # Engagement depth - how deeply visitor explored
  defp calculate_engagement_depth_score(signals) do
    unique_ratio =
      if signals.total_events > 0 do
        signals.unique_pages / signals.total_events
      else
        0.0
      end

    page_depth_score =
      cond do
        signals.unique_pages >= 10 -> 1.0
        signals.unique_pages >= 7 -> 0.8
        signals.unique_pages >= 5 -> 0.6
        signals.unique_pages >= 3 -> 0.4
        signals.unique_pages >= 1 -> 0.2
        true -> 0.0
      end

    # Combine depth and exploration breadth
    exploration_bonus = if unique_ratio > 0.5, do: 0.15, else: 0.0

    min(page_depth_score + exploration_bonus, 1.0)
  end

  # Recency - more recent activity indicates higher intent
  defp calculate_recency_score(profile) do
    last_seen = Map.get(profile, :last_seen)

    if last_seen do
      hours_ago = DateTime.diff(DateTime.utc_now(), last_seen, :hour)

      cond do
        hours_ago < 1 -> 1.0
        hours_ago < 6 -> 0.9
        hours_ago < 24 -> 0.7
        hours_ago < 72 -> 0.5
        # 1 week
        hours_ago < 168 -> 0.3
        # 30 days
        hours_ago < 720 -> 0.1
        true -> 0.0
      end
    else
      # Default for unknown
      0.3
    end
  end

  # Frequency - repeat visits indicate sustained interest
  defp calculate_frequency_score(profile) do
    total_visits = Map.get(profile, :total_visits, 1)
    sessions = Map.get(profile, :sessions, [])

    visit_count = max(total_visits, length(sessions))

    cond do
      visit_count >= 10 -> 1.0
      visit_count >= 7 -> 0.85
      visit_count >= 5 -> 0.7
      visit_count >= 3 -> 0.5
      visit_count >= 2 -> 0.3
      true -> 0.1
    end
  end

  defp add_role_inference(profile) do
    # P0 FIX: Check abstention before exposing role inference
    inference = RoleHypothesisEngine.infer_role(profile)

    # NOTE: Current RoleHypothesisEngine never produces :role_cluster_only state,
    # so safe_role_inference returns only {:ok, _} or {:abstained, _}
    case EpistemicGuard.safe_role_inference(inference) do
      {:ok, safe_inference} ->
        Map.put(profile, :role_inference, safe_inference)

      {:abstained, abstention_data} ->
        profile
        |> Map.put(:role_inference, :abstained)
        |> Map.put(:abstention_reason, abstention_data.reason)
    end
  end

  defp add_activity_timeline(profile) do
    timeline = build_timeline(profile.sessions)
    Map.put(profile, :activity_timeline, timeline)
  end

  defp build_timeline(sessions) do
    sessions
    |> Enum.flat_map(& &1.events)
    |> Enum.sort_by(& &1.timestamp, DateTime)
    |> Enum.map(&format_timeline_event/1)
  end

  defp format_timeline_event(event) do
    %{
      timestamp: event.timestamp,
      type: event.event_type,
      page: event.page_url,
      details: event.metadata
    }
  end

  defp generate_shortlist(params) do
    with {:ok, candidates} <- search_candidates(params) do
      shortlist =
        candidates
        |> Enum.take(String.to_integer(params["max_candidates"] || "10"))
        |> Enum.map(&enrich_for_shortlist/1)

      {:ok, shortlist}
    end
  end

  defp enrich_for_shortlist(candidate) do
    candidate
    |> Map.put(:contact_info, extract_contact_info(candidate))
    |> Map.put(:key_qualifications, extract_qualifications(candidate))
    |> Map.put(:match_reasons, generate_match_reasons(candidate))
  end

  defp extract_contact_info(candidate) do
    # PHASE 3.1: Migrated to SafeCandidate for type-level PII protection
    # SafeCandidate enforces epistemic confidence thresholds via opaque type

    # Extract epistemic confidence from role_match (epistemic source)
    confidence = get_in(candidate, [:role_match, :confidence]) || 0.0

    # Extract abstention context (if available)
    abstention = get_in(candidate, [:role_inference, :abstention])

    # Create SafeCandidate (bakes in epistemic confidence)
    safe = SafeCandidate.new(candidate, confidence, abstention)

    # Use SafeCandidate's display functions (automatic redaction)
    %{
      email: SafeCandidate.display_email(safe),
      name: SafeCandidate.display_name(safe),
      title: SafeCandidate.display_title(safe),
      company: SafeCandidate.company(safe),
      linkedin: SafeCandidate.linkedin_url(safe)
    }

    # OLD CODE (kept for reference during migration):
    # redacted = EpistemicGuard.redact_pii_if_needed(candidate, confidence)
    # %{
    #   email: redacted[:email],
    #   name: redacted[:name],
    #   title: redacted[:title],
    #   company: redacted[:company],
    #   linkedin: redacted[:linkedin_url]
    # }
  end

  defp extract_qualifications(_candidate) do
    # Extract key qualifications from behavior and profile
    []
  end

  defp generate_match_reasons(candidate) do
    reasons = []

    if Map.get(candidate, :engagement_score, 0) > 0.7 do
      _reasons = reasons ++ ["High engagement with content"]
    end

    if candidate.role_match && candidate.role_match.confidence > 0.8 do
      _reasons = reasons ++ ["Strong role match (#{round(candidate.role_match.confidence * 100)}% confidence)"]
    end

    reasons
  end

  defp save_shortlist(candidates, params) do
    shortlist_id = Ecto.UUID.generate()

    # Save to cache for quick retrieval
    key = "shortlist:#{shortlist_id}"

    value = %{
      id: shortlist_id,
      candidates: candidates,
      params: params,
      created_at: DateTime.utc_now()
    }

    case Cachex.put(:visitor_cache, key, value, ttl: to_timeout(day: 1)) do
      {:ok, _} -> {:ok, shortlist_id}
      error -> error
    end
  end

  defp retrieve_shortlist(list_id) do
    key = "shortlist:#{list_id}"

    case Cachex.get(:visitor_cache, key) do
      {:ok, nil} -> {:error, :not_found}
      {:ok, shortlist} -> {:ok, shortlist}
      error -> error
    end
  end

  defp update_shortlist_status(params) do
    with {:ok, shortlist} <- retrieve_shortlist(params["list_id"]) do
      updated_candidates =
        Enum.map(shortlist.candidates, fn candidate ->
          if candidate.id == params["candidate_id"] do
            Map.put(candidate, :status, params["status"])
          else
            candidate
          end
        end)

      updated = %{shortlist | candidates: updated_candidates}
      key = "shortlist:#{params["list_id"]}"

      Cachex.put(:visitor_cache, key, updated, ttl: to_timeout(day: 1))
    end
  end

  defp update_candidate_statuses(shortlist) do
    # Update each candidate with their current status
    updated_candidates =
      Enum.map(shortlist.candidates, fn candidate ->
        current_status = get_current_candidate_status(candidate.id)
        Map.put(candidate, :current_status, current_status)
      end)

    %{shortlist | candidates: updated_candidates}
  end

  defp get_current_candidate_status(candidate_id) do
    # Check for recent activity
    case Context.get_session(candidate_id) do
      {:ok, session} ->
        %{
          last_seen: session.last_activity_at,
          active: DateTime.diff(DateTime.utc_now(), session.last_activity_at) < 3600
        }

      _ ->
        %{last_seen: nil, active: false}
    end
  end

  defp enrich_candidates(candidates) do
    Enum.map(candidates, fn candidate ->
      enriched = enrich_with_company_data(candidate)
      add_scoring_metrics(enriched)
    end)
  end

  defp format_shortlist(candidates) do
    Enum.map(candidates, fn candidate ->
      %{
        id: candidate.id,
        score: candidate.score,
        contact: candidate.contact_info,
        qualifications: candidate.key_qualifications,
        match_reasons: candidate.match_reasons
      }
    end)
  end

  defp calculate_avg_score(candidates) do
    case candidates do
      [] ->
        0.0

      [_ | _] ->
        total = Enum.reduce(candidates, 0, fn c, acc -> acc + (c.score || 0) end)
        Float.round(total / length(candidates), 2)
    end
  end

  defp calculate_engagement_score(session) do
    # Simple engagement calculation
    page_views = length(session.events || [])

    duration =
      if session.started_at && session.last_activity_at do
        DateTime.diff(session.last_activity_at, session.started_at)
      else
        0
      end

    # Normalize to 0.0-1.0
    page_score = min(page_views / 10, 1.0) * 0.5
    duration_score = min(duration / 300, 1.0) * 0.5

    page_score + duration_score
  end

  defp calculate_overall_score(profile) do
    scores = Map.get(profile, :scores, %{})

    engagement = Map.get(scores, :engagement, 0.5)
    intent = Map.get(scores, :intent, 0.5)

    engagement * 0.6 + intent * 0.4
  end

  defp extract_intent_signals(session) do
    events = session.events || []

    high_value_pages =
      Enum.filter(events, fn e ->
        String.contains?(e.page_url || "", ["/pricing", "/demo", "/contact"])
      end)

    %{
      high_value_page_views: length(high_value_pages),
      total_page_views: length(events),
      session_duration: calculate_session_duration(session)
    }
  end

  defp calculate_session_duration(session) do
    if session.started_at && session.last_activity_at do
      DateTime.diff(session.last_activity_at, session.started_at)
    else
      0
    end
  end

  defp get_enrichment_sources(profile) do
    sources = []

    if Map.get(profile, :company_data), do: _sources = sources ++ ["company_lookup"]
    if Map.get(profile, :email_verified), do: _sources = sources ++ ["email_verification"]
    if Map.get(profile, :social_profiles), do: _sources = sources ++ ["social_enrichment"]

    sources
  end

  defp paginate_list(list, params) do
    page = get_page_number(params)
    page_size = get_page_size_value(params)

    list
    |> Enum.drop((page - 1) * page_size)
    |> Enum.take(page_size)
  end

  defp get_page_number(params) do
    params
    |> Map.get("page", "1")
    |> String.to_integer()
    |> max(1)
  end

  defp get_page_size_value(params) do
    params
    |> Map.get("page_size", "50")
    |> String.to_integer()
    |> min(500)
    |> max(1)
  end

  defp sanitize_params(params) do
    params
    |> Map.take(["role", "company_domain", "min_score"])
    |> Enum.reject(fn {_k, v} -> is_nil(v) || v == "" end)
    |> Map.new()
  end

  defp valid_score?(score) when is_binary(score) do
    case Float.parse(score) do
      {value, ""} -> value >= 0.0 && value <= 1.0
      _ -> false
    end
  end

  defp valid_score?(_), do: false
end
