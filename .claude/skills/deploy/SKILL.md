---
name: deploy
description: One-command deployment orchestration for Prismatic Platform to Fly.io with comprehensive pre-flight checks, intelligent error recovery, and automated health validation.
---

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
PHASE 7: SMOKE TESTS & LOG ANALYSIS
    ├── Execute comprehensive smoke tests
    ├── Fetch and analyze fly.io logs
    ├── Error pattern detection
    ├── Performance regression detection
    └── Dependency validation
    ↓
PHASE 8: AUTOMATED ISSUE RESOLUTION (if issues detected)
    ├── Root cause analysis from logs
    ├── Generate fix recommendations
    ├── Create fix branch (fix/deploy-YYYYMMDD-HHMMSS)
    ├── Apply automated fixes
    ├── Run local tests
    ├── Deploy fix to staging first
    ├── Verify fix deployment
    ├── Deploy to production (if staging succeeds)
    ├── Merge fix branch to main
    └── Clean up fix branch
    ↓
PHASE 9: COMPLETION & MONITORING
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
        rollbackCapability: true,
        autoFixEnabled: true  // NEW: Enable automated fix workflow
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
      qa: 'deployment-qa-specialist',

      // NEW: Automated fix workflow specialists
      logAnalysis: 'log-analysis-specialist',
      errorDetection: 'error-pattern-detection-specialist',
      autoFix: 'automated-fix-generator',
      gitOps: 'git-operations-specialist',
      testRunner: 'qa-testing-specialist'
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

## Smoke Test System

### Comprehensive Post-Deployment Testing
```typescript
interface SmokeTestSuite {
  // Critical path testing
  criticalPaths: {
    healthEndpoint: async () => {
      const response = await fetch('/health');
      assert(response.status === 200, 'Health endpoint failed');
      assert(response.json().status === 'ok', 'Health status not ok');
    },

    databaseConnectivity: async () => {
      const response = await fetch('/api/health/database');
      assert(response.json().connected === true, 'Database not connected');
      assert(response.json().pool_size > 0, 'No database connections');
    },

    authenticationFlow: async () => {
      const login = await fetch('/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'test@example.com', password: 'test' })
      });
      assert(login.status === 200, 'Authentication failed');
    },

    apiEndpoints: async () => {
      const endpoints = ['/api/v1/status', '/api/v1/metrics', '/api/v1/health'];
      for (const endpoint of endpoints) {
        const response = await fetch(endpoint);
        assert(response.status < 500, `Endpoint ${endpoint} returned server error`);
      }
    },

    liveDashboard: async () => {
      const response = await fetch('/dashboard');
      assert(response.status === 200, 'Dashboard not accessible');
      const html = await response.text();
      assert(html.includes('Prismatic'), 'Dashboard content invalid');
    }
  };

  // Performance validation
  performanceTests: {
    responseTime: async () => {
      const start = Date.now();
      await fetch('/');
      const duration = Date.now() - start;
      assert(duration < 1000, `Response time too slow: ${duration}ms`);
    },

    throughput: async () => {
      const requests = Array(100).fill(null).map(() => fetch('/health'));
      const results = await Promise.all(requests);
      const successful = results.filter(r => r.status === 200).length;
      assert(successful >= 95, `Low success rate: ${successful}%`);
    },

    memoryUsage: async () => {
      const metrics = await fetch('/api/metrics/memory').then(r => r.json());
      assert(metrics.usage_percent < 90, `High memory usage: ${metrics.usage_percent}%`);
    }
  };

  // Integration testing
  integrationTests: {
    externalDependencies: async () => {
      const dependencies = ['anthropic', 'meilisearch', 'postgresql'];
      for (const dep of dependencies) {
        const status = await fetch(`/api/health/${dep}`).then(r => r.json());
        assert(status.available === true, `${dep} not available`);
      }
    },

    backgroundJobs: async () => {
      const jobs = await fetch('/api/jobs/status').then(r => r.json());
      assert(jobs.workers > 0, 'No background workers running');
      assert(jobs.queue_size < 1000, 'Job queue backing up');
    }
  };
}
```

## Log Analysis & Investigation

