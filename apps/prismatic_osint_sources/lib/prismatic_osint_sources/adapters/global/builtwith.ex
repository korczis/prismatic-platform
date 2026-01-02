defmodule PrismaticOsintSources.Adapters.Global.BuiltWith do
  @moduledoc """
  BuiltWith OSINT adapter for technology profiling.

  BuiltWith provides technology lookups, lead generation, and competitive
  analysis by identifying what technologies are being used on websites.

  ## Features

  - **Technology Detection**: Identify CMS, frameworks, analytics, etc.
  - **Historical Data**: Technology history over time
  - **Relationships**: Related technologies and competitors
  - **Lead Generation**: Find sites using specific technologies

  ## API Documentation

  - https://api.builtwith.com/
  - Rate Limits: Based on subscription plan

  ## Usage

      {:ok, state} = BuiltWith.init(api_key: "***REMOVED***")
      {:ok, findings} = BuiltWith.run("example.com", state)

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

  @default_base_url "https://api.builtwith.com"
  @default_timeout 30_000

  # Technology categories
  @tech_categories %{
    "cms" => "Content Management System",
    "ecommerce" => "E-commerce Platform",
    "analytics" => "Analytics & Tracking",
    "framework" => "Web Framework",
    "hosting" => "Hosting Provider",
    "cdn" => "Content Delivery Network",
    "ssl" => "SSL Certificate",
    "javascript" => "JavaScript Libraries",
    "widgets" => "Widgets & Plugins",
    "advertising" => "Advertising",
    "payment" => "Payment Processor",
    "marketing" => "Marketing Automation",
    "security" => "Security Services"
  }

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :builtwith

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("BUILTWITH_API_KEY")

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
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("builtwith"),
           {:ok, domain} <- extract_domain(subject),
           {:ok, data} <- lookup_domain(domain, state) do
        findings = build_findings(domain, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Look up domain technology profile.
  """
  @spec lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup.

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.lookup(arg_3, %{})
    result
  """
  def lookup(domain, state) do
    lookup_domain(domain, state)
  end

  @doc """
  Get free technology lookup (limited data).
  """
  @spec free_lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes free lookup.

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.free_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.free_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.free_lookup(arg_3, %{})
    result
  """
  def free_lookup(domain, state) do
    url = "#{state.base_url}/free1/api.json?KEY=#{state.api_key}&LOOKUP=#{URI.encode(domain)}"

    get_request(url, state)
  end

  @doc """
  Get technology trends for a domain.
  """
  @spec get_trends(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets trends given domain and given state.

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.get_trends(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.get_trends(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.get_trends(arg_3, %{})
    {:ok, result}
  """
  def get_trends(domain, state) do
    url = "#{state.base_url}/trends1/api.json?KEY=#{state.api_key}&LOOKUP=#{URI.encode(domain)}"

    get_request(url, state)
  end

  @doc """
  Get related sites using the same technologies.
  """
  @spec get_relationships(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets relationships given domain and given state.

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.get_relationships(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.get_relationships(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BuiltWith.get_relationships(arg_3, %{})
    {:ok, result}
  """
  def get_relationships(domain, state) do
    url = "#{state.base_url}/rels1/api.json?KEY=#{state.api_key}&LOOKUP=#{URI.encode(domain)}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup_domain(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup_domain(domain, state) do
    url = "#{state.base_url}/v21/api.json?KEY=#{state.api_key}&LOOKUP=#{URI.encode(domain)}"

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

        if Map.get(data, "Errors") do
          {:error, Map.get(data, "Errors")}
        else
          {:ok, data}
        end

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, 403, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("BuiltWith API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("BuiltWith HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_domain(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_domain(subject) when is_binary(subject) do
    # Clean domain - remove protocol, path, etc.
    domain =
      subject
      |> String.replace(~r/^https?:\/\//, "")
      |> String.replace(~r/\/.*$/, "")
      |> String.downcase()

    if valid_domain?(domain) do
      {:ok, domain}
    else
      {:error, :invalid_domain}
    end
  end

  defp extract_domain(%{domain: domain}), do: extract_domain(domain)
  defp extract_domain(%{url: url}), do: extract_domain(url)
  defp extract_domain(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(domain, data) do
    results = Map.get(data, "Results", [])

    case results do
      [_ | _] ->
        result = List.first(results)
        paths = Map.get(result, "Result", %{}) |> Map.get("Paths", [])

        case paths do
          [_ | _] ->
            technologies = extract_technologies(paths)
            categories = categorize_technologies(technologies)

            main_finding = [
              Finding.new(
                title: "BuiltWith: #{domain} - #{length(technologies)} Technology(ies)",
                snippet: build_main_snippet(technologies, categories),
                category: :technical,
                risk_level: :low,
                confidence: 0.90,
                source_type: :tech_analysis,
                source_ref: "https://builtwith.com/#{domain}",
                metadata: %{
                  provider: "builtwith",
                  domain: domain,
                  technology_count: length(technologies),
                  categories: categories,
                  technologies:
                    Enum.take(technologies, 50)
                    |> Enum.map(fn t ->
                      %{
                        name: Map.get(t, "Name"),
                        description: Map.get(t, "Description"),
                        category: Map.get(t, "Category"),
                        first_detected: Map.get(t, "FirstDetected"),
                        last_detected: Map.get(t, "LastDetected")
                      }
                    end)
                }
              )
            ]

            # Add category-specific findings
            category_findings =
              categories
              |> Enum.take(5)
              |> Enum.flat_map(fn {category, techs} ->
                [
                  Finding.new(
                    title:
                      "BuiltWith: #{Map.get(@tech_categories, category, category)} - #{length(techs)} Tech(s)",
                    snippet:
                      Enum.map(techs, &Map.get(&1, "Name")) |> Enum.take(5) |> Enum.join(", "),
                    category: :technical,
                    risk_level: :low,
                    confidence: 0.85,
                    source_type: :tech_analysis,
                    source_ref: "https://builtwith.com/#{domain}",
                    metadata: %{
                      provider: "builtwith",
                      domain: domain,
                      tech_category: category,
                      technologies: techs
                    }
                  )
                ]
              end)

            main_finding ++ category_findings

          [] ->
            []
        end

      [] ->
        []
    end
  end

  @spec extract_technologies(list()) :: list()
  defp extract_technologies(paths) do
    paths
    |> Enum.flat_map(fn path ->
      Map.get(path, "Technologies", [])
    end)
    |> Enum.uniq_by(fn t -> Map.get(t, "Name") end)
  end

  @spec categorize_technologies(list()) :: map()
  defp categorize_technologies(technologies) do
    technologies
    |> Enum.group_by(fn t ->
      categories = Map.get(t, "Categories", [])

      case categories do
        [first | _] -> first |> String.downcase() |> String.replace(" ", "_")
        [] -> "other"
      end
    end)
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_main_snippet(list(), map()) :: String.t()
  defp build_main_snippet(technologies, categories) do
    tech_count = length(technologies)
    category_count = map_size(categories)

    top_techs =
      technologies
      |> Enum.take(5)
      |> Enum.map(&Map.get(&1, "Name"))
      |> Enum.join(", ")

    """
    Technologies: #{tech_count} across #{category_count} categories
    Top: #{top_techs}
    """
    |> String.trim()
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}/)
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
      %{provider: :builtwith, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
