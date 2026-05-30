# Prismatic Platform - Comprehensive Deployment Guide

## Table of Contents

1. [Overview](#overview)
2. [Pre-Deployment Preparation](#pre-deployment-preparation)
3. [Building Releases](#building-releases)
4. [Deployment Scenarios](#deployment-scenarios)
5. [Post-Deployment Validation](#post-deployment-validation)
6. [Troubleshooting](#troubleshooting)
7. [Runbooks](#runbooks)

---

## Overview

This guide provides step-by-step instructions for deploying Prismatic Platform to production, staging, and development environments.

**Key Principles:**
- Path abstraction via `$PRISMATIC_HOME` environment variable
- Environment-specific configuration (prod/staging/dev)
- Release integrity validation before startup
- Graceful shutdown with timeout management
- Zero-downtime deployment via load balancer draining

---

## Pre-Deployment Preparation

### 1. System Requirements

**Minimum:**
- OS: Linux 4.9+ / macOS 10.13+ / FreeBSD 12+
- CPU: 2 cores
- RAM: 2GB
- Disk: 500MB free
- Network: Outbound HTTPS (443)

**Recommended for Production:**
- OS: Ubuntu 20.04+ / RHEL 8+ / Debian 11+
- CPU: 4+ cores
- RAM: 8GB+
- Disk: 1GB free SSD
- Network: Dedicated NAT gateway, VPC isolation

### 2. Prerequisites

Ensure the following are installed on the deployment machine:

```bash
# Check system tools
which tar curl
which bash    # Must be bash, not sh

# Check database connectivity
psql --version

# Check if release can be extracted
tar --version | head -1
```

### 3. Environment Planning

Create deployment specification for each environment:

**Production (prod):**
- URL: https://platform.example.com
- Database: managed-postgres.example.com:5432
- Port: 443 (via load balancer) + internal 4000
- Uptime SLA: 99.95%
- Autoscaling: Yes (5-50 instances)

**Staging (staging):**
- URL: https://staging.prismatic.local
- Database: staging-db.internal:5432
- Port: 8443 (self-signed cert) + internal 4000
- Testing: pre-prod validation
- Autoscaling: No (fixed 2 instances)

**Development (dev):**
- URL: http://localhost:4000
- Database: localhost:5432
- Port: 4000 (HTTP only)
- Purpose: Developer machines
- Auto-reload: Enabled

### 4. Secret Management

Prepare secrets for each environment:

```bash
# Generate SECRET_KEY_BASE (minimum 32 bytes)
openssl rand -base64 32

# Generate RELEASE_COOKIE (for clustering)
openssl rand -hex 32

# Encrypt secrets using:
# - HashiCorp Vault
# - AWS Secrets Manager
# - Sealed Secrets (Kubernetes)
# - Doppler.com
# - 1Password (teams)
```

---

## Building Releases

### Step 1: Prepare Source Code

```bash
cd /path/to/prismatic-platform

# Switch to desired branch
git checkout main

# Ensure clean working directory
git status
# Should show: "working tree clean"

# Update to latest
git pull origin main
```

### Step 2: Build Release for Production

```bash
# Set environment
export MIX_ENV=prod

# Clean previous builds (optional)
make release-clean

# Build release
make release-prod

# Output:
# 🚀 Building Prismatic Platform Production Release
# ...
# Release tarball location: _build/prod/rel/prismatic/releases/0.6.0/prismatic-0.6.0.tar.gz
```

### Step 3: Verify Build

```bash
# Check tarball was created
ls -lh _build/prod/rel/prismatic/releases/0.6.0/prismatic-0.6.0.tar.gz

# Verify tarball integrity
tar tzf _build/prod/rel/prismatic/releases/0.6.0/prismatic-0.6.0.tar.gz | head -20

# Expected output:
# bin/
# bin/prismatic
# bin/migrate
# bin/status
# bin/validate
# erts-26.0.1/
# lib/
# releases/
# ...
```

### Step 4: Transfer Release to Deployment Server

Using SCP:

```bash
scp _build/prod/rel/prismatic/releases/0.6.0/prismatic-0.6.0.tar.gz \
    deploy@production1.example.com:/tmp/
```

Using S3:

```bash
# Upload to S3 (with signature expiry)
aws s3 cp _build/prod/rel/prismatic/releases/0.6.0/prismatic-0.6.0.tar.gz \
    s3://prismatic-releases/prod/0.6.0/

# On deployment server, download:
aws s3 cp s3://prismatic-releases/prod/0.6.0/prismatic-0.6.0.tar.gz /tmp/
```

---

## Deployment Scenarios

### Scenario 1: Fresh Deployment (New Server)

**Prerequisites:**
- Empty /opt/prismatic directory
- Database already created and migrated
- Secrets in environment or .env file

**Steps:**

```bash
# 1. Create application directory
sudo mkdir -p /opt/prismatic
sudo chown app:app /opt/prismatic

# 2. Extract release
sudo tar xzf /tmp/prismatic-0.6.0.tar.gz -C /opt/prismatic

# 3. Set permissions
sudo chown -R app:app /opt/prismatic
sudo chmod 755 /opt/prismatic/bin/*

# 4. Create .env file with secrets
sudo tee /opt/prismatic/.env > /dev/null <<'EOF'
# Prismatic Platform Configuration
SECRET_KEY_BASE=$(openssl rand -base64 32)
PORT=4000
BIND_ADDR=10.0.1.50
DB_HOST=db.prod.example.com
DB_PORT=5432
DB_USER=prismatic
DB_PASSWORD=<SECURE_PASSWORD>
DB_NAME=prismatic_prod
DB_POOL_SIZE=25
URL_SCHEME=https
URL_HOST=platform.example.com
URL_PORT=443
RELEASE_DISTRIBUTION=name
RELEASE_NODE=prismatic@platform1.example.com
RELEASE_COOKIE=<SECURE_COOKIE>
OTLP_ENDPOINT=http://observability.internal:4317
EOF

# 5. Restrict .env permissions
sudo chmod 600 /opt/prismatic/.env
sudo chown app:app /opt/prismatic/.env

# 6. Validate release
sudo -u app PRISMATIC_HOME=/opt/prismatic /opt/prismatic/bin/validate

# 7. Run database migrations
sudo -u app /opt/prismatic/bin/migrate

# 8. Start application
sudo systemctl start prismatic

# 9. Verify startup
sleep 5
sudo PRISMATIC_HOME=/opt/prismatic /opt/prismatic/bin/status

# 10. Enable on boot
sudo systemctl enable prismatic
```

### Scenario 2: Update Existing Deployment (Rolling)

**Prerequisites:**
- Running instance with load balancer
- Health check endpoint (/health)
- Graceful shutdown support

**Steps:**

```bash
# 1. Notify team of maintenance window
# 2. Drain traffic from node (if using load balancer)
curl -X POST https://lb.example.com/api/nodes/platform1/drain

# 3. Wait for connections to close (60 seconds)
sleep 60

# 4. Stop application
sudo systemctl stop prismatic
sleep 5

# 5. Backup old release (optional)
sudo cp -r /opt/prismatic /opt/prismatic.backup-$(date +%Y%m%d-%H%M%S)

# 6. Remove old release (keep /var, /logs directories)
sudo rm -rf /opt/prismatic/bin
sudo rm -rf /opt/prismatic/erts-*
sudo rm -rf /opt/prismatic/lib
sudo rm -rf /opt/prismatic/releases

# 7. Extract new release
sudo tar xzf /tmp/prismatic-0.6.0.tar.gz -C /opt/prismatic

# 8. Restore permissions
sudo chown -R app:app /opt/prismatic
sudo chmod 755 /opt/prismatic/bin/*

# 9. Run migrations (if needed)
sudo -u app /opt/prismatic/bin/migrate

# 10. Start application
sudo systemctl start prismatic

# 11. Verify startup (with retries)
for i in {1..30}; do
  if sudo PRISMATIC_HOME=/opt/prismatic /opt/prismatic/bin/status >/dev/null 2>&1; then
    echo "✅ Application healthy"
    break
  fi
  echo "Attempt $i/30 - waiting..."
  sleep 1
done

# 12. Re-enable in load balancer
curl -X POST https://lb.example.com/api/nodes/platform1/drain?drain=false

# 13. Monitor for 5 minutes
sleep 300
sudo PRISMATIC_HOME=/opt/prismatic /opt/prismatic/bin/status --detailed
```

### Scenario 3: Blue-Green Deployment (No Downtime)

**Setup:** Two identical servers (blue, green) behind load balancer

```bash
# BLUE = Current production (running)
# GREEN = New version (stopped)

# 1. Update GREEN server
ssh app@green.prod.example.com << 'EOF'
  sudo tar xzf /tmp/prismatic-0.6.0.tar.gz -C /opt/prismatic
  sudo chown -R app:app /opt/prismatic
  sudo /opt/prismatic/bin/migrate
  sudo systemctl start prismatic
  sleep 10
  PRISMATIC_HOME=/opt/prismatic /opt/prismatic/bin/status
EOF

# 2. Verify GREEN is healthy
# (Load balancer should show GREEN healthy)

# 3. Switch load balancer to GREEN
curl -X POST https://lb.example.com/api/backends/prismatic/switch -d '{"active":"green"}'

# 4. Monitor GREEN for 10 minutes
sleep 600

# 5. Update BLUE (now inactive)
ssh app@blue.prod.example.com << 'EOF'
  sudo systemctl stop prismatic
  sudo tar xzf /tmp/prismatic-0.6.0.tar.gz -C /opt/prismatic
  sudo chown -R app:app /opt/prismatic
  sudo /opt/prismatic/bin/migrate
  sudo systemctl start prismatic
EOF

# 6. Switch back to BLUE for next deployment
curl -X POST https://lb.example.com/api/backends/prismatic/switch -d '{"active":"blue"}'
```

### Scenario 4: Canary Deployment (5% → 50% → 100%)

Using load balancer weighted routing:

```bash
# 1. Deploy to canary instance
ssh app@canary.prod.example.com << 'EOF'
  sudo tar xzf /tmp/prismatic-0.6.0.tar.gz -C /opt/prismatic
  sudo /opt/prismatic/bin/migrate
  sudo systemctl start prismatic
  sleep 5
  /opt/prismatic/bin/status
EOF

# 2. Route 5% traffic to canary (95% to stable)
curl -X PUT https://lb.example.com/api/backends/prismatic/canary \
  -d '{"canary_weight": 5}'

# 3. Monitor for 15 minutes
# Check: error rates, latency, resource usage
sleep 900

# 4. Increase to 50%
curl -X PUT https://lb.example.com/api/backends/prismatic/canary \
  -d '{"canary_weight": 50}'

# 5. Monitor for 15 minutes
sleep 900

# 6. Increase to 100%
curl -X PUT https://lb.example.com/api/backends/prismatic/canary \
  -d '{"canary_weight": 100}'

# 7. Deploy to all stable instances
for server in platform1 platform2 platform3; do
  ssh app@${server}.example.com << EOF
    sudo systemctl stop prismatic
    sudo tar xzf /tmp/prismatic-0.6.0.tar.gz -C /opt/prismatic
    sudo /opt/prismatic/bin/migrate
    sudo systemctl start prismatic
    sleep 5
    /opt/prismatic/bin/status
EOF
done

# 8. Remove canary routing
curl -X DELETE https://lb.example.com/api/backends/prismatic/canary
```

---

## Post-Deployment Validation

### Immediate Checks (First 5 Minutes)

```bash
# 1. Process is running
ps aux | grep beam
# Should see: /opt/prismatic/erts-*/bin/beam.smp

# 2. Port is listening
netstat -tlnp | grep 4000
# Should show: LISTEN 0.0.0.0:4000

# 3. Health check
curl -s http://localhost:4000/health | jq .
# Should return: {"status":"ok"}

# 4. Status check
/opt/prismatic/bin/status
# Should show: ✅ HEALTHY
```

### Extended Checks (First Hour)

```bash
# 1. Check error logs
tail -50 /var/log/prismatic.log | grep ERROR
# Should show: No errors (or only expected warnings)

# 2. Monitor resource usage
top -p $(pgrep -f "beam.smp")
# Memory: <500MB
# CPU: <50%

# 3. Check database connections
/opt/prismatic/bin/eval "
  :ets.lookup(:telemetry, :db_connections)
"
# Should show: pool_size connections available

# 4. Test API endpoint
curl -s https://platform.example.com/api/health | jq .
```

### 24-Hour Validation

```bash
# 1. Check for memory leaks
# Memory usage should be stable
grep "Memory:" /var/log/prismatic.log | tail -10

# 2. Check for unhandled errors
grep "ERROR\|CRITICAL" /var/log/prismatic.log

# 3. Review performance metrics
curl http://localhost:9090/metrics | grep histogram_bucket

# 4. Verify background jobs ran
/opt/prismatic/bin/eval "
  Prismatic.Jobs.check_last_run()
"

# 5. Spot check database
SELECT count(*) FROM my_table;
```

---

## Troubleshooting

### Application Won't Start

**Symptoms:** `systemctl start prismatic` hangs or fails

**Diagnosis:**

```bash
# Check what's happening
systemctl status prismatic -n 50

# Try starting manually
cd /opt/prismatic
./bin/validate

# If validate fails, read output carefully
# Common issues:
# - Missing ERTS binary
# - Missing boot files
# - Incorrect permissions
```

**Solutions:**

```bash
# Fix permissions
sudo chown -R app:app /opt/prismatic
sudo chmod 755 /opt/prismatic/bin/*

# Verify release integrity
tar tzf /tmp/prismatic-0.6.0.tar.gz >/dev/null

# Check for file corruption (re-extract)
sudo rm -rf /opt/prismatic
mkdir -p /opt/prismatic
tar xzf /tmp/prismatic-0.6.0.tar.gz -C /opt/prismatic

# Start manually to see errors
sudo -u app /opt/prismatic/bin/prismatic start
```

### Database Connection Failing

**Symptoms:** Application starts but can't connect to database

**Diagnosis:**

```bash
# Test connectivity from shell
psql -h $DB_HOST -U $DB_USER -d $DB_NAME -c "SELECT 1"

# Check environment variables
grep "^DB_" /opt/prismatic/.env

# Verify from release
/opt/prismatic/bin/eval "
  db_config = Application.fetch_env!(:prismatic, Prismatic.Repo)
  IO.inspect(db_config, label: 'Database Config')
"
```

**Solutions:**

```bash
# Verify database exists
psql -h $DB_HOST -U postgres -l | grep prismatic_prod

# Check network connectivity
telnet $DB_HOST $DB_PORT

# Update connection string if needed
echo "DB_HOST=new-host.example.com" >> /opt/prismatic/.env

# Restart application
sudo systemctl restart prismatic
```

### High Memory Usage

**Symptoms:** Memory grows to >1GB, eventually OOM killed

**Diagnosis:**

```bash
# Check memory limit
systemctl show prismatic --property=MemoryLimit

# Monitor growth
watch -n 5 'ps aux | grep beam'

# Check for stuck processes
/opt/prismatic/bin/eval "
  :observer.start()
  # Opens GUI if X11 available, or shows info
"
```

**Solutions:**

```bash
# Reduce connection pool (lowers memory baseline)
echo "DB_POOL_SIZE=10" >> /opt/prismatic/.env

# Increase system limits
echo "* soft memlock unlimited" | sudo tee -a /etc/security/limits.conf
echo "* hard memlock unlimited" | sudo tee -a /etc/security/limits.conf

# Set memory limit in systemd
sudo systemctl edit prismatic
# Add: MemoryLimit=2G
```

### Slow Startup

**Symptoms:** Application takes >60 seconds to start

**Diagnosis:**

```bash
# Time the startup
time /opt/prismatic/bin/prismatic start &
sleep 5
ps aux | grep beam

# Check database migrations running
tail -f /var/log/prismatic.log | grep migrate
```

**Solutions:**

```bash
# Run migrations separately before restart
/opt/prismatic/bin/migrate

# Disable non-critical startup tasks
echo "SKIP_SEEDS=true" >> /opt/prismatic/.env

# Check for slow queries in database
SELECT * FROM pg_stat_statements ORDER BY mean_exec_time DESC LIMIT 10;
```

---

## Runbooks

### Runbook: Emergency Rollback

When deployment has critical issues:

```bash
#!/bin/bash
set -e

echo "🚨 EMERGENCY ROLLBACK INITIATED"

# Stop current (broken) version
echo "Stopping problematic release..."
sudo systemctl stop prismatic

# Restore backup
BACKUP=$(ls -t /opt/prismatic.backup-* 2>/dev/null | head -1)
if [ -z "$BACKUP" ]; then
  echo "ERROR: No backup found!"
  exit 1
fi

echo "Restoring from backup: $BACKUP"
sudo rm -rf /opt/prismatic
sudo cp -r "$BACKUP" /opt/prismatic
sudo chown -R app:app /opt/prismatic

# Start old version
echo "Starting previous version..."
sudo systemctl start prismatic

# Verify
sleep 10
sudo /opt/prismatic/bin/status

echo "✅ Rollback complete"
echo "Backup location: $BACKUP"
echo "Previous version is now running"
```

### Runbook: Safe Restart

Graceful restart with connection draining:

```bash
#!/bin/bash
set -e

DRAIN_TIMEOUT=60
SHUTDOWN_TIMEOUT=30

echo "🔄 Graceful restart starting..."

# Notify monitoring
curl -X POST http://statuspage.example.com/api/incidents \
  -d '{"status":"investigating","title":"Planned restart"}'

# Drain load balancer (stop accepting new connections)
echo "Draining connections..."
curl -X POST https://lb.example.com/api/nodes/platform1/drain
sleep $DRAIN_TIMEOUT

# Stop with timeout
echo "Stopping application (${SHUTDOWN_TIMEOUT}s timeout)..."
timeout $SHUTDOWN_TIMEOUT systemctl stop prismatic || {
  echo "⚠️  Graceful shutdown timed out, killing..."
  sudo pkill -9 -f "beam.smp"
}

# Start
echo "Starting application..."
systemctl start prismatic

# Verify startup
for i in {1..30}; do
  if /opt/prismatic/bin/status >/dev/null 2>&1; then
    echo "✅ Application online"
    break
  fi
  echo "Waiting... ($i/30)"
  sleep 1
done

# Re-enable load balancer
curl -X POST https://lb.example.com/api/nodes/platform1/drain?drain=false

# Update incident
curl -X PUT http://statuspage.example.com/api/incidents/xxx \
  -d '{"status":"resolved"}'

echo "✅ Restart complete"
```

---

**Document Version**: 0.6.0  
**Last Updated**: 2026-05-30  
**Maintained by**: Infrastructure Team
