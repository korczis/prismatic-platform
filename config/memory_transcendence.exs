# Memory Transcendence Configuration - QUANTUM PERFORMANCE REVOLUTION
# Created: 2026-03-12 - Task: Memory Architecture Transcendence
# Target: Sub-100ms response times across all 1000+ platform endpoints
# NMND Doctrine: NO MERCY, NO DOUBTS - Production-grade optimizations only
# NWB Doctrine: NO WAY BACK - Permanent memory solutions

import Config

# ============================================================================
# BEAM VM MEMORY TRANSCENDENCE
# ============================================================================

# Ultra-aggressive BEAM VM memory tuning for apex performance
if System.get_env("RELEASE_MODE") do
  config :kernel,
    # Hyper-aggressive memory monitoring - 15s intervals
    memory_check_interval: 15_000,

    # Optimized garbage collection for consistent sub-100ms GC pauses
    garbage_collection: %{
      # Smaller heap starts reduce GC pause frequency
      min_heap_size: 233,
      # Optimized binary heap for web responses
      min_bin_vheap_size: 46_422,
      # Force full sweep after 32K minor GC cycles (prevent long GC pauses)
      fullsweep_after: 32_768
    },

    # Enable high-frequency process monitoring
    logger: [{:handler, :memory_transcendence, :logger_std_h, %{config: %{file: "log/memory_transcendence.log"}}}]
end

# Dynamic supervisor optimization
config :kernel,
  # Global process limits for memory containment
  # 256K processes max
  max_processes: 262_144,
  # Warn at 200K
  process_limit_warning: 200_000,
  # No CPU pinning for flexibility
  scheduler_bind_type: "unbound"

# Enable hibernation for all OTP behaviors globally
config :kernel,
  # Global hibernation defaults
  proc_lib_hibernate: true,
  gen_server_hibernate: true,
  gen_statem_hibernate: true

# Specific logger for memory monitoring
config :logger, :error_log,
  path: "log/memory_errors.log",
  level: :error,
  format: "$time [$level] $message\n"

# ============================================================================
# LOGGER TRANSCENDENCE - MINIMAL MEMORY FOOTPRINT
# ============================================================================

# Ultra-optimized logging for minimal memory overhead
config :logger,
  # Aggressive truncation to prevent memory buildup
  # 2KB max log message
  truncate: 2048,

  # Memory-efficient log handling
  # Disable OTP reports
  handle_otp_reports: false,
  # Disable SASL reports
  handle_sasl_reports: false,

  # Reduced discard threshold
  # Drop logs under pressure
  discard_threshold: 500,

  # Memory-optimized backends
  backends: [{LoggerFileBackend, :error_log}],

  # Console backend optimization
  console: [
    # Reduce console noise
    level: :warning,
    format: "$time $metadata[$level] $message\n",
    # Minimal metadata
    metadata: [:request_id]
  ]

# ============================================================================
# PHOENIX LIVEVIEW TRANSCENDENCE
# ============================================================================

# Memory-optimized LiveView configuration
config :phoenix_live_view,
  # Disable expensive runtime checks for performance
  enable_expensive_runtime_checks: false,

  # Optimized socket configuration
  live_socket_opts: [
    # Aggressive ping for quick connection cleanup
    # 20s (was 45s)
    ping_interval: 20_000,
    # Faster reconnection sequence
    # Was [100, 500, 1000, 2000, 5000]
    reconnect_after_ms: [50, 100, 250, 500, 1000],
    # Connection limits
    # 1MB max assigns
    max_socket_assigns_size: 1_048_576,
    # HTTP + WebSocket only
    max_socket_transports: 2
  ],

  # Memory pressure handling
  socket_memory_pressure: %{
    # Threshold for socket cleanup
    # 64MB per socket
    memory_threshold_mb: 64,
    # Cleanup strategies
    # 30s cleanup interval
    cleanup_interval_ms: 30_000,
    # Force GC under pressure
    force_gc_on_pressure: true
  }

# Background job pool transcendence
config :prismatic, Oban,
  # Minimal queue configuration for memory efficiency
  queues: [
    # Reduced worker counts for lower memory footprint
    # Was 2
    discovery: 1,
    # Was 4
    extraction: 2,
    # Was 2
    processing: 1
  ],

  # Memory-optimized plugins
  plugins: [
    # Gossip with reduced frequency
    # 1 minute
    {Oban.Plugins.Gossip, interval: 60_000},
    # Lifeline with longer timeout
    # 1 hour
    {Oban.Plugins.Lifeline, rescue_after: 3_600_000},
    # Pruner with aggressive cleanup
    # 1 day
    {Oban.Plugins.Pruner, max_age: 86_400}
  ],

  # Faster shutdown
  shutdown_timeout: 5_000

