# 🚀 /deploy - Intelligent Fly.io Deployment Command

| Attribute | Value |
|-----------|-------|
| **Classification** | CRITICAL DEPLOYMENT OPERATION |
| **Operational Authority** | Deployment Commander + Multi-Agent Orchestration |
| **Mission Type** | Production Deployment with Zero-Downtime Strategy |
| **Auto-Routing** | INTELLIGENT DEPLOYMENT SPECIALIST DISCOVERY |
| **Quality Assurance** | MANDATORY PRE-FLIGHT + POST-DEPLOYMENT VALIDATION |
| **Rollback Capability** | AUTOMATED FAILURE RECOVERY |

One-command deployment orchestration for Prismatic Platform to Fly.io with comprehensive pre-flight checks, intelligent error recovery, and automated health validation.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Environment** | $1 (staging\|production\|review-app) [default: staging] |
| **Build Strategy** | $2 (fresh\|incremental\|force) [default: incremental] |
| **Migration Mode** | $3 (auto\|manual\|skip) [default: auto] |
| **Health Check Timeout** | $4 (seconds) [default: 300] |
| **Agent Discovery** | AUTOMATIC (deployment specialists) |
| **Rollback Strategy** | AUTOMATIC on failure |

## Command Workflow

```
USER INPUT: /deploy [environment] [build-strategy] [migration-mode]
    ↓
PHASE 1: PRE-FLIGHT CHECKS
    ├── Environment validation
    ├── Configuration verification
    ├── Dependencies check
    ├── Resource availability
    ├── Database connectivity
    └── Secrets validation
    ↓
PHASE 2: DEPLOYMENT AGENT ORCHESTRATION
    ├── Deploy deployment-commander (supreme authority)
    ├── Deploy flyio-deployment-specialist
    ├── Deploy docker-build-specialist
    ├── Deploy database-migration-specialist
    ├── Deploy deployment-health-monitor
    └── Deploy deployment-rollback-specialist
    ↓
PHASE 3: BUILD ORCHESTRATION
    ├── Source code validation
    ├── Docker build (with intelligent caching)
    ├── Image optimization
    ├── Security scanning
    └── Registry push
    ↓
PHASE 4: DEPLOYMENT EXECUTION
    ├── Blue-green deployment strategy
    ├── Rolling update coordination
    ├── Load balancer configuration
    ├── Health check validation
    └── Traffic routing
    ↓
PHASE 5: DATABASE OPERATIONS
    ├── Migration backup creation
    ├── Schema migration execution
    ├── Data seeding (if required)
    ├── Migration verification
    └── Performance validation
    ↓
PHASE 6: POST-DEPLOYMENT VALIDATION
    ├── Application health checks
    ├── Performance benchmarking
    ├── Integration testing
    ├── Monitoring setup
    └── Success confirmation
    ↓
PHASE 7: COMPLETION & MONITORING
    ├── Deployment summary report
    ├── Performance metrics baseline
    ├── Monitoring dashboard activation
    ├── Rollback plan preparation
    └── Success notification
```

## Intelligent Deployment Agent Discovery

```typescript
interface DeploymentAgentDiscovery {
  // Phase 1: Environment Analysis
  analyzeDeploymentContext(environment: string, strategy: string): DeploymentContext {
    return {
      target: {
        environment: environment,
        infrastructure: 'fly.io',
        region: getOptimalRegion(),
        resources: calculateResourceRequirements()
      },
      application: {
        type: 'elixir-phoenix-umbrella',
        complexity: assessApplicationComplexity(),
        dependencies: analyzeDependencies(),
        databases: identifyDatabases()
      },
      strategy: {
        buildType: strategy,
        deploymentPattern: 'blue-green',
        migrationStrategy: determineMigrationStrategy(),
        rollbackCapability: true
      }
    };
  }

  // Phase 2: Specialist Selection
  selectDeploymentSpecialists(context: DeploymentContext): DeploymentTeam {
    return {
      // Supreme deployment authority
      commander: 'deployment-commander',

      // Core deployment specialists
      infrastructure: 'flyio-deployment-specialist',
      containerization: 'docker-build-specialist',
      database: 'database-migration-specialist',
      monitoring: 'deployment-health-monitor',

      // Support specialists (context-dependent)
      performance: context.performanceCritical ?
        'backend-performance-engineer' : null,
      security: context.securitySensitive ?
        'security-deployment-specialist' : null,

      // Recovery and rollback
      rollback: 'deployment-rollback-specialist',

      // Quality assurance
      qa: 'deployment-qa-specialist'
    };
  }
}
```