### Fly.io Log Fetching & Analysis
```typescript
interface LogAnalysisSystem {
  // Fetch logs from fly.io
  async fetchLogs(appName: string, timeWindow: string = '5m'): Promise<LogStream> {
    const command = `flyctl logs -a ${appName} --since ${timeWindow}`;
    const logs = await exec(command);

    return {
      raw: logs,
      timestamp: new Date(),
      lineCount: logs.split('\n').length,
      source: `fly.io/${appName}`
    };
  }

  // Error pattern detection
  async detectErrorPatterns(logs: LogStream): Promise<ErrorPattern[]> {
    const patterns = {
      // Application errors
      elixirCrash: /\*\* \(.*Error\) (.*)/g,
      phoenixError: /\[error\] #PID<.*> running .* Cowboy\.Handler/g,
      databaseError: /\[error\] .*Postgrex.*/g,

      // Infrastructure errors
      memoryExhaustion: /killed due to memory/gi,
      connectionRefused: /connection refused/gi,
      timeout: /timeout/gi,

      // Performance issues
      slowQuery: /query took (\d+)ms/g,
      highLatency: /response_time_ms=(\d+)/g,

      // Dependency failures
      apiFailure: /API.*failed|External.*error/gi,
      networkError: /ECONNREFUSED|ETIMEDOUT|EHOSTUNREACH/gi
    };

    const detectedErrors: ErrorPattern[] = [];

    for (const [errorType, pattern] of Object.entries(patterns)) {
      const matches = logs.raw.match(pattern);
      if (matches && matches.length > 0) {
        detectedErrors.push({
          type: errorType,
          count: matches.length,
          samples: matches.slice(0, 5),
          severity: calculateSeverity(errorType, matches.length),
          firstOccurrence: extractTimestamp(matches[0]),
          suggestedFix: generateFixSuggestion(errorType, matches)
        });
      }
    }

    return detectedErrors;
  }

  // Root cause analysis
  async analyzeRootCause(errors: ErrorPattern[]): Promise<RootCauseAnalysis> {
    // Prioritize errors by severity and frequency
    const critical = errors.filter(e => e.severity === 'critical');
    const warnings = errors.filter(e => e.severity === 'warning');

    // Identify cascading failures
    const cascadingFailures = identifyCascadingFailures(errors);

    // Generate fix recommendations
    const recommendations = errors.map(error => ({
      error: error.type,
      rootCause: inferRootCause(error),
      fixStrategy: determineFixStrategy(error),
      estimatedComplexity: estimateFixComplexity(error),
      automatable: canAutomate(error)
    }));

    return {
      criticalErrors: critical,
      warnings: warnings,
      cascadingFailures: cascadingFailures,
      recommendations: recommendations.filter(r => r.automatable),
      manualInterventionRequired: recommendations.filter(r => !r.automatable)
    };
  }

  // Performance regression detection
  async detectPerformanceRegression(
    currentMetrics: Metrics,
    baselineMetrics: Metrics
  ): Promise<RegressionReport> {
    const regressions = [];

    // Response time regression
    if (currentMetrics.p95_response_time > baselineMetrics.p95_response_time * 1.5) {
      regressions.push({
        metric: 'response_time',
        baseline: baselineMetrics.p95_response_time,
        current: currentMetrics.p95_response_time,
        degradation: `${Math.round((currentMetrics.p95_response_time / baselineMetrics.p95_response_time - 1) * 100)}%`,
        severity: 'high'
      });
    }

    // Memory regression
    if (currentMetrics.memory_usage > baselineMetrics.memory_usage * 1.3) {
      regressions.push({
        metric: 'memory_usage',
        baseline: baselineMetrics.memory_usage,
        current: currentMetrics.memory_usage,
        degradation: `${Math.round((currentMetrics.memory_usage / baselineMetrics.memory_usage - 1) * 100)}%`,
        severity: 'medium'
      });
    }

    return {
      hasRegression: regressions.length > 0,
      regressions: regressions,
      recommendation: regressions.length > 0 ? 'rollback' : 'proceed'
    };
  }
}
```

## Automated Issue Resolution Workflow

