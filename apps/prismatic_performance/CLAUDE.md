# CLAUDE.md - Prismatic Performance

**Version**: 1.0.0
**Status**: Production - Performance Monitoring & Optimization
**Created**: 2026-03-08
**Authority**: ARCHER SUPREME

---

## Navigation

| Link | Description |
|------|-------------|
| [Main Project](../../CLAUDE.md) | Platform overview |
| [Apps Overview](../README.md) | All applications |
| [Prismatic Telemetry](../prismatic_telemetry/CLAUDE.md) | Metrics export and dashboarding |
| [Prismatic Safety](../prismatic_safety/CLAUDE.md) | Performance-based circuit breaking |
| [Prismatic Web](../prismatic_web/CLAUDE.md) | Performance dashboard LiveView |
| [Prismatic Health](../prismatic_health/CLAUDE.md) | Health monitoring system |

---

## Overview

**Prismatic Performance** is the platform's comprehensive performance monitoring, optimization, and resource management application. It provides real-time memory monitoring, database query optimization, resource cleanup, and telemetry integration for maintaining the platform's sub-250ms page load standard. The system continuously monitors system resources and proactively identifies performance bottlenecks before they impact users.

### Core Principles

| Principle | Implementation |
|-----------|----------------|
| **Proactive Monitoring** | Continuous performance assessment with predictive alerting |
| **Sub-250ms Standard** | Strict performance SLA enforcement with automatic optimization |
| **Resource Efficiency** | Memory optimization and automated resource cleanup |
| **Database Performance** | Query optimization with automatic index recommendations |
| **Real-time Alerting** | Threshold-based alerts for performance degradation |
| **Zero Performance Debt** | Continuous optimization prevents performance regression |

### Key Features

- **Real-time Memory Monitoring** - BEAM memory tracking with GC optimization recommendations
- **Database Query Optimization** - Automatic query plan analysis and index recommendations
- **Resource Cleanup Engine** - Periodic cleanup of stale resources (ETS tables, temp files, caches)
- **Performance Threshold Monitoring** - Sub-250ms page load enforcement with automated alerts
- **Telemetry Aggregation** - Statistical aggregation of performance metrics for trend analysis
- **Optimization Recommendations** - AI-driven performance improvement suggestions
- **Performance Dashboard** - Real-time performance visualization and historical trending

---

## Architecture

### System Composition

```
Prismatic Performance System
├── PrismaticPerformance (Facade)           # Main public API and coordination
├── Monitor (GenServer)                     # System-wide performance monitoring
├── Memory Monitor (GenServer)              # BEAM memory usage tracking and optimization
├── Database Optimizer (GenServer)          # Query analysis and optimization recommendations
├── Resource Cleaner (GenServer)           # Periodic resource cleanup and management
├── Threshold Manager (GenServer)           # Performance threshold monitoring and alerting
├── Optimization Engine                     # Performance improvement recommendation engine
└── Telemetry Integration                   # Metrics export and aggregation
```

### OTP Supervision Tree

```elixir
PrismaticPerformance.Application
├── PrismaticPerformance.Monitor                  # Master performance monitor GenServer
├── PrismaticPerformance.MemoryMonitor            # Memory usage tracking GenServer
├── PrismaticPerformance.DatabaseOptimizer        # Database performance GenServer
├── PrismaticPerformance.ResourceCleaner          # Resource cleanup GenServer
├── PrismaticPerformance.ThresholdManager         # Performance threshold GenServer
└── Registry (PrismaticPerformance.MetricRegistry) # Performance metric process registry
```

### Core Modules

| Module | Purpose |
|--------|---------|
| `PrismaticPerformance` | Main facade - performance monitoring and optimization API |
| `PrismaticPerformance.Application` | OTP application supervisor with fault tolerance |
| `PrismaticPerformance.Monitor` | System-wide performance monitoring and coordination |
| `PrismaticPerformance.MemoryMonitor` | BEAM memory usage tracking and GC optimization |
| `PrismaticPerformance.DatabaseOptimizer` | Database query analysis and optimization recommendations |
| `PrismaticPerformance.ResourceCleaner` | Periodic resource cleanup and lifecycle management |
| `PrismaticPerformance.ThresholdManager` | Performance threshold monitoring and alerting |
| `PrismaticPerformance.OptimizationEngine` | Performance improvement recommendation engine |
| `PrismaticPerformance.TelemetryIntegration` | Metrics export and platform telemetry integration |

