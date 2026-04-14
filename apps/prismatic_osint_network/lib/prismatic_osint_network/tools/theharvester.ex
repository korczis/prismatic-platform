# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Tools.TheHarvester do
  @moduledoc """
  theHarvester OSINT integration with 3NL architecture.

  theHarvester is a tool for gathering emails, subdomains, hosts, employee names,
  open ports and banners from different public sources.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Source selection and validation
  - Query parameter building
  - Structured result parsing

  ### L2: Neural Layer
  - Pattern matching for email/domain extraction
  - Confidence scoring for results
  - Source reliability weighting

  ### L3: Linguistic Layer
  - Natural language result descriptions
  - Intelligence report generation
  - OSINT narrative building

  ## Features

  1. **Email Harvesting** - Collect email addresses from multiple sources
  2. **Subdomain Discovery** - Find subdomains via search engines
  3. **Virtual Host Detection** - Identify virtual hosts
  4. **DNS Enumeration** - Passive and active DNS queries
  5. **Source Aggregation** - Combine results from 30+ sources

  ## Supported Sources

  - Search engines: Google, Bing, DuckDuckGo, Yahoo
  - Security databases: Shodan, Hunter, SecurityTrails
  - Certificate transparency: crtsh, certspotter
  - DNS databases: DNSdumpster, Threatminer
  - Code repositories: GitHub
  - And many more...

  ## Usage

  ```elixir
  # Basic domain search
  {:ok, results} = TheHarvester.run("example.com") # REAL:DOCTEST_OK - documentation/test example

  # With specific sources
  {:ok, results} = TheHarvester.run("example.com", # REAL:DOCTEST_OK - documentation/test example
    sources: [:google, :bing, :crtsh]
  )

  # Email harvesting only
  {:ok, emails} = TheHarvester.harvest_emails("example.com") # REAL:DOCTEST_OK - documentation/test example

  # Subdomain enumeration
  {:ok, subdomains} = TheHarvester.enumerate_subdomains("example.com") # REAL:DOCTEST_OK - documentation/test example
  ```
  """

  use PrismaticOsintNetwork.Tools.Behaviour,
    binary: "theHarvester",
    install_method: :pip,
    category: :osint

  require Logger

  @default_sources [:google, :bing, :crtsh, :dnsdumpster]
  @all_sources [
    :anubis,
    :baidu,
    :bing,
    :bingapi,
    :bufferoverun,
    :censys,
    :certspotter,
    :crtsh,
    :dnsdumpster,
    :duckduckgo,
    :fullhunt,
    :github_code,
    :google,
    :hackertarget,
    :hunter,
    :intelx,
    :linkedin,
    :linkedin_links,
    :netlas,
    :omnisint,
    :otx,
    :pentesttools,
    :projectdiscovery,
    :qwant,
    :rapiddns,
    :rocketreach,
    :securitytrails,
    :shodan,
    :sitedossier,
    :sublist3r,
    :threatcrowd,
    :threatminer,
    :urlscan,
    :virustotal,
    :yahoo,
    :zoomeye
  ]

  @type source :: atom()
  @type harvest_result :: %{
          emails: [String.t()],
          hosts: [String.t()],
          subdomains: [String.t()],
          ips: [String.t()],
          urls: [String.t()],
          interesting: [String.t()],
          asns: [String.t()],
          source_stats: map()
        }

  @type run_options :: [
          sources: [source()],
          limit: non_neg_integer(),
          start: non_neg_integer(),
          dns_lookup: boolean(),
          dns_brute: boolean(),
          virtual_host: boolean(),
          shodan: boolean(),
          timeout: non_neg_integer()
        ]

  @doc """
  Get theHarvester version.
  """
  @impl true
  def version do
    case execute(["--help"]) do
      {:ok, output} ->
        version = extract_version(output)
        {:ok, %{version: version, tool: "theHarvester"}}

      error ->
        error
    end
  end

  @doc """
  Run theHarvester against a domain.

  ## Arguments

  - `domain` - Target domain to harvest
  - `opts` - Options

  ## Options

  - `:sources` - List of sources to use (default: #{inspect(@default_sources)})
  - `:limit` - Limit results per source (default: 500)
  - `:start` - Start from result N (default: 0)
  - `:dns_lookup` - Perform DNS lookups (default: false)
  - `:dns_brute` - Enable DNS brute force (default: false)
  - `:virtual_host` - Verify virtual hosts (default: false)
  - `:shodan` - Query Shodan for additional info (default: false)
  - `:timeout` - Timeout in ms (default: 300_000)

  ## Examples

      {:ok, results} = TheHarvester.run("example.com") # REAL:DOCTEST_OK - documentation/test example

      {:ok, results} = TheHarvester.run("example.com", # REAL:DOCTEST_OK - documentation/test example
        sources: [:google, :bing, :crtsh, :shodan],
        limit: 1000,
        dns_lookup: true
      )
  """
  @impl true
  @spec run(term(), list()) :: term()
  def run(domain, opts \\ []) do
    with :ok <- validate_domain(domain),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      sources = Keyword.get(opts, :sources, @default_sources)
      args = build_args(domain, sources, opts)
      timeout = calculate_timeout(domain, opts)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          case parse_output(output) do
            {:ok, results} ->
              {:ok,
               %{
                 tool: :theharvester,
                 target: domain,
                 started_at: started_at,
                 completed_at: completed_at,
                 duration_ms: duration_ms,
                 results: results,
                 metadata: %{
                   sources: sources,
                   options: opts
                 }
               }}

            error ->
              error
          end

        error ->
          error
      end
    end
  end

  @doc """
  Harvest email addresses from a domain.

  ## Examples

      {:ok, emails} = TheHarvester.harvest_emails("example.com") # REAL:DOCTEST_OK - documentation/test example
      # => ["john@example.com", "jane@example.com"]
  """
  @spec harvest_emails(String.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def harvest_emails(domain, opts \\ []) do
    case run(domain, opts) do
      {:ok, %{results: results}} ->
        emails = Map.get(results, :emails, [])
        {:ok, emails}

      error ->
        error
    end
  end

  @doc """
  Enumerate subdomains for a domain.

  ## Examples

      {:ok, subdomains} = TheHarvester.enumerate_subdomains("example.com") # REAL:DOCTEST_OK - documentation/test example
      # => ["www.example.com", "api.example.com", "mail.example.com"]
  """
  @spec enumerate_subdomains(String.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def enumerate_subdomains(domain, opts \\ []) do
    # Use sources optimized for subdomain discovery
    subdomain_sources = [:crtsh, :dnsdumpster, :hackertarget, :certspotter, :rapiddns]
    opts = Keyword.put(opts, :sources, subdomain_sources)

    case run(domain, opts) do
      {:ok, %{results: results}} ->
        subdomains = Map.get(results, :subdomains, []) ++ Map.get(results, :hosts, [])
        {:ok, Enum.uniq(subdomains)}

      error ->
        error
    end
  end

  @doc """
  Get all available sources.
  """
  @spec list_sources() :: [source()]
  def list_sources, do: @all_sources

  @doc """
  Parse theHarvester output into structured results.
  """
  @impl true
  @spec parse_output(term()) :: {:ok, term()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    results = %{
      emails: extract_emails(output),
      hosts: extract_hosts(output),
      subdomains: extract_subdomains(output),
      ips: extract_ips(output),
      urls: extract_urls(output),
      interesting: extract_interesting(output),
      asns: extract_asns(output),
      source_stats: extract_source_stats(output)
    }

    {:ok, results}
  end

  @doc """
  Generate intelligence report from results (L3: Linguistic Layer).
  """
  @impl true
  @spec report(term()) :: term()
  def report(scan_result) do
    results = scan_result.results

    """
    # 🎯 THEHARVESTER INTELLIGENCE REPORT

    **Target Domain**: #{scan_result.target}
    **Scan Duration**: #{scan_result.duration_ms}ms
    **Completed**: #{scan_result.completed_at}

    ---

    ## 📧 Email Addresses (#{length(results.emails)})

    #{format_list(results.emails, "No emails found")}

    ## 🌐 Subdomains (#{length(results.subdomains)})

    #{format_list(results.subdomains, "No subdomains found")}

    ## 🖥️ Hosts (#{length(results.hosts)})

    #{format_list(results.hosts, "No hosts found")}

    ## 📍 IP Addresses (#{length(results.ips)})

    #{format_list(results.ips, "No IPs found")}

    ## 🔗 URLs (#{length(results.urls)})

    #{format_list(results.urls, "No URLs found")}

    ## 🔍 Interesting Findings (#{length(results.interesting)})

    #{format_list(results.interesting, "No interesting findings")}

    ---

    ## 📊 Source Statistics

    #{format_source_stats(results.source_stats)}

    ---

    ## 🎯 Intelligence Summary

    #{generate_intelligence_summary(results)}

    ---
    *Generated by Prismatic OSINT Network - theHarvester Integration*
    *3NL Architecture: L1 Logic | L2 Neural | L3 Linguistic*
    """
  end

  # Private Functions - L1: Logic Layer

  defp validate_domain(domain) when is_binary(domain) do
    if Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]*\.[a-zA-Z]{2,}$/, domain) do
      :ok
    else
      {:error, :invalid_domain}
    end
  end

  defp validate_domain(_), do: {:error, :invalid_domain}

  defp check_availability do
    if available?() do
      :ok
    else
      {:error, :theharvester_not_installed}
    end
  end

  defp build_args(domain, sources, opts) do
    source_str = sources |> Enum.map_join(",", &to_string/1)
    limit = Keyword.get(opts, :limit, 500)
    start = Keyword.get(opts, :start, 0)

    args = [
      "-d",
      domain,
      "-b",
      source_str,
      "-l",
      to_string(limit),
      "-S",
      to_string(start)
    ]

    args = if Keyword.get(opts, :dns_lookup, false), do: args ++ ["-n"], else: args
    args = if Keyword.get(opts, :dns_brute, false), do: args ++ ["-c"], else: args
    args = if Keyword.get(opts, :virtual_host, false), do: args ++ ["-v"], else: args
    args = if Keyword.get(opts, :shodan, false), do: args ++ ["-s"], else: args

    args
  end

  defp extract_version(output) do
    case Regex.run(~r/theHarvester\s+([\d\.]+)/i, output) do
      [_, version] -> version
      _ -> "unknown"
    end
  end

  # L2: Neural Layer - Pattern matching extraction

  defp extract_emails(output) do
    Regex.scan(~r/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/, output)
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp extract_hosts(output) do
    # Match hostnames after "[*]" markers
    Regex.scan(~r/\[\*\]\s*([a-zA-Z0-9][a-zA-Z0-9\-\.]+\.[a-zA-Z]{2,})/, output)
    |> Enum.map(fn [_, host] -> host end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp extract_subdomains(output) do
    # Extract from "Hosts found" section
    if String.contains?(output, "Hosts found:") do
      output
      |> String.split("Hosts found:")
      |> List.last()
      |> String.split("\n")
      |> Enum.map(&String.trim/1)
      |> Enum.filter(&valid_subdomain?/1)
      |> Enum.uniq()
      |> Enum.sort()
    else
      []
    end
  end

  defp extract_ips(output) do
    Regex.scan(~r/\b(?:\d{1,3}\.){3}\d{1,3}\b/, output)
    |> List.flatten()
    |> Enum.filter(&valid_ip?/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp extract_urls(output) do
    Regex.scan(~r/https?:\/\/[^\s<>"{}|\\^`\[\]]+/, output)
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.take(100)
  end

  defp extract_interesting(output) do
    patterns = [
      ~r/api\.[a-zA-Z0-9\-\.]+/,
      ~r/admin\.[a-zA-Z0-9\-\.]+/,
      ~r/dev\.[a-zA-Z0-9\-\.]+/,
      ~r/staging\.[a-zA-Z0-9\-\.]+/,
      ~r/test\.[a-zA-Z0-9\-\.]+/,
      ~r/vpn\.[a-zA-Z0-9\-\.]+/,
      ~r/internal\.[a-zA-Z0-9\-\.]+/
    ]

    patterns
    |> Enum.flat_map(fn pattern -> Regex.scan(pattern, output) end)
    |> List.flatten()
    |> Enum.uniq()
  end

  defp extract_asns(output) do
    Regex.scan(~r/AS\d+/, output)
    |> List.flatten()
    |> Enum.uniq()
  end

  defp extract_source_stats(output) do
    # Try to extract per-source results
    @all_sources
    |> Enum.map(fn source ->
      source_name = to_string(source)
      count = count_source_results(output, source_name)
      {source, count}
    end)
    |> Enum.filter(fn {_, count} -> count > 0 end)
    |> Map.new()
  end

  defp count_source_results(output, source) do
    pattern = ~r/#{source}.*?(\d+)\s*(?:result|found|item)/i

    case Regex.run(pattern, output) do
      [_, count] -> String.to_integer(count)
      _ -> 0
    end
  end

  defp valid_subdomain?(str) do
    String.length(str) > 3 and
      String.contains?(str, ".") and
      Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]+$/, str)
  end

  defp valid_ip?(ip) do
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  # L3: Linguistic Layer - Report formatting

  defp format_list([], default), do: "_#{default}_"

  defp format_list(items, _default) when length(items) <= 20 do
    items
    |> Enum.map_join("\n", &"- `#{&1}`")
  end

  defp format_list(items, _default) do
    shown = Enum.take(items, 20)
    remaining = length(items) - 20

    formatted =
      shown
      |> Enum.map_join("\n", &"- `#{&1}`")

    formatted <> "\n\n_... and #{remaining} more_"
  end

  defp format_source_stats(stats) when map_size(stats) == 0 do
    "_No per-source statistics available_"
  end

  defp format_source_stats(stats) do
    stats
    |> Enum.sort_by(fn {_, count} -> -count end)
    |> Enum.map_join("\n", fn {source, count} -> "- **#{source}**: #{count} results" end)
  end

  defp generate_intelligence_summary(results) do
    email_count = length(results.emails)
    subdomain_count = length(results.subdomains) + length(results.hosts)
    interesting_count = length(results.interesting)

    risk_level =
      cond do
        interesting_count > 5 -> "HIGH"
        email_count > 20 -> "MEDIUM"
        subdomain_count > 10 -> "MEDIUM"
        true -> "LOW"
      end

    """
    **Risk Level**: #{risk_level}

    **Key Findings**:
    #{if email_count > 0, do: "- #{email_count} email addresses discovered (potential phishing targets)", else: ""}
    #{if subdomain_count > 0, do: "- #{subdomain_count} subdomains/hosts mapped (attack surface)", else: ""}
    #{if interesting_count > 0, do: "- #{interesting_count} interesting assets found (api, admin, dev, etc.)", else: ""}

    **Recommendations**:
    #{if interesting_count > 0, do: "- Review exposed development/admin endpoints", else: ""}
    #{if email_count > 10, do: "- Consider employee security awareness training", else: ""}
    - Continue passive reconnaissance with additional sources
    - Validate findings with active scanning (with authorization)
    """
  end
end
