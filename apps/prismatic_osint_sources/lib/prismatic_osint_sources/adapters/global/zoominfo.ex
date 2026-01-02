defmodule PrismaticOsintSources.Adapters.Global.ZoomInfo do
  @moduledoc """
  ZoomInfo OSINT adapter for B2B contact and company intelligence.

  ZoomInfo provides comprehensive B2B data including contact
  information, company details, and intent signals.

  ## Features

  - **Contact Search**: Find business professionals
  - **Company Data**: Firmographic information
  - **Intent Data**: Buying signals and interests
  - **Technographics**: Technology stack detection
  - **Org Charts**: Company structure mapping

  ## API Documentation

  - https://developers.zoominfo.com/
  - Rate Limits: Based on subscription tier

  ## Usage

      {:ok, state} = ZoomInfo.init(api_key: "your-key")
      {:ok, findings} = ZoomInfo.run("company name", state)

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

  @default_base_url "https://api.zoominfo.com"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :zoominfo

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("ZOOMINFO_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("zoominfo"),
           {:ok, query_type, query, opts} <- parse_subject(subject),
           {:ok, data} <- search(query_type, query, opts, state) do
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
  Search for contacts.
  """
  @spec search_contacts(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search contacts.

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.search_contacts(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.search_contacts(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.search_contacts(arg_3, arg_3, %{})
    result
  """
  def search_contacts(query, opts \\ [], state) do
    body = %{
      "personName" => query,
      "rpp" => Keyword.get(opts, :rpp, 25),
      "page" => Keyword.get(opts, :page, 1)
    }

    post_request("#{state.base_url}/search/contact", body, state)
  end

  @doc """
  Search for companies.
  """
  @spec search_companies(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search companies.

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.search_companies(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.search_companies(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomInfo.search_companies(arg_3, arg_3, %{})
    result
  """
  def search_companies(query, opts \\ [], state) do
    body = %{
      "companyName" => query,
      "rpp" => Keyword.get(opts, :rpp, 25),
      "page" => Keyword.get(opts, :page, 1)
    }

    post_request("#{state.base_url}/search/company", body, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec search(atom(), String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  defp search(:contact, query, opts, state), do: search_contacts(query, opts, state)
  defp search(:company, query, opts, state), do: search_companies(query, opts, state)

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

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, resp_body}} ->
        Logger.warning("ZoomInfo API error: #{status} - #{resp_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("ZoomInfo HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) ::
          {:ok, atom(), String.t(), keyword()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    # Default to company search
    {:ok, :company, subject, []}
  end

  defp parse_subject(%{contact: name} = map) do
    opts = map |> Map.drop([:contact]) |> Enum.map(fn {k, v} -> {k, v} end)
    {:ok, :contact, name, opts}
  end

  defp parse_subject(%{company: name} = map) do
    opts = map |> Map.drop([:company]) |> Enum.map(fn {k, v} -> {k, v} end)
    {:ok, :company, name, opts}
  end

  defp parse_subject(%{query: query, type: type} = map) do
    opts = map |> Map.drop([:query, :type]) |> Enum.map(fn {k, v} -> {k, v} end)
    {:ok, String.to_existing_atom(type), query, opts}
  end

  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:contact, query, data) do
    results = Map.get(data, "result") || []
    total_results = Map.get(data, "maxResults", length(results))

    contacts =
      results
      |> Enum.take(20)
      |> Enum.map(fn c ->
        %{
          name: "#{Map.get(c, "firstName", "")} #{Map.get(c, "lastName", "")}" |> String.trim(),
          title: Map.get(c, "jobTitle"),
          company: Map.get(c, "companyName"),
          email: Map.get(c, "email"),
          phone: Map.get(c, "phone"),
          linkedin: Map.get(c, "linkedInUrl"),
          location: Map.get(c, "city"),
          country: Map.get(c, "country"),
          department: Map.get(c, "department"),
          management_level: Map.get(c, "managementLevel")
        }
      end)

    [
      Finding.new(
        title: "ZoomInfo: \"#{truncate(query, 30)}\" - #{total_results} contacts",
        snippet: build_contact_snippet(contacts),
        category: :identity,
        risk_level: :low,
        confidence: 0.90,
        source_type: :business_registry,
        source_ref: "https://www.zoominfo.com/",
        metadata: %{
          provider: "zoominfo",
          query: query,
          query_type: :contact,
          total_results: total_results,
          contacts: contacts
        }
      )
    ]
  end

  defp build_findings(:company, query, data) do
    results = Map.get(data, "result") || []
    total_results = Map.get(data, "maxResults", length(results))

    companies =
      results
      |> Enum.take(20)
      |> Enum.map(fn c ->
        %{
          name: Map.get(c, "companyName"),
          domain: Map.get(c, "website"),
          industry: Map.get(c, "industry"),
          employees: Map.get(c, "employeeCount"),
          revenue: Map.get(c, "revenue"),
          location: Map.get(c, "city"),
          country: Map.get(c, "country"),
          founded: Map.get(c, "foundedYear"),
          technologies: Map.get(c, "technologies") || [],
          linkedin: Map.get(c, "linkedInUrl"),
          description: Map.get(c, "description")
        }
      end)

    [
      Finding.new(
        title: "ZoomInfo: \"#{truncate(query, 30)}\" - #{total_results} companies",
        snippet: build_company_snippet(companies),
        category: :business,
        risk_level: :low,
        confidence: 0.90,
        source_type: :business_registry,
        source_ref: "https://www.zoominfo.com/",
        metadata: %{
          provider: "zoominfo",
          query: query,
          query_type: :company,
          total_results: total_results,
          companies: companies
        }
      )
    ]
  end

  @spec build_contact_snippet([map()]) :: String.t()
  defp build_contact_snippet([]) do
    "No contacts found."
  end

  defp build_contact_snippet([first | _] = contacts) do
    """
    Top: #{first.name} - #{first.title || "Unknown"} at #{first.company || "Unknown"}
    Email: #{first.email || "Not available"}
    Total: #{length(contacts)} contacts found
    """
    |> String.trim()
  end

  @spec build_company_snippet([map()]) :: String.t()
  defp build_company_snippet([]) do
    "No companies found."
  end

  defp build_company_snippet([first | _] = companies) do
    size_str = if first.employees, do: "~#{first.employees} employees", else: "Size unknown"

    """
    Top: #{first.name || "Unknown"} - #{first.industry || "Unknown industry"}
    #{size_str} | #{first.location || "Location unknown"}
    Total: #{length(companies)} companies found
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
      %{provider: :zoominfo, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