---

## Performance Monitoring

### System-Wide Performance Metrics

```elixir
# Get comprehensive system performance metrics
{:ok, metrics} = PrismaticPerformance.system_metrics()

%{
  overall_health_score: 0.92,           # 0.0-1.0 overall performance score
  page_load_time: %{
    avg_ms: 187.3,                      # Average page load time
    p95_ms: 234.7,                      # 95th percentile
    p99_ms: 289.1,                      # 99th percentile
    sla_compliance: 0.97                # % under 250ms SLA
  },
  server_render_time: %{
    avg_ms: 45.2,                       # Average server render time
    p95_ms: 78.1,                       # 95th percentile
    p99_ms: 95.3,                       # 99th percentile
    sla_compliance: 1.0                 # % under 100ms SLA
  },
  memory_usage: %{
    total_mb: 512.0,                    # Total allocated memory
    used_mb: 387.4,                     # Currently used memory
    usage_percent: 75.7,                # Memory utilization percentage
    gc_frequency: 0.3,                  # GC events per second
    gc_efficiency: 0.89                 # GC efficiency score
  },
  database_performance: %{
    avg_query_time_ms: 12.7,           # Average database query time
    slow_queries_per_hour: 2.1,        # Queries > 100ms threshold
    connection_pool_usage: 0.67,       # Pool utilization
    cache_hit_ratio: 0.94              # Database cache efficiency
  },
  resource_efficiency: %{
    ets_table_count: 247,              # Active ETS tables
    process_count: 1893,               # Active processes
    port_count: 45,                    # Open ports
    temp_file_count: 12,               # Temporary files
    cleanup_effectiveness: 0.96        # Resource cleanup efficiency
  },
  performance_trends: %{
    direction: :improving,              # :improving, :stable, :degrading
    velocity: 0.05,                     # Rate of change per hour
    prediction_24h: 0.94               # Predicted score in 24 hours
  }
}
```

### Real-time Performance Monitoring

```elixir
# Start real-time monitoring with custom thresholds
{:ok, monitor_pid} = PrismaticPerformance.start_monitoring([
  check_interval: :timer.seconds(30),
  page_load_threshold_ms: 250,
  server_render_threshold_ms: 100,
  memory_threshold_percent: 80.0,
  database_threshold_ms: 50,
  alert_channels: [:email, :slack]
])

# Get current monitoring status
{:ok, status} = PrismaticPerformance.get_monitoring_status()

%{
  monitor_pid: monitor_pid,
  started_at: ~U[2026-03-08 10:00:00Z],
  checks_performed: 1247,
  alerts_triggered: 3,
  last_check: ~U[2026-03-08 14:30:00Z],
  next_check: ~U[2026-03-08 14:30:30Z],
  thresholds: %{
    page_load_ms: 250,
    server_render_ms: 100,
    memory_percent: 80.0,
    database_ms: 50
  },
  current_values: %{
    page_load_ms: 198.7,
    server_render_ms: 67.3,
    memory_percent: 72.1,
    database_ms: 23.4
  }
}
```

---

## Memory Monitoring & Optimization

### BEAM Memory Analysis

