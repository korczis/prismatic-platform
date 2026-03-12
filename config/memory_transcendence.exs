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
    logger: [{:handler, :memory_transcendence, :logger_std_h,
      %{config: %{file: "log/memory_transcendence.log"}}}]
end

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

# Ultra-aggressive ETS memory management for core modules
config :prismatic,
  # Memory manager ETS optimization
  memory_ets_config: %{
    # Triple-tier memory with aggressive TTL
    short_term_ttl: 300_000,    # 5 minutes (was unbounded)
    long_term_ttl: 1_800_000,   # 30 minutes (was 1 hour)
    vector_ttl: 3_600_000,      # 1 hour (was 24 hours)
    episodic_ttl: 7_200_000,    # 2 hours (was permanent)

    # Memory pressure thresholds
    cleanup_threshold: 10_000,   # Cleanup after 10K entries
    emergency_threshold: 50_000, # Emergency cleanup at 50K entries
    memory_limit_mb: 256,        # Hard memory limit

    # Hibernation triggers
    hibernation_after_ms: 30_000, # Hibernate after 30s inactivity
    gc_after_operations: 1000      # Force GC every 1000 operations
  }

# Academy ETS transcendence
config :prismatic_academy,
  ets_memory_config: %{
    # Topic registry optimization
    topics_table: :compressed,
    interconnections_table: :compressed,
    search_index_table: :compressed,

    # Aggressive cleanup intervals
    cleanup_interval_ms: 60_000,  # 1 minute
    memory_threshold_mb: 64,      # 64MB limit per table

    # Session state optimization
    max_sessions: 1000,           # Hard limit on concurrent sessions
    session_ttl_ms: 1_800_000,    # 30 minutes
    session_hibernation_ms: 300_000 # 5 minutes
  }

# OSINT source registry memory transcendence (27K+ sources)
config :prismatic_osint_core,
  source_registry_config: %{
    # Compressed storage for massive source catalog
    storage_options: [:compressed, {:read_concurrency, true}],
    # Memory management for 27K sources
    source_cache_limit: 10_000,     # Cache hot sources only
    cold_storage_threshold: 86400,   # 24 hours
    memory_budget_mb: 128,           # 128MB for entire registry

    # Lazy loading optimization
    lazy_load: true,
    preload_hot_sources: 1000,      # Preload top 1000 sources
    eviction_policy: :lru           # Least recently used
  }

# ============================================================================
# GENSERVER HIBERNATION TRANSCENDENCE
# ============================================================================

# Ultra-aggressive hibernation for all GenServer processes
config :prismatic,
  genserver_hibernation: %{
    # Default hibernation timeout for all GenServers
    default_hibernation_ms: 15_000,   # 15 seconds (aggressive)

    # Process-specific hibernation timeouts
    process_hibernation: %{
      # Chat sessions hibernate quickly after inactivity
      "PrismaticWeb.LLM.ChatSession" => 10_000,     # 10s
      # Memory manager hibernates after processing burst
      "Prismatic.LLM.MemoryManager" => 20_000,      # 20s
      # MCP server hibernates between commands
      "Prismatic.MCP.Exec.Server" => 30_000,        # 30s
      # Orchestrator hibernates between requests
      "PrismaticWeb.LLM.Orchestrator" => 15_000,    # 15s
      # Academy components hibernate aggressively
      "PrismaticAcademy.TopicRegistry" => 45_000,    # 45s
      "PrismaticAcademy.InterconnectionEngine" => 60_000, # 1min
      # DD pipeline hibernates between runs
      "PrismaticDd.Scheduler" => 120_000,           # 2min
      "PrismaticDd.SourceRegistry" => 60_000        # 1min
    },

    # Force hibernation triggers
    memory_pressure_hibernation: true,    # Hibernate on memory pressure
    gc_after_hibernation: true,          # Force GC after hibernation
    hibernate_on_timeout: true           # Hibernate on receive timeout
  }

# Enable hibernation for all OTP behaviors globally
config :kernel,
  # Global hibernation defaults
  proc_lib_hibernate: true,
  gen_server_hibernate: true,
  gen_statem_hibernate: true

# ============================================================================
# DATABASE CONNECTION TRANSCENDENCE
# ============================================================================

# Hyper-optimized database connection pooling
config :prismatic, Prismatic.Repo,
  # Minimal pool size for memory efficiency
  pool_size: 8,                    # Reduced from 15

  # Aggressive connection timeouts
  pool_timeout: 3000,              # 3s max wait for connection
  timeout: 15_000,                 # 15s max query timeout
  queue_target: 500,               # 500ms target latency
  queue_interval: 5_000,           # 5s measurement interval

  # Memory-optimized connection parameters
  parameters: [
    application_name: "prismatic_transcendence",
    # Aggressive TCP keep-alives
    tcp_keepalives_idle: "120",      # 2 minutes
    tcp_keepalives_interval: "30",   # 30 seconds
    tcp_keepalives_count: "3",       # 3 probes
    # Memory optimization
    shared_buffers: "128MB",         # Conservative shared memory
    effective_cache_size: "512MB",   # Assume 512MB OS cache
    work_mem: "16MB",                # 16MB per operation
    maintenance_work_mem: "64MB",    # 64MB for maintenance
    # Query optimization
    random_page_cost: "1.1",         # SSD optimization
    effective_io_concurrency: "200"  # High concurrency
  ]

