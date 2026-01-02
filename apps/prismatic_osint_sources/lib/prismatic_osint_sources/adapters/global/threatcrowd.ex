defmodule PrismaticOsintSources.Adapters.Global.ThreatCrowd do
  @moduledoc """
  ThreatCrowd OSINT adapter for threat intelligence.

  ThreatCrowd is a search engine for threats that lets you search by
  domain, IP, email, or file hash to find related indicators.

  ## Features

  - **Domain Search**: Find related IPs, emails, subdomains
  - **IP Search**: Find related domains, resolutions
  - **Email Search**: Find related domains
  - **Hash Search**: Find related malware information

  ## API Documentation

  - https://www.threatcrowd.org/api.php
  - Rate Limits: 1 request per 10 seconds

  ## Usage

      {:ok, state} = ThreatCrowd.init([])
      {:ok, findings} = ThreatCrowd.run("example.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://www.threatcrowd.org/searchApi/v2"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :threatcrowd

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.init([])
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

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("threatcrowd"),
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
  Search for domain information.
  """
  @spec search_domain(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search domain.

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_domain(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_domain(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_domain(arg_3, %{})
    result
  """
  def search_domain(domain, state) do
    search(:domain, domain, state)
  end

  @doc """
  Search for IP information.
  """
  @spec search_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search ip.

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_ip(arg_3, %{})
    result
  """
  def search_ip(ip, state) do
    search(:ip, ip, state)
  end

  @doc """
  Search for email information.
  """
  @spec search_email(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search email.

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_email("user1@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_email("user2@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_email("user3@example.com", %{})
    result
  """
  def search_email(email, state) do
    search(:email, email, state)
  end

  @doc """
  Search for hash information.
  """
  @spec search_hash(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search hash.

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_hash(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_hash(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatCrowd.search_hash(arg_3, %{})
    result
  """
  def search_hash(hash, state) do
    search(:antivirus, hash, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec search(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp search(query_type, query, state) do
    url = "#{state.base_url}/#{query_type}/report/?#{query_type}=#{URI.encode(query)}"

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))

        case Map.get(data, "response_code") do
          "1" -> {:ok, data}
          "0" -> {:ok, %{"response_code" => "0"}}
          _ -> {:error, {:api_error, Map.get(data, "response_code")}}
        end

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("ThreatCrowd API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("ThreatCrowd HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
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
      valid_hash?(subject) -> {:ok, :antivirus, subject}
      valid_domain?(subject) -> {:ok, :domain, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{email: email}), do: {:ok, :email, email}
  defp parse_subject(%{hash: hash}), do: {:ok, :antivirus, hash}
  defp parse_subject(%{md5: hash}), do: {:ok, :antivirus, hash}
  defp parse_subject(%{sha1: hash}), do: {:ok, :antivirus, hash}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(_query_type, _query, %{"response_code" => "0"}) do
    []
  end

  defp build_findings(:domain, domain, data) do
    build_domain_findings(domain, data)
  end

  defp build_findings(:ip, ip, data) do
    build_ip_findings(ip, data)
  end

  defp build_findings(:email, email, data) do
    build_email_findings(email, data)
  end

  defp build_findings(:antivirus, hash, data) do
    build_hash_findings(hash, data)
  end

  @spec build_domain_findings(String.t(), map()) :: [Finding.t()]
  defp build_domain_findings(domain, data) do
    resolutions = Map.get(data, "resolutions", [])
    subdomains = Map.get(data, "subdomains", [])
    emails = Map.get(data, "emails", [])
    hashes = Map.get(data, "hashes", [])
    votes = Map.get(data, "votes", 0)

    risk_level = calculate_risk_level(votes, hashes)

    main_finding = [
      Finding.new(
        title: "ThreatCrowd: Domain #{domain}",
        snippet: build_domain_snippet(data),
        category: :technical,
        risk_level: risk_level,
        confidence: calculate_confidence(votes),
        source_type: :tech_analysis,
        source_ref: Map.get(data, "permalink", "https://www.threatcrowd.org"),
        metadata: %{
          provider: "threatcrowd",
          domain: domain,
          votes: votes,
          resolution_count: length(resolutions),
          subdomain_count: length(subdomains),
          email_count: length(emails),
          hash_count: length(hashes),
          resolutions: Enum.take(resolutions, 10),
          subdomains: Enum.take(subdomains, 10),
          emails: Enum.take(emails, 5),
          hashes: Enum.take(hashes, 5),
          references: Map.get(data, "references", [])
        }
      )
    ]

    # Add subdomain finding if significant
    subdomain_finding =
      case subdomains do
        [_ | _] ->
          [
            Finding.new(
              title: "ThreatCrowd: #{length(subdomains)} Subdomain(s) for #{domain}",
              snippet: Enum.take(subdomains, 10) |> Enum.join(", "),
              category: :technical,
              risk_level: :low,
              confidence: 0.90,
              source_type: :tech_analysis,
              source_ref: Map.get(data, "permalink"),
              metadata: %{
                provider: "threatcrowd",
                domain: domain,
                subdomains: subdomains
              }
            )
          ]

        [] ->
          []
      end

    main_finding ++ subdomain_finding
  end

  @spec build_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_findings(ip, data) do
    resolutions = Map.get(data, "resolutions", [])
    hashes = Map.get(data, "hashes", [])
    votes = Map.get(data, "votes", 0)

    risk_level = calculate_risk_level(votes, hashes)

    [
      Finding.new(
        title: "ThreatCrowd: IP #{ip}",
        snippet: build_ip_snippet(data),
        category: :technical,
        risk_level: risk_level,
        confidence: calculate_confidence(votes),
        source_type: :tech_analysis,
        source_ref: Map.get(data, "permalink", "https://www.threatcrowd.org"),
        metadata: %{
          provider: "threatcrowd",
          ip: ip,
          votes: votes,
          resolution_count: length(resolutions),
          hash_count: length(hashes),
          resolutions:
            Enum.take(resolutions, 10)
            |> Enum.map(fn r ->
              %{
                domain: Map.get(r, "domain"),
                last_resolved: Map.get(r, "last_resolved")
              }
            end),
          hashes: Enum.take(hashes, 5),
          references: Map.get(data, "references", [])
        }
      )
    ]
  end

  @spec build_email_findings(String.t(), map()) :: [Finding.t()]
  defp build_email_findings(email, data) do
    domains = Map.get(data, "domains", [])

    [
      Finding.new(
        title: "ThreatCrowd: Email #{mask_email(email)}",
        snippet: "Associated with #{length(domains)} domain(s)",
        category: :identity,
        risk_level: if(length(domains) > 10, do: :medium, else: :low),
        confidence: 0.80,
        source_type: :tech_analysis,
        source_ref: Map.get(data, "permalink", "https://www.threatcrowd.org"),
        metadata: %{
          provider: "threatcrowd",
          email: mask_email(email),
          domain_count: length(domains),
          domains: Enum.take(domains, 20),
          references: Map.get(data, "references", [])
        }
      )
    ]
  end

  @spec build_hash_findings(String.t(), map()) :: [Finding.t()]
  defp build_hash_findings(hash, data) do
    scans = Map.get(data, "scans", [])
    ips = Map.get(data, "ips", [])
    domains = Map.get(data, "domains", [])
    md5 = Map.get(data, "md5")
    sha1 = Map.get(data, "sha1")

    detection_count = length(scans)

    risk_level =
      cond do
        detection_count > 10 -> :critical
        detection_count > 5 -> :high
        detection_count > 0 -> :medium
        true -> :low
      end

    [
      Finding.new(
        title: "ThreatCrowd: Malware Hash - #{detection_count} Detection(s)",
        snippet: build_hash_snippet(data),
        category: :technical,
        risk_level: risk_level,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: Map.get(data, "permalink", "https://www.threatcrowd.org"),
        metadata: %{
          provider: "threatcrowd",
          hash: hash,
          md5: md5,
          sha1: sha1,
          detection_count: detection_count,
          scans: Enum.take(scans, 10),
          ips: Enum.take(ips, 10),
          domains: Enum.take(domains, 10),
          references: Map.get(data, "references", [])
        }
      )
    ]
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_domain_snippet(map()) :: String.t()
  defp build_domain_snippet(data) do
    resolutions = Map.get(data, "resolutions", [])
    subdomains = Map.get(data, "subdomains", [])
    hashes = Map.get(data, "hashes", [])
    votes = Map.get(data, "votes", 0)

    vote_status =
      cond do
        votes < 0 -> "MALICIOUS (#{votes} votes)"
        votes > 0 -> "BENIGN (#{votes} votes)"
        true -> "UNKNOWN"
      end

    """
    Status: #{vote_status}
    Resolutions: #{length(resolutions)} | Subdomains: #{length(subdomains)}
    Related Malware: #{length(hashes)} hash(es)
    """
    |> String.trim()
  end

  @spec build_ip_snippet(map()) :: String.t()
  defp build_ip_snippet(data) do
    resolutions = Map.get(data, "resolutions", [])
    hashes = Map.get(data, "hashes", [])
    votes = Map.get(data, "votes", 0)

    vote_status =
      cond do
        votes < 0 -> "MALICIOUS (#{votes} votes)"
        votes > 0 -> "BENIGN (#{votes} votes)"
        true -> "UNKNOWN"
      end

    """
    Status: #{vote_status}
    Resolved Domains: #{length(resolutions)}
    Related Malware: #{length(hashes)} hash(es)
    """
    |> String.trim()
  end

  @spec build_hash_snippet(map()) :: String.t()
  defp build_hash_snippet(data) do
    scans = Map.get(data, "scans", [])
    ips = Map.get(data, "ips", [])
    domains = Map.get(data, "domains", [])

    detections =
      scans
      |> Enum.take(3)
      |> Enum.join(", ")

    """
    Detections: #{length(scans)} (#{detections})
    Related IPs: #{length(ips)} | Domains: #{length(domains)}
    """
    |> String.trim()
  end

  # ============================================================================
  # Risk Calculation
  # ============================================================================

  @spec calculate_risk_level(integer(), list()) :: atom()
  defp calculate_risk_level(votes, hashes) do
    cond do
      votes < -5 or length(hashes) > 5 -> :critical
      votes < 0 or match?([_ | _], hashes) -> :high
      votes == 0 -> :medium
      true -> :low
    end
  end

  @spec calculate_confidence(integer()) :: float()
  defp calculate_confidence(votes) do
    cond do
      abs(votes) > 10 -> 0.95
      abs(votes) > 5 -> 0.85
      abs(votes) > 0 -> 0.75
      true -> 0.60
    end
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

  @spec valid_hash?(String.t()) :: boolean()
  defp valid_hash?(string) do
    String.match?(string, ~r/^[a-fA-F0-9]{32}$/) or
      String.match?(string, ~r/^[a-fA-F0-9]{40}$/) or
      String.match?(string, ~r/^[a-fA-F0-9]{64}$/)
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
      %{provider: :threatcrowd, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