```elixir
# Comprehensive memory monitoring and analysis
{:ok, memory_report} = PrismaticPerformance.memory_report()

%{
  overall_status: :healthy,             # :healthy, :warning, :critical
  total_memory_mb: 512.0,              # Total system memory allocated
  beam_memory_breakdown: %{
    processes: %{mb: 156.7, percent: 30.6},
    system: %{mb: 89.3, percent: 17.4},
    atom: %{mb: 12.4, percent: 2.4},
    binary: %{mb: 45.8, percent: 8.9},
    code: %{mb: 78.2, percent: 15.3},
    ets: %{mb: 67.1, percent: 13.1}
  },
  gc_statistics: %{
    minor_gcs_per_second: 15.3,         # Minor garbage collections
    major_gcs_per_second: 0.8,          # Major garbage collections
    words_reclaimed_per_second: 892456, # Memory reclaimed rate
    gc_efficiency: 0.89,                # GC efficiency score
    avg_gc_pause_ms: 2.7                # Average GC pause time
  },
  memory_trends: %{
    growth_rate_mb_per_hour: 12.3,      # Memory growth trend
    predicted_oom_hours: nil,           # Hours until OOM (if trending up)
    fragmentation_ratio: 0.15,          # Memory fragmentation level
    optimization_potential_mb: 67.4     # Potential memory savings
  },
  optimization_recommendations: [
    %{
      type: :gc_tuning,
      description: "Increase minor GC frequency to reduce memory pressure",
      impact: :medium,
      effort: :low,
      estimated_savings_mb: 23.7
    },
    %{
      type: :binary_optimization,
      description: "Optimize large binary handling in file processing",
      impact: :high,
      effort: :medium,
      estimated_savings_mb: 31.2
    }
  ]
}
```

### Memory Optimization

```elixir
# Apply memory optimization recommendations
{:ok, optimization_result} = PrismaticPerformance.optimize_memory([
  apply_gc_tuning: true,
  optimize_binaries: true,
  cleanup_stale_processes: true,
  compact_ets_tables: true
])

%{
  optimizations_applied: [
    %{type: :gc_tuning, result: :success, savings_mb: 21.4},
    %{type: :binary_optimization, result: :success, savings_mb: 28.9},
    %{type: :process_cleanup, result: :success, processes_cleaned: 47},
    %{type: :ets_compaction, result: :success, tables_compacted: 12}
  ],
  total_savings_mb: 50.3,
  memory_before_mb: 387.4,
  memory_after_mb: 337.1,
  optimization_time_ms: 234.7,
  performance_impact: :negligible
}

# Force garbage collection with analysis
{:ok, gc_result} = PrismaticPerformance.force_gc_analysis()

%{
  gc_triggered: true,
  memory_before_mb: 387.4,
  memory_after_mb: 341.8,
  memory_reclaimed_mb: 45.6,
  gc_time_ms: 127.3,
  processes_affected: 1247,
  efficiency_score: 0.91
}
```

---

## Database Performance Optimization

### Query Analysis & Optimization

```elixir
# Analyze database query performance
{:ok, query_analysis} = PrismaticPerformance.analyze_database_performance([
  analyze_period: :hours_24,
  include_query_plans: true,
  min_execution_time_ms: 10
])

%{
  overall_performance_score: 0.87,
  query_statistics: %{
    total_queries: 145672,
    avg_execution_time_ms: 23.7,
    slow_queries_count: 89,             # Queries > 100ms
    very_slow_queries_count: 12,        # Queries > 1000ms
    queries_per_second_avg: 1.68
  },
  slowest_queries: [
    %{
      sql_hash: "abc123def456",
      avg_time_ms: 1247.3,
      execution_count: 23,
      table_scans: 3,
      missing_indexes: ["users.email", "orders.created_at"],
      optimization_potential: :high
    },
    %{
      sql_hash: "def456ghi789",
      avg_time_ms: 567.8,
      execution_count: 156,
      table_scans: 1,
      missing_indexes: ["products.category_id"],
      optimization_potential: :medium
    }
  ],
  index_recommendations: [
    %{
      table: "users",
      columns: ["email"],
      type: :btree,
      estimated_improvement: :high,
      size_estimate_mb: 12.3,
      creation_time_estimate_minutes: 2.1
    },
    %{
      table: "orders",
      columns: ["created_at", "status"],
      type: :composite,
      estimated_improvement: :medium,
      size_estimate_mb: 45.7,
      creation_time_estimate_minutes: 8.4
    }
  ],
  connection_pool_analysis: %{
    pool_size: 20,
    avg_utilization_percent: 67.3,
    max_utilization_percent: 89.1,
    wait_time_avg_ms: 12.7,
    recommendations: [
      "Consider increasing pool size to 25 for peak load handling"
    ]
  }
}
```

