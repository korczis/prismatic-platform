# Transcendence Production Seed Data
# ARCHER SUPREME Mission Delta-001 Phase 4
#
# Seeds initial configuration and reference data for production transcendence system
# Run with: mix run priv/repo/seeds_transcendence.exs

require Logger

alias Prismatic.Repo

Logger.info("[Transcendence Seeds] Starting transcendence system seed data")

# ============================================================================
# Safety System Reference Data
# ============================================================================

Logger.info("[Transcendence Seeds] Seeding safety system reference data")

# Quality floor thresholds
quality_thresholds = %{
  critical: 95.0,
  warning: 98.0,
  minimum: 100.0,
  grace_period_ms: 0
}

# Emergency response configuration
emergency_config = %{
  max_response_time_ms: 100,
  rollback_strategies: [:immediate, :gradual, :manual],
  notification_channels: [:slack, :email, :sms, :pagerduty, :dashboard]
}

# Safety coordinator policies
safety_policies = %{
  authority_levels: [:supreme, :high, :medium, :low],
  intervention_modes: [:automatic, :manual, :advisory],
  validation_intervals_ms: [10_000, 30_000, 60_000, 300_000]
}

# ============================================================================
# Deployment Strategies Reference Data
# ============================================================================

Logger.info("[Transcendence Seeds] Seeding deployment strategy configurations")

deployment_strategies = [
  %{
    name: "blue_green",
    description: "Zero-downtime deployment with instant rollback",
    default_config: %{
      environment_warmup_ms: 120_000,
      traffic_switch_duration_ms: 10_000,
      validation_duration_ms: 300_000,
      rollback_threshold: 0.98
    },
    use_cases: ["Production releases", "Critical updates", "High-traffic systems"],
    risk_level: "low",
    resource_multiplier: 2.0
  },
  %{
    name: "rolling_update",
    description: "Gradual deployment across nodes",
    default_config: %{
      batch_size_percentage: 25,
      batch_delay_ms: 30_000,
      health_check_timeout_ms: 60_000,
      rollback_threshold: 0.95
    },
    use_cases: ["Standard updates", "Resource-constrained environments", "Gradual rollouts"],
    risk_level: "medium",
    resource_multiplier: 1.0
  },
  %{
    name: "canary_release",
    description: "Limited exposure deployment with monitoring",
    default_config: %{
      initial_traffic_percentage: 5,
      increment_percentage: 10,
      increment_delay_ms: 180_000,
      max_traffic_percentage: 50,
      rollback_threshold: 0.99
    },
    use_cases: ["High-risk changes", "New feature validation", "Performance testing"],
    risk_level: "low",
    resource_multiplier: 1.2
  }
]

# ============================================================================
# Alert Escalation Policies
# ============================================================================

Logger.info("[Transcendence Seeds] Seeding alert escalation policies")

escalation_policies = [
  %{
    level: :emergency,
    description: "Critical system failures requiring immediate response",
    steps: [
      %{delay_seconds: 0, channels: [:slack, :sms, :pagerduty, :dashboard]},
      %{delay_seconds: 60, channels: [:email]},
      %{delay_seconds: 300, channels: [:management_email]}
    ],
    max_escalation_time_s: 300,
    auto_acknowledge: false
  },
  %{
    level: :critical,
    description: "Serious issues requiring urgent attention",
    steps: [
      %{delay_seconds: 0, channels: [:slack, :pagerduty, :dashboard]},
      %{delay_seconds: 300, channels: [:email, :sms]},
      %{delay_seconds: 900, channels: [:management_email]}
    ],
    max_escalation_time_s: 900,
    auto_acknowledge: false
  },
  %{
    level: :warning,
    description: "Issues requiring investigation but not urgent",
    steps: [
      %{delay_seconds: 0, channels: [:slack, :dashboard]},
      %{delay_seconds: 1800, channels: [:email]}
    ],
    max_escalation_time_s: 1800,
    auto_acknowledge: false
  },
  %{
    level: :info,
    description: "Informational alerts for awareness",
    steps: [
      %{delay_seconds: 0, channels: [:dashboard]}
    ],
    max_escalation_time_s: 0,
    auto_acknowledge: true
  }
]

# ============================================================================
# Monitoring Metrics Configuration
# ============================================================================

Logger.info("[Transcendence Seeds] Seeding monitoring metrics configuration")

