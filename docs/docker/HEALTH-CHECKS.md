# Health Checks Configuration - Prismatic Platform

> **Status**: Production Ready | **Version**: 1.0.0 | **Integration**: PrismaticHealth Framework

## Health Check Endpoints

Prismatic Platform exposes four standardized health check endpoints for different use cases:

### 1. Complete Health Report (`/health`)

**Purpose**: Full system health assessment with detailed component breakdown

```bash
curl -s http://localhost:8080/health | jq .
```

**Response** (200 OK):

```json
{
  "status": "healthy",
  "timestamp": "2026-05-30T14:32:45.123Z",
  "duration_ms": 487,
  "checks": {
    "memory": {
      "status": "healthy",
      "usage_percent": 45.2,
      "total_mb": 512,
      "used_mb": 231
    },
    "database": {
      "status": "healthy",
      "connection_status": "connected",
      "pool_utilization": 40.0
    },
    "redis": {
      "status": "healthy",
      "response_time_ms": 8.4
    }
  },
  "summary": {
    "total_checks": 5,
    "passed": 5,
    "failed": 0,
    "degraded": 0
  }
}
```

**Status codes**:
- `200 OK` - All systems healthy
- `503 Service Unavailable` - One or more systems unhealthy
- `504 Gateway Timeout` - Health check timeout (>5 seconds)

**Timeout**: 5 seconds (network timeout enforced)

---

### 2. Liveness Probe (`/health/live`)

**Purpose**: Kubernetes liveness probe - minimal dependencies, fast response

```bash
curl -s http://localhost:8080/health/live | jq .
```

**Response** (200 OK):

```json
{
  "status": "ok",
  "timestamp": "2026-05-30T14:32:45.123Z"
}
```

**Characteristics**:
- **No external dependencies** - Does not check database, Redis, etc.
- **Fast response** - Completes in <100ms
- **Purpose**: Detect if process is alive (not crashed)
- **False positive risk**: Low (only fails if process crashed)

**Kubernetes probe config**:

```yaml
livenessProbe:
  httpGet:
    path: /health/live
    port: 8080
    scheme: HTTP
  initialDelaySeconds: 60      # Wait 60s for startup
  periodSeconds: 15            # Check every 15 seconds
  timeoutSeconds: 5            # Fail if no response in 5s
  failureThreshold: 3          # Restart after 3 consecutive failures
```

**When to use**: Default for all Kubernetes deployments

---

### 3. Readiness Probe (`/health/ready`)

**Purpose**: Kubernetes readiness probe - full system check before accepting traffic

```bash
curl -s http://localhost:8080/health/ready | jq .
```

**Response** (200 OK):

```json
{
  "status": "ok",
  "database": "connected",
  "redis": "connected",
  "memory_healthy": true,
  "disk_healthy": true,
  "timestamp": "2026-05-30T14:32:45.123Z"
}
```

**Checks performed**:
- ✓ Database connectivity
- ✓ Redis connectivity (if enabled)
- ✓ Memory usage within limits
- ✓ Disk space available
- ✓ External APIs reachable

**Characteristics**:
- **External dependencies** - Checks database, Redis, external services
- **Moderate response time** - 500ms-2 seconds typical
- **Purpose**: Ensure pod is ready to serve traffic
- **False positive risk**: Medium (database unavailability causes false negatives)

**Kubernetes probe config**:

```yaml
readinessProbe:
  httpGet:
    path: /health/ready
    port: 8080
    scheme: HTTP
  initialDelaySeconds: 30      # Wait 30s before first check
  periodSeconds: 5             # Check every 5 seconds
  timeoutSeconds: 5            # Fail if no response in 5s
  failureThreshold: 1           # Remove from endpoints after 1 failure
  successThreshold: 1           # Re-add to endpoints after 1 success
```

**When to use**: During deployment rollouts, load balancer target selection

---

### 4. Startup Probe (`/health/startup`)

**Purpose**: Kubernetes startup probe - allow extended initialization time

```bash
curl -s http://localhost:8080/health/startup | jq .
```

**Response** (200 OK):

```json
{
  "status": "ok",
  "phase": "initialization",
  "completed_checks": 8,
  "total_checks": 12,
  "timestamp": "2026-05-30T14:32:45.123Z"
}
```

