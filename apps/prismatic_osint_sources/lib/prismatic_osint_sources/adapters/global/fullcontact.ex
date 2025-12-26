defmodule PrismaticOsintSources.Adapters.Global.FullContact do
  @moduledoc """
  FullContact OSINT adapter for person and company enrichment.

  FullContact provides identity resolution and enrichment
  for emails, phone numbers, social profiles, and companies.

  ## Features

  - **Person Enrichment**: Enrich email/phone with full profile
  - **Company Enrichment**: Get company info from domain
  - **Identity Resolution**: Match identities across platforms
  - **Social Profiles**: Find linked social accounts

  ## API Documentation

  - https://docs.fullcontact.com/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = FullContact.init(api_key: "your-key")
      {:ok, findings} = FullContact.run("test@example.com", state)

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
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("fullcontact"),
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
  Enrich person data from email.
  """
  @spec enrich_person(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def enrich_person(email, state) do
    lookup(:email, email, state)
  end

  @doc """
  Enrich company data from domain.
  """
  @spec enrich_company(String.t(), state()) :: {:ok, map()} | {:error, term()}
  def enrich_company(domain, state) do
    lookup(:domain, domain, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:email, email, state) do
    body = Jason.encode!(%{email: email})
    post_request("#{state.base_url}/person.enrich", body, state)
  end

  defp lookup(:phone, phone, state) do
    body = Jason.encode!(%{phone: phone})
    post_request("#{state.base_url}/person.enrich", body, state)
  end

  defp lookup(:domain, domain, state) do
    body = Jason.encode!(%{domain: domain})
    post_request("#{state.base_url}/company.enrich", body, state)
  end

  @spec post_request(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp post_request(url, body, state) do
    headers = [
      {"Content-Type", "application/json"},
      {"Authorization", "Bearer #{state.api_key}"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(
           :post,
           {String.to_charlist(url), headers, ~c"application/json", body},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, resp_body}} ->
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, 202, _}, _headers, resp_body}} ->
        # Async request - return partial data
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, 404, _}, _, _}} ->
        {:ok, %{"message" => "not_found"}}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("FullContact API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("FullContact HTTP error: #{inspect(reason)}")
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
      valid_domain?(subject) -> {:ok, :domain, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{email: email}), do: {:ok, :email, email}
  defp parse_subject(%{phone: phone}), do: {:ok, :phone, phone}
  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:email, email, data) do
    build_person_findings(email, data)
  end

  defp build_findings(:phone, phone, data) do
    build_person_findings(phone, data)
  end

  defp build_findings(:domain, domain, data) do
    build_company_findings(domain, data)
  end

  @spec build_person_findings(String.t(), map()) :: [Finding.t()]
  defp build_person_findings(identifier, data) do
    if Map.get(data, "message") == "not_found" do
      []
    else
      full_name = Map.get(data, "fullName", "Unknown")
      location = Map.get(data, "location", "Unknown")
      title = Map.get(data, "title", "Unknown")
      organization = Map.get(data, "organization", "Unknown")
      bio = Map.get(data, "bio")
      photos = Map.get(data, "photos", [])
      socials = Map.get(data, "socialProfiles", [])
      emails = Map.get(data, "emails", [])

      main_finding = [
        Finding.new(
          title: "FullContact: #{full_name}",
          snippet: build_person_snippet(data),
          category: :identity,
          risk_level: :low,
          confidence: 0.85,
          source_type: :tech_analysis,
          source_ref: "https://www.fullcontact.com/",
          metadata: %{
            provider: "fullcontact",
            identifier: mask_identifier(identifier),
            full_name: full_name,
            title: title,
            organization: organization,
            location: location,
            bio: bio,
            photo_count: length(photos),
            photos: Enum.take(photos, 3),
            social_profile_count: length(socials),
            social_profiles:
              Enum.map(socials, fn s ->
                %{
                  network: Map.get(s, "type"),
                  url: Map.get(s, "url"),
                  username: Map.get(s, "username")
                }
              end),
            email_count: length(emails)
          }
        )
      ]

      social_finding =
        if length(socials) > 0 do
          [
            Finding.new(
              title: "FullContact: #{length(socials)} Social Profile(s) for #{full_name}",
              snippet: build_social_snippet(socials),
              category: :identity,
              risk_level: :low,
              confidence: 0.80,
              source_type: :tech_analysis,
              source_ref: "https://www.fullcontact.com/",
              metadata: %{
                provider: "fullcontact",
                full_name: full_name,
                social_profiles:
                  Enum.map(socials, fn s ->
                    %{
                      network: Map.get(s, "type"),
                      url: Map.get(s, "url"),
                      username: Map.get(s, "username")
                    }
                  end)
              }
            )
          ]
        else
          []
        end

      main_finding ++ social_finding
    end
  end

  @spec build_company_findings(String.t(), map()) :: [Finding.t()]
  defp build_company_findings(domain, data) do
    if Map.get(data, "message") == "not_found" do
      []
    else
      name = Map.get(data, "name", domain)
      category = Map.get(data, "category", %{})
      details = Map.get(data, "details", %{})
      socials = Map.get(data, "socialProfiles", [])
      traffic = Map.get(data, "traffic", %{})
      founded = Map.get(details, "founded")
      employees = Map.get(details, "employees")

      [
        Finding.new(
          title: "FullContact: #{name}",
          snippet: build_company_snippet(data),
          category: :business,
          risk_level: :low,
          confidence: 0.85,
          source_type: :tech_analysis,
          source_ref: "https://www.fullcontact.com/",
          metadata: %{
            provider: "fullcontact",
            domain: domain,
            name: name,
            category: Map.get(category, "name"),
            industry: Map.get(category, "industry"),
            founded: founded,
            employees: employees,
            logo: Map.get(data, "logo"),
            bio: Map.get(data, "bio"),
            website: Map.get(details, "website"),
            social_profiles:
              Enum.map(socials, fn s ->
                %{network: Map.get(s, "type"), url: Map.get(s, "url")}
              end),
            traffic_rank: Map.get(traffic, "rank")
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
    full_name = Map.get(data, "fullName", "Unknown")
    title = Map.get(data, "title")
    organization = Map.get(data, "organization")
    location = Map.get(data, "location")
    socials = Map.get(data, "socialProfiles", [])

    job =
      if title && organization do
        "#{title} at #{organization}"
      else
        title || organization || "Unknown"
      end

    """
    #{full_name}
    #{job}#{if location, do: " | #{location}", else: ""}
    Social: #{length(socials)} profile(s)
    """
    |> String.trim()
  end

  @spec build_social_snippet(list()) :: String.t()
  defp build_social_snippet(socials) do
    socials
    |> Enum.take(5)
    |> Enum.map(fn s -> "#{Map.get(s, "type")}: #{Map.get(s, "username", "N/A")}" end)
    |> Enum.join(", ")
  end

  @spec build_company_snippet(map()) :: String.t()
  defp build_company_snippet(data) do
    name = Map.get(data, "name", "Unknown")
    category = Map.get(data, "category", %{})
    details = Map.get(data, "details", %{})
    employees = Map.get(details, "employees")
    founded = Map.get(details, "founded")

    industry = Map.get(category, "industry", "Unknown")

    """
    #{name}
    Industry: #{industry}
    #{if employees, do: "Employees: #{employees}", else: ""}#{if founded, do: " | Founded: #{founded}", else: ""}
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

  @spec valid_phone?(String.t()) :: boolean()
  defp valid_phone?(string) do
    String.match?(string, ~r/^\+?[\d\s\-\(\)]{7,}$/)
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec mask_identifier(String.t()) :: String.t()
  defp mask_identifier(identifier) do
    if String.contains?(identifier, "@") do
      case String.split(identifier, "@") do
        [local, domain] when byte_size(local) > 2 ->
          "#{String.first(local)}***#{String.last(local)}@#{domain}"

        _ ->
          "***@***"
      end
    else
      # Phone number - mask middle
      len = String.length(identifier)

      if len > 4 do
        first = String.slice(identifier, 0, 2)
        last = String.slice(identifier, -2, 2)
        "#{first}***#{last}"
      else
        "****"
      end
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
