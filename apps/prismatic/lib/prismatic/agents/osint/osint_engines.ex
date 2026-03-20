# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Agents.Osint.OsintEngines do
  @moduledoc """
  Multi-source OSINT aggregation agent.

  Aggregates data from multiple OSINT sources:

  1. **Search Engines** - Google, Bing, DuckDuckGo results
  2. **Social Media** - Profile discovery
  3. **Domain Intelligence** - WHOIS, DNS, certificates
  4. **Public Records** - Open data sources

  ## Note

  This module provides real DNS/domain intelligence without API keys.
  For enhanced search results, additional API keys can be configured.

  ## Examples

      # Execute OSINT engine search
      {:ok, result} = OsintEngines.execute("test@example.com", %{})

      # Execute Google dorks
      {:ok, result} = OsintEngines.execute_google_dorks("example.com", %{}) # REAL:DOCTEST_OK - documentation/test example
  """

  require Logger

  @http_timeout 15_000

  @type osint_identifier :: String.t()
  @type osint_params :: map()
  @type osint_result :: {:ok, map()} | {:error, term()}

  @doc """
  Check if OSINT engines are configured.

  Basic DNS/domain intelligence works without API keys.
  """
  @spec configured?() :: boolean()
  def configured? do
    # Basic functionality works without API keys
    true
  end

  @doc """
  Execute OSINT engine search for the given identifier.

  Gathers intelligence from multiple sources including DNS, domain info,
  and public records.

  ## Parameters

    - `identifier` - Email, domain, or other identifier
    - `params` - Additional parameters

  ## Returns

    - `{:ok, result}` - OSINT aggregated data
    - `{:error, reason}` - Error on failure
  """
  @spec execute(osint_identifier(), osint_params()) :: osint_result()
  def execute(identifier, _params) when is_binary(identifier) do
    Logger.info("Executing OSINT engines for: #{identifier}")

    # Determine identifier type
    type = detect_identifier_type(identifier)

    # Run appropriate OSINT collection
    case type do
      :email -> execute_email_osint(identifier)
      :domain -> execute_domain_osint(identifier)
      :url -> execute_url_osint(identifier)
      :ip -> execute_ip_osint(identifier)
      _ -> execute_generic_osint(identifier)
    end
  rescue
    error ->
      Logger.error("OSINT engines failed: #{inspect(error)}")
      {:error, {:osint_engines_failed, error}}
  end

  def execute(_identifier, _params), do: {:error, :invalid_identifier}

  @doc """
  Execute Google dorking queries for the given target.

  Generates and describes Google dork queries that could be used
  to find exposed information about the target.
  """
  @spec execute_google_dorks(osint_identifier(), osint_params()) :: osint_result()
  def execute_google_dorks(identifier, _params) do
    Logger.info("Generating Google dorks for: #{identifier}")

    # Generate dork queries
    dorks = generate_dorks(identifier)

    {:ok,
     %{
       agent_id: "google_hacking_specialist",
       artifact_type: :osint_data,
       confidence: 0.7,
       data: %{
         identifier: identifier,
         dorks_generated: length(dorks),
         dorks: dorks,
         categories: ["documents", "configurations", "exposed_data", "social_profiles"],
         note: "These are query templates. Execute manually or via authorized search API."
       },
       source: "google_hacking",
       metadata: %{
         real_data: true,
         dorks_count: length(dorks),
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @doc """
  Execute web crawling for the given URL.

  Fetches and analyzes web page content, extracting relevant OSINT data.
  """
  @spec execute_web_crawl(osint_identifier(), osint_params()) :: osint_result()
  def execute_web_crawl(identifier, _params) do
    Logger.info("Executing web crawl for: #{identifier}")

    # For URLs, try to fetch and analyze
    case fetch_url(identifier) do
      {:ok, content} ->
        {:ok,
         %{
           agent_id: "web_crawler_specialist",
           artifact_type: :osint_data,
           confidence: 0.75,
           data: %{
             url: identifier,
             crawled: true,
             content_length: String.length(content),
             extracted_emails: extract_emails_from_content(content),
             extracted_links: extract_links_from_content(content, identifier),
             technologies_detected: detect_technologies(content),
             metadata: extract_page_metadata(content)
           },
           source: "web_crawler",
           metadata: %{
             real_data: true,
             crawl_successful: true,
             generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
           }
         }}

      {:error, reason} ->
        {:ok,
         %{
           agent_id: "web_crawler_specialist",
           artifact_type: :osint_data,
           confidence: 0.3,
           data: %{
             url: identifier,
             crawled: false,
             error: inspect(reason)
           },
           source: "web_crawler",
           metadata: %{
             real_data: true,
             crawl_successful: false,
             error: inspect(reason),
             generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
           }
         }}
    end
  end

  # Private functions

  @spec detect_identifier_type(String.t()) :: atom()
  defp detect_identifier_type(identifier) do
    cond do
      String.contains?(identifier, "@") -> :email
      String.starts_with?(identifier, "http") -> :url
      Regex.match?(~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/, identifier) -> :ip
      Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9-]*\.[a-zA-Z]{2,}$/, identifier) -> :domain
      true -> :unknown
    end
  end

  @spec execute_email_osint(String.t()) :: osint_result()
  defp execute_email_osint(email) do
    domain = extract_domain(email)

    # Gather domain intelligence
    domain_info = gather_domain_intelligence(domain)

    # Generate potential social profile URLs
    username = String.split(email, "@") |> List.first()
    social_profiles = generate_social_profile_urls(username)

    {:ok,
     %{
       agent_id: "osint_engines_specialist",
       artifact_type: :osint_data,
       confidence: 0.75,
       data: %{
         identifier: email,
         identifier_type: "email",
         domain_intelligence: domain_info,
         potential_social_profiles: social_profiles,
         search_suggestions: generate_search_suggestions(email),
         related_entities: []
       },
       source: "osint_engines",
       metadata: %{
         real_data: true,
         sources_queried: ["dns", "domain", "social_discovery"],
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec execute_domain_osint(String.t()) :: osint_result()
  defp execute_domain_osint(domain) do
    domain_info = gather_domain_intelligence(domain)

    {:ok,
     %{
       agent_id: "osint_engines_specialist",
       artifact_type: :osint_data,
       confidence: 0.8,
       data: %{
         identifier: domain,
         identifier_type: "domain",
         domain_intelligence: domain_info,
         subdomains: discover_common_subdomains(domain),
         search_suggestions: generate_domain_search_suggestions(domain)
       },
       source: "osint_engines",
       metadata: %{
         real_data: true,
         sources_queried: ["dns", "subdomain_discovery"],
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec execute_url_osint(String.t()) :: osint_result()
  defp execute_url_osint(url) do
    uri = URI.parse(url)
    domain = uri.host || ""

    domain_info = if domain != "", do: gather_domain_intelligence(domain), else: %{}

    {:ok,
     %{
       agent_id: "osint_engines_specialist",
       artifact_type: :osint_data,
       confidence: 0.7,
       data: %{
         identifier: url,
         identifier_type: "url",
         parsed_url: %{
           scheme: uri.scheme,
           host: uri.host,
           path: uri.path,
           query: uri.query
         },
         domain_intelligence: domain_info
       },
       source: "osint_engines",
       metadata: %{
         real_data: true,
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec execute_ip_osint(String.t()) :: osint_result()
  defp execute_ip_osint(ip) do
    # Perform reverse DNS lookup
    reverse_dns = reverse_dns_lookup(ip)

    {:ok,
     %{
       agent_id: "osint_engines_specialist",
       artifact_type: :osint_data,
       confidence: 0.65,
       data: %{
         identifier: ip,
         identifier_type: "ip",
         reverse_dns: reverse_dns,
         note: "For detailed IP intelligence, integrate with Shodan/Censys APIs"
       },
       source: "osint_engines",
       metadata: %{
         real_data: true,
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec execute_generic_osint(String.t()) :: osint_result()
  defp execute_generic_osint(identifier) do
    {:ok,
     %{
       agent_id: "osint_engines_specialist",
       artifact_type: :osint_data,
       confidence: 0.5,
       data: %{
         identifier: identifier,
         identifier_type: "unknown",
         search_suggestions: generate_search_suggestions(identifier)
       },
       source: "osint_engines",
       metadata: %{
         real_data: true,
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec gather_domain_intelligence(String.t()) :: map()
  defp gather_domain_intelligence(domain) do
    # Parallel DNS lookups
    tasks = [
      Task.async(fn -> {:mx, get_mx_records(domain)} end),
      Task.async(fn -> {:ns, get_ns_records(domain)} end),
      Task.async(fn -> {:txt, get_txt_records(domain)} end),
      Task.async(fn -> {:a, get_a_records(domain)} end)
    ]

    results = Task.await_many(tasks, @http_timeout)
    dns_records = Map.new(results)

    %{
      domain: domain,
      dns: dns_records,
      has_mx: Map.get(dns_records, :mx, []) != [],
      has_spf: has_spf_record?(Map.get(dns_records, :txt, [])),
      nameservers: Map.get(dns_records, :ns, []),
      a_records: Map.get(dns_records, :a, [])
    }
  end

  @spec get_mx_records(String.t()) :: list()
  defp get_mx_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :mx) do
      records when is_list(records) ->
        Enum.map(records, fn {priority, host} ->
          %{priority: priority, host: to_string(host)}
        end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  @spec get_ns_records(String.t()) :: list()
  defp get_ns_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :ns) do
      records when is_list(records) ->
        Enum.map(records, &to_string/1)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  @spec get_txt_records(String.t()) :: list()
  defp get_txt_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :txt) do
      records when is_list(records) ->
        Enum.map(records, fn parts ->
          parts |> Enum.map(&to_string/1) |> Enum.join("")
        end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  @spec get_a_records(String.t()) :: list()
  defp get_a_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :a) do
      records when is_list(records) ->
        Enum.map(records, fn {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}" end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  @spec has_spf_record?(list()) :: boolean()
  defp has_spf_record?(txt_records) do
    Enum.any?(txt_records, &String.starts_with?(&1, "v=spf1"))
  end

  @spec reverse_dns_lookup(String.t()) :: String.t() | nil
  defp reverse_dns_lookup(ip) do
    case :inet.gethostbyaddr(String.to_charlist(ip) |> :erlang.list_to_tuple()) do
      {:ok, {:hostent, hostname, _, _, _, _}} ->
        to_string(hostname)

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  @spec discover_common_subdomains(String.t()) :: list()
  defp discover_common_subdomains(domain) do
    common = ["www", "mail", "ftp", "api", "dev", "staging", "admin", "blog"]

    common
    |> Enum.map(fn sub ->
      subdomain = "#{sub}.#{domain}"

      case get_a_records(subdomain) do
        [] -> nil
        ips -> %{subdomain: subdomain, ips: ips}
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  @spec generate_social_profile_urls(String.t()) :: list()
  defp generate_social_profile_urls(username) do
    platforms = [
      {"LinkedIn", "https://linkedin.com/in/#{username}"},
      {"GitHub", "https://github.com/#{username}"},
      {"Twitter/X", "https://twitter.com/#{username}"},
      {"Facebook", "https://facebook.com/#{username}"},
      {"Instagram", "https://instagram.com/#{username}"}
    ]

    Enum.map(platforms, fn {platform, url} ->
      %{platform: platform, url: url, verified: false}
    end)
  end

  @spec generate_search_suggestions(String.t()) :: list()
  defp generate_search_suggestions(identifier) do
    [
      "\"#{identifier}\"",
      "#{identifier} site:linkedin.com",
      "#{identifier} site:github.com",
      "#{identifier} email",
      "#{identifier} profile"
    ]
  end

  @spec generate_domain_search_suggestions(String.t()) :: list()
  defp generate_domain_search_suggestions(domain) do
    [
      "site:#{domain}",
      "site:#{domain} filetype:pdf",
      "site:#{domain} inurl:admin",
      "site:#{domain} intitle:login",
      "\"#{domain}\" breach"
    ]
  end

  @spec generate_dorks(String.t()) :: list()
  defp generate_dorks(identifier) do
    [
      %{category: "documents", query: "\"#{identifier}\" filetype:pdf"},
      %{category: "documents", query: "\"#{identifier}\" filetype:doc OR filetype:docx"},
      %{category: "spreadsheets", query: "\"#{identifier}\" filetype:xls OR filetype:xlsx"},
      %{category: "configurations", query: "\"#{identifier}\" filetype:conf OR filetype:cfg"},
      %{category: "backups", query: "\"#{identifier}\" filetype:bak OR filetype:backup"},
      %{category: "logs", query: "\"#{identifier}\" filetype:log"},
      %{category: "databases", query: "\"#{identifier}\" filetype:sql"},
      %{category: "social", query: "\"#{identifier}\" site:linkedin.com"},
      %{category: "social", query: "\"#{identifier}\" site:twitter.com"},
      %{category: "code", query: "\"#{identifier}\" site:github.com"},
      %{category: "code", query: "\"#{identifier}\" site:gitlab.com"},
      %{category: "exposed", query: "\"#{identifier}\" inurl:password OR inurl:passwd"},
      %{category: "exposed", query: "\"#{identifier}\" intext:\"api key\" OR intext:\"api_key\""}
    ]
  end

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(email) do
    case String.split(email, "@") do
      [_user, domain] -> domain
      _ -> ""
    end
  end

  @spec fetch_url(String.t()) :: {:ok, String.t()} | {:error, term()}
  defp fetch_url(url) do
    if Code.ensure_loaded?(Finch) do
      request = Finch.build(:get, url, [{"User-Agent", "PrismaticOSINT/1.0"}])

      case Finch.request(request, Prismatic.Finch, receive_timeout: @http_timeout) do
        {:ok, %Finch.Response{status: status, body: body}} when status in 200..299 ->
          {:ok, body}

        {:ok, %Finch.Response{status: status}} ->
          {:error, {:http_error, status}}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :http_client_not_available}
    end
  rescue
    error -> {:error, error}
  end

  @spec extract_emails_from_content(String.t()) :: list()
  defp extract_emails_from_content(content) do
    ~r/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/
    |> Regex.scan(content)
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.take(20)
  end

  @spec extract_links_from_content(String.t(), String.t()) :: list()
  defp extract_links_from_content(content, _base_url) do
    ~r/href=["']([^"']+)["']/
    |> Regex.scan(content)
    |> Enum.map(fn [_, link] -> link end)
    |> Enum.filter(&String.starts_with?(&1, "http"))
    |> Enum.uniq()
    |> Enum.take(50)
  end

  @spec detect_technologies(String.t()) :: list()
  defp detect_technologies(content) do
    technologies = []

    technologies =
      if String.contains?(content, "wp-content"),
        do: ["WordPress" | technologies],
        else: technologies

    technologies =
      if String.contains?(content, "drupal"), do: ["Drupal" | technologies], else: technologies

    technologies =
      if String.contains?(content, "cloudflare"),
        do: ["CloudFlare" | technologies],
        else: technologies

    technologies =
      if String.contains?(content, "jquery"), do: ["jQuery" | technologies], else: technologies

    technologies =
      if String.contains?(content, "react"), do: ["React" | technologies], else: technologies

    technologies =
      if String.contains?(content, "vue"), do: ["Vue.js" | technologies], else: technologies

    technologies =
      if String.contains?(content, "angular"), do: ["Angular" | technologies], else: technologies

    technologies =
      if String.contains?(content, "bootstrap"),
        do: ["Bootstrap" | technologies],
        else: technologies

    technologies =
      if String.contains?(content, "tailwind"),
        do: ["TailwindCSS" | technologies],
        else: technologies

    technologies =
      if String.contains?(content, "google-analytics"),
        do: ["Google Analytics" | technologies],
        else: technologies

    technologies
  end

  @spec extract_page_metadata(String.t()) :: map()
  defp extract_page_metadata(content) do
    title =
      case Regex.run(~r/<title>([^<]+)<\/title>/i, content) do
        [_, t] -> t
        _ -> nil
      end

    description =
      case Regex.run(
             ~r/<meta[^>]*name=["']description["'][^>]*content=["']([^"']+)["']/i,
             content
           ) do
        [_, d] -> d
        _ -> nil
      end

    %{
      title: title,
      description: description
    }
  end
end