**Checks performed** (during startup):
- ✓ BEAM VM started
- ✓ Application supervision tree initialized
- ✓ Databases available
- ✓ Agent registry loaded (550 agents, ~4.3MB)
- ✓ Schema migrations completed
- ✓ Cache warmed
- ✓ External services reachable

**Characteristics**:
- **Full system initialization** - Waits for all subsystems ready
- **Longer timeout** - Up to 5 minutes typical
- **Purpose**: Allow slow initialization without false restarts
- **False positive risk**: High if initialization truly slow

**Kubernetes probe config**:

```yaml
startupProbe:
  httpGet:
    path: /health/startup
    port: 8080
    scheme: HTTP
  initialDelaySeconds: 0        # Start checking immediately
  periodSeconds: 10             # Check every 10 seconds
  timeoutSeconds: 5             # Fail if no response in 5s
  failureThreshold: 30          # Allow 30 failures = 5 minutes max startup
```

**When to use**: Slow applications, database migrations, large dataset loads

---

## Kubernetes Pod Health Probe Configuration

### Complete Example

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: prismatic
spec:
  containers:
  - name: prismatic
    image: prismatic:prod
    ports:
    - containerPort: 8080
    
    # Liveness: Is process alive?
    livenessProbe:
      httpGet:
        path: /health/live
        port: 8080
      initialDelaySeconds: 60
      periodSeconds: 15
      timeoutSeconds: 5
      failureThreshold: 3
    
    # Readiness: Is service ready for traffic?
    readinessProbe:
      httpGet:
        path: /health/ready
        port: 8080
      initialDelaySeconds: 30
      periodSeconds: 5
      timeoutSeconds: 5
      failureThreshold: 1
    
    # Startup: Is initialization complete?
    startupProbe:
      httpGet:
        path: /health/startup
        port: 8080
      periodSeconds: 10
      timeoutSeconds: 5
      failureThreshold: 30
    
    # Graceful shutdown
    lifecycle:
      preStop:
        exec:
          command: ["/bin/sh", "-c", "sleep 30"]
```

### Deployment with Health Probes

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic
spec:
  replicas: 3
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1         # One extra pod during update
      maxUnavailable: 0   # Never remove working pods
  template:
    spec:
      terminationGracePeriodSeconds: 60
      containers:
      - name: prismatic
        image: registry.example.com/prismatic:v1.0.0
        
        # All three probe types
        livenessProbe:
          httpGet:
            path: /health/live
            port: 8080
          initialDelaySeconds: 60
          periodSeconds: 15
          failureThreshold: 3
        
        readinessProbe:
          httpGet:
            path: /health/ready
            port: 8080
          initialDelaySeconds: 30
          periodSeconds: 5
          failureThreshold: 1
        
        startupProbe:
          httpGet:
            path: /health/startup
            port: 8080
          periodSeconds: 10
          failureThreshold: 30
        
        # Graceful shutdown: drain requests, close connections
        lifecycle:
          preStop:
            exec:
              command: ["/bin/sh", "-c", "sleep 30"]
```

## Docker Compose Health Checks

```yaml
version: '3.8'

services:
  prismatic:
    image: prismatic:prod
    ports:
      - "8080:8080"
    
    # Docker Compose health check
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/health/live"]
      interval: 30s          # Check every 30 seconds
      timeout: 10s           # Fail if no response in 10 seconds
      retries: 3             # Consider unhealthy after 3 failures
      start_period: 60s      # Initial grace period
    
    environment:
      DATABASE_URL: "ecto://user:pass@postgres/db"
      SECRET_KEY_BASE: "..."
    
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy

  postgres:
    image: postgres:15
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U prismatic"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:7
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5
```

## Health Check Configuration

### Environment Variables

```bash
# Health check timeouts
HEALTH_CHECK_TIMEOUT=5000              # Overall timeout (5 seconds)
HEALTH_CHECK_DATABASE_TIMEOUT=2000     # Database check timeout
HEALTH_CHECK_REDIS_TIMEOUT=1000        # Redis check timeout

# Thresholds
MEMORY_WARNING_THRESHOLD=80             # Warn at 80% memory
MEMORY_CRITICAL_THRESHOLD=95            # Critical at 95% memory
DISK_WARNING_THRESHOLD=85               # Warn at 85% disk usage
DISK_CRITICAL_THRESHOLD=95              # Critical at 95% disk usage

# Features
HEALTH_CHECK_DATABASE=true              # Enable/disable checks
HEALTH_CHECK_REDIS=true
HEALTH_CHECK_EXTERNAL_APIS=true
```

