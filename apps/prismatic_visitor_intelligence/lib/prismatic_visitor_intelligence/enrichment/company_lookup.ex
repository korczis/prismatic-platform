defmodule PrismaticVisitorIntelligence.Enrichment.CompanyLookup do
  @moduledoc """
  Company identification from IP addresses.

  ## Methods

  1. Reverse DNS → domain → company
  2. IP range databases (corporate allocations)
  3. ASN organization data
  4. Third-party APIs (Clearbit, ZoomInfo)

  ## Data Provided

  - Company name
  - Domain
  - Industry
  - Employee count
  - Revenue range
  - Location
  - Technologies used
  """

  use GenServer

  require Logger

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Schemas.CompanyProfile
  alias PrismaticVisitorIntelligence.Enrichment.{ReverseDNS, IPIntelligence}

  @cache_table :visitor_company_profiles
  @cache_ttl :timer.hours(24)

  defstruct [:metrics]

  @type company_data :: %{
          company_id: String.t(),
          name: String.t() | nil,
          domain: String.t() | nil,
          industry: String.t() | nil,
          employee_count: non_neg_integer() | nil,
          employee_range: String.t() | nil,
          revenue_range: String.t() | nil,
          headquarters_city: String.t() | nil,
          headquarters_country: String.t() | nil,
          website_url: String.t() | nil,
          linkedin_url: String.t() | nil,
          technologies: [String.t()],
          is_b2b: boolean(),
          confidence_score: float(),
          source: String.t()
        }

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Look up company from IP address.

  ## Examples

      {:ok, company} = CompanyLookup.lookup("203.0.113.42")

  """
  @spec lookup(String.t()) :: {:ok, company_data()} | {:error, term()}
  def lookup(ip_address) when is_binary(ip_address) do
    cache_key = "company:#{ip_address}"

    case Cache.get(@cache_table, cache_key) do
      {:ok, cached} ->
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:lookup, ip_address}, 15_000)
    end
  end

  def lookup(_), do: {:error, :invalid_ip}

  @doc """
  Look up company by domain.

  ## Examples

      {:ok, company} = CompanyLookup.lookup_by_domain("acme.com")

  """
  @spec lookup_by_domain(String.t()) :: {:ok, company_data()} | {:error, term()}
  def lookup_by_domain(domain) when is_binary(domain) do
    cache_key = "company_domain:#{domain}"

    case Cache.get(@cache_table, cache_key) do
      {:ok, cached} ->
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:lookup_by_domain, domain}, 15_000)
    end
  end

  def lookup_by_domain(_), do: {:error, :invalid_domain}

  # Server callbacks

  @impl true
  def init(_opts) do
    Logger.info("[CompanyLookup] Starting...")

    state = %__MODULE__{
      metrics: %{
        total_lookups: 0,
        identified: 0,
        unidentified: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:lookup, ip_address}, _from, state) do
    result = perform_ip_lookup(ip_address)
    new_state = update_metrics(state, result)

    case result do
      {:ok, company} ->
        cache_key = "company:#{ip_address}"
        Cache.put(@cache_table, cache_key, company, ttl: @cache_ttl)
        {:reply, {:ok, company}, new_state}

      error ->
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call({:lookup_by_domain, domain}, _from, state) do
    result = perform_domain_lookup(domain)
    new_state = update_metrics(state, result)

    case result do
      {:ok, company} ->
        cache_key = "company_domain:#{domain}"
        Cache.put(@cache_table, cache_key, company, ttl: @cache_ttl)
        {:reply, {:ok, company}, new_state}

      error ->
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.metrics, state}
  end

  # Private functions

  defp perform_ip_lookup(ip_address) do
    # Try multiple methods in order of reliability

    # 1. Try reverse DNS first
    with {:ok, rdns_data} <- ReverseDNS.lookup(ip_address),
         domain when is_binary(domain) <- extract_domain_from_rdns(rdns_data),
         {:ok, company} <- perform_domain_lookup(domain) do
      {:ok, Map.put(company, :source, "reverse_dns")}
    else
      _ ->
        # 2. Try ASN/ISP data from IP intelligence
        case IPIntelligence.lookup(ip_address) do
          {:ok, ip_data} when not is_nil(ip_data.org) and ip_data.org != "" ->
            company = build_company_from_ip_data(ip_data)
            {:ok, company}

          _ ->
            {:error, :company_not_found}
        end
    end
  end

  defp perform_domain_lookup(domain) do
    normalized_domain = normalize_domain(domain)

    # Skip common ISPs and consumer domains
    if consumer_domain?(normalized_domain) do
      {:error, :consumer_domain}
    else
      company = build_company_from_domain(normalized_domain)
      {:ok, company}
    end
  end

  defp extract_domain_from_rdns(rdns_data) do
    hostname = Map.get(rdns_data, :hostname)

    if is_binary(hostname) do
      # Extract root domain from hostname
      parts = String.split(hostname, ".")

      if length(parts) >= 2 do
        parts
        |> Enum.take(-2)
        |> Enum.join(".")
      else
        nil
      end
    else
      nil
    end
  end

  defp build_company_from_ip_data(ip_data) do
    company_id = CompanyProfile.generate_company_id(ip_data.org || ip_data.isp || "unknown")

    %{
      company_id: company_id,
      name: ip_data.org || ip_data.isp,
      domain: nil,
      industry: guess_industry_from_asn(ip_data.asn_name),
      employee_count: nil,
      employee_range: nil,
      revenue_range: nil,
      headquarters_city: ip_data.city,
      headquarters_country: ip_data.country,
      website_url: nil,
      linkedin_url: nil,
      technologies: [],
      is_b2b: not ip_data.is_datacenter,
      confidence_score: 0.4,
      source: "asn_data"
    }
  end

  defp build_company_from_domain(domain) do
    company_id = CompanyProfile.generate_company_id(domain)

    # In production, this would call Clearbit/ZoomInfo APIs
    # For now, we build a basic profile from the domain
    name = domain
           |> String.split(".")
           |> List.first()
           |> String.capitalize()

    %{
      company_id: company_id,
      name: name,
      domain: domain,
      industry: nil,
      employee_count: nil,
      employee_range: nil,
      revenue_range: nil,
      headquarters_city: nil,
      headquarters_country: nil,
      website_url: "https://#{domain}",
      linkedin_url: nil,
      technologies: [],
      is_b2b: true,
      confidence_score: 0.6,
      source: "domain_lookup"
    }
  end

  defp normalize_domain(domain) do
    domain
    |> String.downcase()
    |> String.replace(~r/^(www\.)/, "")
    |> String.trim()
  end

  defp consumer_domain?(domain) do
    consumer_domains = [
      "gmail.com",
      "yahoo.com",
      "hotmail.com",
      "outlook.com",
      "aol.com",
      "icloud.com",
      "comcast.net",
      "verizon.net",
      "att.net",
      "spectrum.net",
      "cox.net",
      "charter.net"
    ]

    domain in consumer_domains or
      String.ends_with?(domain, ".residential") or
      String.contains?(domain, "dyn") or
      String.contains?(domain, "pool")
  end

  defp guess_industry_from_asn(nil), do: nil

  defp guess_industry_from_asn(asn_name) do
    cond do
      String.contains?(asn_name, ["GOOGLE", "AMAZON", "MICROSOFT", "APPLE"]) -> "Technology"
      String.contains?(asn_name, ["BANK", "FINANCIAL"]) -> "Finance"
      String.contains?(asn_name, ["UNIVERSITY", "COLLEGE", "EDU"]) -> "Education"
      String.contains?(asn_name, ["HOSPITAL", "HEALTH", "MEDICAL"]) -> "Healthcare"
      String.contains?(asn_name, ["GOVERNMENT", "GOV"]) -> "Government"
      true -> nil
    end
  end

  defp update_metrics(state, {:ok, _}) do
    new_metrics = %{state.metrics |
      total_lookups: state.metrics.total_lookups + 1,
      identified: state.metrics.identified + 1
    }

    %{state | metrics: new_metrics}
  end

  defp update_metrics(state, {:error, _}) do
    new_metrics = %{state.metrics |
      total_lookups: state.metrics.total_lookups + 1,
      unidentified: state.metrics.unidentified + 1
    }

    %{state | metrics: new_metrics}
  end
end