### Intelligent Fix Generation & Deployment
```typescript
interface AutomatedFixWorkflow {
  // Step 1: Analyze issue and generate fix
  async generateFix(rootCause: RootCauseAnalysis): Promise<FixProposal> {
    const fixes: CodeFix[] = [];

    for (const error of rootCause.recommendations) {
      switch (error.error) {
        case 'databaseError':
          fixes.push({
            file: 'config/prod.exs',
            change: 'increase pool_size and timeout',
            code: `
              config :prismatic, Prismatic.Repo,
                pool_size: 20,  # Increased from 10
                timeout: 30_000, # Increased from 15_000
                queue_target: 100
            `,
            reason: 'Database connection pool exhaustion detected'
          });
          break;

        case 'memoryExhaustion':
          fixes.push({
            file: 'fly.toml',
            change: 'increase memory allocation',
            code: `
              [vm]
                memory = '2gb'  # Increased from 1gb
                cpu_kind = 'shared'
                cpus = 2
            `,
            reason: 'Application killed due to memory limits'
          });
          break;

        case 'slowQuery':
          fixes.push({
            file: 'lib/prismatic/queries.ex',
            change: 'add database indexes',
            code: generateIndexMigration(error.samples),
            reason: 'Slow queries detected on frequently accessed tables'
          });
          break;

        case 'apiFailure':
          fixes.push({
            file: 'lib/prismatic/external_api.ex',
            change: 'add retry logic and circuit breaker',
            code: `
              defmodule Prismatic.ExternalAPI do
                use Tesla

                # Add retry middleware
                plug Tesla.Middleware.Retry,
                  delay: 500,
                  max_retries: 3,
                  should_retry: fn
                    {:ok, %{status: status}} when status in [429, 503] -> true
                    {:error, _} -> true
                    _ -> false
                  end

                # Add circuit breaker
                @circuit_breaker_threshold 5
                @circuit_breaker_timeout 60_000
              end
            `,
            reason: 'External API failures without retry protection'
          });
          break;
      }
    }

    return {
      fixes: fixes,
      testingRequired: true,
      estimatedRisk: assessRisk(fixes),
      rollbackPlan: generateRollbackPlan(fixes)
    };
  }

  // Step 2: Create fix branch
  async createFixBranch(): Promise<BranchInfo> {
    const timestamp = new Date().toISOString().replace(/[:.]/g, '-').slice(0, -5);
    const branchName = `fix/deploy-${timestamp}`;

    await exec(`git checkout -b ${branchName}`);

    return {
      name: branchName,
      baseBranch: 'main',
      timestamp: timestamp,
      purpose: 'Automated deployment fix'
    };
  }

  // Step 3: Apply fixes
  async applyFixes(proposal: FixProposal, branch: BranchInfo): Promise<ApplyResult> {
    const appliedFixes = [];

    for (const fix of proposal.fixes) {
      try {
        // Read current file
        const currentContent = await readFile(fix.file);

        // Apply fix (using AI to intelligently merge changes)
        const newContent = await intelligentlyApplyFix(currentContent, fix);

        // Write updated file
        await writeFile(fix.file, newContent);

        // Stage change
        await exec(`git add ${fix.file}`);

        appliedFixes.push({
          file: fix.file,
          status: 'applied',
          diff: await exec(`git diff --cached ${fix.file}`)
        });
      } catch (error) {
        appliedFixes.push({
          file: fix.file,
          status: 'failed',
          error: error.message
        });
      }
    }

    // Commit changes
    const commitMessage = `fix(deploy): Automated deployment fixes

${proposal.fixes.map(f => `- ${f.reason}`).join('\n')}

