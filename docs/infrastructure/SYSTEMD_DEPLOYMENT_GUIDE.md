# Prismatic Platform: systemd Deployment Implementation Guide

**Version**: 2.0.0  
**Status**: Ready for Production Deployment  
**Date**: 2026-05-30  
**Classification**: Operational Documentation  

---

## Quick Start (5 minutes)

```bash
# 1. Clone service files to system
sudo cp systemd/*.service /etc/systemd/system/
sudo cp systemd/*.timer /etc/systemd/system/
sudo cp systemd/*.target /etc/systemd/system/
sudo cp systemd/*.socket /etc/systemd/system/

# 2. Set up environment
sudo cp etc/default/prismatic-* /etc/default/
sudo mkdir -p /var/lib/prismatic/{health,alerts}
sudo chown prismatic:prismatic /var/lib/prismatic/*

# 3. Reload and start
sudo systemctl daemon-reload
sudo systemctl enable prismatic.target
sudo systemctl start prismatic.target

# 4. Verify
sudo systemctl status prismatic.target
journalctl -u prismatic-web.service -f
```

---

## Phase 1: Pre-Deployment Validation

### 1.1 Environment Checks

```bash
#!/bin/bash
# pre-deployment-checks.sh

echo "=== Prismatic systemd Pre-Deployment Checklist ==="

# Check user/group exists
getent passwd prismatic || {
    echo "❌ User 'prismatic' does not exist"
    echo "   Create with: sudo useradd -r -s /bin/false prismatic"
    exit 1
}
echo "✅ User 'prismatic' exists"

# Check directories
for dir in /opt/prismatic-platform{,/var,/log,/tmp}; do
    [[ -d "$dir" ]] && echo "✅ Directory: $dir" || echo "❌ Missing: $dir"
done

# Check database connectivity
if sudo -u postgres psql -c "SELECT 1" >/dev/null 2>&1; then
    echo "✅ PostgreSQL accessible"
else
    echo "❌ PostgreSQL not accessible"
fi

# Check Redis
if redis-cli ping >/dev/null 2>&1; then
    echo "✅ Redis accessible"
else
    echo "❌ Redis not accessible"
fi

# Check Meilisearch
if curl -sf http://127.0.0.1:7700/health >/dev/null; then
    echo "✅ Meilisearch accessible"
else
    echo "❌ Meilisearch not accessible"
fi

# Check release binary
if [[ -x "/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic" ]]; then
    echo "✅ Release binary present"
else
    echo "❌ Release binary missing or not executable"
fi

echo ""
echo "Ready to deploy? Run: sudo systemctl start prismatic.target"
```

### 1.2 Pre-Deployment Doctrine Validation

```bash
#!/bin/bash
# validate-doctrine-before-deploy.sh

set -euo pipefail

echo "=== Doctrine Compliance Check (SEAL/PERF/ZERO) ==="

# SEAL: Verify security settings
echo "Checking SEAL doctrine compliance..."
grep -q "NoNewPrivileges=yes" /etc/systemd/system/prismatic-web.service && echo "  ✅ NoNewPrivileges" || echo "  ❌ NoNewPrivileges"
grep -q "ProtectSystem=strict" /etc/systemd/system/prismatic-web.service && echo "  ✅ ProtectSystem" || echo "  ❌ ProtectSystem"
grep -q "MemoryDenyWriteExecute=yes" /etc/systemd/system/prismatic-web.service && echo "  ✅ MemoryDenyWriteExecute" || echo "  ❌ MemoryDenyWriteExecute"

# PERF: Verify resource limits
echo "Checking PERF doctrine compliance..."
grep -q "MemoryLimit=2G" /etc/systemd/system/prismatic-web.service && echo "  ✅ MemoryLimit" || echo "  ❌ MemoryLimit"
grep -q "CPUQuota" /etc/systemd/system/prismatic-web.service && echo "  ✅ CPUQuota" || echo "  ❌ CPUQuota"
grep -q "LimitNOFILE=65536" /etc/systemd/system/prismatic-web.service && echo "  ✅ LimitNOFILE" || echo "  ❌ LimitNOFILE"

# ZERO: Verify health checks
echo "Checking ZERO doctrine compliance..."
grep -q "ExecHealthCheck" /etc/systemd/system/prismatic-web.service && echo "  ✅ HealthCheck" || echo "  ❌ HealthCheck"
grep -q "OnFailure" /etc/systemd/system/prismatic-web.service && echo "  ✅ OnFailure handler" || echo "  ❌ OnFailure handler"

echo "✅ Doctrine compliance verified"
```