## Pre-Flight Check System

### Comprehensive Validation Matrix
```typescript
interface PreFlightChecks {
  // Infrastructure readiness
  infrastructure: {
    flyio: {
      cli_authenticated: boolean;
      app_exists: boolean;
      resources_available: boolean;
      volumes_configured: boolean;
    };
    database: {
      cluster_healthy: boolean;
      connection_available: boolean;
      backup_recent: boolean;
      migration_ready: boolean;
    };
    networking: {
      dns_configured: boolean;
      ssl_certificates: boolean;
      load_balancer: boolean;
    };
  };

  // Application readiness
  application: {
    source_code: {
      branch_clean: boolean;
      tests_passing: boolean;
      security_scan_clean: boolean;
      dependencies_resolved: boolean;
    };
    configuration: {
      secrets_available: boolean;
      environment_valid: boolean;
      feature_flags_set: boolean;
    };
    build: {
      dockerfile_valid: boolean;
      build_cache_available: boolean;
      dependencies_cached: boolean;
    };
  };

  // Deployment readiness
  deployment: {
    previous_deployment: {
      status: 'success' | 'failed' | 'rollback';
      rollback_available: boolean;
      health_baseline: boolean;
    };
    resources: {
      cpu_capacity: boolean;
      memory_capacity: boolean;
      storage_capacity: boolean;
      network_capacity: boolean;
    };
  };
}
```

## Build Orchestration Strategy

### Intelligent Docker Build System
```yaml
# Multi-stage build optimization strategy
Build Strategy:
  stage_1_dependencies:
    cache_strategy: "aggressive"
    parallel_jobs: 4
    optimization: "size"

  stage_2_application:
    cache_strategy: "selective"
    asset_optimization: true
    dead_code_elimination: true

  stage_3_runtime:
    base_image: "alpine:3.20"
    security_hardening: true
    non_root_user: true
    health_checks: true

Cache Management:
  dependency_cache:
    ttl: "7 days"
    invalidation: "mix.lock changes"

  asset_cache:
    ttl: "1 day"
    invalidation: "asset file changes"

  application_cache:
    ttl: "1 hour"
    invalidation: "source code changes"
```

### Build Error Recovery
```typescript
interface BuildErrorRecovery {
  handleBuildFailure(error: BuildError): RecoveryStrategy {
    switch (error.type) {
      case 'dependency_resolution':
        return {
          action: 'clear_dependency_cache',
          retry: true,
          fallback: 'use_lockfile_versions'
        };

      case 'asset_compilation':
        return {
          action: 'clear_asset_cache',
          retry: true,
          fallback: 'skip_asset_optimization'
        };

      case 'docker_layer_failure':
        return {
          action: 'clear_docker_cache',
          retry: true,
          fallback: 'use_different_base_image'
        };

      case 'memory_exhaustion':
        return {
          action: 'increase_build_resources',
          retry: true,
          fallback: 'build_with_reduced_parallelism'
        };
    }
  }
}
```

## Deployment Execution Strategy

