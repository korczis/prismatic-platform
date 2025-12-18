defmodule PrismaticVisitorIntelligence.Enrichment.PeopleDataFetcher do
  @moduledoc """
  People data enrichment module that fetches candidate information
  using existing clients and persists results to visitor_candidates table.

  HAWKEYE-4 Implementation: People Data Integration
  """

  require Logger
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, VisitorCandidate}
  alias PrismaticVisitorIntelligence.Clients.{Hunter, PeopleDataLabs, Lusha}
  alias PrismaticVisitorIntelligence.SafeCandidate
  alias Prismatic.Repo
  import Ecto.Query

  @doc """
  Fetches people data for a visitor session based on company information.
  Saves candidates to the visitor_candidates table with epistemic confidence.
  """
  def fetch_people_for_session(session_id) when is_binary(session_id) do
    with {:ok, session} <- get_session_with_company(session_id),
         {:ok, domain} <- extract_company_domain(session),
         {:ok, candidates} <- fetch_candidates(domain, session),
         {:ok, saved_candidates} <- save_candidates(session, candidates),
         {:ok, scored_candidates} <- score_candidates_if_roles_inferred(session_id) do

      Logger.info("[PeopleDataFetcher] Found #{length(saved_candidates)} candidates for session #{session_id}, scored: #{length(scored_candidates || [])}")
      {:ok, scored_candidates || saved_candidates}
    else
      {:error, :no_company_data} ->
        Logger.debug("[PeopleDataFetcher] No company data available for session #{session_id}")
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("[PeopleDataFetcher] Failed to fetch people for session #{session_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Fetches people data for multiple sessions in batch.
  """
  def fetch_batch(session_ids) when is_list(session_ids) do
    results = Enum.map(session_ids, fn session_id ->
      case fetch_people_for_session(session_id) do
        {:ok, candidates} -> {:ok, candidates}
        {:error, _} = error -> error
      end
    end)

    total_candidates = results
    |> Enum.filter(fn {status, _} -> status == :ok end)
    |> Enum.map(fn {:ok, candidates} -> length(candidates) end)
    |> Enum.sum()

    Logger.info("[PeopleDataFetcher] Batch complete: #{total_candidates} total candidates found")
    {:ok, results}
  end

  # Private functions

  defp get_session_with_company(session_id) do
    query = from(s in VisitorSession,
      where: s.session_id == ^session_id,
      preload: [:visitor_candidates]
    )

    case Repo.one(query) do
      nil -> {:error, :session_not_found}
      session -> {:ok, session}
    end
  end

  defp extract_company_domain(%VisitorSession{} = session) do
    cond do
      session.company_domain && session.company_domain != "" ->
        {:ok, session.company_domain}

      session.company_data && is_map(session.company_data) ->
        domain = Map.get(session.company_data, "domain") || Map.get(session.company_data, :domain)
        if domain, do: {:ok, domain}, else: {:error, :no_company_data}

      true ->
        {:error, :no_company_data}
    end
  end

  defp fetch_candidates(domain, session) do
    # Try multiple sources with fallback chain
    _candidates = []

    # Try Hunter.io email finder
    hunter_candidates = fetch_from_hunter(domain, session)

    # Try PeopleDataLabs if Hunter didn't return enough
    pdl_candidates = if length(hunter_candidates) < 3 do
      fetch_from_people_data_labs(domain, session)
    else
      []
    end

    # Try Lusha as last resort
    lusha_candidates = if length(hunter_candidates) + length(pdl_candidates) < 2 do
      fetch_from_lusha(domain, session)
    else
      []
    end

    all_candidates = hunter_candidates ++ pdl_candidates ++ lusha_candidates
    |> Enum.uniq_by(fn c -> String.downcase(c.email || "") end)
    |> Enum.take(10)  # Limit to top 10 candidates

    {:ok, all_candidates}
  end

  defp fetch_from_hunter(domain, _session) do
    case Hunter.search_domain(domain) do
      {:ok, %{"data" => %{"emails" => emails}}} when is_list(emails) ->
        emails
        |> Enum.map(&build_candidate_from_hunter/1)
        |> Enum.filter(&(&1 != nil))

      _ ->
        []
    end
  end

  defp build_candidate_from_hunter(email_data) do
    %{
      email: email_data["value"],
      name: "#{email_data["first_name"]} #{email_data["last_name"]}" |> String.trim(),
      title: email_data["position"],
      source_provider: "hunter.io",
      confidence: (email_data["confidence"] || 50) / 100.0,
      metadata: %{
        linkedin: email_data["linkedin"],
        twitter: email_data["twitter"],
        phone: email_data["phone_number"],
        seniority: email_data["seniority"],
        department: email_data["department"],
        sources: email_data["sources"] || []
      }
    }
  end

  defp fetch_from_people_data_labs(domain, _session) do
    # Search for employees using the domain
    case PeopleDataLabs.search_employees(domain, %{}) do
      {:ok, %{"data" => people}} when is_list(people) ->
        people
        |> Enum.take(5)
        |> Enum.map(&build_candidate_from_pdl/1)
        |> Enum.filter(&(&1 != nil))

      _ ->
        []
    end
  end

  defp build_candidate_from_pdl(person) do
    %{
      email: person["work_email"] || List.first(person["emails"] || []),
      name: person["full_name"],
      title: person["job_title"],
      source_provider: "peopledatalabs",
      confidence: person["likelihood"] || 0.6,
      metadata: %{
        linkedin: person["linkedin_url"],
        company: person["job_company_name"],
        location: person["job_company_location_name"],
        seniority: person["job_title_levels"],
        skills: person["skills"] || []
      }
    }
  end

  defp fetch_from_lusha(domain, _session) do
    case Lusha.search_company(domain) do
      {:ok, %{"data" => %{"contacts" => contacts}}} when is_list(contacts) ->
        contacts
        |> Enum.take(3)
        |> Enum.map(&build_candidate_from_lusha/1)
        |> Enum.filter(&(&1 != nil))

      _ ->
        []
    end
  end

  defp build_candidate_from_lusha(contact) do
    %{
      email: contact["email"],
      name: contact["full_name"],
      title: contact["title"],
      source_provider: "lusha",
      confidence: 0.7,  # Lusha doesn't provide confidence scores
      metadata: %{
        company: contact["company"],
        location: contact["location"],
        phone: contact["phone"]
      }
    }
  end

  defp save_candidates(%VisitorSession{} = session, candidates) do
    saved = Enum.map(candidates, fn candidate_data ->
      # Create SafeCandidate with epistemic protection
      # Using confidence from the candidate data, no abstention for now
      safe_candidate = SafeCandidate.new(
        candidate_data,
        Map.get(candidate_data, :confidence) || Map.get(candidate_data, "confidence", 0.0),
        nil
      )

      # Determine epistemic state based on confidence
      epistemic_state = determine_epistemic_state(SafeCandidate.epistemic_confidence(safe_candidate))

      attrs = %{
        session_id: session.session_id,
        email: SafeCandidate.display_email(safe_candidate),
        name: SafeCandidate.display_name(safe_candidate),
        title: SafeCandidate.display_title(safe_candidate),
        confidence: SafeCandidate.epistemic_confidence(safe_candidate),
        source_provider: Map.get(candidate_data, :source_provider) || Map.get(candidate_data, "source_provider"),
        epistemic_state: epistemic_state,
        reasoning: nil,  # SafeCandidate doesn't have reasoning field
        metadata: Map.merge(Map.get(candidate_data, :metadata) || Map.get(candidate_data, "metadata", %{}), %{
          safe_candidate: safe_candidate,
          enrichment_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }),
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      case Repo.insert(%VisitorCandidate{} |> Ecto.Changeset.change(attrs), on_conflict: :nothing) do
        {:ok, candidate} ->
          Logger.debug("[PeopleDataFetcher] Saved candidate #{candidate.email} for session #{session.session_id}")
          candidate

        {:error, changeset} ->
          Logger.warning("[PeopleDataFetcher] Failed to save candidate: #{inspect(changeset.errors)}")
          nil
      end
    end)
    |> Enum.filter(&(&1 != nil))

    {:ok, saved}
  end

  defp determine_epistemic_state(confidence) do
    cond do
      confidence >= 0.8 -> "verified"
      confidence >= 0.6 -> "probable"
      confidence >= 0.4 -> "candidate"
      true -> "uncertain"
    end
  end

  @doc """
  Handles VPN/proxy detection and stores in enrichment_status.
  """
  def handle_vpn_detection(%VisitorSession{} = session, is_vpn) do
    status = if is_vpn do
      "vpn_detected"
    else
      session.enrichment_status || "pending"
    end

    metadata = Map.merge(session.metadata || %{}, %{
      vpn_detected: is_vpn,
      vpn_check_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    session
    |> Ecto.Changeset.change(%{
      enrichment_status: status,
      metadata: metadata
    })
    |> Repo.update()
  end

  @doc """
  Gets sessions that need people enrichment.
  """
  def get_sessions_needing_people_data(limit \\ 50) do
    # Subquery to find sessions with candidates
    sessions_with_candidates = from(c in VisitorCandidate,
      select: c.session_id,
      distinct: true
    )

    query = from(s in VisitorSession,
      where: s.enrichment_status == "completed",  # Company enrichment done
      where: not is_nil(s.company_domain),
      where: s.session_id not in subquery(sessions_with_candidates),
      where: s.is_active == true,
      limit: ^limit,
      order_by: [desc: s.engagement_score, desc: s.last_activity_at]
    )

    Repo.all(query)
  end

  # Private helper to score candidates after role inference
  defp score_candidates_if_roles_inferred(session_id) do
    # Check if we have inferred roles for this session
    # If yes, run the candidate scorer
    case PrismaticVisitorIntelligence.CandidateScorer.enrich_with_scores(session_id) do
      {:ok, scored} -> {:ok, scored}
      {:error, _} -> {:ok, nil}  # Don't fail if scoring fails
    end
  end
end