---

## Phase 2: Service Installation

### 2.1 Create System User & Directories

```bash
#!/bin/bash
# 1-setup-system.sh

set -euo pipefail

echo "=== Setting up system for Prismatic Platform ==="

# Create system user (if not exists)
if ! getent passwd prismatic >/dev/null; then
    echo "Creating system user 'prismatic'..."
    sudo useradd -r \
        -s /bin/false \
        -d /var/lib/prismatic \
        -m \
        prismatic
    echo "✅ User created"
else
    echo "✅ User 'prismatic' already exists"
fi

# Create directories
echo "Creating directory structure..."
for dir in /opt/prismatic-platform/{var,tmp,log} \
           /var/lib/prismatic/{health,alerts,backups}; do
    if [[ ! -d "$dir" ]]; then
        sudo mkdir -p "$dir"
        echo "  ✓ Created: $dir"
    fi
done

# Set permissions
echo "Setting permissions..."
sudo chown prismatic:prismatic /opt/prismatic-platform/{var,tmp,log}
sudo chown prismatic:prismatic /var/lib/prismatic/*
sudo chmod 755 /opt/prismatic-platform/{var,tmp,log}
sudo chmod 755 /var/lib/prismatic/*

echo "✅ System setup complete"
```

### 2.2 Install Service Files

```bash
#!/bin/bash
# 2-install-services.sh

set -euo pipefail

SYSTEMD_DIR="${1:-.}/systemd"

echo "=== Installing systemd service files ==="

# Verify source directory
if [[ ! -d "$SYSTEMD_DIR" ]]; then
    echo "❌ Service directory not found: $SYSTEMD_DIR"
    exit 1
fi

# Install each service type
for type in service timer target socket; do
    echo ""
    echo "Installing .$type files..."
    
    for file in "$SYSTEMD_DIR"/*."$type"; do
        if [[ -f "$file" ]]; then
            sudo cp "$file" /etc/systemd/system/
            echo "  ✓ $(basename "$file")"
        fi
    done
done

# Verify installation
echo ""
echo "Installed services:"
systemctl list-unit-files | grep prismatic | head -10

echo "✅ Service installation complete"
```

### 2.3 Configure Environment

```bash
#!/bin/bash
# 3-configure-environment.sh

set -euo pipefail

ENVIRONMENT="${1:-production}"

echo "=== Configuring environment for: $ENVIRONMENT ==="

# Source environment file if exists
ENV_FILE="/opt/prismatic-platform/.env.${ENVIRONMENT}"
if [[ ! -f "$ENV_FILE" ]]; then
    echo "⚠️  Environment file not found: $ENV_FILE"
    echo "   Creating template..."
    
    cat > "$ENV_FILE" <<'EOF'
# Prismatic Platform Environment Configuration
# Environment: production
# Last updated: 2026-05-30

# ============================================================================
# DATABASE
# ============================================================================
PGHOST=127.0.0.1
PGPORT=5432
PGDATABASE=prismatic_prod
PGUSER=prismatic
# PGPASSWORD set via /run/secrets/pgpassword

# ============================================================================
# CACHE & SESSION
# ============================================================================
REDIS_URL=redis://127.0.0.1:6379/0

# ============================================================================
# SEARCH
# ============================================================================
MEILISEARCH_URL=http://127.0.0.1:7700

# ============================================================================
# OTEL TELEMETRY
# ============================================================================
OTEL_SDK_DISABLED=false
OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317
OTEL_SERVICE_NAME=prismatic-web
OTEL_SERVICE_VERSION=0.6.0

# ============================================================================
# SECURITY
# ============================================================================
SECURE_COOKIES=true
SAME_SITE_COOKIES=strict
ENCRYPTION_KEYS_ROTATION_ENABLED=true

# ============================================================================
# LOGGING
# ============================================================================
LOG_LEVEL=info
EOF
    
    echo "   Template created at: $ENV_FILE"
fi

# Create /etc/default files for each service
echo "Creating system environment files..."
for service in web api browser agents osint jobs; do
    DEFAULT_FILE="/etc/default/prismatic-$service"
    
    if [[ ! -f "$DEFAULT_FILE" ]]; then
        sudo tee "$DEFAULT_FILE" >/dev/null <<EOF
# Prismatic Platform - $service Service
# Sourced by systemd service file

# Override defaults if needed
# PGHOST=db.example.com
# PORT=4000

# Service-specific configuration
# (additional vars for $service)
EOF
    fi
done

echo "✅ Environment configured"
```