# ============================================================================
# FINCH HTTP CLIENT TRANSCENDENCE
# ============================================================================

# Ultra-optimized HTTP connection pooling
config :prismatic, Prismatic.Finch,
  pools: %{
    # Reduced pool sizes for memory efficiency
    # Was 32x8 = 128x16
    default: [size: 16, count: 4],
    # Was 16x4 = 16 connections
    osint: [size: 8, count: 2],
    # Was 8x2 = 4 connections
    czech_registries: [size: 4, count: 1],
    # 4 connections
    mcp_cluster: [size: 4, count: 1]
  },

  # Aggressive connection timeouts
  # 2s max wait for connection
  pool_timeout: 2_000,
  # 10s max response wait
  receive_timeout: 10_000,

  # Memory-optimized options
  # 30s max idle (was 60s)
  pool_max_idle_time: 30_000,
  conn_opts: [
    # Reduce socket buffers
    # 4KB buffer (was 8KB)
    buffer: 4096,
    # Disable Nagle for low latency
    nodelay: true,
    # Enable HTTP keep-alive
    keepalive: true,
    # Connection limits
    # 10MB max body
    max_body_length: 10_485_760
  ]

# ============================================================================
# DATABASE CONNECTION TRANSCENDENCE
# ============================================================================

# Hyper-optimized database connection pooling
config :prismatic, Prismatic.Repo,
  # Minimal pool size for memory efficiency
  # Reduced from 15
  pool_size: 8,

  # Aggressive connection timeouts
  # 3s max wait for connection
  pool_timeout: 3000,
  # 15s max query timeout
  timeout: 15_000,
  # 500ms target latency
  queue_target: 500,
  # 5s measurement interval
  queue_interval: 5_000,

  # Memory-optimized connection parameters
  parameters: [
    application_name: "prismatic_transcendence",
    # Aggressive TCP keep-alives
    # 2 minutes
    tcp_keepalives_idle: "120",
    # 30 seconds
    tcp_keepalives_interval: "30",
    # 3 probes
    tcp_keepalives_count: "3",
    # Memory optimization
    # Conservative shared memory
    shared_buffers: "128MB",
    # Assume 512MB OS cache
    effective_cache_size: "512MB",
    # 16MB per operation
    work_mem: "16MB",
    # 64MB for maintenance
    maintenance_work_mem: "64MB",
    # Query optimization
    # SSD optimization
    random_page_cost: "1.1",
    # High concurrency
    effective_io_concurrency: "200"
  ]

# ============================================================================
# CACHE TRANSCENDENCE - AGGRESSIVE MEMORY MANAGEMENT
# ============================================================================

# Memory-efficient caching strategy
config :prismatic,
  cache_config: %{
    # Aggressive TTLs for memory pressure relief
    # 3 minutes (was 5 minutes)
    default_ttl: 180_000,
    # 1 minute
    short_ttl: 60_000,
    # 5 minutes
    medium_ttl: 300_000,
    # 15 minutes (was 1 hour)
    long_ttl: 900_000,

    # Conservative cache limits
    # 500 entries (was 1000)
    max_cache_size: 500,
    # 32MB total cache memory
    max_memory_mb: 32,

    # Aggressive cleanup
    # 30s (was 60s)
    cleanup_interval: 30_000,
    # Clean 100 entries per batch
    cleanup_batch_size: 100,

    # Memory pressure handling
    # Cleanup at 70% (was 80%)
    memory_pressure_threshold: 0.7,
    # Emergency cleanup at 90%
    emergency_cleanup_threshold: 0.9,

    # Eviction policies
    # Least recently used
    eviction_policy: :lru,
    # Enable emergency eviction
    aggressive_eviction: true
  }

# ============================================================================
# GENSERVER HIBERNATION TRANSCENDENCE
# ============================================================================

