# Docker Production Quick Reference Card

**Prismatic Platform | Dockerfile.production | 2026-05-30**

---

## Build Commands

```bash
# Basic build (BuildKit required)
export DOCKER_BUILDKIT=1
docker build -f Dockerfile.production -t prismatic:prod .

# With metadata
docker build -f Dockerfile.production \
  --build-arg VERSION=v1.0.0 \
  --build-arg GIT_COMMIT=$(git rev-parse HEAD) \
  --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ') \
  -t prismatic:prod .

# Multi-architecture (requires buildx)
docker buildx build -f Dockerfile.production \
  --platform linux/amd64,linux/arm64 \
  -t prismatic:prod --push .

# No cache (force rebuild)
docker build -f Dockerfile.production --no-cache -t prismatic:prod .
```

---

## Run Commands

```bash
# Minimal (Docker)
docker run -p 8080:8080 \
  -e DATABASE_URL="ecto://user:pass@localhost/db" \
  -e SECRET_KEY_BASE="***REMOVED***" \
  prismatic:prod

# With health checks
docker run -p 8080:8080 \
  --health-cmd="curl -f http://localhost:8080/health/live" \
  --health-interval=15s \
  -e DATABASE_URL="..." \
  -e SECRET_KEY_BASE="..." \
  prismatic:prod

# Read-only filesystem
docker run -p 8080:8080 \
  --read-only -v /tmp -v /var/tmp \
  -e DATABASE_URL="..." \
  -e SECRET_KEY_BASE="..." \
  prismatic:prod

# With Docker Secrets
echo "secret_value" | docker secret create db_password -
docker run -p 8080:8080 \
  --secret db_password \
  -e DATABASE_URL="ecto://$(cat /run/secrets/db_password)@localhost/db" \
  prismatic:prod
```

---

## Docker Compose

```yaml
version: '3.8'
services:
  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_DB: prismatic
      POSTGRES_PASSWORD: postgres
    volumes:
      - postgres_data:/var/lib/postgresql/data

  redis:
    image: redis:7-alpine

  app:
    image: prismatic:prod
    ports:
      - "8080:8080"
    environment:
      DATABASE_URL: ecto://postgres:postgres@db/prismatic
      SECRET_KEY_BASE: change-me-in-production
      REDIS_URL: redis://redis:6379/0
    depends_on:
      - db
      - redis
    healthcheck:
      test: curl -f http://localhost:8080/health/live
      interval: 15s
      timeout: 5s
      retries: 3

volumes:
  postgres_data:
```

**Run**: `docker-compose up`

---

## Kubernetes Quick Start

```bash
# 1. Create namespace
kubectl create namespace prismatic

# 2. Create secrets
kubectl create secret generic prismatic-secrets \
  --from-literal=DATABASE_URL="ecto://user:pass@postgres/db" \
  --from-literal=SECRET_KEY_BASE="$(openssl rand -base64 32)" \
  -n prismatic

# 3. Create ConfigMap
kubectl create configmap prismatic-config \
  --from-literal=LOG_LEVEL=info \
  --from-literal=KUZU_ENABLED=false \
  -n prismatic

# 4. Apply deployment + service
kubectl apply -f deployment.yaml -f service.yaml -n prismatic

# 5. Monitor
kubectl rollout status deployment/prismatic -n prismatic
```

---

## Kubernetes Deployment (Minimal)

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic
  namespace: prismatic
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
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        readOnlyRootFilesystem: true
      containers:
      - name: prismatic
        image: prismatic:prod
        ports:
        - containerPort: 8080
        envFrom:
        - configMapRef:
            name: prismatic-config
        env:
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: DATABASE_URL
        - name: SECRET_KEY_BASE
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: SECRET_KEY_BASE
        volumeMounts:
        - name: tmp
          mountPath: /tmp
        - name: var-tmp
          mountPath: /var/tmp
        livenessProbe:
          httpGet:
            path: /health/live
            port: 8080
          initialDelaySeconds: 30
          periodSeconds: 15
        readinessProbe:
          httpGet:
            path: /health/ready
            port: 8080
          initialDelaySeconds: 10
          periodSeconds: 5
      volumes:
      - name: tmp
        emptyDir:
          sizeLimit: 1Gi
      - name: var-tmp
        emptyDir:
          sizeLimit: 1Gi
      terminationGracePeriodSeconds: 45

---
apiVersion: v1
kind: Service
metadata:
  name: prismatic
  namespace: prismatic
spec:
  type: ClusterIP
  selector:
    app: prismatic
  ports:
  - port: 80
    targetPort: 8080