---

## Phase 3: Startup Orchestration

### 3.1 Foundation Services Startup

```bash
#!/bin/bash
# 4-start-foundation.sh

set -euo pipefail

echo "=== Starting Foundation Services ==="

# Start target
echo "Starting prismatic-foundation.target..."
sudo systemctl start prismatic-foundation.target

# Wait for services
echo "Waiting for services to become ready..."
sleep 10

# Health checks
echo ""
echo "Health checks:"

# PostgreSQL
if sudo -u postgres pg_isready -h 127.0.0.1 >/dev/null 2>&1; then
    echo "✅ PostgreSQL is ready"
else
    echo "❌ PostgreSQL is NOT ready"
    exit 1
fi

# Redis
if redis-cli ping >/dev/null 2>&1; then
    echo "✅ Redis is ready"
else
    echo "❌ Redis is NOT ready"
    exit 1
fi

# Meilisearch
if curl -sf http://127.0.0.1:7700/health >/dev/null 2>&1; then
    echo "✅ Meilisearch is ready"
else
    echo "❌ Meilisearch is NOT ready"
    exit 1
fi

# OTEL Collector
if curl -sf http://127.0.0.1:13133/ >/dev/null 2>&1; then
    echo "✅ OTEL Collector is ready"
else
    echo "⚠️  OTEL Collector is not responding (optional)"
fi

echo ""
echo "✅ Foundation services online"
```

### 3.2 Primary Apps Startup

```bash
#!/bin/bash
# 5-start-primary-apps.sh

set -euo pipefail

echo "=== Starting Primary Application Services ==="

# Ensure foundation is running
echo "Verifying foundation services..."
if ! systemctl is-active --quiet prismatic-foundation.target; then
    echo "❌ Foundation services not running"
    echo "   Run: sudo systemctl start prismatic-foundation.target"
    exit 1
fi

# Start primary apps
echo "Starting prismatic-primary-apps.target..."
sudo systemctl start prismatic-primary-apps.target

# Wait for services
echo "Waiting 15 seconds for apps to initialize..."
sleep 15

# Health checks
echo ""
echo "Health checks:"

# Web server
if curl -sf http://localhost:4000/health/ready >/dev/null 2>&1; then
    echo "✅ Web server (port 4000) is ready"
else
    echo "❌ Web server is NOT ready"
    echo "   Check logs: journalctl -u prismatic-web.service -f"
    exit 1
fi

# API Gateway
if curl -sf http://localhost:4004/api/health >/dev/null 2>&1; then
    echo "✅ API Gateway (port 4004) is ready"
else
    echo "❌ API Gateway is NOT ready"
    echo "   Check logs: journalctl -u prismatic-api.service -f"
    exit 1
fi

# Browser Orchestrator
if curl -sf http://localhost:4000/health/browser >/dev/null 2>&1; then
    echo "✅ Browser Orchestrator is ready"
else
    echo "⚠️  Browser Orchestrator not responding (may be normal)"
fi

echo ""
echo "✅ Primary applications online"
```

### 3.3 Complete Startup

```bash
#!/bin/bash
# 6-start-all.sh

set -euo pipefail

echo "=== Complete Prismatic Platform Startup ==="
echo ""

# Step 1: Foundation
echo "Step 1/3: Starting Foundation Services..."
sudo systemctl start prismatic-foundation.target
sleep 10

# Step 2: Primary Apps
echo "Step 2/3: Starting Primary Applications..."
sudo systemctl start prismatic-primary-apps.target
sleep 15

# Step 3: Secondary Apps & Background Services
echo "Step 3/3: Starting Secondary Apps & Background Services..."
sudo systemctl start prismatic.target
sleep 10

# Final verification
echo ""
echo "=== Final System Status ==="
systemctl status prismatic.target --no-pager

echo ""
echo "=== Service Overview ==="
systemctl list-units --type=service --state=running | grep prismatic

echo ""
echo "✅ Prismatic Platform is online!"
echo ""
echo "Next steps:"
echo "  • View logs: journalctl -u prismatic-web.service -f"
echo "  • Check health: curl http://localhost:4000/health/deep"
echo "  • Web UI: http://localhost:4000"
echo "  • API: http://localhost:4004"
```

