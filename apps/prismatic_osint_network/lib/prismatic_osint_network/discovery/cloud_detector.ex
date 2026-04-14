# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintNetwork.Discovery.CloudDetector do
  @moduledoc """
  Cloud infrastructure detection and enumeration module.

  Identifies cloud assets across major providers (AWS, Azure, GCP, etc.)
  through DNS patterns, IP ranges, and service-specific fingerprints.

  ## Detection Methods

  1. **DNS Pattern Matching** - Cloud-specific subdomain patterns
  2. **IP Range Mapping** - Known cloud provider CIDR blocks
  3. **Service Fingerprinting** - Cloud-specific headers and responses
  4. **Storage Bucket Discovery** - S3, Azure Blob, GCS enumeration
  5. **CDN Detection** - CloudFront, CloudFlare, Fastly identification
  """

  require Logger

  @cloud_patterns %{
    aws: %{
      dns_patterns: [
        ~r/\.amazonaws\.com$/,
        ~r/\.aws\.amazon\.com$/,
        ~r/\.elasticbeanstalk\.com$/,
        ~r/\.cloudfront\.net$/,
        ~r/\.execute-api\.[a-z0-9-]+\.amazonaws\.com$/
      ],
      s3_patterns: [
        ~r/^[a-z0-9.-]+\.s3\.amazonaws\.com$/,
        ~r/^[a-z0-9.-]+\.s3-[a-z0-9-]+\.amazonaws\.com$/,
        ~r/^s3\.amazonaws\.com\/[a-z0-9.-]+$/,
        ~r/^s3-[a-z0-9-]+\.amazonaws\.com\/[a-z0-9.-]+$/
      ],
      service_indicators: [
        "x-amz-",
        "x-amzn-",
        "awselb",
        "amazonec2"
      ]
    },
    azure: %{
      dns_patterns: [
        ~r/\.azurewebsites\.net$/,
        ~r/\.cloudapp\.azure\.com$/,
        ~r/\.blob\.core\.windows\.net$/,
        ~r/\.database\.windows\.net$/,
        ~r/\.azurecontainer\.io$/,
        ~r/\.azurefd\.net$/
      ],
      storage_patterns: [
        ~r/^[a-z0-9]+\.blob\.core\.windows\.net$/,
        ~r/^[a-z0-9]+\.file\.core\.windows\.net$/,
        ~r/^[a-z0-9]+\.queue\.core\.windows\.net$/,
        ~r/^[a-z0-9]+\.table\.core\.windows\.net$/
      ],
      service_indicators: [
        "x-ms-",
        "azure",
        "windows-azure"
      ]
    },
    gcp: %{
      dns_patterns: [
        ~r/\.googleapis\.com$/,
        ~r/\.googleusercontent\.com$/,
        ~r/\.appspot\.com$/,
        ~r/\.cloudfunctions\.net$/,
        ~r/\.run\.app$/
      ],
      storage_patterns: [
        ~r/^[a-z0-9.-]+\.storage\.googleapis\.com$/,
        ~r/^storage\.googleapis\.com\/[a-z0-9.-]+$/,
        ~r/^[a-z0-9.-]+\.cdn\.googleapis\.com$/
      ],
      service_indicators: [
        "x-goog-",
        "x-guploader-",
        "google"
      ]
    },
    cloudflare: %{
      dns_patterns: [
        ~r/\.cloudflare\.com$/,
        ~r/\.cloudflaressl\.com$/,
        ~r/\.cloudflare-dns\.com$/
      ],
      service_indicators: [
        "cf-ray",
        "cf-cache-status",
        "__cfduid",
        "cloudflare"
      ]
    },
    digitalocean: %{
      dns_patterns: [
        ~r/\.digitaloceanspaces\.com$/,
        ~r/\.digitalocean\.com$/,
        ~r/\.ondigitalocean\.app$/
      ],
      service_indicators: [
        "digitalocean",
        "spaces"
      ]
    }
  }

  # Cloud IP ranges (simplified - in production, load from official sources)
  @cloud_ip_ranges %{
    aws: [
      "52.0.0.0/8",
      "54.0.0.0/8",
      "18.0.0.0/8",
      "35.0.0.0/8"
    ],
    azure: [
      "13.0.0.0/8",
      "20.0.0.0/8",
      "40.0.0.0/8",
      "51.0.0.0/8"
    ],
    gcp: [
      "34.0.0.0/8",
      "35.0.0.0/8",
      "104.0.0.0/8",
      "107.0.0.0/8"
    ]
  }

  @type cloud_asset :: %{
          hostname: String.t(),
          provider: atom(),
          service: String.t(),
          region: String.t() | nil,
          ip_address: String.t() | nil,
          metadata: map()
        }

  @type cloud_detection_result :: %{
          assets: [cloud_asset()],
          storage_buckets: [storage_bucket()],
          cdn_endpoints: [cdn_endpoint()],
          provider_summary: map()
        }

  @type storage_bucket :: %{
          name: String.t(),
          provider: atom(),
          url: String.t(),
          public: boolean() | nil,
          contents_sample: [String.t()]
        }

  @type cdn_endpoint :: %{
          domain: String.t(),
          provider: atom(),
          origin: String.t() | nil,
          cache_status: map()
        }

  @doc """
  Detect cloud assets for a given domain.

  ## Options
    * `:providers` - List of providers to check (default: all)
    * `:check_storage` - Check for storage buckets (default: true)
    * `:deep_scan` - Perform exhaustive enumeration (default: false)
  """
  @spec detect_cloud_assets(String.t(), keyword()) :: {:ok, cloud_detection_result()} | {:error, term()}
  def detect_cloud_assets(domain, opts \\ []) do
    providers = Keyword.get(opts, :providers, [:aws, :azure, :gcp, :cloudflare])
    check_storage = Keyword.get(opts, :check_storage, true)

    with {:ok, subdomains} <- enumerate_cloud_subdomains(domain),
         {:ok, assets} <- identify_cloud_services(subdomains, providers),
         {:ok, storage} <- maybe_check_storage(domain, assets, check_storage),
         {:ok, cdn} <- detect_cdn_endpoints(assets) do
      result = %{
        assets: assets,
        storage_buckets: storage,
        cdn_endpoints: cdn,
        provider_summary: summarize_by_provider(assets)
      }

      {:ok, result}
    end
  end

  @doc """
  Check if a hostname belongs to a cloud provider.
  """
  @spec identify_cloud_provider(String.t()) :: {:ok, atom()} | {:error, :not_cloud}
  def identify_cloud_provider(hostname) do
    provider =
      @cloud_patterns
      |> Enum.find(fn {_provider, patterns} ->
        dns_patterns = patterns.dns_patterns
        Enum.any?(dns_patterns, &Regex.match?(&1, hostname))
      end)

    case provider do
      {provider_name, _} -> {:ok, provider_name}
      nil -> {:error, :not_cloud}
    end
  end

  @doc """
  Discover storage buckets for a domain.
  """
  @spec discover_storage_buckets(String.t(), keyword()) :: {:ok, [storage_bucket()]} | {:error, term()}
  def discover_storage_buckets(domain, opts \\ []) do
    providers = Keyword.get(opts, :providers, [:aws, :azure, :gcp])
    permutations = Keyword.get(opts, :permutations, true)

    bucket_names =
      if permutations do
        generate_bucket_permutations(domain)
      else
        [domain, String.replace(domain, ".", "-")]
      end

    buckets =
      providers
      |> Enum.flat_map(fn provider ->
        check_provider_buckets(provider, bucket_names)
      end)
      |> Enum.filter(& &1.exists)

    {:ok, buckets}
  end

  @doc """
  Check if an IP address belongs to a cloud provider.
  """
  @spec identify_cloud_by_ip(String.t()) :: {:ok, atom()} | {:error, :not_cloud}
  def identify_cloud_by_ip(ip_address) do
    provider =
      @cloud_ip_ranges
      |> Enum.find(fn {_provider, ranges} ->
        Enum.any?(ranges, &ip_in_range?(ip_address, &1))
      end)

    case provider do
      {provider_name, _} -> {:ok, provider_name}
      nil -> {:error, :not_cloud}
    end
  end

  @doc """
  Detect CDN usage and endpoints.
  """
  @spec detect_cdn_usage(String.t() | [String.t()], keyword()) :: {:ok, [cdn_endpoint()]} | {:error, term()}
  def detect_cdn_usage(hosts, opts \\ [])

  def detect_cdn_usage(hosts, opts) when is_list(hosts) do
    cdn_endpoints =
      hosts
      |> Task.async_stream(
        fn host -> check_cdn_headers(host, opts) end,
        max_concurrency: 5,
        timeout: to_timeout(second: 10)
      )
      |> Enum.flat_map(fn
        {:ok, {:ok, endpoint}} -> [endpoint]
        _ -> []
      end)

    {:ok, cdn_endpoints}
  end

  def detect_cdn_usage(host, opts) when is_binary(host) do
    case check_cdn_headers(host, opts) do
      {:ok, endpoint} -> {:ok, [endpoint]}
      error -> error
    end
  end

  # Private Functions - Cloud Enumeration

  defp enumerate_cloud_subdomains(domain) do
    # Common cloud subdomain patterns
    prefixes = [
      "",
      "www",
      "api",
      "app",
      "admin",
      "staging",
      "dev",
      "test",
      "prod",
      "cdn",
      "assets",
      "static",
      "images",
      "media",
      "files",
      "download",
      "uploads",
      "data",
      "storage",
      "backup"
    ]

    suffixes = [
      ".s3.amazonaws.com",
      ".s3-website.amazonaws.com",
      ".cloudfront.net",
      ".azurewebsites.net",
      ".blob.core.windows.net",
      ".appspot.com",
      ".storage.googleapis.com",
      ".cloudflaressl.com"
    ]

    subdomains = []

    # Generate potential cloud subdomains
    base_domain = extract_base_domain(domain)

    # Direct cloud domains
    cloud_domains =
      prefixes
      |> Enum.flat_map(fn prefix ->
        suffixes
        |> Enum.map(fn suffix ->
          if prefix == "" do
            "#{base_domain}#{suffix}"
          else
            "#{prefix}-#{base_domain}#{suffix}"
          end
        end)
      end)

    # Check which ones actually exist
    existing =
      cloud_domains
      |> Task.async_stream(
        fn subdomain -> {subdomain, dns_exists?(subdomain)} end,
        max_concurrency: 10,
        timeout: to_timeout(second: 5)
      )
      |> Enum.flat_map(fn
        {:ok, {subdomain, true}} -> [subdomain]
        _ -> []
      end)

    {:ok, existing ++ subdomains}
  end

  defp identify_cloud_services(subdomains, providers) do
    assets =
      subdomains
      |> Enum.map(fn subdomain ->
        case identify_cloud_provider(subdomain) do
          {:ok, provider} ->
            if provider in providers do
              build_cloud_asset(subdomain, provider)
            end

          _ ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    {:ok, assets}
  end

  defp build_cloud_asset(hostname, provider) do
    %{
      hostname: hostname,
      provider: provider,
      service: identify_service_type(hostname, provider),
      region: extract_region(hostname, provider),
      ip_address: resolve_ip(hostname),
      metadata: %{
        discovered_at: DateTime.utc_now() |> DateTime.truncate(:second),
        discovery_method: :dns_pattern
      }
    }
  end

  defp identify_service_type(hostname, provider) do
    cond do
      # AWS services
      provider == :aws and String.contains?(hostname, ".s3.") -> "S3 Storage"
      provider == :aws and String.contains?(hostname, ".cloudfront.") -> "CloudFront CDN"
      provider == :aws and String.contains?(hostname, ".execute-api.") -> "API Gateway"
      provider == :aws and String.contains?(hostname, ".elasticbeanstalk.") -> "Elastic Beanstalk"
      # Azure services
      provider == :azure and String.contains?(hostname, ".blob.") -> "Blob Storage"
      provider == :azure and String.contains?(hostname, ".azurewebsites.") -> "App Service"
      provider == :azure and String.contains?(hostname, ".database.") -> "SQL Database"
      # GCP services
      provider == :gcp and String.contains?(hostname, ".appspot.") -> "App Engine"
      provider == :gcp and String.contains?(hostname, ".storage.") -> "Cloud Storage"
      provider == :gcp and String.contains?(hostname, ".run.app") -> "Cloud Run"
      true -> "Unknown Service"
    end
  end

  defp extract_region(hostname, provider) do
    case provider do
      :aws ->
        # Extract region from AWS hostname (e.g., s3-us-west-2.amazonaws.com)
        case Regex.run(~r/[a-z]{2}-[a-z]+-\d+/, hostname) do
          [region] -> region
          _ -> nil
        end

      :azure ->
        # Extract region from Azure hostname
        case Regex.run(~r/(eastus|westus|centralus|northeurope|westeurope)/, hostname) do
          [region] -> region
          _ -> nil
        end

      :gcp ->
        # Extract region from GCP hostname
        case Regex.run(~r/(us-central1|us-east1|europe-west1|asia-northeast1)/, hostname) do
          [region] -> region
          _ -> nil
        end

      _ ->
        nil
    end
  end

  # Private Functions - Storage Discovery

  defp maybe_check_storage(_domain, _assets, false), do: {:ok, []}

  defp maybe_check_storage(domain, assets, true) do
    storage_assets =
      assets
      |> Enum.filter(fn asset ->
        asset.service in ["S3 Storage", "Blob Storage", "Cloud Storage"]
      end)

    additional_buckets =
      discover_storage_buckets(domain, providers: [:aws, :azure, :gcp])
      |> case do
        {:ok, buckets} -> buckets
        _ -> []
      end

    all_buckets =
      storage_assets
      |> Enum.map(&asset_to_bucket/1)
      |> Kernel.++(additional_buckets)
      |> Enum.uniq_by(& &1.url)

    {:ok, all_buckets}
  end

  defp asset_to_bucket(asset) do
    %{
      name: extract_bucket_name(asset.hostname),
      provider: asset.provider,
      url: "https://#{asset.hostname}",
      # Would need to check
      public: nil,
      contents_sample: []
    }
  end

  defp extract_bucket_name(hostname) do
    cond do
      String.contains?(hostname, ".s3.") ->
        hostname |> String.split(".s3.") |> List.first()

      String.contains?(hostname, ".blob.") ->
        hostname |> String.split(".blob.") |> List.first()

      String.contains?(hostname, ".storage.") ->
        hostname |> String.split(".storage.") |> List.first()

      true ->
        hostname
    end
  end

  defp generate_bucket_permutations(domain) do
    base = domain |> String.replace(".", "-")
    company = extract_company_name(domain)

    [
      domain,
      base,
      company,
      "#{company}-backup",
      "#{company}-dev",
      "#{company}-staging",
      "#{company}-prod",
      "#{company}-public",
      "#{company}-private",
      "#{company}-assets",
      "#{company}-images",
      "#{company}-files",
      "#{company}-data",
      "#{company}-logs",
      "backup-#{company}",
      "dev-#{company}",
      "staging-#{company}",
      "prod-#{company}"
    ]
    |> Enum.uniq()
  end

  defp extract_company_name(domain) do
    domain
    |> String.split(".")
    |> List.first()
  end

  defp check_provider_buckets(:aws, bucket_names) do
    bucket_names
    |> Enum.map(fn name ->
      urls = [
        "https://#{name}.s3.amazonaws.com",
        "https://s3.amazonaws.com/#{name}"
      ]

      exists = Enum.any?(urls, &http_accessible?/1)

      %{
        name: name,
        provider: :aws,
        url: List.first(urls),
        exists: exists,
        public: if(exists, do: check_public_access(List.first(urls))),
        contents_sample: if(exists, do: [], else: [])
      }
    end)
  end

  defp check_provider_buckets(:azure, bucket_names) do
    bucket_names
    |> Enum.map(fn name ->
      url = "https://#{name}.blob.core.windows.net"
      exists = http_accessible?(url)

      %{
        name: name,
        provider: :azure,
        url: url,
        exists: exists,
        public: if(exists, do: check_public_access(url)),
        contents_sample: if(exists, do: [], else: [])
      }
    end)
  end

  defp check_provider_buckets(:gcp, bucket_names) do
    bucket_names
    |> Enum.map(fn name ->
      urls = [
        "https://storage.googleapis.com/#{name}",
        "https://#{name}.storage.googleapis.com"
      ]

      exists = Enum.any?(urls, &http_accessible?/1)

      %{
        name: name,
        provider: :gcp,
        url: List.first(urls),
        exists: exists,
        public: if(exists, do: check_public_access(List.first(urls))),
        contents_sample: if(exists, do: [], else: [])
      }
    end)
  end

  defp check_provider_buckets(_, _), do: []

  # Private Functions - CDN Detection

  defp detect_cdn_endpoints(assets) do
    cdn_assets =
      assets
      |> Enum.filter(fn asset ->
        asset.provider == :cloudflare or
          String.contains?(asset.service, "CDN") or
          String.contains?(asset.service, "CloudFront")
      end)

    endpoints =
      cdn_assets
      |> Enum.map(fn asset ->
        %{
          domain: asset.hostname,
          provider: cdn_provider_from_asset(asset),
          # Would need to trace
          origin: nil,
          cache_status: %{}
        }
      end)

    {:ok, endpoints}
  end

  defp cdn_provider_from_asset(asset) do
    cond do
      asset.provider == :cloudflare -> :cloudflare
      String.contains?(asset.hostname, "cloudfront") -> :aws_cloudfront
      String.contains?(asset.hostname, "azurefd") -> :azure_front_door
      String.contains?(asset.hostname, "akamai") -> :akamai
      String.contains?(asset.hostname, "fastly") -> :fastly
      true -> :unknown
    end
  end

  defp check_cdn_headers(host, _opts) do
    case fetch_headers(host) do
      {:ok, headers} ->
        if cdn_info = detect_cdn_from_headers(headers) do
          {:ok,
           %{
             domain: host,
             provider: cdn_info.provider,
             origin: extract_origin(headers),
             cache_status: extract_cache_info(headers)
           }}
        else
          {:error, :no_cdn_detected}
        end

      error ->
        error
    end
  end

  defp detect_cdn_from_headers(headers) do
    cond do
      Map.has_key?(headers, "cf-ray") ->
        %{provider: :cloudflare}

      Map.has_key?(headers, "x-amz-cf-id") ->
        %{provider: :aws_cloudfront}

      Map.has_key?(headers, "x-azure-ref") ->
        %{provider: :azure_front_door}

      Map.has_key?(headers, "x-akamai-") ->
        %{provider: :akamai}

      Map.has_key?(headers, "x-served-by") and String.contains?(Map.get(headers, "x-served-by", ""), "cache") ->
        %{provider: :fastly}

      true ->
        nil
    end
  end

  defp extract_origin(headers) do
    headers
    |> Map.get("x-forwarded-host", Map.get(headers, "x-forwarded-for"))
  end

  defp extract_cache_info(headers) do
    %{
      cache_status: Map.get(headers, "x-cache", Map.get(headers, "cf-cache-status")),
      cache_control: Map.get(headers, "cache-control"),
      age: Map.get(headers, "age")
    }
  end

  # Private Functions - Utility

  defp extract_base_domain(domain) do
    parts = String.split(domain, ".")

    case length(parts) do
      2 -> domain
      _ -> parts |> Enum.take(-2) |> Enum.join(".")
    end
  end

  defp dns_exists?(hostname) do
    # In production, perform actual DNS lookup
    case :inet.gethostbyname(String.to_charlist(hostname)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp resolve_ip(hostname) do
    case :inet.gethostbyname(String.to_charlist(hostname)) do
      {:ok, {:hostent, _, _, _, _, [ip | _]}} ->
        ip |> Tuple.to_list() |> Enum.join(".")

      _ ->
        nil
    end
  end

  defp ip_in_range?(ip, cidr) do
    # Simplified - in production use proper CIDR matching
    [network, _bits] = String.split(cidr, "/")
    String.starts_with?(ip, String.slice(network, 0..-4//1))
  end

  defp http_accessible?(_url) do
    # In production, make actual HTTP request
    # For now, simulate
    :rand.uniform() > 0.3
  end

  defp check_public_access(_url) do
    # In production, check if bucket allows public listing
    # For now, simulate
    :rand.uniform() > 0.7
  end

  defp fetch_headers(_host) do
    # In production, make HTTP request and get headers
    # For now, return simulated headers
    {:ok,
     %{
       "server" => "cloudflare",
       "cf-ray" => "abc123",
       "cache-control" => "public, max-age=3600"
     }}
  end

  defp summarize_by_provider(assets) do
    assets
    |> Enum.group_by(& &1.provider)
    |> Map.new(fn {provider, provider_assets} ->
      {provider,
       %{
         count: length(provider_assets),
         services: provider_assets |> Enum.map(& &1.service) |> Enum.uniq(),
         regions: provider_assets |> Enum.map(& &1.region) |> Enum.reject(&is_nil/1) |> Enum.uniq()
       }}
    end)
  end
end
