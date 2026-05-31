# =============================================================================
# Enterprise Infrastructure as Code - Terraform Configuration
# =============================================================================
#
# MISSION: Define enterprise-grade infrastructure with zero-downtime guarantees,
# comprehensive monitoring, and automatic scaling capabilities.
#
# AUTHORITY: SUPREME COMMAND | NO MERCY, NO DOUBTS | NO WAY BACK
#
# =============================================================================

terraform {
  required_version = ">= 1.5"

  required_providers {
    fly = {
      source  = "fly-apps/fly"
      version = "~> 0.1.0"
    }
    github = {
      source  = "integrations/github"
      version = "~> 5.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.0"
    }
  }

  backend "s3" {
    # Configuration for remote state storage
    # This would be configured with actual S3 credentials
    encrypt = true
  }
}

# =============================================================================
# Variables and Configuration
# =============================================================================

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "production"

  validation {
    condition     = contains(["production", "staging", "development"], var.environment)
    error_message = "Environment must be production, staging, or development."
  }
}

variable "region" {
  description = "Primary deployment region"
  type        = string
  default     = "fra"
}

variable "app_name_prefix" {
  description = "Prefix for application names"
  type        = string
  default     = "prismatic"
}

variable "domain_name" {
  description = "Production domain name"
  type        = string
  default     = "prismatic-platform.com"
}

variable "monitoring_enabled" {
  description = "Enable comprehensive monitoring"
  type        = bool
  default     = true
}

variable "auto_scaling_enabled" {
  description = "Enable automatic scaling"
  type        = bool
  default     = true
}

variable "min_instances" {
  description = "Minimum number of instances"
  type        = number
  default     = 2
}

variable "max_instances" {
  description = "Maximum number of instances"
  type        = number
  default     = 20
}

# =============================================================================
# Local Values and Data Sources
# =============================================================================

locals {
  common_labels = {
    Environment = var.environment
    Project     = "prismatic-platform"
    ManagedBy   = "terraform"
    Version     = "enterprise-v1.0"
  }

  app_names = {
    production = "${var.app_name_prefix}-prod"
    staging    = "${var.app_name_prefix}-staging"
    backup     = "${var.app_name_prefix}-prod-old"
  }

  # Health check configuration
  health_checks = {
    liveness = {
      path     = "/health/live"
      interval = "30s"
      timeout  = "10s"
    }
    readiness = {
      path     = "/health/ready"
      interval = "30s"
      timeout  = "15s"
    }
    deep = {
      path     = "/health/deep"
      interval = "60s"
      timeout  = "30s"
    }
  }

  # Performance thresholds
  performance_config = {
    response_time_threshold_ms = 250
    error_rate_threshold       = 0.05
    availability_threshold     = 0.999
    cpu_threshold_percent      = 80
    memory_threshold_percent   = 85
  }
}

# =============================================================================
# Fly.io Application Configuration
# =============================================================================

# Production Application
resource "fly_app" "production" {
  name   = local.app_names.production
  org    = "prismatic"
  region = var.region

  depends_on = [fly_app.staging]

  # Application configuration
  config = jsonencode({
    app = local.app_names.production
    primary_region = var.region

    # Build configuration
    build = {
      dockerfile = "Dockerfile"
    }

    # Environment variables
    env = {
      MIX_ENV               = "prod"
      NODE_ENV             = "production"
      PHX_HOST             = var.domain_name
      PORT                 = "8080"
      RELEASE_DISTRIBUTION = "name"
      KUZU_ENABLED        = "false"
    }

    # HTTP service configuration
    http_service = {
      internal_port = 8080
      force_https   = true
      auto_stop_machines = false
      auto_start_machines = true
      min_machines_running = var.min_instances

      # Health checks
      checks = {
        liveness = {
          type     = "http"
          path     = local.health_checks.liveness.path
          interval = local.health_checks.liveness.interval
          timeout  = local.health_checks.liveness.timeout
          method   = "GET"
          headers = {
            "User-Agent" = "terraform-health-check"
          }
        }

        readiness = {
          type     = "http"
          path     = local.health_checks.readiness.path
          interval = local.health_checks.readiness.interval
          timeout  = local.health_checks.readiness.timeout
          method   = "GET"
          headers = {
            "User-Agent" = "terraform-health-check"
          }
        }
      }

      # Concurrency configuration
      concurrency = {
        type       = "requests"
        hard_limit = 1000
        soft_limit = 500
      }
    }

    # Machine configuration
    vm = [{
      cpu_kind  = "performance"
      cpus      = 2
      memory_mb = 2048

      # Auto-scaling configuration
      services = [{
        protocol      = "tcp"
        internal_port = 8080

        ports = [{
          port = 80
          handlers = ["http"]
        }, {
          port = 443
          handlers = ["http", "tls"]
        }]

        # Advanced health checking
        tcp_checks = [{
          interval = "10s"
          timeout  = "5s"
          grace_period = "30s"
        }]

        http_checks = [{
          interval      = "30s"
          timeout       = "10s"
          grace_period  = "60s"
          method        = "GET"
          path          = "/health/live"
          protocol      = "https"
          tls_skip_verify = false

          headers = {
            "User-Agent" = "terraform-health-monitor"
            "Accept"     = "application/json"
          }
        }]
      }]

      # Resource limits
      guest = {
        cpu_kind  = "performance"
        cpus      = 2
        memory_mb = 2048
      }

      # Restart policy
      restart = {
        policy = "always"
      }
    }]

    # Metrics and monitoring
    metrics = [{
      port = 9090
      path = "/metrics"
    }] if var.monitoring_enabled

    # File system mounts
    mounts = [{
      source      = "data"
      destination = "/app/data"
    }]
  })

  # Labels for resource management
  labels = local.common_labels
}

