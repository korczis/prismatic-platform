defmodule PrismaticOsintSources.Adapters.Global.FullContact do
  @moduledoc """
  FullContact OSINT adapter for identity resolution and enrichment.

  FullContact provides person and company identity resolution
  with multi-factor matching and enrichment.

  ## Features

  - **Person Enrichment**: Email, phone, social handles
  - **Company Enrichment**: Domain-based company data
  - **Identity Resolution**: Multi-identifier matching
  - **Tags & Insights**: Behavioral and demographic data
  - **Verification**: Identity verification services

  ## API Documentation

  - https://docs.fullcontact.com/
  - Rate Limits: Based on subscription tier

  ## Usage

      {:ok, state} = FullContact.init(api_key: "your-key")
      {:ok, findings} = FullContact.run("person@example.com", state)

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

  @default_base_url "https://api.fullcontact.com/v3"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :fullcontact

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.FullContact.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.FullContact.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.FullContact.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("FULLCONTACT_API_KEY")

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
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.FullContact.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.FullContact.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.FullContact.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("fullcontact"),
           {:ok, query_type, identifiers} <- parse_subject(subject),
           {:ok, data} <- enrich(query_type, identifiers, state) do
        findings = build_findings(query_type, identifiers, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Enrich person data.
  """
  @spec enrich_person(map(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes enrich person.

    iex> PrismaticOsintSources.Adapters.Global.FullContact.enrich_person("id_1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.FullContact.enrich_person("id_2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.FullContact.enrich_person("id_3", %{})
    result
  """
  def enrich_person(identifiers, state) do
    url = "#{state.base_url}/person.enrich"
    post_request(url, identifiers, state)
  end

  @doc """
  Enrich company data.
  """
  @spec enrich_company(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes enrich company.

    iex> PrismaticOsintSources.Adapters.Global.FullContact.enrich_company(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.FullContact.enrich_company(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.FullContact.enrich_company(arg_3, %{})
    result
  """
  def enrich_company(domain, state) do
    url = "#{state.base_url}/company.enrich"
    post_request(url, %{"domain" => domain}, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec enrich(atom(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp enrich(:person, identifiers, state), do: enrich_person(identifiers, state)
  defp enrich(:company, %{domain: domain}, state), do: enrich_company(domain, state)

  @spec post_request(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp post_request(url, body, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Content-Type", ~c"application/json"},
      {~c"Authorization", String.to_charlist("Bearer #{state.api_key}")},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    body_json = Jason.encode!(body)

    case :httpc.request(
           :post,
           {String.to_charlist(url), headers, ~c"application/json", body_json},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, resp_body}} ->
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, 202, _}, _headers, resp_body}} ->
        # Accepted but processing
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, resp_body}} ->
        Logger.warning("FullContact API error: #{status} - #{resp_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("FullContact HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), map()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      String.contains?(subject, "@") ->
        {:ok, :person, %{"email" => subject}}

      String.match?(subject, ~r/^\+?[\d\-\s\(\)]+$/) ->
        {:ok, :person, %{"phone" => subject}}

      String.match?(subject, ~r/^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z]{2,})+$/i) ->
        {:ok, :company, %{domain: subject}}

      true ->
        {:ok, :person, %{"name" => subject}}
    end
  end

  defp parse_subject(%{domain: domain}) do
    {:ok, :company, %{domain: domain}}
  end

  defp parse_subject(%{} = map) when map_size(map) > 0 do
    identifiers =
      map
      |> Enum.map(fn {k, v} -> {Atom.to_string(k), v} end)
      |> Map.new()

    {:ok, :person, identifiers}
  end

  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), map(), map()) :: [Finding.t()]
  defp build_findings(:person, identifiers, data) do
    name = Map.get(data, "fullName") || format_identifiers(identifiers)
    details = Map.get(data, "details") || %{}

    person_info = %{
      name: Map.get(data, "fullName"),
      age_range: Map.get(data, "ageRange"),
      gender: Map.get(data, "gender"),
      location: Map.get(data, "location"),
      title: Map.get(data, "title"),
      organization: Map.get(data, "organization"),
      bio: Map.get(data, "bio"),
      avatar: Map.get(data, "avatar"),
      linkedin: get_in(data, ["linkedin"]),
      twitter: get_in(data, ["twitter"]),
      facebook: get_in(data, ["facebook"]),
      emails: Map.get(details, "emails") || [],
      phones: Map.get(details, "phones") || [],
      locations: Map.get(details, "locations") || [],
      employment: Map.get(details, "employment") || [],
      education: Map.get(details, "education") || [],
      photos: Map.get(details, "photos") || [],
      urls: Map.get(details, "urls") || []
    }

    [
      Finding.new(
        title: "FullContact: #{truncate(name, 40)}",
        snippet: build_person_snippet(person_info),
        category: :identity,
        risk_level: :low,
        confidence: calculate_confidence(data),
        source_type: :data_aggregator,
        source_ref: "https://fullcontact.com/",
        metadata: %{
          provider: "fullcontact",
          query_type: :person,
          identifiers: identifiers,
          person: person_info,
          raw_data: data
        }
      )
    ]
  end

  defp build_findings(:company, identifiers, data) do
    name = Map.get(data, "name") || Map.get(identifiers, :domain)

    company_info = %{
      name: Map.get(data, "name"),
      domain: Map.get(identifiers, :domain),
      location: Map.get(data, "location"),
      industry: get_in(data, ["category", "name"]),
      employees: Map.get(data, "employees"),
      founded: Map.get(data, "founded"),
      description: Map.get(data, "bio"),
      logo: Map.get(data, "logo"),
      linkedin: get_in(data, ["linkedin"]),
      twitter: get_in(data, ["twitter"]),
      facebook: get_in(data, ["facebook"]),
      keywords: Map.get(data, "keywords") || []
    }

    [
      Finding.new(
        title: "FullContact: #{truncate(name, 40)}",
        snippet: build_company_snippet(company_info),
        category: :business,
        risk_level: :low,
        confidence: calculate_confidence(data),
        source_type: :data_aggregator,
        source_ref: "https://fullcontact.com/",
        metadata: %{
          provider: "fullcontact",
          query_type: :company,
          identifiers: identifiers,
          company: company_info,
          raw_data: data
        }
      )
    ]
  end

  @spec format_identifiers(map()) :: String.t()
  defp format_identifiers(identifiers) do
    identifiers
    |> Enum.take(2)
    |> Enum.map(fn {_k, v} -> to_string(v) end)
    |> Enum.join(", ")
  end

  @spec calculate_confidence(map()) :: float()
  defp calculate_confidence(data) do
    likelihood = Map.get(data, "likelihood") || 0.5

    cond do
      likelihood >= 0.9 -> 0.95
      likelihood >= 0.7 -> 0.80
      likelihood >= 0.5 -> 0.65
      true -> 0.40
    end
  end

  @spec build_person_snippet(map()) :: String.t()
  defp build_person_snippet(person) do
    job =
      case person.employment do
        [first | _] -> "#{first["title"] || "Unknown"} at #{first["name"] || "Unknown"}"
        [] -> "#{person.title || "Unknown"} at #{person.organization || "Unknown"}"
      end

    location = person.location || "Location unknown"

    """
    #{person.name || "Unknown"}
    #{job}
    #{location}
    """
    |> String.trim()
  end

  @spec build_company_snippet(map()) :: String.t()
  defp build_company_snippet(company) do
    size_str = if company.employees, do: "~#{company.employees} employees", else: "Size unknown"
    industry = company.industry || "Industry unknown"

    """
    #{company.name || "Unknown"}
    #{industry} | #{size_str}
    #{truncate(company.description || "", 80)}
    """
    |> String.trim()
  end

  @spec truncate(String.t(), integer()) :: String.t()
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
      %{provider: :fullcontact, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
