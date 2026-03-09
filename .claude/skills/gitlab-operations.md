# GitLab Operations

Comprehensive skill for managing GitLab CI/CD operations, milestone management, pipeline orchestration, and GitLab ecosystem integration across the platform.

## Core Knowledge

GitLab operations encompass the complete DevOps lifecycle management:
- **CI/CD Pipeline Management**: Automated build, test, and deployment workflows
- **Milestone Management**: Project milestones, issue tracking, and delivery coordination
- **Repository Operations**: Git operations, branch management, and code collaboration
- **Integration Workflows**: GitLab integration with platform systems and external tools
- **Security and Compliance**: GitLab security features, compliance scanning, and audit trails

## GitLab Environment Architecture

### Repository Structure
```bash
# Primary repository configurations
gitlab.com/korczis/prismatic-platform     # Main platform repository
├── .gitlab-ci.yml                        # CI/CD pipeline configuration
├── .gitlab/                              # GitLab-specific configurations
│   ├── issue_templates/                  # Issue templates
│   ├── merge_request_templates/          # MR templates
│   └── workflows/                        # Custom workflows
└── scripts/ci/                          # CI/CD scripts and utilities
```

### CI/CD Pipeline Architecture
```yaml
# GitLab CI/CD pipeline stages
stages:
  - validate          # Quality gates, linting, security scans
  - test              # Unit tests, integration tests, coverage
  - build             # Application builds, container images
  - deploy-staging    # Staging environment deployment
  - deploy-production # Production deployment (manual)
  - monitoring        # Post-deployment monitoring and validation
```

## GitLab CI/CD Operations

### Pipeline Management
```bash
# Pipeline status monitoring
mix gitlab.pipeline --status --project-id --branch main

# Pipeline triggering and control
mix gitlab.pipeline --trigger --branch deployment --variables ENV=production

# Pipeline artifact management
mix gitlab.artifacts --download --job-name "build" --artifacts-path
```

### Job and Stage Operations
```bash
# Individual job management
mix gitlab.job --status --job-id --retry-failed --logs

# Stage-specific operations
mix gitlab.stage --validate --test --deploy --monitoring

# Parallel job execution monitoring
mix gitlab.parallel --jobs --status --coordination --dependencies
```

### Environment Management
```bash
# Environment deployment management
mix gitlab.environment --deploy staging --health-check --rollback-ready

# Environment promotion workflows
mix gitlab.promote --from staging --to production --approval-required --automation

# Environment monitoring and validation
mix gitlab.environment --monitor --metrics --health-status --performance
```

## Milestone and Project Management

### Milestone Operations
```bash
# Milestone creation and management
mix gitlab.milestone --create "Platform v2.1.0" --due-date "2026-03-15" --description

# Milestone progress tracking
mix gitlab.milestone --progress --issues-completed --issues-remaining --timeline

# Milestone restoration and recovery
mix gitlab.milestone --restore --backup-data --issue-reassignment --deadline-adjustment
```

### Issue and Epic Management
```bash
# Issue lifecycle management
mix gitlab.issues --create --assign --label --milestone --priority

# Epic coordination and tracking
mix gitlab.epics --create --child-issues --progress-tracking --delivery-timeline

# Issue automation and workflows
mix gitlab.automation --issue-creation --labeling --assignment --notifications
```

### Merge Request Operations
```bash
# MR creation and management
mix gitlab.mr --create --source-branch --target-branch --reviewers --approval-rules

# MR review and approval workflows
mix gitlab.mr --review --approve --merge --pipeline-success-required

# MR automation and quality gates
mix gitlab.mr --automation --quality-checks --security-scans --compliance-validation
```

## GitLab Security and Compliance

### Security Scanning
```bash
# Automated security scanning in CI/CD
mix gitlab.security --sast --dependency-scan --container-scan --secret-detection

# Vulnerability management
mix gitlab.vulnerabilities --assess --prioritize --remediate --track

# License compliance scanning
mix gitlab.license --scan --compliance-check --policy-enforcement --reporting
```

### Access Control and Permissions
```bash
# Repository access management
mix gitlab.access --members --permissions --roles --audit-trail

# Branch protection and policies
mix gitlab.branch --protection --push-rules --merge-policies --review-requirements

# Project security settings
mix gitlab.project --security-settings --visibility --access-tokens --audit-events
```

## GitLab Integration Operations

### External System Integration
```bash
# Integration with platform systems
mix gitlab.integrate --prismatic-platform --webhook-setup --api-integration

# Third-party tool integration
mix gitlab.integrate --external-tools --monitoring --notification-systems --chat-ops

# Deployment integration
mix gitlab.integrate --fly-io --hopax-io --kubernetes --docker-registry
```

### Webhook and API Operations
```bash
# Webhook management
mix gitlab.webhooks --create --trigger-events --payload-validation --retry-logic

# GitLab API operations
mix gitlab.api --projects --issues --pipelines --users --statistics

# API rate limiting and optimization
mix gitlab.api --rate-limiting --caching --batch-operations --performance
```

## GitLab Monitoring and Analytics

### Pipeline Analytics
```bash
# CI/CD pipeline performance analytics
mix gitlab.analytics --pipeline-duration --success-rates --failure-analysis --trends

# Resource utilization monitoring
mix gitlab.resources --runner-usage --compute-costs --optimization-recommendations

# Deployment frequency and lead time metrics
mix gitlab.metrics --deployment-frequency --lead-time --recovery-time --change-failure-rate
```

