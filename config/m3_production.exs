import Config

# ================================================================
# M3 OSINT CONNECTORS II - PRODUCTION RUNTIME CONFIGURATION
# ================================================================
# Production-grade configuration for M3 OSINT infrastructure
#
# This configuration is loaded in production via runtime.exs
# All values read from environment variables for security
#
# DEPLOYMENT STATUS: Phase A.1 Complete
# LAST UPDATED: 2025-11-14
# ================================================================

alias Prismatic.M3.Finch

if config_env() == :prod do
  # ================================================================
  # MEILISEARCH CONFIGURATION
  # ================================================================

  config :prismatic, Finch,
    name: Finch,
    pools: %{
      # Default pool for general HTTP requests
      :default => [
        size: String.to_integer(System.get_env("M3_HTTP_POOL_SIZE") || "100"),
        count: 4
      ]
    }

  config :prismatic, Prismatic.HtmlExtract.Extractor,
    # Extraction mode
    mode: "HTML_EXTRACT_MODE" |> System.get_env("full") |> String.to_atom(),

    # Feature flags
    clean_text: System.get_env("HTML_EXTRACT_CLEAN_TEXT", "true") == "true",
    extract_metadata: System.get_env("HTML_EXTRACT_METADATA", "true") == "true",
    extract_links: System.get_env("HTML_EXTRACT_LINKS", "true") == "true",
    extract_images: System.get_env("HTML_EXTRACT_IMAGES", "true") == "true",
    extract_tables: System.get_env("HTML_EXTRACT_TABLES", "true") == "true",
    remove_scripts: System.get_env("HTML_EXTRACT_REMOVE_SCRIPTS", "true") == "true",

    # Language and readability
    language_detection: System.get_env("HTML_EXTRACT_LANGUAGE_DETECTION", "true") == "true",
    readability: System.get_env("HTML_EXTRACT_READABILITY", "true") == "true"

  config :prismatic, Prismatic.WebCrawl.MicroCrawler,
    # Domain scope enforcement
    domain_scope: "MICRO_CRAWLER_DOMAIN_SCOPE" |> System.get_env("same_domain") |> String.to_atom(),

    # Concurrent crawling limits
    max_concurrent: String.to_integer(System.get_env("MICRO_CRAWLER_MAX_CONCURRENT") || "20"),
    max_pages_per_domain: String.to_integer(System.get_env("MICRO_CRAWLER_MAX_PAGES_PER_DOMAIN") || "100"),

    # Timeout configuration
    timeout_per_page: String.to_integer(System.get_env("MICRO_CRAWLER_TIMEOUT_PER_PAGE") || "45000"),

    # Content extraction settings
    include_external_links: System.get_env("MICRO_CRAWLER_INCLUDE_EXTERNAL_LINKS", "true") == "true",
    # ================================================================
    # WEB FETCHER CONFIGURATION
    # ================================================================
    # Redirect handling
    content_extraction: "MICRO_CRAWLER_CONTENT_EXTRACTION" |> System.get_env("full") |> String.to_atom(),
    follow_redirects: System.get_env("MICRO_CRAWLER_FOLLOW_REDIRECTS", "true") == "true",
    max_redirects: String.to_integer(System.get_env("MICRO_CRAWLER_MAX_REDIRECTS") || "5"),

    # Gray zone operations
    respect_noindex: System.get_env("MICRO_CRAWLER_RESPECT_NOINDEX", "false") == "true",
    gray_zone_ssl: System.get_env("MICRO_CRAWLER_GRAY_ZONE_SSL", "false") == "true"

  config :prismatic, Prismatic.WebCrawl.SearchQuery,
    # Pagination limits
    default_limit: String.to_integer(System.get_env("SEARCH_QUERY_DEFAULT_LIMIT") || "50"),
    max_limit: String.to_integer(System.get_env("SEARCH_QUERY_MAX_LIMIT") || "1000"),
    page_size: String.to_integer(System.get_env("SEARCH_QUERY_PAGE_SIZE") || "25"),

    # Search features
    enable_highlighting: System.get_env("SEARCH_QUERY_ENABLE_HIGHLIGHTING", "true") == "true",
    fuzzy_matching: System.get_env("SEARCH_QUERY_FUZZY_MATCHING", "true") == "true",
    enable_facets: System.get_env("SEARCH_QUERY_ENABLE_FACETS", "true") == "true"

  config :prismatic, Prismatic.WebCrawl.WebDocument,
    # Content hashing for deduplication
    enable_hashing: System.get_env("WEB_DOCUMENT_ENABLE_HASHING", "true") == "true",

    # Auto-indexing in Meilisearch
    auto_index: System.get_env("WEB_DOCUMENT_AUTO_INDEX", "true") == "true",

    # Retention policy (days, 0 = disabled)
    retention_days: String.to_integer(System.get_env("WEB_DOCUMENT_RETENTION_DAYS") || "365"),

    # Compression
    enable_compression: System.get_env("WEB_DOCUMENT_ENABLE_COMPRESSION", "true") == "true"

  config :prismatic, Prismatic.WebFetch.Fetcher,
    # Rate limiting
    requests_per_second: String.to_integer(System.get_env("WEB_FETCH_REQUESTS_PER_SECOND") || "10"),
    burst_capacity: String.to_integer(System.get_env("WEB_FETCH_BURST_CAPACITY") || "100"),

    # Request settings
    default_timeout: String.to_integer(System.get_env("WEB_FETCH_DEFAULT_TIMEOUT") || "30000"),
    max_retries: String.to_integer(System.get_env("WEB_FETCH_MAX_RETRIES") || "3"),
    retry_base_delay: String.to_integer(System.get_env("WEB_FETCH_RETRY_BASE_DELAY") || "1000"),
    # ================================================================
    # MICRO CRAWLER CONFIGURATION
    # ================================================================
    # User agents for rotation
    max_retry_delay: String.to_integer(System.get_env("WEB_FETCH_MAX_RETRY_DELAY") || "30000"),
    user_agents:
      (case System.get_env("WEB_FETCH_USER_AGENTS") do
         nil ->
           [
             "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36",
             "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Safari/605.1.15",
             "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36"
           ]

         agents ->
           String.split(agents, ",")
       end),

    # Deduplication
    enable_deduplication: System.get_env("WEB_FETCH_ENABLE_DEDUPLICATION", "true") == "true",
    dedup_cache_ttl: String.to_integer(System.get_env("WEB_FETCH_DEDUP_CACHE_TTL") || "3600000"),

    # SSL verification (MUST be true in production)
    ssl_verify: System.get_env("WEB_FETCH_SSL_VERIFY", "true") == "true",

    # Proxy configuration (optional)
    proxy_url: System.get_env("WEB_FETCH_PROXY_URL"),
    proxy_auth: System.get_env("WEB_FETCH_PROXY_AUTH")

  config :prismatic, :m3_gray_zone,
    # Robots.txt compliance (disabled for gray zone ops)
    respect_robots_txt: System.get_env("M3_RESPECT_ROBOTS_TXT", "false") == "true",

    # ================================================================
    # HTML EXTRACTOR CONFIGURATION

    # Politeness delays (milliseconds, 0 = aggressive)
    # ================================================================

    politeness_delay: String.to_integer(System.get_env("M3_POLITENESS_DELAY") || "0"),

    # Crawl depth (hard-coded to 1 in MicroCrawler)
    max_crawl_depth: 1,

    # Domain filtering
    domain_blacklist:
      (case System.get_env("M3_DOMAIN_BLACKLIST") do
         nil -> []
         blacklist -> String.split(blacklist, ",")
       end),

    # Content type whitelist
    content_type_whitelist:
      (case System.get_env("M3_CONTENT_TYPE_WHITELIST") do
         nil -> ["text/html", "application/xhtml+xml", "text/plain"]
         types -> String.split(types, ",")
       end)

  config :prismatic, :m3_production,
    # ================================================================
    # WEB DOCUMENT STORAGE CONFIGURATION
    # ================================================================
    production_mode: System.get_env("M3_PRODUCTION_MODE", "true") == "true",

    # Connection pool sizes
    http_pool_size: String.to_integer(System.get_env("M3_HTTP_POOL_SIZE") || "100"),
    db_pool_size: String.to_integer(System.get_env("M3_DB_POOL_SIZE") || "20"),

    # Resource limits
    crawler_memory_limit_mb: String.to_integer(System.get_env("M3_CRAWLER_MEMORY_LIMIT") || "512"),
    request_queue_limit: String.to_integer(System.get_env("M3_REQUEST_QUEUE_LIMIT") || "10000")

  config :prismatic, :m3_telemetry,
    enabled: System.get_env("M3_TELEMETRY_ENABLED", "true") == "true",
    export_interval: String.to_integer(System.get_env("M3_TELEMETRY_EXPORT_INTERVAL") || "60"),
    detailed_logging: System.get_env("M3_DETAILED_LOGGING", "false") == "true",
    performance_monitoring: System.get_env("M3_PERFORMANCE_MONITORING", "true") == "true",

    # Alert thresholds
    alert_thresholds: %{
      error_rate_percent: String.to_float(System.get_env("M3_ERROR_RATE_THRESHOLD") || "5.0"),
      response_time_p95_ms: String.to_integer(System.get_env("M3_RESPONSE_TIME_P95_THRESHOLD") || "5000"),
      # ================================================================
      # SEARCH QUERY CONFIGURATION
      # ================================================================
      # Retry configuration for production resilience
      queue_depth: String.to_integer(System.get_env("M3_QUEUE_DEPTH_THRESHOLD") || "1000")
    }

  config :prismatic, :meilisearch,
    url: System.get_env("MEILISEARCH_URL") || "http://localhost:7700",
    api_key: System.get_env("MEILISEARCH_API_KEY"),
    index: System.get_env("MEILISEARCH_WEB_DOCUMENTS_INDEX") || "web_documents_production",
    batch_size: String.to_integer(System.get_env("MEILISEARCH_BATCH_SIZE") || "2000"),
    timeout: String.to_integer(System.get_env("MEILISEARCH_TIMEOUT") || "45000"),
    max_retries: 3,
    retry_delay: 1000,
    # Index settings
    index_settings: %{
      ranking_rules: [
        "words",
        "typo",
        "proximity",
        "attribute",
        "sort",
        "exactness"
      ],
      # ================================================================
      # GRAY ZONE OPERATIONS CONFIGURATION
      # ================================================================
      searchable_attributes: [
        "title",
        "content",
        "summary",
        "url",
        "domain"
      ],
      filterable_attributes: [
        "domain",
        "crawl_timestamp",
        "status_code",
        "language"
      ],
      sortable_attributes: [
        "crawl_timestamp",
        "word_count",
        "status_code"
      ],
      distinct_attribute: "url_hash"
    }

  # ================================================================
  # TELEMETRY & MONITORING CONFIGURATION
  # ================================================================

  # ================================================================
  # PRODUCTION DEPLOYMENT SETTINGS
  # ================================================================

  # ================================================================
  # FINCH HTTP CLIENT POOLS (for M3 infrastructure)
  # ================================================================
end