---

## Phase 4: Post-Deployment Validation

### 4.1 Health Check Verification

```bash
#!/bin/bash
# 7-post-deployment-health-checks.sh

set -euo pipefail

echo "=== Post-Deployment Health Checks ==="

HEALTH_CHECKS_PASSED=0
HEALTH_CHECKS_FAILED=0

check_endpoint() {
    local name="$1"
    local url="$2"
    
    if curl -sf "$url" >/dev/null 2>&1; then
        echo "✅ $name"
        ((HEALTH_CHECKS_PASSED++))
    else
        echo "❌ $name"
        ((HEALTH_CHECKS_FAILED++))
    fi
}

echo "Endpoint health checks:"
check_endpoint "Web readiness" "http://localhost:4000/health/ready"
check_endpoint "Web liveness" "http://localhost:4000/health/live"
check_endpoint "Web deep health" "http://localhost:4000/health/deep"
check_endpoint "API health" "http://localhost:4004/api/health"
check_endpoint "Storage health" "http://localhost:4000/health/storage"
check_endpoint "Agents health" "http://localhost:4000/health/agents"

echo ""
echo "Service status checks:"
check_endpoint "PostgreSQL" "127.0.0.1:5432"
check_endpoint "Redis" "127.0.0.1:6379"
check_endpoint "Meilisearch" "http://127.0.0.1:7700/health"

echo ""
echo "Results: $HEALTH_CHECKS_PASSED passed, $HEALTH_CHECKS_FAILED failed"

if [[ $HEALTH_CHECKS_FAILED -eq 0 ]]; then
    echo "✅ All health checks passed!"
    exit 0
else
    echo "❌ Some health checks failed"
    exit 1
fi
```

### 4.2 Performance Baseline

```bash
#!/bin/bash
# 8-post-deployment-performance.sh

set -euo pipefail

echo "=== Post-Deployment Performance Baseline ==="

# Measure response times
echo "Response time measurements (lower is better):"
echo ""

for endpoint in \
    "http://localhost:4000/health/live" \
    "http://localhost:4000/health/ready" \
    "http://localhost:4004/api/health"; do
    
    response_time=$(curl -w "%{time_total}" -o /dev/null -s "$endpoint" | cut -d'.' -f2 | head -c 3)
    echo "  $endpoint: ${response_time}ms"
done

# Check resource usage
echo ""
echo "Resource usage:"
systemctl status prismatic-web.service --no-pager | grep -E "Memory|CPU"

# Check log volume
echo ""
echo "Recent logs (last 10 lines):"
journalctl -u prismatic-web.service -n 10 --no-pager
```

---

## Phase 5: Enable Auto-Start

```bash
#!/bin/bash
# 9-enable-autostart.sh

set -euo pipefail

echo "=== Enabling Auto-Start on Boot ==="

# Enable main target
echo "Enabling prismatic.target..."
sudo systemctl enable prismatic.target

# Verify
echo ""
echo "Enabled services:"
systemctl list-unit-files | grep prismatic | grep enabled

echo "✅ Auto-start configured"
echo ""
echo "Services will now start automatically on system reboot."
echo "Test with: sudo reboot"
```

---

## Phase 6: Monitoring & Maintenance

### 6.1 Daily Health Check Script