monitoring_metrics = [
  %{
    name: "quality_score",
    description: "Current quality score (0-100)",
    type: :gauge,
    unit: "score",
    thresholds: %{
      critical: 95.0,
      warning: 98.0,
      healthy: 100.0
    },
    collection_interval_ms: 5_000
  },
  %{
    name: "emergency_response_time",
    description: "Emergency response time in milliseconds",
    type: :histogram,
    unit: "ms",
    thresholds: %{
      critical: 250,
      warning: 100,
      healthy: 50
    },
    collection_interval_ms: 1_000
  },
  %{
    name: "deployment_success_rate",
    description: "Percentage of successful deployments",
    type: :gauge,
    unit: "percentage",
    thresholds: %{
      critical: 80.0,
      warning: 95.0,
      healthy: 99.0
    },
    collection_interval_ms: 60_000
  },
  %{
    name: "component_health",
    description: "Health status of transcendence components",
    type: :enum,
    unit: "status",
    possible_values: [:healthy, :degraded, :unhealthy, :critical, :emergency],
    collection_interval_ms: 30_000
  },
  %{
    name: "alert_response_time",
    description: "Time from alert trigger to acknowledgment",
    type: :histogram,
    unit: "seconds",
    thresholds: %{
      critical: 600,
      warning: 300,
      healthy: 60
    },
    collection_interval_ms: 60_000
  }
]

# ============================================================================
# Health Check Configurations
# ============================================================================

Logger.info("[Transcendence Seeds] Seeding health check configurations")

health_checks = [
  %{
    name: "safety_coordinator",
    description: "Verify safety coordinator is running and responsive",
    check_type: :process,
    process_name: Prismatic.Transcendence.SafetyCoordinator,
    timeout_ms: 5_000,
    interval_ms: 30_000,
    critical: true
  },
  %{
    name: "quality_floor",
    description: "Verify quality floor enforcement is active",
    check_type: :function,
    module: Prismatic.Transcendence.QualityFloor,
    function: :get_current_score,
    expected_result: 100.0,
    timeout_ms: 5_000,
    interval_ms: 10_000,
    critical: true
  },
  %{
    name: "emergency_response",
    description: "Verify emergency response system is ready",
    check_type: :function,
    module: Prismatic.Transcendence.EmergencyRollback,
    function: :check_readiness,
    expected_result: :ready,
    timeout_ms: 5_000,
    interval_ms: 60_000,
    critical: true
  },
  %{
    name: "monitoring_system",
    description: "Verify monitoring system is collecting metrics",
    check_type: :process,
    process_name: Prismatic.Transcendence.Production.Monitoring,
    timeout_ms: 5_000,
    interval_ms: 60_000,
    critical: false
  },
  %{
    name: "database_connection",
    description: "Verify database connectivity",
    check_type: :database,
    query: "SELECT 1",
    timeout_ms: 10_000,
    interval_ms: 30_000,
    critical: true
  },
  %{
    name: "redis_connection",
    description: "Verify Redis connectivity for state management",
    check_type: :redis,
    command: "PING",
    expected_result: "PONG",
    timeout_ms: 5_000,
    interval_ms: 30_000,
    critical: true
  }
]

# ============================================================================
# Rollback Strategy Templates
# ============================================================================

Logger.info("[Transcendence Seeds] Seeding rollback strategy templates")

rollback_strategies = [
  %{
    name: "immediate",
    description: "Instant rollback with zero grace period",
    steps: [
      "Pause new deployments",
      "Switch traffic to previous version",
      "Verify previous version health",
      "Log rollback incident"
    ],
    max_duration_ms: 10_000,
    requires_confirmation: false,
    use_cases: ["Critical failures", "Emergency situations", "Quality floor breaches"]
  },
  %{
    name: "gradual",
    description: "Gradual traffic shift back to previous version",
    steps: [
      "Reduce new version traffic to 50%",
      "Monitor for 30 seconds",
      "Reduce to 25%",
      "Monitor for 30 seconds",
      "Complete rollback to 0%",
      "Verify previous version health"
    ],
    max_duration_ms: 120_000,
    requires_confirmation: false,
    use_cases: ["Performance degradation", "Gradual failure patterns", "Load-related issues"]
  },
  %{
    name: "manual",
    description: "Manual rollback requiring operator confirmation",
    steps: [
      "Alert operators",
      "Wait for confirmation",
      "Execute operator-specified rollback strategy",
      "Verify rollback success"
    ],
    max_duration_ms: nil,
    requires_confirmation: true,
    use_cases: ["Non-critical issues", "Planned rollbacks", "Complex scenarios"]
  }
]

# ============================================================================
# Component Dependencies
# ============================================================================

Logger.info("[Transcendence Seeds] Seeding component dependency graph")

