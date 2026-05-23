# MCP Deployment Guide - Production Deployment & Configuration

**Version**: 2.0.0  
**Last Updated**: 2026-05-23  
**Coverage**: Complete production deployment for all MCP components  

---

## Overview

This guide provides comprehensive instructions for deploying the Prismatic Platform MCP system to production environments. The deployment supports multiple architectures from single-node setups to distributed cloud-native deployments.

**Deployment Models**:
- 🏠 **Single Node** - Development and small-scale production
- 🔗 **Multi-Node** - High-availability production  
- ☁️ **Cloud Native** - Kubernetes and container platforms
- 🌍 **Distributed** - Multi-region deployments

**Key Features**:
- Zero-downtime deployments
- Blue-green deployment support
- Health check integration
- Automatic rollback capabilities
- Comprehensive monitoring

---

## Prerequisites

### System Requirements

#### Minimum Production Requirements
- **CPU**: 4 cores (8+ recommended)
- **Memory**: 8GB RAM (16GB+ recommended)  
- **Storage**: 100GB SSD (500GB+ recommended)
- **Network**: 1Gbps network interface

#### Software Dependencies
- **Elixir**: 1.16+ 
- **Erlang/OTP**: 26+
- **PostgreSQL**: 14+ (for persistent storage)
- **Redis**: 7+ (for distributed coordination)
- **Docker**: 24+ (for containerized deployment)

#### Platform Dependencies
```bash
# Verify Elixir/OTP versions
elixir --version
# Expected: Elixir 1.16.3 (compiled with Erlang/OTP 26)

# Verify PostgreSQL
psql --version
# Expected: psql (PostgreSQL) 14.x+

# Verify Redis
redis-cli --version
# Expected: redis-cli 7.x+
```

### Network Configuration

#### Required Ports
| Service | Port | Protocol | Description |
|---------|------|----------|-------------|
| **HTTP API** | 4000 | TCP | Main Phoenix application |
| **MCP stdio** | N/A | stdio | Direct process communication |
| **WebSocket** | 4000 | TCP/WS | Real-time coordination |
| **Health Check** | 4000 | TCP | Health monitoring |
| **PostgreSQL** | 5432 | TCP | Database connections |
| **Redis** | 6379 | TCP | Distributed coordination |

#### Firewall Configuration
```bash
# Allow HTTP/WebSocket traffic
sudo ufw allow 4000/tcp

# Allow database connections (internal only)
sudo ufw allow from 10.0.0.0/8 to any port 5432
sudo ufw allow from 10.0.0.0/8 to any port 6379

# Allow health checks
sudo ufw allow from 10.0.0.0/8 to any port 4000
```

---

## Single Node Deployment

### Quick Production Setup

```bash
# 1. Clone repository
git clone https://github.com/korczis/prismatic-platform.git
cd prismatic-platform

# 2. Environment setup
cp config/prod.secret.exs.example config/prod.secret.exs
edit config/prod.secret.exs  # Configure secrets

# 3. Install dependencies
mix deps.get --only prod
MIX_ENV=prod mix compile

# 4. Database setup
MIX_ENV=prod mix ecto.create
MIX_ENV=prod mix ecto.migrate

# 5. Asset compilation
MIX_ENV=prod mix assets.deploy

# 6. Release build
MIX_ENV=prod mix release

# 7. Start production server
_build/prod/rel/prismatic/bin/prismatic start
```

### Production Configuration

#### Environment Variables
```bash
# config/prod.secret.exs
import Config

config :prismatic,
  # Database configuration
  database_url: System.get_env("DATABASE_URL"),
  
  # Redis configuration (for distributed features)
  redis_url: System.get_env("REDIS_URL"),
  
  # MCP-specific configuration
  mcp_enabled: true,
  mcp_port: String.to_integer(System.get_env("MCP_PORT") || "3333"),
  
  # Security
  secret_key_base: System.get_env("SECRET_KEY_BASE"),
  
  # Monitoring
  telemetry_enabled: true,
  health_check_enabled: true

config :prismatic_mcp,
  # Worker pool configuration
  foundation_worker_pool_size: 20,
  legacy_worker_pool_size: 10,
  claude_worker_pool_size: 15,
  
  # Cache configuration
  cache_ttl_foundation: :timer.minutes(5),
  cache_ttl_agents: :timer.minutes(5),
  cache_max_size_mb: 200,
  
  # Performance tuning
  max_concurrent_tools: 100,
  tool_timeout_ms: 60_000,
  
  # Security
  auth_enabled: true,
  auth_token_ttl: :timer.hours(24),
  
  # Rate limiting
  rate_limit_enabled: true,
  rate_limit_requests_per_minute: 1000

config :prismatic_web, PrismaticWeb.Endpoint,
  # Network configuration
  http: [
    port: String.to_integer(System.get_env("PORT") || "4000"),
    transport_options: [socket_opts: [:inet6]]
  ],
  
  # SSL configuration (production)
  https: [
    port: String.to_integer(System.get_env("HTTPS_PORT") || "4443"),
    cipher_suite: :strong,
    keyfile: System.get_env("SSL_KEY_PATH"),
    certfile: System.get_env("SSL_CERT_PATH")
  ],
  
  # Production settings
  cache_static_manifest: "priv/static/cache_manifest.json",
  check_origin: false,
  
  # MCP endpoint configuration
  mcp_enabled: true,
  mcp_path: "/api/mcp"
```

