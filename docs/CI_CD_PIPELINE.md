# CI/CD Pipeline Documentation

This document provides comprehensive documentation for the Prismatic Phoenix CI/CD pipeline, including setup instructions, configuration details, and operational procedures.

## 📋 Table of Contents

- [Overview](#overview)
- [Pipeline Architecture](#pipeline-architecture)
- [Git Hooks](#git-hooks)
- [GitLab CI/CD](#gitlab-cicd)
- [Docker Configuration](#docker-configuration)
- [Environment Management](#environment-management)
- [Security Scanning](#security-scanning)
- [Deployment Strategies](#deployment-strategies)
- [Monitoring and Observability](#monitoring-and-observability)
- [Troubleshooting](#troubleshooting)

## Overview

The Prismatic Phoenix project implements a comprehensive CI/CD pipeline designed for:

- **Code Quality**: Automated formatting, linting, and security scanning
- **Testing**: Parallel test execution with coverage reporting
- **Security**: Multi-layer security scanning and vulnerability assessment
- **Performance**: Benchmarking and load testing integration
- **Deployment**: Blue-green deployment with automated rollback
- **Monitoring**: Comprehensive observability and alerting

## Pipeline Architecture

### Stages Overview

```mermaid
graph LR
    A[Validate] --> B[Lint]
    B --> C[Build]
    C --> D[Test]
    D --> E[Security]
    E --> F[Analysis]
    F --> G[Performance]
    G --> H[Package]
    H --> I[Docker]
    I --> J[Deploy Staging]
    J --> K[Deploy Production]
    K --> L[Release]
    L --> M[Notify]
```

### Stage Details

| Stage | Purpose | Key Jobs |
|-------|---------|----------|
| **Validate** | Pre-flight checks | ADR validation, environment checks |
| **Lint** | Code quality | Format check, Credo, unused dependencies |
| **Build** | Compilation | Application build, asset compilation |
| **Test** | Quality assurance | Unit tests, integration tests, property tests |
| **Security** | Security scanning | Sobelow, dependency audit, secrets scan |
| **Analysis** | Static analysis | Dialyzer, complexity analysis |
| **Performance** | Performance testing | Benchmarks, load testing |
| **Package** | Artifact creation | Release builds, documentation |
| **Docker** | Containerization | Multi-stage builds, security scanning |
| **Deploy** | Environment deployment | Staging, production with blue-green |
| **Release** | Version management | Semantic versioning, changelog |
| **Notify** | Communication | Success/failure notifications |

## Git Hooks

### Pre-commit Hook

**Location**: [`.githooks/pre-commit`](.githooks/pre-commit)

Comprehensive pre-commit validation including:

- Merge conflict detection
- Debug statement scanning
- TODO/FIXME validation
- Compilation with warnings as errors
- Code formatting validation
- Dependency checks
- Security scanning (Credo, Sobelow)
- ADR validation
- Full test suite execution
- Asset compilation verification

### Post-merge Hook

**Location**: [`.githooks/post-merge`](.githooks/post-merge)

Automated post-merge tasks:

- Dependency updates (if `mix.exs`/`mix.lock` changed)
- Database migrations (if new migrations detected)
- Asset rebuilding (if frontend files changed)
- Build cache cleanup
- Documentation updates
- Dialyzer PLT updates

### Installation

```bash
# Install Git hooks
./.githooks/install.sh

# Verify installation
ls -la .git/hooks/
```

## GitLab CI/CD

### Configuration

**Main file**: [`.gitlab-ci.yml`](.gitlab-ci.yml)

Key features:

- **Multi-stage builds** with optimized caching
- **Parallel test execution** with 4 partitions
- **Comprehensive security scanning** (Sobelow, Trivy, dependency audit)
- **Blue-green deployment** with automated rollback
- **Performance testing** with load testing integration
- **Semantic versioning** with automated changelog generation

### Environment Variables

#### Required Variables

| Variable | Description | Example |
|----------|-------------|---------|
| `SECRET_KEY_BASE` | Phoenix secret key | `mix phx.gen.secret` |
| `DATABASE_URL` | Database connection | `ecto://user:pass@host/db` |
| `PHX_HOST` | Application host | `example.com` |

#### Optional Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `SLACK_WEBHOOK_URL` | Slack notifications | - |
| `EMAIL_NOTIFICATION_URL` | Email notifications | - |
| `STAGING_URL` | Staging environment URL | - |
| `PRODUCTION_URL` | Production environment URL | - |

### Pipeline Triggers

- **Merge Requests**: Full pipeline execution
- **Main Branch**: Full pipeline + deployment to staging
- **Tags**: Full pipeline + production deployment
- **Scheduled**: Nightly comprehensive testing

## Docker Configuration

### Multi-stage Dockerfile

**Location**: [`Dockerfile`](Dockerfile)

Stages:

1. **deps**: Dependency installation with native build tools
2. **assets**: Frontend asset compilation
3. **builder**: Application compilation and release building
4. **runtime**: Minimal production runtime image
5. **development**: Full development environment
6. **ci**: CI/testing environment

### Build Arguments

```bash
docker build \
  --build-arg ELIXIR_VERSION=1.18.4 \
  --build-arg OTP_VERSION=28.0.2 \
  --build-arg ALPINE_VERSION=3.20 \
  --target runtime \
  -t sig:latest .
```

### Docker Compose

**Location**: [`docker-compose.yml`](docker-compose.yml)

Services:

- **Application**: Phoenix app with hot reloading
- **Database**: PostgreSQL with separate test instance
- **Monitoring**: Prometheus, Grafana, InfluxDB
- **Development Tools**: Redis, MailHog
- **Testing**: Dedicated test runner
- **Load Testing**: K6 with InfluxDB backend

## Environment Management

### Configuration Files

- **Main config**: [`config/environments.exs`](config/environments.exs)
- **Runtime config**: [`config/runtime.exs`](config/runtime.exs)
- **CI/CD Variables**: [`docs/ci/GITLAB_CI_VARIABLES.md`](./ci/GITLAB_CI_VARIABLES.md) — Comprehensive reference for GitLab project/group variables (secrets, deploy keys, resource constraints)

### Environment-specific Features

#### Development
- Hot reloading enabled
- Debug information included
- Relaxed security settings
- Development tools available

#### Staging
- Production-like configuration
- Enhanced logging
- Security headers enabled
- Performance monitoring

#### Production
- Maximum security settings
- Optimized performance
- Comprehensive monitoring
- Automated backups

## Security Scanning

### Tools Integrated

#### Sobelow
- **Purpose**: Phoenix-specific security scanner
- **Configuration**: [`.sobelow-conf`](.sobelow-conf)
- **Checks**: XSS, SQL injection, CSRF, etc.

#### Credo
- **Purpose**: Static code analysis
- **Configuration**: [`.credo.exs`](.credo.exs)
- **Checks**: Code quality, complexity, consistency

#### Mix Audit
- **Purpose**: Dependency vulnerability scanning
- **Checks**: Known CVEs in dependencies

#### Trivy
- **Purpose**: Container security scanning
- **Checks**: OS vulnerabilities, misconfigurations

### Security Policies

- **Zero tolerance** for high-severity vulnerabilities
- **Automated blocking** of insecure dependencies
- **Regular security updates** via scheduled pipelines
- **Comprehensive audit trails** for compliance

## Deployment Strategies

### Blue-Green Deployment

The pipeline implements blue-green deployment for zero-downtime updates:

1. **Deploy to Green**: New version deployed to inactive environment
2. **Health Check**: Comprehensive health validation
3. **Traffic Switch**: Load balancer redirected to green environment
4. **Verification**: Final health checks and monitoring
5. **Cleanup**: Blue environment kept for quick rollback

### Rollback Procedures

#### Automated Rollback
- Triggered by failed health checks
- Automatic traffic redirection
- Comprehensive logging

#### Manual Rollback
```bash
# Via GitLab CI
# Trigger manual rollback job in pipeline

# Via Mix task
mix deploy.rollback --version v1.2.3
```

## Monitoring and Observability

### Metrics Collection

#### Application Metrics
- Request/response times
- Error rates
- Database query performance
- LiveView connection metrics

#### System Metrics
- CPU and memory usage
- Disk I/O and network traffic
- Process counts
- Garbage collection statistics

#### Business Metrics
- User activity
- Feature usage
- Performance KPIs
- Custom domain metrics

### Alerting Rules

#### Critical Alerts
- Application down
- Database connectivity lost
- High error rates (>5%)
- Memory usage >90%

#### Warning Alerts
- Slow response times (>500ms)
- High CPU usage (>80%)
- Disk space low (<20%)
- Failed background jobs

### Dashboards

#### Application Dashboard
- Request metrics
- Error tracking
- Performance trends
- User activity

#### Infrastructure Dashboard
- System resources
- Database performance
- Network metrics
- Container health

## Mix Tasks

### Environment Management

```bash
# Complete environment setup
mix env.setup

# Validate environment
mix env.check

# Reset environment
mix env.reset --confirm

# Show environment info
mix env.info
```

### Health Checks

```bash
# Comprehensive health check
mix health.check

# Database connectivity
mix health.db

# External services
mix health.services

# System resources
mix health.system
```

### Deployment Management

```bash
# Prepare for deployment
mix deploy.prepare

# Check deployment readiness
mix deploy.check

# Rollback deployment
mix deploy.rollback --version v1.2.3

# Deployment status
mix deploy.status
```

### ADR Management

```bash
# Validate ADR references
mix adr.validate

# List all ADRs
mix adr.list

# Show ADR references
mix adr.references
```

## Troubleshooting

### Common Issues

#### Pipeline Failures

**Compilation Errors**
```bash
# Check for warnings treated as errors
mix compile --warnings-as-errors

# Fix formatting issues
mix format
```

**Test Failures**
```bash
# Run specific test file
mix test test/specific_test.exs

# Run failed tests only
mix test --failed

# Run with coverage
mix test --cover
```

**Security Scan Failures**
```bash
# Run Sobelow locally
mix sobelow --exit

# Check dependency vulnerabilities
mix deps.audit

# Update vulnerable dependencies
mix deps.update
```

#### Deployment Issues

**Health Check Failures**
```bash
# Check application health
mix health.check

# Verify database connectivity
mix health.db

# Check system resources
mix health.system
```

**Rollback Procedures**
```bash
# Emergency rollback
mix deploy.rollback --version $(git describe --tags --abbrev=0 HEAD^)

# Check rollback status
mix deploy.status
```

### Performance Optimization

#### Build Performance
- Use Docker layer caching
- Optimize dependency compilation
- Parallel test execution
- Asset compilation caching

#### Runtime Performance
- Database connection pooling
- Response caching strategies
- Asset optimization
- Memory management

### Monitoring and Debugging

#### Log Analysis
```bash
# View application logs
docker-compose logs app

# Follow logs in real-time
docker-compose logs -f app

# Filter logs by level
docker-compose logs app | grep ERROR
```

#### Metrics Investigation
- Use Grafana dashboards for visual analysis
- Query Prometheus directly for detailed metrics
- Analyze performance trends over time
- Set up custom alerts for specific conditions

## Best Practices

### Development Workflow

1. **Always run pre-commit checks** before pushing
2. **Use feature branches** for all changes
3. **Write comprehensive tests** for new features
4. **Update documentation** with code changes
5. **Follow semantic commit messages** for automated versioning

### Security Practices

1. **Never commit secrets** to version control
2. **Use environment variables** for configuration
3. **Regularly update dependencies** for security patches
4. **Run security scans** before deployment
5. **Monitor security alerts** continuously

### Deployment Practices

1. **Test thoroughly** in staging environment
2. **Use blue-green deployment** for zero downtime
3. **Monitor health checks** during deployment
4. **Have rollback plan ready** for every deployment
5. **Validate deployment** with automated tests

## Related Documentation

- [Project Instructions](../PROJECT_INSTRUCTIONS.md) - Development workflow
- [System Instructions](../SYSTEM_INSTRUCTIONS.md) - Core system guidelines
- [Git Hooks Documentation](.githooks/README.md) - Git hooks setup and usage
- [Docker Documentation](../README.md#docker) - Container usage guide
- [ADR-0002](../docs/adrs/adr-0002-project-instructions-and-workflow.md) - Alpine-climbing methodology

---

*This CI/CD pipeline implements the quality standards and operational practices defined in the Prismatic project's Architecture Decision Records, ensuring reliable, secure, and efficient software delivery.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
