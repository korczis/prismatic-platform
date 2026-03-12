# API Transcendence Configuration - REAL-TIME INTELLIGENCE ENGINE
# Created: 2026-03-12 - Real-Time Intelligence Engine Transcendence
# Target: Sub-100ms response times across all 1000+ platform endpoints
# NMND Doctrine: NO MERCY, NO DOUBTS - Ultra-performance optimizations only
# NWB Doctrine: NO WAY BACK - Permanent real-time optimization solutions

import Config

# ============================================================================
# PHOENIX ENDPOINT TRANSCENDENCE - ULTRA-LOW LATENCY
# ============================================================================

# Real-time optimization for ALL Phoenix endpoints
config :prismatic_web, PrismaticWeb.Endpoint,
  # EXTREME WebSocket optimization for sub-50ms response
  live_view: [
    signing_salt: "yRbdc1FR_realtime",
    # Ultra-aggressive timeout for instant reconnection
    timeout: 30_000,
    # Memory-optimized lifecycle
    hibernation_timeout: 5_000,
    # Real-time diff computation
    diff_opts: [compress: true, max_size: 1_048_576]
  ],

  # QUANTUM WebSocket configuration
  socket: [
    websocket: [
      # Ultra-low latency WebSocket settings
      timeout: 30_000,              # 30s (was 60s)
      compress: true,               # Frame compression
      max_frame_size: 4_194_304,    # 4MB (was 16MB)
      # Sub-10ms ping for instant keepalive
      ping_interval: 10_000,        # 10s (was default)
      # Ultra-fast reconnection sequence
      reconnect_after_ms: [25, 50, 100, 200, 400], # Was [50, 100, 250, 500, 1000]
      # Memory optimization for socket processes
      fullsweep_after: 5,           # GC every 5 generations
      hibernate_after: 15_000       # Hibernate after 15s inactivity
    ],
    longpoll: [
      # Optimized long polling for fallback
      window_ms: 5_000,             # 5s (was 10s)
      pubsub_timeout_ms: 1_000      # 1s (was 2s)
    ]
  ],

  # APEX static asset serving optimization
  static: [
    # Hyper-aggressive caching for maximum performance
    versioned_cache_control: "public, max-age=31536000, immutable",
    # 4-hour cache for non-versioned (was 1 hour)
    etag_cache_control: "public, max-age=14400, must-revalidate",
    # Enable all compression
    gzip: true,
    brotli: true,
    # Memory-mapped file serving for large assets
    sendfile: true,
    # Pre-compressed asset serving
    serve_compressed: true
  ]

# REST API optimization for prismatic_api (port 4004)
config :prismatic_api, PrismaticApi.Endpoint,
  # Ultra-high throughput HTTP configuration
  http: [
    # Increased concurrent connections
    port: 4004,
    # Bandit adapter optimization
    thousand_island_options: [
      # Maximum concurrent connections
      max_connections: 4096,
      # Ultra-fast acceptance
      max_connections_retry_count: 3,
      max_connections_retry_wait: 100,
      # Memory-optimized socket options
      socket_options: [
        :binary,
        packet: :raw,
        active: false,
        reuseaddr: true,
        nodelay: true,
        backlog: 1024,
        # Optimized buffer sizes
        sndbuf: 65536,    # 64KB send buffer
        recbuf: 65536,    # 64KB receive buffer
        buffer: 65536     # 64KB general buffer
      ]
    ]
  ],

  # API response optimization
  json_encoder: Jason,
  json_decoder: Jason,
  # Ultra-fast request parsing
  parsers: [
    # Optimized parser configuration
    json: {Plug.Parsers.JSON, json_decoder: Jason},
    urlencoded: Plug.Parsers.URLENCODED,
    multipart: Plug.Parsers.MULTIPART
  ],
  # Request limits for performance
  max_request_length: 16_777_216   # 16MB (reduced from 50MB)

# ============================================================================
# PUBSUB TRANSCENDENCE - REAL-TIME MESSAGING
# ============================================================================

# Ultra-optimized PubSub for real-time intelligence streaming
config :prismatic, Prismatic.PubSub,
  # Phoenix.PubSub.PG2 adapter for maximum throughput
  adapter: Phoenix.PubSub.PG2,
  # Optimal pool size for real-time messaging
  pool_size: System.schedulers_online() * 2,
  # Memory-optimized message handling
  max_message_size: 1_048_576,     # 1MB max message (was unbounded)
  # Ultra-fast message delivery
  delivery_guarantee: :at_most_once, # No retries for speed
  # Connection optimization
  node_name: :"prismatic_realtime@127.0.0.1",
  # Cluster optimization for horizontal scaling
  cluster: [
    strategy: Cluster.Strategy.Epmd,
    config: [
      hosts: [:"prismatic_realtime@127.0.0.1"]
    ]
  ]

