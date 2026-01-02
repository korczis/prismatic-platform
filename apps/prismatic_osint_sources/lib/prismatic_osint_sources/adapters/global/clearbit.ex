defmodule PrismaticOsintSources.Adapters.Global.Clearbit do
  @moduledoc """
  Clearbit OSINT adapter for company and person enrichment.

  Clearbit provides company and person data enrichment from
  email addresses, domains, and company names.

  ## Features

  - **Company Enrichment**: Domain to company data
  - **Person Enrichment**: Email to person data
  - **Prospector**: Find contacts at companies
  - **Reveal**: IP to company identification
  - **Risk**: Email and domain risk scoring

  ## API Documentation

  - https://clearbit.com/docs
  - Rate Limits: Based on subscription tier

  ## Usage

      {:ok, state} = Clearbit.init(api_key: "your-key")
      {:ok, findings} = Clearbit.run("domain.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          timeout: non_neg_integer()
        }

  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :clearbit

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("CLEARBIT_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      {:ok,
       %{
         api_key: api_key,
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.run(arg_3, %{})
    result
  """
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
  Enrich company data from domain.
  """
  @spec enrich_company(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes enrich company.

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.enrich_company(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.enrich_company(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.enrich_company(arg_3, %{})
    result
  """
  def enrich_company(domain, state) do
    url = "https://company.clearbit.com/v2/companies/find?domain=#{URI.encode(domain)}"
    get_request(url, state)
  end

  @doc """
  Enrich person data from email.
  """
  @spec enrich_person(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes enrich person.

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.enrich_person("user1@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.enrich_person("user2@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.enrich_person("user3@example.com", %{})
    result
  """
  def enrich_person(email, state) do
    url = "https://person.clearbit.com/v2/people/find?email=#{URI.encode(email)}"
    get_request(url, state)
  end

  @doc """
  Combined person and company enrichment.
  """
  @spec enrich_combined(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes enrich combined.

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.enrich_combined("user1@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.enrich_combined("user2@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Clearbit.enrich_combined("user3@example.com", %{})
    result
  """
  def enrich_combined(email, state) do
    url = "https://person.clearbit.com/v2/combined/find?email=#{URI.encode(email)}"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:domain, query, state), do: enrich_company(query, state)
  defp lookup(:email, query, state), do: enrich_combined(query, state)
  defp lookup(:company, query, state), do: enrich_company(query, state)

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    auth = Base.encode64("#{state.api_key}:")

    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Authorization", String.to_charlist("Basic #{auth}")},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 202, _}, _, _}} ->
        {:error, :processing}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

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
      String.contains?(subject, "@") ->
        {:ok, :email, subject}

      String.match?(subject, ~r/^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z]{2,})+$/i) ->
        {:ok, :domain, subject}

      true ->
        {:ok, :company, subject}
    end
  end

  defp parse_subject(%{email: email}), do: {:ok, :email, email}
  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(%{company: company}), do: {:ok, :company, company}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(query_type, query, data) do
    # Handle combined response (person + company)
    person = Map.get(data, "person") || data
    company = Map.get(data, "company") || Map.get(data, "company") || %{}

    person_info = extract_person_info(person)
    company_info = extract_company_info(company)

    title =
      case query_type do
        :email -> "Clearbit: #{query} - #{person_info.name || "Unknown"}"
        :domain -> "Clearbit: #{query} - #{company_info.name || "Unknown"}"
        :company -> "Clearbit: #{query}"
      end

    [
      Finding.new(
        title: title,
        snippet: build_snippet(query_type, person_info, company_info),
        category: :identity,
        risk_level: :low,
        confidence: 0.90,
        source_type: :data_aggregator,
        source_ref: "https://clearbit.com/",
        metadata: %{
          provider: "clearbit",
          query: query,
          query_type: query_type,
          person: person_info,
          company: company_info,
          raw_data: data
        }
      )
    ]
  end

  @spec extract_person_info(map()) :: map()
  defp extract_person_info(person) do
    %{
      name: get_in(person, ["name", "fullName"]),
      first_name: get_in(person, ["name", "givenName"]),
      last_name: get_in(person, ["name", "familyName"]),
      email: Map.get(person, "email"),
      title: get_in(person, ["employment", "title"]),
      role: get_in(person, ["employment", "role"]),
      seniority: get_in(person, ["employment", "seniority"]),
      company_name: get_in(person, ["employment", "name"]),
      linkedin: get_in(person, ["linkedin", "handle"]),
      twitter: get_in(person, ["twitter", "handle"]),
      github: get_in(person, ["github", "handle"]),
      location: Map.get(person, "location"),
      bio: Map.get(person, "bio"),
      avatar: Map.get(person, "avatar")
    }
  end

  @spec extract_company_info(map()) :: map()
  defp extract_company_info(company) do
    %{
      name: Map.get(company, "name"),
      legal_name: Map.get(company, "legalName"),
      domain: Map.get(company, "domain"),
      description: Map.get(company, "description"),
      founded_year: Map.get(company, "foundedYear"),
      location: Map.get(company, "location"),
      employees: Map.get(company, "metrics", %{}) |> Map.get("employees"),
      employees_range: Map.get(company, "metrics", %{}) |> Map.get("employeesRange"),
      raised: Map.get(company, "metrics", %{}) |> Map.get("raised"),
      annual_revenue: Map.get(company, "metrics", %{}) |> Map.get("annualRevenue"),
      industry: Map.get(company, "category", %{}) |> Map.get("industry"),
      sector: Map.get(company, "category", %{}) |> Map.get("sector"),
      tech: Map.get(company, "tech") || [],
      linkedin: get_in(company, ["linkedin", "handle"]),
      twitter: get_in(company, ["twitter", "handle"]),
      facebook: get_in(company, ["facebook", "handle"]),
      logo: Map.get(company, "logo")
    }
  end

  @spec build_snippet(atom(), map(), map()) :: String.t()
  defp build_snippet(:email, person, company) do
    name = person.name || "Unknown"
    title = person.title || "Unknown role"
    company_name = person.company_name || company.name || "Unknown company"

    """
    #{name} - #{title}
    Company: #{company_name}
    #{if person.linkedin, do: "LinkedIn: #{person.linkedin}", else: ""}
    """
    |> String.trim()
  end

  defp build_snippet(:domain, _person, company) do
    employees_str =
      if company.employees_range do
        "#{company.employees_range} employees"
      else
        "Size unknown"
      end

    """
    #{company.name || "Unknown"} - #{company.industry || "Unknown industry"}
    #{employees_str}
    #{if company.description, do: truncate(company.description, 100), else: ""}
    """
    |> String.trim()
  end

  defp build_snippet(:company, _person, company) do
    build_snippet(:domain, %{}, company)
  end

  @spec truncate(String.t() | nil, integer()) :: String.t()
  defp truncate(nil, _), do: ""

  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length) <> "..."
    else
      string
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