Generated by automated deployment fix workflow
Branch: ${branch.name}
Timestamp: ${branch.timestamp}`;

    await exec(`git commit -m "${commitMessage}"`);

    return {
      appliedFixes: appliedFixes,
      commitHash: await exec('git rev-parse HEAD'),
      branch: branch.name
    };
  }

  // Step 4: Run local tests
  async runLocalTests(): Promise<TestResults> {
    console.log('🧪 Running local test suite...');

    const testResults = {
      unit: await exec('mix test'),
      integration: await exec('mix test --only integration'),
      format: await exec('mix format --check-formatted'),
      credo: await exec('mix credo --strict')
    };

    const allPassed = Object.values(testResults).every(result =>
      result.includes('0 failures')
    );

    return {
      passed: allPassed,
      results: testResults,
      recommendation: allPassed ? 'deploy' : 'manual_review'
    };
  }

  // Step 5: Deploy to staging
  async deployToStaging(branch: BranchInfo): Promise<StagingDeployResult> {
    console.log('🚀 Deploying fix to staging...');

    // Push branch to remote
    await exec(`git push origin ${branch.name}`);

    // Deploy to staging using fly.io
    const stagingApp = 'prismatic-staging';
    await exec(`flyctl deploy --app ${stagingApp} --image-label ${branch.name}`);

    // Wait for deployment
    await waitForDeployment(stagingApp, 300);

    // Run smoke tests on staging
    const smokeTests = await runSmokeTests(stagingApp);

    // Fetch and analyze logs
    const logs = await fetchLogs(stagingApp, '5m');
    const errors = await detectErrorPatterns(logs);

    return {
      deployed: true,
      smokeTests: smokeTests,
      errors: errors,
      healthy: smokeTests.passed && errors.length === 0,
      recommendation: errors.length === 0 ? 'deploy_production' : 'investigate'
    };
  }

  // Step 6: Deploy to production (if staging succeeds)
  async deployToProduction(branch: BranchInfo): Promise<ProductionDeployResult> {
    console.log('🚀 Deploying fix to production...');

    const productionApp = 'prismatic-production';

    // Deploy with blue-green strategy
    await exec(`flyctl deploy --app ${productionApp} --strategy bluegreen --image-label ${branch.name}`);

    // Wait for deployment
    await waitForDeployment(productionApp, 300);

    // Run comprehensive smoke tests
    const smokeTests = await runSmokeTests(productionApp);

    // Monitor for 5 minutes
    console.log('📊 Monitoring deployment for 5 minutes...');
    const monitoringResults = await monitorDeployment(productionApp, 300);

    return {
      deployed: true,
      smokeTests: smokeTests,
      monitoring: monitoringResults,
      healthy: smokeTests.passed && monitoringResults.stable,
      recommendation: monitoringResults.stable ? 'merge' : 'rollback'
    };
  }

  // Step 7: Merge fix branch
  async mergeFix(branch: BranchInfo): Promise<MergeResult> {
    console.log('🔀 Merging fix branch to main...');

    // Switch to main
    await exec('git checkout main');

    // Pull latest
    await exec('git pull origin main');

    // Merge fix branch
    await exec(`git merge --no-ff ${branch.name} -m "Merge automated deployment fix ${branch.name}"`);

    // Push to main
    await exec('git push origin main');

    // Delete fix branch
    await exec(`git branch -d ${branch.name}`);
    await exec(`git push origin --delete ${branch.name}`);

    return {
      merged: true,
      branch: branch.name,
      deletedBranch: true,
      mainUpdated: true
    };
  }

  // Complete automated fix workflow
  async executeAutomatedFix(rootCause: RootCauseAnalysis): Promise<FixWorkflowResult> {
    try {
      // Generate fix proposal
      console.log('🔧 Generating automated fixes...');
      const proposal = await this.generateFix(rootCause);

      if (proposal.estimatedRisk === 'high') {
        return {
          status: 'manual_review_required',
          reason: 'Fix complexity requires manual review',
          proposal: proposal
        };
      }

      // Create fix branch
      console.log('🌿 Creating fix branch...');
      const branch = await this.createFixBranch();

      // Apply fixes
      console.log('📝 Applying fixes...');
      const applied = await this.applyFixes(proposal, branch);

      if (applied.appliedFixes.some(f => f.status === 'failed')) {
        return {
          status: 'fix_application_failed',
          reason: 'Some fixes could not be applied',
          details: applied
        };
      }

      // Run local tests
      console.log('🧪 Running local tests...');
      const localTests = await this.runLocalTests();

      if (!localTests.passed) {
        return {
          status: 'tests_failed',
          reason: 'Local tests failed after applying fixes',
          tests: localTests,
          branch: branch.name
        };
      }

      // Deploy to staging
      const stagingResult = await this.deployToStaging(branch);

      if (!stagingResult.healthy) {
        return {
          status: 'staging_deployment_failed',
          reason: 'Staging deployment not healthy',
          staging: stagingResult,
          branch: branch.name
        };
      }

      // Deploy to production
      const productionResult = await this.deployToProduction(branch);

      if (!productionResult.healthy) {
        console.log('🚨 Production deployment unhealthy - rolling back...');
        await rollbackDeployment('prismatic-production');

        return {
          status: 'production_deployment_failed',
          reason: 'Production deployment not healthy - rolled back',
          production: productionResult,
          branch: branch.name
        };
      }

      // Merge fix branch
      const mergeResult = await this.mergeFix(branch);

      return {
        status: 'success',
        message: 'Automated fix deployed and merged successfully',
        branch: branch.name,
        fixes: proposal.fixes.length,
        merged: mergeResult.merged,
        timeline: {
          fixGeneration: '30s',
          testing: '2m',
          stagingDeployment: '5m',
          productionDeployment: '8m',
          total: '15m 30s'
        }
      };

    } catch (error) {
      return {
        status: 'error',
        reason: error.message,
        recommendation: 'Manual intervention required'
      };
    }
  }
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

### Example 3: Automated Fix Workflow
```bash
/deploy production fresh auto

