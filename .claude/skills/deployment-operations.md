# Deployment Operations

Comprehensive skill for managing zero-downtime deployments, production deployments, staging operations, and deployment orchestration across the platform ecosystem.

## Core Knowledge

Deployment operations manage the entire platform deployment lifecycle:
- **Zero-Downtime Deployments**: Blue-green and rolling deployment strategies
- **Production Operations**: Fly.io, Hopax.io, and multi-environment management
- **Staging Validation**: Pre-production testing and validation workflows
- **Emergency Deployments**: Rapid recovery and hotfix deployment procedures
- **Deployment Orchestration**: Multi-service coordination and dependency management

## Deployment Environments

### Environment Architecture
| Environment | Purpose | Infrastructure | Access Level |
|-------------|---------|---------------|-------------|
| **Development** | Local development | Local Docker/Mix | Full access |
| **Staging** | Pre-production validation | Staging infrastructure | Testing access |
| **Production** | Live platform operations | Fly.io / Hopax.io | Controlled access |
| **Emergency** | Rapid recovery operations | Hot-standby infrastructure | Emergency access |

## Zero-Downtime Deployment

### Blue-Green Deployment Strategy
```bash
# Prepare blue-green deployment
mix deploy.prepare --strategy blue-green --target production

# Deploy to green environment (new version)
mix deploy.green --version latest --health-check-timeout 300

# Traffic switching validation
mix deploy.validate --green-environment --health-checks --performance-tests

# Switch traffic from blue to green
mix deploy.switch --from blue --to green --gradual --rollback-ready

# Blue environment cleanup (after validation)
mix deploy.cleanup --blue-environment --preserve-rollback-capability
```

### Rolling Deployment
```bash
# Rolling deployment with instance replacement
mix deploy.rolling --instances gradual --max-unavailable 25% --health-checks

# Canary deployment (subset of traffic)
mix deploy.canary --traffic-percentage 10 --monitoring enhanced --auto-rollback

# Full rollout after canary validation
mix deploy.rollout --complete --traffic 100 --monitoring continued
```

## Production Deployment Operations

### Fly.io Deployment
```bash
# Fly.io production deployment
mix deploy.fly --production --app prismatic-prod --zero-downtime

# Fly.io health monitoring
mix deploy.fly.monitor --health-checks --metrics --alerts

# Fly.io scaling operations
mix deploy.fly.scale --instances auto --regions multi --load-balancing
```

### Hopax.io Deployment (CER System)
```bash
# Hopax.io deployment for CER compliance system
mix deploy.hopax --cer-system --compliance-validated --security-audit

# Hopax.io API deployment
mix deploy.hopax.api --endpoints validated --authentication verified --encryption enabled

# Hopax.io monitoring and compliance
mix deploy.hopax.monitor --compliance real-time --audit-trail --regulatory-alerts
```

### Multi-Environment Coordination
```bash
# Coordinated deployment across environments
mix deploy.coordinate --environments staging,production --dependency-order

# Cross-environment validation
mix deploy.validate --cross-environment --data-consistency --api-compatibility
```

## Staging Operations

### Staging Deployment and Validation
```bash
# Staging environment deployment
mix deploy.staging --version candidate --full-validation --regression-tests

# Staging data preparation
mix deploy.staging.data --synthetic --realistic --anonymized --compliance-safe

# Staging performance testing
mix deploy.staging.perf --load-testing --stress-testing --capacity-planning
```

### Staging-to-Production Promotion
```bash
# Validate staging readiness for production
mix deploy.promote.validate --staging-success --quality-gates --performance-benchmarks

# Promote staging build to production
mix deploy.promote --from staging --to production --zero-downtime --monitoring

# Post-promotion validation
mix deploy.promote.verify --production-health --functionality --performance --rollback-ready
```

## Emergency Deployment Operations

### Hotfix Deployment
```bash
# Emergency hotfix deployment
mix deploy.hotfix --critical --bypass-staging --emergency-approval --rollback-ready

# Rapid deployment validation
mix deploy.hotfix.validate --minimal-tests --critical-path-only --fast-feedback

# Emergency monitoring
mix deploy.hotfix.monitor --enhanced --real-time --incident-response --escalation
```

### Disaster Recovery
```bash
# Disaster recovery deployment
mix deploy.disaster-recovery --activate --backup-restoration --service-continuity

# Emergency infrastructure provisioning
mix deploy.emergency.infra --provision --auto-scaling --load-balancing --monitoring

# Service restoration validation
mix deploy.recovery.validate --critical-services --data-integrity --user-access
```

## Deployment Monitoring and Validation

### Health Checks and Monitoring
```bash
# Comprehensive deployment health checks
mix deploy.health --all-services --dependencies --external-integrations

# Real-time deployment monitoring
mix deploy.monitor --metrics --logs --alerts --dashboards --real-time

# Performance monitoring post-deployment
mix deploy.performance --latency --throughput --error-rates --resource-utilization
```