# Real-time intelligence topic configuration
config :prismatic,
  realtime_topics: %{
    # Critical intelligence channels with ultra-low latency
    "intelligence:critical" => %{
      buffer_size: 1000,
      flush_interval_ms: 10,       # 10ms flush for critical data
      compression: :lz4,           # Fast compression
      priority: :high
    },

    # API response streaming
    "api:responses" => %{
      buffer_size: 5000,
      flush_interval_ms: 25,       # 25ms for API responses
      compression: :gzip,
      priority: :high
    },

    # LiveView updates
    "liveview:updates" => %{
      buffer_size: 2000,
      flush_interval_ms: 50,       # 50ms for UI updates
      compression: :lz4,
      priority: :medium
    },

    # Background processing updates
    "background:progress" => %{
      buffer_size: 1000,
      flush_interval_ms: 100,      # 100ms for background updates
      compression: :gzip,
      priority: :low
    },

    # OSINT tool execution streaming
    "osint:execution" => %{
      buffer_size: 500,
      flush_interval_ms: 25,       # 25ms for OSINT updates
      compression: :lz4,
      priority: :high
    },

    # DD pipeline real-time updates
    "dd:pipeline" => %{
      buffer_size: 1000,
      flush_interval_ms: 100,      # 100ms for DD updates
      compression: :gzip,
      priority: :medium
    }
  }

# ============================================================================
# PHOENIX LIVEVIEW TRANSCENDENCE
# ============================================================================

# Real-time LiveView optimization for sub-100ms interactions
config :phoenix_live_view,
  # Disable expensive checks for performance
  enable_expensive_runtime_checks: false,

  # Memory-optimized LiveView processes
  live_view_opts: [
    # Ultra-fast mount and update cycles
    mount_timeout: 5_000,          # 5s mount timeout
    update_timeout: 1_000,         # 1s update timeout
    # Memory pressure handling
    max_assigns_size: 2_097_152,   # 2MB max assigns
    # Process optimization
    hibernate_after: 30_000,       # 30s hibernation
    # Diff optimization
    diff_algorithm: :fastest,
    # Socket optimization
    max_socket_assigns_size: 4_194_304, # 4MB socket assigns
    max_socket_transports: 3,      # HTTP, WebSocket, LongPoll
    # Ultra-fast reconnection
    reconnect_strategy: :immediate
  ],

  # Real-time socket configuration
  live_socket_opts: [
    # Aggressive ping for connection health
    ping_interval: 15_000,         # 15s ping (was 20s)
    # Ultra-fast reconnection sequence
    reconnect_after_ms: [10, 25, 50, 100, 250], # Was [50, 100, 250, 500, 1000]
    # Connection limits
    max_socket_assigns_size: 2_097_152, # 2MB (was 1MB)
    max_socket_transports: 2,      # WebSocket + HTTP only
    # Transport optimization
    websocket: [
      timeout: 30_000,             # 30s WebSocket timeout
      compress: true,              # Frame compression
      max_frame_size: 2_097_152    # 2MB max frame
    ]
  ],

  # Memory pressure handling for real-time performance
  socket_memory_pressure: %{
    memory_threshold_mb: 32,       # 32MB per socket (was 64MB)
    cleanup_interval_ms: 15_000,   # 15s cleanup (was 30s)
    force_gc_on_pressure: true,    # Aggressive GC
    emergency_disconnect_threshold_mb: 128 # 128MB emergency threshold
  }

# ============================================================================
# INTELLIGENT CACHING TRANSCENDENCE
# ============================================================================