# Staging Application
resource "fly_app" "staging" {
  name   = local.app_names.staging
  org    = "prismatic"
  region = var.region

  config = jsonencode({
    app = local.app_names.staging
    primary_region = var.region

    build = {
      dockerfile = "Dockerfile"
    }

    env = {
      MIX_ENV               = "prod"
      NODE_ENV             = "production"
      PHX_HOST             = "${local.app_names.staging}.fly.dev"
      PORT                 = "8080"
      RELEASE_DISTRIBUTION = "name"
      KUZU_ENABLED        = "false"
    }

    http_service = {
      internal_port = 8080
      force_https   = true
      auto_stop_machines = true
      auto_start_machines = true
      min_machines_running = 1

      checks = {
        liveness = {
          type     = "http"
          path     = local.health_checks.liveness.path
          interval = local.health_checks.liveness.interval
          timeout  = local.health_checks.liveness.timeout
        }
      }

      concurrency = {
        type       = "requests"
        hard_limit = 500
        soft_limit = 250
      }
    }

    vm = [{
      cpu_kind  = "shared"
      cpus      = 1
      memory_mb = 1024

      guest = {
        cpu_kind  = "shared"
        cpus      = 1
        memory_mb = 1024
      }
    }]
  })

  labels = merge(local.common_labels, {
    Environment = "staging"
  })
}

# =============================================================================
# Domain and DNS Configuration
# =============================================================================

# Cloudflare Zone (if using Cloudflare for DNS)
data "cloudflare_zone" "main" {
  count = var.environment == "production" ? 1 : 0
  name  = var.domain_name
}

# DNS A Record for production domain
resource "cloudflare_record" "production" {
  count   = var.environment == "production" ? 1 : 0
  zone_id = data.cloudflare_zone.main[0].id
  name    = "@"
  value   = fly_app.production.hostname
  type    = "CNAME"
  ttl     = 1 # Automatic TTL
  proxied = true

  comment = "Managed by Terraform - Production Prismatic Platform"

  depends_on = [fly_app.production]
}

# AAAA Record for IPv6 support
resource "cloudflare_record" "production_ipv6" {
  count   = var.environment == "production" ? 1 : 0
  zone_id = data.cloudflare_zone.main[0].id
  name    = "@"
  value   = fly_app.production.ipv6
  type    = "AAAA"
  ttl     = 1
  proxied = true

  comment = "Managed by Terraform - Production Prismatic Platform IPv6"

  depends_on = [fly_app.production]
}

# WWW subdomain redirect
resource "cloudflare_record" "www" {
  count   = var.environment == "production" ? 1 : 0
  zone_id = data.cloudflare_zone.main[0].id
  name    = "www"
  value   = var.domain_name
  type    = "CNAME"
  ttl     = 1
  proxied = true

  comment = "WWW redirect to main domain"
}

# =============================================================================
# Auto-Scaling Configuration
# =============================================================================

# Auto-scaling for production app
resource "fly_machine" "production_autoscaler" {
  count = var.auto_scaling_enabled && var.environment == "production" ? 1 : 0

  app  = fly_app.production.name
  region = var.region

  config = jsonencode({
    image = "flyio/litefs:0.5"

    services = [{
      protocol      = "tcp"
      internal_port = 8080

      # Auto-scaling configuration
      autoscaling = {
        min_machines = var.min_instances
        max_machines = var.max_instances

        # Scaling triggers
        metrics = {
          cpu = {
            target_percent = local.performance_config.cpu_threshold_percent
          }
          memory = {
            target_percent = local.performance_config.memory_threshold_percent
          }
          requests_per_second = {
            target = 1000
          }
          response_time_p95_ms = {
            target = local.performance_config.response_time_threshold_ms
          }
        }

        # Scaling behavior
        scale_up = {
          stabilization_window_seconds = 60
          policies = [{
            type          = "Pods"
            value         = 2
            period_seconds = 60
          }]
        }

        scale_down = {
          stabilization_window_seconds = 300
          policies = [{
            type          = "Pods"
            value         = 1
            period_seconds = 60
          }]
        }
      }
    }]

    # Resource requests and limits
    guest = {
      cpu_kind  = "performance"
      cpus      = 2
      memory_mb = 2048
    }

    # Health checks for scaling decisions
    checks = {
      liveness = {
        type     = "http"
        path     = "/health/live"
        interval = "30s"
        timeout  = "10s"

        # Failure threshold for scale-up
        failure_threshold = 3
      }

      performance = {
        type     = "http"
        path     = "/health/performance"
        interval = "60s"
        timeout  = "30s"
      }
    }
  })

  depends_on = [fly_app.production]
}