### Systemd Service Configuration

Create `/etc/systemd/system/prismatic.service`:

```ini
[Unit]
Description=Prismatic Platform MCP Server
After=network.target postgresql.service redis.service
Wants=postgresql.service redis.service

[Service]
Type=exec
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic
Environment=MIX_ENV=prod
Environment=PORT=4000
Environment=MCP_PORT=3333
EnvironmentFile=/opt/prismatic/.env
ExecStart=/opt/prismatic/_build/prod/rel/prismatic/bin/prismatic start
ExecReload=/bin/kill -HUP $MAINPID
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic
KillMode=mixed
TimeoutStopSec=30

# Security settings
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ReadWritePaths=/opt/prismatic/tmp /opt/prismatic/logs

[Install]
WantedBy=multi-user.target
```

Enable and start service:
```bash
sudo systemctl enable prismatic
sudo systemctl start prismatic
sudo systemctl status prismatic
```

---

## Multi-Node Deployment

### Distributed Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Load Balancer │────│   Node 1        │    │   Node 2        │
│   (nginx/HAProxy)│    │   (Primary)     │    │   (Secondary)   │
└─────────────────┘    └─────────────────┘    └─────────────────┘
                                │                        │
                       ┌─────────────────┐    ┌─────────────────┐
                       │   PostgreSQL    │────│   Redis Cluster │
                       │   (Primary)     │    │   (Coordination) │
                       └─────────────────┘    └─────────────────┘
```

### Node Configuration

#### Primary Node (node1.domain.com)
```bash
# Set node name and cookie for clustering
export RELEASE_NODE=prismatic@node1.domain.com
export RELEASE_COOKIE=your_secret_cookie_here

# Enable distributed features
export ENABLE_CLUSTERING=true
export PRIMARY_NODE=true

# PostgreSQL configuration
export DATABASE_URL="postgresql://user:pass@db.domain.com/prismatic_prod"

# Redis configuration for coordination
export REDIS_URL="redis://redis.domain.com:6379/0"
```

#### Secondary Node (node2.domain.com)  
```bash
# Set node name and cookie for clustering
export RELEASE_NODE=prismatic@node2.domain.com
export RELEASE_COOKIE=your_secret_cookie_here

# Enable distributed features
export ENABLE_CLUSTERING=true
export PRIMARY_NODE=false
export PRIMARY_NODE_HOST=prismatic@node1.domain.com

# Share database and Redis
export DATABASE_URL="postgresql://user:pass@db.domain.com/prismatic_prod"
export REDIS_URL="redis://redis.domain.com:6379/0"
```

#### Load Balancer Configuration (nginx)

```nginx
# /etc/nginx/sites-available/prismatic-mcp
upstream prismatic_backend {
    least_conn;
    server node1.domain.com:4000 weight=3 max_fails=3 fail_timeout=30s;
    server node2.domain.com:4000 weight=2 max_fails=3 fail_timeout=30s;
    
    # Health check
    health_check uri=/api/mcp/health interval=30s passes=2 fails=3;
}

upstream prismatic_mcp {
    least_conn;
    server node1.domain.com:3333 weight=3 max_fails=3 fail_timeout=30s;
    server node2.domain.com:3333 weight=2 max_fails=3 fail_timeout=30s;
}

