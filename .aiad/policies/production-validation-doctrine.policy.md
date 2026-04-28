# Production Validation Doctrine — Doktrína produkční validace

**ID**: `production-validation-doctrine`
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: ABSOLUTE SUPREME — BEZ VÝJIMEK
**Vynucování**: POVINNÉ pro VŠECHNY produkční deploye
**Doktrína**: 3NL + NMND + NWB + FLLM + M5M + CZE + PRODUCTION EXCELLENCE
**Klasifikace**: P0 — ABSOLUTNÍ
**Vytvořeno**: 2026-03-13

## 🇨🇿 Manažerské shrnutí

Tato doktrína definuje třífázový pipeline produkčního deploymentu, který je nutný pro každý release na Fly.io produkční prostředí. Není to volitelný proces — bez splnění všech tří fází nelze deployovat. Cílem je předejít situaci, kdy něco co prošlo lokálně nebo v staging selhává v produkci kvůli rozdílu prostředí, latence, datovému objemu nebo race conditions.

První fáze (`just pre-deploy-validate`) běží před jakýmkoli buildem: spustí lokální quality gates (formátování, compile s warnings-as-errors, full test suite), validuje doctrine compliance přes `mix check.doctrines` proti všem devatenácti pilířům, ověří security posture (žádné hardcoded secrets, žádné nezavřené SEAL violations), zkontroluje dependency hygienu (žádné unstable git deps, žádné override bez justification).

Druhá fáze (`just deploy-validate <env>`) provede actual deployment na cílové prostředí (staging nebo production), počká na health-check stabilization, ověří že migrace proběhly cleanly, a sebere baseline performance metriky pro post-deploy comparison. V této fázi může deployment ještě být rolled back bez impactu na uživatele, pokud cokoli selže.

Třetí fáze (`just post-deploy-validate <env>`) běží po úspěšném deployi: smoke test core endpoints (health, key API routes, LiveView pages), functional checks proti reálné databázi, performance regression check proti baseline. Pokud post-deploy validace selže, automaticky spustí `just production-recover` který provede roll-back na předchozí release.

Politika also eviduje recovery scenarios, on-call protocols, a integration s production monitoring (telemetry, error tracking, alerting). Žádný production incident nesmí trvat déle než 5 minut bez aktivního response — to je tvrdé SLA pro platformu.

## Original English specification

---

## Doctrine Overview

This doctrine governs all production deployments on the Prismatic Platform. Every deployment MUST pass through a three-phase validation pipeline: **Pre-Deploy**, **Deploy**, and **Post-Deploy**. No phase may be skipped. No exceptions.

### Authority Hierarchy

| Level | Scope | Gate |
|-------|-------|------|
| **SUPREME** | Production deployment authorization | Manual approval required |
| **ABSOLUTE** | Pre-deploy quality gates | Automated enforcement |
| **MANDATORY** | Post-deploy validation | Automated + manual verification |
| **STANDARD** | Staging validation | Automated enforcement |

---

## Three-Phase Production Pipeline

### Phase 1: Pre-Deploy Validation (GATE: MUST PASS)

All checks MUST pass before deployment begins. Failure at any check blocks deployment.

#### 1.1 Code Quality Gates

```yaml
pre_deploy_quality:
  compilation:
    warnings_as_errors: true
    zero_warnings: mandatory
  formatting:
    check_formatted: true
    scope: all_modified_files
  static_analysis:
    credo: strict_mode
    dialyzer: required_for_changed_modules
  test_suite:
    all_tests_pass: mandatory
    coverage_threshold: 80%
    regression_tests: mandatory_for_bug_fixes
```

#### 1.2 Doctrine Compliance

```yaml
pre_deploy_doctrine:
  nmnd:
    no_stubs_in_lib: mandatory
    no_todo_fixme: mandatory
    complete_implementations: verified
  nwb:
    permanent_solutions_only: verified
    permanent_solutions: verified
  best_practices:
    validation_script: must_pass
    zero_errors: mandatory
```