### Automatic Index Creation

```elixir
# Apply database optimizations automatically
{:ok, optimization_result} = PrismaticPerformance.optimize_database([
  create_recommended_indexes: true,
  analyze_query_plans: true,
  optimize_connection_pool: true,
  update_statistics: true
])

%{
  indexes_created: [
    %{
      table: "users",
      columns: ["email"],
      name: "idx_users_email",
      creation_time_ms: 2134.7,
      size_mb: 11.8,
      status: :success
    }
  ],
  query_plan_optimizations: [
    %{
      sql_hash: "abc123def456",
      old_cost: 15847.3,
      new_cost: 234.7,
      improvement_percent: 98.5,
      status: :success
    }
  ],
  pool_optimizations: %{
    old_size: 20,
    new_size: 25,
    configuration_updated: true
  },
  statistics_updated: true,
  total_optimization_time_ms: 8947.2,
  estimated_daily_savings_ms: 45672.1
}
```

---

## Resource Cleanup & Management

### Automated Resource Cleanup

```elixir
# Execute comprehensive resource cleanup
{:ok, cleanup_report} = PrismaticPerformance.cleanup_resources([
  cleanup_types: [:ets_tables, :temporary_files, :expired_caches, :stale_processes],
  dry_run: false,
  force_cleanup: false
])

%{
  cleanup_started_at: ~U[2026-03-08 14:30:00Z],
  cleanup_completed_at: ~U[2026-03-08 14:30:47Z],
  total_cleanup_time_ms: 47234.7,
  resources_cleaned: %{
    ets_tables: %{
      scanned: 247,
      cleaned: 23,
      space_reclaimed_mb: 12.7,
      tables_cleaned: [
        "cache_temp_data_20260307",
        "session_store_expired",
        "metric_buffer_old"
      ]
    },
    temporary_files: %{
      scanned: 156,
      deleted: 34,
      space_reclaimed_mb: 89.3,
      files_by_age: %{
        "older_than_24h" => 12,
        "older_than_7d" => 15,
        "older_than_30d" => 7
      }
    },
    expired_caches: %{
      cache_systems: [:application_cache, :query_cache, :session_cache],
      entries_cleaned: 1247,
      space_reclaimed_mb: 34.8,
      cache_hit_ratio_improvement: 0.07
    },
    stale_processes: %{
      processes_scanned: 1893,
      processes_terminated: 12,
      memory_reclaimed_mb: 23.4,
      process_types: ["expired_sessions", "abandoned_tasks", "timeout_workers"]
    }
  },
  performance_impact: %{
    cpu_usage_during_cleanup: 0.23,     # 23% CPU usage
    memory_usage_spike_mb: 15.7,        # Temporary memory increase
    system_responsiveness: 0.98,        # No significant impact
    user_facing_impact: :none
  },
  recommendations: [
    "Schedule cleanup every 6 hours during low-traffic periods",
    "Increase temporary file retention policy from 24h to 48h",
    "Consider implementing proactive cache eviction"
  ]
}
```

### Resource Monitoring

```elixir
# Monitor resource usage continuously
{:ok, resource_status} = PrismaticPerformance.get_resource_status()

%{
  resource_health_score: 0.93,
  ets_tables: %{
    total_count: 224,
    total_size_mb: 67.1,
    largest_tables: [
      %{name: "user_session_store", size_mb: 12.7, memory_type: :ram},
      %{name: "query_result_cache", size_mb: 8.9, memory_type: :ram}
    ],
    cleanup_candidates: 8,
    next_cleanup: ~U[2026-03-08 20:00:00Z]
  },
  processes: %{
    total_count: 1847,
    by_type: %{
      gen_server: 234,
      supervisor: 45,
      task: 89,
      worker: 1479
    },
    memory_usage_mb: 156.7,
    stale_processes: 3,
    zombie_processes: 0
  },
  temporary_files: %{
    total_count: 122,
    total_size_mb: 234.8,
    by_age: %{
      "< 1h" => 23,
      "1h - 24h" => 67,
      "24h - 7d" => 28,
      "> 7d" => 4
    },
    cleanup_candidates: 32
  },
  caches: %{
    active_caches: ["application", "query", "session", "static"],
    total_size_mb: 89.3,
    hit_ratios: %{
      application: 0.94,
      query: 0.87,
      session: 0.91,
      static: 0.98
    },
    expired_entries: 234
  }
}
```

