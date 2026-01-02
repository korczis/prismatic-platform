defmodule PrismaticOsintSources.Adapters.Global.PyPI do
  @moduledoc """
  PyPI OSINT adapter for Python package intelligence.

  PyPI provides comprehensive package metadata including maintainers,
  dependencies, and security information.

  ## Features

  - **Package Search**: Find packages by name/keyword
  - **Package Metadata**: Version history, dependencies
  - **Author Info**: Package maintainers
  - **Classifiers**: Package categorization
  - **Download Stats**: Popularity metrics via pypistats

  ## API Documentation

  - https://warehouse.pypa.io/api-reference/
  - Rate Limits: None

  ## Usage

      {:ok, state} = PyPI.init([])
      {:ok, findings} = PyPI.run("requests", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          stats_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://pypi.org/pypi"
  @default_stats_url "https://pypistats.org/api"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :pypi

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.PyPI.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.PyPI.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.PyPI.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       stats_url: Keyword.get(opts, :stats_url, @default_stats_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.PyPI.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PyPI.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PyPI.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("pypi"),
           {:ok, package_name} <- extract_package(subject),
           {:ok, data} <- get_package(package_name, state) do
        findings = build_findings(package_name, data)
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

    iex> PrismaticOsintSources.Adapters.Global.PyPI.get_package("name_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PyPI.get_package("name_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PyPI.get_package("name_3", %{})
    {:ok, result}
  """
  def get_package(name, state) do
    url = "#{state.base_url}/#{name}/json"
    get_request(url, state)
  end

  @doc """
  Get specific version.
  """
  @spec get_version(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets version given name and given version and given state.

    iex> PrismaticOsintSources.Adapters.Global.PyPI.get_version("name_1", arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PyPI.get_version("name_2", arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PyPI.get_version("name_3", arg_3, %{})
    {:ok, result}
  """
  def get_version(name, version, state) do
    url = "#{state.base_url}/#{name}/#{version}/json"
    get_request(url, state)
  end

  @doc """
  Get download stats.
  """
  @spec get_downloads(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets downloads given name and given state.

    iex> PrismaticOsintSources.Adapters.Global.PyPI.get_downloads("name_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PyPI.get_downloads("name_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PyPI.get_downloads("name_3", %{})
    {:ok, result}
  """
  def get_downloads(name, state) do
    url = "#{state.stats_url}/packages/#{name}/recent"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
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
        Logger.warning("PyPI API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("PyPI HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_package(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_package(subject) when is_binary(subject) and byte_size(subject) > 0 do
    # Normalize package name
    name =
      subject
      |> String.downcase()
      |> String.replace("_", "-")

    {:ok, name}
  end

  defp extract_package(%{package: name}), do: {:ok, name}
  defp extract_package(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(name, data) do
    info = Map.get(data, "info", %{})
    releases = Map.get(data, "releases", %{})
    urls = Map.get(data, "urls", [])

    version = Map.get(info, "version", "unknown")
    description = Map.get(info, "summary", "No description")
    author = Map.get(info, "author", "Unknown")
    license = Map.get(info, "license", "Unknown")

    version_count = map_size(releases)

    # Extract dependencies from requires_dist
    dependencies = Map.get(info, "requires_dist") || []

    # Extract classifiers
    classifiers = Map.get(info, "classifiers", [])
    python_versions = extract_python_versions(classifiers)

    [
      Finding.new(
        title: "PyPI: #{name}@#{version}",
        snippet: build_snippet(info, version_count, dependencies),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://pypi.org/project/#{name}/",
        metadata: %{
          provider: "pypi",
          package: name,
          version: version,
          description: description,
          author: author,
          author_email: Map.get(info, "author_email"),
          license: license,
          home_page: Map.get(info, "home_page"),
          project_url: Map.get(info, "project_url"),
          version_count: version_count,
          dependency_count: length(dependencies),
          dependencies: Enum.take(dependencies, 50),
          python_versions: python_versions,
          classifiers: classifiers,
          keywords: Map.get(info, "keywords"),
          requires_python: Map.get(info, "requires_python"),
          download_urls:
            urls
            |> Enum.take(5)
            |> Enum.map(fn u -> %{filename: u["filename"], size: u["size"]} end)
        }
      )
    ]
  end

  @spec extract_python_versions([String.t()]) :: [String.t()]
  defp extract_python_versions(classifiers) do
    classifiers
    |> Enum.filter(&String.starts_with?(&1, "Programming Language :: Python :: "))
    |> Enum.map(&String.replace_prefix(&1, "Programming Language :: Python :: ", ""))
    |> Enum.filter(fn v -> String.match?(v, ~r/^\d/) end)
  end

  @spec build_snippet(map(), integer(), [String.t()]) :: String.t()
  defp build_snippet(info, version_count, dependencies) do
    description = Map.get(info, "summary", "No description") |> truncate(100)
    author = Map.get(info, "author", "Unknown")
    license = Map.get(info, "license", "Unknown")

    """
    #{description}
    Author: #{author} | License: #{license}
    Versions: #{version_count} | Dependencies: #{length(dependencies)}
    """
    |> String.trim()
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
      %{provider: :pypi, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
