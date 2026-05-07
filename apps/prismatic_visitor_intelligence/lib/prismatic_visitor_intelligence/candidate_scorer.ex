defmodule PrismaticVisitorIntelligence.CandidateScorer do
  @moduledoc """
  HAWKEYE-V2.3: Candidate Scoring Module (Issue #234)

  Scores company people against inferred roles to generate candidate shortlist.
  This module bridges role inference with candidate enrichment to produce
  prioritized candidate lists with match scores.

  ## Scoring Formula

      match_score =
        role_match(title, inferred_roles) × 0.5 +
        seniority_score(title, seniority) × 0.3 +
        current_role_bonus × 0.2

  ## Score Components

  - **Role Match (50%)**: Exact role 1.0, Related 0.7, Department 0.5, No match 0.0
  - **Seniority (30%)**: C-Suite 1.0, VP/Director 0.8, Manager 0.6, IC 0.3
  - **Current Role Bonus (20%)**: Currently employed 1.0, Left <6mo 0.5, Left >6mo 0.0

  ## Performance Target

  Scoring must complete in <50ms per company
  """

  require Logger
  alias PrismaticVisitorIntelligence.Schemas.VisitorSession
  alias PrismaticVisitorIntelligence.Schemas.CandidateScore
  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine

  # Database persistence integrated - CandidateScore schema for HAWKEYE-V2.3

  # Role matching patterns and weights
  @role_patterns %{
    # Executive roles
    "ceo_president" => %{
      exact: ~r/(^|\s)(ceo|chief executive|president|founder ceo)(\s|$)/i,
      related: ~r/(executive|leadership|c-suite|board)/i,
      department: ~r/(strategy|corporate|management)/i
    },
    "cto_vp_engineering" => %{
      exact: ~r/(^|\s)(cto|chief technology|vp engineering|engineering director)(\s|$)/i,
      related: ~r/(tech lead|principal engineer|architect|engineering manager)/i,
      department: ~r/(engineering|technology|development|technical)/i
    },
    "cfo_vp_finance" => %{
      exact: ~r/(^|\s)(cfo|chief financial|vp finance|finance director)(\s|$)/i,
      related: ~r/(controller|treasurer|finance manager|accounting director)/i,
      department: ~r/(finance|accounting|treasury|financial)/i
    },
    "cmo_vp_marketing" => %{
      exact: ~r/(^|\s)(cmo|chief marketing|vp marketing|marketing director)(\s|$)/i,
      related: ~r/(brand manager|marketing manager|growth|demand gen)/i,
      department: ~r/(marketing|brand|growth|demand)/i
    },

    # Management roles
    "product_manager" => %{
      exact: ~r/(product manager|pm|product owner|product lead)/i,
      related: ~r/(product analyst|product specialist|product coordinator)/i,
      department: ~r/(product|product management|innovation)/i
    },
    "engineering_manager" => %{
      exact: ~r/(engineering manager|dev manager|team lead|tech lead)/i,
      related: ~r/(senior engineer|staff engineer|lead developer)/i,
      department: ~r/(engineering|development|software)/i
    },

    # Individual contributors
    "software_engineer" => %{
      exact: ~r/(software engineer|developer|programmer|swe)/i,
      related: ~r/(full stack|backend|frontend|devops)/i,
      department: ~r/(engineering|development|it)/i
    },
    "sales_representative" => %{
      exact: ~r/(sales rep|account executive|sales manager|bdr|sdr)/i,
      related: ~r/(sales|business development|account manager)/i,
      department: ~r/(sales|revenue|business development)/i
    },

    # Specialized roles
    "procurement_specialist" => %{
      exact: ~r/(procurement|purchasing|vendor manager|sourcing)/i,
      related: ~r/(supply chain|operations|vendor relations)/i,
      department: ~r/(procurement|operations|supply)/i
    },
    "it_security_admin" => %{
      exact: ~r/(security|infosec|it admin|system admin|security engineer)/i,
      related: ~r/(it specialist|network admin|security analyst)/i,
      department: ~r/(security|it|infrastructure|compliance)/i
    }
  }

  # Seniority level mappings
  @seniority_levels %{
    "c_suite" => ["ceo", "cto", "cfo", "cmo", "coo", "cpo", "ciso", "chief", "founder"],
    "vp_director" => ["vp", "vice president", "director", "head of", "svp", "evp"],
    "manager" => ["manager", "lead", "supervisor", "team lead", "senior manager"],
    "senior_ic" => ["senior", "staff", "principal", "architect", "specialist", "sr"],
    "junior_ic" => ["junior", "associate", "analyst", "coordinator", "assistant"]
  }

  @doc """
  Score candidates for a visitor session based on role inference.
  Returns a prioritized list of candidates with match scores.

  ## Options
  - `:max_candidates` - Maximum candidates to return (default: 10, range: 3-10)
  - `:min_score` - Minimum score threshold (default: 0.3)
  """
  @spec score_session_candidates(String.t(), keyword()) :: {:ok, list(map())} | {:error, term()}
  def score_session_candidates(session_id, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    max_candidates = Keyword.get(opts, :max_candidates, 10) |> min(10) |> max(3)
    min_score = Keyword.get(opts, :min_score, 0.3)

    with {:ok, session} <- get_session_with_candidates(session_id),
         {:ok, role_inference} <- get_or_infer_roles(session),
         {:ok, scored_candidates} <- score_candidates(session.visitor_candidates, role_inference),
         {:ok, filtered_candidates} <- filter_and_rank(scored_candidates, max_candidates, min_score),
         {:ok, _} <- persist_scores(filtered_candidates) do

      elapsed = System.monotonic_time(:millisecond) - start_time
      Logger.info("[CandidateScorer] Scored #{length(filtered_candidates)} candidates in #{elapsed}ms")

      if elapsed > 50 do
        Logger.warning("[CandidateScorer] Performance target missed: #{elapsed}ms > 50ms")
      end

      {:ok, format_candidate_output(filtered_candidates)}
    else
      {:error, reason} = error ->
        Logger.error("[CandidateScorer] Failed to score candidates: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Score a batch of candidates against inferred roles.
  Used for pipeline integration.
  """
  @spec score_candidate_batch(list(map()), map()) :: list(map())
  def score_candidate_batch(candidates, role_inference) when is_list(candidates) do
    primary_role = get_primary_role(role_inference)
    secondary_roles = get_secondary_roles(role_inference)

    candidates
    |> Enum.map(fn candidate ->
      score = calculate_match_score(candidate, primary_role, secondary_roles)
      Map.put(candidate, :match_score, score)
    end)
    |> Enum.sort_by(& &1.match_score, :desc)
  end

  # Private functions

  defp get_session_with_candidates(session_id) do
    # Stubbed - VisitorSession is an in-memory struct, not an Ecto schema
    # Return error to indicate session lookup requires in-memory cache or ETS
    Logger.warning("[CandidateScorer] Database lookup not available for session #{session_id}")
    {:error, :session_not_found}
  end

  defp get_or_infer_roles(%VisitorSession{} = session) do
    # Check if we have cached role inference
    cached_inference = session.metadata["role_inference"]

    if cached_inference do
      {:ok, cached_inference}
    else
      # Build visitor data for inference
      visitor_data = build_visitor_data(session)

      # Perform role inference
      inference = RoleHypothesisEngine.infer_role(visitor_data)

      # Cache the inference
      update_session_inference_cache(session, inference)

      {:ok, inference}
    end
  end

  defp build_visitor_data(%VisitorSession{} = session) do
    company_data = Map.get(session, :company_data) || %{}

    %{
      pages_visited: get_in(session.metadata || %{}, ["pages_visited"]) || [],
      intent_features: get_in(session.metadata || %{}, ["intent_features"]) || %{},
      timing_features: get_in(session.metadata || %{}, ["timing_features"]) || %{},
      company: %{
        size: get_in(company_data, ["size"]) || "unknown",
        industry: get_in(company_data, ["industry"]) || "unknown",
        domain: session.company_domain
      }
    }
  end

  defp score_candidates(candidates, role_inference) do
    primary_role = get_primary_role(role_inference)
    secondary_roles = get_secondary_roles(role_inference)

    scored = Enum.map(candidates, fn candidate ->
      score = calculate_match_score(candidate, primary_role, secondary_roles)

      %{
        candidate: candidate,
        match_score: score,
        score_components: %{
          role_match: calculate_role_match(candidate, primary_role, secondary_roles),
          seniority: calculate_seniority_score(candidate),
          current_role: calculate_current_role_bonus(candidate)
        },
        reasoning: generate_score_reasoning(candidate, score, primary_role)
      }
    end)

    {:ok, scored}
  end

  defp calculate_match_score(candidate, primary_role, secondary_roles) do
    # Component 1: Role match (50% weight)
    role_match = calculate_role_match(candidate, primary_role, secondary_roles)

    # Component 2: Seniority score (30% weight)
    seniority = calculate_seniority_score(candidate)

    # Component 3: Current role bonus (20% weight)
    current_bonus = calculate_current_role_bonus(candidate)

    # Calculate weighted score
    score = (role_match * 0.5) + (seniority * 0.3) + (current_bonus * 0.2)

    # Round to 2 decimal places
    Float.round(score, 2)
  end

  defp calculate_role_match(candidate, primary_role, secondary_roles) do
    title = String.downcase(candidate.title || "")

    # Check primary role match
    primary_score = if primary_role do
      role_key = to_string(Map.get(primary_role, :role_key) || Map.get(primary_role, "role_key"))
      patterns = Map.get(@role_patterns, role_key, %{})

      cond do
        Map.get(patterns, :exact) && Regex.match?(patterns.exact, title) -> 1.0
        Map.get(patterns, :related) && Regex.match?(patterns.related, title) -> 0.7
        Map.get(patterns, :department) && Regex.match?(patterns.department, title) -> 0.5
        true -> 0.0
      end
    else
      0.0
    end

    # Check secondary roles (take best match)
    secondary_score = if secondary_roles && secondary_roles != [] do
      secondary_roles
      |> Enum.map(fn role ->
        role_key = to_string(Map.get(role, :role_key) || Map.get(role, "role_key"))
        patterns = Map.get(@role_patterns, role_key, %{})

        cond do
          Map.get(patterns, :exact) && Regex.match?(patterns.exact, title) -> 0.8
          Map.get(patterns, :related) && Regex.match?(patterns.related, title) -> 0.6
          Map.get(patterns, :department) && Regex.match?(patterns.department, title) -> 0.4
          true -> 0.0
        end
      end)
      |> Enum.max(fn -> 0.0 end)
    else
      0.0
    end

    # Take the better of primary or secondary match
    max(primary_score, secondary_score)
  end

  defp calculate_seniority_score(candidate) do
    title = String.downcase(candidate.title || "")
    metadata = candidate.metadata || %{}
    metadata_seniority = Map.get(metadata, "seniority") || Map.get(metadata, :seniority)

    # Check title for seniority indicators
    title_seniority = detect_seniority_from_title(title)

    # Check metadata seniority
    meta_seniority = normalize_seniority(metadata_seniority)

    # Use the higher confidence source
    seniority = meta_seniority || title_seniority

    case seniority do
      :c_suite -> 1.0
      :vp_director -> 0.8
      :manager -> 0.6
      :senior_ic -> 0.4
      :junior_ic -> 0.3
      _ -> 0.3  # Default for unknown
    end
  end

  defp detect_seniority_from_title(title) do
    Enum.find_value(@seniority_levels, fn {level, keywords} ->
      if Enum.any?(keywords, &String.contains?(title, &1)) do
        case level do
          "c_suite" -> :c_suite
          "vp_director" -> :vp_director
          "manager" -> :manager
          "senior_ic" -> :senior_ic
          "junior_ic" -> :junior_ic
          _ -> nil
        end
      end
    end)
  end

  defp normalize_seniority(seniority) when is_binary(seniority) do
    normalized = String.downcase(seniority)

    cond do
      normalized in ["executive", "c-level", "c-suite"] -> :c_suite
      normalized in ["director", "vp", "vice president", "head"] -> :vp_director
      normalized in ["manager", "lead", "supervisor"] -> :manager
      normalized in ["senior", "staff", "principal"] -> :senior_ic
      normalized in ["junior", "entry", "associate"] -> :junior_ic
      true -> nil
    end
  end
  defp normalize_seniority(_), do: nil

  defp calculate_current_role_bonus(candidate) do
    # Check if currently employed
    metadata = candidate.metadata || %{}

    # Look for employment end date or status
    end_date = Map.get(metadata, "employment_end_date") || Map.get(metadata, :employment_end_date)
    is_current = Map.get(metadata, "is_current_role") || Map.get(metadata, :is_current_role)

    cond do
      # Explicitly marked as current
      is_current == true -> 1.0

      # No end date usually means current
      is_nil(end_date) -> 1.0

      # Has end date - check recency
      is_binary(end_date) || is_map(end_date) ->
        case parse_date(end_date) do
          {:ok, date} ->
            months_since = months_between(date, DateTime.utc_now())
            cond do
              months_since <= 6 -> 0.5   # Left within 6 months
              months_since <= 12 -> 0.3  # Left within a year
              true -> 0.0                # Left over a year ago
            end
          _ -> 0.5  # Can't parse date, assume somewhat recent
        end

      # Default assumption
      true -> 0.5
    end
  end

  defp parse_date(date_string) when is_binary(date_string) do
    case DateTime.from_iso8601(date_string) do
      {:ok, datetime, _} -> {:ok, datetime}
      _ -> {:error, :invalid_date}
    end
  end
  defp parse_date(%{year: y, month: m, day: d}) do
    Date.new(y, m, d)
    |> case do
      {:ok, date} -> {:ok, DateTime.new!(date, ~T[00:00:00], "Etc/UTC")}
      error -> error
    end
  end
  defp parse_date(_), do: {:error, :invalid_format}

  defp months_between(date1, date2) do
    diff_seconds = DateTime.diff(date2, date1)
    diff_days = div(diff_seconds, 86_400)
    div(diff_days, 30)  # Approximate months
  end

  defp filter_and_rank(scored_candidates, max_candidates, min_score) do
    filtered = scored_candidates
    |> Enum.filter(fn c -> c.match_score >= min_score end)
    |> Enum.sort_by(& &1.match_score, :desc)
    |> Enum.take(max_candidates)

    {:ok, filtered}
  end

  defp persist_scores(scored_candidates) do
    try do
      alias Prismatic.Repo

      # Persist each scored candidate to the database
      Enum.each(scored_candidates, fn scored ->
        candidate = scored.candidate
        session_id = Map.get(candidate, :session_id) || Map.get(candidate, "session_id")

        # Build CandidateScore record
        score_attrs = %{
          session_id: session_id,
          candidate_id: Map.get(candidate, :id) || generate_candidate_id(candidate),
          candidate_name: Map.get(candidate, :name),
          candidate_title: Map.get(candidate, :title),
          candidate_email: Map.get(candidate, :email),
          candidate_linkedin_url: Map.get(candidate, :linkedin_url),
          company_name: Map.get(candidate, :company_name),
          company_domain: Map.get(candidate, :company_domain),
          company_profile_id: Map.get(candidate, :company_profile_id),
          visitor_id: Map.get(candidate, :visitor_id),
          # Scoring components
          match_score: scored.match_score,
          role_match_score: scored.score_components.role_match,
          role_match_type: determine_match_type(scored.score_components.role_match),
          seniority_score: scored.score_components.seniority,
          seniority_level: determine_seniority_level(scored.score_components.seniority),
          current_role_bonus: scored.score_components.current_role,
          is_currently_employed: scored.score_components.current_role == 1.0,
          # Role context
          inferred_roles: extract_inferred_role_names(scored),
          matched_role: extract_matched_role(scored),
          matched_role_confidence: scored.match_score,
          # Prioritization
          is_shortlisted: scored.match_score >= 0.7,
          shortlist_reason: if(scored.match_score >= 0.7, do: Enum.join(scored.reasoning, "; "), else: nil),
          # Metadata
          scoring_version: "2.3",
          metadata: %{
            "score_reasoning" => scored.reasoning,
            "scored_at" => DateTime.utc_now() |> DateTime.to_iso8601()
          }
        }

        # Insert or update the score
        changeset = CandidateScore.changeset(%CandidateScore{}, score_attrs)

        case Repo.insert(changeset, on_conflict: :replace_all, conflict_target: [:session_id, :candidate_id]) do
          {:ok, _stored_score} ->
            Logger.debug("[CandidateScorer] Score persisted for candidate #{score_attrs.candidate_id}")

          {:error, changeset_error} ->
            Logger.warning("[CandidateScorer] Database insert failed: #{inspect(changeset_error.errors)}")
        end
      end)

      {:ok, scored_candidates}
    rescue
      error ->
        Logger.warning("[CandidateScorer] Database persistence failed: #{inspect(error)}, continuing with in-memory data")
        {:ok, scored_candidates}
    end
  end

  # Determine match type based on score
  defp determine_match_type(score) when score >= 1.0, do: "exact"
  defp determine_match_type(score) when score >= 0.7, do: "related"
  defp determine_match_type(score) when score >= 0.5, do: "department"
  defp determine_match_type(_score), do: "none"

  # Determine seniority level from score
  defp determine_seniority_level(score) when score >= 1.0, do: "c_suite"
  defp determine_seniority_level(score) when score >= 0.8, do: "vp_director"
  defp determine_seniority_level(score) when score >= 0.6, do: "manager"
  defp determine_seniority_level(score) when score >= 0.4, do: "senior_ic"
  defp determine_seniority_level(_score), do: "ic"

  # Extract inferred role names from scoring result
  defp extract_inferred_role_names(scored) do
    role_inference = Map.get(scored, :role_inference) || %{}
    primary = get_primary_role(role_inference)
    secondary = get_secondary_roles(role_inference)

    primary_name = if primary, do: [format_role_name(Map.get(primary, :role_key) || Map.get(primary, "role_key"))], else: []
    secondary_names = Enum.map(secondary || [], fn role ->
      format_role_name(Map.get(role, :role_key) || Map.get(role, "role_key"))
    end)

    primary_name ++ secondary_names
  end

  # Extract the matched role name
  defp extract_matched_role(scored) do
    role_inference = Map.get(scored, :role_inference) || %{}
    primary = get_primary_role(role_inference)

    if primary do
      format_role_name(Map.get(primary, :role_key) || Map.get(primary, "role_key"))
    else
      nil
    end
  end

  # Generate a deterministic candidate ID
  defp generate_candidate_id(candidate) do
    data = [
      Map.get(candidate, :email, ""),
      Map.get(candidate, :linkedin_url, ""),
      Map.get(candidate, :name, ""),
      Map.get(candidate, :company_domain, "")
    ] |> Enum.join("|")

    hash = :crypto.hash(:sha256, data)
    "cand_" <> Base.encode16(binary_part(hash, 0, 12), case: :lower)
  end

  defp format_candidate_output(scored_candidates) do
    Enum.map(scored_candidates, fn scored ->
      candidate = scored.candidate

      %{
        id: candidate.id,
        email: candidate.email,
        name: candidate.name,
        title: candidate.title,
        match_score: scored.match_score,
        confidence: candidate.confidence,
        source_provider: candidate.source_provider,
        score_breakdown: %{
          role_match: "#{round(scored.score_components.role_match * 100)}%",
          seniority: "#{round(scored.score_components.seniority * 100)}%",
          current_role: "#{round(scored.score_components.current_role * 100)}%"
        },
        reasoning: scored.reasoning,
        metadata: %{
          seniority: Map.get(candidate.metadata || %{}, "seniority") || detect_seniority_from_title(candidate.title || ""),
          is_current: scored.score_components.current_role == 1.0
        }
      }
    end)
  end

  defp get_primary_role(role_inference) do
    Map.get(role_inference, :primary_role) || Map.get(role_inference, "primary_role")
  end

  defp get_secondary_roles(role_inference) do
    Map.get(role_inference, :secondary_roles) || Map.get(role_inference, "secondary_roles", [])
  end

  defp update_session_inference_cache(session, inference) do
    updated_metadata = Map.merge(session.metadata || %{}, %{
      "role_inference" => inference,
      "role_inference_timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
    })

    # Database persistence for session role inference cache
    try do
      alias Prismatic.Repo
      import Ecto.Query

      session_id = Map.get(session, :session_id) || Map.get(session, "session_id")

      if session_id do
        # Update visitor_sessions table with role inference data
        from(vs in "visitor_sessions",
          where: vs.session_id == ^session_id
        )
        |> Repo.update_all(set: [
          inferred_roles: Jason.encode!(inference.primary_role || %{}),
          updated_at: DateTime.utc_now()
        ])
      end
    rescue
      _ -> :ok  # Continue even if database update fails
    end

    {:ok, %{session | metadata: updated_metadata}}
  end

  defp generate_score_reasoning(candidate, score, primary_role) do
    reasons = []

    # Score level reasoning
    reasons = cond do
      score >= 0.8 -> ["Excellent match - strong alignment with inferred role" | reasons]
      score >= 0.6 -> ["Good match - significant role alignment" | reasons]
      score >= 0.4 -> ["Moderate match - some role indicators present" | reasons]
      true -> ["Weak match - limited role alignment" | reasons]
    end

    # Title match reasoning
    reasons = if primary_role && candidate.title do
      role_name = format_role_name(primary_role.role_key || primary_role["role_key"])
      ["Title: #{candidate.title} vs Inferred: #{role_name}" | reasons]
    else
      reasons
    end

    # Seniority reasoning
    seniority = detect_seniority_from_title(candidate.title || "")
    reasons = if seniority do
      ["Seniority level: #{format_seniority(seniority)}" | reasons]
    else
      reasons
    end

    Enum.take(reasons, 3)
  end

  defp format_role_name(nil), do: "Unknown"
  defp format_role_name(role_key) when is_atom(role_key) do
    role_key |> Atom.to_string() |> format_role_name()
  end
  defp format_role_name(role_key) when is_binary(role_key) do
    role_key
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_seniority(level) do
    case level do
      :c_suite -> "C-Suite/Executive"
      :vp_director -> "VP/Director"
      :manager -> "Manager"
      :senior_ic -> "Senior IC"
      :junior_ic -> "Junior IC"
      _ -> "Unknown"
    end
  end

  @doc """
  Integration point for enrichment pipeline.
  Called after people data is fetched and roles are inferred.
  """
  @spec enrich_with_scores(String.t()) :: {:ok, list(map())} | {:error, term()}
  def enrich_with_scores(session_id) do
    score_session_candidates(session_id, max_candidates: 10, min_score: 0.3)
  end

  @doc """
  Batch scoring for multiple sessions.
  Optimized for performance with concurrent processing.
  """
  @spec score_batch_sessions(list(String.t())) :: {:ok, map()} | {:error, term()}
  def score_batch_sessions(session_ids) when is_list(session_ids) do
    start_time = System.monotonic_time(:millisecond)

    results = session_ids
    |> Task.async_stream(
      fn session_id ->
        {session_id, score_session_candidates(session_id)}
      end,
      max_concurrency: System.schedulers_online(),
      timeout: 5000
    )
    |> Enum.map(fn
      {:ok, {session_id, result}} -> {session_id, result}
      {:exit, reason} -> {:error, reason}
    end)
    |> Map.new()

    elapsed = System.monotonic_time(:millisecond) - start_time
    avg_time = div(elapsed, max(1, length(session_ids)))

    Logger.info("[CandidateScorer] Batch scored #{length(session_ids)} sessions in #{elapsed}ms (avg: #{avg_time}ms)")

    {:ok, results}
  end
end