---

## Performance Optimization Engine

### AI-Driven Optimization Recommendations

```elixir
# Get intelligent optimization recommendations
{:ok, recommendations} = PrismaticPerformance.get_optimization_recommendations([
  analysis_period: :days_7,
  include_predictions: true,
  priority_filter: [:high, :medium],
  impact_threshold: 0.1
])

%{
  analysis_summary: %{
    performance_trend: :stable,
    bottlenecks_identified: 7,
    optimization_opportunities: 12,
    predicted_impact: 0.23              # 23% performance improvement potential
  },
  recommendations: [
    %{
      id: "opt_001",
      type: :database_optimization,
      priority: :high,
      title: "Optimize user query performance with composite index",
      description: "Create composite index on users(email, status) to improve login query performance",
      impact_score: 0.35,               # 35% improvement for this operation
      implementation_effort: :low,
      estimated_time_hours: 2,
      affected_operations: ["user_login", "user_status_check"],
      implementation_steps: [
        "CREATE INDEX CONCURRENTLY idx_users_email_status ON users(email, status)",
        "ANALYZE users",
        "Monitor query performance for 24 hours"
      ],
      rollback_plan: "DROP INDEX idx_users_email_status",
      risk_level: :low
    },
    %{
      id: "opt_002",
      type: :memory_optimization,
      priority: :medium,
      title: "Optimize ETS table memory usage",
      description: "Implement automatic cleanup for expired session data in ETS tables",
      impact_score: 0.18,               # 18% memory usage improvement
      implementation_effort: :medium,
      estimated_time_hours: 8,
      affected_operations: ["session_management", "cache_operations"],
      memory_savings_mb: 45.7,
      cpu_overhead_percent: 2.1
    }
  ],
  performance_predictions: %{
    if_all_applied: %{
      page_load_improvement_percent: 23.4,
      memory_savings_mb: 78.9,
      database_performance_improvement: 0.41,
      estimated_cost_savings_monthly: 234.56
    },
    by_priority: %{
      high_only: %{improvement_percent: 18.7, effort_hours: 12},
      medium_only: %{improvement_percent: 12.3, effort_hours: 24}
    }
  }
}
```

### Automatic Optimization

```elixir
# Apply optimizations automatically based on configuration
{:ok, auto_optimization} = PrismaticPerformance.auto_optimize([
  max_risk_level: :medium,
  max_effort_hours: 4,
  apply_database_optimizations: true,
  apply_memory_optimizations: true,
  apply_resource_cleanup: true,
  notification_channels: [:email, :slack]
])

%{
  optimizations_applied: [
    %{
      id: "opt_001",
      type: :database_optimization,
      status: :success,
      execution_time_hours: 1.8,
      actual_impact: 0.32,              # Actual vs predicted: 0.35
      verification_status: :passed
    }
  ],
  optimizations_skipped: [
    %{
      id: "opt_003",
      reason: "exceeds_effort_threshold",
      estimated_hours: 16,
      max_allowed_hours: 4
    }
  ],
  overall_result: %{
    performance_improvement_percent: 19.2,
    memory_savings_mb: 31.4,
    execution_time_hours: 1.8,
    rollback_available: true,
    monitoring_period_hours: 24
  },
  next_optimization_window: ~U[2026-03-09 02:00:00Z]
}
```

---

## Configuration

### Application Configuration