### Project Health Monitoring
```bash
# Project activity monitoring
mix gitlab.health --commit-frequency --issue-resolution --merge-rate --collaboration

# Code quality trends
mix gitlab.quality --code-coverage --technical-debt --security-score --compliance-status

# Team productivity analytics
mix gitlab.productivity --team-velocity --code-review-time --collaboration-patterns
```

## GitLab Runner Management

### Runner Configuration
```bash
# GitLab Runner setup and management
mix gitlab.runner --register --configure --tags --executor docker

# Runner scaling and optimization
mix gitlab.runner --scale --auto-scaling --capacity-planning --cost-optimization

# Runner monitoring and maintenance
mix gitlab.runner --monitor --health-check --log-analysis --performance-tuning
```

### Custom Runner Operations
```bash
# Custom runner deployment
mix gitlab.runner --custom --elixir-environment --platform-specific --optimization

# Runner security and isolation
mix gitlab.runner --security --isolation --access-control --audit-logging

# Runner troubleshooting and debugging
mix gitlab.runner --debug --logs --performance-analysis --configuration-validation
```

## GitLab Backup and Recovery

### Repository Backup
```bash
# Repository backup operations
mix gitlab.backup --repository --issues --merge-requests --wiki --metadata

# Automated backup scheduling
mix gitlab.backup --schedule --retention-policy --verification --monitoring

# Backup validation and testing
mix gitlab.backup --validate --integrity-check --restore-testing --disaster-recovery
```

### Data Recovery Operations
```bash
# Issue and milestone recovery
mix gitlab.recover --issues --milestones --labels --assignments --timeline-restoration

# Pipeline and job recovery
mix gitlab.recover --pipelines --jobs --artifacts --logs --configuration

# Project restoration procedures
mix gitlab.recover --project --complete-restoration --data-integrity --user-access
```

## GitLab Performance Optimization

### Repository Optimization
```bash
# Repository size and performance optimization
mix gitlab.optimize --repository-size --git-gc --large-file-management --clone-speed

# Branch and tag management
mix gitlab.optimize --branches --tags --cleanup --maintenance --performance

# Search and indexing optimization
mix gitlab.optimize --search-performance --indexing --query-optimization --caching
```

### CI/CD Performance Optimization
```bash
# Pipeline performance optimization
mix gitlab.optimize --pipeline-speed --parallel-jobs --caching --artifact-management

# Build optimization strategies
mix gitlab.optimize --build-time --dependency-caching --incremental-builds --resource-allocation

# Deployment optimization
mix gitlab.optimize --deployment-speed --rollout-strategies --health-checks --monitoring
```

## GitLab Automation Workflows

### Automated Workflows
```bash
# Issue automation workflows
mix gitlab.automate --issue-triage --labeling --assignment --prioritization --escalation

# MR automation workflows
mix gitlab.automate --mr-creation --review-assignment --approval-routing --merge-automation

# Release automation workflows
mix gitlab.automate --release-creation --changelog-generation --tag-management --deployment
```

### Custom Automation Scripts
```bash
# Custom GitLab automation development
mix gitlab.automation --custom-scripts --webhook-handlers --api-integrations --scheduling

# Automation monitoring and maintenance
mix gitlab.automation --monitor --error-handling --performance --optimization --updates
```

## Platform-Specific GitLab Operations

### Elixir/Phoenix CI/CD
```bash
# Elixir-specific CI/CD configuration
mix gitlab.elixir --compilation --dependency-management --testing --documentation

# Phoenix application deployment
mix gitlab.phoenix --liveview --assets --database-migrations --zero-downtime-deployment

# OTP release management
mix gitlab.otp --releases --distribution --clustering --hot-code-upgrades
```

### Quality Integration
```bash
# Quality gate integration with GitLab
mix gitlab.quality --credo --dialyzer --test-coverage --security-scans --compliance

# Automated quality enforcement
mix gitlab.quality --enforce --block-merge --quality-thresholds --improvement-tracking

# Quality reporting and dashboards
mix gitlab.quality --reporting --trends --team-metrics --improvement-recommendations
```

## GitLab Metrics and KPIs

| Metric | Target | Monitoring | Alert Threshold |
|--------|---------|------------|----------------|
| **Pipeline Success Rate** | >95% | Real-time | <90% |
| **Pipeline Duration** | <15 minutes | Per pipeline | >30 minutes |
| **Deployment Frequency** | Daily | Weekly | <Weekly |
| **Lead Time** | <2 hours | Per MR | >8 hours |

## Rules and Constraints

- **Quality gates mandatory**: All pipelines must pass quality validation before deployment
- **Security scanning required**: All code must pass security scans before merge
- **Review requirements**: All merge requests require code review and approval
- **Documentation updates**: All feature changes must include documentation updates
- **Backup verification**: All backup operations must be verified for integrity

## Anti-Patterns to Avoid

- Skipping pipeline stages for "simple" changes
- Direct pushes to main branch bypassing MR process
- Manual deployments without GitLab automation
- Ignoring security scan results for expedited releases
- Missing backup verification and disaster recovery testing

## Related Skills

- `deployment-operations.md` - GitLab deployment integration
- `advanced-quality-enforcement.md` - Quality gates in GitLab pipelines
- `emergency-operations.md` - Emergency GitLab operations and recovery
- `session-context-management.md` - GitLab milestone and session documentation