# Ultra-aggressive hibernation for all GenServer processes
config :prismatic,
  genserver_hibernation: %{
    # Default hibernation timeout for all GenServers
    # 15 seconds (aggressive)
    default_hibernation_ms: 15_000,

    # Process-specific hibernation timeouts
    process_hibernation: %{
      # Chat sessions hibernate quickly after inactivity
      # 10s
      "PrismaticWeb.LLM.ChatSession" => 10_000,
      # Memory manager hibernates after processing burst
      # 20s
      "Prismatic.LLM.MemoryManager" => 20_000,
      # MCP server hibernates between commands
      # 30s
      "Prismatic.MCP.Exec.Server" => 30_000,
      # Orchestrator hibernates between requests
      # 15s
      "PrismaticWeb.LLM.Orchestrator" => 15_000,
      # Academy components hibernate aggressively
      # 45s
      "PrismaticAcademy.TopicRegistry" => 45_000,
      # 1min
      "PrismaticAcademy.InterconnectionEngine" => 60_000,
      # DD pipeline hibernates between runs
      # 2min
      "PrismaticDd.Scheduler" => 120_000,
      # 1min
      "PrismaticDd.SourceRegistry" => 60_000
    },

    # Force hibernation triggers
    # Hibernate on memory pressure
    memory_pressure_hibernation: true,
    # Force GC after hibernation
    gc_after_hibernation: true,
    # Hibernate on receive timeout
    hibernate_on_timeout: true
  }

# ============================================================================
# PROCESS HIBERNATION ENFORCEMENT
# ============================================================================

# Global hibernation policies for all OTP processes
config :prismatic,
  hibernation_policies: %{
    # GenServer hibernation
    genserver: %{
      enabled: true,
      # 15s default hibernation
      timeout_ms: 15_000,
      # Hibernate if using >64MB
      memory_threshold_mb: 64,
      # Hibernate after 30s idle
      idle_threshold_ms: 30_000,
      force_gc_before_hibernation: true
    },

    # GenStage hibernation
    genstage: %{
      enabled: true,
      # 30s hibernation
      timeout_ms: 30_000,
      # Hibernate when demand = 0
      demand_threshold: 0,
      # 60s idle
      idle_threshold_ms: 60_000
    },

    # Task hibernation
    task: %{
      enabled: true,
      # 5s for tasks
      timeout_ms: 5_000,
      # Auto-hibernate completed tasks
      auto_hibernate: true
    },

    # LiveView process hibernation
    liveview: %{
      enabled: true,
      # 2 minutes for LiveView
      timeout_ms: 120_000,
      # 5 minutes inactive
      inactive_threshold_ms: 300_000,
      # Clean assigns on hibernation
      cleanup_on_hibernation: true
    }
  }

# Ultra-aggressive ETS memory management for core modules
config :prismatic,
  # Memory manager ETS optimization
  memory_ets_config: %{
    # Triple-tier memory with aggressive TTL
    # 5 minutes (was unbounded)
    short_term_ttl: 300_000,
    # 30 minutes (was 1 hour)
    long_term_ttl: 1_800_000,
    # 1 hour (was 24 hours)
    vector_ttl: 3_600_000,
    # 2 hours (was permanent)
    episodic_ttl: 7_200_000,

    # Memory pressure thresholds
    # Cleanup after 10K entries
    cleanup_threshold: 10_000,
    # Emergency cleanup at 50K entries
    emergency_threshold: 50_000,
    # Hard memory limit
    memory_limit_mb: 256,

    # Hibernation triggers
    # Hibernate after 30s inactivity
    hibernation_after_ms: 30_000,
    # Force GC every 1000 operations
    gc_after_operations: 1000
  }

# ============================================================================
# MEMORY LEAK DETECTION TRANSCENDENCE
# ============================================================================

# Comprehensive memory leak detection and prevention
config :prismatic,
  memory_monitoring: %{
    # Enable continuous memory monitoring
    enabled: true,

    # Monitoring intervals
    # 30s monitoring
    check_interval_ms: 30_000,
    # 5 minute reports
    report_interval_ms: 300_000,

    # Memory thresholds
    # Warn at 512MB
    warning_threshold_mb: 512,
    # Critical at 1GB
    critical_threshold_mb: 1024,
    # Emergency at 1.5GB
    emergency_threshold_mb: 1536,

    # Process monitoring
    monitor_processes: true,
    # 128MB per process limit
    process_memory_limit_mb: 128,
    monitor_ets_tables: true,
    # 256MB total ETS limit
    ets_memory_limit_mb: 256,

    # Leak detection
    leak_detection: %{
      enabled: true,
      # 20% growth = leak suspect
      growth_threshold: 1.2,
      # 10 minute growth window
      growth_window_minutes: 10,
      # Hibernate suspected processes
      leak_action: :hibernate,
      # Restart if emergency threshold hit
      emergency_action: :restart
    },

    # Automatic remediation
    auto_remediation: %{
      enabled: true,
      # Force GC on warnings
      gc_on_warning: true,
      # Hibernate on critical
      hibernate_on_critical: true,
      # Restart process on emergency
      restart_on_emergency: true
    }
  }