### Deployment Validation
```bash
# Functional validation post-deployment
mix deploy.validate --functional-tests --integration-tests --smoke-tests

# Data consistency validation
mix deploy.validate.data --integrity --consistency --backup-verification --migration-success

# Security validation
mix deploy.validate.security --authentication --authorization --encryption --vulnerability-scan
```

## Deployment Automation

### CI/CD Integration
```bash
# GitLab CI/CD deployment pipeline
mix deploy.cicd --gitlab --automated --quality-gates --approval-workflows

# Automated deployment triggers
mix deploy.triggers --git-tags --quality-thresholds --approval-gates --scheduling

# Pipeline monitoring and notifications
mix deploy.pipeline.monitor --status --notifications --failure-alerts --success-confirmations
```

### Infrastructure as Code
```bash
# Infrastructure deployment automation
mix deploy.infrastructure --terraform --ansible --docker-compose --kubernetes

# Configuration management
mix deploy.config --environment-specific --secrets-management --feature-flags --monitoring

# Infrastructure validation
mix deploy.infra.validate --provisioning --networking --security --compliance
```

## Deployment Rollback Operations

### Automated Rollback
```bash
# Automated rollback triggers
mix deploy.rollback.auto --health-threshold --error-rate-threshold --performance-degradation

# Selective rollback (specific services)
mix deploy.rollback --services "service1,service2" --preserve-data --minimize-impact

# Emergency rollback
mix deploy.rollback.emergency --immediate --all-services --data-protection --incident-response
```

### Rollback Validation
```bash
# Post-rollback validation
mix deploy.rollback.validate --service-restoration --data-integrity --functionality

# Rollback impact analysis
mix deploy.rollback.analyze --downtime --data-loss --service-degradation --user-impact
```

## Platform-Specific Deployments

### Elixir/Phoenix Application Deployment
```bash
# Elixir release deployment
mix deploy.release --production --optimized --minimal-downtime --hot-upgrades

# Phoenix LiveView deployment
mix deploy.phoenix --liveview --websockets --session-management --real-time-features

# OTP application deployment
mix deploy.otp --supervision-trees --fault-tolerance --distributed-systems --clustering
```

### Database Migration Deployment
```bash
# Safe database migration deployment
mix deploy.migration --safe --rollback-ready --data-preservation --performance-optimized

# Migration validation
mix deploy.migration.validate --schema-consistency --data-integrity --performance-impact

# Migration rollback procedures
mix deploy.migration.rollback --data-safe --minimal-downtime --consistency-preserved
```

## Deployment Security

### Security Validation
```bash
# Pre-deployment security scan
mix deploy.security --vulnerability-scan --dependency-check --secret-detection --compliance

# Deployment security hardening
mix deploy.security.harden --firewall --encryption --authentication --authorization --audit

# Post-deployment security validation
mix deploy.security.validate --penetration-test --security-baseline --compliance-check
```

### Secrets and Configuration Management
```bash
# Secure secrets deployment
mix deploy.secrets --vault --rotation --encryption --access-control --audit-trail

# Configuration management
mix deploy.config --environment-variables --feature-flags --runtime-configuration --validation
```

## Deployment Metrics and Analytics

### Performance Metrics
| Metric | Target | Monitoring | Alert Threshold |
|--------|---------|------------|----------------|
| **Deployment Time** | <15 minutes | Real-time | >30 minutes |
| **Downtime** | 0 seconds | Continuous | >5 seconds |
| **Success Rate** | >99.9% | Per deployment | <99% |
| **Rollback Time** | <5 minutes | Emergency | >10 minutes |

### Deployment Analytics
```bash
# Deployment success analytics
mix deploy.analytics --success-rates --deployment-frequency --lead-time --recovery-time

# Performance impact analysis
mix deploy.analytics.performance --before-after --degradation-detection --optimization-recommendations
```

## Rules and Constraints

- **Zero-downtime mandatory**: Production deployments must maintain service availability
- **Rollback capability required**: All deployments must support rapid rollback procedures
- **Quality gates enforcement**: Deployments blocked by quality violations
- **Security validation required**: All deployments must pass security scans
- **Monitoring mandatory**: All deployments require real-time monitoring setup

## Anti-Patterns to Avoid

- Direct production deployment without staging validation
- Deployments without rollback procedures
- Skipping health checks for "simple" deployments
- Manual deployment processes for production environments
- Deployment without proper monitoring and alerting setup

## Related Skills

- `archer-supreme-operations.md` - Mission-critical deployment operations
- `advanced-quality-enforcement.md` - Quality gates in deployment pipeline
- `emergency-operations.md` - Emergency deployment and recovery procedures
- `cer-compliance-operations.md` - CER system deployment to Hopax.io