defmodule PrismaticOsintSources.Adapters.Global.NVD do
  @moduledoc """
  NVD (National Vulnerability Database) OSINT adapter.

  NVD provides comprehensive CVE vulnerability data from NIST
  including CVSS scores, affected products, and remediation.

  ## Features

  - **CVE Search**: Find vulnerabilities by CVE ID
  - **Keyword Search**: Search by product/vendor name
  - **CVSS Scores**: v2.0 and v3.x severity ratings
  - **CPE Matching**: Common Platform Enumeration
  - **Date Filtering**: Search by publish/modify dates

  ## API Documentation

  - https://nvd.nist.gov/developers/vulnerabilities
  - Rate Limits: 5 requests/30 seconds (without API key)

  ## Usage

      {:ok, state} = NVD.init([])
      {:ok, findings} = NVD.run("CVE-2021-44228", state)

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

  @default_base_url "https://services.nvd.nist.gov/rest/json/cves/2.0"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :nvd

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.NVD.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("NVD_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.NVD.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("nvd"),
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
  Get CVE by ID.
  """
  @spec get_cve(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets cve given cve id and given state.

    iex> PrismaticOsintSources.Adapters.Global.NVD.get_cve("id_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NVD.get_cve("id_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NVD.get_cve("id_3", %{})
    {:ok, result}
  """
  def get_cve(cve_id, state) do
    params = URI.encode_query(%{"cveId" => cve_id})
    get_request("?#{params}", state)
  end

  @doc """
  Search CVEs by keyword.
  """
  @spec search_keyword(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search keyword.

    iex> PrismaticOsintSources.Adapters.Global.NVD.search_keyword(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.search_keyword(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.search_keyword(arg_3, [], %{})
    result
  """
  def search_keyword(keyword, opts, state) do
    results_per_page = Keyword.get(opts, :results_per_page, 20)
    start_index = Keyword.get(opts, :start_index, 0)

    params =
      URI.encode_query(%{
        "keywordSearch" => keyword,
        "resultsPerPage" => results_per_page,
        "startIndex" => start_index
      })

    get_request("?#{params}", state)
  end

  @doc """
  Search CVEs by CPE name.
  """
  @spec search_cpe(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search cpe.

    iex> PrismaticOsintSources.Adapters.Global.NVD.search_cpe("name_1", [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.search_cpe("name_2", [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.search_cpe("name_3", [], %{})
    result
  """
  def search_cpe(cpe_name, opts, state) do
    results_per_page = Keyword.get(opts, :results_per_page, 20)

    params =
      URI.encode_query(%{
        "cpeName" => cpe_name,
        "resultsPerPage" => results_per_page
      })

    get_request("?#{params}", state)
  end

  @doc """
  Search CVEs by CVSS severity.
  """
  @spec search_severity(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search severity.

    iex> PrismaticOsintSources.Adapters.Global.NVD.search_severity(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.search_severity(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NVD.search_severity(arg_3, [], %{})
    result
  """
  def search_severity(severity, opts, state) do
    results_per_page = Keyword.get(opts, :results_per_page, 20)

    params =
      URI.encode_query(%{
        "cvssV3Severity" => String.upcase(severity),
        "resultsPerPage" => results_per_page
      })

    get_request("?#{params}", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:cve, cve_id, state) do
    get_cve(cve_id, state)
  end

  defp lookup(:keyword, keyword, state) do
    search_keyword(keyword, [], state)
  end

  defp lookup(:cpe, cpe, state) do
    search_cpe(cpe, [], state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(endpoint, state) do
    url = "#{state.base_url}#{endpoint}"

    headers =
      [
        {"Accept", "application/json"},
        {"User-Agent", "PrismaticOSINT/1.0"}
      ] ++
        if state.api_key do
          [{"apiKey", state.api_key}]
        else
          []
        end

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 403, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("NVD API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("NVD HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      String.match?(subject, ~r/^CVE-\d{4}-\d+$/i) ->
        {:ok, :cve, String.upcase(subject)}

      String.starts_with?(subject, "cpe:") ->
        {:ok, :cpe, subject}

      true ->
        {:ok, :keyword, subject}
    end
  end

  defp parse_subject(%{cve: cve_id}), do: {:ok, :cve, cve_id}
  defp parse_subject(%{cpe: cpe}), do: {:ok, :cpe, cpe}
  defp parse_subject(%{keyword: keyword}), do: {:ok, :keyword, keyword}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:cve, cve_id, data) do
    build_cve_findings(cve_id, data)
  end

  defp build_findings(:keyword, keyword, data) do
    build_search_findings(keyword, data)
  end

  defp build_findings(:cpe, cpe, data) do
    build_search_findings(cpe, data)
  end

  @spec build_cve_findings(String.t(), map()) :: [Finding.t()]
  defp build_cve_findings(cve_id, data) do
    vulnerabilities = Map.get(data, "vulnerabilities", [])

    if Enum.empty?(vulnerabilities) do
      []
    else
      vuln = List.first(vulnerabilities)
      cve_data = Map.get(vuln, "cve", %{})

      cve_id = Map.get(cve_data, "id", cve_id)
      descriptions = Map.get(cve_data, "descriptions", [])
      english_desc = Enum.find(descriptions, fn d -> d["lang"] == "en" end)
      description = if english_desc, do: english_desc["value"], else: "No description"

      # Extract CVSS scores
      metrics = Map.get(cve_data, "metrics", %{})
      cvss_v3 = extract_cvss_v3(metrics)
      cvss_v2 = extract_cvss_v2(metrics)

      # Extract affected configurations
      configurations = Map.get(cve_data, "configurations", [])
      affected = extract_affected_products(configurations)

      # Extract references
      references = Map.get(cve_data, "references", [])

      [
        Finding.new(
          title: "NVD: #{cve_id} - #{severity_label(cvss_v3 || cvss_v2)}",
          snippet: build_cve_snippet(cve_id, description, cvss_v3, cvss_v2),
          category: :technical,
          risk_level: cvss_to_risk(cvss_v3 || cvss_v2),
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://nvd.nist.gov/vuln/detail/#{cve_id}",
          metadata: %{
            provider: "nvd",
            cve_id: cve_id,
            description: description,
            published: Map.get(cve_data, "published"),
            last_modified: Map.get(cve_data, "lastModified"),
            cvss_v3: cvss_v3,
            cvss_v2: cvss_v2,
            affected_products: affected,
            reference_count: length(references),
            references:
              references
              |> Enum.take(10)
              |> Enum.map(fn r -> %{url: r["url"], source: r["source"]} end),
            weaknesses:
              Map.get(cve_data, "weaknesses", [])
              |> Enum.flat_map(fn w ->
                w["description"] |> Enum.map(& &1["value"])
              end)
          }
        )
      ]
    end
  end

  @spec build_search_findings(String.t(), map()) :: [Finding.t()]
  defp build_search_findings(query, data) do
    vulnerabilities = Map.get(data, "vulnerabilities", [])
    total = Map.get(data, "totalResults", length(vulnerabilities))

    cves =
      vulnerabilities
      |> Enum.map(fn v ->
        cve = Map.get(v, "cve", %{})
        metrics = Map.get(cve, "metrics", %{})
        cvss_v3 = extract_cvss_v3(metrics)

        %{
          id: Map.get(cve, "id"),
          description:
            Map.get(cve, "descriptions", [])
            |> Enum.find_value("", fn d -> if d["lang"] == "en", do: d["value"] end)
            |> truncate(200),
          cvss_score: cvss_v3 && cvss_v3.score,
          severity: cvss_v3 && cvss_v3.severity,
          published: Map.get(cve, "published")
        }
      end)

    [
      Finding.new(
        title: "NVD Search: \"#{truncate(query, 30)}\" - #{total} CVE(s)",
        snippet: build_search_snippet(cves),
        category: :technical,
        risk_level: :medium,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://nvd.nist.gov/vuln/search",
        metadata: %{
          provider: "nvd",
          query: query,
          total_count: total,
          cves: cves
        }
      )
    ]
  end

  @spec extract_cvss_v3(map()) :: map() | nil
  defp extract_cvss_v3(metrics) do
    cvss_v31 = Map.get(metrics, "cvssMetricV31", []) |> List.first()
    cvss_v30 = Map.get(metrics, "cvssMetricV30", []) |> List.first()

    cvss = cvss_v31 || cvss_v30

    if cvss do
      data = Map.get(cvss, "cvssData", %{})

      %{
        version: Map.get(data, "version"),
        score: Map.get(data, "baseScore"),
        severity: Map.get(data, "baseSeverity"),
        vector: Map.get(data, "vectorString"),
        exploitability_score: Map.get(cvss, "exploitabilityScore"),
        impact_score: Map.get(cvss, "impactScore")
      }
    else
      nil
    end
  end

  @spec extract_cvss_v2(map()) :: map() | nil
  defp extract_cvss_v2(metrics) do
    cvss_v2 = Map.get(metrics, "cvssMetricV2", []) |> List.first()

    if cvss_v2 do
      data = Map.get(cvss_v2, "cvssData", %{})

      %{
        version: "2.0",
        score: Map.get(data, "baseScore"),
        severity: Map.get(cvss_v2, "baseSeverity"),
        vector: Map.get(data, "vectorString")
      }
    else
      nil
    end
  end

  @spec extract_affected_products([map()]) :: [String.t()]
  defp extract_affected_products(configurations) do
    configurations
    |> Enum.flat_map(fn c ->
      nodes = Map.get(c, "nodes", [])

      Enum.flat_map(nodes, fn n ->
        cpe_match = Map.get(n, "cpeMatch", [])
        Enum.map(cpe_match, & &1["criteria"])
      end)
    end)
    |> Enum.uniq()
    |> Enum.take(20)
  end

  @spec severity_label(map() | nil) :: String.t()
  defp severity_label(nil), do: "Unknown"
  defp severity_label(%{severity: severity}), do: severity || "Unknown"

  @spec cvss_to_risk(map() | nil) :: atom()
  defp cvss_to_risk(nil), do: :low

  defp cvss_to_risk(%{score: score}) when is_number(score) do
    cond do
      score >= 9.0 -> :critical
      score >= 7.0 -> :high
      score >= 4.0 -> :medium
      true -> :low
    end
  end

  defp cvss_to_risk(_), do: :low

  @spec build_cve_snippet(String.t(), String.t(), map() | nil, map() | nil) :: String.t()
  defp build_cve_snippet(_cve_id, description, cvss_v3, cvss_v2) do
    desc = truncate(description, 200)

    cvss_str =
      cond do
        cvss_v3 -> "CVSS v3: #{cvss_v3.score} (#{cvss_v3.severity})"
        cvss_v2 -> "CVSS v2: #{cvss_v2.score}"
        true -> "CVSS: Not available"
      end

    """
    #{desc}
    #{cvss_str}
    """
    |> String.trim()
  end

  @spec build_search_snippet([map()]) :: String.t()
  defp build_search_snippet(cves) do
    top_cves =
      cves
      |> Enum.sort_by(fn c -> -(c.cvss_score || 0) end)
      |> Enum.take(5)
      |> Enum.map(fn c ->
        score = if c.cvss_score, do: " (#{c.cvss_score})", else: ""
        "#{c.id}#{score}"
      end)
      |> Enum.join(", ")

    "Top CVEs by severity: #{top_cves}"
  end

  @spec truncate(String.t() | nil, integer()) :: String.t()
  defp truncate(nil, _length), do: ""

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
      %{provider: :nvd, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
