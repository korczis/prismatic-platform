# Prismatic Storage - Production Deployment Guide

This guide provides comprehensive instructions for deploying Prismatic Storage to production environments.

## Table of Contents

- [Prerequisites](#prerequisites)
- [Architecture Overview](#architecture-overview)
- [Deployment Options](#deployment-options)
- [Docker Deployment](#docker-deployment)
- [Kubernetes Deployment](#kubernetes-deployment)
- [Configuration Management](#configuration-management)
- [Security Considerations](#security-considerations)
- [Monitoring and Observability](#monitoring-and-observability)
- [Backup and Recovery](#backup-and-recovery)
- [Performance Tuning](#performance-tuning)
- [Troubleshooting](#troubleshooting)
- [Maintenance](#maintenance)

## Prerequisites

### System Requirements

**Minimum Requirements:**
- CPU: 2 cores
- RAM: 4GB
- Storage: 20GB SSD
- Network: 1Gbps

**Recommended for Production:**
- CPU: 4+ cores
- RAM: 8GB+
- Storage: 100GB+ NVMe SSD
- Network: 10Gbps

### Software Dependencies

- **Elixir**: 1.15+
- **Erlang/OTP**: 26+
- **PostgreSQL**: 14+
- **Redis**: 6+
- **Meilisearch**: 1.5+
- **KuzuDB**: 0.1+
- **Docker**: 20.10+ (for containerized deployment)
- **Kubernetes**: 1.25+ (for Kubernetes deployment)

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                     Load Balancer                          │
└─────────────────────┬───────────────────────────────────────┘
                      │
┌─────────────────────┴───────────────────────────────────────┐
│                Prismatic Web Nodes                         │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐        │
│  │   Node 1    │  │   Node 2    │  │   Node 3    │        │
│  │  Web + API  │  │  Web + API  │  │  Web + API  │        │
│  └─────────────┘  └─────────────┘  └─────────────┘        │
└─────────────────────┬───────────────────────────────────────┘
                      │
┌─────────────────────┴───────────────────────────────────────┐
│                Storage Layer                                │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐        │
│  │ PostgreSQL  │  │    Redis    │  │ Meilisearch │        │
│  │   Cluster   │  │   Cluster   │  │   Cluster   │        │
│  └─────────────┘  └─────────────┘  └─────────────┘        │
│                                                             │
│  ┌─────────────┐  ┌─────────────┐                         │
│  │   KuzuDB    │  │  Monitoring │                         │
│  │   Cluster   │  │    Stack    │                         │
│  └─────────────┘  └─────────────┘                         │
└─────────────────────────────────────────────────────────────┘
```

## Deployment Options

### 1. Docker Compose (Simple Deployment)

Best for: Development, staging, small production workloads

### 2. Kubernetes (Scalable Deployment)

Best for: Large production workloads, high availability requirements

### 3. Cloud Managed Services

Best for: Reduced operational overhead, cloud-native deployments

## Docker Deployment

### Production Docker Compose Setup

Create a production-ready `docker-compose.prod.yml`:

```yaml
version: '3.8'

services:
  prismatic-web:
    image: prismatic/web:latest
    deploy:
      replicas: 3
      resources:
        limits:
          cpus: '1'
          memory: 1G
        reservations:
          cpus: '0.5'
          memory: 512M
    environment:
      - MIX_ENV=prod
      - SECRET_KEY_BASE=${SECRET_KEY_BASE}
      - DATABASE_URL=${DATABASE_URL}
      - REDIS_URL=${REDIS_URL}
      - MEILISEARCH_URL=${MEILISEARCH_URL}
      - KUZU_URL=${KUZU_URL}
    ports:
      - "80:4000"
    depends_on:
      - postgres
      - redis
      - meilisearch
      - kuzu
    networks:
      - prismatic-network
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:4000/api/health"]
      interval: 30s
      timeout: 10s
      retries: 3

  postgres:
    image: postgres:15
    environment:
      - POSTGRES_DB=prismatic_prod
      - POSTGRES_USER=${POSTGRES_USER}
      - POSTGRES_PASSWORD=${POSTGRES_PASSWORD}
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./init.sql:/docker-entrypoint-initdb.d/init.sql:ro
    ports:
      - "5432:5432"
    networks:
      - prismatic-network
    restart: unless-stopped
    command: >
      postgres
      -c max_connections=200
      -c shared_buffers=256MB
      -c effective_cache_size=1GB
      -c maintenance_work_mem=64MB
      -c checkpoint_completion_target=0.9
      -c wal_buffers=16MB
      -c default_statistics_target=100

  redis:
    image: redis:7-alpine
    command: >
      redis-server
      --maxmemory 512mb
      --maxmemory-policy allkeys-lru
      --save 900 1
      --save 300 10
      --save 60 10000
    volumes:
      - redis_data:/data
    ports:
      - "6379:6379"
    networks:
      - prismatic-network
    restart: unless-stopped

  meilisearch:
    image: getmeili/meilisearch:v1.5
    environment:
      - MEILI_MASTER_KEY=${MEILI_MASTER_KEY}
      - MEILI_ENV=production
    volumes:
      - meilisearch_data:/meili_data
    ports:
      - "7700:7700"
    networks:
      - prismatic-network
    restart: unless-stopped

  kuzu:
    image: kuzudb/kuzu:latest
    volumes:
      - kuzu_data:/kuzu/database
    ports:
      - "8000:8000"
    networks:
      - prismatic-network
    restart: unless-stopped

  nginx:
    image: nginx:alpine
    ports:
      - "443:443"
      - "80:80"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf:ro
      - ./ssl:/etc/nginx/ssl:ro
    depends_on:
      - prismatic-web
    networks:
      - prismatic-network
    restart: unless-stopped

  prometheus:
    image: prom/prometheus:latest
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - prometheus_data:/prometheus
    networks:
      - prismatic-network
    restart: unless-stopped

  grafana:
    image: grafana/grafana:latest
    ports:
      - "3000:3000"
    environment:
      - GF_SECURITY_ADMIN_PASSWORD=${GRAFANA_PASSWORD}
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/dashboards:/etc/grafana/provisioning/dashboards:ro
      - ./grafana/datasources:/etc/grafana/provisioning/datasources:ro
    networks:
      - prismatic-network
    restart: unless-stopped

volumes:
  postgres_data:
  redis_data:
  meilisearch_data:
  kuzu_data:
  prometheus_data:
  grafana_data:

networks:
  prismatic-network:
    driver: bridge
```

### Environment Configuration

Create `.env.prod`:

```bash
# Application
SECRET_KEY_BASE=your-very-long-secret-key-base-here
MIX_ENV=prod

# Database
DATABASE_URL=postgres://prismatic:password@postgres:5432/prismatic_prod
POSTGRES_USER=prismatic
POSTGRES_PASSWORD=secure-password-here

# Redis
REDIS_URL=redis://redis:6379/0

# Meilisearch
MEILISEARCH_URL=http://meilisearch:7700
MEILI_MASTER_KEY=your-meilisearch-master-key

# KuzuDB
KUZU_URL=http://kuzu:8000

# Monitoring
GRAFANA_PASSWORD=secure-grafana-password
```

### Build Production Image

Create `Dockerfile.prod`:

```dockerfile
# Multi-stage build
FROM hexpm/elixir:1.15.7-erlang-26.1.2-alpine-3.18.4 AS builder

# Install system dependencies
RUN apk add --no-cache build-base git nodejs npm

# Set working directory
WORKDIR /app

# Install Elixir dependencies
COPY mix.exs mix.lock ./
COPY apps/ ./apps/
COPY config/ ./config/
RUN mix local.hex --force && \
    mix local.rebar --force && \
    mix deps.get --only prod

# Install Node.js dependencies and build assets
WORKDIR /app/apps/prismatic_web
RUN cd assets && npm install && npm run deploy
RUN mix phx.digest

# Build release
WORKDIR /app
RUN MIX_ENV=prod mix compile
RUN MIX_ENV=prod mix release

# Production image
FROM alpine:3.18.4

# Install runtime dependencies
RUN apk add --no-cache openssl ncurses-libs libstdc++

# Create app user
RUN addgroup -g 1001 -S prismatic && \
    adduser -S -D -H -u 1001 -h /opt/app -s /bin/sh -G prismatic prismatic

# Set working directory
WORKDIR /opt/app

# Copy release from builder
COPY --from=builder --chown=prismatic:prismatic /app/_build/prod/rel/prismatic ./

# Set user
USER prismatic

# Expose port
EXPOSE 4000

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD ["/opt/app/bin/prismatic", "rpc", "1 + 1"]

# Start command
CMD ["/opt/app/bin/prismatic", "start"]
```

Build and deploy:

```bash
# Build production image
docker build -f Dockerfile.prod -t prismatic/web:latest .

# Deploy with Docker Compose
docker-compose -f docker-compose.prod.yml up -d

# Check status
docker-compose -f docker-compose.prod.yml ps

# View logs
docker-compose -f docker-compose.prod.yml logs -f prismatic-web
```

## Kubernetes Deployment

### Namespace Setup

```yaml
# namespace.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: prismatic
  labels:
    name: prismatic
```

### ConfigMap and Secrets

```yaml
# configmap.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: prismatic-config
  namespace: prismatic
data:
  MIX_ENV: "prod"
  DATABASE_URL: "postgres://prismatic:password@postgres:5432/prismatic_prod"
  REDIS_URL: "redis://redis:6379/0"
  MEILISEARCH_URL: "http://meilisearch:7700"
  KUZU_URL: "http://kuzu:8000"

---
apiVersion: v1
kind: Secret
metadata:
  name: prismatic-secrets
  namespace: prismatic
type: Opaque
data:
  SECRET_KEY_BASE: <base64-encoded-secret>
  POSTGRES_PASSWORD: <base64-encoded-password>
  MEILI_MASTER_KEY: <base64-encoded-key>
```

### Application Deployment

```yaml
# prismatic-web.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic-web
  namespace: prismatic
spec:
  replicas: 3
  selector:
    matchLabels:
      app: prismatic-web
  template:
    metadata:
      labels:
        app: prismatic-web
    spec:
      containers:
      - name: prismatic-web
        image: prismatic/web:latest
        ports:
        - containerPort: 4000
        envFrom:
        - configMapRef:
            name: prismatic-config
        - secretRef:
            name: prismatic-secrets
        resources:
          requests:
            memory: "512Mi"
            cpu: "250m"
          limits:
            memory: "1Gi"
            cpu: "500m"
        livenessProbe:
          httpGet:
            path: /api/health
            port: 4000
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /api/health
            port: 4000
          initialDelaySeconds: 5
          periodSeconds: 5

---
apiVersion: v1
kind: Service
metadata:
  name: prismatic-web-service
  namespace: prismatic
spec:
  selector:
    app: prismatic-web
  ports:
  - protocol: TCP
    port: 80
    targetPort: 4000
  type: ClusterIP

---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: prismatic-ingress
  namespace: prismatic
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  tls:
  - hosts:
    - prismatic.yourdomain.com
    secretName: prismatic-tls
  rules:
  - host: prismatic.yourdomain.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: prismatic-web-service
            port:
              number: 80
```

### Database Deployment

```yaml
# postgres.yaml
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: postgres
  namespace: prismatic
spec:
  serviceName: postgres
  replicas: 1
  selector:
    matchLabels:
      app: postgres
  template:
    metadata:
      labels:
        app: postgres
    spec:
      containers:
      - name: postgres
        image: postgres:15
        env:
        - name: POSTGRES_DB
          value: prismatic_prod
        - name: POSTGRES_USER
          value: prismatic
        - name: POSTGRES_PASSWORD
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: POSTGRES_PASSWORD
        ports:
        - containerPort: 5432
        volumeMounts:
        - name: postgres-storage
          mountPath: /var/lib/postgresql/data
        resources:
          requests:
            memory: "1Gi"
            cpu: "500m"
          limits:
            memory: "2Gi"
            cpu: "1000m"
  volumeClaimTemplates:
  - metadata:
      name: postgres-storage
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 20Gi

---
apiVersion: v1
kind: Service
metadata:
  name: postgres
  namespace: prismatic
spec:
  selector:
    app: postgres
  ports:
  - port: 5432
    targetPort: 5432
  clusterIP: None
```

### Deploy to Kubernetes

```bash
# Apply configurations
kubectl apply -f namespace.yaml
kubectl apply -f configmap.yaml
kubectl apply -f postgres.yaml
kubectl apply -f redis.yaml
kubectl apply -f meilisearch.yaml
kubectl apply -f kuzu.yaml
kubectl apply -f prismatic-web.yaml

# Check deployment status
kubectl get pods -n prismatic
kubectl get services -n prismatic
kubectl get ingress -n prismatic

# View logs
kubectl logs -f deployment/prismatic-web -n prismatic

# Scale application
kubectl scale deployment prismatic-web --replicas=5 -n prismatic
```

## Configuration Management

### Production Configuration

Create `config/prod.exs`:

```elixir
import Config

# Database configuration
config :prismatic, Prismatic.Repo,
  url: System.get_env("DATABASE_URL"),
  pool_size: String.to_integer(System.get_env("DATABASE_POOL_SIZE") || "10"),
  socket_options: [:inet6]

# Web endpoint configuration
config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: System.get_env("HOST"), port: String.to_integer(System.get_env("PORT") || "80")],
  http: [
    port: String.to_integer(System.get_env("PORT") || "4000"),
    transport_options: [socket_opts: [:inet6]]
  ],
  cache_static_manifest: "priv/static/cache_manifest.json",
  check_origin: [
    "https://prismatic.yourdomain.com",
    "https://*.yourdomain.com"
  ]

# Adapter configurations
config :prismatic_storage,
  adapters: [
    ets_cache: {PrismaticStorageEts, []},
    postgres_db: {PrismaticStorageEcto, [repo: Prismatic.Repo]},
    meilisearch: {PrismaticStorageMeilisearch, [
      url: System.get_env("MEILISEARCH_URL"),
      api_key: System.get_env("MEILI_MASTER_KEY")
    ]},
    kuzu_graph: {PrismaticStorageKuzudb, [
      url: System.get_env("KUZU_URL")
    ]},
    redis_cache: {PrismaticStorageRedis, [
      url: System.get_env("REDIS_URL")
    ]}
  ]

# Telemetry and monitoring
config :prismatic_web, PrismaticWeb.Telemetry,
  reporters: [
    {TelemetryMetricsPrometheus, [port: 9568]},
    {PrismaticWeb.Telemetry.StatsD, []}
  ]

# Logging
config :logger,
  level: :info,
  backends: [:console, {LoggerJSON, :json}]

config :logger, :json,
  metadata: [:request_id, :user_id, :adapter, :operation]

# SSL Configuration
config :prismatic_web, PrismaticWeb.Endpoint,
  force_ssl: [rewrite_on: [:x_forwarded_proto]],
  https: [
    port: 443,
    cipher_suite: :strong,
    keyfile: System.get_env("SSL_KEY_PATH"),
    certfile: System.get_env("SSL_CERT_PATH"),
    otp_app: :prismatic_web
  ]
```

### Runtime Configuration

Create `config/runtime.exs`:

```elixir
import Config

if config_env() == :prod do
  database_url =
    System.get_env("DATABASE_URL") ||
    raise """
    environment variable DATABASE_URL is missing.
    For example: ecto://USER:PASS@HOST/DATABASE
    """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :prismatic, Prismatic.Repo,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    socket_options: maybe_ipv6

  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
    raise """
    environment variable SECRET_KEY_BASE is missing.
    You can generate one by calling: mix phx.gen.secret
    """

  host = System.get_env("PHX_HOST") || "example.com"
  port = String.to_integer(System.get_env("PORT") || "4000")

  config :prismatic_web, PrismaticWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: port
    ],
    secret_key_base: secret_key_base
end
```

## Security Considerations

### 1. Network Security

```yaml
# Network policies for Kubernetes
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: prismatic-network-policy
  namespace: prismatic
spec:
  podSelector:
    matchLabels:
      app: prismatic-web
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
      port: 4000
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: postgres
    ports:
    - protocol: TCP
      port: 5432
  - to:
    - podSelector:
        matchLabels:
          app: redis
    ports:
    - protocol: TCP
      port: 6379
```

### 2. RBAC Configuration

```yaml
# rbac.yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: prismatic-sa
  namespace: prismatic

---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: prismatic-role
  namespace: prismatic
rules:
- apiGroups: [""]
  resources: ["pods", "services", "configmaps"]
  verbs: ["get", "list", "watch"]

---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: prismatic-rolebinding
  namespace: prismatic
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: prismatic-role
subjects:
- kind: ServiceAccount
  name: prismatic-sa
  namespace: prismatic
```

### 3. Security Best Practices

- **Use secrets management**: Store sensitive data in Kubernetes secrets or external secret management systems
- **Enable TLS**: Use TLS/SSL for all communications
- **Regular updates**: Keep all dependencies and base images updated
- **Principle of least privilege**: Grant minimal required permissions
- **Network segmentation**: Use network policies to restrict traffic
- **Image scanning**: Scan container images for vulnerabilities
- **Runtime security**: Monitor containers for suspicious activity

## Monitoring and Observability

### Prometheus Metrics

The application automatically exposes metrics on `/metrics` endpoint:

- HTTP request metrics
- Database connection pool metrics
- Storage operation metrics
- Custom business metrics

### Grafana Dashboards

Create comprehensive dashboards for:

1. **Application Overview**
   - Request rate, latency, error rate
   - Active connections
   - Memory and CPU usage

2. **Storage Metrics**
   - Operations per second by adapter
   - Response times by adapter
   - Error rates by adapter

3. **Infrastructure Metrics**
   - Database performance
   - Redis performance
   - Meilisearch performance
   - KuzuDB performance

### Alerting Rules

```yaml
# prometheus-alerts.yaml
groups:
- name: prismatic.rules
  rules:
  - alert: PrismaticHighErrorRate
    expr: rate(http_requests_total{status=~"5.."}[5m]) > 0.1
    for: 2m
    labels:
      severity: warning
    annotations:
      summary: High error rate detected

  - alert: PrismaticDatabaseDown
    expr: up{job="postgres"} == 0
    for: 1m
    labels:
      severity: critical
    annotations:
      summary: PostgreSQL database is down

  - alert: PrismaticHighLatency
    expr: histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m])) > 1
    for: 5m
    labels:
      severity: warning
    annotations:
      summary: High latency detected
```

## Backup and Recovery

### Database Backup

```bash
#!/bin/bash
# backup-db.sh

BACKUP_DIR="/backups"
DATE=$(date +%Y%m%d_%H%M%S)
DB_NAME="prismatic_prod"

# Create backup
kubectl exec -n prismatic postgres-0 -- pg_dump -U prismatic $DB_NAME | gzip > $BACKUP_DIR/prismatic_$DATE.sql.gz

# Rotate old backups (keep last 30 days)
find $BACKUP_DIR -name "prismatic_*.sql.gz" -mtime +30 -delete

# Upload to cloud storage (optional)
aws s3 cp $BACKUP_DIR/prismatic_$DATE.sql.gz s3://your-backup-bucket/
```

### Data Recovery

```bash
#!/bin/bash
# restore-db.sh

BACKUP_FILE=$1
DB_NAME="prismatic_prod"

if [ -z "$BACKUP_FILE" ]; then
    echo "Usage: $0 <backup_file>"
    exit 1
fi

# Restore database
gunzip -c $BACKUP_FILE | kubectl exec -i -n prismatic postgres-0 -- psql -U prismatic $DB_NAME
```

### Disaster Recovery Plan

1. **Regular Backups**
   - Database: Daily automated backups
   - File storage: Continuous replication
   - Configuration: Version controlled

2. **Recovery Procedures**
   - RTO (Recovery Time Objective): 30 minutes
   - RPO (Recovery Point Objective): 1 hour
   - Documented step-by-step procedures
   - Regular DR testing

3. **Backup Verification**
   - Automated backup testing
   - Monthly recovery drills
   - Backup integrity checks

## Performance Tuning

### Application-Level Optimizations

```elixir
# config/prod.exs
config :prismatic_web, PrismaticWeb.Endpoint,
  # Enable gzip compression
  compress: true,

  # Configure connection pool
  http: [
    port: 4000,
    compress: true,
    protocol_options: [
      max_request_line_length: 8192,
      max_header_value_length: 8192
    ]
  ]

# Database optimizations
config :prismatic, Prismatic.Repo,
  pool_size: 20,
  queue_target: 5000,
  queue_interval: 10_000,
  parameters: [
    plan_cache_mode: "force_custom_plan"
  ]
```

### Database Tuning

```sql
-- PostgreSQL configuration optimizations
-- postgresql.conf

# Memory settings
shared_buffers = 256MB
effective_cache_size = 1GB
maintenance_work_mem = 64MB
work_mem = 4MB

# Checkpoint settings
checkpoint_completion_target = 0.9
wal_buffers = 16MB
default_statistics_target = 100

# Connection settings
max_connections = 200

# Logging
log_statement = 'mod'
log_min_duration_statement = 1000
```

### Redis Optimization

```conf
# redis.conf
maxmemory 512mb
maxmemory-policy allkeys-lru
timeout 300
tcp-keepalive 60
save 900 1
save 300 10
save 60 10000
```

## Troubleshooting

### Common Issues

#### Application Won't Start

```bash
# Check logs
kubectl logs -f deployment/prismatic-web -n prismatic

# Common causes:
# 1. Missing environment variables
# 2. Database connection issues
# 3. Port conflicts
# 4. Memory limits

# Debug steps:
kubectl describe pod <pod-name> -n prismatic
kubectl get events -n prismatic
```

#### Database Connection Issues

```bash
# Test database connectivity
kubectl exec -it -n prismatic postgres-0 -- psql -U prismatic -d prismatic_prod

# Check connection pool
# Monitor connection metrics in Grafana
# Review database logs
```

#### High Memory Usage

```bash
# Check memory usage
kubectl top pods -n prismatic

# Investigate memory leaks
# Review application logs for OOM errors
# Adjust memory limits if necessary
```

### Debug Commands

```bash
# Application debugging
kubectl exec -it deployment/prismatic-web -n prismatic -- /opt/app/bin/prismatic remote

# Database debugging
kubectl port-forward -n prismatic postgres-0 5432:5432
psql -h localhost -U prismatic -d prismatic_prod

# Redis debugging
kubectl port-forward -n prismatic redis-0 6379:6379
redis-cli -h localhost

# View resource usage
kubectl top nodes
kubectl top pods -n prismatic
```

## Maintenance

### Regular Maintenance Tasks

#### Weekly Tasks
- Review monitoring dashboards
- Check backup integrity
- Review security alerts
- Update documentation

#### Monthly Tasks
- Update dependencies
- Review performance metrics
- Conduct disaster recovery testing
- Security audit

#### Quarterly Tasks
- Capacity planning review
- Performance testing
- Architecture review
- Cost optimization

### Update Procedures

#### Application Updates

```bash
# Rolling update strategy
kubectl set image deployment/prismatic-web prismatic-web=prismatic/web:v2.0.0 -n prismatic

# Monitor rollout
kubectl rollout status deployment/prismatic-web -n prismatic

# Rollback if necessary
kubectl rollout undo deployment/prismatic-web -n prismatic
```

#### Database Migration

```bash
# Run migrations during maintenance window
kubectl exec -it deployment/prismatic-web -n prismatic -- /opt/app/bin/prismatic eval "Prismatic.Release.migrate"

# Verify migration success
kubectl logs deployment/prismatic-web -n prismatic | grep migration
```

### Health Checks

```bash
#!/bin/bash
# health-check.sh

echo "Checking Prismatic Storage health..."

# Application health
curl -f http://prismatic.yourdomain.com/api/health || echo "Application health check failed"

# Database health
kubectl exec -n prismatic postgres-0 -- pg_isready -U prismatic || echo "Database health check failed"

# Redis health
kubectl exec -n prismatic redis-0 -- redis-cli ping || echo "Redis health check failed"

# Meilisearch health
curl -f http://meilisearch.yourdomain.com/health || echo "Meilisearch health check failed"

echo "Health check complete"
```

---

This deployment guide provides comprehensive instructions for deploying Prismatic Storage to production environments. Follow these guidelines to ensure a secure, scalable, and maintainable deployment.

For additional support, refer to the troubleshooting section or contact the development team.