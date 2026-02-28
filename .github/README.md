# GitHub Tooling & CI/CD - Prismatic Platform

**Version**: 2.0.0  
**Last Updated**: November 2025  
**Maintainer**: Prismatic Platform Team

---

## 📋 Overview

This directory contains a comprehensive GitHub Actions-based CI/CD pipeline designed specifically for the Prismatic Platform. The tooling provides enterprise-grade automation, security scanning, quality enforcement, and deployment capabilities.

## 🏗️ Architecture

### Pipeline Philosophy

- **Zero-Tolerance Quality**: All code must pass strict quality gates
- **Security-First**: Comprehensive security scanning at every stage  
- **AIAD Integration**: Full integration with AI-Assisted Development ecosystem
- **MCP Testing**: Complete MCP server validation and testing
- **Performance Focus**: Automated performance regression detection
- **Production Ready**: Enterprise-grade deployment with monitoring

### Workflow Structure

```mermaid
graph TB
    A[Code Push/PR] --> B[Main CI Pipeline]
    B --> C[Quality Gates]
    B --> D[Security Audit] 
    B --> E[AIAD Validation]
    B --> F[MCP Testing]
    C --> G[Integration Tests]
    D --> G
    E --> G
    F --> G
    G --> H[Performance Tests]
    H --> I[Deployment Pipeline]
    I --> J[Post-Deploy Monitoring]
```

## 🚀 Workflows

### Core Workflows

#### 1. Main CI Pipeline (`main-ci.yml`)
- **Purpose**: Primary CI pipeline with comprehensive testing
- **Triggers**: Push/PR to main/develop branches
- **Features**:
  - Setup & dependency caching
  - Zero-warning compilation (dev/test/prod)
  - Quality debt elimination (TODO + Credo)
  - Static analysis (memory safety, timing patterns)
  - Multi-app test matrix
  - Integration & E2E tests
  - Coverage analysis with aggregation
  - AIAD ecosystem validation

#### 2. Enhanced Security Audit (`security-audit.yml`)
- **Purpose**: Comprehensive security vulnerability scanning
- **Triggers**: Push/PR, scheduled weekly, manual dispatch
- **Features**:
  - Dependency vulnerability scanning (Hex, NPM, Docker)
  - Code security analysis with Sobelow
  - Container security with Trivy & Docker Scout
  - Infrastructure as Code security with Checkov
  - Secret detection with TruffleHog
  - Custom security pattern analysis
  - Penetration testing with OWASP ZAP
  - SARIF report generation for GitHub Security

#### 3. Enhanced Deployment (`deployment.yml`)
- **Purpose**: Production-grade deployment with zero downtime
- **Triggers**: Main/production branch, tags, manual dispatch
- **Features**:
  - Pre-deployment validation & health checks
  - Staging deployment with extended validation
  - Production deployment with rolling strategy
  - 10-minute health monitoring post-deployment
  - Automatic rollback on failure detection
  - Performance validation & smoke tests
  - Deployment tagging & reporting

#### 4. Release Automation (`release-automation.yml`)
- **Purpose**: Automated semantic releases with changelog generation
- **Triggers**: Main branch push, manual dispatch
- **Features**:
  - Conventional commit analysis
  - Automatic version calculation
  - Comprehensive test suite execution
  - Changelog generation with categorization
  - GitHub release creation with assets
  - Release documentation generation
  - Stakeholder notifications

### Specialized Workflows

#### 5. AIAD Ecosystem Validation (`aiad-validation.yml`)
- **Purpose**: Validate AI-Assisted Development ecosystem
- **Triggers**: AIAD file changes, scheduled weekly
- **Features**:
  - AIAD manifest validation
  - Agent & command specification testing
  - Bridge integration testing
  - Performance benchmarking
  - Multi-adapter compatibility testing
  - Documentation validation
  - Regression testing

#### 6. MCP Server Testing (`mcp-testing.yml`)
- **Purpose**: Comprehensive MCP server validation
- **Triggers**: MCP changes, scheduled daily
- **Features**:
  - Configuration validation
  - Health checks for all 14+ servers
  - Blackboard performance testing (>10,000 ops/sec)
  - Tool validation (27 production tools)
  - Integration testing
  - Security validation
  - Multi-instance coordination testing

### Legacy Workflows (Maintained)

#### 7. Original CI Pipeline (`ci.yml`)
- **Purpose**: GitLab CI-inspired comprehensive pipeline
- **Triggers**: Push to `main`, `develop`, `claude/**` branches, PRs
- **Features**:
  - Quality gates (compilation, credo, formatting)
  - Memory safety checks (no `String.to_atom/1`)
  - Timing pattern validation (no `Process.sleep/1`)
  - TODO triage enforcement
  - Services: PostgreSQL (TimescaleDB), Meilisearch
  - Documentation generation
  - Build artifacts and Docker images

