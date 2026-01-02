defmodule PrismaticOsintSources.Adapters.Global.URLhaus do
  @moduledoc """
  URLhaus OSINT adapter for malware URL tracking.

  URLhaus is a project from abuse.ch with the goal of sharing malicious URLs
  that are being used for malware distribution.

  ## Features

  - **URL Lookup**: Check if a URL is hosting malware
  - **Host Lookup**: Check hosts associated with malware
  - **Payload Lookup**: Check malware payloads by hash
  - **Tag Search**: Search by malware tags

  ## API Documentation

  - https://urlhaus-api.abuse.ch/
  - Rate Limits: No authentication required, reasonable use expected

  ## Usage

      {:ok, state} = URLhaus.init([])
      {:ok, findings} = URLhaus.run("http://malware-site.com/payload.exe", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://urlhaus-api.abuse.ch/v1"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :urlhaus

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.init([])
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

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("urlhaus"),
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
  Look up a URL in URLhaus.
  """
  @spec lookup_url(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup url.

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.lookup_url("https://example.com/1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.lookup_url("https://example.com/2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.lookup_url("https://example.com/3", %{})
    result
  """
  def lookup_url(url, state) do
    lookup(:url, url, state)
  end

  @doc """
  Look up a host in URLhaus.
  """
  @spec lookup_host(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup host.

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.lookup_host(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.lookup_host(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.lookup_host(arg_3, %{})
    result
  """
  def lookup_host(host, state) do
    lookup(:host, host, state)
  end

  @doc """
  Look up a payload by hash.
  """
  @spec lookup_payload(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup payload.

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.lookup_payload(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.lookup_payload(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.lookup_payload(arg_3, %{})
    result
  """
  def lookup_payload(hash, state) do
    hash_type = detect_hash_type(hash)
    lookup(:payload, %{hash_type => hash}, state)
  end

  @doc """
  Search by tag.
  """
  @spec search_tag(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search tag.

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.search_tag(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.search_tag(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.search_tag(arg_3, %{})
    result
  """
  def search_tag(tag, state) do
    lookup(:tag, tag, state)
  end

  @doc """
  Search by signature (malware family).
  """
  @spec search_signature(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search signature.

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.search_signature(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.search_signature(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.URLhaus.search_signature(arg_3, %{})
    result
  """
  def search_signature(signature, state) do
    lookup(:signature, signature, state)
  end

  # ============================================================================
  # Internal Lookup Functions
  # ============================================================================

  @spec lookup(atom(), String.t() | map(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:url, url, state) do
    post_lookup("#{state.base_url}/url/", %{url: url}, state)
  end

  defp lookup(:host, host, state) do
    post_lookup("#{state.base_url}/host/", %{host: host}, state)
  end

  defp lookup(:payload, hash_map, state) do
    post_lookup("#{state.base_url}/payload/", hash_map, state)
  end

  defp lookup(:tag, tag, state) do
    post_lookup("#{state.base_url}/tag/#{URI.encode(tag)}/", %{}, state)
  end

  defp lookup(:signature, signature, state) do
    post_lookup("#{state.base_url}/signature/#{URI.encode(signature)}/", %{}, state)
  end

  @spec post_lookup(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp post_lookup(url, params, state) do
    body = URI.encode_query(params)

    headers = [
      {"Content-Type", "application/x-www-form-urlencoded"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(
           :post,
           {String.to_charlist(url), headers, ~c"application/x-www-form-urlencoded",
            String.to_charlist(body)},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, response_body}} ->
        data = Jason.decode!(List.to_string(response_body))
        query_status = Map.get(data, "query_status")

        case query_status do
          "ok" -> {:ok, data}
          "no_results" -> {:ok, %{"query_status" => "no_results"}}
          _ -> {:error, {:api_error, query_status}}
        end

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("URLhaus API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("URLhaus HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t() | map()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_url?(subject) -> {:ok, :url, subject}
      valid_hash?(subject) -> {:ok, :payload, %{detect_hash_type(subject) => subject}}
      valid_ip?(subject) -> {:ok, :host, subject}
      valid_domain?(subject) -> {:ok, :host, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{url: url}), do: {:ok, :url, url}
  defp parse_subject(%{host: host}), do: {:ok, :host, host}
  defp parse_subject(%{domain: domain}), do: {:ok, :host, domain}
  defp parse_subject(%{ip: ip}), do: {:ok, :host, ip}
  defp parse_subject(%{hash: hash}), do: {:ok, :payload, %{detect_hash_type(hash) => hash}}
  defp parse_subject(%{md5: hash}), do: {:ok, :payload, %{md5_hash: hash}}
  defp parse_subject(%{sha256: hash}), do: {:ok, :payload, %{sha256_hash: hash}}
  defp parse_subject(%{tag: tag}), do: {:ok, :tag, tag}
  defp parse_subject(%{signature: sig}), do: {:ok, :signature, sig}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t() | map(), map()) :: [Finding.t()]
  defp build_findings(_query_type, _query, %{"query_status" => "no_results"}) do
    []
  end

  defp build_findings(:url, url, data) do
    build_url_findings(url, data)
  end

  defp build_findings(:host, host, data) do
    build_host_findings(host, data)
  end

  defp build_findings(:payload, hash_map, data) do
    hash = Map.values(hash_map) |> List.first()
    build_payload_findings(hash, data)
  end

  defp build_findings(:tag, tag, data) do
    build_tag_findings(tag, data)
  end

  defp build_findings(:signature, signature, data) do
    build_signature_findings(signature, data)
  end

  @spec build_url_findings(String.t(), map()) :: [Finding.t()]
  defp build_url_findings(url, data) do
    url_status = Map.get(data, "url_status", "unknown")
    threat = Map.get(data, "threat", "malware_download")
    tags = Map.get(data, "tags", [])
    payloads = Map.get(data, "payloads", [])

    risk_level =
      case url_status do
        "online" -> :critical
        "offline" -> :high
        _ -> :medium
      end

    main_finding = [
      Finding.new(
        title: "URLhaus: Malware URL Detected - #{url_status}",
        snippet: build_url_snippet(data),
        category: :technical,
        risk_level: risk_level,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: Map.get(data, "urlhaus_reference", "https://urlhaus.abuse.ch"),
        metadata: %{
          provider: "urlhaus",
          url: url,
          url_id: Map.get(data, "id"),
          url_status: url_status,
          threat: threat,
          host: Map.get(data, "host"),
          date_added: Map.get(data, "date_added"),
          last_online: Map.get(data, "last_online"),
          tags: tags,
          reporter: Map.get(data, "reporter"),
          larted: Map.get(data, "larted"),
          takedown_time_seconds: Map.get(data, "takedown_time_seconds"),
          blacklists: Map.get(data, "blacklists", %{})
        }
      )
    ]

    payload_findings =
      payloads
      |> Enum.take(3)
      |> Enum.map(fn payload ->
        Finding.new(
          title: "URLhaus Payload: #{Map.get(payload, "filename", "Unknown")}",
          snippet: build_payload_snippet(payload),
          category: :technical,
          risk_level: :critical,
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: Map.get(payload, "urlhaus_download"),
          metadata: %{
            provider: "urlhaus",
            url: url,
            filename: Map.get(payload, "filename"),
            file_type: Map.get(payload, "file_type"),
            file_size: Map.get(payload, "file_size"),
            md5_hash: Map.get(payload, "response_md5"),
            sha256_hash: Map.get(payload, "response_sha256"),
            signature: Map.get(payload, "signature"),
            firstseen: Map.get(payload, "firstseen"),
            virustotal: Map.get(payload, "virustotal")
          }
        )
      end)

    main_finding ++ payload_findings
  end

  @spec build_host_findings(String.t(), map()) :: [Finding.t()]
  defp build_host_findings(host, data) do
    url_count = Map.get(data, "url_count", 0)
    urls = Map.get(data, "urls", [])
    blacklists = Map.get(data, "blacklists", %{})

    risk_level =
      cond do
        url_count > 50 -> :critical
        url_count > 10 -> :high
        url_count > 0 -> :medium
        true -> :low
      end

    [
      Finding.new(
        title: "URLhaus: Host with #{url_count} Malware URL(s)",
        snippet: build_host_snippet(data, urls),
        category: :technical,
        risk_level: risk_level,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: Map.get(data, "urlhaus_reference", "https://urlhaus.abuse.ch"),
        metadata: %{
          provider: "urlhaus",
          host: host,
          url_count: url_count,
          firstseen: Map.get(data, "firstseen"),
          blacklists: blacklists,
          urls_sample:
            Enum.take(urls, 5)
            |> Enum.map(fn u ->
              %{
                url: Map.get(u, "url"),
                url_status: Map.get(u, "url_status"),
                date_added: Map.get(u, "date_added"),
                threat: Map.get(u, "threat"),
                tags: Map.get(u, "tags", [])
              }
            end)
        }
      )
    ]
  end

  @spec build_payload_findings(String.t(), map()) :: [Finding.t()]
  defp build_payload_findings(_hash, data) do
    urls = Map.get(data, "urls", [])
    file_type = Map.get(data, "file_type", "unknown")
    file_size = Map.get(data, "file_size")
    signature = Map.get(data, "signature")
    virustotal = Map.get(data, "virustotal", %{})

    vt_detection = Map.get(virustotal, "percent", 0)

    risk_level =
      cond do
        vt_detection > 50 -> :critical
        vt_detection > 20 -> :high
        length(urls) > 5 -> :high
        true -> :medium
      end

    [
      Finding.new(
        title: "URLhaus Payload: #{signature || file_type}",
        snippet: build_payload_detail_snippet(data),
        category: :technical,
        risk_level: risk_level,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: Map.get(virustotal, "link", "https://urlhaus.abuse.ch"),
        metadata: %{
          provider: "urlhaus",
          md5_hash: Map.get(data, "md5_hash"),
          sha256_hash: Map.get(data, "sha256_hash"),
          file_type: file_type,
          file_size: file_size,
          signature: signature,
          firstseen: Map.get(data, "firstseen"),
          lastseen: Map.get(data, "lastseen"),
          url_count: Map.get(data, "url_count", 0),
          virustotal_detection: vt_detection,
          virustotal_link: Map.get(virustotal, "link"),
          imphash: Map.get(data, "imphash"),
          ssdeep: Map.get(data, "ssdeep"),
          tlsh: Map.get(data, "tlsh")
        }
      )
    ]
  end

  @spec build_tag_findings(String.t(), map()) :: [Finding.t()]
  defp build_tag_findings(tag, data) do
    urls = Map.get(data, "urls", [])
    url_count = length(urls)

    [
      Finding.new(
        title: "URLhaus Tag: #{tag} - #{url_count} URL(s)",
        snippet: build_tag_snippet(urls),
        category: :technical,
        risk_level: if(url_count > 10, do: :high, else: :medium),
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://urlhaus.abuse.ch/browse/tag/#{URI.encode(tag)}/",
        metadata: %{
          provider: "urlhaus",
          tag: tag,
          url_count: url_count,
          urls_sample:
            Enum.take(urls, 10)
            |> Enum.map(fn u ->
              %{
                url: Map.get(u, "url"),
                url_status: Map.get(u, "url_status"),
                host: Map.get(u, "host"),
                date_added: Map.get(u, "date_added")
              }
            end)
        }
      )
    ]
  end

  @spec build_signature_findings(String.t(), map()) :: [Finding.t()]
  defp build_signature_findings(signature, data) do
    urls = Map.get(data, "urls", [])
    url_count = length(urls)

    [
      Finding.new(
        title: "URLhaus Signature: #{signature} - #{url_count} URL(s)",
        snippet: "Malware family: #{signature}\nActive URLs: #{url_count}",
        category: :technical,
        risk_level: :high,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://urlhaus.abuse.ch/browse/signature/#{URI.encode(signature)}/",
        metadata: %{
          provider: "urlhaus",
          signature: signature,
          url_count: url_count,
          urls_sample:
            Enum.take(urls, 10)
            |> Enum.map(fn u ->
              %{
                url: Map.get(u, "url"),
                url_status: Map.get(u, "url_status"),
                host: Map.get(u, "host"),
                date_added: Map.get(u, "date_added")
              }
            end)
        }
      )
    ]
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_url_snippet(map()) :: String.t()
  defp build_url_snippet(data) do
    status = Map.get(data, "url_status", "unknown")
    threat = Map.get(data, "threat", "unknown")
    tags = Map.get(data, "tags", []) |> Enum.join(", ")
    date_added = Map.get(data, "date_added", "Unknown")

    """
    Status: #{String.upcase(status)} | Threat: #{threat}
    Tags: #{if tags == "", do: "None", else: tags}
    Added: #{date_added}
    """
    |> String.trim()
  end

  @spec build_payload_snippet(map()) :: String.t()
  defp build_payload_snippet(payload) do
    filename = Map.get(payload, "filename", "Unknown")
    file_type = Map.get(payload, "file_type", "Unknown")
    signature = Map.get(payload, "signature", "Unknown")

    "#{filename} (#{file_type}) - #{signature}"
  end

  @spec build_host_snippet(map(), list()) :: String.t()
  defp build_host_snippet(data, urls) do
    url_count = Map.get(data, "url_count", 0)
    firstseen = Map.get(data, "firstseen", "Unknown")

    online_count = Enum.count(urls, fn u -> Map.get(u, "url_status") == "online" end)

    """
    Total URLs: #{url_count} (#{online_count} online)
    First Seen: #{firstseen}
    """
    |> String.trim()
  end

  @spec build_payload_detail_snippet(map()) :: String.t()
  defp build_payload_detail_snippet(data) do
    file_type = Map.get(data, "file_type", "Unknown")
    signature = Map.get(data, "signature", "Unknown")
    url_count = Map.get(data, "url_count", 0)
    vt = Map.get(data, "virustotal", %{})
    vt_detection = Map.get(vt, "percent", 0)

    """
    Type: #{file_type} | Family: #{signature}
    Distributed via #{url_count} URL(s)
    VirusTotal: #{vt_detection}% detection
    """
    |> String.trim()
  end

  @spec build_tag_snippet(list()) :: String.t()
  defp build_tag_snippet(urls) do
    online_count = Enum.count(urls, fn u -> Map.get(u, "url_status") == "online" end)
    hosts = urls |> Enum.map(&Map.get(&1, "host")) |> Enum.uniq() |> length()

    "#{length(urls)} URL(s) (#{online_count} online) across #{hosts} host(s)"
  end

  # ============================================================================
  # Validation Helpers
  # ============================================================================

  @spec valid_url?(String.t()) :: boolean()
  defp valid_url?(string) do
    String.starts_with?(string, "http://") or String.starts_with?(string, "https://")
  end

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

  @spec valid_hash?(String.t()) :: boolean()
  defp valid_hash?(string) do
    String.match?(string, ~r/^[a-fA-F0-9]{32}$/) or
      String.match?(string, ~r/^[a-fA-F0-9]{64}$/)
  end

  @spec detect_hash_type(String.t()) :: atom()
  defp detect_hash_type(hash) do
    cond do
      String.length(hash) == 32 -> :md5_hash
      String.length(hash) == 64 -> :sha256_hash
      true -> :md5_hash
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
      %{provider: :urlhaus, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