### Runtime Configuration

```elixir
# In config/prod.exs
config :prismatic_health,
  # Core settings
  check_timeout: 10_000,
  parallel_checks: true,
  fail_fast: false,
  
  # Checker configuration
  checkers: %{
    memory: %{
      enabled: true,
      warning_threshold: 80.0,
      critical_threshold: 95.0
    },
    disk_space: %{
      enabled: true,
      paths: ["/", "/app", "/tmp"],
      warning_threshold: 85.0,
      critical_threshold: 95.0
    },
    database: %{
      enabled: true,
      timeout: 5_000,
      pool_size_check: true
    },
    redis: %{
      enabled: true,
      host: System.get_env("REDIS_HOST", "localhost"),
      port: String.to_integer(System.get_env("REDIS_PORT", "6379"))
    },
    external_apis: %{
      enabled: true,
      endpoints: [
        %{
          name: "stripe_api",
          url: "https://api.stripe.com/v1/charges",
          expected_status: 200,
          timeout: 5_000
        }
      ]
    }
  }
```

## Monitoring & Alerting

### Prometheus Metrics

Health check metrics are exported to Prometheus:

```bash
# Query health status
curl http://localhost:9090/metrics | grep health

# Example metrics:
prismatic_health_check_duration_ms{checker="memory"} 45.2
prismatic_health_check_status{checker="memory"} 1  # 1=healthy, 0=unhealthy
prismatic_health_memory_usage_percent 45.2
prismatic_health_database_response_time_ms 12.3
```

### Alert Rules (Prometheus)

```yaml
groups:
- name: prismatic-health
  rules:
  
  # Pod not ready
  - alert: PrismaticNotReady
    expr: |
      increase(prismatic_not_ready_duration_seconds[5m]) > 0
    for: 2m
    labels:
      severity: warning
    annotations:
      summary: "Prismatic pod not ready"
      description: "{{ $labels.pod }} has been not ready for 2 minutes"
  
  # High memory
  - alert: PrismaticHighMemory
    expr: |
      prismatic_health_memory_usage_percent > 85
    for: 5m
    labels:
      severity: critical
    annotations:
      summary: "High memory usage"
      description: "Memory at {{ $value }}%"
  
  # Database unhealthy
  - alert: PrismaticDatabaseUnhealthy
    expr: |
      prismatic_health_database_status == 0
    for: 1m
    labels:
      severity: critical
    annotations:
      summary: "Database health check failing"
      description: "Cannot connect to database"
```

## Health Check Endpoints Reference

| Endpoint | Purpose | Dependencies | Timeout | Response Time |
|----------|---------|--------------|---------|---------------|
| `/health` | Complete health report | All (DB, Redis, APIs) | 5s | 500ms-2s |
| `/health/live` | Liveness probe | None | 5s | <100ms |
| `/health/ready` | Readiness probe | DB, Redis (if enabled) | 5s | 500ms-1s |
| `/health/startup` | Startup probe | All systems | 5s | 1s-5s (during startup) |

## Troubleshooting

### Health Check Failing

```bash
# Test each endpoint manually
curl -v http://localhost:8080/health
curl -v http://localhost:8080/health/live
curl -v http://localhost:8080/health/ready
curl -v http://localhost:8080/health/startup

# View detailed logs
docker logs -f <container-id> | grep health

# Check pod events
kubectl describe pod <pod-name>
```

### Database Health Check Failing

```bash
# Verify database connectivity
docker exec <container-id> curl http://localhost:8080/health/ready

# Check database connection from inside container
docker exec <container-id> \
  /app/bin/prismatic remote_console

# In Erlang console:
erl> PrismaticHealth.subsystem_health(:database)
```

### Memory Health Check Triggering False Alarms

```bash
# Force garbage collection
docker exec <container-id> \
  /app/bin/prismatic remote_console

# In console:
erl> :erlang.garbage_collect()
erl> PrismaticHealth.Checkers.Memory.health_check()
```

---

**Health checks ensure reliability. Monitoring ensures visibility. Together, they provide confidence.**

*Prismatic Platform Health Checks v1.0 | 2026-05-30*
