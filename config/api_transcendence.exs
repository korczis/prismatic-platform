# API Transcendence Configuration - REAL-TIME INTELLIGENCE ENGINE
# Created: 2026-03-12 - Real-Time Intelligence Engine Transcendence
# Target: Sub-100ms response times across all 1000+ platform endpoints
# NMND Doctrine: NO MERCY, NO DOUBTS - Ultra-performance optimizations only
# NWB Doctrine: NO WAY BACK - Permanent real-time optimization solutions

import Config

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
    # 5s mount timeout
    mount_timeout: 5_000,
    # 1s update timeout
    update_timeout: 1_000,
    # Memory pressure handling
    # 2MB max assigns
    max_assigns_size: 2_097_152,
    # Process optimization
    # 30s hibernation
    hibernate_after: 30_000,
    # Diff optimization
    diff_algorithm: :fastest,
    # Socket optimization
    # 4MB socket assigns
    max_socket_assigns_size: 4_194_304,
    # HTTP, WebSocket, LongPoll
    max_socket_transports: 3,
    # Ultra-fast reconnection
    reconnect_strategy: :immediate
  ],

  # Real-time socket configuration
  live_socket_opts: [
    # Aggressive ping for connection health
    # 15s ping (was 20s)
    ping_interval: 15_000,
    # Ultra-fast reconnection sequence
    # Was [50, 100, 250, 500, 1000]
    reconnect_after_ms: [10, 25, 50, 100, 250],
    # Connection limits
    # 2MB (was 1MB)
    max_socket_assigns_size: 2_097_152,
    # WebSocket + HTTP only
    max_socket_transports: 2,
    # Transport optimization
    websocket: [
      # 30s WebSocket timeout
      timeout: 30_000,
      # Frame compression
      compress: true,
      # 2MB max frame
      max_frame_size: 2_097_152
    ]
  ],

  # Memory pressure handling for real-time performance
  socket_memory_pressure: %{
    # 32MB per socket (was 64MB)
    memory_threshold_mb: 32,
    # 15s cleanup (was 30s)
    cleanup_interval_ms: 15_000,
    # Aggressive GC
    force_gc_on_pressure: true,
    # 128MB emergency threshold
    emergency_disconnect_threshold_mb: 128
  }

# ============================================================================
# BACKGROUND JOB TRANSCENDENCE
# ============================================================================

# Ultra-optimized Oban configuration for real-time processing
config :prismatic, Oban,
  # Reduced queue sizes for lower latency
  queues: [
    # Critical real-time processing
    # High priority real-time jobs
    realtime: 8,
    # API background processing
    api: 6,
    # Intelligence processing
    intelligence: 4,
    # Standard queues (reduced for memory efficiency)
    # Was 2
    discovery: 1,
    # Was 4
    extraction: 2,
    # Was 2
    processing: 1,
    # Low priority
    # Maintenance jobs
    cleanup: 1,
    # Background reporting
    reporting: 1
  ],

  # Ultra-fast polling for real-time responsiveness
  # 1s polling (was 5s)
  poll_interval: 1_000,

  # Memory-optimized plugins
  plugins: [
    # Reduced gossip frequency for performance
    # 10s (was 30s)
    {Oban.Plugins.Gossip, interval: 10_000},
    # Faster lifeline rescue
    # 5min (was 1 hour)
    {Oban.Plugins.Lifeline, rescue_after: 300_000},
    # Aggressive pruning for memory efficiency
    # 12 hours (was 1 day)
    {Oban.Plugins.Pruner, max_age: 43_200},
    # Fast staging
    # 1s (was 5s)
    {Oban.Plugins.Stager, interval: 1_000}
  ],

  # Performance optimization
  # 3s shutdown (was 5s)
  shutdown_timeout: 3_000,

  # Job priority configuration
  dispatch_config: %{
    # Real-time job dispatch
    # No retries, highest priority
    realtime: %{max_attempts: 1, priority: 0},
    # Minimal retries
    api: %{max_attempts: 2, priority: 1},
    # Standard retries
    intelligence: %{max_attempts: 3, priority: 2},
    # Background job dispatch
    discovery: %{max_attempts: 3, priority: 5},
    extraction: %{max_attempts: 3, priority: 6},
    processing: %{max_attempts: 3, priority: 7},
    # Low priority
    cleanup: %{max_attempts: 1, priority: 9},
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
      # 32 connections per pool
      size: 32,
      # 8 pools = 256 total connections
      count: 8,
      # Connection optimization
      conn_opts: [
        # TCP optimization
        # Disable Nagle algorithm
        nodelay: true,
        # Keep connections alive
        keepalive: true,
        # Buffer optimization
        # 32KB send buffer
        sndbuf: 32_768,
        # 32KB receive buffer
        recbuf: 32_768,
        # Connection timeouts
        # 5s connection timeout
        timeout: 5_000,
        # 10s receive timeout
        recv_timeout: 10_000
      ]
    ],

    # OSINT pool for intelligence gathering
    osint: [
      # Smaller pool for OSINT
      size: 16,
      # 64 total connections
      count: 4,
      conn_opts: [
        nodelay: true,
        keepalive: true,
        # 8s for OSINT (slower sources)
        timeout: 8_000,
        # 15s receive timeout
        recv_timeout: 15_000
      ]
    ],

    # Czech registries pool
    czech_registries: [
      # Small pool for Czech APIs
      size: 8,
      # 16 total connections
      count: 2,
      conn_opts: [
        nodelay: true,
        keepalive: true,
        # 10s for Czech sources
        timeout: 10_000,
        # 20s receive timeout
        recv_timeout: 20_000
      ]
    ],

    # MCP cluster communication
    mcp_cluster: [
      # Internal cluster communication
      size: 8,
      # 16 total connections
      count: 2,
      conn_opts: [
        nodelay: true,
        keepalive: true,
        # 3s for internal calls
        timeout: 3_000,
        # 8s receive timeout
        recv_timeout: 8_000
      ]
    ]
  },

  # Global HTTP options
  # 10s default receive timeout
  receive_timeout: 10_000,
  # 2s pool checkout timeout
  pool_timeout: 2_000,

  # Connection lifecycle management
  # 15s max idle (was 30s)
  pool_max_idle_time: 15_000,
  # 16 idle connections per host
  max_idle_conns_per_host: 16,

  # Request optimization
  default_headers: [
    # Request compression
    {"accept-encoding", "gzip, br"},
    # Keep connections alive
    {"connection", "keep-alive"},
    # Custom user agent
    {"user-agent", "PrismaticRealtime/1.0"}
  ]