### Blue-Green Deployment Pattern
```typescript
interface BlueGreenDeployment {
  // Phase 1: Prepare green environment
  async prepareGreenEnvironment(): Promise<GreenEnvironment> {
    const green = await createGreenInstance({
      image: newImage,
      configuration: currentConfiguration,
      resources: calculateOptimalResources(),
      health_checks: enabledHealthChecks
    });

    await warmupGreenEnvironment(green);
    return green;
  }

  // Phase 2: Database migration (if required)
  async executeDatabaseMigration(): Promise<MigrationResult> {
    const backup = await createDatabaseBackup();

    try {
      const migration = await runMigrations({
        timeout: 300,
        rollback_on_failure: true,
        backup_id: backup.id
      });

      return migration;
    } catch (error) {
      await restoreFromBackup(backup.id);
      throw new MigrationError(error);
    }
  }

  // Phase 3: Health validation
  async validateGreenHealth(green: GreenEnvironment): Promise<HealthStatus> {
    const healthChecks = [
      () => checkApplicationStartup(green),
      () => checkDatabaseConnectivity(green),
      () => checkExternalDependencies(green),
      () => performSmokeTests(green),
      () => validatePerformanceBaseline(green)
    ];

    for (const check of healthChecks) {
      const result = await check();
      if (!result.healthy) {
        throw new HealthCheckFailure(result);
      }
    }

    return { status: 'healthy', green_environment: green };
  }

  // Phase 4: Traffic switching
  async switchTraffic(green: GreenEnvironment): Promise<SwitchResult> {
    // Gradual traffic shift: 1% -> 10% -> 50% -> 100%
    const trafficShifts = [1, 10, 50, 100];

    for (const percentage of trafficShifts) {
      await routeTraffic(green, percentage);
      await monitorForErrors(60); // 1 minute monitoring

      if (hasErrors()) {
        await rollbackTraffic();
        throw new TrafficSwitchError();
      }
    }

    return { status: 'success', blue_retired: true };
  }
}
```

## Health Monitoring System

### Real-Time Health Dashboard
```typescript
interface HealthMonitoring {
  // Comprehensive health metrics
  healthMetrics: {
    application: {
      response_time_p95: number;
      error_rate: number;
      throughput: number;
      memory_usage: number;
      cpu_usage: number;
    };
    database: {
      connection_pool: number;
      query_performance: number;
      lock_waits: number;
      replication_lag: number;
    };
    infrastructure: {
      network_latency: number;
      disk_io: number;
      load_balancer: number;
      ssl_certificate: boolean;
    };
  };

  // Alert thresholds
  alertThresholds: {
    critical: {
      error_rate: 5,        // 5% error rate
      response_time: 1000,  // 1 second P95
      memory_usage: 90,     // 90% memory
      cpu_usage: 80         // 80% CPU
    };
    warning: {
      error_rate: 1,        // 1% error rate
      response_time: 500,   // 500ms P95
      memory_usage: 75,     // 75% memory
      cpu_usage: 60         // 60% CPU
    };
  };

  // Automated response actions
  automatedResponses: {
    critical_error_rate: 'immediate_rollback',
    high_response_time: 'scale_up_resources',
    memory_exhaustion: 'restart_with_more_memory',
    database_connectivity: 'failover_to_replica'
  };
}
```

## Rollback Strategy

### Automated Failure Recovery
```typescript
interface RollbackStrategy {
  // Immediate rollback triggers
  immediateRollbackTriggers: [
    'application_startup_failure',
    'database_migration_failure',
    'critical_error_rate_exceeded',
    'health_check_failure',
    'dependency_unavailable'
  ];

  // Rollback execution
  async executeRollback(reason: RollbackReason): Promise<RollbackResult> {
    console.log(`🚨 INITIATING EMERGENCY ROLLBACK: ${reason}`);

    // Step 1: Stop new deployment
    await haltDeployment();

    // Step 2: Route traffic back to blue environment
    await routeTrafficToBlue();

    // Step 3: Database rollback (if migration occurred)
    if (reason.includes('migration')) {
      await rollbackDatabaseMigration();
    }

    // Step 4: Clean up green environment
    await cleanupGreenEnvironment();

    // Step 5: Notify stakeholders
    await notifyRollback(reason);

    return {
      status: 'rollback_complete',
      blue_environment: 'active',
      green_environment: 'destroyed',
      reason: reason,
      rollback_duration: measureRollbackTime()
    };
  }

  // Recovery planning
  async createRecoveryPlan(failure: DeploymentFailure): Promise<RecoveryPlan> {
    return {
      root_cause: analyzeRootCause(failure),
      fix_recommendations: generateFixRecommendations(failure),
      test_requirements: identifyRequiredTests(failure),
      deployment_adjustments: suggestDeploymentAdjustments(failure),
      timeline: estimateRecoveryTimeline(failure)
    };
  }
}
```