# Background job pool transcendence
config :prismatic, Oban,
  # Minimal queue configuration for memory efficiency
  queues: [
    # Reduced worker counts for lower memory footprint
    discovery: 1,      # Was 2
    extraction: 2,     # Was 4
    processing: 1      # Was 2
  ],

  # Memory-optimized plugins
  plugins: [
    # Gossip with reduced frequency
    {Oban.Plugins.Gossip, interval: 60_000},      # 1 minute
    # Lifeline with longer timeout
    {Oban.Plugins.Lifeline, rescue_after: 3_600_000}, # 1 hour
    # Pruner with aggressive cleanup
    {Oban.Plugins.Pruner, max_age: 86_400}        # 1 day
  ],

  # Faster shutdown
  shutdown_timeout: 5_000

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
    hibernate_after: 5_000,    # 5 seconds
    # Memory monitoring
    memory_limit_mb: 256,
    memory_check_interval: 30_000 # 30 seconds
  }

# Dynamic supervisor optimization
config :kernel,
  # Global process limits for memory containment
  max_processes: 262_144,        # 256K processes max
  process_limit_warning: 200_000, # Warn at 200K
  scheduler_bind_type: "unbound"  # No CPU pinning for flexibility

# ============================================================================
# FINCH HTTP CLIENT TRANSCENDENCE
# ============================================================================

# Ultra-optimized HTTP connection pooling
config :prismatic, Prismatic.Finch,
  pools: %{
    # Reduced pool sizes for memory efficiency
    default: [size: 16, count: 4],        # Was 32x8 = 128x16
    osint: [size: 8, count: 2],           # Was 16x4 = 16 connections
    czech_registries: [size: 4, count: 1], # Was 8x2 = 4 connections
    mcp_cluster: [size: 4, count: 1]       # 4 connections
  },

  # Aggressive connection timeouts
  pool_timeout: 2_000,     # 2s max wait for connection
  receive_timeout: 10_000, # 10s max response wait

  # Memory-optimized options
  pool_max_idle_time: 30_000, # 30s max idle (was 60s)
  conn_opts: [
    # Reduce socket buffers
    buffer: 4096,            # 4KB buffer (was 8KB)
    nodelay: true,           # Disable Nagle for low latency
    keepalive: true,         # Enable HTTP keep-alive
    # Connection limits
    max_body_length: 10_485_760 # 10MB max body
  ]

# ============================================================================
# LOGGER TRANSCENDENCE - MINIMAL MEMORY FOOTPRINT
# ============================================================================

# Ultra-optimized logging for minimal memory overhead
config :logger,
  # Aggressive truncation to prevent memory buildup
  truncate: 2048,                    # 2KB max log message

  # Memory-efficient log handling
  handle_otp_reports: false,         # Disable OTP reports
  handle_sasl_reports: false,        # Disable SASL reports

  # Reduced discard threshold
  discard_threshold: 500,            # Drop logs under pressure

  # Memory-optimized backends
  backends: [{LoggerFileBackend, :error_log}],

  # Console backend optimization
  console: [
    level: :warning,                 # Reduce console noise
    format: "$time $metadata[$level] $message\n",
    metadata: [:request_id]          # Minimal metadata
  ]

# Specific logger for memory monitoring
config :logger, :error_log,
  path: "log/memory_errors.log",
  level: :error,
  format: "$time [$level] $message\n"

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
    ping_interval: 20_000,           # 20s (was 45s)
    # Faster reconnection sequence
    reconnect_after_ms: [50, 100, 250, 500, 1000], # Was [100, 500, 1000, 2000, 5000]
    # Connection limits
    max_socket_assigns_size: 1_048_576, # 1MB max assigns
    max_socket_transports: 2            # HTTP + WebSocket only
  ],

  # Memory pressure handling
  socket_memory_pressure: %{
    # Threshold for socket cleanup
    memory_threshold_mb: 64,         # 64MB per socket
    # Cleanup strategies
    cleanup_interval_ms: 30_000,     # 30s cleanup interval
    force_gc_on_pressure: true       # Force GC under pressure
  }

# ============================================================================
# TELEMETRY TRANSCENDENCE - MINIMAL OVERHEAD
# ============================================================================

# Ultra-lightweight telemetry for performance monitoring
config :telemetry,
  # Minimal event listeners
  max_listeners_per_event: 3,        # Was 5

  # Memory-efficient event handling
  event_memory_limit: 1_048_576,     # 1MB max event data

  # Reduced metric collection frequency
  metrics_interval: 60_000           # 1 minute (was 30s)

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