# 16MB (reduced from 50MB)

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
  # 1MB max message (was unbounded)
  max_message_size: 1_048_576,
  # Ultra-fast message delivery
  # No retries for speed
  delivery_guarantee: :at_most_once,
  # Connection optimization
  node_name: :"prismatic_realtime@127.0.0.1",
  # Cluster optimization for horizontal scaling
  cluster: [
    strategy: Cluster.Strategy.Epmd,
    config: [
      hosts: [:"prismatic_realtime@127.0.0.1"]
    ]
  ]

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
      # 30 seconds
      ttl_ms: 30_000,
      # 10K hot entries
      max_entries: 10_000,
      eviction_policy: :lru
    },

    # L2 Cache: Cachex (fast memory cache)
    l2_cache: %{
      adapter: :cachex,
      name: :api_cache_l2,
      # 5 minutes
      ttl_ms: 300_000,
      # 100K entries
      max_entries: 100_000,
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
      # 1 hour
      ttl_ms: 3_600_000,
      # 1M entries
      max_entries: 1_000_000,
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
      # 1 minute
      background_refresh_interval_ms: 60_000,
      # Hot path identification
      track_hot_paths: true
    },

    # Performance monitoring
    monitoring: %{
      # 85% minimum hit ratio
      hit_ratio_threshold: 0.85,
      # 50ms cache response max
      response_time_threshold_ms: 50,
      # 80% memory pressure
      memory_pressure_threshold: 0.8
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
      # SUB-100MS TARGET
      max_api_response_time_ms: 100,
      # 150ms LiveView mount
      max_liveview_mount_time_ms: 150,
      # 50ms LiveView update
      max_liveview_update_time_ms: 50,
      # 25ms PubSub delivery
      max_pubsub_delivery_time_ms: 25,
      # 5ms cache lookup
      max_cache_lookup_time_ms: 5,
      # 50ms database query
      max_database_query_time_ms: 50,
      # Throughput baselines
      # 1K RPS minimum
      min_requests_per_second: 1000,
      # 5K WS msg/s
      min_websocket_messages_per_second: 5000,
      # Memory baselines
      # 8MB per request
      max_memory_per_request_mb: 8,
      # 4GB total memory
      max_total_memory_gb: 4
    },

    # Continuous monitoring intervals
    # 30s validation
    validation_interval_ms: 30_000,
    # 5 minute analysis
    detailed_analysis_interval_ms: 300_000,

    # Performance regression detection
    regression_detection: %{
      enabled: true,
      # 24h baseline
      baseline_window_hours: 24,
      # 10% degradation = regression
      regression_threshold: 1.1,
      # 3 consecutive failures = alert
      consecutive_failures_threshold: 3
    },

    # Automated remediation
    remediation: %{
      auto_restart_slow_processes: true,
      auto_scale_on_saturation: true,
      auto_clear_caches_on_pressure: true,
      auto_force_gc_on_memory_pressure: true,
      # Throttle requests if critical
      emergency_throttling: true
    },

    # Reporting and alerting
    reporting: %{
      real_time_dashboard: true,
      performance_alerts: true,
      daily_performance_report: true,
      export_metrics_to_prometheus: true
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
      # 4 hours
      browser_cache_ttl: 14_400,
      # 24 hours
      edge_cache_ttl: 86_400,
      # Real-time cache invalidation
      purge_on_deploy: true,
      purge_api: System.get_env("CLOUDFLARE_PURGE_API")
    },

    # Geographic optimization
    regions: [
      # Primary regions for real-time performance
      # Virginia
      :us_east_1,
      # Ireland
      :eu_west_1,
      # Singapore
      :ap_southeast_1
    ],

    # Edge functions for ultra-low latency
    edge_functions: %{
      # Edge auth validation
      api_authentication: true,
      # Intelligent routing
      request_routing: true,
      # Predictive cache warming
      cache_warming: true,
      # Edge analytics
      real_time_analytics: true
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
      # 5 minutes
      learning_interval_ms: 300_000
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

# 30s metrics (was 60s)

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
      # Alert if >150ms
      response_time_breach_threshold_ms: 150,
      # Alert at 80% memory
      memory_pressure_threshold: 0.8,
      # Alert at 90% pool usage
      connection_pool_saturation: 0.9,
      # Alert if >100ms lag
      pubsub_message_lag_ms: 100
    },

    # Monitoring intervals
    # 10s monitoring checks
    check_interval_ms: 10_000,
    # 1 minute alert cooldown
    alert_cooldown_ms: 60_000,

    # Actions on performance degradation
    auto_remediation: %{
      force_gc_on_memory_pressure: true,
      restart_slow_processes: true,
      scale_connection_pools: true,
      enable_emergency_cache: true
    }
  }