server {
    listen 80;
    listen 443 ssl http2;
    server_name mcp.yourdomain.com;
    
    # SSL configuration
    ssl_certificate /etc/ssl/certs/prismatic.crt;
    ssl_certificate_key /etc/ssl/private/prismatic.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE+AESGCM:ECDHE+AES256:ECDHE+AES128:!aNULL:!MD5:!DSS;
    
    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    
    # Main application
    location / {
        proxy_pass http://prismatic_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # WebSocket support
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        
        # Timeouts
        proxy_read_timeout 60s;
        proxy_send_timeout 60s;
    }
    
    # MCP HTTP API
    location /api/mcp {
        proxy_pass http://prismatic_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # Longer timeout for MCP operations
        proxy_read_timeout 120s;
        proxy_send_timeout 120s;
        
        # Request buffering
        proxy_buffering off;
        proxy_request_buffering off;
    }
    
    # Health checks
    location /health {
        proxy_pass http://prismatic_backend/api/mcp/health;
        access_log off;
    }
    
    # Rate limiting
    location /api/ {
        limit_req zone=api burst=20 nodelay;
        proxy_pass http://prismatic_backend;
    }
}

# Rate limiting configuration
http {
    limit_req_zone $binary_remote_addr zone=api:10m rate=100r/m;
}
```

### Database Clustering

#### PostgreSQL Primary-Standby Setup

**Primary Database Configuration** (`postgresql.conf`):
```ini
# Connection settings
listen_addresses = '*'
port = 5432
max_connections = 100

# Replication settings
wal_level = replica
max_wal_senders = 3
max_replication_slots = 3
hot_standby = on

# Performance settings
shared_buffers = 2GB
effective_cache_size = 6GB
maintenance_work_mem = 512MB
random_page_cost = 1.1
```

**Standby Database Configuration**:
```ini
# Same as primary, plus:
hot_standby = on
primary_conninfo = 'host=db-primary.domain.com port=5432 user=replicator'
restore_command = 'cp /var/lib/postgresql/archive/%f %p'
```

#### Redis Cluster Configuration

```bash
# Redis cluster setup (3 master + 3 slave configuration)
redis-cli --cluster create \
  redis1.domain.com:6379 \
  redis2.domain.com:6379 \
  redis3.domain.com:6379 \
  redis4.domain.com:6379 \
  redis5.domain.com:6379 \
  redis6.domain.com:6379 \
  --cluster-replicas 1
```

---

## Cloud Native Deployment

### Docker Configuration

#### Dockerfile
```dockerfile
# Multi-stage build for production
FROM elixir:1.16-alpine AS builder

# Install build dependencies
RUN apk add --no-cache \
    git \
    build-base \
    nodejs \
    npm

# Set environment
ENV MIX_ENV=prod

# Create app directory
WORKDIR /app

# Copy dependency files
COPY mix.exs mix.lock ./
COPY config config

# Install dependencies
RUN mix local.hex --force && \
    mix local.rebar --force && \
    mix deps.get --only $MIX_ENV

# Copy source code
COPY . .

# Compile assets and application
RUN mix assets.deploy && \
    mix compile && \
    mix release

# Production image
FROM alpine:3.18 AS runner

# Install runtime dependencies
RUN apk add --no-cache \
    openssl \
    ncurses-libs \
    libgcc \
    libstdc++

# Create app user
RUN addgroup -g 1000 -S prismatic && \
    adduser -u 1000 -S prismatic -G prismatic

# Set up app directory
WORKDIR /app
USER prismatic

# Copy release from builder stage
COPY --from=builder --chown=prismatic:prismatic /app/_build/prod/rel/prismatic ./

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD ["/app/bin/prismatic", "rpc", "Prismatic.HealthCheck.docker_health_check()"]

# Expose ports
EXPOSE 4000 3333

# Default command
CMD ["/app/bin/prismatic", "start"]
```

#### Docker Compose Configuration

```yaml
# docker-compose.prod.yml
version: '3.8'

