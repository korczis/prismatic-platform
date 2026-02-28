# =============================================================================
# Auto-Scaling Controller - Advanced ML-Driven Scaling
# =============================================================================
# Intelligent auto-scaling with:
# - ML-based demand prediction
# - Real-time load balancing
# - Automatic failover and recovery
# - Cost optimization algorithms
#
# Authority: COSMIC CLEARANCE DevOps Excellence
# Doctrine: NO MERCY, NO DOUBTS
# =============================================================================

# =============================================================================
# Auto-Scaling Service
# =============================================================================

resource "fly_app" "scaling_controller" {
  name = "prismatic-scaling-controller"
  org  = "prismatic-platform"
}

resource "fly_machine" "scaling_controller" {
  app    = fly_app.scaling_controller.name
  region = var.primary_region
  name   = "scaling-controller"

  image = "registry.fly.io/prismatic-scaling-controller:latest"

  vm {
    memory   = "1024"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    # Scaling configuration
    MIN_INSTANCES                = "2"
    MAX_INSTANCES               = "20"
    SCALE_UP_THRESHOLD          = "75"
    SCALE_DOWN_THRESHOLD        = "25"
    SCALE_UP_COOLDOWN          = "300"    # 5 minutes
    SCALE_DOWN_COOLDOWN        = "600"    # 10 minutes

    # Predictive scaling
    ENABLE_PREDICTIVE_SCALING   = "true"
    PREDICTION_WINDOW_HOURS     = "24"
    LEARNING_PERIOD_DAYS        = "7"

    # Health thresholds
    HEALTH_CHECK_INTERVAL       = "30"
    UNHEALTHY_THRESHOLD         = "3"
    HEALTHY_THRESHOLD           = "2"

    # Cost optimization
    ENABLE_COST_OPTIMIZATION    = "true"
    COST_THRESHOLD_INCREASE     = "20"    # Max 20% cost increase
    PREFER_SPOT_INSTANCES       = "false" # Fly.io doesn't have spot instances

    # Monitoring
    METRICS_COLLECTION_INTERVAL = "10"    # seconds
    ALERT_ESCALATION_TIME      = "300"   # 5 minutes

    # Integration
    FLY_API_TOKEN              = var.fly_api_token
    DATADOG_API_KEY            = var.datadog_api_key
    SLACK_WEBHOOK_URL          = var.alert_slack_webhook
  }

  services = [
    {
      ports = [
        {
          port     = 8080
          handlers = ["http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 8080
    }
  ]

  checks = [
    {
      name         = "controller-health"
      type         = "http"
      interval     = "30s"
      timeout      = "10s"
      path         = "/health"
      protocol     = "http"
      port         = 8080
    }
  ]

  restart = {
    policy = "always"
  }

  # Auto-scaling controller should always be running
  start_policy = "always"
}

# =============================================================================
# Metrics Collection Service
# =============================================================================

resource "fly_app" "metrics_collector" {
  name = "prismatic-metrics-collector"
  org  = "prismatic-platform"
}

resource "fly_machine" "metrics_collector" {
  app    = fly_app.metrics_collector.name
  region = var.primary_region
  name   = "metrics-collector"

  image = "registry.fly.io/prismatic-metrics-collector:latest"

  vm {
    memory   = "512"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    # Collection configuration
    METRICS_INTERVAL           = "10"     # seconds
    RETENTION_DAYS             = "30"
    AGGREGATION_WINDOW         = "300"    # 5 minutes

    # Data sources
    TARGET_APPS                = jsonencode([
      "prismatic-prod",
      "prismatic-api-prod",
      "prismatic-staging"
    ])

    # Storage
    METRICS_STORAGE_TYPE       = "postgresql"
    DATABASE_URL               = var.metrics_database_url

    # ML pipeline
    ENABLE_ML_ANALYSIS         = "true"
    ML_MODEL_UPDATE_INTERVAL   = "3600"   # 1 hour
    ANOMALY_DETECTION_ENABLED  = "true"

    # Export
    PROMETHEUS_ENABLED         = "true"
    PROMETHEUS_PORT            = "9090"
    DATADOG_EXPORT_ENABLED     = "true"
  }

  services = [
    {
      ports = [
        {
          port     = 9090
          handlers = ["http"]
        },
        {
          port     = 8080
          handlers = ["http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 8080
    }
  ]

  volumes = [
    {
      mount = "/data"
      source = fly_volume.metrics_storage.id
    }
  ]
}

resource "fly_volume" "metrics_storage" {
  name   = "metrics-storage"
  app    = fly_app.metrics_collector.name
  region = var.primary_region
  size   = 20  # GB
}

# =============================================================================
# Load Balancer Health Monitor
# =============================================================================

resource "fly_app" "health_monitor" {
  name = "prismatic-health-monitor"
  org  = "prismatic-platform"
}

resource "fly_machine" "health_monitor" {
  app    = fly_app.health_monitor.name
  region = var.primary_region
  name   = "health-monitor"

  image = "registry.fly.io/prismatic-health-monitor:latest"

  vm {
    memory   = "512"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    # Health monitoring configuration
    HEALTH_CHECK_ENDPOINTS     = jsonencode([
      {
        name = "main-app"
        url  = "https://prismatic-prod.fly.dev/health/live"
        timeout = "5s"
        interval = "15s"
        expected_status = 200
      },
      {
        name = "api-gateway"
        url  = "https://prismatic-api-prod.fly.dev/api/v1/health"
        timeout = "5s"
        interval = "10s"
        expected_status = 200
      },
      {
        name = "deep-health"
        url  = "https://prismatic-prod.fly.dev/health/deep"
        timeout = "30s"
        interval = "60s"
        expected_status = 200
      }
    ])

    # Failure thresholds
    FAILURE_THRESHOLD          = "3"
    RECOVERY_THRESHOLD         = "2"
    CRITICAL_FAILURE_THRESHOLD = "5"

    # Auto-recovery actions
    ENABLE_AUTO_RESTART        = "true"
    ENABLE_AUTO_SCALE          = "true"
    ENABLE_CIRCUIT_BREAKER     = "true"

    # Notifications
    ALERT_ON_FAILURE           = "true"
    ALERT_ON_RECOVERY          = "true"
    ALERT_ESCALATION_MINUTES   = "5"

    # Circuit breaker
    CIRCUIT_BREAKER_THRESHOLD  = "10"
    CIRCUIT_BREAKER_TIMEOUT    = "300"    # 5 minutes
    CIRCUIT_BREAKER_RESET_TIME = "1800"   # 30 minutes
  }

  services = [
    {
      ports = [
        {
          port     = 8080
          handlers = ["http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 8080
    }
  ]

  checks = [
    {
      name         = "monitor-health"
      type         = "http"
      interval     = "60s"
      timeout      = "10s"
      path         = "/health"
      protocol     = "http"
      port         = 8080
    }
  ]
}

# =============================================================================
# Auto-Scaling Rules and Policies
# =============================================================================

# CPU-based scaling rule
resource "datadog_monitor" "cpu_scale_up" {
  name    = "Auto-Scale Up - High CPU"
  type    = "metric alert"
  message = "@webhook-scaling-controller CPU usage high, scaling up"

  query = "avg(last_5m):avg:fly.machine.cpu_usage{app:prismatic-prod} > ${var.scaling_policies.scale_up_threshold_cpu}"

  monitor_thresholds {
    critical = var.scaling_policies.scale_up_threshold_cpu
  }

  notify_audit = false
  timeout_h    = 0
  include_tags = true

  tags = ["auto-scaling", "scale-up", "cpu"]
}

resource "datadog_monitor" "cpu_scale_down" {
  name    = "Auto-Scale Down - Low CPU"
  type    = "metric alert"
  message = "@webhook-scaling-controller CPU usage low, scaling down"

  query = "avg(last_10m):avg:fly.machine.cpu_usage{app:prismatic-prod} < ${var.scaling_policies.scale_down_threshold_cpu}"

  monitor_thresholds {
    critical = var.scaling_policies.scale_down_threshold_cpu
  }

  tags = ["auto-scaling", "scale-down", "cpu"]
}

# Memory-based scaling rule
resource "datadog_monitor" "memory_scale_up" {
  name    = "Auto-Scale Up - High Memory"
  type    = "metric alert"
  message = "@webhook-scaling-controller Memory usage high, scaling up"

  query = "avg(last_5m):avg:fly.machine.memory_usage{app:prismatic-prod} > ${var.scaling_policies.scale_up_threshold_memory}"

  monitor_thresholds {
    critical = var.scaling_policies.scale_up_threshold_memory
  }

  tags = ["auto-scaling", "scale-up", "memory"]
}

# Response time scaling rule
resource "datadog_monitor" "response_time_scale_up" {
  name    = "Auto-Scale Up - High Response Time"
  type    = "metric alert"
  message = "@webhook-scaling-controller Response time high, scaling up"

  query = "avg(last_3m):avg:fly.app.response_time{app:prismatic-prod} > 500"

  monitor_thresholds {
    warning  = 300
    critical = 500
  }

  tags = ["auto-scaling", "scale-up", "performance"]
}

# =============================================================================
# Disaster Recovery Automation
# =============================================================================

resource "fly_app" "disaster_recovery" {
  name = "prismatic-dr-controller"
  org  = "prismatic-platform"
}

resource "fly_machine" "disaster_recovery" {
  app    = fly_app.disaster_recovery.name
  region = var.secondary_region  # Deploy in secondary region
  name   = "dr-controller"

  image = "registry.fly.io/prismatic-dr-controller:latest"

  vm {
    memory   = "1024"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    # DR configuration
    PRIMARY_REGION             = var.primary_region
    SECONDARY_REGION          = var.secondary_region
    FAILOVER_THRESHOLD        = "5"      # Consecutive failures
    FAILOVER_TIMEOUT          = "300"    # 5 minutes
    AUTOMATIC_FAILOVER        = "true"
    AUTOMATIC_FAILBACK        = "true"
    FAILBACK_DELAY            = "3600"   # 1 hour

    # Health monitoring
    HEALTH_CHECK_INTERVAL     = "30"     # seconds
    HEALTH_CHECK_TIMEOUT      = "10"     # seconds
    CROSS_REGION_CHECK        = "true"

    # Database failover
    ENABLE_DB_FAILOVER        = "true"
    DB_REPLICA_LAG_THRESHOLD  = "10"     # seconds
    DB_FAILOVER_TIMEOUT       = "180"    # 3 minutes

    # DNS failover
    ENABLE_DNS_FAILOVER       = "true"
    DNS_TTL_EMERGENCY         = "60"     # seconds
    CLOUDFLARE_ZONE_ID        = var.cloudflare_zone_id

    # Notification
    DR_ALERT_CHANNELS         = jsonencode([
      "email:${var.alert_email}",
      "slack:${var.alert_slack_webhook}",
      "pagerduty:critical"
    ])
  }

  # DR controller should always be running
  start_policy = "always"

  checks = [
    {
      name         = "dr-controller-health"
      type         = "http"
      interval     = "60s"
      timeout      = "15s"
      path         = "/health"
      protocol     = "http"
      port         = 8080
    }
  ]
}

# =============================================================================
# Cost Optimization Service
# =============================================================================

resource "fly_app" "cost_optimizer" {
  name = "prismatic-cost-optimizer"
  org  = "prismatic-platform"
}

resource "fly_machine" "cost_optimizer" {
  app    = fly_app.cost_optimizer.name
  region = var.primary_region
  name   = "cost-optimizer"

  image = "registry.fly.io/prismatic-cost-optimizer:latest"

  vm {
    memory   = "512"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    # Cost optimization configuration
    OPTIMIZATION_INTERVAL     = "3600"   # 1 hour
    COST_THRESHOLD_DAILY      = "100"    # USD
    COST_THRESHOLD_MONTHLY    = "2000"   # USD

    # Optimization strategies
    ENABLE_RIGHT_SIZING       = "true"
    ENABLE_SCHEDULE_SCALING   = "true"
    ENABLE_RESOURCE_CLEANUP   = "true"
    ENABLE_COST_ALERTS        = "true"

    # Schedule-based scaling
    SCALE_DOWN_HOURS          = jsonencode([
      "22", "23", "0", "1", "2", "3", "4", "5"  # 10 PM - 5 AM UTC
    ])
    WEEKEND_SCALING_FACTOR    = "0.5"    # 50% capacity on weekends

    # Resource cleanup
    CLEANUP_UNUSED_VOLUMES    = "true"
    CLEANUP_OLD_SNAPSHOTS     = "true"
    SNAPSHOT_RETENTION_DAYS   = "30"

    # Cost reporting
    DAILY_COST_REPORT         = "true"
    WEEKLY_COST_ANALYSIS      = "true"
    COST_ANOMALY_DETECTION    = "true"
  }

  # Runs on schedule
  start_policy = "manual"
}

# =============================================================================
# Outputs
# =============================================================================

output "scaling_controller_url" {
  description = "Auto-scaling controller dashboard URL"
  value       = "https://${fly_app.scaling_controller.name}.fly.dev"
}

output "metrics_collector_url" {
  description = "Metrics collector Prometheus endpoint"
  value       = "https://${fly_app.metrics_collector.name}.fly.dev:9090"
}

output "disaster_recovery_status" {
  description = "Disaster recovery controller status"
  value = {
    enabled         = true
    primary_region  = var.primary_region
    secondary_region = var.secondary_region
    controller_url  = "https://${fly_app.disaster_recovery.name}.fly.dev"
  }
}

output "auto_scaling_configuration" {
  description = "Auto-scaling configuration summary"
  value = {
    min_instances           = var.environments[var.environment].min_instances
    max_instances          = var.environments[var.environment].max_instances
    scale_up_threshold     = var.scaling_policies.scale_up_threshold_cpu
    scale_down_threshold   = var.scaling_policies.scale_down_threshold_cpu
    predictive_scaling     = true
    cost_optimization      = true
  }
}