## Usage Examples

### Example 1: Production Deployment
```bash
/deploy production fresh auto

# Output:
🚀 DEPLOYMENT ORCHESTRATION INITIATED
Target: Prismatic Platform → Fly.io (Production)
Strategy: Fresh build, Auto migrations, Blue-green deployment

PHASE 1: PRE-FLIGHT CHECKS ✅
├── Infrastructure ready (Fly.io authenticated)
├── Database healthy (PostgreSQL cluster)
├── Secrets validated (all environment variables)
├── Dependencies resolved (mix.lock current)
└── Tests passing (100% success rate)

PHASE 2: DEPLOYMENT TEAM ASSEMBLED
Commander: deployment-commander
├── flyio-deployment-specialist (Infrastructure orchestration)
├── docker-build-specialist (Container optimization)
├── database-migration-specialist (Schema management)
├── deployment-health-monitor (Real-time monitoring)
└── deployment-rollback-specialist (Emergency recovery)

PHASE 3: BUILD ORCHESTRATION 🔄
├── Docker build initiated (multi-stage optimization)
├── Dependencies cached (85% cache hit rate)
├── Assets compiled (TailwindCSS + Phoenix)
├── Security scan complete (0 vulnerabilities)
└── Image pushed to registry (156MB optimized)

PHASE 4: GREEN ENVIRONMENT PREPARATION 🔄
├── Green instance created (fra region)
├── Resources allocated (2GB RAM, 2 vCPUs)
├── Configuration applied (secrets + environment)
├── Health checks enabled (5 endpoints)
└── Warmup complete (application ready)

PHASE 5: DATABASE MIGRATION 🔄
├── Backup created (backup_20251003_220145)
├── Schema migrations (3 pending migrations)
├── Data seeding (OSINT sources + reference data)
├── Migration verified (0 data loss)
└── Performance validated (query times acceptable)

PHASE 6: HEALTH VALIDATION ✅
├── Application startup (successful in 15s)
├── Database connectivity (connection pool healthy)
├── External dependencies (all services responding)
├── Smoke tests (critical paths verified)
└── Performance baseline (P95: 180ms)

PHASE 7: TRAFFIC SWITCHING 🔄
├── 1% traffic → Green (monitoring for 60s) ✅
├── 10% traffic → Green (monitoring for 60s) ✅
├── 50% traffic → Green (monitoring for 60s) ✅
├── 100% traffic → Green (blue environment retired) ✅
└── Deployment complete (total time: 8m 32s)

✅ DEPLOYMENT SUCCESSFUL
Environment: Production
Version: v1.2.3-abc123
Health Status: All systems operational
Performance: P95 response time 165ms (improved)
Rollback Plan: Available (backup_20251003_220145)

Next Steps:
• Monitor deployment for 24 hours
• Performance baseline established
• Alerts configured for critical metrics
```

### Example 2: Staging with Manual Migration
```bash
/deploy staging incremental manual

# Output:
🚀 DEPLOYMENT ORCHESTRATION INITIATED
Target: Prismatic Platform → Fly.io (Staging)
Strategy: Incremental build, Manual migrations, Rolling deployment

[Execution similar to above, but with manual migration approval step]

PHASE 5: DATABASE MIGRATION 🔄
├── Backup created (backup_20251003_220300)
├── 3 pending migrations detected:
│   ├── 20251003155142_create_societies_tables.exs
│   ├── 20251003160000_add_osint_indexes.exs
│   └── 20251003161500_update_user_schema.exs
├── ⚠️  MANUAL APPROVAL REQUIRED
└── Review migrations and type [APPROVE] to continue:

[User types: APPROVE]

├── Schema migrations executed ✅
├── Data seeding skipped (manual mode)
├── Migration verified ✅
└── Performance validated ✅

[Continues with health validation and traffic switching]
```