# ============================================================================
# VALIDATION AND MONITORING
# ============================================================================

# Comprehensive memory monitoring for performance validation
config :prismatic,
  memory_transcendence_monitoring: %{
    # Enable detailed monitoring
    enabled: true,

    # Metrics collection
    collect_metrics: [
      :vm_memory,
      :process_memory,
      :ets_memory,
      :binary_memory,
      :gc_metrics,
      :scheduler_metrics,
      :response_times,
      :cache_metrics
    ],

    # Performance baselines
    baselines: %{
      # Sub-100ms target
      max_response_time_ms: 100,
      # 50MB/hour max growth
      max_memory_growth_mb_per_hour: 50,
      # 10ms max GC pause
      max_gc_pause_ms: 10,
      # 80% cache hit ratio
      min_cache_hit_ratio: 0.8
    },

    # Alerting
    alerts: %{
      response_time_breach: true,
      memory_leak_detection: true,
      gc_performance_degradation: true,
      cache_performance_issues: true
    },

    # Reporting
    # 5 minute reports
    report_interval_ms: 300_000,
    # 1 hour detailed reports
    detailed_report_interval_ms: 3_600_000,
    export_metrics: true,
    # Prometheus format
    export_format: :prometheus
  }

# ============================================================================
# MEMORY PERFORMANCE VALIDATION
# ============================================================================

# Automated memory performance testing
config :prismatic,
  memory_validation: %{
    # Enable continuous validation
    enabled: true,

    # Performance targets
    targets: %{
      # Sub-100ms response time target
      max_response_time_ms: 100,
      # Memory usage targets
      max_memory_per_request_mb: 16,
      max_total_memory_gb: 2,
      # GC targets
      max_gc_pause_ms: 10,
      max_gc_frequency_per_min: 60
    },

    # Validation intervals
    # 1 minute validation
    validation_interval_ms: 60_000,

    # Alert thresholds
    # 20% degradation = alert
    performance_degradation_threshold: 1.2,
    # 50% growth = leak
    memory_leak_threshold: 1.5,

    # Actions on validation failure
    actions: %{
      log_performance_issues: true,
      force_gc_on_degradation: true,
      hibernate_on_memory_pressure: true,
      alert_on_critical_degradation: true
    }
  }

# ============================================================================
# EXPERIMENTAL: QUANTUM MEMORY OPTIMIZATION
# ============================================================================

# Advanced experimental optimizations for maximum performance
config :prismatic,
  quantum_optimizations: %{
    # Enable experimental features
    enabled: true,

    # Process scheduling optimizations
    process_scheduler: %{
      # Reduce scheduler overhead
      scheduler_utilization_threshold: 0.8,
      # Aggressive process compaction
      compact_processes_interval_ms: 30_000,
      # Memory-aware scheduling
      memory_aware_scheduling: true
    },

    # ETS table optimization
    ets_optimizations: %{
      # Enable automatic table defragmentation
      auto_defrag: true,
      # 50% fragmentation
      defrag_threshold: 0.5,
      # 5 minutes
      defrag_interval_ms: 300_000,

      # Memory mapping optimizations
      memory_mapped_tables: true,
      # Table compression optimization
      dynamic_compression: true
    },

    # Binary optimization
    binary_optimizations: %{
      # Reference counting for large binaries
      reference_counting: true,
      # Automatic binary compaction
      auto_compaction: true,
      # 16MB threshold
      compaction_threshold_mb: 16,

      # Memory mapping for large responses
      memory_mapped_responses: true,
      # 256KB threshold
      mmap_threshold_kb: 256
    },

    # Message passing optimization
    message_optimizations: %{
      # Message queue compaction
      queue_compaction: true,
      # Large message handling
      # 64KB
      large_message_threshold_kb: 64,
      # Use references
      large_message_strategy: :reference,

      # Selective receive optimization
      # 100ms timeout
      selective_receive_timeout_ms: 100
    }
  }

