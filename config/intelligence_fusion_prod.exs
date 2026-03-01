# Intelligence Fusion Production Configuration
# Configuration for the Intelligence Fusion production deployment
# This file is loaded during production deployment to configure
# the Intelligence Fusion MVP with proper telemetry, health monitoring,
# and production-grade session management.

import Config

# Intelligence Fusion Production Settings
config :prismatic_intelligence_fusion,
  # Session Management
  session_timeout: 3_600_000,  # 1 hour
  max_concurrent_sessions: 100,
  max_restarts: 5,
  max_seconds: 60,

  # Pipeline Configuration
  osint_execution_timeout: 300_000,  # 5 minutes
  dd_integration_timeout: 180_000,   # 3 minutes
  academy_generation_timeout: 120_000, # 2 minutes
  trinity_verification_timeout: 60_000, # 1 minute

  # Real-time Updates
  refresh_interval: 2_000,  # 2 seconds
  pubsub_topics: [
    "intelligence:fusion:*",
    "osint:execution:*",
    "dd:pipeline:*",
    "academy:generation:*",
    "trinity:verification:*"
  ],

  # Production Pipeline Components
  enable_real_osint: true,
  enable_real_dd: true,
  enable_real_academy: true,
  enable_trinity_gate: true,
  enable_knowledge_graph: true,

  # Monitoring & Telemetry
  telemetry_metrics: [
    "intelligence_fusion.session.started",
    "intelligence_fusion.session.completed",
    "intelligence_fusion.session.failed",
    "intelligence_fusion.osint.execution_time",
    "intelligence_fusion.dd.integration_time",
    "intelligence_fusion.academy.generation_time",
    "intelligence_fusion.trinity.verification_time",
    "intelligence_fusion.pipeline.total_time"
  ],

  # Health Checks
  health_check_interval: 30_000, # 30 seconds
  health_check_timeout: 5_000,   # 5 seconds

  # Performance Thresholds
  performance_thresholds: %{
    session_startup: 5_000,        # 5 seconds
    osint_per_tool: 30_000,       # 30 seconds per tool
    dd_entity_creation: 10_000,   # 10 seconds
    academy_case_generation: 15_000, # 15 seconds
    total_pipeline: 600_000       # 10 minutes total
  }

# PubSub Configuration for Intelligence Fusion
config :prismatic_intelligence_fusion, :pubsub,
  adapter: Phoenix.PubSub.PG2,
  pool_size: 10,
  name: PrismaticIntelligenceFusion.PubSub

# Telemetry Configuration
config :prismatic_intelligence_fusion, :telemetry,
  metrics_reporters: [
    {Telemetry.Metrics.ConsoleReporter, []},
    {Telemetry.Metrics.PrometheusReporter, []}
  ]

# Production Logging Configuration
config :logger, :console,
  format: "$time [$level] $metadata$message\n",
  metadata: [:session_id, :entity_type, :workflow_phase, :request_id]

# ETS Configuration for Production
config :prismatic_intelligence_fusion, :ets,
  read_concurrency: true,
  write_concurrency: true,
  compressed: true

# Production Database Pool Configuration
config :prismatic_intelligence_fusion, :database,
  pool_size: 20,
  queue_target: 5000,
  queue_interval: 1000

# KuzuDB Knowledge Graph Configuration
config :prismatic_intelligence_fusion, :knowledge_graph,
  enable_real_time_updates: true,
  batch_size: 100,
  update_interval: 5_000,  # 5 seconds
  connection_pool_size: 5