# Multi-tier intelligent caching for API endpoints
config :prismatic,
  api_cache_config: %{
    # L1 Cache: ETS (sub-millisecond access)
    l1_cache: %{
      adapter: :ets,
      table_name: :api_cache_l1,
      options: [:public, :named_table, {:read_concurrency, true}, :compressed],
      ttl_ms: 30_000,              # 30 seconds
      max_entries: 10_000,         # 10K hot entries
      eviction_policy: :lru
    },

    # L2 Cache: Cachex (fast memory cache)
    l2_cache: %{
      adapter: :cachex,
      name: :api_cache_l2,
      ttl_ms: 300_000,             # 5 minutes
      max_entries: 100_000,        # 100K entries
      eviction_policy: :lru,
      # Pre-warming for hot endpoints
      preload: [
        "/api/v1/health",
        "/api/v1/osint/list_tools",
        "/api/v1/academy/topics"
      ]
    },

    # L3 Cache: Redis (persistent cache, optional)
    l3_cache: %{
      adapter: :redis,
      url: System.get_env("REDIS_URL"),
      ttl_ms: 3_600_000,           # 1 hour
      max_entries: 1_000_000,      # 1M entries
      compression: :gzip,
      # Fallback to L2 if Redis unavailable
      fallback_enabled: true
    },

    # Cache warming strategies
    warming: %{
      # Boot-time cache warming
      warm_on_boot: true,
      # Predictive cache warming
      predictive_warming: true,
      # Background refresh
      background_refresh_interval_ms: 60_000, # 1 minute
      # Hot path identification
      track_hot_paths: true
    },

    # Performance monitoring
    monitoring: %{
      hit_ratio_threshold: 0.85,   # 85% minimum hit ratio
      response_time_threshold_ms: 50, # 50ms cache response max
      memory_pressure_threshold: 0.8  # 80% memory pressure
    }
  }

# ============================================================================
# BACKGROUND JOB TRANSCENDENCE
# ============================================================================

# Ultra-optimized Oban configuration for real-time processing
config :prismatic, Oban,
  # Reduced queue sizes for lower latency
  queues: [
    # Critical real-time processing
    realtime: 8,                   # High priority real-time jobs
    api: 6,                        # API background processing
    intelligence: 4,               # Intelligence processing
    # Standard queues (reduced for memory efficiency)
    discovery: 1,                  # Was 2
    extraction: 2,                 # Was 4
    processing: 1,                 # Was 2
    # Low priority
    cleanup: 1,                    # Maintenance jobs
    reporting: 1                   # Background reporting
  ],

  # Ultra-fast polling for real-time responsiveness
  poll_interval: 1_000,            # 1s polling (was 5s)

  # Memory-optimized plugins
  plugins: [
    # Reduced gossip frequency for performance
    {Oban.Plugins.Gossip, interval: 10_000},      # 10s (was 30s)
    # Faster lifeline rescue
    {Oban.Plugins.Lifeline, rescue_after: 300_000}, # 5min (was 1 hour)
    # Aggressive pruning for memory efficiency
    {Oban.Plugins.Pruner, max_age: 43_200},       # 12 hours (was 1 day)
    # Fast staging
    {Oban.Plugins.Stager, interval: 1_000}        # 1s (was 5s)
  ],

  # Performance optimization
  shutdown_timeout: 3_000,         # 3s shutdown (was 5s)

  # Job priority configuration
  dispatch_config: %{
    # Real-time job dispatch
    realtime: %{max_attempts: 1, priority: 0},     # No retries, highest priority
    api: %{max_attempts: 2, priority: 1},          # Minimal retries
    intelligence: %{max_attempts: 3, priority: 2}, # Standard retries
    # Background job dispatch
    discovery: %{max_attempts: 3, priority: 5},
    extraction: %{max_attempts: 3, priority: 6},
    processing: %{max_attempts: 3, priority: 7},
    cleanup: %{max_attempts: 1, priority: 9},      # Low priority
    reporting: %{max_attempts: 1, priority: 9}
  }

# ============================================================================
# FINCH HTTP CLIENT TRANSCENDENCE
# ============================================================================