#### 8. Additional Workflows
- `quality-gates.yml` - Zero warning enforcement
- `deploy-flyio.yml` - Fly.io deployment
- `feature-day.yml` - Feature development workflow
- `fly-deploy.yml` - Alternative deployment
- `rust.yml` - Rust component testing
- `scheduled.yml` - Scheduled maintenance tasks

## 🎯 Quality Gates

### Mandatory Requirements (P0 - Absolute)

All workflows enforce these **non-negotiable** requirements:

#### 1. Zero Warnings Policy
```bash
# ALL environments must compile without warnings
MIX_ENV=dev mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors --force  
MIX_ENV=prod mix compile --warnings-as-errors --force
```

#### 2. Credo Strict Mode
```bash
# Zero violations in strict mode
mix credo --strict
```

#### 3. Quality Debt Elimination
- **Unified Quality Debt Points (QDP)** system
- TODOs: 2 QDP each (1 QDP if ticketed)
- Credo violations: 2 QDP (warnings), 1.5 QDP (refactoring), 1 QDP (readability)
- **Current limit**: 100 QDP total
- **Target**: 0 QDP (complete elimination)

#### 4. Static Analysis Gates
- **Memory Safety**: No `String.to_atom/1` in production code
- **Timing Patterns**: No `Process.sleep/1` in `lib/` directories
- **Guard Functions**: No function calls in guard clauses
- **TODO Format**: All TODOs must have ticket references

#### 5. Test Requirements
- **100% Test Coverage**: All new code must have comprehensive tests
- **All Tests Passing**: Zero test failures or pending tests
- **Integration Tests**: Critical paths must have integration coverage

### Quality Enforcement Levels

| Level | Description | Action |
|-------|-------------|---------|
| **P0** | Zero warnings/violations | Hard fail |
| **P1** | Critical security issues | Hard fail |
| **P2** | Quality debt over limits | Hard fail |
| **P3** | Performance regressions | Warning + review |

## 🔒 Security Features

### Multi-Layer Security Scanning

#### 1. Dependency Security
- **Hex Audit**: Elixir package vulnerabilities
- **NPM Audit**: JavaScript dependency scanning  
- **OWASP Dependency Check**: Comprehensive vulnerability database
- **Retire.js**: JavaScript library vulnerability detection

#### 2. Code Security Analysis
- **Sobelow**: Phoenix/Elixir security scanner
- **Custom Patterns**: Platform-specific security rules
- **TruffleHog**: Secret detection in code and history
- **CodeQL**: Advanced semantic code analysis

#### 3. Infrastructure Security
- **Container Scanning**: Trivy + Docker Scout
- **IaC Security**: Checkov for infrastructure code
- **Configuration Security**: Secure defaults validation

#### 4. Runtime Security
- **Penetration Testing**: OWASP ZAP integration
- **Security Headers**: HTTP security header validation
- **Authentication Testing**: Auth/authz flow validation

### Security Reporting

- **SARIF Integration**: GitHub Security tab integration
- **Automated Advisories**: Critical issue auto-reporting
- **Security Dashboard**: Centralized security metrics
- **Compliance Reporting**: SOC2/ISO27001 alignment

## 📊 Performance & Monitoring

### Performance Requirements

#### Prismatic Platform Targets
- **Compilation**: <2 minutes (all environments)
- **Test Suite**: <10 minutes (full suite)
- **Deployment**: <5 minutes (zero downtime)
- **Quality Analysis**: <3 minutes

#### MCP Performance Targets
- **Blackboard Operations**: >10,000 ops/sec
- **Tool Execution**: <100ms average latency
- **Health Checks**: <5 second response time
- **Memory Usage**: <512MB per server

### Monitoring & Alerting

- **Real-time Monitoring**: 30-second health checks
- **Performance Regression**: Automated detection
- **Error Rate Monitoring**: <1% error threshold
- **Resource Usage**: Memory/CPU monitoring
- **Deployment Health**: Post-deploy validation

## 🛠️ Templates & Configuration

### Issue Templates

Located in `.github/ISSUE_TEMPLATE/`:

#### 1. Bug Report (`bug_report.yml`)
- Structured bug reporting with severity classification
- Environment details collection
- Quality checklist enforcement
- SLA commitment (P0: 2 hours, P1: 1 day)

#### 2. Feature Request (`feature_request.yml`)  
- Comprehensive feature specification
- Business impact assessment
- Technical feasibility analysis
- Acceptance criteria definition