# Output:
🚀 DEPLOYMENT ORCHESTRATION INITIATED
Target: Prismatic Platform → Fly.io (Production)
Strategy: Fresh build, Auto migrations, Blue-green deployment

[PHASES 1-6 complete successfully as in Example 1]

PHASE 7: SMOKE TESTS & LOG ANALYSIS 🔄
├── Comprehensive smoke tests executed
├── Health endpoint: ✅ (200 OK)
├── Database connectivity: ✅ (pool healthy)
├── API endpoints: ⚠️  (2/10 endpoints returning 500 errors)
├── Live dashboard: ✅ (accessible)
├── Performance tests: ✅ (P95: 220ms)
└── Fetching fly.io logs for analysis...

📊 LOG ANALYSIS RESULTS:
├── Total log lines: 15,234
├── Errors detected: 47 errors in last 5 minutes
├── Error patterns identified:
│   ├── databaseError: 32 occurrences (HIGH severity)
│   │   └── "connection not available: pool timeout"
│   ├── memoryExhaustion: 0 occurrences
│   └── slowQuery: 15 occurrences (MEDIUM severity)
│       └── "query took 1250ms on users table"
└── Root cause: Database connection pool exhaustion

⚠️  DEPLOYMENT ISSUES DETECTED - INITIATING AUTOMATED FIX WORKFLOW

PHASE 8: AUTOMATED ISSUE RESOLUTION 🔄

Step 1: Generating Automated Fixes 🔧
├── Analyzing root cause: Database connection pool exhaustion
├── Fix proposal generated:
│   ├── Fix #1: Increase pool_size from 10 to 20 (config/prod.exs)
│   ├── Fix #2: Increase timeout from 15s to 30s (config/prod.exs)
│   ├── Fix #3: Add index on users.email (migration)
│   └── Estimated risk: LOW
├── Fixes automatable: ✅ (all fixes can be automated)
└── Proceeding with automated fix...

Step 2: Creating Fix Branch 🌿
├── Branch created: fix/deploy-2025-10-04T15-30-00
├── Base branch: main
└── Purpose: Automated deployment fix

Step 3: Applying Fixes 📝
├── Reading config/prod.exs...
├── Applying database pool configuration changes...
├── Generating migration for users.email index...
├── Staging changes...
└── Committing fixes...
    Commit: a3f8b21 "fix(deploy): Automated deployment fixes"
    - Database connection pool exhaustion detected
    - Slow queries detected on frequently accessed tables

Step 4: Running Local Tests 🧪
├── Unit tests: ✅ (156 tests, 0 failures)
├── Integration tests: ✅ (42 tests, 0 failures)
├── Code formatting: ✅ (all files formatted)
├── Static analysis: ✅ (0 issues found)
└── All tests passed! Proceeding to staging deployment...

Step 5: Deploying to Staging 🚀
├── Pushing branch to remote: fix/deploy-2025-10-04T15-30-00
├── Deploying to prismatic-staging...
├── Build complete (8m 12s)
├── Green environment created
├── Database migrations executed (1 new migration)
├── Application started successfully
├── Running smoke tests on staging...
│   ├── Health endpoint: ✅
│   ├── Database connectivity: ✅ (pool: 20 connections)
│   ├── API endpoints: ✅ (10/10 endpoints healthy)
│   ├── Performance: ✅ (P95: 165ms - improved!)
│   └── Error rate: ✅ (0 errors in 5 minutes)
├── Fetching staging logs...
└── Staging deployment healthy! ✅