```

---

## Health Checks

```bash
# Liveness (restart if down)
curl http://localhost:8080/health/live

# Readiness (remove from load balancer if unhealthy)
curl http://localhost:8080/health/ready

# Startup (extended init time)
curl http://localhost:8080/health/startup

# Metrics (Prometheus)
curl http://localhost:9090/metrics
```

---

## Environment Variables

| Variable | Required | Default | Purpose |
|----------|----------|---------|---------|
| `DATABASE_URL` | YES | — | PostgreSQL connection |
| `SECRET_KEY_BASE` | YES | — | Phoenix session key |
| `PORT` | NO | 8080 | HTTP listen port |
| `PHX_SERVER` | NO | true | Enable web server |
| `LOG_LEVEL` | NO | info | Log verbosity |
| `REDIS_URL` | NO | — | Redis cache (optional) |
| `ECTO_IPV6` | NO | true | Enable IPv6 |
| `ERL_SCHEDULERS` | NO | auto | BEAM scheduler count |
| `ERL_MAX_PROCESSES` | NO | 1048576 | Process limit |

---

## Docker Image Info

```bash
# View history
docker history prismatic:prod

# Inspect labels
docker inspect prismatic:prod | jq '.[0].Config.Labels'

# Check size
docker images prismatic:prod --format "table {{.Repository}}:{{.Tag}}\t{{.Size}}"

# View layers
docker inspect prismatic:prod | jq '.[0].RootFS.Layers'
```

---

## Common Tasks

```bash
# View logs
docker logs -f <container-id>

# Execute shell
docker exec -it <container-id> /bin/sh

# Copy file from container
docker cp <container-id>:/app/file.txt /tmp/

# Run migration
docker run --rm \
  -e DATABASE_URL="..." \
  prismatic:prod \
  /app/bin/prismatic eval "Prismatic.Release.migrate"

# Test graceful shutdown
docker kill -s TERM <container-id>
```

---

## Kubernetes Tasks

```bash
# Create secret
kubectl create secret generic prismatic-secrets \
  --from-literal=key=value -n prismatic

# Update image
kubectl set image deployment/prismatic \
  prismatic=prismatic:v1.1.0 -n prismatic

# View logs
kubectl logs deployment/prismatic -n prismatic
kubectl logs -f <pod-name> -n prismatic

# Exec shell
kubectl exec -it <pod-name> -n prismatic -- /bin/sh

# Port forward
kubectl port-forward svc/prismatic 8080:80 -n prismatic

# Rollback
kubectl rollout undo deployment/prismatic -n prismatic

# Restart
kubectl rollout restart deployment/prismatic -n prismatic

# Scale
kubectl scale deployment prismatic --replicas=5 -n prismatic
```

---

## Troubleshooting

```bash
# Check pod status
kubectl describe pod <pod-name> -n prismatic

# View events
kubectl get events -n prismatic --sort-by='.lastTimestamp'

# Check health endpoint
kubectl exec <pod-name> -n prismatic -- \
  curl -v http://localhost:8080/health/live

# View environment
kubectl exec <pod-name> -n prismatic -- env | grep DATABASE

# View resource usage
kubectl top pod <pod-name> -n prismatic
kubectl top nodes
```

---

## Performance

| Metric | Value |
|--------|-------|
| **Image size** | ~385 MB |
| **Build time (clean)** | ~8-10 min |
| **Build time (code change)** | ~30-60 sec |
| **Startup time** | ~8-10 sec |
| **Health check response** | <50 ms |
| **Memory at startup** | ~120-150 MB |
| **Memory under load** | ~400-500 MB |

---

## Security Checklist

- [ ] Non-root user (uid 1000): ✅ Enabled
- [ ] Read-only filesystem: ✅ Supported
- [ ] No build tools in image: ✅ Yes
- [ ] Secrets not in image: ✅ Verified
- [ ] tini as PID 1: ✅ Enabled
- [ ] Health checks configured: ✅ 3 probes
- [ ] Graceful shutdown: ✅ 30s timeout

---

## Links

- **Full Guide**: DOCKER_PRODUCTION_GUIDE.md
- **Advanced Ref**: DOCKER_ADVANCED_REFERENCE.md
- **Kubernetes Guide**: docs/kubernetes/KUBERNETES_DEPLOYMENT_GUIDE.md
- **Source**: Dockerfile.production (756 lines)

---

**Print this card. Keep it handy. Reference it often.**

*Prismatic Platform | Production-Grade Docker | 2026-05-30*