#### 3. Security Report (`security_report.yml`)
- Confidential security vulnerability reporting
- CVSS severity assessment
- Responsible disclosure agreement
- Researcher recognition program

### Pull Request Template

Located in `.github/pull_request_template.md`:

- **Quality Gates Checklist**: All mandatory checks
- **Security Review**: Vulnerability assessment
- **Performance Impact**: Regression analysis
- **Testing Requirements**: Coverage validation
- **Documentation Updates**: Change documentation

### Configuration Files

#### Dependabot (`dependabot.yml`)
- **Automated dependency updates** for Elixir, JavaScript, Docker, GitHub Actions
- **Security-focused** with priority on vulnerability fixes
- **Grouped updates** for related dependencies
- **Custom schedules** to minimize disruption

#### CodeQL (`codeql/codeql-config.yml`)
- **Custom Elixir queries** for platform-specific patterns
- **Enhanced security analysis** with memory safety checks
- **Performance optimization** for large codebase
- **SARIF integration** with GitHub Security

#### CODEOWNERS
- **Code ownership** for critical paths
- **Mandatory reviews** for security-sensitive changes
- **Team assignments** for specialized components

## 📚 Documentation

### Workflow Documentation

Each workflow includes:
- **Purpose & scope** documentation
- **Trigger conditions** specification  
- **Environment requirements**
- **Success/failure criteria**
- **Troubleshooting guides**

### Security Documentation

- **[Security Policy](../SECURITY.md)**: Comprehensive security guidelines
- **Responsible Disclosure**: Vulnerability reporting process
- **Security Architecture**: Multi-layer defense strategy
- **Incident Response**: Security incident procedures

### Development Guides

- **Contributing Guidelines**: Development workflow
- **Code Review Standards**: Review requirements
- **Release Process**: Version management
- **Troubleshooting**: Common issues and solutions

## 🚀 Usage Guide

### For Developers

#### Starting Development
```bash
# Fork and clone repository
git clone https://github.com/your-username/prismatic-platform.git
cd prismatic-platform

# Setup development environment
./scripts/dev-setup.sh

# Run quality checks locally (matches CI)
mix format --check-formatted
mix compile --warnings-as-errors --force
mix credo --strict
mix test --cover
```

#### Pre-Commit Checklist
- [ ] All quality gates pass locally
- [ ] Tests added for new functionality
- [ ] Documentation updated
- [ ] Security implications reviewed
- [ ] Performance impact assessed

#### Pull Request Process
1. Create feature branch from `develop`
2. Implement changes with tests
3. Run local quality gates
4. Submit PR with completed template
5. Address review feedback
6. Merge after all checks pass

### For Maintainers

#### Release Process
```bash
# Automatic release (main branch)
git checkout main
git merge develop
git push origin main
# Release workflow automatically triggers

# Manual release
gh workflow run release-automation.yml \
  --field release_type=minor \
  --field prerelease=false
```

#### Deployment Process
```bash
# Staging deployment
gh workflow run deployment.yml \
  --field environment=staging

# Production deployment  
gh workflow run deployment.yml \
  --field environment=production

# Emergency rollback
gh workflow run deployment.yml \
  --field rollback_version=v1.2.3
```

#### Security Incident Response
1. **Immediate**: Disable affected systems if critical
2. **Report**: Use security issue template
3. **Assess**: Run security audit workflow
4. **Fix**: Implement patches with security review
5. **Deploy**: Emergency deployment with monitoring
6. **Communicate**: Update stakeholders

### For Security Team

#### Security Workflows
```bash
# Full security audit
gh workflow run security-audit.yml

# Specific component scan
gh workflow run security-audit.yml \
  --field component=container

# Vulnerability assessment
gh workflow run security-audit.yml \
  --field severity=critical
```

#### Security Monitoring
- Monitor GitHub Security tab for SARIF reports
- Review security workflow failures daily
- Validate security policy compliance weekly
- Coordinate vulnerability disclosures

## 🔧 Configuration

### Environment Variables

#### Required Secrets
```bash
# Deployment
FLY_API_TOKEN                 # Fly.io deployment token
GITHUB_TOKEN                  # GitHub API access

# Security scanning  
SOBELOW_CONFIG               # Sobelow configuration
SECURITY_WEBHOOK             # Security alert webhook

# Notifications
SLACK_WEBHOOK                # Slack notifications
DISCORD_WEBHOOK              # Discord notifications
```