Step 6: Deploying Fix to Production 🚀
├── Deploying to prismatic-production with blue-green strategy...
├── Build complete (8m 08s)
├── Green environment created
├── Database migrations executed
├── Traffic switching: 1% → 10% → 50% → 100%
├── Running comprehensive smoke tests...
│   ├── Health endpoint: ✅
│   ├── Database connectivity: ✅ (pool: 20 connections, no timeouts)
│   ├── API endpoints: ✅ (10/10 endpoints healthy)
│   ├── Performance: ✅ (P95: 150ms - improved by 32%)
│   └── Error rate: ✅ (0 errors)
├── Monitoring for 5 minutes...
│   ├── Minute 1: ✅ (0 errors, avg latency: 145ms)
│   ├── Minute 2: ✅ (0 errors, avg latency: 142ms)
│   ├── Minute 3: ✅ (0 errors, avg latency: 148ms)
│   ├── Minute 4: ✅ (0 errors, avg latency: 141ms)
│   ├── Minute 5: ✅ (0 errors, avg latency: 143ms)
│   └── Production deployment stable and healthy! ✅
└── Blue environment retired

Step 7: Merging Fix Branch 🔀
├── Switching to main branch...
├── Pulling latest changes...
├── Merging fix/deploy-2025-10-04T15-30-00...
├── Pushing to remote...
├── Deleting fix branch locally and remotely...
└── Fix merged successfully! ✅

✅ AUTOMATED FIX WORKFLOW COMPLETE

Deployment Status: SUCCESS (with automated fixes)
Environment: Production
Version: v1.2.3-a3f8b21
Fix Branch: fix/deploy-2025-10-04T15-30-00 (merged to main)
Fixes Applied: 3
  1. Increased database pool_size from 10 to 20
  2. Increased database timeout from 15s to 30s
  3. Added index on users.email for query performance

Timeline:
├── Initial deployment: 8m 32s
├── Issue detection: 45s
├── Fix generation: 30s
├── Local testing: 2m 15s
├── Staging deployment: 8m 12s
├── Production deployment: 8m 08s
├── Merge to main: 25s
└── Total time: 28m 47s

Performance Improvement:
├── Response time: 220ms → 150ms (32% faster)
├── Error rate: 15% → 0% (100% improvement)
├── Database query time: 1250ms → 280ms (78% faster)
└── Connection pool timeouts: 32 → 0 (100% improvement)

Health Status: All systems operational
Monitoring: Active with baseline metrics updated
Rollback Plan: Available (blue environment backup preserved)

🎉 DEPLOYMENT SUCCESSFUL WITH AUTOMATED FIXES APPLIED AND MERGED
```

### Example 4: Emergency Rollback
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
**Version**: 2.0.0
**Last Updated**: 2025-10-04
**Dependencies**: flyio-cli, docker, postgresql-client, git
**Integration**: CI/CD, Monitoring, Alerting, Automated Fix Workflow

---

**DEPLOYMENT COMMANDER NOTE**: This command represents the apex of deployment automation for the Prismatic Platform. It orchestrates multiple specialized agents to ensure reliable, fast, and safe deployments to Fly.io with:

- **Comprehensive Monitoring**: Real-time health checks and performance validation
- **Automated Rollback**: Instant recovery within 60 seconds if issues arise
- **Zero-Downtime Deployment**: Blue-green strategy with gradual traffic shifting
- **🚀 NEW: Automated Issue Resolution**: Intelligent log analysis, fix generation, branch creation, testing, deployment, and automatic merging
- **Smoke Testing**: Comprehensive post-deployment validation suite
- **Performance Regression Detection**: Automatic baseline comparison and degradation alerts

The automated fix workflow represents a breakthrough in deployment intelligence - when issues are detected, the system:
1. Analyzes fly.io logs and identifies error patterns
2. Generates automated fixes for common issues (database pool, memory, slow queries, API failures)
3. Creates a fix branch with timestamped name
4. Applies fixes and runs comprehensive tests
5. Deploys to staging first for validation
6. Deploys to production with blue-green strategy
7. Automatically merges successful fixes to main branch

This creates a fully autonomous deployment pipeline capable of self-healing and continuous improvement.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
