# GitHub Actions CI/CD

This directory contains GitHub Actions workflows for the Prismatic Platform.

## Workflows

### CI/CD Pipeline (`ci.yml`)

Comprehensive CI/CD pipeline inspired by the GitLab CI configuration, featuring:

#### Stages

1. **Setup** - Dependency installation and caching
2. **Quality Gates** - Compilation, code quality, and static analysis (BLOCKING)
3. **Documentation** - Automated documentation generation
4. **Tests** - Unit and integration tests
5. **Build** - Production builds and Docker images
6. **Security** - Security audits and dependency checks

#### Quality Gates (MANDATORY)

All quality gates must pass before tests run:

- ✅ **Compilation** (dev/test/prod) - Zero warnings enforced
- ✅ **Credo** - Strict mode enabled
- ✅ **Code Formatting** - Mix format check
- ✅ **Memory Safety** - No `String.to_atom/1` in production code
- ✅ **Timing Patterns** - No `Process.sleep/1` in lib/
- ✅ **TODO Triage** - All TODOs must have ticket references

#### Services

The pipeline uses GitHub Actions services for testing:

- PostgreSQL (timescale/timescaledb:latest-pg17)
- Meilisearch (getmeili/meilisearch:v1.5)

#### Triggers

- **Push**: `main`, `develop`, `claude/**` branches
- **Pull Request**: targeting `main` or `develop`
- **Manual**: workflow_dispatch

#### Artifacts

- Build artifacts (deps, _build)
- Test results
- Documentation updates
- Production builds
- Docker images (main branch only)

## Local Development

### Starting Services

```bash
# Start core services (PostgreSQL, Redis, Meilisearch)
./scripts/start-services.sh

# Or manually with docker-compose
docker-compose up -d postgres redis meilisearch

# Start all services
docker-compose up -d
```

### Running Quality Gates Locally

```bash
# Run all quality checks (same as CI)
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors --force
MIX_ENV=prod mix compile --warnings-as-errors --force
mix credo --strict
mix format --check-formatted

# Run custom quality gates
mix quality.gates
```

### Running Tests Locally

```bash
# Ensure services are running
./scripts/start-services.sh

# Create and migrate databases
mix ecto.create
mix ecto.migrate

# Run tests
mix test --exclude integration:true --exclude long:true

# Run integration tests
mix test --only integration:true
```

## Deployment

### Docker Image

Docker images are built and pushed to GitHub Container Registry (ghcr.io) on every push to `main`:

```bash
# Pull the latest image
docker pull ghcr.io/korczis/prismatic-platform:latest

# Or a specific commit
docker pull ghcr.io/korczis/prismatic-platform:abc1234
```

### Production Build

Production builds are created for `main` and `develop` branches:

```bash
# Build production locally
MIX_ENV=prod mix compile
MIX_ENV=prod mix assets.deploy
```

## Comparing with GitLab CI

The GitHub Actions workflow mirrors the GitLab CI pipeline:

| Feature | GitLab CI | GitHub Actions |
|---------|-----------|----------------|
| Dependency Caching | ✅ | ✅ |
| Quality Gates | ✅ | ✅ |
| Unit Tests | ✅ | ✅ |
| Integration Tests | ✅ | ✅ |
| Docker Build | ✅ | ✅ |
| Documentation | ✅ | ✅ |
| Security Audit | ✅ | ✅ |
| Scheduled Jobs | ✅ | ⏳ (add cron) |

## Secrets Required

Add these secrets to your GitHub repository settings:

- `GITHUB_TOKEN` - Auto-provided by GitHub Actions
- (Optional) `FLY_API_TOKEN` - For Fly.io deployments

## Badge

Add this badge to your README.md:

```markdown
[![CI/CD Pipeline](https://github.com/korczis/prismatic-platform/workflows/CI%2FCD%20Pipeline/badge.svg)](https://github.com/korczis/prismatic-platform/actions)
```

## Maintenance

### Updating Dependencies

The workflow caches dependencies based on `mix.lock`. When dependencies change:

1. The cache key automatically updates
2. Dependencies are re-installed
3. New cache is created

### Adding New Quality Gates

To add a new quality gate:

1. Add job to `ci.yml` under the "Quality Gates" section
2. Add job dependency to `quality-gates-summary`
3. Update this README

### Scheduled Jobs

To enable scheduled runs (like dependency checks):

```yaml
on:
  schedule:
    - cron: '0 0 * * 0'  # Weekly on Sunday
```

## Troubleshooting

### Cache Issues

Clear caches if you encounter issues:

```bash
# GitHub UI: Actions > Caches > Delete cache
```

### Service Connectivity

If tests fail to connect to services:

1. Check service health in workflow logs
2. Verify environment variables match service configuration
3. Ensure ports are not conflicting

### Quality Gate Failures

If quality gates fail:

1. Run checks locally first
2. Fix issues before pushing
3. Use pre-commit hooks to prevent issues

## Resources

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [erlef/setup-beam Action](https://github.com/erlef/setup-beam)
- [Platform Quality Gates](../.claude/docs/QUALITY_GATES.md)