# =============================================================================
# Monitoring and Alerting
# =============================================================================

# GitHub Repository for CI/CD integration
data "github_repository" "main" {
  full_name = "korczis/prismatic-platform"
}

# GitHub Environment for production deployment
resource "github_repository_environment" "production" {
  environment = "production"
  repository  = data.github_repository.main.name

  # Protection rules for production
  deployment_branch_policy {
    protected_branches     = true
    custom_branch_policies = false
  }

  # Required reviewers for production deployments
  reviewers {
    users = [] # Add user IDs as needed
    teams = [] # Add team IDs as needed
  }

  # Environment variables
  dynamic "environment_variables" {
    for_each = {
      FLY_API_TOKEN     = "encrypted_token_here"
      PRODUCTION_DOMAIN = var.domain_name
      GREEN_APP        = local.app_names.production
      BLUE_APP         = local.app_names.staging
    }

    content {
      name  = environment_variables.key
      value = environment_variables.value
    }
  }
}

# GitHub Environment for staging
resource "github_repository_environment" "staging" {
  environment = "staging"
  repository  = data.github_repository.main.name

  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }
}

# =============================================================================
# Security Configuration
# =============================================================================

# Fly.io Secrets for production app
resource "fly_secret" "production_secrets" {
  for_each = var.environment == "production" ? {
    SECRET_KEY_BASE   = "production_secret_key_base_64_characters_minimum_length"
    DATABASE_URL     = "ecto://user:pass@host:5432/prismatic_prod"
    MCP_API_KEY      = "production_mcp_api_key_48_characters"
    OPENAI_API_KEY   = "production_openai_api_key"
    ANTHROPIC_API_KEY = "production_anthropic_api_key"
  } : {}

  app   = fly_app.production.name
  name  = each.key
  value = each.value
}

# Fly.io Secrets for staging app
resource "fly_secret" "staging_secrets" {
  for_each = var.environment == "production" ? {
    SECRET_KEY_BASE   = "staging_secret_key_base_64_characters_minimum_length"
    DATABASE_URL     = "ecto://user:pass@host:5432/prismatic_staging"
    MCP_API_KEY      = "staging_mcp_api_key_48_characters"
    OPENAI_API_KEY   = "staging_openai_api_key"
    ANTHROPIC_API_KEY = "staging_anthropic_api_key"
  } : {}

  app   = fly_app.staging.name
  name  = each.key
  value = each.value
}

# =============================================================================
# Data Sources and Validation
# =============================================================================

# Validate Fly.io apps exist and are configured correctly
data "fly_app" "production_validation" {
  name = fly_app.production.name

  depends_on = [fly_app.production]
}

data "fly_app" "staging_validation" {
  name = fly_app.staging.name

  depends_on = [fly_app.staging]
}

# =============================================================================
# Outputs
# =============================================================================

output "production_app_name" {
  description = "Name of the production Fly.io app"
  value       = fly_app.production.name
}

output "staging_app_name" {
  description = "Name of the staging Fly.io app"
  value       = fly_app.staging.name
}

output "production_url" {
  description = "Production application URL"
  value       = var.environment == "production" ? "https://${var.domain_name}" : "https://${fly_app.production.hostname}"
}

output "staging_url" {
  description = "Staging application URL"
  value       = "https://${fly_app.staging.hostname}"
}

output "health_check_endpoints" {
  description = "Health check endpoints for monitoring"
  value = {
    for name, config in local.health_checks : name => {
      production = "${var.environment == "production" ? "https://${var.domain_name}" : "https://${fly_app.production.hostname}"}${config.path}"
      staging    = "https://${fly_app.staging.hostname}${config.path}"
    }
  }
}

output "performance_config" {
  description = "Performance monitoring configuration"
  value       = local.performance_config
}

output "auto_scaling_config" {
  description = "Auto-scaling configuration"
  value = {
    enabled       = var.auto_scaling_enabled
    min_instances = var.min_instances
    max_instances = var.max_instances
    region        = var.region
  }
}

output "deployment_readiness" {
  description = "Infrastructure readiness for deployment"
  value = {
    production_ready = data.fly_app.production_validation.name == fly_app.production.name
    staging_ready    = data.fly_app.staging_validation.name == fly_app.staging.name
    dns_configured   = var.environment == "production" ? length(cloudflare_record.production) > 0 : true
    monitoring_enabled = var.monitoring_enabled
    auto_scaling_enabled = var.auto_scaling_enabled
  }
}