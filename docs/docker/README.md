# Docker & Container Deployment - Prismatic Platform

> **Complete Production Deployment Guide** | **Version**: 1.0.0 | **Status**: Production Ready

## 📚 Documentation Structure

This directory contains comprehensive Docker/container guidance for Prismatic Platform:

### Core Documentation

1. **[DOCKERFILE.PRODUCTION.GUIDE.md](DOCKERFILE.PRODUCTION.GUIDE.md)** - Complete Dockerfile specification
   - Build architecture (5-stage pipeline)
   - Build commands & optimization
   - Runtime configuration
   - Kubernetes integration with manifests
   - Docker Compose examples
   - Security hardening techniques
   - Performance optimization
   - Troubleshooting guide

2. **[HEALTH-CHECKS.md](HEALTH-CHECKS.md)** - Health check configuration
   - Four health check endpoints (`/health`, `/health/live`, `/health/ready`, `/health/startup`)
   - Kubernetes probe configuration
   - Docker Compose health checks
   - Prometheus metrics integration
   - Alert rules & monitoring

3. **[BUILD-VALIDATION.sh](BUILD-VALIDATION.sh)** - Build validation script
   - Automated validation of Dockerfile output
   - Security checks (non-root, EXLA removal)
   - Image size analysis
   - Vulnerability scanning (Trivy integration)
   - Kubernetes compatibility verification

### Dockerfile Variants

- **`Dockerfile.production`** (RECOMMENDED) - Full production-grade Dockerfile
  - Multi-stage build with cache optimization
  - BuildKit cache mounts for fast incremental builds
  - Non-root execution, read-only filesystem support
  - Comprehensive health checks
  - Complete OCI labels for tracking

- **`Dockerfile`** (Legacy) - Original build file
- **`Dockerfile.prod`** (Legacy) - Alternative production build
- **`Dockerfile.dev`** - Development build (test/debug only)

## 🚀 Quick Start

### Build Production Image

```bash
# With BuildKit (RECOMMENDED for performance)
DOCKER_BUILDKIT=1 docker build \
  -f Dockerfile.production \
  -t prismatic:prod \
  .

# With version metadata (for CI/CD)
DOCKER_BUILDKIT=1 docker build \
  --build-arg VERSION=v1.0.0 \
  --build-arg GIT_COMMIT=$(git rev-parse HEAD) \
  --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ') \
  -f Dockerfile.production \
  -t prismatic:prod \
  .
```

### Run with Docker

```bash
# Basic run
docker run -p 8080:8080 \
  -e DATABASE_URL="ecto://user:password@db/prismatic" \
  -e SECRET_KEY_BASE="***REMOVED***-min-64-chars" \
  prismatic:prod

# With read-only filesystem
docker run --read-only \
  -v /tmp \
  -v /var/tmp \
  -p 8080:8080 \
  -e DATABASE_URL="ecto://user:password@db/prismatic" \
  -e SECRET_KEY_BASE="***REMOVED***-min-64-chars" \
  prismatic:prod
```

### Deploy to Kubernetes

```bash
# Create secrets
kubectl create secret generic prismatic-secrets \
  --from-literal=database-url='ecto://user:password@postgres/prismatic_prod' \
  --from-literal=secret-key-base='***REMOVED***-here' \
  -n production

# Apply deployment
kubectl apply -f deployment.yaml -n production

# View status
kubectl rollout status deployment/prismatic -n production
```

### Deploy with Docker Compose

```bash
# Start services
docker-compose -f docker-compose.production.yml up -d

# View logs
docker-compose -f docker-compose.production.yml logs -f prismatic

# Stop services
docker-compose -f docker-compose.production.yml down
```

## 📊 Image Specifications

| Aspect | Value | Notes |
|--------|-------|-------|
| **Base Image** | Debian Trixie | GLIBC 2.38+ for KuzuDB NIF compatibility |
| **Final Size** | ~450MB | Target <500MB (multi-stage optimization) |
| **Build Time (first)** | ~8-10 min | Clean cache, full compilation |
| **Build Time (incremental)** | ~30-60 sec | Code changes only, cached deps |
| **Startup Time** | <10 sec | With health checks, migrations |
| **Non-root User** | uid 1000 | prismatic:prismatic |
| **Health Checks** | 4 endpoints | Live, ready, startup, full report |
| **Signal Handling** | tini init | Proper SIGTERM/SIGKILL handling |
| **Read-only FS** | Supported | With /tmp, /var/tmp mounts |

