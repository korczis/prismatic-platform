# GitLab CI/CD Setup Guide

**Version**: 2.0 - Comprehensive Quality Gates Integration
**Last Updated**: 2025-11-17
**Status**: ✅ Production Ready

---

## 📋 Overview

This guide covers the complete GitLab CI/CD pipeline for the Prismatic Platform, including setup, configuration, troubleshooting, and best practices.

### Pipeline Architecture

```
┌─────────────┐
│   SETUP     │  Dependencies, caching
└──────┬──────┘
       │
┌──────▼──────┐
│  QUALITY    │  Compilation, Credo, Format, Quality Gates
└──────┬──────┘
       │
┌──────▼──────┐
│    TEST     │  Unit tests, Integration tests (PostgreSQL, Meilisearch)
└──────┬──────┘
       │
┌──────▼──────┐
│   BUILD     │  Production build, Docker image
└──────┬──────┘
       │
┌──────▼──────┐
│   DEPLOY    │  Staging (auto), Production (manual)
└─────────────┘
```

---

## 🚀 Quick Start

### Prerequisites

1. **GitLab Repository**: Project hosted on GitLab (self-hosted or GitLab.com)
2. **GitLab Runner**: At least one runner available (Docker executor required)
3. **Environment Variables** configured in GitLab CI/CD settings

### Initial Setup

```bash
# 1. Validate CI configuration
./scripts/ci/validate-gitlab-ci.sh

# 2. Test quality gates locally
./scripts/ci/test-quality-gates.sh

# 3. Commit and push
git add .gitlab-ci.yml
git commit -m "feat(ci): Add comprehensive GitLab CI/CD pipeline"
git push origin <branch-name>
```

---

## 🔧 Configuration

### Required Environment Variables

Configure these in **GitLab > Settings > CI/CD > Variables**:

| Variable | Description | Required | Example |
|----------|-------------|----------|---------|
| `POSTGRES_DB` | PostgreSQL database name | Yes (tests) | `prismatic_test` |
| `POSTGRES_USER` | PostgreSQL username | Yes (tests) | `postgres` |
| `POSTGRES_PASSWORD` | PostgreSQL password | Yes (tests) | `secure-password` |
| `SECRET_KEY_BASE` | Phoenix secret key | Yes | Generate with `mix phx.gen.secret` |
| `MCP_API_KEY` | MCP API key for testing | Yes | Fixed test value (48 bytes) |
| `CI_REGISTRY_USER` | Docker registry username | No (deploy) | `$CI_REGISTRY_USER` (auto) |
| `CI_REGISTRY_PASSWORD` | Docker registry password | No (deploy) | `$CI_REGISTRY_PASSWORD` (auto) |
| `FLY_API_TOKEN` | Fly.io API token | No (deploy) | From Fly.io dashboard |

**Note**: Some variables are automatically provided by GitLab CI (prefixed with `CI_`).

### Optional Environment Variables

| Variable | Description | Default | Purpose |
|----------|-------------|---------|---------|
| `OPENAI_API_KEY` | OpenAI API key | `test-api-key` | External service testing |
| `ANTHROPIC_API_KEY` | Anthropic API key | `test-api-key` | External service testing |

---

## 📊 Pipeline Stages

### Stage 1: Setup

**Job**: `setup:deps`

**Purpose**: Install and compile dependencies with caching

**Duration**: ~2-3 minutes (first run), ~30 seconds (cached)

```yaml
setup:deps:
  stage: setup
  script:
    - mix deps.get
    - mix deps.compile
  cache:
    key: deps-$CI_COMMIT_REF_SLUG
    paths:
      - deps/
      - _build/
```

**Artifacts**: Dependencies and build files (1 hour expiry)

---

### Stage 2: Quality

**Jobs**:
- `quality:compile:dev` - Compile in dev mode
- `quality:compile:test` - Compile in test mode
- `quality:compile:prod` - Compile in prod mode (main/develop only)
- `quality:credo` - Run Credo strict mode
- `quality:format` - Check code formatting
- `quality:memory_safety` - Check String.to_atom violations
- `quality:timing_patterns` - Check Process.sleep violations
- `quality:todo_triage` - Check TODO format
- `quality:gates:summary` - Summary of all quality checks
- `quality:gates:ci` - Comprehensive quality report (JSON)

**Critical Checks** (Blocking):
- ✅ Zero compilation warnings (all environments)
- ✅ Quality gates summary

**Advisory Checks** (Non-blocking):
- ⚠️ Credo violations
- ⚠️ Formatting issues
- ⚠️ Memory safety violations
- ⚠️ Timing pattern violations
- ⚠️ TODO format violations

**Duration**: ~3-5 minutes

**Key Features**:
- Parallel execution of independent checks
- GitLab Code Quality widget integration
- Baseline tracking for regression detection
- JSON artifacts for detailed analysis

---

### Stage 3: Test