# Ultra-optimized HTTP client for external API calls
config :prismatic, Prismatic.Finch,
  # Aggressive connection pooling for sub-100ms external calls
  pools: %{
    # Default pool for general HTTP calls
    default: [
      size: 32,                    # 32 connections per pool
      count: 8,                    # 8 pools = 256 total connections
      # Connection optimization
      conn_opts: [
        # TCP optimization
        nodelay: true,             # Disable Nagle algorithm
        keepalive: true,           # Keep connections alive
        # Buffer optimization
        sndbuf: 32768,            # 32KB send buffer
        recbuf: 32768,            # 32KB receive buffer
        # Connection timeouts
        timeout: 5_000,           # 5s connection timeout
        recv_timeout: 10_000      # 10s receive timeout
      ]
    ],

    # OSINT pool for intelligence gathering
    osint: [
      size: 16,                    # Smaller pool for OSINT
      count: 4,                    # 64 total connections
      conn_opts: [
        nodelay: true,
        keepalive: true,
        timeout: 8_000,           # 8s for OSINT (slower sources)
        recv_timeout: 15_000      # 15s receive timeout
      ]
    ],

    # Czech registries pool
    czech_registries: [
      size: 8,                     # Small pool for Czech APIs
      count: 2,                    # 16 total connections
      conn_opts: [
        nodelay: true,
        keepalive: true,
        timeout: 10_000,          # 10s for Czech sources
        recv_timeout: 20_000      # 20s receive timeout
      ]
    ],

    # MCP cluster communication
    mcp_cluster: [
      size: 8,                     # Internal cluster communication
      count: 2,                    # 16 total connections
      conn_opts: [
        nodelay: true,
        keepalive: true,
        timeout: 3_000,           # 3s for internal calls
        recv_timeout: 8_000       # 8s receive timeout
      ]
    ]
  },

  # Global HTTP options
  receive_timeout: 10_000,         # 10s default receive timeout
  pool_timeout: 2_000,             # 2s pool checkout timeout

  # Connection lifecycle management
  pool_max_idle_time: 15_000,      # 15s max idle (was 30s)
  max_idle_conns_per_host: 16,     # 16 idle connections per host

  # Request optimization
  default_headers: [
    {"accept-encoding", "gzip, br"},     # Request compression
    {"connection", "keep-alive"},        # Keep connections alive
    {"user-agent", "PrismaticRealtime/1.0"} # Custom user agent
  ]

# ============================================================================
# TELEMETRY TRANSCENDENCE
# ============================================================================

# Lightweight telemetry for real-time performance monitoring
config :telemetry,
  # Minimal listeners for maximum performance
  max_listeners_per_event: 2,      # Was 3

  # Event filtering for performance
  event_filter: [
    # Only track critical performance events
    [:phoenix, :endpoint, :stop],
    [:phoenix, :live_view, :mount, :stop],
    [:phoenix, :live_view, :handle_event, :stop],
    [:oban, :job, :stop],
    [:finch, :request, :stop],
    # Memory and performance metrics
    [:vm, :memory],
    [:vm, :total_run_queue_lengths]
  ],

  # Memory-efficient event handling
  event_memory_limit: 524_288,     # 512KB max event data (was 1MB)

  # Real-time metrics collection
  metrics_interval: 30_000         # 30s metrics (was 60s)

# Real-time performance monitoring configuration
config :prismatic,
  realtime_monitoring: %{
    # Enable comprehensive real-time monitoring
    enabled: true,

    # Performance targets
    targets: %{
      # Sub-100ms response time target
      max_api_response_time_ms: 100,
      max_liveview_mount_time_ms: 150,
      max_liveview_update_time_ms: 50,
      max_pubsub_delivery_time_ms: 25,
      # Throughput targets
      min_requests_per_second: 1000,
      min_websocket_messages_per_second: 5000,
      # Memory targets
      max_memory_per_process_mb: 32,
      max_total_memory_gb: 4
    },

    # Real-time alerting
    alerts: %{
      response_time_breach_threshold_ms: 150,  # Alert if >150ms
      memory_pressure_threshold: 0.8,         # Alert at 80% memory
      connection_pool_saturation: 0.9,        # Alert at 90% pool usage
      pubsub_message_lag_ms: 100               # Alert if >100ms lag
    },

    # Monitoring intervals
    check_interval_ms: 10_000,     # 10s monitoring checks
    alert_cooldown_ms: 60_000,     # 1 minute alert cooldown

    # Actions on performance degradation
    auto_remediation: %{
      force_gc_on_memory_pressure: true,
      restart_slow_processes: true,
      scale_connection_pools: true,
      enable_emergency_cache: true
    }
  }

# ============================================================================
# DISTRIBUTED SYSTEM TRANSCENDENCE
# ============================================================================

# Cluster optimization for horizontal real-time scaling
# NOTE: libcluster topologies are configured in config.exs using Gossip strategy
# for local development. Production clustering uses DNS strategy configured in
# runtime.exs. LocalEpmd is NOT used because it requires distributed Erlang mode
# (epmd running + node name), which is not available in standard dev startup.
#
# Redis-backed PubSub is NOT configured here because the platform uses
# Phoenix.PubSub.PG2 (configured above) which provides cluster-native
# PubSub without external dependencies. Redis PubSub would require adding
# :phoenix_pubsub_redis as a dependency and is only needed for cross-cluster
# messaging across separate BEAM nodes that cannot use PG2 directly.

# ============================================================================
# EDGE OPTIMIZATION TRANSCENDENCE
# ============================================================================