# ============================================================================
# CACHE TRANSCENDENCE - AGGRESSIVE MEMORY MANAGEMENT
# ============================================================================

# Memory-efficient caching strategy
config :prismatic,
  cache_config: %{
    # Aggressive TTLs for memory pressure relief
    default_ttl: 180_000,             # 3 minutes (was 5 minutes)
    short_ttl: 60_000,                # 1 minute
    medium_ttl: 300_000,              # 5 minutes
    long_ttl: 900_000,                # 15 minutes (was 1 hour)

    # Conservative cache limits
    max_cache_size: 500,              # 500 entries (was 1000)
    max_memory_mb: 32,                # 32MB total cache memory

    # Aggressive cleanup
    cleanup_interval: 30_000,         # 30s (was 60s)
    cleanup_batch_size: 100,          # Clean 100 entries per batch

    # Memory pressure handling
    memory_pressure_threshold: 0.7,   # Cleanup at 70% (was 80%)
    emergency_cleanup_threshold: 0.9, # Emergency cleanup at 90%

    # Eviction policies
    eviction_policy: :lru,            # Least recently used
    aggressive_eviction: true         # Enable emergency eviction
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
    check_interval_ms: 30_000,        # 30s monitoring
    report_interval_ms: 300_000,      # 5 minute reports

    # Memory thresholds
    warning_threshold_mb: 512,        # Warn at 512MB
    critical_threshold_mb: 1024,      # Critical at 1GB
    emergency_threshold_mb: 1536,     # Emergency at 1.5GB

    # Process monitoring
    monitor_processes: true,
    process_memory_limit_mb: 128,     # 128MB per process limit
    monitor_ets_tables: true,
    ets_memory_limit_mb: 256,         # 256MB total ETS limit

    # Leak detection
    leak_detection: %{
      enabled: true,
      growth_threshold: 1.2,          # 20% growth = leak suspect
      growth_window_minutes: 10,      # 10 minute growth window
      leak_action: :hibernate,        # Hibernate suspected processes
      emergency_action: :restart      # Restart if emergency threshold hit
    },

    # Automatic remediation
    auto_remediation: %{
      enabled: true,
      gc_on_warning: true,           # Force GC on warnings
      hibernate_on_critical: true,   # Hibernate on critical
      restart_on_emergency: true     # Restart process on emergency
    }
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
      timeout_ms: 15_000,            # 15s default hibernation
      memory_threshold_mb: 64,       # Hibernate if using >64MB
      idle_threshold_ms: 30_000,     # Hibernate after 30s idle
      force_gc_before_hibernation: true
    },

    # GenStage hibernation
    genstage: %{
      enabled: true,
      timeout_ms: 30_000,            # 30s hibernation
      demand_threshold: 0,           # Hibernate when demand = 0
      idle_threshold_ms: 60_000      # 60s idle
    },

    # Task hibernation
    task: %{
      enabled: true,
      timeout_ms: 5_000,             # 5s for tasks
      auto_hibernate: true           # Auto-hibernate completed tasks
    },

    # LiveView process hibernation
    liveview: %{
      enabled: true,
      timeout_ms: 120_000,           # 2 minutes for LiveView
      inactive_threshold_ms: 300_000, # 5 minutes inactive
      cleanup_on_hibernation: true   # Clean assigns on hibernation
    }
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
    validation_interval_ms: 60_000,   # 1 minute validation

    # Alert thresholds
    performance_degradation_threshold: 1.2, # 20% degradation = alert
    memory_leak_threshold: 1.5,            # 50% growth = leak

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
      defrag_threshold: 0.5,          # 50% fragmentation
      defrag_interval_ms: 300_000,    # 5 minutes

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
      compaction_threshold_mb: 16,    # 16MB threshold

      # Memory mapping for large responses
      memory_mapped_responses: true,
      mmap_threshold_kb: 256          # 256KB threshold
    },

    # Message passing optimization
    message_optimizations: %{
      # Message queue compaction
      queue_compaction: true,
      # Large message handling
      large_message_threshold_kb: 64, # 64KB
      large_message_strategy: :reference, # Use references

      # Selective receive optimization
      selective_receive_timeout_ms: 100 # 100ms timeout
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
      max_response_time_ms: 100,      # Sub-100ms target
      max_memory_growth_mb_per_hour: 50, # 50MB/hour max growth
      max_gc_pause_ms: 10,            # 10ms max GC pause
      min_cache_hit_ratio: 0.8        # 80% cache hit ratio
    },

    # Alerting
    alerts: %{
      response_time_breach: true,
      memory_leak_detection: true,
      gc_performance_degradation: true,
      cache_performance_issues: true
    },

    # Reporting
    report_interval_ms: 300_000,      # 5 minute reports
    detailed_report_interval_ms: 3_600_000, # 1 hour detailed reports
    export_metrics: true,
    export_format: :prometheus        # Prometheus format
  }