### Example 3: Emergency Rollback
```bash
/deploy production fresh auto

# Output: (Deployment starts normally but encounters critical error)

PHASE 6: HEALTH VALIDATION ❌
├── Application startup ✅
├── Database connectivity ✅
├── External dependencies ❌ (Anthropic API unreachable)
├── Smoke tests ❌ (LLM integration failing)
└── Critical error rate: 15% (threshold: 5%)

🚨 EMERGENCY ROLLBACK INITIATED
Reason: Critical error rate exceeded + External dependency failure

ROLLBACK EXECUTION:
├── Deployment halted ✅
├── Traffic routed to blue environment ✅
├── Green environment destroyed ✅
├── Notifications sent ✅
└── Rollback completed in 45 seconds

❌ DEPLOYMENT FAILED - ROLLBACK SUCCESSFUL
Environment: Production (back to v1.2.2)
Failure Reason: External API dependency failure
Blue Environment: Active and healthy
Recovery Plan Generated: .claude/recovery/recovery-plan-20251003-2203.md

Recommended Actions:
1. Verify Anthropic API status
2. Implement API fallback mechanisms
3. Add dependency health checks to pre-flight
4. Re-deploy after fixes verified in staging
```

## Integration Points

### CI/CD Integration
```yaml
# .github/workflows/deploy.yml
name: Automated Deployment
on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - name: Deploy to Staging
        run: /deploy staging incremental auto

      - name: Run Integration Tests
        run: mix test --only integration

      - name: Deploy to Production (on success)
        if: github.ref == 'refs/heads/main'
        run: /deploy production incremental auto
```

### Monitoring Integration
```typescript
// Monitoring system integration
interface MonitoringIntegration {
  // Real-time metrics streaming
  metrics: {
    datadog: 'enabled',
    prometheus: 'enabled',
    custom_telemetry: 'enabled'
  };

  // Alert routing
  alerts: {
    critical: ['pagerduty', 'slack', 'email'],
    warning: ['slack', 'email'],
    info: ['email']
  };

  // Dashboard links
  dashboards: {
    application: 'https://app.datadoghq.com/dashboard/prismatic',
    infrastructure: 'https://fly.io/apps/prismatic-osint-platform',
    database: 'https://fly.io/apps/prismatic-osint-db'
  };
}
```

## Configuration Management

### Environment-Specific Configuration
```typescript
interface EnvironmentConfig {
  staging: {
    resources: {
      memory: '1gb',
      cpus: 1,
      instances: 1
    },
    database: {
      size: 'development',
      backup_retention: '7 days'
    },
    monitoring: {
      alert_threshold: 'relaxed',
      log_level: 'debug'
    }
  };

  production: {
    resources: {
      memory: '2gb',
      cpus: 2,
      instances: 2,
      auto_scaling: true
    },
    database: {
      size: 'production',
      backup_retention: '30 days',
      high_availability: true
    },
    monitoring: {
      alert_threshold: 'strict',
      log_level: 'info',
      real_time_alerts: true
    }
  };
}
```

## Performance Metrics

### Deployment KPIs
- **Pre-flight Checks**: <30 seconds
- **Build Time**: <8 minutes (with cache)
- **Deployment Time**: <10 minutes total
- **Rollback Time**: <60 seconds
- **Zero-Downtime**: 99.9% achieved
- **Success Rate**: >95% (target)

### Resource Optimization
- **Docker Image Size**: <200MB (optimized)
- **Memory Usage**: <80% allocated
- **CPU Usage**: <60% allocated
- **Build Cache Hit Rate**: >80%
- **Deployment Parallelization**: 4x faster

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-03
**Dependencies**: flyio-cli, docker, postgresql-client
**Integration**: CI/CD, Monitoring, Alerting

---

**DEPLOYMENT COMMANDER NOTE**: This command represents the apex of deployment automation for the Prismatic Platform. It orchestrates multiple specialized agents to ensure reliable, fast, and safe deployments to Fly.io with comprehensive monitoring, automated rollback, and zero-downtime capabilities. Every deployment is monitored, validated, and can be recovered within seconds if issues arise.