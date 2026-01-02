defmodule PrismaticOsintSources.Adapters.Global.Snyk do
  @moduledoc """
  Snyk OSINT adapter for vulnerability intelligence.

  Snyk provides comprehensive vulnerability data for open source
  packages across multiple ecosystems.

  ## Features

  - **Vulnerability Database**: CVEs and Snyk IDs
  - **Multi-Ecosystem**: npm, PyPI, Maven, Go, etc.
  - **Severity Scoring**: CVSS and Snyk severity
  - **Fix Recommendations**: Remediation guidance
  - **Exploit Maturity**: Proof-of-concept availability

  ## API Documentation

  - https://snyk.docs.apiary.io/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = Snyk.init(token: "***REMOVED***")
      {:ok, findings} = Snyk.run("lodash", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          token: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://snyk.io/api/v1"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :snyk

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Snyk.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Snyk.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Snyk.init([])
    result
  """
  def init(opts) do
    token = Keyword.get(opts, :token) || System.get_env("SNYK_TOKEN")

    if is_nil(token) or token == "" do
      {:error, :missing_token}
    else
      {:ok,
       %{
         token: token,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.Snyk.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Snyk.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Snyk.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("snyk"),
           {:ok, ecosystem, package} <- parse_subject(subject),
           {:ok, data} <- get_vulnerabilities(ecosystem, package, state) do
        findings = build_findings(package, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Get vulnerabilities for a package.
  """
  @spec get_vulnerabilities(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets vulnerabilities given ecosystem and given package and given state.

    iex> PrismaticOsintSources.Adapters.Global.Snyk.get_vulnerabilities(arg_1, arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Snyk.get_vulnerabilities(arg_2, arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Snyk.get_vulnerabilities(arg_3, arg_3, %{})
    {:ok, result}
  """
  def get_vulnerabilities(ecosystem, package, state) do
    # Use the test endpoint for package vulnerabilities
    encoded_pkg = URI.encode(package, &URI.char_unreserved?/1)
    url = "#{state.base_url}/test/#{ecosystem}/#{encoded_pkg}"
    get_request(url, state)
  end

  @doc """
  List user organizations.
  """
  @spec list_orgs(state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Lists orgs given state.

    iex> PrismaticOsintSources.Adapters.Global.Snyk.list_orgs(%{})
    [...]

    iex> PrismaticOsintSources.Adapters.Global.Snyk.list_orgs(%{})
    [...]

    iex> PrismaticOsintSources.Adapters.Global.Snyk.list_orgs(%{})
    [...]
  """
  def list_orgs(state) do
    get_request("#{state.base_url}/orgs", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"Authorization", "token #{state.token}"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Snyk API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Snyk HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    # Try to infer ecosystem from package name
    cond do
      String.starts_with?(subject, "@") ->
        # Scoped npm package
        {:ok, "npm", subject}

      String.contains?(subject, ":") ->
        # Maven format (group:artifact)
        {:ok, "maven", subject}

      String.contains?(subject, "/") and not String.contains?(subject, "@") ->
        # Go module
        {:ok, "golang", subject}

      true ->
        # Default to npm
        {:ok, "npm", subject}
    end
  end

  defp parse_subject(%{npm: package}), do: {:ok, "npm", package}
  defp parse_subject(%{pypi: package}), do: {:ok, "pip", package}
  defp parse_subject(%{maven: package}), do: {:ok, "maven", package}
  defp parse_subject(%{golang: package}), do: {:ok, "golang", package}
  defp parse_subject(%{rubygems: package}), do: {:ok, "rubygems", package}
  defp parse_subject(%{nuget: package}), do: {:ok, "nuget", package}
  defp parse_subject(%{composer: package}), do: {:ok, "composer", package}
  defp parse_subject(%{package: package, ecosystem: ecosystem}), do: {:ok, ecosystem, package}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(package, data) do
    ok = Map.get(data, "ok", true)
    issues = Map.get(data, "issues", %{})
    vulnerabilities = Map.get(issues, "vulnerabilities", [])
    licenses = Map.get(issues, "licenses", [])

    # Summary counts
    vuln_count = length(vulnerabilities)
    license_issues = length(licenses)

    # Group by severity
    by_severity = Enum.group_by(vulnerabilities, & &1["severity"])

    high_count = length(Map.get(by_severity, "high", []))
    medium_count = length(Map.get(by_severity, "medium", []))
    low_count = length(Map.get(by_severity, "low", []))
    critical_count = length(Map.get(by_severity, "critical", []))

    [
      Finding.new(
        title: "Snyk: #{package} - #{vuln_count} vulnerabilities",
        snippet: build_snippet(vulnerabilities, high_count, medium_count, low_count),
        category: :technical,
        risk_level: assess_risk(critical_count, high_count),
        confidence: 0.92,
        source_type: :tech_analysis,
        source_ref: "https://snyk.io/vuln/",
        metadata: %{
          provider: "snyk",
          package: package,
          ok: ok,
          vulnerability_count: vuln_count,
          license_issues: license_issues,
          critical_count: critical_count,
          high_count: high_count,
          medium_count: medium_count,
          low_count: low_count,
          vulnerabilities:
            vulnerabilities
            |> Enum.take(20)
            |> Enum.map(fn v ->
              %{
                id: Map.get(v, "id"),
                title: Map.get(v, "title"),
                severity: Map.get(v, "severity"),
                cvss_score: get_in(v, ["cvssScore"]),
                cve: Map.get(v, "identifiers", %{}) |> Map.get("CVE", []) |> List.first(),
                introduced_through: Map.get(v, "from", []) |> Enum.join(" > "),
                is_upgradable: Map.get(v, "isUpgradable"),
                is_patchable: Map.get(v, "isPatchable")
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet([map()], integer(), integer(), integer()) :: String.t()
  defp build_snippet(vulnerabilities, high, medium, low) do
    total = length(vulnerabilities)

    top_vulns =
      vulnerabilities
      |> Enum.sort_by(fn v -> -(Map.get(v, "cvssScore") || 0) end)
      |> Enum.take(3)
      |> Enum.map(fn v -> "#{v["id"]}: #{v["title"]}" end)
      |> Enum.join(", ")

    """
    Total: #{total} | High: #{high} | Medium: #{medium} | Low: #{low}
    Top issues: #{truncate(top_vulns, 100)}
    """
    |> String.trim()
  end

  @spec assess_risk(integer(), integer()) :: atom()
  defp assess_risk(critical, high) do
    cond do
      critical > 0 -> :critical
      high > 5 -> :critical
      high > 0 -> :high
      true -> :medium
    end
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
      %{provider: :snyk, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
