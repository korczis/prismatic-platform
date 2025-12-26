defmodule PrismaticOsintSources.Adapters.Global.Clearbit do
  @moduledoc """
  Clearbit OSINT adapter for person and company enrichment.

  Clearbit provides B2B data enrichment for emails and companies
  including firmographic, technographic, and demographic data.

  ## Features

  - **Person API**: Enrich person from email
  - **Company API**: Enrich company from domain
  - **Combined API**: Get person + company in one call
  - **Discovery API**: Find companies matching criteria

  ## API Documentation

  - https://clearbit.com/docs
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = Clearbit.init(api_key: "your-key")
      {:ok, findings} = Clearbit.run("test@example.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://person.clearbit.com/v2"
  @company_base_url "https://company.clearbit.com/v2"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :clearbit

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("CLEARBIT_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      {:ok,
       %{
         api_key: api_key,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("clearbit"),
           {:ok, query_type, query} <- parse_subject(subject),
           {:ok, data} <- lookup(query_type, query, state) do
        findings = build_findings(query_type, query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Enrich person from email.
  """
  @spec person_enrich(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def person_enrich(email, state) do
    lookup(:email, email, state)
  end

  @doc """
  Enrich company from domain.
  """
  @spec company_enrich(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def company_enrich(domain, state) do
    lookup(:domain, domain, state)
  end

  @doc """
  Combined person + company enrichment.
  """
  @spec combined_enrich(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def combined_enrich(email, state) do
    url = "https://person-stream.clearbit.com/v2/combined/find?email=#{URI.encode(email)}"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:email, email, state) do
    url = "#{state.base_url}/people/find?email=#{URI.encode(email)}"
    get_request(url, state)
  end

  defp lookup(:domain, domain, state) do
    url = "#{@company_base_url}/companies/find?domain=#{URI.encode(domain)}"
    get_request(url, state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    # Clearbit uses basic auth with API key as username
    auth = Base.encode64("#{state.api_key}:")

    headers = [
      {"Accept", "application/json"},
      {"Authorization", "Basic #{auth}"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 202, _}, _, _}} ->
        # Async lookup in progress
        {:ok, %{"pending" => true}}

      {:ok, {{_, 404, _}, _, _}} ->
        {:ok, %{"not_found" => true}}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Clearbit API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Clearbit HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_email?(subject) -> {:ok, :email, subject}
      valid_domain?(subject) -> {:ok, :domain, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{email: email}), do: {:ok, :email, email}
  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:email, email, data) do
    build_person_findings(email, data)
  end

  defp build_findings(:domain, domain, data) do
    build_company_findings(domain, data)
  end

  @spec build_person_findings(String.t(), map()) :: [Finding.t()]
  defp build_person_findings(email, data) do
    cond do
      Map.get(data, "not_found") ->
        []

      Map.get(data, "pending") ->
        [
          Finding.new(
            title: "Clearbit: Lookup Pending for #{mask_email(email)}",
            snippet: "Enrichment in progress",
            category: :identity,
            risk_level: :low,
            confidence: 0.50,
            source_type: :tech_analysis,
            source_ref: "https://clearbit.com/",
            metadata: %{
              provider: "clearbit",
              email: mask_email(email),
              status: "pending"
            }
          )
        ]

      true ->
        name = Map.get(data, "name", %{})
        full_name = Map.get(name, "fullName", "Unknown")
        employment = Map.get(data, "employment", %{})
        geo = Map.get(data, "geo", %{})
        facebook = Map.get(data, "facebook", %{})
        twitter = Map.get(data, "twitter", %{})
        linkedin = Map.get(data, "linkedin", %{})
        github = Map.get(data, "github", %{})

        social_profiles = build_social_profiles(facebook, twitter, linkedin, github)

        [
          Finding.new(
            title: "Clearbit: #{full_name}",
            snippet: build_person_snippet(data),
            category: :identity,
            risk_level: :low,
            confidence: 0.90,
            source_type: :tech_analysis,
            source_ref: "https://clearbit.com/",
            metadata: %{
              provider: "clearbit",
              email: mask_email(email),
              full_name: full_name,
              given_name: Map.get(name, "givenName"),
              family_name: Map.get(name, "familyName"),
              title: Map.get(employment, "title"),
              role: Map.get(employment, "role"),
              seniority: Map.get(employment, "seniority"),
              company: Map.get(employment, "name"),
              company_domain: Map.get(employment, "domain"),
              location: Map.get(geo, "city"),
              country: Map.get(geo, "country"),
              avatar: Map.get(data, "avatar"),
              bio: Map.get(data, "bio"),
              social_profiles: social_profiles,
              time_zone: Map.get(data, "timeZone"),
              utc_offset: Map.get(data, "utcOffset")
            }
          )
        ] ++ build_employment_finding(email, employment)
    end
  end

  @spec build_company_findings(String.t(), map()) :: [Finding.t()]
  defp build_company_findings(domain, data) do
    cond do
      Map.get(data, "not_found") ->
        []

      Map.get(data, "pending") ->
        []

      true ->
        name = Map.get(data, "name", domain)
        category = Map.get(data, "category", %{})
        metrics = Map.get(data, "metrics", %{})
        geo = Map.get(data, "geo", %{})
        tech = Map.get(data, "tech", [])
        tags = Map.get(data, "tags", [])

        [
          Finding.new(
            title: "Clearbit: #{name}",
            snippet: build_company_snippet(data),
            category: :business,
            risk_level: :low,
            confidence: 0.90,
            source_type: :tech_analysis,
            source_ref: "https://clearbit.com/",
            metadata: %{
              provider: "clearbit",
              domain: domain,
              name: name,
              legal_name: Map.get(data, "legalName"),
              industry: Map.get(category, "industry"),
              sub_industry: Map.get(category, "subIndustry"),
              sector: Map.get(category, "sector"),
              employees: Map.get(metrics, "employees"),
              employees_range: Map.get(metrics, "employeesRange"),
              annual_revenue: Map.get(metrics, "annualRevenue"),
              estimated_annual_revenue: Map.get(metrics, "estimatedAnnualRevenue"),
              raised: Map.get(metrics, "raised"),
              alexa_global_rank: Map.get(metrics, "alexaGlobalRank"),
              alexa_us_rank: Map.get(metrics, "alexaUsRank"),
              city: Map.get(geo, "city"),
              state: Map.get(geo, "state"),
              country: Map.get(geo, "country"),
              founded_year: Map.get(data, "foundedYear"),
              description: Map.get(data, "description"),
              logo: Map.get(data, "logo"),
              tech_stack: Enum.take(tech, 20),
              tags: tags,
              type: Map.get(data, "type"),
              phone: Map.get(data, "phone")
            }
          )
        ] ++ build_tech_finding(domain, tech)
    end
  end

  @spec build_social_profiles(map(), map(), map(), map()) :: list()
  defp build_social_profiles(facebook, twitter, linkedin, github) do
    profiles = []

    profiles =
      if Map.get(facebook, "handle") do
        [%{network: "facebook", handle: Map.get(facebook, "handle")} | profiles]
      else
        profiles
      end

    profiles =
      if Map.get(twitter, "handle") do
        [%{network: "twitter", handle: Map.get(twitter, "handle")} | profiles]
      else
        profiles
      end

    profiles =
      if Map.get(linkedin, "handle") do
        [%{network: "linkedin", handle: Map.get(linkedin, "handle")} | profiles]
      else
        profiles
      end

    profiles =
      if Map.get(github, "handle") do
        [%{network: "github", handle: Map.get(github, "handle")} | profiles]
      else
        profiles
      end

    profiles
  end

  @spec build_employment_finding(String.t(), map()) :: [Finding.t()]
  defp build_employment_finding(email, employment) do
    company = Map.get(employment, "name")

    if company do
      [
        Finding.new(
          title: "Clearbit: #{mask_email(email)} works at #{company}",
          snippet:
            "#{Map.get(employment, "title", "Unknown")} (#{Map.get(employment, "seniority", "Unknown")})",
          category: :identity,
          risk_level: :low,
          confidence: 0.85,
          source_type: :tech_analysis,
          source_ref: "https://clearbit.com/",
          metadata: %{
            provider: "clearbit",
            email: mask_email(email),
            company: company,
            company_domain: Map.get(employment, "domain"),
            title: Map.get(employment, "title"),
            role: Map.get(employment, "role"),
            seniority: Map.get(employment, "seniority")
          }
        )
      ]
    else
      []
    end
  end

  @spec build_tech_finding(String.t(), list()) :: [Finding.t()]
  defp build_tech_finding(domain, tech) do
    if Enum.empty?(tech) do
      []
    else
      [
        Finding.new(
          title: "Clearbit: #{domain} - #{length(tech)} Technology(ies)",
          snippet: Enum.take(tech, 10) |> Enum.join(", "),
          category: :technical,
          risk_level: :low,
          confidence: 0.85,
          source_type: :tech_analysis,
          source_ref: "https://clearbit.com/",
          metadata: %{
            provider: "clearbit",
            domain: domain,
            tech_count: length(tech),
            tech_stack: tech
          }
        )
      ]
    end
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_person_snippet(map()) :: String.t()
  defp build_person_snippet(data) do
    name = Map.get(data, "name", %{})
    full_name = Map.get(name, "fullName", "Unknown")
    employment = Map.get(data, "employment", %{})
    geo = Map.get(data, "geo", %{})

    title = Map.get(employment, "title")
    company = Map.get(employment, "name")
    location = Map.get(geo, "city")

    job =
      cond do
        title && company -> "#{title} at #{company}"
        title -> title
        company -> company
        true -> "Unknown"
      end

    """
    #{full_name}
    #{job}#{if location, do: " | #{location}", else: ""}
    """
    |> String.trim()
  end

  @spec build_company_snippet(map()) :: String.t()
  defp build_company_snippet(data) do
    name = Map.get(data, "name", "Unknown")
    category = Map.get(data, "category", %{})
    metrics = Map.get(data, "metrics", %{})
    geo = Map.get(data, "geo", %{})

    industry = Map.get(category, "industry", "Unknown")
    employees = Map.get(metrics, "employeesRange", "Unknown")
    location = Map.get(geo, "city")

    """
    #{name}
    #{industry} | #{employees} employees
    #{if location, do: location, else: ""}
    """
    |> String.trim()
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec mask_email(String.t()) :: String.t()
  defp mask_email(email) do
    case String.split(email, "@") do
      [local, domain] when byte_size(local) > 2 ->
        "#{String.first(local)}***#{String.last(local)}@#{domain}"

      _ ->
        "***@***"
    end
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      %{provider: :clearbit, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
