defmodule PrismaticOsintSources.Adapters.Global.NPMRegistry do
  @moduledoc """
  NPM Registry OSINT adapter for package intelligence.

  NPM provides comprehensive package metadata including maintainers,
  dependencies, and security advisories.

  ## Features

  - **Package Search**: Find packages by name/keyword
  - **Package Metadata**: Version history, dependencies
  - **Maintainer Info**: Package maintainers and their packages
  - **Security Advisories**: Known vulnerabilities
  - **Download Stats**: Popularity metrics

  ## API Documentation

  - https://github.com/npm/registry/blob/master/docs/REGISTRY-API.md
  - Rate Limits: None for reads

  ## Usage

      {:ok, state} = NPMRegistry.init([])
      {:ok, findings} = NPMRegistry.run("lodash", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          registry_url: String.t(),
          api_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_registry_url "https://registry.npmjs.org"
  @default_api_url "https://api.npms.io/v2"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :npm_registry

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       registry_url: Keyword.get(opts, :registry_url, @default_registry_url),
       api_url: Keyword.get(opts, :api_url, @default_api_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("npm"),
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
  Get package metadata.
  """
  @spec get_package(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets package given name and given state.

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_package("name_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_package("name_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_package("name_3", %{})
    {:ok, result}
  """
  def get_package(name, state) do
    url = "#{state.registry_url}/#{URI.encode(name, &URI.char_unreserved?/1)}"
    get_request(url, state)
  end

  @doc """
  Get specific version.
  """
  @spec get_version(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets version given name and given version and given state.

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_version("name_1", arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_version("name_2", arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_version("name_3", arg_3, %{})
    {:ok, result}
  """
  def get_version(name, version, state) do
    url = "#{state.registry_url}/#{URI.encode(name, &URI.char_unreserved?/1)}/#{version}"
    get_request(url, state)
  end

  @doc """
  Search packages.
  """
  @spec search(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.search(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.search(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.search(arg_3, [], %{})
    result
  """
  def search(query, opts, state) do
    size = Keyword.get(opts, :size, 25)
    from = Keyword.get(opts, :from, 0)

    params = URI.encode_query(%{"q" => query, "size" => size, "from" => from})
    url = "#{state.api_url}/search?#{params}"
    get_request(url, state)
  end

  @doc """
  Get package analysis.
  """
  @spec get_analysis(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets analysis given name and given state.

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_analysis("name_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_analysis("name_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_analysis("name_3", %{})
    {:ok, result}
  """
  def get_analysis(name, state) do
    url = "#{state.api_url}/package/#{URI.encode(name, &URI.char_unreserved?/1)}"
    get_request(url, state)
  end

  @doc """
  Get download stats.
  """
  @spec get_downloads(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets downloads given name and given period and given state.

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_downloads("name_1", arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_downloads("name_2", arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.NPMRegistry.get_downloads("name_3", arg_3, %{})
    {:ok, result}
  """
  def get_downloads(name, period, state) do
    url =
      "https://api.npmjs.org/downloads/point/#{period}/#{URI.encode(name, &URI.char_unreserved?/1)}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:package, name, state) do
    case get_package(name, state) do
      {:ok, pkg} ->
        # Also get analysis
        analysis =
          case get_analysis(name, state) do
            {:ok, a} -> a
            _ -> %{}
          end

        {:ok, Map.put(pkg, :analysis, analysis)}

      error ->
        error
    end
  end

  defp lookup(:search, query, state) do
    search(query, [], state)
  end

  defp lookup(:maintainer, username, state) do
    search("maintainer:#{username}", [], state)
  end

  @spec get_request(String.t(), state()) :: {:ok, term()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("NPM API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("NPM HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    cond do
      String.starts_with?(subject, "@") or String.match?(subject, ~r/^[a-z0-9\-\.]+$/) ->
        {:ok, :package, subject}

      String.starts_with?(subject, "maintainer:") ->
        {:ok, :maintainer, String.replace_prefix(subject, "maintainer:", "")}

      true ->
        {:ok, :search, subject}
    end
  end

  defp parse_subject(%{package: name}), do: {:ok, :package, name}
  defp parse_subject(%{search: query}), do: {:ok, :search, query}
  defp parse_subject(%{maintainer: username}), do: {:ok, :maintainer, username}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:package, name, data) do
    build_package_findings(name, data)
  end

  defp build_findings(:search, query, data) do
    build_search_findings(query, data)
  end

  defp build_findings(:maintainer, username, data) do
    build_maintainer_findings(username, data)
  end

  @spec build_package_findings(String.t(), map()) :: [Finding.t()]
  defp build_package_findings(name, data) do
    description = Map.get(data, "description", "No description")
    latest_version = get_in(data, ["dist-tags", "latest"]) || "unknown"
    versions = Map.get(data, "versions", %{}) |> Map.keys() |> length()
    maintainers = Map.get(data, "maintainers", [])

    analysis = Map.get(data, :analysis, %{})
    score = get_in(analysis, ["score", "final"]) || 0
    quality = get_in(analysis, ["score", "detail", "quality"]) || 0
    popularity = get_in(analysis, ["score", "detail", "popularity"]) || 0
    maintenance = get_in(analysis, ["score", "detail", "maintenance"]) || 0

    [
      Finding.new(
        title: "NPM: #{name}@#{latest_version}",
        snippet: build_package_snippet(data, analysis),
        category: :technical,
        risk_level: assess_package_risk(analysis),
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://www.npmjs.com/package/#{URI.encode(name)}",
        metadata: %{
          provider: "npm_registry",
          package: name,
          description: description,
          latest_version: latest_version,
          version_count: versions,
          license: Map.get(data, "license"),
          repository: get_in(data, ["repository", "url"]),
          homepage: Map.get(data, "homepage"),
          maintainers: Enum.map(maintainers, & &1["name"]),
          maintainer_count: length(maintainers),
          keywords: Map.get(data, "keywords", []),
          # Analysis scores
          overall_score: score,
          quality_score: quality,
          popularity_score: popularity,
          maintenance_score: maintenance
        }
      )
    ]
  end

  @spec build_search_findings(String.t(), map()) :: [Finding.t()]
  defp build_search_findings(query, data) do
    results = Map.get(data, "results", [])
    total = Map.get(data, "total", length(results))

    [
      Finding.new(
        title: "NPM Search: \"#{truncate(query, 30)}\" - #{total} package(s)",
        snippet: build_search_snippet(results),
        category: :technical,
        risk_level: :low,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://www.npmjs.com/search?q=#{URI.encode(query)}",
        metadata: %{
          provider: "npm_registry",
          query: query,
          total_count: total,
          packages:
            results
            |> Enum.take(20)
            |> Enum.map(fn r ->
              pkg = Map.get(r, "package", %{})

              %{
                name: Map.get(pkg, "name"),
                version: Map.get(pkg, "version"),
                description: Map.get(pkg, "description") |> truncate(200),
                score: get_in(r, ["score", "final"])
              }
            end)
        }
      )
    ]
  end

  @spec build_maintainer_findings(String.t(), map()) :: [Finding.t()]
  defp build_maintainer_findings(username, data) do
    results = Map.get(data, "results", [])
    total = Map.get(data, "total", length(results))

    package_names =
      results
      |> Enum.map(fn r -> get_in(r, ["package", "name"]) end)
      |> Enum.filter(& &1)

    [
      Finding.new(
        title: "NPM Maintainer: #{username} - #{total} package(s)",
        snippet: "Packages: #{package_names |> Enum.take(10) |> Enum.join(", ")}",
        category: :identity,
        risk_level: :low,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://www.npmjs.com/~#{username}",
        metadata: %{
          provider: "npm_registry",
          maintainer: username,
          package_count: total,
          packages: package_names
        }
      )
    ]
  end

  @spec build_package_snippet(map(), map()) :: String.t()
  defp build_package_snippet(data, analysis) do
    description = Map.get(data, "description", "No description") |> truncate(100)
    latest = get_in(data, ["dist-tags", "latest"]) || "unknown"
    maintainers = Map.get(data, "maintainers", []) |> length()
    score = get_in(analysis, ["score", "final"]) || 0
    score_pct = Float.round(score * 100, 1)

    """
    #{description}
    Version: #{latest} | Maintainers: #{maintainers} | Score: #{score_pct}%
    """
    |> String.trim()
  end

  @spec build_search_snippet([map()]) :: String.t()
  defp build_search_snippet(results) do
    packages =
      results
      |> Enum.take(5)
      |> Enum.map(fn r -> get_in(r, ["package", "name"]) end)
      |> Enum.join(", ")

    "Top packages: #{packages}"
  end

  @spec assess_package_risk(map()) :: atom()
  defp assess_package_risk(analysis) do
    quality = get_in(analysis, ["score", "detail", "quality"]) || 1.0
    maintenance = get_in(analysis, ["score", "detail", "maintenance"]) || 1.0

    cond do
      quality < 0.3 and maintenance < 0.3 -> :high
      quality < 0.5 or maintenance < 0.3 -> :medium
      true -> :low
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
      %{provider: :npm_registry, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