component_dependencies = [
  %{
    component: "SafetyCoordinator",
    depends_on: ["QualityFloor", "EmergencyRollback", "EmergenceContainment"],
    dependents: ["Orchestrator", "Production.Monitoring"],
    startup_order: 1,
    shutdown_order: 5,
    critical: true
  },
  %{
    component: "QualityFloor",
    depends_on: [],
    dependents: ["SafetyCoordinator"],
    startup_order: 0,
    shutdown_order: 6,
    critical: true
  },
  %{
    component: "EmergencyRollback",
    depends_on: ["Production.Deployment"],
    dependents: ["SafetyCoordinator"],
    startup_order: 2,
    shutdown_order: 4,
    critical: true
  },
  %{
    component: "Production.Monitoring",
    depends_on: ["SafetyCoordinator"],
    dependents: ["Production.Alerting"],
    startup_order: 3,
    shutdown_order: 3,
    critical: false
  },
  %{
    component: "Production.Alerting",
    depends_on: ["Production.Monitoring"],
    dependents: [],
    startup_order: 4,
    shutdown_order: 2,
    critical: false
  },
  %{
    component: "Production.Deployment",
    depends_on: ["SafetyCoordinator", "Production.Monitoring"],
    dependents: ["EmergencyRollback"],
    startup_order: 5,
    shutdown_order: 1,
    critical: false
  }
]

# ============================================================================
# Persist Seed Data (Example - Adapt to Your Storage Strategy)
# ============================================================================

# NOTE: This is a reference implementation. Actual storage depends on your
# chosen persistence strategy (ETS, Ecto, Configuration files, etc.)

Logger.info("[Transcendence Seeds] Persisting seed data to configuration storage")

# Example: Store in ETS for runtime access
:ets.new(:transcendence_config, [:set, :named_table, :public])

:ets.insert(:transcendence_config, {:quality_thresholds, quality_thresholds})
:ets.insert(:transcendence_config, {:emergency_config, emergency_config})
:ets.insert(:transcendence_config, {:safety_policies, safety_policies})
:ets.insert(:transcendence_config, {:deployment_strategies, deployment_strategies})
:ets.insert(:transcendence_config, {:escalation_policies, escalation_policies})
:ets.insert(:transcendence_config, {:monitoring_metrics, monitoring_metrics})
:ets.insert(:transcendence_config, {:health_checks, health_checks})
:ets.insert(:transcendence_config, {:rollback_strategies, rollback_strategies})
:ets.insert(:transcendence_config, {:component_dependencies, component_dependencies})

Logger.info("[Transcendence Seeds] Configuration data stored in :transcendence_config ETS table")

# ============================================================================
# Verification
# ============================================================================

Logger.info("[Transcendence Seeds] Verifying seed data")

verification_results = [
  {:quality_thresholds, :ets.lookup(:transcendence_config, :quality_thresholds) != []},
  {:emergency_config, :ets.lookup(:transcendence_config, :emergency_config) != []},
  {:deployment_strategies, length(:ets.lookup(:transcendence_config, :deployment_strategies)) > 0},
  {:escalation_policies, length(:ets.lookup(:transcendence_config, :escalation_policies)) > 0},
  {:monitoring_metrics, length(:ets.lookup(:transcendence_config, :monitoring_metrics)) > 0},
  {:health_checks, length(:ets.lookup(:transcendence_config, :health_checks)) > 0},
  {:rollback_strategies, length(:ets.lookup(:transcendence_config, :rollback_strategies)) > 0}
]

all_verified = Enum.all?(verification_results, fn {_key, result} -> result end)

if all_verified do
  Logger.info("[Transcendence Seeds] ✅ All seed data verified successfully")
  Logger.info("[Transcendence Seeds] Seed data summary:")
  Logger.info("[Transcendence Seeds]   - Deployment strategies: #{length(deployment_strategies)}")
  Logger.info("[Transcendence Seeds]   - Escalation policies: #{length(escalation_policies)}")
  Logger.info("[Transcendence Seeds]   - Monitoring metrics: #{length(monitoring_metrics)}")
  Logger.info("[Transcendence Seeds]   - Health checks: #{length(health_checks)}")
  Logger.info("[Transcendence Seeds]   - Rollback strategies: #{length(rollback_strategies)}")
  Logger.info("[Transcendence Seeds]   - Component dependencies: #{length(component_dependencies)}")
else
  failed = Enum.filter(verification_results, fn {_key, result} -> !result end)
  Logger.error("[Transcendence Seeds] ❌ Seed data verification failed for: #{inspect(failed)}")
  raise "Transcendence seed data verification failed"
end

Logger.info("[Transcendence Seeds] Transcendence system seed completed successfully")

:ok
