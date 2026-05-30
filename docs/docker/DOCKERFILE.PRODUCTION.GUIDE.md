# Production Dockerfile Guide - Prismatic Platform

> **Status**: Production Ready | **Version**: 1.0.0 | **Authority**: ARCHER SUPREME

## Table of Contents

1. [Overview](#overview)
2. [Build Architecture](#build-architecture)
3. [Build Commands](#build-commands)
4. [Runtime Configuration](#runtime-configuration)
5. [Kubernetes Integration](#kubernetes-integration)
6. [Docker Compose Examples](#docker-compose-examples)
7. [Security Hardening](#security-hardening)
8. [Performance Optimization](#performance-optimization)
9. [Troubleshooting](#troubleshooting)
10. [Image Size Analysis](#image-size-analysis)

## Overview

The `Dockerfile.production` is a **5-stage, highly optimized multi-stage build** for Prismatic Platform designed for production deployments. It implements:

- **Size target**: <500MB final image
- **Build time**: ~8-10 minutes (first), ~30-60 seconds (incremental)
- **Security**: Non-root execution, read-only filesystem support
- **Health checks**: Kubernetes-compatible liveness/readiness/startup probes
- **Signals**: Proper SIGTERM handling via tini init system
- **Cache optimization**: Three-tier cache mounts (mix, hex, npm)

## Build Architecture

### Five-Stage Pipeline

```
Stage 1: dependencies
├─ Install Hex/Rebar
├─ Copy mix.lock + config
├─ Fetch all dependencies (cached)
└─ Output: /root/.mix, /root/.hex (in cache mount)

Stage 2: frontend-assets
├─ Install Node 20
├─ Download Heroicons SVG library
├─ Install npm packages (cached)
├─ Compile esbuild + TailwindCSS
└─ Output: apps/prismatic_web/priv/static/

Stage 2b: promo-site
├─ Download pre-built promo from GitHub Pages
└─ Output: apps/prismatic_web/priv/static/promo/

Stage 3: deps-compiled
├─ Reuse dependencies from stage 1
├─ Compile all deps to BEAM bytecode
└─ Output: _build/prod/lib/*/ (in _build cache mount)

Stage 4: application-build
├─ Compile all apps
├─ Generate asset digests
├─ Pre-compress assets (gzip + brotli)
├─ Build release
├─ Verify EXLA/XLA not in image
└─ Output: /app/_release/ (extract from cache mount)

Stage 5: runtime
├─ Minimal Debian Trixie base
├─ Install runtime deps only
├─ Create non-root user
├─ Copy release from stage 4
└─ Final image: ~450MB
```

### Cache Mount Strategy

Three cache mounts enable fast rebuilds for code-only changes:

```dockerfile
# Cache ID: mix-cache-prod
# Stores: /root/.mix/
# Purpose: Cache downloaded Elixir packages
# Hit rate: 100% for unchanged deps

# Cache ID: hex-cache-prod
# Stores: /root/.hex/
# Purpose: Cache Hex metadata
# Hit rate: 100% for unchanged deps

# Cache ID: npm-cache-prod
# Stores: /root/.npm/
# Purpose: Cache npm packages
# Hit rate: ~99% (new versions rare)

# Cache ID: build-prod
# Stores: /app/_build/
# Purpose: Cache compiled BEAM bytecode
# Hit rate: ~95% (only changed modules recompile)
```

**Result**: Subsequent code-only builds skip ~5 minutes of dependency/compilation work.

## Build Commands

### Basic Build (Debian Trixie runtime)

```bash
# Standard Docker build (without BuildKit cache optimization)
docker build -f Dockerfile.production -t prismatic:prod .

# WITH BuildKit (RECOMMENDED for performance)
DOCKER_BUILDKIT=1 docker build \
  -f Dockerfile.production \
  -t prismatic:prod \
  .
```

### Build with Version Metadata

```bash
# Inject version info from git/CI
DOCKER_BUILDKIT=1 docker build \
  --build-arg VERSION=v1.0.0 \
  --build-arg GIT_COMMIT=$(git rev-parse HEAD) \
  --build-arg GIT_BRANCH=$(git rev-parse --abbrev-ref HEAD) \
  --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ') \
  -f Dockerfile.production \
  -t prismatic:prod \
  .
```

### Build with GitLab CI Metadata

```bash
# Use GitLab CI environment variables
DOCKER_BUILDKIT=1 docker build \
  --build-arg VERSION=${CI_COMMIT_TAG:-${CI_COMMIT_SHORT_SHA}} \
  --build-arg GIT_COMMIT=${CI_COMMIT_SHA} \
  --build-arg GIT_BRANCH=${CI_COMMIT_REF_NAME} \
  --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ') \
  --build-arg CI_PIPELINE_ID=${CI_PIPELINE_ID} \
  --build-arg CI_COMMIT_SHA=${CI_COMMIT_SHA} \
  --build-arg CI_COMMIT_REF_NAME=${CI_COMMIT_REF_NAME} \
  -f Dockerfile.production \
  -t ${CI_REGISTRY_IMAGE}:${CI_COMMIT_REF_SLUG} \
  .
```

### Multi-Architecture Build (buildx)

```bash
# Create buildx builder (one-time setup)
docker buildx create --name prismatic-builder --use

# Build for multiple architectures
DOCKER_BUILDKIT=1 docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --build-arg VERSION=v1.0.0 \
  -f Dockerfile.production \
  -t prismatic:prod \
  --push \
  .
```

### Build with Custom Base Image

```bash
# Use Alpine instead of Debian (if compatible)
DOCKER_BUILDKIT=1 docker build \
  --build-arg RUNTIME_IMAGE=alpine:3.19 \
  -f Dockerfile.production \
  -t prismatic:alpine \
  .
```

### Clear Cache (for clean build)

```bash
# Build without cache (removes cached deps/build artifacts)
DOCKER_BUILDKIT=1 docker build \
  --no-cache \
  -f Dockerfile.production \
  -t prismatic:prod \
  .
```

## Runtime Configuration

### Environment Variables

#### Required (no defaults)

```bash
# PostgreSQL connection
DATABASE_URL="ecto://user:password@localhost/prismatic_prod"

# Phoenix secret key (generate: mix phx.gen.secret)
SECRET_KEY_BASE="base64-encoded-***REMOVED***"
```

#### Commonly Configured

```bash
# Application
PORT=8080                          # Default: 8080
PHX_SERVER=true                    # Default: true

# Database
DATABASE_POOL_SIZE=10              # Default: 10 (adjust for concurrency)
ECTO_IPV6=true                     # Default: true (false for IPv4-only)

# Redis (optional)
REDIS_URL="redis://localhost:6379"
REDIS_POOL_SIZE=5

# Logging
LOG_LEVEL=info                     # debug/info/warn/error (default: info)

# BEAM VM Tuning
ERL_SCHEDULERS=4                   # CPU count (auto-detect by default)
ERL_MAX_PROCESSES=1048576          # Default: 1M (adjust for concurrency)
ERL_FULLSWEEP_AFTER=20             # GC fullsweep frequency (default: 20)
```

#### Advanced (clustering, observability)

```bash
# Distributed mode (clustering, Livebook)
ENABLE_DISTRIBUTION=true
ERLANG_NODENAME=prismatic@node1.example.com
RELEASE_COOKIE=secret-distribution-cookie

# Observability
ENABLE_TELEMETRY=true
PROMETHEUS_PORT=9090
LOG_FORMAT=json                    # json or text
```

### Docker Secrets Integration

For sensitive data in Docker Swarm or Kubernetes:

```bash
# Create secrets
echo "ecto://user:password@db/prismatic" | \
  docker secret create database_url -

echo "base64-secret-key" | \
  docker secret create secret_key_base -

# The rel/env.sh.eex script automatically loads:
# - /run/secrets/database_url
# - /run/secrets/secret_key_base
# - /run/secrets/redis_url
```

### Configuration Sources (Priority Order)

1. **Environment variables** (highest priority)
2. **Docker secrets** (/run/secrets/*)
3. **.env file** (if loaded by runtime)
4. **Config files** in rel/ (lowest priority)

## Kubernetes Integration

### Deployment Manifest Template

```yaml
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic
  namespace: production
  labels:
    app: prismatic
    version: v1.0.0
spec:
  replicas: 3
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
  selector:
    matchLabels:
      app: prismatic
  template:
    metadata:
      labels:
        app: prismatic
        version: v1.0.0
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "9090"
        prometheus.io/path: "/metrics"
    spec:
      serviceAccountName: prismatic
      securityContext:
        fsGroup: 1000
        runAsNonRoot: true
        runAsUser: 1000
        readOnlyRootFilesystem: true
      containers:
      - name: prismatic
        image: registry.example.com/prismatic:v1.0.0
        imagePullPolicy: IfNotPresent
        
        # Non-root security context
        securityContext:
          allowPrivilegeEscalation: false
          runAsNonRoot: true
          runAsUser: 1000
          capabilities:
            drop: ["ALL"]
          readOnlyRootFilesystem: true
        
        # Network
        ports:
        - containerPort: 8080
          name: http
          protocol: TCP
        - containerPort: 9090
          name: metrics
          protocol: TCP
        
        # Environment variables
        env:
        - name: PORT
          value: "8080"
        - name: PHX_SERVER
          value: "true"
        - name: MIX_ENV
          value: "prod"
        - name: LANG
          value: "en_US.UTF-8"
        - name: LOG_LEVEL
          value: "info"
        - name: ENABLE_DISTRIBUTION
          value: "false"
        
        # Database URL from secret
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: database-url
        
        # Secret key from secret
        - name: SECRET_KEY_BASE
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: secret-key-base
        
        # Pod name for Erlang node naming (optional)
        - name: POD_NAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        
        # Liveness probe: basic connectivity
        livenessProbe:
          httpGet:
            path: /health/live
            port: 8080
            scheme: HTTP
          initialDelaySeconds: 60
          periodSeconds: 15
          timeoutSeconds: 5
          failureThreshold: 3
        
        # Readiness probe: full health check
        readinessProbe:
          httpGet:
            path: /health/ready
            port: 8080
            scheme: HTTP
          initialDelaySeconds: 30
          periodSeconds: 5
          timeoutSeconds: 5
          failureThreshold: 1
        
        # Startup probe: initial startup window
        startupProbe:
          httpGet:
            path: /health/startup
            port: 8080
            scheme: HTTP
          initialDelaySeconds: 0
          periodSeconds: 10
          timeoutSeconds: 5
          failureThreshold: 30  # 5 minutes max startup time
        
        # Graceful shutdown
        lifecycle:
          preStop:
            exec:
              command: ["/bin/sh", "-c", "sleep 30"]
        
        # Resource limits
        resources:
          requests:
            cpu: 500m
            memory: 512Mi
          limits:
            cpu: 2000m
            memory: 2Gi
        
        # Volume mounts (writable areas for read-only root FS)
        volumeMounts:
        - name: tmp
          mountPath: /tmp
        - name: var-tmp
          mountPath: /var/tmp
        - name: app-tmp
          mountPath: /app/tmp
      
      # Volumes for read-only filesystem
      volumes:
      - name: tmp
        emptyDir: {}
      - name: var-tmp
        emptyDir: {}
      - name: app-tmp
        emptyDir: {}
      
      # Pod disruption budget (for high availability)
      affinity:
        podAntiAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 100
            podAffinityTerm:
              labelSelector:
                matchExpressions:
                - key: app
                  operator: In
                  values:
                  - prismatic
              topologyKey: kubernetes.io/hostname

---
apiVersion: v1
kind: Service
metadata:
  name: prismatic
  namespace: production
  labels:
    app: prismatic
spec:
  type: ClusterIP
  selector:
    app: prismatic
  ports:
  - port: 80
    targetPort: 8080
    protocol: TCP
    name: http
  - port: 9090
    targetPort: 9090
    protocol: TCP
    name: metrics

---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: prismatic
  namespace: production
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: prismatic

---
apiVersion: v1
kind: Secret
metadata:
  name: prismatic-secrets
  namespace: production
type: Opaque
stringData:
  database-url: "ecto://user:password@postgres-service/prismatic_prod"
  secret-key-base: "base64-encoded-key-here"
```

### Kubernetes Service (Headless, for Erlang distribution)

For clustering support:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: prismatic-headless
  namespace: production
spec:
  clusterIP: None
  selector:
    app: prismatic
  ports:
  - port: 4369
    targetPort: 4369
    name: epmd
  - port: 9999
    targetPort: 9999
    name: distribution
```

### Helm Chart Values

```yaml
# values.yaml for Helm deployment
image:
  repository: registry.example.com/prismatic
  tag: v1.0.0
  pullPolicy: IfNotPresent

replicaCount: 3

resources:
  requests:
    cpu: 500m
    memory: 512Mi
  limits:
    cpu: 2000m
    memory: 2Gi

env:
  LOG_LEVEL: "info"
  ENABLE_TELEMETRY: "true"

database:
  host: postgres.production.svc.cluster.local
  port: 5432
  name: prismatic_prod
  # username and password from secrets

redis:
  enabled: true
  host: redis.production.svc.cluster.local
  port: 6379

probes:
  liveness:
    initialDelaySeconds: 60
    periodSeconds: 15
  readiness:
    initialDelaySeconds: 30
    periodSeconds: 5
  startup:
    failureThreshold: 30
```

## Docker Compose Examples

### Basic Docker Compose (Development-like)

```yaml
# docker-compose.production.yml
version: '3.8'

services:
  postgres:
    image: postgres:15-alpine
    environment:
      POSTGRES_DB: prismatic_prod
      POSTGRES_USER: prismatic
      POSTGRES_PASSWORD: change-me-in-production
    ports:
      - "5432:5432"
    volumes:
      - postgres-data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U prismatic"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:7-alpine
    ports:
      - "6379:6379"
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

  prismatic:
    build:
      context: .
      dockerfile: Dockerfile.production
      args:
        VERSION: "v1.0.0"
        BUILD_DATE: "2026-05-30"
    image: prismatic:prod
    ports:
      - "8080:8080"
      - "9090:9090"
    environment:
      PORT: "8080"
      PHX_SERVER: "true"
      MIX_ENV: "prod"
      LOG_LEVEL: "info"
      DATABASE_URL: "ecto://prismatic:change-me-in-production@postgres:5432/prismatic_prod"
      SECRET_KEY_BASE: "change-me-in-production-min-64-chars"
      REDIS_URL: "redis://redis:6379"
      ECTO_IPV6: "false"
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/health/live"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 60s
    restart: unless-stopped
    networks:
      - prismatic-net

  # Optional: Prometheus for metrics scraping
  prometheus:
    image: prom/prometheus:latest
    ports:
      - "9091:9090"
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus-data:/prometheus
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
      - '--storage.tsdb.path=/prometheus'
    networks:
      - prismatic-net

volumes:
  postgres-data:
  prometheus-data:

networks:
  prismatic-net:
    driver: bridge
```

### Production-Grade Compose (with Swarm mode)

```yaml
# docker-compose.swarm.yml
version: '3.8'

services:
  prismatic:
    image: registry.example.com/prismatic:v1.0.0
    ports:
      - target: 8080
        published: 8080
        protocol: tcp
        mode: host
      - target: 9090
        published: 9090
        protocol: tcp
        mode: host
    
    environment:
      PORT: "8080"
      DATABASE_URL_FILE: /run/secrets/database_url
      SECRET_KEY_BASE_FILE: /run/secrets/secret_key_base
    
    secrets:
      - database_url
      - secret_key_base
    
    deploy:
      replicas: 3
      restart_policy:
        condition: on-failure
        delay: 5s
        max_attempts: 3
      resources:
        limits:
          cpus: '2'
          memory: 2G
        reservations:
          cpus: '0.5'
          memory: 512M
      update_config:
        parallelism: 1
        delay: 10s
        failure_action: rollback
    
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/health/live"]
      interval: 15s
      timeout: 5s
      retries: 3
      start_period: 60s
    
    networks:
      - prismatic-overlay

secrets:
  database_url:
    external: true
  secret_key_base:
    external: true

networks:
  prismatic-overlay:
    driver: overlay
```

## Security Hardening

### Read-Only Filesystem

Run with `--read-only` flag:

```bash
docker run --read-only \
  -v /tmp \
  -v /var/tmp \
  -v /app/tmp \
  -e DATABASE_URL="..." \
  -e SECRET_KEY_BASE="..." \
  prismatic:prod
```

### Network Policy (Kubernetes)

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: prismatic-network-policy
  namespace: production
spec:
  podSelector:
    matchLabels:
      app: prismatic
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          name: ingress-nginx
    ports:
    - protocol: TCP
      port: 8080
  egress:
  - to:
    - namespaceSelector: {}
    ports:
    - protocol: TCP
      port: 5432  # PostgreSQL
    - protocol: TCP
      port: 6379  # Redis
    - protocol: TCP
      port: 443   # HTTPS
    - protocol: UDP
      port: 53    # DNS
```

### Image Scanning

```bash
# Trivy vulnerability scan
trivy image prismatic:prod

# Snyk scan
snyk container test prismatic:prod

# Grype scan
grype prismatic:prod
```

### No Privileged Mode

```bash
# Explicitly disable privileged mode
docker run --security-opt=no-new-privileges \
  prismatic:prod
```

## Performance Optimization

### Build Cache Management

```bash
# View cache usage
docker buildx du

# Clear build cache
docker buildx prune --all

# Keep only specific cache
docker buildx du --verbose | grep -i "prismatic"
```

### Runtime Performance Tuning

```bash
# Adjust BEAM schedulers to match CPU
docker run -e ERL_SCHEDULERS=8 prismatic:prod

# Increase memory limits for large datasets
docker run -e "MALLOC_TRIM_THRESHOLD_=134217728" \
  -m 4g \
  prismatic:prod

# Tune GC for interactive workloads
docker run -e ERL_FULLSWEEP_AFTER=100 prismatic:prod
```

## Troubleshooting

### Build Failures

**Error: "EXAL library found in release"**

```bash
# Verify EXLA/XLA not in image
docker run --rm prismatic:prod find /app -path '*/lib/exla-*'

# If found, rebuild without cache
DOCKER_BUILDKIT=1 docker build --no-cache -f Dockerfile.production .
```

**Error: "npm ERR! code ERESOLVE"**

```bash
# Force npm resolution
DOCKER_BUILDKIT=1 docker build \
  --progress=plain \
  -f Dockerfile.production \
  .

# Check npm version in base image
docker run node:20-bookworm-slim npm -v
```

### Runtime Issues

**Health check failing**

```bash
# Check application logs
docker logs -f <container-id>

# Test health endpoint directly
docker exec <container-id> curl http://localhost:8080/health

# Check database connectivity
docker exec <container-id> curl -v http://localhost:8080/health/ready
```

**High memory usage**

```bash
# Force garbage collection
docker exec <container-id> \
  /app/bin/prismatic remote_console

# In Erlang console:
erl> :erlang.garbage_collect()

# Check memory breakdown
erl> :erlang.memory()
```

**Slow startup**

```bash
# Increase startup probe timeout
kubectl patch deployment prismatic -p \
  '{"spec":{"template":{"spec":{"containers":[{"name":"prismatic","startupProbe":{"failureThreshold":60}}]}}}}'

# Check startup logs
docker logs --since 10m <container-id> | grep startup
```

## Image Size Analysis

### Layer Breakdown

```bash
# Build with BuildKit to view layer sizes
DOCKER_BUILDKIT=1 docker build \
  --progress=plain \
  -f Dockerfile.production \
  .

# After build, inspect layers
docker image history prismatic:prod
```

**Typical layer sizes**:

```
Stage 1 (dependencies):    150-200 MB (deps/)
Stage 2 (frontend):        50-80 MB (node_modules, static/)
Stage 4 (compile):         600-800 MB (intermediate _build/)
Stage 5 (runtime):         400-450 MB (final image)
```

### Size Optimization Tips

```bash
# 1. Build with --build-arg RUNTIME_IMAGE=alpine:latest for <250MB
DOCKER_BUILDKIT=1 docker build \
  --build-arg RUNTIME_IMAGE=alpine:latest \
  -f Dockerfile.production \
  .

# 2. Use distroless (no shell, minimal attack surface)
# Build custom base from distroless Debian
# Result: ~350MB

# 3. Skip promo site (remove COPY from stage 2b)
# Result: ~420MB (saves ~30MB)

# 4. Minimize agent definitions (remove .aiad/agents in final copy)
# Result: ~445MB (saves ~5MB)
```

## CI/CD Integration

### GitLab CI Example

```yaml
build_image:
  image: docker:latest
  services:
    - docker:dind
  script:
    - docker build 
        --build-arg VERSION=${CI_COMMIT_TAG:-${CI_COMMIT_SHORT_SHA}}
        --build-arg GIT_COMMIT=${CI_COMMIT_SHA}
        --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ')
        -f Dockerfile.production
        -t ${CI_REGISTRY_IMAGE}:${CI_COMMIT_REF_SLUG}
        -t ${CI_REGISTRY_IMAGE}:latest
        .
    - docker login -u $CI_REGISTRY_USER -p $CI_REGISTRY_PASSWORD $CI_REGISTRY
    - docker push ${CI_REGISTRY_IMAGE}:${CI_COMMIT_REF_SLUG}
    - docker push ${CI_REGISTRY_IMAGE}:latest

scan_image:
  image: aquasec/trivy:latest
  script:
    - trivy image --severity HIGH,CRITICAL ${CI_REGISTRY_IMAGE}:${CI_COMMIT_REF_SLUG}
  allow_failure: true
```

---

**Built with precision. Deployed with confidence. Monitored with excellence.**

*Dockerfile.production v1.0.0 | Multi-stage | BuildKit optimized | Kubernetes ready | 2026-05-30*
