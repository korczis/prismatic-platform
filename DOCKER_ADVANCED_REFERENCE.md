# Docker Advanced Reference: Optimization & Operations

**Document**: Advanced Docker build optimization, multi-architecture support, registry integration, and operational runbooks  
**Version**: 1.0.0 (2026-05-30)  
**Audience**: DevOps engineers, platform maintainers, CI/CD architects

---

## Table of Contents

1. [BuildKit Advanced Techniques](#buildkit-advanced-techniques)
2. [Multi-Architecture Builds (ARM64, AMD64)](#multi-architecture-builds)
3. [Registry Integration & Push Strategy](#registry-integration--push-strategy)
4. [Environment-Specific Configurations](#environment-specific-configurations)
5. [Observability & Metrics](#observability--metrics)
6. [CI/CD Pipeline Integration](#cicd-pipeline-integration)
7. [Performance Tuning](#performance-tuning)
8. [Incident Response & Recovery](#incident-response--recovery)

---

## BuildKit Advanced Techniques

### BuildKit Installation & Verification

```bash
# Check if BuildKit is available
docker buildx version
# or
docker buildx ls

# Create new builder if needed
docker buildx create --name prismatic-builder --use

# Inspect builder capabilities
docker buildx inspect --bootstrap
```

### Cache Mount Best Practices

```dockerfile
# Pattern 1: Locked sharing (prevents parallel conflicts)
RUN --mount=type=cache,id=mix-cache,sharing=locked,target=/root/.mix \
    mix deps.get

# Pattern 2: Shared cache (allows parallel access with coordination)
RUN --mount=type=cache,id=hex-cache,sharing=shared,target=/root/.hex \
    mix deps.get

# Pattern 3: Private cache (isolated per build)
RUN --mount=type=cache,id=build-private,sharing=private,target=/app/_build \
    mix compile
```

**Sharing modes**:
| Mode | Use Case | Performance | Safety |
|------|----------|-------------|--------|
| `locked` | Sequential operations (mix deps.get) | Best | Highest |
| `shared` | Parallel operations (npm ci) | Good | Medium |
| `private` | Isolated builds (monorepo) | Good | Highest |

### Cache Mounts vs BuildKit Local Cache

```bash
# Clear all BuildKit caches (nuclear option)
docker builder prune

# Clear specific cache
docker buildx du --verbose

# Set retention policy
docker buildx build \
  --cache-to type=local,dest=/tmp/cache \
  --cache-from type=local,src=/tmp/cache \
  -f Dockerfile.production \
  -t prismatic:prod .
```

### BuildKit Build Command Reference

```bash
# Standard build with progress output
DOCKER_BUILDKIT=1 docker build \
  -f Dockerfile.production \
  -t prismatic:prod \
  --progress=plain \
  .

# Build with inline cache (for CI/CD)
DOCKER_BUILDKIT=1 docker build \
  -f Dockerfile.production \
  -t prismatic:prod \
  --cache-to type=inline \
  --cache-from type=registry,ref=prismatic:buildcache \
  .

# Build with custom BuildKit driver
docker buildx build \
  --driver docker-container \
  -f Dockerfile.production \
  -t prismatic:prod \
  .

# Build with maximum parallelism
DOCKER_BUILDKIT=1 docker build \
  -f Dockerfile.production \
  -t prismatic:prod \
  --build-arg BUILDKIT_CONTEXT_KEEP_GIT_DIR=1 \
  .
```

---

## Multi-Architecture Builds

### ARM64 (Apple Silicon) + AMD64 Support

```bash
# Create buildx builder for multi-arch
docker buildx create --name multiarch-builder --use

# Build for multiple architectures simultaneously
docker buildx build \
  -f Dockerfile.production \
  --platform linux/amd64,linux/arm64,linux/arm/v7 \
  -t prismatic:prod \
  --push \
  .

# Build AMD64 specifically (for CI/CD validation)
docker buildx build \
  -f Dockerfile.production \
  --platform linux/amd64 \
  -t prismatic:prod-amd64 \
  --load \
  .

# Build ARM64 for Apple Silicon
docker buildx build \
  -f Dockerfile.production \
  --platform linux/arm64 \
  -t prismatic:prod-arm64 \
  --load \
  .
```

### Architecture-Specific Considerations

**AMD64 (x86_64)** — Standard Linux servers, AWS EC2, GCP Compute Engine
- Most mature, widest library support
- Native KuzuDB NIF library
- GLIBC 2.38+ compatible

**ARM64 (aarch64)** — Modern servers, Apple Silicon, Graviton
- Growing adoption (AWS Graviton, M1/M3 Macs)
- NIF libraries require ARM64-specific builds
- Better power efficiency

**ARMv7** — Legacy Raspberry Pi, IoT devices
- Limited adoption for Elixir workloads
- NIF libraries may not have ARMv7 builds
- Consider for non-production use only

### Architecture Detection at Runtime

```dockerfile
# Declare supported architectures
FROM --platform=linux/amd64,linux/arm64 debian:trixie-slim AS runtime

# Use buildkit ARG to detect platform
ARG TARGETARCH
ARG TARGETPLATFORM

RUN echo "Building for ${TARGETPLATFORM} (${TARGETARCH})"

# Conditional binary selection
RUN if [ "$TARGETARCH" = "arm64" ]; then \
      echo "Installing ARM64-specific binaries"; \
    elif [ "$TARGETARCH" = "amd64" ]; then \
      echo "Installing AMD64-specific binaries"; \
    fi
```

---

## Registry Integration & Push Strategy

### Registry Authentication

```bash
# Login to Docker Hub
docker login docker.io

# Login to private registry
docker login registry.company.com

# Login via credentials file
cat > ~/.docker/config.json <<EOF
{
  "auths": {
    "docker.io": {
      "username": "korczis",
      "password": "dckr_pat_..."
    },
    "registry.company.com": {
      "username": "prismatic-ci",
      "password": "registry-token"
    }
  }
}
EOF

# Set registry credentials in CI/CD
export DOCKER_USERNAME=korczis
export DOCKER_PASSWORD=dckr_pat_...
```

### Image Tagging Strategy

```bash
# Version tags
docker tag prismatic:prod docker.io/korczis/prismatic:1.0.0
docker tag prismatic:prod docker.io/korczis/prismatic:latest
docker tag prismatic:prod docker.io/korczis/prismatic:1.0-alpine

# Git commit tags
docker tag prismatic:prod docker.io/korczis/prismatic:commit-abc123def
docker tag prismatic:prod docker.io/korczis/prismatic:$(git rev-parse HEAD)

# Environment tags
docker tag prismatic:prod docker.io/korczis/prismatic:prod-2026-05-30
docker tag prismatic:prod docker.io/korczis/prismatic:staging-latest

# Semantic versioning
docker tag prismatic:prod docker.io/korczis/prismatic:v1.0.0
docker tag prismatic:prod docker.io/korczis/prismatic:v1.0
docker tag prismatic:prod docker.io/korczis/prismatic:v1
```

### Push to Multiple Registries

```bash
# Push to Docker Hub
docker push docker.io/korczis/prismatic:1.0.0

# Push to private registry
docker push registry.company.com/platform/prismatic:1.0.0

# Push with buildx (direct from build)
docker buildx build \
  -f Dockerfile.production \
  -t docker.io/korczis/prismatic:1.0.0 \
  -t registry.company.com/platform/prismatic:1.0.0 \
  --push \
  .

# Multi-architecture push
docker buildx build \
  -f Dockerfile.production \
  --platform linux/amd64,linux/arm64 \
  -t docker.io/korczis/prismatic:1.0.0 \
  -t registry.company.com/platform/prismatic:1.0.0 \
  --push \
  .
```

### Image Signing & Verification (Docker Content Trust)

```bash
# Enable Docker Content Trust
export DOCKER_CONTENT_TRUST=1

# Push signed image
docker push docker.io/korczis/prismatic:1.0.0

# Pull with signature verification
docker pull docker.io/korczis/prismatic:1.0.0

# View image signatures
notary delegation list docker.io/korczis/prismatic

# Sign as timestamp role
export DOCKER_CONTENT_TRUST_SERVER=https://notary.docker.io
notary sign docker.io/korczis/prismatic:1.0.0
```

---

## Environment-Specific Configurations

### Development Environment

```dockerfile
# Dockerfile.dev
FROM ${BUILDER_IMAGE} AS dev

RUN apt-get install -y \
  build-essential \
  curl \
  git \
  vim \
  less

WORKDIR /app

# Copy mix files
COPY mix.exs mix.lock ./
COPY config/ config/
COPY apps/ apps/

# Install all deps (including dev tools)
RUN mix local.hex --force && \
    mix local.rebar --force && \
    mix deps.get

# Watch mode for code reload
CMD mix phx.server
```

**Build & Run**:
```bash
docker build -f Dockerfile.dev -t prismatic:dev .
docker run -p 4000:4000 -v $(pwd):/app prismatic:dev
```

### Staging Environment

```dockerfile
# Dockerfile.staging
ARG VERSION="staging-latest"
ARG BUILD_PROFILE="staging"

FROM ${BUILDER_IMAGE} AS build-staging

ENV MIX_ENV=staging
# ... build steps same as production but with staging overrides

FROM ${RUNTIME_IMAGE} AS staging

# ... runtime setup same as production but with logging/debug

# Enable distributed tracing for staging
ENV ENABLE_TELEMETRY=true
ENV LOG_LEVEL=debug

LABEL prismatic.environment="staging"
```

**Build & Deploy**:
```bash
docker build -f Dockerfile.staging \
  --build-arg VERSION=staging-$(date +%s) \
  -t prismatic:staging .

docker run -p 8080:8080 \
  -e DATABASE_URL="..." \
  -e SECRET_KEY_BASE="..." \
  -e LOG_LEVEL=debug \
  prismatic:staging
```

### Production Environment (Hardened)

```dockerfile
# Dockerfile.production - already complete, but with hardening layers:

# Additional security at runtime stage
RUN apt-get install -y --no-install-recommends \
      apparmor \
      seccomp \
    && apt-get clean

# Remove potentially dangerous tools
RUN rm -rf /usr/bin/wget /usr/bin/curl /bin/bash
```

---

## Observability & Metrics

### Build Metrics & Reporting

```bash
# Build with detailed metrics
DOCKER_BUILDKIT=1 docker build \
  -f Dockerfile.production \
  -t prismatic:prod \
  --progress=rawjson \
  . > /tmp/build-log.json

# Parse build time per stage
jq '.[] | select(.status=="DONE") | {stage: .id, time: .auxiliary.duration}' /tmp/build-log.json

# Calculate total build time
jq '.[] | select(.status=="DONE") | .auxiliary.duration | add' /tmp/build-log.json
```

### Runtime Metrics Collection

```bash
# Enable Prometheus metrics export
docker run -p 8080:8080 -p 9090:9090 \
  -e ENABLE_TELEMETRY=true \
  -e PROMETHEUS_PORT=9090 \
  prismatic:prod

# Scrape metrics endpoint
curl http://localhost:9090/metrics | head -20
```

### Container Stats Monitoring

```bash
# Real-time container stats
docker stats --no-stream prismatic

# Log stats every 5 seconds
docker stats --interval 5 prismatic

# Memory profiling
docker exec prismatic \
  /app/bin/prismatic eval \
  'IO.inspect(:erlang.memory())'
```

---

## CI/CD Pipeline Integration

### GitLab CI Pipeline

```yaml
stages:
  - build
  - test
  - push
  - deploy

variables:
  REGISTRY: registry.gitlab.com
  IMAGE_NAME: $REGISTRY/$CI_PROJECT_NAMESPACE/$CI_PROJECT_NAME
  IMAGE_TAG: $CI_COMMIT_SHA
  DOCKER_DRIVER: overlay2
  DOCKER_TLS_CERTDIR: ""

# Build stage
build:
  stage: build
  image: docker:24-dind
  services:
    - docker:24-dind
  script:
    - docker login -u $CI_REGISTRY_USER -p $CI_REGISTRY_PASSWORD $CI_REGISTRY
    - docker buildx create --use --name ci-builder || true
    - |
      docker buildx build \
        -f Dockerfile.production \
        --platform linux/amd64,linux/arm64 \
        --build-arg VERSION=$CI_COMMIT_TAG \
        --build-arg GIT_COMMIT=$CI_COMMIT_SHA \
        --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ') \
        -t $IMAGE_NAME:$IMAGE_TAG \
        -t $IMAGE_NAME:latest \
        --push \
        .
  only:
    - main
    - tags
  tags:
    - docker

# Test stage
test:
  stage: test
  image: $IMAGE_NAME:$IMAGE_TAG
  script:
    - /app/bin/prismatic eval "Prismatic.Release.migrate" || true
    - curl -f http://localhost:8080/health/live || exit 1
  only:
    - main
    - tags

# Deploy to staging
deploy:staging:
  stage: deploy
  image: bitnami/kubectl:latest
  script:
    - kubectl set image deployment/prismatic prismatic=$IMAGE_NAME:$IMAGE_TAG --namespace=staging
    - kubectl rollout status deployment/prismatic --namespace=staging
  environment:
    name: staging
  only:
    - main
  tags:
    - kubernetes

# Deploy to production (manual)
deploy:production:
  stage: deploy
  image: bitnami/kubectl:latest
  script:
    - kubectl set image deployment/prismatic prismatic=$IMAGE_NAME:$IMAGE_TAG --namespace=production
    - kubectl rollout status deployment/prismatic --namespace=production
  environment:
    name: production
  only:
    - tags
  when: manual
  tags:
    - kubernetes
```

### GitHub Actions Pipeline

```yaml
name: Build & Push Docker Image

on:
  push:
    branches: [main]
    tags: ['v*']
  pull_request:
    branches: [main]

env:
  REGISTRY: ghcr.io
  IMAGE_NAME: ${{ github.repository }}

jobs:
  build:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: write
    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3

      - name: Log in to registry
        if: github.event_name != 'pull_request'
        uses: docker/login-action@v3
        with:
          registry: ${{ env.REGISTRY }}
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}

      - name: Build and push
        uses: docker/build-push-action@v5
        with:
          file: Dockerfile.production
          context: .
          push: ${{ github.event_name != 'pull_request' }}
          tags: |
            ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
            ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:latest
          platforms: linux/amd64,linux/arm64
          cache-from: type=registry,ref=${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:buildcache
          cache-to: type=registry,ref=${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:buildcache,mode=max
          build-args: |
            VERSION=${{ github.ref_name }}
            GIT_COMMIT=${{ github.sha }}
            BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ')
```

---

## Performance Tuning

### Optimize Build Cache Effectiveness

```bash
# Analyze cache hits/misses
DOCKER_BUILDKIT=1 docker build \
  --progress=rawjson \
  -f Dockerfile.production \
  -t prismatic:prod \
  . 2>&1 | \
  jq '.[] | select(.status | contains("cache")) | .status'

# Force cache invalidation (testing only)
docker buildx build \
  --no-cache \
  -f Dockerfile.production \
  -t prismatic:prod \
  .

# Warm cache before CI/CD build
docker buildx build \
  --cache-from type=registry,ref=prismatic:buildcache \
  -f Dockerfile.production \
  -t prismatic:prod \
  .
```

### Parallel Build Execution

```dockerfile
# Use multiple RUN layers for parallelization
# (each RUN can use separate cache)

# Good - frontend and deps compile in parallel
FROM dependencies AS frontend
RUN npm ci

FROM dependencies AS deps-compile
RUN mix deps.compile

# Bad - everything sequential
FROM dependencies
RUN npm ci && mix deps.compile
```

### Reduce Intermediate Image Size

```bash
# Check layer sizes
docker history prismatic:prod

# Remove unnecessary layers
# Before:
RUN apt-get update && apt-get install curl
RUN apt-get install git
RUN apt-get clean

# After (single RUN):
RUN apt-get update && \
    apt-get install -y curl git && \
    apt-get clean && rm -rf /var/lib/apt/lists/*
```

---

## Incident Response & Recovery

### Container Crash Debugging

```bash
# View container logs
docker logs <container-id>

# View last 100 lines with timestamps
docker logs --tail 100 --timestamps <container-id>

# Follow logs in real-time
docker logs -f <container-id>

# Extract logs to file for analysis
docker logs <container-id> > /tmp/container.log 2>&1
```

### Recovery from Corrupted Cache

```bash
# List all BuildKit caches
docker buildx du --verbose

# Clear cache for specific stage
docker buildx build --cache-to type=null ...

# Full cache purge (nuclear option)
docker builder prune -a

# Rebuild from clean cache
docker buildx build \
  --no-cache \
  -f Dockerfile.production \
  -t prismatic:prod \
  .
```

### Rollback Strategy

```bash
# Tag previous good image as current
docker tag prismatic:prod-v0.9.0 prismatic:prod

# Push to registry
docker push prismatic:prod

# Kubernetes rollback
kubectl rollout undo deployment/prismatic

# Docker Compose rollback (redeploy old version)
docker-compose down
docker pull prismatic:v0.9.0
docker-compose up
```

### Production Incident Runbook

**Symptom**: "Application crashes on startup"

```bash
# 1. Check logs
docker logs <container-id> | grep -i error

# 2. Verify environment variables
docker inspect <container-id> | grep -A 50 '"Env"'

# 3. Test health endpoint manually
docker exec <container-id> curl -v http://localhost:8080/health/live

# 4. Check database connectivity
docker exec <container-id> \
  /app/bin/prismatic eval "Ecto.Adapters.Postgres.Connection.query"

# 5. If still failing, rollback to previous version
docker kill <container-id>
docker pull prismatic:v0.9.0
docker run prismatic:v0.9.0
```

---

## Compliance & Audit

### Image Scanning for Vulnerabilities

```bash
# Scan with Trivy
trivy image prismatic:prod

# Generate report
trivy image --format json prismatic:prod > /tmp/scan.json

# Scan specific severity
trivy image --severity HIGH,CRITICAL prismatic:prod

# Fail on vulnerabilities
trivy image --exit-code 1 --severity HIGH prismatic:prod
```

### Audit Logging

```bash
# Log all image pulls
journalctl -u docker.service | grep "pull"

# Log all container starts
journalctl -u docker.service | grep "container start"

# Export audit logs
journalctl -u docker.service --no-pager > /var/log/docker-audit.log
```

### SBOM Generation

```bash
# Generate SBOM with syft
syft prismatic:prod > /tmp/sbom.json

# Generate CycloneDX format
syft prismatic:prod -o cyclonedx > /tmp/sbom.xml

# View SBOM
cat /tmp/sbom.json | jq '.artifacts[] | .name' | head -20
```

---

## Best Practices Summary

| Practice | Benefit | Implementation |
|----------|---------|-----------------|
| **BuildKit cache mounts** | 60-80% faster rebuilds | `--mount=type=cache` in RUN |
| **Multi-stage separation** | Smaller final images | Stage per concern (deps, build, runtime) |
| **Non-root execution** | Enhanced security | `USER prismatic` before entrypoint |
| **Health checks** | Container orchestration compatibility | Liveness + readiness + startup probes |
| **Signal handling (tini)** | Graceful shutdown | `ENTRYPOINT ["/usr/bin/tini"]` |
| **Read-only filesystem** | Attack surface reduction | `--read-only` at runtime with /tmp mounts |
| **Cache busting strategy** | Repeatable builds | Layer ordering (static → dynamic) |
| **SBOM generation** | Supply chain transparency | Trivy/syft scanning before push |

---

**Document**: Docker Advanced Reference  
**Version**: 1.0.0 (2026-05-30)  
**Maintainer**: Tomáš Korcak <korczis@gmail.com>  
**Doctrine**: ARCHER SUPREME (19-pillar enforcement)