**Jobs**:
- `test:unit` - Run unit tests (excluding integration/long tests)
- `test:integration` - Run integration tests only

**Services Required**:
- PostgreSQL (TimescaleDB latest with PostgreSQL 17)
- Meilisearch (v1.5 with master key)

**Duration**:
- Unit tests: ~5-10 minutes
- Integration tests: ~3-5 minutes

**Test Configuration**:

```yaml
test:unit:
  services:
    - name: timescale/timescaledb:latest-pg17
      alias: postgres
    - name: getmeili/meilisearch:v1.5
      alias: meilisearch
      command: ["meilisearch", "--master-key=test-master-key", "--no-analytics"]
```

**Service Wait Logic**:
```bash
# Wait for PostgreSQL
until nc -z postgres 5432; do sleep 1; done

# Wait for Meilisearch
until curl -f http://meilisearch:7700/health; do sleep 1; done
```

**Artifacts**:
- JUnit test reports (for GitLab test tracking)
- Coverage reports
- Test build artifacts (7 days retention)

---

### Stage 4: Build

**Jobs**:
- `build:production` - Build production release
- `build:docker` - Build and push Docker image (main branch only)

**Duration**: ~5-10 minutes

**Build Artifacts**: Production build files (1 week retention)

---

### Stage 5: Deploy

**Jobs**:
- `deploy:staging` - Deploy to Fly.io staging (develop branch, manual)
- `deploy:production` - Deploy to Fly.io production (main branch, manual)

**Duration**: ~3-5 minutes per deployment

**Requirements**:
- Fly.io account and API token
- `fly.staging.toml` and `fly.production.toml` configuration files

---

## 🛠️ Local Testing

### Validate CI Configuration

```bash
./scripts/ci/validate-gitlab-ci.sh
```

**Checks**:
- ✅ YAML syntax validation
- ✅ Required mix tasks exist
- ✅ Dependencies are configured
- ✅ Critical jobs are defined
- ✅ Services are properly configured

### Test Quality Gates

```bash
./scripts/ci/test-quality-gates.sh
```

**Simulates**:
- All compilation checks
- All quality gate checks
- JSON report generation
- Same environment as CI

### Manual Quality Check

```bash
# Run comprehensive quality gates
mix quality.gates_ci --output quality-report.json --format gitlab-ci

# View report
cat quality-report.json | jq .

# Check baseline
cat .quality_baseline.json | jq .
```

---

## 📈 Quality Gates Details

### Quality Score Calculation

```
Score = 100 - Deductions

Deductions:
- Memory safety violations: ×10 points each
- Timing pattern violations: ×5 points each
- Guard function violations: ×8 points each
- TODO format violations: ×2 points each
- Regression violations: ×12 points each
- Compilation warnings: ×3 points each
- Credo violations: ×2 points each
```

**Thresholds**:
- ✅ **Excellent**: ≥95/100
- ⚠️ **Acceptable**: ≥80/100
- ❌ **Failed**: <80/100

### GitLab Code Quality Integration

The `quality:gates:ci` job produces a GitLab Code Quality report:

```json
[
  {
    "type": "issue",
    "check_name": "quality/memory_safety",
    "description": "Memory Safety: 5 violations",
    "categories": ["Quality"],
    "location": {
      "path": "apps/",
      "lines": { "begin": 1 }
    },
    "severity": "critical",
    "fingerprint": "abc123..."
  }
]
```

**Features**:
- Displays in merge request diff
- Tracks quality changes over time
- Links to specific violations
- Provides actionable feedback

---

## 🐛 Troubleshooting

### Common Issues

#### 1. Pipeline Fails at Dependency Installation

**Error**: `mix deps.get` fails with network errors

**Solution**:
```bash
# Check runner has internet access
# Verify Hex.pm is reachable
# Clear cache and retry:
git push -o ci.variable="CACHE_RESET=true"
```

#### 2. Quality Gates Fail with "Mix Task Not Found"

**Error**: `mix quality.gates_ci not found`

**Solution**:
```bash
# Ensure mix task file exists
ls apps/prismatic/lib/mix/tasks/quality/gates_ci.ex

# Verify dependencies compiled
mix deps.compile

# Check for compilation errors
mix compile --warnings-as-errors
```

#### 3. Tests Fail with Database Connection Error

**Error**: `** (DBConnection.ConnectionError) connection not available`

**Solution**:
```yaml
# Ensure service wait logic is present
before_script:
  - until nc -z postgres 5432; do sleep 1; done
  - sleep 2  # Additional buffer

# Verify DATABASE_URL is correct
DATABASE_URL: "postgres://postgres:postgres@postgres:5432/prismatic_test"
```

#### 4. Meilisearch Service Not Ready

**Error**: `Connection refused - Meilisearch`

**Solution**:
```yaml
# Add health check wait
- until curl -f http://meilisearch:7700/health; do sleep 1; done

# Verify master key is set
MEILI_MASTER_KEY: "test-master-key"
```

