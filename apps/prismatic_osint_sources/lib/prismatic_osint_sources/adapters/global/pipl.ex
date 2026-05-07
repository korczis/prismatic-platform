defmodule PrismaticOsintSources.Adapters.Global.Pipl do
  @moduledoc """
  Pipl OSINT adapter for person search and identity resolution.

  Pipl provides comprehensive person search aggregating data
  from social networks, public records, and web sources.

  ## Features

  - **Person Search**: Find people by name, email, phone
  - **Identity Resolution**: Match and merge records
  - **Social Profiles**: Aggregated social media data
  - **Contact Info**: Email, phone, address data
  - **Relationships**: Connection discovery

  ## API Documentation

  - https://docs.pipl.com/reference
  - Rate Limits: Based on subscription tier

  ## Usage

      {:ok, state} = Pipl.init(api_key: "your-key")
      {:ok, findings} = Pipl.run(%{email: "person@example.com"}, state)

  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-pipl",
    name: "Pipl",
    description: "People search engine for identity resolution and verification",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Search Query",
        placeholder: "john.doe@example.com",
        required: true
      }
    ],
    requires_auth: true,
    auth_env_var: "PIPL_API_KEY",
    tags: ["global", "people", "identity", "search", "pipl"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.pipl.com/search"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :pipl

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("PIPL_API_KEY")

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
      with :ok <- RateLimiter.check_rate_limit("pipl"),
           {:ok, params} <- parse_subject(subject),
           {:ok, data} <- search_person(params, state) do
        findings = build_findings(params, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Search for a person.
  """
  @spec search_person(map(), state()) :: {:ok, map()} | {:error, term()}
  def search_person(params, state) do
    query_params =
      params
      |> Map.put(:key, state.api_key)
      |> Enum.filter(fn {_, v} -> v != nil end)
      |> Enum.map(fn {k, v} -> {Atom.to_string(k), to_string(v)} end)

    query_string = URI.encode_query(query_params)
    url = "#{state.base_url}?#{query_string}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    with_circuit_breaker(
      fn ->
        headers = [
          {~c"Accept", ~c"application/json"},
          {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
        ]

        case :httpc.request(
               :get,
               {String.to_charlist(url), headers},
               [timeout: state.timeout],
               []
             ) do
          {:ok, {{_, 200, _}, _headers, body}} ->
            {:ok, Jason.decode!(List.to_string(body))}

          {:ok, {{_, 401, _}, _, _}} ->
            {:error, :unauthorized}

          {:ok, {{_, 429, _}, _, _}} ->
            {:error, :rate_limited}

          {:ok, {{_, status, _}, _, body}} ->
            Logger.warning("Pipl API error: #{status} - #{body}")
            {:error, {:api_error, status}}

          {:error, reason} ->
            Logger.error("Pipl HTTP error: #{inspect(reason)}")
            {:error, {:http_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, map()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      String.contains?(subject, "@") -> {:ok, %{email: subject}}
      String.match?(subject, ~r/^\+?[\d\-\s\(\)]+$/) -> {:ok, %{phone: subject}}
      true -> {:ok, %{raw_name: subject}}
    end
  end

  defp parse_subject(%{} = map) when map_size(map) > 0 do
    # Convert map keys to atoms if needed
    params =
      map
      |> Enum.map(fn
        {k, v} when is_atom(k) -> {k, v}
        {k, v} when is_binary(k) -> {String.to_existing_atom(k), v}
      end)
      |> Map.new()

    {:ok, params}
  end

  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(map(), map()) :: [Finding.t()]
  defp build_findings(params, data) do
    person = Map.get(data, "person") || %{}
    possible_persons = Map.get(data, "possible_persons") || []
    match_requirements = Map.get(data, "@match_requirements") || ""

    # Extract primary person or first possible person
    main_person =
      if map_size(person) > 0 do
        person
      else
        List.first(possible_persons) || %{}
      end

    person_info = extract_person_info(main_person)
    query_str = format_query(params)

    [
      Finding.new(
        title: "Pipl: #{query_str} - #{person_info.name || "Unknown"}",
        snippet: build_snippet(person_info, length(possible_persons)),
        category: :identity,
        risk_level: :low,
        confidence: calculate_confidence(data),
        source_type: :data_aggregator,
        source_ref: "https://pipl.com/",
        metadata: %{
          provider: "pipl",
          query: params,
          person: person_info,
          match_requirements: match_requirements,
          possible_persons_count: length(possible_persons),
          possible_persons:
            possible_persons
            |> Enum.take(5)
            |> Enum.map(&extract_person_info/1),
          raw_data: data
        }
      )
    ]
  end

  @spec extract_person_info(map()) :: map()
  defp extract_person_info(person) do
    names = Map.get(person, "names") || []
    emails = Map.get(person, "emails") || []
    phones = Map.get(person, "phones") || []
    addresses = Map.get(person, "addresses") || []
    jobs = Map.get(person, "jobs") || []
    educations = Map.get(person, "educations") || []
    images = Map.get(person, "images") || []
    urls = Map.get(person, "urls") || []

    primary_name = List.first(names) || %{}

    %{
      name: Map.get(primary_name, "display"),
      first: Map.get(primary_name, "first"),
      last: Map.get(primary_name, "last"),
      emails: Enum.map(emails, & &1["address"]),
      phones: Enum.map(phones, & &1["display"]),
      locations:
        Enum.map(addresses, fn a ->
          [a["city"], a["state"], a["country"]]
          |> Enum.filter(& &1)
          |> Enum.join(", ")
        end),
      jobs:
        Enum.map(jobs, fn j ->
          %{
            title: Map.get(j, "title"),
            organization: Map.get(j, "organization"),
            date_range: Map.get(j, "date_range", %{}) |> Map.get("start")
          }
        end),
      educations:
        Enum.map(educations, fn e ->
          %{
            school: Map.get(e, "school"),
            degree: Map.get(e, "degree")
          }
        end),
      images: Enum.map(images, & &1["url"]),
      social_urls: Enum.map(urls, & &1["url"]),
      gender: Map.get(person, "gender", %{}) |> Map.get("content"),
      dob: Map.get(person, "dob", %{}) |> Map.get("display")
    }
  end

  @spec format_query(map()) :: String.t()
  defp format_query(params) do
    cond do
      Map.has_key?(params, :email) -> params.email
      Map.has_key?(params, :phone) -> params.phone
      Map.has_key?(params, :raw_name) -> params.raw_name
      Map.has_key?(params, :first_name) -> "#{params[:first_name]} #{params[:last_name]}"
      true -> inspect(params)
    end
    |> truncate(40)
  end

  @spec calculate_confidence(map()) :: float()
  defp calculate_confidence(data) do
    person = Map.get(data, "person") || %{}
    possible_persons = Map.get(data, "possible_persons") || []

    cond do
      person != %{} -> 0.95
      match?([_ | _], possible_persons) -> 0.70
      true -> 0.30
    end
  end

  @spec build_snippet(map(), integer()) :: String.t()
  defp build_snippet(person, possible_count) do
    job =
      case person.jobs do
        [first | _] -> "#{first.title || "Unknown role"} at #{first.organization || "Unknown"}"
        [] -> "No employment data"
      end

    location =
      case person.locations do
        [first | _] -> first
        [] -> "Location unknown"
      end

    possible_str =
      if possible_count > 1, do: "(+#{possible_count - 1} possible matches)", else: ""

    """
    #{person.name || "Unknown"} #{possible_str}
    #{job}
    Location: #{location}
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
      %{provider: :pipl, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