## 🔒 Security Features

### Container Runtime Security

```bash
# Run with security options
docker run \
  --security-opt=no-new-privileges \
  --cap-drop=ALL \
  --read-only \
  -v /tmp \
  -v /var/tmp \
  prismatic:prod
```

### Kubernetes Security Context

```yaml
securityContext:
  allowPrivilegeEscalation: false
  runAsNonRoot: true
  runAsUser: 1000
  capabilities:
    drop: ["ALL"]
  readOnlyRootFilesystem: true
```

### Image Scanning

```bash
# Trivy vulnerability scan
trivy image prismatic:prod

# Snyk scan
snyk container test prismatic:prod

# SBOM generation
docker sbom prismatic:prod
```

## 🏥 Health Checks

### Four Endpoints

| Endpoint | Purpose | Timeout | Use Case |
|----------|---------|---------|----------|
| `/health` | Full report | 5s | Detailed monitoring |
| `/health/live` | Liveness | 5s | K8s liveness probe |
| `/health/ready` | Readiness | 5s | K8s readiness probe |
| `/health/startup` | Startup | 5s | K8s startup probe |

### Example Health Check

```bash
curl -s http://localhost:8080/health/ready | jq .
```

Response:
```json
{
  "status": "ok",
  "database": "connected",
  "redis": "connected",
  "memory_healthy": true,
  "disk_healthy": true
}
```

## ⚙️ Configuration

### Required Environment Variables

```bash
# PostgreSQL connection (REQUIRED)
DATABASE_URL=ecto://user:password@localhost/prismatic_prod

# Secret key (REQUIRED, generate with: mix phx.gen.secret)
SECRET_KEY_BASE=base64-encoded-min-64-chars
```

### Common Configuration

```bash
# Application
PORT=8080
PHX_SERVER=true

# Database
DATABASE_POOL_SIZE=10
ECTO_IPV6=true

# Logging
LOG_LEVEL=info

# BEAM VM
ERL_SCHEDULERS=4  # Auto-detect CPU count
ERL_MAX_PROCESSES=1048576
```

### Advanced Configuration