services:
  prismatic:
    build: 
      context: .
      target: runner
    image: prismatic-platform:latest
    container_name: prismatic-app
    restart: unless-stopped
    ports:
      - "4000:4000"
      - "3333:3333"
    environment:
      - MIX_ENV=prod
      - PORT=4000
      - MCP_PORT=3333
      - DATABASE_URL=postgresql://postgres:${DB_PASSWORD}@db:5432/prismatic_prod
      - REDIS_URL=redis://redis:6379/0
      - SECRET_KEY_BASE=${SECRET_KEY_BASE}
      - RELEASE_COOKIE=${RELEASE_COOKIE}
    env_file:
      - .env.prod
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
    healthcheck:
      test: ["CMD", "/app/bin/prismatic", "rpc", "Prismatic.HealthCheck.docker_health_check()"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 10s
    volumes:
      - prismatic-logs:/app/logs
      - prismatic-tmp:/app/tmp
    networks:
      - prismatic-network

  db:
    image: postgres:15-alpine
    container_name: prismatic-db
    restart: unless-stopped
    environment:
      - POSTGRES_DB=prismatic_prod
      - POSTGRES_USER=postgres
      - POSTGRES_PASSWORD=${DB_PASSWORD}
    volumes:
      - db-data:/var/lib/postgresql/data
      - ./scripts/init-db.sql:/docker-entrypoint-initdb.d/init.sql
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - prismatic-network

  redis:
    image: redis:7-alpine
    container_name: prismatic-redis
    restart: unless-stopped
    command: redis-server --appendonly yes
    volumes:
      - redis-data:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 3s
      retries: 3
    networks:
      - prismatic-network

  nginx:
    image: nginx:alpine
    container_name: prismatic-nginx
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/nginx.conf:ro
      - ./nginx/ssl:/etc/nginx/ssl:ro
      - nginx-logs:/var/log/nginx
    depends_on:
      - prismatic
    networks:
      - prismatic-network

volumes:
  db-data:
    driver: local
  redis-data:
    driver: local
  prismatic-logs:
    driver: local
  prismatic-tmp:
    driver: local
  nginx-logs:
    driver: local

networks:
  prismatic-network:
    driver: bridge
```

### Kubernetes Deployment

#### Namespace and ConfigMap
```yaml
# k8s/namespace.yml
apiVersion: v1
kind: Namespace
metadata:
  name: prismatic-mcp
  labels:
    name: prismatic-mcp

---
# k8s/configmap.yml
apiVersion: v1
kind: ConfigMap
metadata:
  name: prismatic-config
  namespace: prismatic-mcp
data:
  MIX_ENV: "prod"
  PORT: "4000"
  MCP_PORT: "3333"
  ENABLE_CLUSTERING: "true"
  PHX_SERVER: "true"
```

#### Secrets
```yaml
# k8s/secrets.yml
apiVersion: v1
kind: Secret
metadata:
  name: prismatic-secrets
  namespace: prismatic-mcp
type: Opaque
data:
  # Base64 encoded values
  DATABASE_URL: <base64-encoded-database-url>
  REDIS_URL: <base64-encoded-redis-url>
  SECRET_KEY_BASE: <base64-encoded-secret-key>
  RELEASE_COOKIE: <base64-encoded-release-cookie>
```

#### Deployment
```yaml
# k8s/deployment.yml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic-app
  namespace: prismatic-mcp
  labels:
    app: prismatic
    component: app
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
      component: app
  template:
    metadata:
      labels:
        app: prismatic
        component: app
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        fsGroup: 1000
      containers:
      - name: prismatic
        image: prismatic-platform:latest
        imagePullPolicy: Always
        ports:
        - containerPort: 4000
          name: http
          protocol: TCP
        - containerPort: 3333
          name: mcp
          protocol: TCP
        envFrom:
        - configMapRef:
            name: prismatic-config
        - secretRef:
            name: prismatic-secrets
        env:
        - name: RELEASE_NODE
          valueFrom:
            fieldRef:
              fieldPath: status.podIP
        resources:
          requests:
            memory: "1Gi"
            cpu: "500m"
          limits:
            memory: "2Gi"
            cpu: "1000m"
        livenessProbe:
          httpGet:
            path: /api/mcp/health
            port: 4000
          initialDelaySeconds: 60
          periodSeconds: 30
          timeoutSeconds: 5
          failureThreshold: 3
        readinessProbe:
          httpGet:
            path: /api/mcp/health
            port: 4000
          initialDelaySeconds: 10
          periodSeconds: 10
          timeoutSeconds: 5
          failureThreshold: 3
        volumeMounts:
        - name: tmp-volume
          mountPath: /app/tmp
        - name: logs-volume
          mountPath: /app/logs
      volumes:
      - name: tmp-volume
        emptyDir: {}
      - name: logs-volume
        emptyDir: {}
      nodeSelector:
        node-type: application
      tolerations:
      - key: "node.kubernetes.io/unreachable"
        operator: "Exists"
        effect: "NoExecute"
        tolerationSeconds: 300
```

#### Service and Ingress
```yaml
# k8s/service.yml
apiVersion: v1
kind: Service
metadata:
  name: prismatic-service
  namespace: prismatic-mcp
  labels:
    app: prismatic
spec:
  type: ClusterIP
  selector:
    app: prismatic
    component: app
  ports:
  - name: http
    port: 80
    targetPort: 4000
    protocol: TCP
  - name: mcp
    port: 3333
    targetPort: 3333
    protocol: TCP

---
# k8s/ingress.yml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: prismatic-ingress
  namespace: prismatic-mcp
  annotations:
    kubernetes.io/ingress.class: nginx
    cert-manager.io/cluster-issuer: letsencrypt-prod
    nginx.ingress.kubernetes.io/rate-limit: "100"
    nginx.ingress.kubernetes.io/rate-limit-window: "1m"
    nginx.ingress.kubernetes.io/proxy-body-size: "10m"
    nginx.ingress.kubernetes.io/proxy-read-timeout: "120"
spec:
  tls:
  - hosts:
    - mcp.yourdomain.com
    secretName: prismatic-tls
  rules:
  - host: mcp.yourdomain.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: prismatic-service
            port:
              number: 80
```

---

## Monitoring & Health Checks

### Health Check Endpoints

#### Platform Health
```bash
# Basic health check
curl https://mcp.yourdomain.com/api/mcp/health

# Expected response:
{
  "status": "healthy",
  "timestamp": "2026-05-23T15:30:00Z",
  "version": "2.0.0",
  "uptime_seconds": 86400,
  "components": {
    "database": "healthy",
    "cache": "healthy", 
    "pubsub": "healthy",
    "mcp_tools": "healthy"
  }
}
```

#### Detailed Health Check
```bash
# Detailed health information
curl https://mcp.yourdomain.com/api/mcp/health?detailed=true

# Response includes:
{
  "status": "healthy",
  "components": {
    "platform": {
      "memory_usage_mb": 156,
      "process_count": 1247,
      "scheduler_utilization": 15.2
    },
    "mcp": {
      "foundation_tools": 17,
      "active_sessions": 5,
      "cache_hit_ratio": 0.87
    },
    "database": {
      "connection_pool": "healthy",
      "query_avg_time_ms": 12.5
    }
  }
}
```

### Monitoring Integration

#### Prometheus Metrics

Add to `config/prod.exs`:
```elixir
config :prismatic_web, PrismaticWeb.Telemetry,
  metrics: [
    # Platform metrics
    summary("prismatic.mcp.tool.duration",
      unit: {:native, :millisecond},
      tags: [:tool_name, :status]
    ),
    counter("prismatic.mcp.requests.total",
      tags: [:tool_name, :status]
    ),
    gauge("prismatic.mcp.active_sessions.total"),
    
    # Cache metrics
    counter("prismatic.mcp.cache.operations.total",
      tags: [:operation, :cache_name]
    ),
    gauge("prismatic.mcp.cache.hit_ratio",
      tags: [:cache_name]
    ),
    
    # System metrics
    last_value("vm.memory.total", unit: :byte),
    summary("vm.total_run_queue_lengths.total"),
    summary("vm.total_run_queue_lengths.cpu"),
    summary("vm.total_run_queue_lengths.io")
  ]
```

#### Grafana Dashboard

Sample dashboard configuration:
```json
{
  "dashboard": {
    "title": "Prismatic MCP Platform",
    "panels": [
      {
        "title": "Request Rate",
        "type": "graph",
        "targets": [
          {
            "expr": "rate(prismatic_mcp_requests_total[5m])",
            "legendFormat": "{{tool_name}}"
          }
        ]
      },
      {
        "title": "Response Time",
        "type": "graph", 
        "targets": [
          {
            "expr": "histogram_quantile(0.95, prismatic_mcp_tool_duration)",
            "legendFormat": "95th percentile"
          }
        ]
      },
      {
        "title": "Cache Hit Ratio",
        "type": "stat",
        "targets": [
          {
            "expr": "prismatic_mcp_cache_hit_ratio",
            "legendFormat": "{{cache_name}}"
          }
        ]
      }
    ]
  }
}
```

---

## Security Configuration

### SSL/TLS Setup

#### Certificate Management
```bash
# Using Let's Encrypt with certbot
sudo certbot certonly --nginx \
  -d mcp.yourdomain.com \
  -d api.yourdomain.com

# Automatic renewal
sudo crontab -e
# Add: 0 2 * * 1 certbot renew --quiet --deploy-hook "systemctl reload nginx"
```

#### Security Headers Configuration

Add to nginx configuration:
```nginx
# Security headers
add_header X-Frame-Options "SAMEORIGIN" always;
add_header X-Content-Type-Options "nosniff" always;
add_header X-XSS-Protection "1; mode=block" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
add_header Content-Security-Policy "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline';" always;

# Hide server information
server_tokens off;
```

### Authentication Configuration

#### JWT Token Configuration
```elixir
# config/prod.exs
config :prismatic_mcp, :auth,
  # Token settings
  jwt_secret: System.get_env("JWT_SECRET"),
  jwt_algorithm: "HS256",
  token_ttl: :timer.hours(24),
  refresh_token_ttl: :timer.days(7),
  
  # Rate limiting
  max_login_attempts: 5,
  lockout_duration: :timer.minutes(15),
  
  # Password requirements
  min_password_length: 12,
  require_special_chars: true,
  require_numbers: true
```

---

## Backup & Recovery

### Database Backup
```bash
#!/bin/bash
# scripts/backup-database.sh

DB_NAME="prismatic_prod"
BACKUP_DIR="/opt/backups/database"
DATE=$(date +%Y%m%d_%H%M%S)

# Create backup directory
mkdir -p $BACKUP_DIR

# Perform backup
pg_dump $DB_NAME | gzip > "$BACKUP_DIR/prismatic_${DATE}.sql.gz"

# Cleanup old backups (keep 30 days)
find $BACKUP_DIR -name "prismatic_*.sql.gz" -mtime +30 -delete

# Upload to S3 (optional)
# aws s3 cp "$BACKUP_DIR/prismatic_${DATE}.sql.gz" s3://your-backup-bucket/
```

### Configuration Backup
```bash
#!/bin/bash
# scripts/backup-config.sh

CONFIG_BACKUP="/opt/backups/config/$(date +%Y%m%d_%H%M%S)"
mkdir -p $CONFIG_BACKUP

# Backup configuration files
cp -r /opt/prismatic/config $CONFIG_BACKUP/
cp /opt/prismatic/.env $CONFIG_BACKUP/
cp /etc/systemd/system/prismatic.service $CONFIG_BACKUP/
cp /etc/nginx/sites-available/prismatic-mcp $CONFIG_BACKUP/

# Create archive
tar czf "$CONFIG_BACKUP.tar.gz" -C $(dirname $CONFIG_BACKUP) $(basename $CONFIG_BACKUP)
rm -rf $CONFIG_BACKUP
```

### Disaster Recovery

#### Recovery Procedure
1. **Restore Database**:
   ```bash
   # Stop application
   sudo systemctl stop prismatic
   
   # Restore database
   gunzip -c /opt/backups/database/prismatic_YYYYMMDD_HHMMSS.sql.gz | psql prismatic_prod
   
   # Run migrations if needed
   MIX_ENV=prod mix ecto.migrate
   
   # Restart application
   sudo systemctl start prismatic
   ```

2. **Restore Configuration**:
   ```bash
   # Extract configuration backup
   tar xzf /opt/backups/config/YYYYMMDD_HHMMSS.tar.gz
   
   # Restore files
   cp -r YYYYMMDD_HHMMSS/config/* /opt/prismatic/config/
   cp YYYYMMDD_HHMMSS/.env /opt/prismatic/
   ```

---

## Troubleshooting

### Common Deployment Issues

#### Service Won't Start
```bash
# Check service status
sudo systemctl status prismatic

# Check logs
sudo journalctl -u prismatic -f

# Common issues:
# 1. Port already in use
sudo netstat -tulpn | grep :4000

# 2. Database connection failed
sudo -u prismatic psql $DATABASE_URL

# 3. Permission issues
sudo chown -R prismatic:prismatic /opt/prismatic
```

#### Performance Issues
```bash
# Check resource usage
htop
free -h
df -h

# Check database performance
sudo -u postgres psql -c "
  SELECT query, mean_exec_time, calls 
  FROM pg_stat_statements 
  ORDER BY mean_exec_time DESC 
  LIMIT 10;"

# Check MCP tool performance
curl https://mcp.yourdomain.com/api/mcp/metrics
```

#### Connection Issues
```bash
# Test network connectivity
curl -v https://mcp.yourdomain.com/api/mcp/health

# Check firewall
sudo ufw status
sudo iptables -L

# Test database connectivity
telnet db.yourdomain.com 5432

# Test Redis connectivity
redis-cli -h redis.yourdomain.com ping
```

---

*Complete MCP Deployment Guide | Version 2.0.0*  
*Production-ready deployment | Multi-node support | Cloud-native architecture*