#### 1.3 Security Validation

```yaml
pre_deploy_security:
  secrets_check:
    no_hardcoded_secrets: mandatory
    env_vars_used: verified
  dependency_audit:
    known_vulnerabilities: zero_critical
    outdated_deps: warning_only
  input_validation:
    boundary_checks: verified
```

#### 1.4 Build Verification

```yaml
pre_deploy_build:
  docker_build:
    multi_stage: required
    no_dev_deps: verified
    minimal_image: verified
  release:
    mix_release: must_succeed
    config_providers: verified
    runtime_config: validated
```

### Phase 2: Deploy Execution (STRATEGY: ROLLING + CANARY)

#### 2.1 Deployment Strategy

```yaml
deploy_strategy:
  staging:
    method: direct_deploy
    health_gate: 30_second_check
    auto_promote: true
  production:
    method: canary_then_rolling
    canary:
      instances: 1
      monitoring_window: 5_minutes
      health_checks: 30_attempts
      error_rate_threshold: 0.1%
    promotion:
      scale_to: 2_instances
      region: fra
      rolling_restart: true
    recovery:
      automatic_recover: on_health_failure
      manual_recover: on_error_spike
      verification: health_check_after_recover
```

#### 2.2 Database Migration Protocol

```yaml
migration_protocol:
  pre_migration:
    backup: recommended_for_destructive
    connection_check: mandatory
    extension_verification: mandatory
  execution:
    timeout: 60_seconds_per_migration
    retry: 3_attempts
    recover_on_failure: automatic
  post_migration:
    verification: schema_check
    seed_data: if_required
    index_verification: mandatory
```

### Phase 3: Post-Deploy Validation (GATE: MUST PASS)

All checks MUST pass within 5 minutes of deployment. Failure triggers automatic recover.

#### 3.1 Health Verification

```yaml
post_deploy_health:
  liveness:
    endpoint: /health/live
    expected_status: 200
    max_response_time: 500ms
    check_interval: 15s
  readiness:
    endpoint: /health/ready
    expected_status: 200
    max_response_time: 2000ms
    check_interval: 30s
    includes:
      - database_connection
      - redis_connection
      - meilisearch_connection
  api_health:
    endpoint: /api/v1/health
    expected_status: 200
    max_response_time: 1000ms
    response_validation: json_schema
```

#### 3.2 Functional Verification

```yaml
post_deploy_functional:
  smoke_tests:
    homepage: GET / returns 200
    api_health: GET /api/v1/health returns valid JSON
    static_assets: CSS/JS accessible
    websocket: LiveView connection establishes
  critical_paths:
    authentication: login_flow_works
    database_queries: basic_crud_operational
    search: meilisearch_responds
```

#### 3.3 Performance Verification

```yaml
post_deploy_performance:
  response_times:
    p50: under_100ms
    p95: under_500ms
    p99: under_2000ms
  resource_usage:
    memory: under_80_percent
    cpu: under_70_percent
    connections: under_pool_limit
  beam_health:
    process_count: under_500k
    message_queue: no_buildup
    scheduler_utilization: balanced
```

#### 3.4 Error Rate Monitoring

```yaml
post_deploy_errors:
  monitoring_window: 5_minutes
  thresholds:
    error_rate: under_0.1_percent
    crash_rate: zero
    timeout_rate: under_1_percent
  alerts:
    immediate: on_crash
    warning: on_error_spike
    info: on_performance_degradation
```

---

## Enforcement Mechanisms

### Automated Validation Pipeline

```bash
# Complete deployment pipeline with validation
just deploy-production    # Full pipeline: pre-validate → deploy → post-validate

# Individual phases
just pre-deploy-validate  # Phase 1: Quality gates + doctrine + security
just deploy-fly target    # Phase 2: Fly.io deployment with strategy
just post-deploy-validate # Phase 3: Health + functional + performance checks
```

### Validation Script Integration