```elixir
config :prismatic_performance,
  # Core monitoring settings
  monitoring: %{
    enabled: true,
    check_interval: :timer.seconds(30),   # Performance check frequency
    metrics_retention_hours: 72,          # Metrics retention period
    alert_cooldown_minutes: 15            # Minimum time between alerts
  },

  # Performance thresholds (strict SLA enforcement)
  thresholds: %{
    page_load_ms: 250,                    # Page load SLA threshold
    server_render_ms: 100,                # Server render SLA threshold
    database_query_ms: 50,                # Database query SLA threshold
    memory_usage_percent: 80.0,           # Memory usage alert threshold
    gc_pause_ms: 10,                      # GC pause time threshold
    api_response_ms: 500                  # API response time threshold
  },

  # Memory monitoring configuration
  memory_monitoring: %{
    enabled: true,
    check_interval: :timer.seconds(15),   # Memory check frequency
    gc_analysis: true,                     # Enable GC analysis
    optimization_suggestions: true,       # Provide optimization recommendations
    auto_cleanup_enabled: false,          # Automatic memory cleanup
    fragmentation_threshold: 0.3          # Memory fragmentation alert threshold
  },

  # Database optimization settings
  database_optimization: %{
    enabled: true,
    slow_query_threshold_ms: 100,         # Slow query detection threshold
    analyze_query_plans: true,            # Enable query plan analysis
    auto_index_creation: false,           # Automatic index creation
    index_recommendation: true,           # Provide index recommendations
    connection_pool_monitoring: true      # Monitor connection pool performance
  },

  # Resource cleanup configuration
  resource_cleanup: %{
    enabled: true,
    cleanup_interval: :timer.hours(6),    # Cleanup frequency
    ets_table_cleanup: true,              # Clean up stale ETS tables
    temporary_file_cleanup: true,         # Clean up temporary files
    cache_cleanup: true,                  # Clean up expired cache entries
    process_cleanup: true,                # Clean up stale processes
    cleanup_during_low_traffic: true      # Schedule cleanup during low traffic
  },

  # Optimization engine settings
  optimization_engine: %{
    enabled: true,
    auto_optimization: false,             # Automatic optimization application
    max_risk_level: :medium,              # Maximum risk level for auto-optimization
    max_effort_hours: 4,                  # Maximum effort for auto-optimization
    analysis_period_days: 7,              # Performance analysis window
    prediction_enabled: true,             # Enable performance predictions
    ml_recommendations: true              # Machine learning recommendations
  },

  # Alert configuration
  alerts: %{
    enabled: true,
    channels: [:email, :slack],           # Alert delivery channels
    email_recipients: ["ops@example.com"],
    slack_webhook_url: {:system, "SLACK_PERFORMANCE_WEBHOOK"},
    threshold_breach_alerts: true,
    optimization_completion_alerts: true,
    cleanup_summary_alerts: false
  },

  # Telemetry integration
  telemetry: %{
    enabled: true,
    export_to_platform: true,            # Export to platform telemetry
    metric_prefix: "performance",
    detailed_metrics: true,
    event_emission: true
  }
```

### Environment Variables

```bash
# Performance monitoring configuration
export PRISMATIC_PERFORMANCE_ENABLED=true
export PRISMATIC_PERFORMANCE_CHECK_INTERVAL=30000
export PRISMATIC_PERFORMANCE_PAGE_LOAD_THRESHOLD=250
export PRISMATIC_PERFORMANCE_MEMORY_THRESHOLD=80

# Database optimization settings
export PRISMATIC_PERFORMANCE_DB_SLOW_QUERY_THRESHOLD=100
export PRISMATIC_PERFORMANCE_AUTO_INDEX_CREATION=false

# Alert configuration
export SLACK_PERFORMANCE_WEBHOOK="https://hooks.slack.com/..."
export PERFORMANCE_ALERT_EMAIL="ops@example.com"

# Resource cleanup settings
export PRISMATIC_PERFORMANCE_CLEANUP_INTERVAL=21600  # 6 hours
export PRISMATIC_PERFORMANCE_AUTO_CLEANUP=true
```

---

## API Integration

### Auto-Discovered Endpoints

All Performance functions are automatically exposed through the Prismatic API:

| HTTP Method | Endpoint | Description |
|-------------|----------|-------------|
| GET | `/api/v1/performance/system_metrics` | Get comprehensive system performance metrics |
| GET | `/api/v1/performance/memory_report` | Get detailed memory analysis and recommendations |
| POST | `/api/v1/performance/optimize_memory` | Apply memory optimization recommendations |
| GET | `/api/v1/performance/database_analysis` | Get database performance analysis |
| POST | `/api/v1/performance/optimize_database` | Apply database optimization recommendations |
| POST | `/api/v1/performance/cleanup_resources` | Execute resource cleanup with options |
| GET | `/api/v1/performance/optimization_recommendations` | Get AI-driven optimization recommendations |
| POST | `/api/v1/performance/auto_optimize` | Apply automatic optimizations within constraints |
| GET | `/api/v1/performance/monitoring_status` | Get current performance monitoring status |

### API Usage Examples

```bash
# Get system performance metrics
curl "http://localhost:4004/api/v1/performance/system_metrics"

# Get memory optimization recommendations
curl "http://localhost:4004/api/v1/performance/memory_report?include_recommendations=true"

# Execute resource cleanup
curl -X POST "http://localhost:4004/api/v1/performance/cleanup_resources" \
  -H "Content-Type: application/json" \
  -d '{
    "cleanup_types": ["ets_tables", "temporary_files"],
    "dry_run": false
  }'

# Get optimization recommendations
curl "http://localhost:4004/api/v1/performance/optimization_recommendations?priority=high,medium&analysis_period=7d"
```

---

## Telemetry Integration

### Telemetry Events

```elixir
# Performance monitoring events
[:prismatic_performance, :monitor, :check, :completed]
[:prismatic_performance, :threshold, :breached]
[:prismatic_performance, :optimization, :applied]

# Memory monitoring events
[:prismatic_performance, :memory, :analysis, :completed]
[:prismatic_performance, :memory, :gc, :forced]
[:prismatic_performance, :memory, :optimization, :applied]

# Database optimization events
[:prismatic_performance, :database, :query_analyzed]
[:prismatic_performance, :database, :index_created]
[:prismatic_performance, :database, :optimization, :completed]

# Resource cleanup events
[:prismatic_performance, :cleanup, :started]
[:prismatic_performance, :cleanup, :completed]
[:prismatic_performance, :resources, :cleaned]
```

### Metrics Collection

| Metric | Type | Description |
|--------|------|-------------|
| `performance.page_load.duration` | Histogram | Page load time distribution |
| `performance.server_render.duration` | Histogram | Server render time distribution |
| `performance.memory.usage` | Gauge | Memory usage percentage |
| `performance.database.query_duration` | Histogram | Database query execution time |
| `performance.gc.pause_time` | Histogram | Garbage collection pause duration |
| `performance.cleanup.resources_freed` | Counter | Resources cleaned up by type |
| `performance.optimization.impact` | Gauge | Performance improvement from optimizations |

---

## Testing

### Test Structure

```
test/
├── prismatic_performance_test.exs                      # Main facade tests
├── prismatic_performance/
│   ├── monitor_test.exs                                # Performance monitor tests
│   ├── memory_monitor_test.exs                         # Memory monitoring tests
│   ├── database_optimizer_test.exs                     # Database optimization tests
│   ├── resource_cleaner_test.exs                       # Resource cleanup tests
│   ├── threshold_manager_test.exs                      # Threshold monitoring tests
│   ├── optimization_engine_test.exs                    # Optimization engine tests
│   └── telemetry_integration_test.exs                  # Telemetry integration tests
├── integration/
│   ├── performance_monitoring_integration_test.exs     # End-to-end monitoring tests
│   ├── optimization_workflow_integration_test.exs      # Full optimization workflow tests
│   └── sla_compliance_integration_test.exs             # SLA compliance validation tests
└── support/
    ├── test_helpers.ex                                 # Shared test utilities
    └── performance_fixtures.ex                         # Test data and scenarios
```

### Running Tests

