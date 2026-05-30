# Docker Quick Reference - Prismatic Platform

> **One-page cheat sheet** | Copy-paste ready commands | Production tested

## Build Commands

```bash
# Standard build (with BuildKit)
DOCKER_BUILDKIT=1 docker build -f Dockerfile.production -t prismatic:prod .

# With version metadata
DOCKER_BUILDKIT=1 docker build \
  --build-arg VERSION=v1.0.0 \
  --build-arg GIT_COMMIT=$(git rev-parse HEAD) \
  --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ') \
  -f Dockerfile.production -t prismatic:prod .

# No cache (clean build)
DOCKER_BUILDKIT=1 docker build --no-cache -f Dockerfile.production -t prismatic:prod .

# Multi-architecture
docker buildx build --platform linux/amd64,linux/arm64 -f Dockerfile.production .
```

## Docker Run

```bash
# Basic
docker run -p 8080:8080 \
  -e DATABASE_URL="ecto://user:pass@db/prismatic" \
  -e SECRET_KEY_BASE="***REMOVED***" \
  prismatic:prod

# With read-only filesystem (maximum security)
docker run --read-only -v /tmp -v /var/tmp \
  -p 8080:8080 \
  -e DATABASE_URL="ecto://user:pass@db/prismatic" \
  -e SECRET_KEY_BASE="***REMOVED***" \
  prismatic:prod

# With security options
docker run --security-opt=no-new-privileges --cap-drop=ALL \
  -p 8080:8080 \
  -e DATABASE_URL="ecto://user:pass@db/prismatic" \
  -e SECRET_KEY_BASE="***REMOVED***" \
  prismatic:prod
```

## Docker Compose

```bash
# Start services
docker-compose -f docker-compose.production.yml up -d

# View logs
docker-compose -f docker-compose.production.yml logs -f prismatic

# Stop services
docker-compose -f docker-compose.production.yml down

# Database migrations
docker-compose -f docker-compose.production.yml exec prismatic \
  /app/bin/prismatic eval "Prismatic.Release.migrate"
```

## Kubernetes

```bash
# Create secret
kubectl create secret generic prismatic-secrets \
  --from-literal=database-url='ecto://user:pass@db/prismatic' \
  --from-literal=secret-key-base='***REMOVED***' \
  -n production

# Deploy
kubectl apply -f deployment.yaml -n production

# View status
kubectl rollout status deployment/prismatic -n production

# Check health
kubectl exec -it <pod-name> -- curl http://localhost:8080/health/ready

# View logs
kubectl logs -f deployment/prismatic -n production
```

## Environment Variables (Required)

```bash
DATABASE_URL=ecto://user:password@localhost/prismatic_prod
SECRET_KEY_BASE=base64-min-64-chars
```

## Environment Variables (Optional)

```bash
PORT=8080
PHX_SERVER=true
LOG_LEVEL=info
REDIS_URL=redis://localhost:6379
ECTO_IPV6=true
ERL_SCHEDULERS=4
ERL_MAX_PROCESSES=1048576
```

## Health Checks

```bash
# Full report
curl http://localhost:8080/health

# Liveness probe
curl http://localhost:8080/health/live

# Readiness probe
curl http://localhost:8080/health/ready

# Startup probe
curl http://localhost:8080/health/startup

# With jq
curl -s http://localhost:8080/health | jq .
```

## Validation

```bash
# Validate image
./docs/docker/BUILD-VALIDATION.sh prismatic:prod

# Security scan
trivy image prismatic:prod

# Image info
docker inspect prismatic:prod

# Image history
docker history prismatic:prod

# Image size
docker images prismatic:prod --format "{{.Size}}"
```

## Troubleshooting

```bash
# Check logs
docker logs -f <container-id>

# Test endpoint
docker exec <container-id> curl http://localhost:8080/health

# Shell access (if needed)
docker exec -it <container-id> /bin/bash

# Kubernetes logs
kubectl logs -f <pod-name>

# Kubernetes shell
kubectl exec -it <pod-name> -- /bin/bash

# Database migration
docker exec <container-id> \
  /app/bin/prismatic eval "Prismatic.Release.migrate"
```

## Image Details

| Item | Value |
|------|-------|
| **Base Image** | Debian Trixie |
| **Size Target** | <500MB |
| **User** | prismatic (uid 1000) |
| **Port** | 8080 |
| **Init System** | tini |
| **Build Time (first)** | 8-10 min |
| **Build Time (incremental)** | 30-60 sec |
| **Startup Time** | <10 sec |

## Files

| File | Purpose |
|------|---------|
| `Dockerfile.production` | Production Dockerfile (recommended) |
| `docs/docker/README.md` | Overview & quick start |
| `docs/docker/DOCKERFILE.PRODUCTION.GUIDE.md` | Complete guide |
| `docs/docker/HEALTH-CHECKS.md` | Health check reference |
| `docs/docker/BUILD-VALIDATION.sh` | Automated validation |

## Common Issues

**Container exits immediately**
```bash
# Missing environment variables
docker logs <container-id>

# Solution: Add -e DATABASE_URL and -e SECRET_KEY_BASE
```

**Health check failing**
```bash
# Check endpoint manually
curl http://localhost:8080/health/live

# Common: Database not accessible
```

**Build too slow**
```bash
# Ensure BuildKit enabled
DOCKER_BUILDKIT=1 docker build ...

# Check cache
docker buildx du
```

**Image too large**
```bash
# Check size
docker image inspect prismatic:prod | jq '.Size'

# Expected: <500MB
```

---

**See full documentation in `docs/docker/` directory**

*Quick Reference v1.0 | Prismatic Platform | 2026-05-30*