# Real-time intelligence topic configuration
config :prismatic,
  realtime_topics: %{
    # Critical intelligence channels with ultra-low latency
    "intelligence:critical" => %{
      buffer_size: 1000,
      # 10ms flush for critical data
      flush_interval_ms: 10,
      # Fast compression
      compression: :lz4,
      priority: :high
    },

    # API response streaming
    "api:responses" => %{
      buffer_size: 5000,
      # 25ms for API responses
      flush_interval_ms: 25,
      compression: :gzip,
      priority: :high
    },

    # LiveView updates
    "liveview:updates" => %{
      buffer_size: 2000,
      # 50ms for UI updates
      flush_interval_ms: 50,
      compression: :lz4,
      priority: :medium
    },

    # Background processing updates
    "background:progress" => %{
      buffer_size: 1000,
      # 100ms for background updates
      flush_interval_ms: 100,
      compression: :gzip,
      priority: :low
    },

    # OSINT tool execution streaming
    "osint:execution" => %{
      buffer_size: 500,
      # 25ms for OSINT updates
      flush_interval_ms: 25,
      compression: :lz4,
      priority: :high
    },

    # DD pipeline real-time updates
    "dd:pipeline" => %{
      buffer_size: 1000,
      # 100ms for DD updates
      flush_interval_ms: 100,
      compression: :gzip,
      priority: :medium
    }
  }

# REST API optimization for prismatic_api (port 4004)
config :prismatic_api, PrismaticApi.Endpoint,
  # Ultra-high throughput HTTP configuration
  http: [
    # Increased concurrent connections
    port: 4004,
    # Standard HTTP options for Bandit
    ip: {127, 0, 0, 1}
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
  max_request_length: 16_777_216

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
      # 30s (was 60s)
      timeout: 30_000,
      # Frame compression
      compress: true,
      # 4MB (was 16MB)
      max_frame_size: 4_194_304,
      # Sub-10ms ping for instant keepalive
      # 10s (was default)
      ping_interval: 10_000,
      # Ultra-fast reconnection sequence
      # Was [50, 100, 250, 500, 1000]
      reconnect_after_ms: [25, 50, 100, 200, 400],
      # Memory optimization for socket processes
      # GC every 5 generations
      fullsweep_after: 5,
      # Hibernate after 15s inactivity
      hibernate_after: 15_000
    ],
    longpoll: [
      # Optimized long polling for fallback
      # 5s (was 10s)
      window_ms: 5_000,
      # 1s (was 2s)
      pubsub_timeout_ms: 1_000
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

# ============================================================================
# TELEMETRY TRANSCENDENCE
# ============================================================================

# Lightweight telemetry for real-time performance monitoring
config :telemetry,
  # Minimal listeners for maximum performance
  # Was 3
  max_listeners_per_event: 2,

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
  # 512KB max event data (was 1MB)
  event_memory_limit: 524_288,

  # Real-time metrics collection
  metrics_interval: 30_000