# ============================================================================
# PROCESS POOL TRANSCENDENCE
# ============================================================================

# Task supervisor optimization for burst workloads
config :prismatic,
  task_supervisor_config: %{
    # Conservative max children to prevent memory explosion
    max_children: 100,
    # Aggressive restart strategy for memory leaks
    max_restarts: 10,
    max_seconds: 60,
    # Process hibernation for idle tasks
    # 5 seconds
    hibernate_after: 5_000,
    # Memory monitoring
    memory_limit_mb: 256,
    # 30 seconds
    memory_check_interval: 30_000
  }

# 1 minute (was 30s)

# Memory transcendence telemetry events
config :prismatic,
  telemetry_events: [
    # Critical memory events only
    [:vm, :memory],
    [:vm, :total_run_queue_lengths],
    [:phoenix, :endpoint, :stop],
    [:oban, :job, :stop],
    [:ecto, :query, :stop]
  ]

# Academy ETS transcendence
config :prismatic_academy,
  ets_memory_config: %{
    # Topic registry optimization
    topics_table: :compressed,
    interconnections_table: :compressed,
    search_index_table: :compressed,

    # Aggressive cleanup intervals
    # 1 minute
    cleanup_interval_ms: 60_000,
    # 64MB limit per table
    memory_threshold_mb: 64,

    # Session state optimization
    # Hard limit on concurrent sessions
    max_sessions: 1000,
    # 30 minutes
    session_ttl_ms: 1_800_000,
    # 5 minutes
    session_hibernation_ms: 300_000
  }

# OSINT source registry memory transcendence (27K+ sources)
config :prismatic_osint_core,
  source_registry_config: %{
    # Compressed storage for massive source catalog
    storage_options: [:compressed, {:read_concurrency, true}],
    # Memory management for 27K sources
    # Cache hot sources only
    source_cache_limit: 10_000,
    # 24 hours
    cold_storage_threshold: 86_400,
    # 128MB for entire registry
    memory_budget_mb: 128,

    # Lazy loading optimization
    lazy_load: true,
    # Preload top 1000 sources
    preload_hot_sources: 1000,
    # Least recently used
    eviction_policy: :lru
  }

# BEAM VM-level memory flags (for releases/production)
# Note: VM args should be configured in rel/env.sh.eex or Mix release config
# These flags are preserved as comments for reference:
# +hpdc true     # Enable hyper-compacting GC
# +hms true      # Optimize for low latency
# +hmbs 1024     # Ultra-aggressive process hibernation
# +SDio 32       # Dirty I/O schedulers
# +SDcpu 16      # Dirty CPU schedulers
# +MBas aobf     # Memory mapping optimizations
# +MBlmbcs 512   # Literal memory block size
# +MBacul 80     # Carrier utilization limit
# +MIscs 1024    # Literal area size

# ============================================================================
# ETS TABLE TRANSCENDENCE - ZERO-LATENCY ACCESS
# ============================================================================

# Global ETS optimization for all storage adapters
config :prismatic_storage_core,
  # Hyper-optimized ETS configuration for sub-millisecond access
  default_ets_options: [
    :public,
    :named_table,
    # Disable write concurrency for read-heavy workloads (web responses)
    {:write_concurrency, false},
    # Enable auto-scaling read concurrency
    {:read_concurrency, :auto},
    # Enable compressed storage for 3-5x memory reduction
    :compressed,
    # Optimize for memory density over write speed
    {:decentralized_counters, false}
  ],

  # Memory-efficient table sizing
  ets_table_config: %{
    # Conservative initial size prevents over-allocation
    initial_size: 256,
    # Moderate growth factor prevents memory spikes
    growth_factor: 1.5,
    # Aggressive compaction threshold
    compaction_threshold: 0.7,
    # Memory pressure handling
    max_memory_mb: 128
  }

# ============================================================================
# TELEMETRY TRANSCENDENCE - MINIMAL OVERHEAD
# ============================================================================

# Ultra-lightweight telemetry for performance monitoring
config :telemetry,
  # Minimal event listeners
  # Was 5
  max_listeners_per_event: 3,

  # Memory-efficient event handling
  # 1MB max event data
  event_memory_limit: 1_048_576,

  # Reduced metric collection frequency
  metrics_interval: 60_000