#### Optional Configuration
```bash
# Performance
BENCHMARK_BASELINE           # Performance baseline data
COVERAGE_THRESHOLD           # Test coverage minimum

# Feature flags
ENABLE_EXPERIMENTAL_FEATURES # Experimental workflow features
DEBUG_MODE                   # Additional debugging output
```

### Services Configuration

#### GitHub Actions Services
- **PostgreSQL**: `timescale/timescaledb:latest-pg16`
- **Meilisearch**: `getmeili/meilisearch:v1.5`
- **Redis**: `redis:7-alpine`

### Customization

#### Workflow Customization
Each workflow supports customization through:
- **Environment variables**: Runtime configuration
- **Workflow inputs**: Manual trigger parameters
- **Matrix strategies**: Multi-version testing
- **Conditional execution**: Skip certain jobs

#### Quality Gate Customization
```yaml
# .github/workflows/main-ci.yml
env:
  QUALITY_DEBT_LIMIT: 100     # Maximum QDP allowed
  COVERAGE_THRESHOLD: 90      # Minimum test coverage
  PERFORMANCE_THRESHOLD: 5000 # Maximum response time (ms)
```

## 📈 Metrics & Analytics

### Workflow Metrics

#### CI/CD Performance
- **Build Success Rate**: >95% target
- **Average Build Time**: <15 minutes
- **Queue Time**: <2 minutes
- **Failure Recovery**: <30 minutes

#### Quality Metrics  
- **Quality Debt Trend**: Decreasing over time
- **Test Coverage**: >90% maintained
- **Security Issues**: <24 hour resolution
- **Performance Regression**: 0 tolerance

#### Deployment Metrics
- **Deployment Frequency**: Multiple per day
- **Lead Time**: <4 hours (feature to production)
- **Recovery Time**: <15 minutes
- **Change Failure Rate**: <5%

### Monitoring Dashboards

#### GitHub Insights
- Workflow success rates
- Performance trends
- Security vulnerability trends
- Dependency update frequency

#### External Monitoring
- Application performance monitoring
- Error rate tracking
- Security incident tracking
- User experience metrics

## 🚨 Troubleshooting

### Common Issues

#### Quality Gate Failures
```bash
# Fix formatting
mix format

# Fix Credo issues
mix credo --strict --suggest

# Fix warnings
mix compile --warnings-as-errors --force

# Check quality debt
find . -name "*.ex" | xargs grep "# TODO" | wc -l
```

#### Security Failures  
```bash
# Update dependencies
mix deps.update --all

# Run security audit
mix deps.audit
mix hex.audit

# Check for secrets
git log --grep="password\|secret\|token"
```

#### Performance Issues
```bash
# Profile test suite
mix test --cover --slowest 10

# Check memory usage
mix test --trace

# Benchmark specific modules
mix run benchmarks/my_benchmark.exs
```

#### Deployment Failures
```bash
# Check application logs
flyctl logs --app prismatic-production

# Verify health endpoints  
curl -f https://prismatic-prod.fly.dev/api/health

# Manual rollback
flyctl releases rollback --app prismatic-production
```

### Getting Help

#### Internal Support
- **Slack**: #prismatic-ci-cd
- **Email**: devops@prismatic-platform.dev  
- **Documentation**: [Internal Wiki](https://wiki.prismatic-platform.dev)

#### Emergency Contacts
- **On-Call Engineer**: +1-555-DEVOPS
- **Security Team**: security@prismatic-platform.dev
- **Platform Lead**: platform-lead@prismatic-platform.dev

## 📅 Maintenance

### Regular Maintenance Tasks

#### Weekly
- [ ] Review workflow performance metrics
- [ ] Update dependency versions
- [ ] Check security scan results
- [ ] Validate backup procedures

#### Monthly  
- [ ] Update GitHub Actions versions
- [ ] Review and update quality thresholds
- [ ] Security policy review
- [ ] Performance baseline updates

#### Quarterly
- [ ] Complete workflow architecture review
- [ ] Update CI/CD strategy
- [ ] Tool evaluation and upgrades
- [ ] Documentation updates

### Continuous Improvement

- **Feedback Collection**: Developer experience surveys
- **Performance Optimization**: Regular workflow tuning
- **Security Enhancement**: Threat model updates
- **Tool Evaluation**: New CI/CD tool assessment

---

## 📞 Support & Contact

**Maintainer**: Prismatic Platform DevOps Team  
**Email**: devops@prismatic-platform.dev  
**Slack**: #prismatic-ci-cd  
**Documentation**: https://docs.prismatic-platform.dev/ci-cd  

---

**Built with precision. Designed for excellence. Ready for the future.** 🚀

*Last Updated: November 2025 - This documentation is maintained alongside workflow updates.*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