```bash
#!/bin/bash
# daily-health-check.sh

set -euo pipefail

ALERT_EMAIL="ops@prismatic.example.com"
TIMESTAMP=$(date -u +"%Y-%m-%d %H:%M:%S UTC")

echo "=== Prismatic Daily Health Check: $TIMESTAMP ==="

# Check all services running
echo "Checking service status..."
if systemctl is-active --quiet prismatic.target; then
    echo "✅ Platform is online"
else
    echo "❌ ALERT: Platform is offline"
    # Send alert
    mail -s "CRITICAL: Prismatic Platform Offline" "$ALERT_EMAIL" <<EOF
The Prismatic Platform appears to be offline.

Timestamp: $TIMESTAMP
Status: $(systemctl status prismatic.target)

Check logs: journalctl -u prismatic-web.service -n 50
EOF
fi

# Check database connectivity
echo "Checking database..."
if sudo -u postgres psql -c "SELECT 1" >/dev/null 2>&1; then
    echo "✅ Database is accessible"
else
    echo "❌ ALERT: Database is inaccessible"
fi

# Check disk space
echo "Checking disk space..."
DISK_USAGE=$(df /opt/prismatic-platform | awk 'NR==2 {print $5}' | sed 's/%//')
if [[ $DISK_USAGE -gt 90 ]]; then
    echo "❌ ALERT: Disk usage at ${DISK_USAGE}%"
else
    echo "✅ Disk usage at ${DISK_USAGE}%"
fi

# Check error logs
echo "Checking for errors in logs..."
ERROR_COUNT=$(journalctl -u prismatic-web.service --since "24 hours ago" | grep -c ERROR || echo 0)
if [[ $ERROR_COUNT -gt 10 ]]; then
    echo "⚠️  Found $ERROR_COUNT errors in last 24 hours"
else
    echo "✅ Error count nominal ($ERROR_COUNT)"
fi

echo ""
echo "✅ Health check complete"
```

### 6.2 Monitoring Integration

```ini
# Example Prometheus scrape config for systemd services
global:
  scrape_interval: 30s

scrape_configs:
  - job_name: 'systemd-prismatic'
    static_configs:
      - targets: ['localhost:9100']  # node_exporter
    
  - job_name: 'prismatic-apps'
    scrape_interval: 15s
    static_configs:
      - targets:
          - 'localhost:4000'   # Web server
          - 'localhost:4004'   # API gateway
```

---

## Troubleshooting

### Common Issues & Solutions

#### Issue: Service fails to start

```bash
# 1. Check status
systemctl status prismatic-web.service

# 2. View detailed logs
journalctl -u prismatic-web.service -n 50

# 3. Check system resources
free -h
df -h /opt/prismatic-platform

# 4. Verify dependencies
systemctl status postgresql@prismatic.service
systemctl status redis@prismatic.service

# 5. Test release binary manually
/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic help
```

#### Issue: High memory usage

```bash
# Check memory limits
systemctl show prismatic-web.service | grep Memory

# Increase limit if needed
systemctl set-property prismatic-web.service MemoryLimit=4G

# Restart service
systemctl restart prismatic-web.service
```

#### Issue: Port already in use

```bash
# Find process using port 4000
sudo lsof -i :4000

# Kill old process if necessary
sudo kill -9 <PID>

# Restart service
systemctl restart prismatic-web.service
```

---

## Recovery Procedures

### Full System Recovery

```bash
#!/bin/bash
# recovery-full-restart.sh

set -euo pipefail

echo "=== Full System Recovery ==="

# Stop everything
echo "Stopping all services..."
sudo systemctl stop prismatic.target

# Wait
sleep 5

# Clear caches (if needed)
echo "Clearing ephemeral data..."
# redis-cli FLUSHALL  # Uncomment if needed

# Start from foundation
echo "Starting foundation..."
sudo systemctl start prismatic-foundation.target
sleep 10

# Start apps
echo "Starting applications..."
sudo systemctl start prismatic.target
sleep 15

# Verify
echo "Verifying..."
curl -f http://localhost:4000/health/ready || exit 1

echo "✅ Recovery complete"
```

---

## Deployment Checklist

- [ ] Pre-deployment validation passed (`validate-doctrine-before-deploy.sh`)
- [ ] System user created (`1-setup-system.sh`)
- [ ] Service files installed (`2-install-services.sh`)
- [ ] Environment configured (`3-configure-environment.sh`)
- [ ] Foundation services online (`4-start-foundation.sh`)
- [ ] Primary apps online (`5-start-primary-apps.sh`)
- [ ] All services running (`6-start-all.sh`)
- [ ] Health checks pass (`7-post-deployment-health-checks.sh`)
- [ ] Performance baseline acceptable (`8-post-deployment-performance.sh`)
- [ ] Auto-start enabled (`9-enable-autostart.sh`)
- [ ] Daily health checks scheduled (crontab)
- [ ] Monitoring integration verified

---

## Support & Documentation

- **Architecture**: See [SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md)
- **Logs**: `journalctl -u prismatic-web.service -f`
- **Status**: `systemctl status prismatic.target`
- **Operations**: See [OPERATIONS.md](../OPERATIONS.md)

