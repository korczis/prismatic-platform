defmodule PrismaticVisitorIntelligence.Enrichment.CompanyEnricher do
  @moduledoc """
  Company enrichment module that fetches company data using existing clients
  and persists results to the database.

  HAWKEYE-4 Implementation: Company Enrichment Integration
  """

  require Logger
  alias PrismaticVisitorIntelligence.Schemas.VisitorSession
  alias PrismaticVisitorIntelligence.Clients.Hunter
  alias PrismaticVisitorIntelligence.Enrichment.{DomainIntelligence, CompanyLookup}
  alias Prismatic.Repo
  import Ecto.Query

  @doc """
  Enriches a visitor session with company data.
  Saves the enrichment results to the company_data JSONB field.
  """
  def enrich_session(session_id) when is_binary(session_id) do
    with {:ok, session} <- get_session(session_id),
         {:ok, domain} <- extract_domain(session),
         {:ok, company_data} <- fetch_company_data(domain),
         {:ok, updated_session} <- save_company_data(session, company_data) do

      Logger.info("[CompanyEnricher] Successfully enriched session #{session_id}")
      {:ok, updated_session}
    else
      {:error, :no_domain} ->
        Logger.debug("[CompanyEnricher] No domain to enrich for session #{session_id}")
        {:ok, :skipped}

      {:error, reason} = error ->
        Logger.error("[CompanyEnricher] Failed to enrich session #{session_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Enriches multiple sessions in batch.
  """
  def enrich_batch(session_ids) when is_list(session_ids) do
    results = Enum.map(session_ids, fn session_id ->
      case enrich_session(session_id) do
        {:ok, session} -> {:ok, session}
        {:error, _} = error -> error
      end
    end)

    successful = Enum.count(results, fn {status, _} -> status == :ok end)
    Logger.info("[CompanyEnricher] Batch enrichment complete: #{successful}/#{length(session_ids)} succeeded")

    {:ok, results}
  end

  # Private functions

  defp get_session(session_id) do
    case Repo.get(VisitorSession, session_id) do
      nil -> {:error, :session_not_found}
      session -> {:ok, session}
    end
  end

  defp extract_domain(%VisitorSession{} = session) do
    cond do
      # Check if we already have a company domain
      session.company_domain && session.company_domain != "" ->
        {:ok, session.company_domain}

      # Try to extract from IP using reverse DNS
      session.ip_address ->
        case DomainIntelligence.lookup_domain(to_string(session.ip_address)) do
          {:ok, domain} -> {:ok, domain}
          _ -> {:error, :no_domain}
        end

      true ->
        {:error, :no_domain}
    end
  end

  defp fetch_company_data(domain) do
    # Try Hunter.io first for domain enrichment
    with {:error, _} <- fetch_from_hunter(domain),
         {:error, _} <- fetch_from_company_lookup(domain) do
      Logger.warning("[CompanyEnricher] No enrichment data found for domain #{domain}")
      {:ok, %{domain: domain, enrichment_status: "no_data"}}
    else
      {:ok, data} ->
        {:ok, Map.put(data, :enrichment_timestamp, DateTime.utc_now() |> DateTime.truncate(:second))}
    end
  end

  defp fetch_from_hunter(domain) do
    case Hunter.search_domain(domain) do
      {:ok, %{"data" => data}} when is_map(data) ->
        company_data = %{
          source: "hunter.io",
          domain: domain,
          organization: data["organization"],
          industry: data["industry"],
          size_range: data["size"],
          country: data["country"],
          technologies: data["technologies"] || [],
          social_profiles: %{
            linkedin: data["linkedin_url"],
            twitter: data["twitter"],
            facebook: data["facebook"]
          },
          email_pattern: data["pattern"],
          total_employees_with_emails: data["emails_count"] || 0,
          confidence_score: calculate_confidence(data),
          raw_data: data
        }

        {:ok, company_data}

      error ->
        Logger.debug("[CompanyEnricher] Hunter.io lookup failed for #{domain}: #{inspect(error)}")
        {:error, :hunter_failed}
    end
  end

  defp fetch_from_company_lookup(domain) do
    case CompanyLookup.lookup_by_domain(domain) do
      {:ok, data} when is_map(data) ->
        company_data = %{
          source: "company_lookup",
          domain: domain,
          organization: Map.get(data, :name),
          industry: Map.get(data, :industry),
          size_range: Map.get(data, :employee_count),
          country: Map.get(data, :country),
          description: Map.get(data, :description),
          confidence_score: Map.get(data, :confidence, 0.5),
          raw_data: data
        }

        {:ok, company_data}

      error ->
        Logger.debug("[CompanyEnricher] CompanyLookup failed for #{domain}: #{inspect(error)}")
        {:error, :lookup_failed}
    end
  end

  defp save_company_data(%VisitorSession{} = session, company_data) do
    # Merge with existing company_data if present
    existing_data = session.company_data || %{}
    merged_data = Map.merge(existing_data, company_data)

    changeset = session
    |> Ecto.Changeset.change(%{
      company_data: merged_data,
      company_name: Map.get(company_data, :organization) || session.company_name,
      company_domain: Map.get(company_data, :domain) || session.company_domain,
      company_industry: Map.get(company_data, :industry) || session.company_industry,
      company_size: Map.get(company_data, :size_range) || session.company_size,
      company_confidence: Map.get(company_data, :confidence_score) || session.company_confidence,
      enrichment_status: "completed",
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    Repo.update(changeset)
  end

  defp calculate_confidence(hunter_data) do
    factors = [
      {hunter_data["organization"] != nil, 0.3},
      {hunter_data["emails_count"] && hunter_data["emails_count"] > 0, 0.3},
      {hunter_data["industry"] != nil, 0.2},
      {hunter_data["linkedin_url"] != nil, 0.2}
    ]

    Enum.reduce(factors, 0.0, fn {condition, weight}, acc ->
      if condition, do: acc + weight, else: acc
    end)
  end

  @doc """
  Checks if a session needs enrichment.
  """
  def needs_enrichment?(%VisitorSession{} = session) do
    session.enrichment_status in [nil, "pending", "failed"] ||
      (session.company_data == nil && session.ip_address != nil)
  end

  @doc """
  Gets sessions that need company enrichment.
  """
  def get_sessions_needing_enrichment(limit \\ 100) do
    query = from(s in VisitorSession,
      where: s.enrichment_status in ["pending"] or is_nil(s.enrichment_status),
      where: not is_nil(s.ip_address),
      where: s.is_active == true,
      limit: ^limit,
      order_by: [desc: s.last_activity_at]
    )

    Repo.all(query)
  end
end