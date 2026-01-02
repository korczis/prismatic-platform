defmodule PrismaticOsintSources.Adapters.Global.Whoisology do
  @moduledoc """
  Whoisology OSINT adapter for WHOIS intelligence.

  Whoisology provides advanced WHOIS data analysis including
  historical records, reverse WHOIS lookups, and domain relationships.

  ## Features

  - **WHOIS History**: Historical WHOIS records
  - **Reverse WHOIS**: Find domains by registrant
  - **Domain Relationships**: Connected domains analysis
  - **Registrant Intelligence**: Deep registrant profiling

  ## API Documentation

  - https://whoisology.com/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = Whoisology.init(api_key: "your-key")
      {:ok, findings} = Whoisology.run("example.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t() | nil,
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://whoisology.com/api"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :whoisology

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("WHOISOLOGY_API_KEY")

    {:ok,
     %{
       api_key: api_key,
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("whoisology"),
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
  Get WHOIS data for a domain.
  """
  @spec whois_lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes whois lookup.

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.whois_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.whois_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.whois_lookup(arg_3, %{})
    result
  """
  def whois_lookup(domain, state) do
    lookup(:domain, domain, state)
  end

  @doc """
  Reverse WHOIS lookup by email.
  """
  @spec reverse_whois_email(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes reverse whois email.

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.reverse_whois_email("user1@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.reverse_whois_email("user2@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.reverse_whois_email("user3@example.com", %{})
    result
  """
  def reverse_whois_email(email, state) do
    lookup(:email, email, state)
  end

  @doc """
  Reverse WHOIS lookup by name.
  """
  @spec reverse_whois_name(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes reverse whois name.

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.reverse_whois_name("name_1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.reverse_whois_name("name_2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.reverse_whois_name("name_3", %{})
    result
  """
  def reverse_whois_name(name, state) do
    lookup(:name, name, state)
  end

  @doc """
  Get WHOIS history for a domain.
  """
  @spec whois_history(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes whois history.

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.whois_history(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.whois_history(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Whoisology.whois_history(arg_3, %{})
    result
  """
  def whois_history(domain, state) do
    lookup(:history, domain, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:domain, domain, state) do
    # Use public WHOIS data when no API key
    if state.api_key do
      api_request("/whois/#{URI.encode(domain)}", state)
    else
      fetch_public_whois(domain, state)
    end
  end

  defp lookup(:email, email, state) do
    api_request("/reverse/email/#{URI.encode(email)}", state)
  end

  defp lookup(:name, name, state) do
    api_request("/reverse/name/#{URI.encode(name)}", state)
  end

  defp lookup(:history, domain, state) do
    api_request("/history/#{URI.encode(domain)}", state)
  end

  @spec api_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp api_request(endpoint, state) do
    url =
      if state.api_key do
        "#{state.base_url}#{endpoint}?apiKey=#{state.api_key}"
      else
        "#{state.base_url}#{endpoint}"
      end

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Whoisology API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Whoisology HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec fetch_public_whois(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp fetch_public_whois(domain, state) do
    # Use RDAP as public WHOIS alternative
    url = "https://rdap.verisign.com/com/v1/domain/#{URI.encode(domain)}"

    headers = [
      {"Accept", "application/rdap+json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))
        {:ok, normalize_rdap_response(data)}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, status, _}, _, _}} ->
        {:error, {:api_error, status}}

      {:error, reason} ->
        {:error, {:http_error, reason}}
    end
  end

  @spec normalize_rdap_response(map()) :: map()
  defp normalize_rdap_response(data) do
    %{
      domain_name: Map.get(data, "ldhName"),
      status: Map.get(data, "status", []),
      events: extract_events(Map.get(data, "events", [])),
      nameservers: extract_nameservers(Map.get(data, "nameservers", [])),
      entities: extract_entities(Map.get(data, "entities", [])),
      source: "rdap"
    }
  end

  @spec extract_events(list()) :: map()
  defp extract_events(events) do
    events
    |> Enum.reduce(%{}, fn event, acc ->
      action = Map.get(event, "eventAction")
      date = Map.get(event, "eventDate")

      if action && date do
        Map.put(acc, action, date)
      else
        acc
      end
    end)
  end

  @spec extract_nameservers(list()) :: list()
  defp extract_nameservers(nameservers) do
    Enum.map(nameservers, fn ns ->
      Map.get(ns, "ldhName", "Unknown")
    end)
  end

  @spec extract_entities(list()) :: list()
  defp extract_entities(entities) do
    Enum.map(entities, fn entity ->
      roles = Map.get(entity, "roles", [])
      vcard = get_in(entity, ["vcardArray", Access.at(1)]) || []

      %{
        roles: roles,
        name: extract_vcard_value(vcard, "fn"),
        organization: extract_vcard_value(vcard, "org"),
        email: extract_vcard_value(vcard, "email")
      }
    end)
  end

  @spec extract_vcard_value(list(), String.t()) :: String.t() | nil
  defp extract_vcard_value(vcard, field) do
    case Enum.find(vcard, fn item ->
           is_list(item) and List.first(item) == field
         end) do
      [_, _, _, value] when is_binary(value) -> value
      [_, _, _, value] when is_list(value) -> List.first(value)
      _ -> nil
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
      true -> {:ok, :name, subject}
    end
  end

  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(%{email: email}), do: {:ok, :email, email}
  defp parse_subject(%{name: name}), do: {:ok, :name, name}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:domain, domain, data) do
    build_domain_findings(domain, data)
  end

  defp build_findings(:email, email, data) do
    build_email_findings(email, data)
  end

  defp build_findings(:name, name, data) do
    build_name_findings(name, data)
  end

  defp build_findings(:history, domain, data) do
    build_history_findings(domain, data)
  end

  @spec build_domain_findings(String.t(), map()) :: [Finding.t()]
  defp build_domain_findings(domain, data) do
    events = Map.get(data, :events, %{})
    nameservers = Map.get(data, :nameservers, [])
    entities = Map.get(data, :entities, [])
    status = Map.get(data, :status, [])

    registrant = Enum.find(entities, fn e -> "registrant" in (e.roles || []) end)

    [
      Finding.new(
        title: "Whoisology: WHOIS Data for #{domain}",
        snippet: build_domain_snippet(data),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://whoisology.com/#{domain}",
        metadata: %{
          provider: "whoisology",
          domain: domain,
          domain_status: status,
          registration_date: Map.get(events, "registration"),
          expiration_date: Map.get(events, "expiration"),
          last_changed: Map.get(events, "last changed"),
          nameservers: nameservers,
          registrant_name: registrant && registrant.name,
          registrant_org: registrant && registrant.organization,
          registrant_email: registrant && registrant.email,
          entities: entities,
          source: Map.get(data, :source, "whoisology")
        }
      )
    ]
  end

  @spec build_email_findings(String.t(), map()) :: [Finding.t()]
  defp build_email_findings(email, data) do
    domains = Map.get(data, "domains", [])

    [
      Finding.new(
        title: "Whoisology: #{length(domains)} Domain(s) for #{mask_email(email)}",
        snippet: build_email_snippet(domains),
        category: :identity,
        risk_level: if(length(domains) > 10, do: :medium, else: :low),
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://whoisology.com/",
        metadata: %{
          provider: "whoisology",
          email: mask_email(email),
          domain_count: length(domains),
          domains: Enum.take(domains, 100)
        }
      )
    ]
  end

  @spec build_name_findings(String.t(), map()) :: [Finding.t()]
  defp build_name_findings(name, data) do
    domains = Map.get(data, "domains", [])

    [
      Finding.new(
        title: "Whoisology: #{length(domains)} Domain(s) for \"#{name}\"",
        snippet: build_email_snippet(domains),
        category: :identity,
        risk_level: :low,
        confidence: 0.80,
        source_type: :tech_analysis,
        source_ref: "https://whoisology.com/",
        metadata: %{
          provider: "whoisology",
          registrant_name: name,
          domain_count: length(domains),
          domains: Enum.take(domains, 100)
        }
      )
    ]
  end

  @spec build_history_findings(String.t(), map()) :: [Finding.t()]
  defp build_history_findings(domain, data) do
    records = Map.get(data, "records", [])

    [
      Finding.new(
        title: "Whoisology: #{length(records)} Historical Record(s) for #{domain}",
        snippet: "#{length(records)} WHOIS history records found",
        category: :technical,
        risk_level: :low,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://whoisology.com/#{domain}",
        metadata: %{
          provider: "whoisology",
          domain: domain,
          record_count: length(records),
          records: Enum.take(records, 50)
        }
      )
    ]
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_domain_snippet(map()) :: String.t()
  defp build_domain_snippet(data) do
    events = Map.get(data, :events, %{})
    nameservers = Map.get(data, :nameservers, [])
    status = Map.get(data, :status, [])

    reg_date = Map.get(events, "registration", "Unknown")
    exp_date = Map.get(events, "expiration", "Unknown")

    """
    Status: #{Enum.join(status, ", ")}
    Registered: #{reg_date} | Expires: #{exp_date}
    Nameservers: #{Enum.take(nameservers, 2) |> Enum.join(", ")}
    """
    |> String.trim()
  end

  @spec build_email_snippet(list()) :: String.t()
  defp build_email_snippet(domains) do
    sample = Enum.take(domains, 5) |> Enum.join(", ")
    remaining = length(domains) - 5

    if remaining > 0 do
      "#{sample} ... and #{remaining} more"
    else
      sample
    end
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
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
      %{provider: :whoisology, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