```bash
# Run all performance tests
mix test apps/prismatic_performance/test/

# Run specific component tests
mix test apps/prismatic_performance/test/prismatic_performance/memory_monitor_test.exs

# Run integration tests
mix test apps/prismatic_performance/test/integration/

# Run performance benchmarks
mix test apps/prismatic_performance/test/ --include benchmark

# Run with coverage
mix test --cover
```

---

## Performance SLA Monitoring

### SLA Compliance Tracking

The platform enforces strict performance SLAs with continuous monitoring:

| Metric | SLA Target | Enforcement |
|--------|------------|-------------|
| **Page Load Time** | < 250ms | 95th percentile compliance required |
| **Server Render Time** | < 100ms | 99th percentile compliance required |
| **Database Query Time** | < 50ms | Average compliance required |
| **API Response Time** | < 500ms | 95th percentile compliance required |
| **Memory Usage** | < 80% | Continuous compliance required |

### SLA Violation Handling

```elixir
# Automatic SLA violation response
defmodule PrismaticPerformance.SlaViolationHandler do
  def handle_violation(metric, current_value, threshold) do
    case metric do
      :page_load_time when current_value > threshold ->
        # Immediate optimization response
        PrismaticPerformance.emergency_optimize([
          :enable_aggressive_caching,
          :optimize_critical_queries,
          :increase_worker_pool_size
        ])

      :memory_usage when current_value > threshold ->
        # Immediate memory cleanup
        PrismaticPerformance.emergency_memory_cleanup([
          :force_gc_all_processes,
          :cleanup_all_caches,
          :terminate_stale_processes
        ])

      _ ->
        # Standard alert and monitoring
        PrismaticPerformance.send_alert(metric, current_value, threshold)
    end
  end
end
```

---

## Links

| Category | Link | Description |
|----------|------|-------------|
| **Platform** | [Main CLAUDE.md](../../CLAUDE.md) | Platform overview and navigation |
| **Integration** | [Prismatic Telemetry](../prismatic_telemetry/CLAUDE.md) | Metrics export and dashboarding |
| **Integration** | [Prismatic Safety](../prismatic_safety/CLAUDE.md) | Performance-based circuit breaking |
| **Integration** | [Prismatic Web](../prismatic_web/CLAUDE.md) | Performance dashboard LiveView |
| **Integration** | [Prismatic Health](../prismatic_health/CLAUDE.md) | Health monitoring system |
| **API Integration** | [Prismatic API](../prismatic_api/CLAUDE.md) | Auto-introspecting REST API |
| **Development** | [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development framework |

---

## Troubleshooting

### Common Issues

#### Performance Threshold Violations
```elixir
# Check current performance status
{:ok, metrics} = PrismaticPerformance.system_metrics()
Logger.info("Current performance: #{inspect(metrics)}")

# Force performance optimization
{:ok, result} = PrismaticPerformance.emergency_optimize([
  :optimize_memory,
  :optimize_database,
  :cleanup_resources
])
```

#### Memory Usage Spikes
```elixir
# Analyze memory usage patterns
{:ok, memory_analysis} = PrismaticPerformance.analyze_memory_spike([
  analysis_period: :minutes_30,
  include_gc_analysis: true,
  include_process_analysis: true
])

# Apply emergency memory optimization
{:ok, result} = PrismaticPerformance.emergency_memory_cleanup([
  force_gc: true,
  cleanup_caches: true,
  terminate_stale: true
])
```

#### Database Performance Degradation
```elixir
# Identify slow queries
{:ok, slow_queries} = PrismaticPerformance.identify_slow_queries([
  threshold_ms: 100,
  analysis_period: :minutes_15
])

# Apply emergency database optimization
{:ok, result} = PrismaticPerformance.emergency_database_optimize([
  create_critical_indexes: true,
  update_query_plans: true,
  increase_connection_pool: true
])
```

---

**Built with precision. Optimized for excellence. Performance SLA guaranteed.**

**ARCHER SUPREME Mission: Prismatic Performance v1.0 - Sub-250ms Performance Excellence**
*Version 1.0.0 | Real-time Monitoring | AI-Driven Optimization | 2026-03-08*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)