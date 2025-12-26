defmodule PrismaticOsintSources.Adapters.Global.Pipl do
  @moduledoc """
  Pipl OSINT adapter for people search intelligence.

  Pipl provides comprehensive people search including
  identity verification, social profiles, and contact information.

  ## Features

  - **Person Search**: Search by email, phone, username, or name
  - **Identity Resolution**: Match identities across data sources
  - **Social Profiles**: Find all linked social accounts
  - **Contact Information**: Get emails, phones, addresses

  ## API Documentation

  - https://docs.pipl.com/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = Pipl.init(api_key: "your-key")
      {:ok, findings} = Pipl.run("test@example.com", state)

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

  @default_base_url "https://api.pipl.com/search/"
  @default_timeout 30_000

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
           {:ok, query_type, query} <- parse_subject(subject),
           {:ok, data} <- search(query_type, query, state) do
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
  Search by email address.
  """
  @spec search_email(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def search_email(email, state) do
    search(:email, email, state)
  end

  @doc """
  Search by phone number.
  """
  @spec search_phone(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def search_phone(phone, state) do
    search(:phone, phone, state)
  end

  @doc """
  Search by username.
  """
  @spec search_username(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def search_username(username, state) do
    search(:username, username, state)
  end

  @doc """
  Search by name (requires additional params for accurate results).
  """
  @spec search_name(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  def search_name(name, opts, state) do
    params = %{
      first_name: Keyword.get(opts, :first_name, name),
      last_name: Keyword.get(opts, :last_name, ""),
      country: Keyword.get(opts, :country, "US")
    }

    search(:name, params, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec search(atom(), String.t() | map(), state()) :: {:ok, map()} | {:error, term()}
  defp search(:email, email, state) do
    url = "#{state.base_url}?key=#{state.api_key}&email=#{URI.encode(email)}"
    get_request(url, state)
  end

  defp search(:phone, phone, state) do
    clean_phone = String.replace(phone, ~r/[^\d+]/, "")
    url = "#{state.base_url}?key=#{state.api_key}&phone=#{URI.encode(clean_phone)}"
    get_request(url, state)
  end

  defp search(:username, username, state) do
    url = "#{state.base_url}?key=#{state.api_key}&username=#{URI.encode(username)}"
    get_request(url, state)
  end

  defp search(:name, params, state) when is_map(params) do
    query_params =
      params
      |> Enum.filter(fn {_k, v} -> v != "" end)
      |> Enum.map(fn {k, v} -> "#{k}=#{URI.encode(to_string(v))}" end)
      |> Enum.join("&")

    url = "#{state.base_url}?key=#{state.api_key}&#{query_params}"
    get_request(url, state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))

        case Map.get(data, "@http_status_code") do
          200 -> {:ok, data}
          status -> {:error, {:api_error, status}}
        end

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 402, _}, _, _}} ->
        {:error, :payment_required}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Pipl API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Pipl HTTP error: #{inspect(reason)}")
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
      valid_phone?(subject) -> {:ok, :phone, subject}
      valid_username?(subject) -> {:ok, :username, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{email: email}), do: {:ok, :email, email}
  defp parse_subject(%{phone: phone}), do: {:ok, :phone, phone}
  defp parse_subject(%{username: username}), do: {:ok, :username, username}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(query_type, query, data) do
    person = Map.get(data, "person")
    possible_persons = Map.get(data, "possible_persons", [])

    cond do
      person ->
        build_person_findings(query_type, query, person, 1.0)

      length(possible_persons) > 0 ->
        # Take top 3 possible matches
        possible_persons
        |> Enum.take(3)
        |> Enum.with_index()
        |> Enum.flat_map(fn {person, idx} ->
          confidence = 0.9 - idx * 0.15
          build_person_findings(query_type, query, person, confidence)
        end)

      true ->
        []
    end
  end

  @spec build_person_findings(atom(), String.t(), map(), float()) :: [Finding.t()]
  defp build_person_findings(query_type, query, person, confidence) do
    names = Map.get(person, "names", [])
    emails = Map.get(person, "emails", [])
    phones = Map.get(person, "phones", [])
    addresses = Map.get(person, "addresses", [])
    jobs = Map.get(person, "jobs", [])
    educations = Map.get(person, "educations", [])
    usernames = Map.get(person, "usernames", [])
    images = Map.get(person, "images", [])
    urls = Map.get(person, "urls", [])
    gender = Map.get(person, "gender", %{})
    dob = Map.get(person, "dob", %{})

    primary_name = get_primary_name(names)
    primary_job = List.first(jobs)
    primary_address = List.first(addresses)

    main_finding = [
      Finding.new(
        title: "Pipl: #{primary_name}",
        snippet: build_person_snippet(person),
        category: :identity,
        risk_level: :low,
        confidence: confidence,
        source_type: :tech_analysis,
        source_ref: "https://pipl.com/",
        metadata: %{
          provider: "pipl",
          query_type: query_type,
          query: mask_identifier(query),
          full_name: primary_name,
          names: Enum.map(names, &Map.get(&1, "display")),
          email_count: length(emails),
          emails:
            Enum.take(emails, 5)
            |> Enum.map(fn e -> mask_email(Map.get(e, "address", "")) end),
          phone_count: length(phones),
          phones:
            Enum.take(phones, 5)
            |> Enum.map(fn p -> mask_phone(Map.get(p, "display", "")) end),
          address_count: length(addresses),
          addresses:
            Enum.take(addresses, 3)
            |> Enum.map(fn a -> Map.get(a, "display") end),
          job_count: length(jobs),
          current_job: primary_job && Map.get(primary_job, "display"),
          education_count: length(educations),
          username_count: length(usernames),
          usernames:
            Enum.take(usernames, 10)
            |> Enum.map(fn u -> Map.get(u, "content") end),
          image_count: length(images),
          url_count: length(urls),
          urls:
            Enum.take(urls, 10)
            |> Enum.map(fn u -> Map.get(u, "url") end),
          gender: Map.get(gender, "content"),
          age: Map.get(dob, "display"),
          location: primary_address && Map.get(primary_address, "display")
        }
      )
    ]

    social_finding = build_social_finding(primary_name, urls, confidence)
    employment_finding = build_employment_finding(primary_name, jobs, confidence)

    main_finding ++ social_finding ++ employment_finding
  end

  @spec build_social_finding(String.t(), list(), float()) :: [Finding.t()]
  defp build_social_finding(name, urls, confidence) do
    social_urls =
      urls
      |> Enum.filter(fn u ->
        url = Map.get(u, "url", "")

        String.contains?(url, "facebook.com") or
          String.contains?(url, "twitter.com") or
          String.contains?(url, "linkedin.com") or
          String.contains?(url, "instagram.com") or
          String.contains?(url, "github.com")
      end)

    if Enum.empty?(social_urls) do
      []
    else
      [
        Finding.new(
          title: "Pipl: #{name} - #{length(social_urls)} Social Profile(s)",
          snippet: build_social_snippet(social_urls),
          category: :identity,
          risk_level: :low,
          confidence: confidence * 0.95,
          source_type: :tech_analysis,
          source_ref: "https://pipl.com/",
          metadata: %{
            provider: "pipl",
            name: name,
            social_profiles:
              Enum.map(social_urls, fn u ->
                %{url: Map.get(u, "url"), domain: Map.get(u, "@domain")}
              end)
          }
        )
      ]
    end
  end

  @spec build_employment_finding(String.t(), list(), float()) :: [Finding.t()]
  defp build_employment_finding(name, jobs, confidence) do
    if Enum.empty?(jobs) do
      []
    else
      [
        Finding.new(
          title: "Pipl: #{name} - #{length(jobs)} Employment Record(s)",
          snippet: build_employment_snippet(jobs),
          category: :identity,
          risk_level: :low,
          confidence: confidence * 0.90,
          source_type: :tech_analysis,
          source_ref: "https://pipl.com/",
          metadata: %{
            provider: "pipl",
            name: name,
            employment:
              Enum.map(jobs, fn j ->
                %{
                  title: Map.get(j, "title"),
                  organization: Map.get(j, "organization"),
                  display: Map.get(j, "display"),
                  date_range: Map.get(j, "date_range", %{})
                }
              end)
          }
        )
      ]
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @spec get_primary_name(list()) :: String.t()
  defp get_primary_name(names) do
    case List.first(names) do
      nil -> "Unknown"
      name -> Map.get(name, "display", "Unknown")
    end
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_person_snippet(map()) :: String.t()
  defp build_person_snippet(person) do
    names = Map.get(person, "names", [])
    jobs = Map.get(person, "jobs", [])
    addresses = Map.get(person, "addresses", [])

    name = get_primary_name(names)
    job = List.first(jobs)
    location = List.first(addresses)

    job_str = if job, do: Map.get(job, "display", ""), else: ""
    location_str = if location, do: Map.get(location, "display", ""), else: ""

    """
    #{name}
    #{if job_str != "", do: job_str, else: ""}
    #{if location_str != "", do: location_str, else: ""}
    """
    |> String.trim()
  end

  @spec build_social_snippet(list()) :: String.t()
  defp build_social_snippet(urls) do
    urls
    |> Enum.take(5)
    |> Enum.map(fn u -> Map.get(u, "@domain", "Unknown") end)
    |> Enum.uniq()
    |> Enum.join(", ")
  end

  @spec build_employment_snippet(list()) :: String.t()
  defp build_employment_snippet(jobs) do
    jobs
    |> Enum.take(3)
    |> Enum.map(fn j -> Map.get(j, "display", "Unknown") end)
    |> Enum.join(" | ")
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  @spec valid_phone?(String.t()) :: boolean()
  defp valid_phone?(string) do
    String.match?(string, ~r/^\+?[\d\s\-\(\)]{7,}$/)
  end

  @spec valid_username?(String.t()) :: boolean()
  defp valid_username?(string) do
    String.match?(string, ~r/^@?[a-zA-Z0-9_]{3,}$/) and not String.contains?(string, "@")
  end

  @spec mask_identifier(String.t()) :: String.t()
  defp mask_identifier(identifier) do
    cond do
      String.contains?(identifier, "@") ->
        mask_email(identifier)

      String.match?(identifier, ~r/^\+?[\d\s\-\(\)]+$/) ->
        mask_phone(identifier)

      true ->
        identifier
    end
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

  @spec mask_phone(String.t()) :: String.t()
  defp mask_phone(phone) do
    digits = String.replace(phone, ~r/[^\d]/, "")
    len = String.length(digits)

    if len > 4 do
      last4 = String.slice(digits, -4, 4)
      "***-***-#{last4}"
    else
      "****"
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