```bash
# Production validation script
scripts/validate-production.sh [phase] [options]

# Phases:
#   pre     - Pre-deployment validation
#   post    - Post-deployment validation
#   full    - Complete pipeline (pre + deploy + post)
#   smoke   - Quick smoke test only

# Options:
#   --target=staging|production  Target environment
#   --dry-run                    Show what would be checked
#   --verbose                    Detailed output
#   --strict                     Zero-tolerance mode
```

### Violation Response Protocol

```yaml
violation_response:
  pre_deploy_failure:
    action: block_deployment
    notification: developer_terminal
    resolution: fix_and_retry
  deploy_failure:
    action: automatic_recover
    notification: team_alert
    resolution: investigate_and_fix
  post_deploy_failure:
    action: automatic_recover
    notification: incident_alert
    resolution: recover_first_investigate_second
    severity: P0_if_production
```

---

## DX Integration Requirements

### Developer Workflow

```
Developer Code → Pre-Deploy Validation → Staging Deploy → Staging Validate → Production Deploy → Production Validate
     ↓                    ↓                    ↓                  ↓                   ↓                    ↓
  Local Tests      Quality Gates          Health Check       Smoke Tests         Canary Deploy       Full Validation
                   Doctrine Check                            Performance          5-min Monitor        Error Monitoring
                   Security Scan                             Error Check          Health Gate          Performance Gate
```

### Command Reference

```bash
# DX-integrated commands (justfile)
just deploy-validate staging      # Deploy to staging + validate
just deploy-validate production   # Deploy to production + validate (requires confirmation)
just smoke-test staging           # Quick smoke test against staging
just smoke-test production        # Quick smoke test against production
just production-status            # Current production health status
just production-recover          # Emergency recover
just deploy-dry-run               # Show what would happen without deploying
```

### CI/CD Integration

```yaml
# Required in all deployment pipelines
deployment_gates:
  pre_deploy:
    - just pre-deploy-validate
    - just validate-ultimate-best-practices
  staging:
    - just deploy-validate staging
    - just smoke-test staging
  production:
    - just deploy-validate production
    - just post-deploy-validate production
  recover:
    - just production-recover
    - just smoke-test production
```

---

## Production Environment Specifications

### Infrastructure (Fly.io)

```yaml
production:
  app: prismatic-prod
  region: fra (Frankfurt)
  vm:
    size: performance-4x (4 CPU, 8GB RAM)
    count: 2 (minimum, HA)
    auto_scale: false (manual scaling)
  storage:
    volume: prismatic_prod_data (10GB)
    snapshots: 7-day retention
  networking:
    force_https: true
    internal_port: 8080
    api_port: 4004
    concurrency:
      soft_limit: 2000
      hard_limit: 2500
```

### Health Check Configuration

```yaml
health_checks:
  liveness:
    path: /health/live
    interval: 15s
    timeout: 5s
    grace_period: 60s
  readiness:
    path: /health/ready
    interval: 30s
    timeout: 10s
    grace_period: 60s
  api:
    path: /api/v1/health
    interval: 30s
    timeout: 10s
```

### Performance Baselines

```yaml
performance_baselines:
  page_load: under_250ms
  server_render: under_100ms
  liveview_mount: under_150ms
  health_check: under_10ms
  api_response: under_200ms
  database_query: under_50ms
  websocket_connect: under_500ms
```

---

## Compliance Verification

### Daily Monitoring

```bash
just production-status            # Current production health
just production-metrics           # Performance metrics summary
```

### Weekly Review

```bash
just production-audit             # Full production audit
just validate-production full     # Comprehensive validation
```

---

## Authority Statement

This doctrine has **ABSOLUTE SUPREME** authority over all production deployments. No deployment may proceed without full compliance. Violations trigger automatic recover and incident response.

**Zero tolerance for production instability. Excellence is the only standard.**

---

```yaml
enforcement:
  doctrine: "production-validation"
  version: "1.0.0"
  authority: "absolute-supreme"
  compliance: "mandatory"
  bypass: "forbidden"
  environments:
    - staging
    - production
```

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