See [DOCKERFILE.PRODUCTION.GUIDE.md](DOCKERFILE.PRODUCTION.GUIDE.md#runtime-configuration) for complete environment variable reference.

## 📈 Performance Optimization

### BuildKit Cache Mounts

Three cache mounts enable 30-60 second incremental builds:

```bash
--mount=type=cache,id=mix-cache-prod,target=/root/.mix
--mount=type=cache,id=hex-cache-prod,target=/root/.hex
--mount=type=cache,id=npm-cache-prod,target=/root/.npm
--mount=type=cache,id=build-prod,target=/app/_build
```

### Layer Caching Strategy

1. **Base image** (rarely changes)
2. **Mix dependencies** (changes when mix.lock updates)
3. **Config files** (changes with feature updates)
4. **Application source** (changes frequently)
5. **Frontend assets** (changes with UI updates)

### Asset Pre-compression

Final image includes pre-compressed assets (gzip + brotli) for faster HTTP delivery.

## 🐳 Docker Compose Examples

### Development-like Production

See [DOCKERFILE.PRODUCTION.GUIDE.md#docker-compose-examples](DOCKERFILE.PRODUCTION.GUIDE.md#docker-compose-examples) for:
- Basic compose setup
- Services (PostgreSQL, Redis)
- Health checks
- Volume management

### Docker Swarm Production

See [DOCKERFILE.PRODUCTION.GUIDE.md#docker-compose-examples](DOCKERFILE.PRODUCTION.GUIDE.md#docker-compose-examples) for:
- Secrets management
- Replicas & updates
- Resource limits
- Network policies

## ☸️ Kubernetes Deployment

### Quick Start

```bash
# Create secret
kubectl create secret generic prismatic-secrets \
  --from-literal=database-url='...' \
  --from-literal=secret-key-base='...'

# Create deployment
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic
spec:
  replicas: 3
  selector:
    matchLabels:
      app: prismatic
  template:
    metadata:
      labels:
        app: prismatic
    spec:
      containers:
      - name: prismatic
        image: prismatic:prod
        ports:
        - containerPort: 8080
        env:
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: database-url
        - name: SECRET_KEY_BASE
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: secret-key-base
        livenessProbe:
          httpGet:
            path: /health/live
            port: 8080
          initialDelaySeconds: 60
          periodSeconds: 15
        readinessProbe:
          httpGet:
            path: /health/ready
            port: 8080
          initialDelaySeconds: 30
          periodSeconds: 5
EOF
```

For complete Kubernetes manifests, see [DOCKERFILE.PRODUCTION.GUIDE.md#kubernetes-integration](DOCKERFILE.PRODUCTION.GUIDE.md#kubernetes-integration).

## ✅ Validation

### Automated Validation Script

```bash
# Validate image meets all requirements
./BUILD-VALIDATION.sh prismatic:prod

# Output:
# ✓ Image size acceptable
# ✓ Non-root user
# ✓ EXLA/XLA not in release
# ✓ All essential files present
# ✓ Health check configured
```

### Manual Validation

```bash
# Image size
docker image inspect prismatic:prod | jq '.Size'

# User
docker inspect prismatic:prod --format='{{.Config.User}}'

# Entrypoint
docker inspect prismatic:prod --format='{{.Config.Entrypoint}}'

# Health check
docker inspect prismatic:prod --format='{{.Config.Healthcheck}}'
```

## 🐛 Troubleshooting

### Build Failures

**EXLA library in release**
```bash
# Should not find EXLA
docker run --rm prismatic:prod find /app -path '*/lib/exla-*'

# If found, rebuild with:
DOCKER_BUILDKIT=1 docker build --no-cache -f Dockerfile.production .
```

**npm resolution issues**
```bash
# Build with full output
DOCKER_BUILDKIT=1 docker build \
  --progress=plain \
  -f Dockerfile.production \
  . 2>&1 | grep -i npm
```

### Runtime Issues

**Container exits immediately**
```bash
# Check logs
docker logs <container-id>

# Common issue: DATABASE_URL not set
docker run -e DATABASE_URL="..." prismatic:prod
```

**Health check failing**
```bash
# Test manually
docker exec <container> curl http://localhost:8080/health/live

# Check application logs
docker logs -f <container> | grep health
```

**Slow startup**
```bash
# Increase startup probe timeout
kubectl patch deployment prismatic -p \
  '{"spec":{"template":{"spec":{"containers":[{"name":"prismatic","startupProbe":{"failureThreshold":60}}]}}}}'
```

## 📝 Build Checklist

Before deploying to production:

- [ ] Image builds successfully with `DOCKER_BUILDKIT=1`
- [ ] `BUILD-VALIDATION.sh` passes all critical checks
- [ ] Image size <500MB
- [ ] No EXLA/XLA libraries in final image
- [ ] Non-root user (uid 1000)
- [ ] Health checks respond correctly
- [ ] Vulnerability scan passes (no critical CVEs)
- [ ] OCI labels present
- [ ] Database connectivity verified
- [ ] Read-only filesystem supported (optional)
- [ ] Kubernetes manifests tested
- [ ] Graceful shutdown tested (30s timeout)

## 🔗 Related Documentation

- [Kubernetes Deployment](./DOCKERFILE.PRODUCTION.GUIDE.md#kubernetes-integration)
- [Health Check Configuration](./HEALTH-CHECKS.md)
- [Environment Variables Reference](./DOCKERFILE.PRODUCTION.GUIDE.md#runtime-configuration)
- [Security Hardening](./DOCKERFILE.PRODUCTION.GUIDE.md#security-hardening)
- [Performance Tuning](./DOCKERFILE.PRODUCTION.GUIDE.md#performance-optimization)
- [CI/CD Integration](./DOCKERFILE.PRODUCTION.GUIDE.md#cicd-integration)

## 📞 Support

For issues or questions:

1. Check [troubleshooting section](#-troubleshooting)
2. Review [DOCKERFILE.PRODUCTION.GUIDE.md](DOCKERFILE.PRODUCTION.GUIDE.md)
3. Run `BUILD-VALIDATION.sh` to diagnose issues
4. Check application logs: `docker logs <container>`
5. Test health endpoints: `curl http://localhost:8080/health`

---

**Built with precision. Deployed with confidence. Monitored with excellence.**

*Prismatic Platform Docker Documentation v1.0.0 | 2026-05-30*