# Edge caching and CDN optimization for global real-time performance
config :prismatic,
  edge_optimization: %{
    # Enable edge caching
    enabled: true,

    # CDN configuration
    cdn: %{
      provider: :cloudflare,
      cache_everything: true,
      # Ultra-aggressive edge caching
      browser_cache_ttl: 14400,     # 4 hours
      edge_cache_ttl: 86400,        # 24 hours
      # Real-time cache invalidation
      purge_on_deploy: true,
      purge_api: System.get_env("CLOUDFLARE_PURGE_API")
    },

    # Geographic optimization
    regions: [
      # Primary regions for real-time performance
      :us_east_1,     # Virginia
      :eu_west_1,     # Ireland
      :ap_southeast_1 # Singapore
    ],

    # Edge functions for ultra-low latency
    edge_functions: %{
      api_authentication: true,      # Edge auth validation
      request_routing: true,         # Intelligent routing
      cache_warming: true,           # Predictive cache warming
      real_time_analytics: true      # Edge analytics
    }
  }

# ============================================================================
# QUANTUM INTELLIGENCE TRANSCENDENCE
# ============================================================================

# Advanced AI-powered performance optimization
config :prismatic,
  quantum_intelligence: %{
    # Enable AI-powered optimization
    enabled: true,

    # Performance prediction and optimization
    ai_optimization: %{
      # Predictive scaling based on load patterns
      predictive_scaling: true,
      # AI-driven cache optimization
      ai_cache_warming: true,
      # Intelligent request routing
      intelligent_routing: true,
      # Auto-optimization learning
      learning_enabled: true,
      learning_interval_ms: 300_000  # 5 minutes
    },

    # Machine learning models for performance
    models: %{
      load_prediction: %{
        model_type: :lstm,
        training_window_hours: 24,
        prediction_horizon_minutes: 30
      },
      cache_optimization: %{
        model_type: :reinforcement_learning,
        reward_function: :cache_hit_ratio,
        exploration_rate: 0.1
      },
      resource_allocation: %{
        model_type: :genetic_algorithm,
        population_size: 100,
        mutation_rate: 0.05
      }
    },

    # Real-time optimization actions
    optimization_actions: %{
      # Automatic pool scaling
      auto_scale_pools: true,
      scale_up_threshold: 0.8,
      scale_down_threshold: 0.3,
      # Cache optimization
      dynamic_cache_sizing: true,
      cache_eviction_optimization: true,
      # Process optimization
      process_hibernation_optimization: true,
      gc_timing_optimization: true
    }
  }

# ============================================================================
# VALIDATION AND MONITORING
# ============================================================================

# Comprehensive real-time validation system
config :prismatic,
  api_transcendence_validation: %{
    # Enable continuous validation
    enabled: true,

    # Performance baselines (ABSOLUTE TARGETS)
    baselines: %{
      max_api_response_time_ms: 100,         # SUB-100MS TARGET
      max_liveview_mount_time_ms: 150,       # 150ms LiveView mount
      max_liveview_update_time_ms: 50,       # 50ms LiveView update
      max_pubsub_delivery_time_ms: 25,       # 25ms PubSub delivery
      max_cache_lookup_time_ms: 5,           # 5ms cache lookup
      max_database_query_time_ms: 50,        # 50ms database query
      # Throughput baselines
      min_requests_per_second: 1000,         # 1K RPS minimum
      min_websocket_messages_per_second: 5000, # 5K WS msg/s
      # Memory baselines
      max_memory_per_request_mb: 8,          # 8MB per request
      max_total_memory_gb: 4                 # 4GB total memory
    },

    # Continuous monitoring intervals
    validation_interval_ms: 30_000,          # 30s validation
    detailed_analysis_interval_ms: 300_000,  # 5 minute analysis

    # Performance regression detection
    regression_detection: %{
      enabled: true,
      baseline_window_hours: 24,             # 24h baseline
      regression_threshold: 1.1,             # 10% degradation = regression
      consecutive_failures_threshold: 3      # 3 consecutive failures = alert
    },

    # Automated remediation
    remediation: %{
      auto_restart_slow_processes: true,
      auto_scale_on_saturation: true,
      auto_clear_caches_on_pressure: true,
      auto_force_gc_on_memory_pressure: true,
      emergency_throttling: true              # Throttle requests if critical
    },

    # Reporting and alerting
    reporting: %{
      real_time_dashboard: true,
      performance_alerts: true,
      daily_performance_report: true,
      export_metrics_to_prometheus: true
    }
  }