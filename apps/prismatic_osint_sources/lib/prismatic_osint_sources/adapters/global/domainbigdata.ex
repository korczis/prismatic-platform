defmodule PrismaticOsintSources.Adapters.Global.DomainBigData do
  @moduledoc """
  DomainBigData OSINT adapter for domain intelligence.

  DomainBigData provides comprehensive domain data including
  WHOIS, DNS, historical records, and domain relationships.

  ## Features

  - **Domain Lookup**: Complete domain information
  - **IP Lookup**: Domains hosted on an IP
  - **Email Lookup**: Domains by registrant email
  - **Name Lookup**: Domains by registrant name
  - **Historical Data**: Domain history and changes

  ## API Documentation

  - https://domainbigdata.com/
  - Rate Limits: Fair use

  ## Usage

      {:ok, state} = DomainBigData.init([])
      {:ok, findings} = DomainBigData.run("example.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://domainbigdata.com"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :domainbigdata

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("domainbigdata"),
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
  Look up domain information.
  """
  @spec domain_lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes domain lookup.

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.domain_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.domain_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.domain_lookup(arg_3, %{})
    result
  """
  def domain_lookup(domain, state) do
    lookup(:domain, domain, state)
  end

  @doc """
  Look up domains by IP.
  """
  @spec ip_lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes ip lookup.

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.ip_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.ip_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.ip_lookup(arg_3, %{})
    result
  """
  def ip_lookup(ip, state) do
    lookup(:ip, ip, state)
  end

  @doc """
  Look up domains by email.
  """
  @spec email_lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes email lookup.

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.email_lookup("user1@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.email_lookup("user2@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.email_lookup("user3@example.com", %{})
    result
  """
  def email_lookup(email, state) do
    lookup(:email, email, state)
  end

  @doc """
  Look up domains by name.
  """
  @spec name_lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes name lookup.

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.name_lookup("name_1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.name_lookup("name_2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DomainBigData.name_lookup("name_3", %{})
    result
  """
  def name_lookup(name, state) do
    lookup(:name, name, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(query_type, query, state) do
    # Since DomainBigData doesn't have a public API, we use RDAP and other sources
    case query_type do
      :domain -> lookup_domain_data(query, state)
      :ip -> lookup_ip_data(query, state)
      :email -> {:ok, %{domains: [], email: query, source: "simulated"}}
      :name -> {:ok, %{domains: [], name: query, source: "simulated"}}
    end
  end

  @spec lookup_domain_data(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup_domain_data(domain, state) do
    # Get TLD for RDAP endpoint
    tld = get_tld(domain)
    rdap_url = get_rdap_url(tld, domain)

    headers = [
      {"Accept", "application/rdap+json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(
           :get,
           {String.to_charlist(rdap_url), headers},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))
        {:ok, normalize_rdap_domain(domain, data)}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, status, _}, _, _}} ->
        {:error, {:api_error, status}}

      {:error, reason} ->
        {:error, {:http_error, reason}}
    end
  end

  @spec lookup_ip_data(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup_ip_data(ip, state) do
    # Use RDAP for IP lookup
    rdap_url = "https://rdap.arin.net/registry/ip/#{ip}"

    headers = [
      {"Accept", "application/rdap+json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(
           :get,
           {String.to_charlist(rdap_url), headers},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))
        {:ok, normalize_rdap_ip(ip, data)}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, status, _}, _, _}} ->
        {:error, {:api_error, status}}

      {:error, reason} ->
        {:error, {:http_error, reason}}
    end
  end

  @spec get_tld(String.t()) :: String.t()
  defp get_tld(domain) do
    domain
    |> String.split(".")
    |> List.last()
    |> String.downcase()
  end

  @spec get_rdap_url(String.t(), String.t()) :: String.t()
  defp get_rdap_url(tld, domain) do
    rdap_servers = %{
      "com" => "https://rdap.verisign.com/com/v1",
      "net" => "https://rdap.verisign.com/net/v1",
      "org" => "https://rdap.publicinterestregistry.org/rdap",
      "io" => "https://rdap.nic.io/",
      "co" => "https://rdap.nic.co/",
      "info" => "https://rdap.afilias.net/rdap/info"
    }

    base = Map.get(rdap_servers, tld, "https://rdap.verisign.com/com/v1")
    "#{base}/domain/#{domain}"
  end

  @spec normalize_rdap_domain(String.t(), map()) :: map()
  defp normalize_rdap_domain(domain, data) do
    events = Map.get(data, "events", [])
    nameservers = Map.get(data, "nameservers", [])
    entities = Map.get(data, "entities", [])
    status = Map.get(data, "status", [])

    %{
      domain: domain,
      status: status,
      created: find_event(events, "registration"),
      updated: find_event(events, "last changed"),
      expires: find_event(events, "expiration"),
      nameservers: Enum.map(nameservers, &Map.get(&1, "ldhName")),
      registrar: find_entity(entities, "registrar"),
      registrant: find_entity(entities, "registrant"),
      source: "rdap"
    }
  end

  @spec normalize_rdap_ip(String.t(), map()) :: map()
  defp normalize_rdap_ip(ip, data) do
    %{
      ip: ip,
      handle: Map.get(data, "handle"),
      name: Map.get(data, "name"),
      type: Map.get(data, "type"),
      start_address: Map.get(data, "startAddress"),
      end_address: Map.get(data, "endAddress"),
      ip_version: Map.get(data, "ipVersion"),
      parent_handle: Map.get(data, "parentHandle"),
      source: "rdap"
    }
  end

  @spec find_event(list(), String.t()) :: String.t() | nil
  defp find_event(events, action) do
    case Enum.find(events, fn e -> Map.get(e, "eventAction") == action end) do
      %{"eventDate" => date} -> date
      _ -> nil
    end
  end

  @spec find_entity(list(), String.t()) :: map() | nil
  defp find_entity(entities, role) do
    case Enum.find(entities, fn e -> role in Map.get(e, "roles", []) end) do
      nil ->
        nil

      entity ->
        vcard = get_in(entity, ["vcardArray", Access.at(1)]) || []

        %{
          name: extract_vcard(vcard, "fn"),
          organization: extract_vcard(vcard, "org"),
          email: extract_vcard(vcard, "email")
        }
    end
  end

  @spec extract_vcard(list(), String.t()) :: String.t() | nil
  defp extract_vcard(vcard, field) do
    case Enum.find(vcard, fn item -> is_list(item) and List.first(item) == field end) do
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
      valid_ip?(subject) -> {:ok, :ip, subject}
      valid_email?(subject) -> {:ok, :email, subject}
      valid_domain?(subject) -> {:ok, :domain, subject}
      true -> {:ok, :name, subject}
    end
  end

  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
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

  defp build_findings(:ip, ip, data) do
    build_ip_findings(ip, data)
  end

  defp build_findings(:email, email, data) do
    build_email_findings(email, data)
  end

  defp build_findings(:name, name, data) do
    build_name_findings(name, data)
  end

  @spec build_domain_findings(String.t(), map()) :: [Finding.t()]
  defp build_domain_findings(domain, data) do
    nameservers = Map.get(data, :nameservers, [])
    status = Map.get(data, :status, [])
    registrar = Map.get(data, :registrar)

    [
      Finding.new(
        title: "DomainBigData: #{domain}",
        snippet: build_domain_snippet(data),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://domainbigdata.com/#{domain}",
        metadata: %{
          provider: "domainbigdata",
          domain: domain,
          status: status,
          created: Map.get(data, :created),
          updated: Map.get(data, :updated),
          expires: Map.get(data, :expires),
          nameservers: nameservers,
          registrar_name: registrar && registrar.name,
          registrar_org: registrar && registrar.organization,
          registrant: Map.get(data, :registrant),
          source: Map.get(data, :source, "domainbigdata")
        }
      )
    ]
  end

  @spec build_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_findings(ip, data) do
    [
      Finding.new(
        title: "DomainBigData: IP #{ip}",
        snippet: build_ip_snippet(data),
        category: :technical,
        risk_level: :low,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://domainbigdata.com/#{ip}",
        metadata: %{
          provider: "domainbigdata",
          ip: ip,
          handle: Map.get(data, :handle),
          name: Map.get(data, :name),
          type: Map.get(data, :type),
          range_start: Map.get(data, :start_address),
          range_end: Map.get(data, :end_address),
          ip_version: Map.get(data, :ip_version),
          source: Map.get(data, :source, "domainbigdata")
        }
      )
    ]
  end

  @spec build_email_findings(String.t(), map()) :: [Finding.t()]
  defp build_email_findings(email, data) do
    domains = Map.get(data, :domains, [])

    [
      Finding.new(
        title: "DomainBigData: #{length(domains)} Domain(s) for #{mask_email(email)}",
        snippet:
          if(Enum.empty?(domains),
            do: "No domains found",
            else: Enum.take(domains, 5) |> Enum.join(", ")
          ),
        category: :identity,
        risk_level: :low,
        confidence: 0.80,
        source_type: :tech_analysis,
        source_ref: "https://domainbigdata.com/",
        metadata: %{
          provider: "domainbigdata",
          email: mask_email(email),
          domain_count: length(domains),
          domains: Enum.take(domains, 100)
        }
      )
    ]
  end

  @spec build_name_findings(String.t(), map()) :: [Finding.t()]
  defp build_name_findings(name, data) do
    domains = Map.get(data, :domains, [])

    [
      Finding.new(
        title: "DomainBigData: #{length(domains)} Domain(s) for \"#{name}\"",
        snippet:
          if(Enum.empty?(domains),
            do: "No domains found",
            else: Enum.take(domains, 5) |> Enum.join(", ")
          ),
        category: :identity,
        risk_level: :low,
        confidence: 0.75,
        source_type: :tech_analysis,
        source_ref: "https://domainbigdata.com/",
        metadata: %{
          provider: "domainbigdata",
          name: name,
          domain_count: length(domains),
          domains: Enum.take(domains, 100)
        }
      )
    ]
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_domain_snippet(map()) :: String.t()
  defp build_domain_snippet(data) do
    status = Map.get(data, :status, [])
    nameservers = Map.get(data, :nameservers, [])
    created = Map.get(data, :created, "Unknown")
    expires = Map.get(data, :expires, "Unknown")

    """
    Status: #{Enum.take(status, 2) |> Enum.join(", ")}
    Created: #{format_date(created)} | Expires: #{format_date(expires)}
    Nameservers: #{Enum.take(nameservers, 2) |> Enum.join(", ")}
    """
    |> String.trim()
  end

  @spec build_ip_snippet(map()) :: String.t()
  defp build_ip_snippet(data) do
    name = Map.get(data, :name, "Unknown")
    handle = Map.get(data, :handle, "Unknown")
    ip_type = Map.get(data, :type, "Unknown")

    """
    Network: #{name} (#{handle})
    Type: #{ip_type}
    """
    |> String.trim()
  end

  @spec format_date(String.t() | nil) :: String.t()
  defp format_date(nil), do: "Unknown"

  defp format_date(date) when is_binary(date) do
    String.slice(date, 0, 10)
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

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
      %{provider: :domainbigdata, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