#### 5. Quality Report Not Generated

**Error**: No `quality-gates-report.json` artifact

**Solution**:
```bash
# Ensure Jason dependency is available
grep jason apps/prismatic/mix.exs

# Test locally
mix quality.gates_ci --output /tmp/test.json

# Check for compilation errors in task
mix compile apps/prismatic
```

---

## 🔍 Monitoring & Debugging

### View Pipeline Logs

1. Go to GitLab project
2. Navigate to **CI/CD > Pipelines**
3. Click on pipeline #
4. Select failing job
5. View logs in real-time

### Download Artifacts

```bash
# Using GitLab API
curl --header "PRIVATE-TOKEN: <token>" \
  "https://gitlab.com/api/v4/projects/<project-id>/jobs/<job-id>/artifacts" \
  --output artifacts.zip

# Extract quality report
unzip artifacts.zip
cat quality-gates-report.json | jq .
```

### Check Quality Baseline

```bash
# View current baseline
cat .quality_baseline.json

# Compare with previous baseline
git show HEAD~1:.quality_baseline.json
```

---

## 📚 Best Practices

### 1. Branch Protection

Configure in **GitLab > Settings > Repository > Protected Branches**:

- ✅ Require passing pipeline for merge
- ✅ Require code owner approval
- ✅ Disable force push
- ✅ Require linear history (optional)

### 2. Merge Request Workflow

```bash
# Create feature branch
git checkout -b feature/my-feature

# Make changes and test locally
./scripts/ci/validate-gitlab-ci.sh
./scripts/ci/test-quality-gates.sh

# Commit and push
git commit -am "feat: Add new feature"
git push origin feature/my-feature

# Create merge request
# Wait for pipeline to pass
# Request review
# Merge when approved
```

### 3. Quality Gate Philosophy

- **Compilation**: BLOCKING (zero warnings required)
- **Quality Checks**: NON-BLOCKING (advisory until violations eliminated)
- **Tests**: NON-BLOCKING (shows all failures, doesn't block pipeline)

**Rationale**: Allow pipeline to complete and show all issues, then fix systematically.

### 4. Caching Strategy

```yaml
cache:
  key: "$CI_COMMIT_REF_SLUG"  # Per-branch cache
  paths:
    - deps/
    - _build/
```

**Benefits**:
- Faster builds (2-3min → 30sec for deps)
- Reduced network load
- Consistent build environment

---

## 🚢 Deployment

### Staging Deployment (Automatic on Develop)

```bash
# Merge to develop branch
git checkout develop
git merge feature/my-feature
git push origin develop

# Pipeline runs automatically
# Deploy job is manual - click "Deploy to Staging" in GitLab UI
```

### Production Deployment (Manual on Main)

```bash
# Merge to main branch (via merge request)
# Pipeline runs automatically
# After all checks pass, click "Deploy to Production" in GitLab UI
```

### Rollback Procedure

```bash
# Via Fly.io CLI
fly releases --app prismatic-platform
fly releases rollback <version> --app prismatic-platform

# Or re-deploy previous Git commit
git checkout <previous-commit>
git push origin main --force-with-lease
# Trigger manual deploy in GitLab UI
```

---

## 📊 Metrics & Reporting

### Pipeline Performance

- **Target Total Duration**: <15 minutes
- **Setup Stage**: ~30 seconds (cached)
- **Quality Stage**: ~5 minutes
- **Test Stage**: ~10 minutes
- **Build Stage**: ~5 minutes

### Quality Metrics Tracking

```bash
# Generate quality trend report
for commit in $(git log --oneline -10 | cut -d' ' -f1); do
  git checkout $commit
  mix quality.gates_ci --output /tmp/q-$commit.json
done

# Analyze trends
ls /tmp/q-*.json | xargs -I{} jq '.quality_score' {}
```

---

## 🔗 Related Documentation

- [Quality Gates Documentation](../.claude/docs/QUALITY_GATES.md)
- [Testing Guide](../../apps/prismatic_ir_pvm/docs/TESTING.md)
- [Deployment Guide](../../apps/prismatic_perimeter/DEPLOYMENT.md)
- [Development Workflow](../.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md)

---

## 🆘 Support

### Internal Resources

- **Slack**: #prismatic-ci-cd
- **Documentation**: `docs/ci-cd/`
- **Scripts**: `scripts/ci/`

### External Resources

- [GitLab CI/CD Documentation](https://docs.gitlab.com/ee/ci/)
- [GitLab CI/CD Variables](https://docs.gitlab.com/ee/ci/variables/)
- [GitLab Code Quality](https://docs.gitlab.com/ee/ci/testing/code_quality.html)

---

**Built with precision. Deployed with confidence.** 🚀

*Maintained by Claude (Anthropic's AI) - GitLab CI/CD for Prismatic Platform*
*Last Updated: 2025-11-17*
*Version: 2.0*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
