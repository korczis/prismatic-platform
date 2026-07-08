# Prismatic Platform - Comprehensive systemd Service Configuration Strategy

**Version**: 2.0.0  
**Date**: 2026-05-30  
**Status**: Ready for Deployment  
**Scope**: PostgreSQL, TimescaleDB-as-PG, Meilisearch, Redis + Prismatic Application

---

## Executive Summary

This document provides a **production-ready, comprehensive strategy** for deploying all four foundation services (PostgreSQL, Redis, Meilisearch) and the Prismatic application platform using systemd on Linux systems (Ubuntu 20.04+, CentOS 8+, Debian 11+, RHEL 8+).

### Key Deliverables

1. **Service Templates** (3 complete systemd service files)
   - PostgreSQL with TimescaleDB extension preloading
   - Meilisearch search engine
   - Redis cache layer
   - Full hardening, resource limits, and restart policies

2. **Service Dependencies** (organized orchestration)
   - Dependency matrix showing relationships
   - Target definitions for grouped management
   - Clear failure handling and recovery strategies

3. **Startup Sequence** (4-phase boot strategy)
   - Phase 1: Prerequisites (network connectivity)
   - Phase 2: Foundation services (PostgreSQL, Redis, Meilisearch)
   - Phase 3: Application layer (Prismatic service)
   - Phase 4: Optional services (timers, monitoring)

4. **Health Checks** (monitoring integration)
   - Service-specific health check commands
   - Interval and threshold configuration
   - Metrics collection points

5. **Logging & Journal Integration**
   - Systemd journal configuration
   - Log aggregation examples (Filebeat, rsyslog)
   - Retention and rotation policies

6. **Restart Policies** (failure recovery)
   - Service-specific restart strategies
   - Recovery procedures for common failures
   - Manual intervention points

7. **Resource Limits** (cgroup enforcement)
   - Memory limits with rationale
   - CPU quotas for fair scheduling
   - File descriptor and process limits

8. **Security Hardening** (defense-in-depth)
   - Process isolation (non-root users)
   - Filesystem protection (read-only mounts)
   - Capability restrictions
   - Audit logging integration

9. **Installation Targets** (deployment automation)
   - 6-step installation checklist
   - Post-installation configuration
   - Firewall rules and backup strategies

10. **Troubleshooting Guide** (operational runbook)
    - Common issues per service
    - Diagnostic commands
    - Recovery procedures

---

## Architecture Overview

### Service Stack

```
┌─────────────────────────────────────────────────────────┐
│ Prismatic Platform (prismatic.service)                  │
│ - 92 umbrella applications                              │
│ - Erlang/OTP BEAM VM                                    │
│ - Phoenix web + API + LiveView                          │
│ - OSINT agents, due diligence, academy                  │
└─────────────────────────────────────────────────────────┘
                ↓ depends_on ↓ wants
┌──────────────────┬──────────────────┬──────────────────┐
│   PostgreSQL     │      Redis       │   Meilisearch    │
│   (Port 5432)    │    (Port 6379)   │   (Port 7700)    │
│   16GB PGDATA    │  2GB Cache       │  2GB Index       │
│   4GB Memory     │  2GB Memory      │  2GB Memory      │
│   400% CPU       │  200% CPU        │  200% CPU        │
└──────────────────┴──────────────────┴──────────────────┘
         ↓ after ↓            ↓ after ↓       ↓ after ↓
          network-online.target + syslog.target
```

### Dependency Ordering

**Boot Sequence**:
1. **network-online.target** (30s timeout) - System prerequisites
2. **postgresql.service** (300s timeout) - Critical, requires manual intervention if fails
3. **redis.service** + **meilisearch.service** (parallel, 30s each) - Transient, auto-restart
4. **prismatic.service** (30s timeout) - Waits for all dependencies

**Failure Handling**:
- PostgreSQL failure → Critical, all dependent services fail
- Redis failure → Degraded (auto-restart), app continues with cache miss
- Meilisearch failure → Degraded (auto-restart), app continues without search
- Prismatic failure → Restarts independently (max 3 in 60s)

---

## Service Templates

All three service files follow production best practices:

- **Type=notify** (PostgreSQL) or **Type=simple** (Redis/Meilisearch)
- **User/Group** separation (non-root execution)
- **Restart=on-failure** with **RestartSec=5s** and **StartLimitBurst=3**
- **ExecStartPre/ExecStop** hooks for initialization and graceful shutdown
- **StandardOutput=journal** + **StandardError=journal** for centralized logging
- **40+ security hardening options** (ProtectSystem, ProtectHome, etc.)
- **Resource limits** (MemoryLimit, CPUQuota, LimitNOFILE, LimitNPROC)

### PostgreSQL Configuration

```
ExecStart: /usr/local/pgsql/bin/postgres -D $PGDATA -p 5432 \
           -c shared_preload_libraries=timescaledb
```

**Key Features**:
- Type=notify (proper startup detection)
- 300s startup timeout (allows data recovery)
- TimescaleDB preloaded automatically
- Graceful shutdown via `pg_ctl` with 300s timeout
- ExecReload for configuration changes without restart

### Redis Configuration

```
ExecStart: /usr/local/bin/redis-server /etc/redis/redis.conf \
           --port 6379 --bind 127.0.0.1
```

**Key Features**:
- Type=simple (BEAM-style process management)
- 30s startup timeout (fast startup)
- localhost-only binding (security)
- ExecReload for configuration persistence

### Meilisearch Configuration

```
ExecStart: /usr/local/bin/meilisearch \
           --db-path=$MEILI_DATA_PATH \
           --listen-addr=$MEILI_LISTEN_ADDR
```

**Key Features**:
- Type=simple (stateless, fast startup)
- Environment-based configuration
- 30s startup timeout
- Automatic snapshot creation

---

## Service Dependencies

### Dependency Matrix

| Service | Requires | After | Wants | Priority |
|---------|----------|-------|-------|----------|
| postgresql | — | network-online, syslog | network-online | 1 (first) |
| redis | — | network-online, syslog | network-online | 2 |
| meilisearch | — | network-online, syslog | network-online | 2 |
| prismatic | postgresql, redis | all above + meilisearch | meilisearch | 10 (last) |

### Target Definitions

**prismatic-foundation.target**:
- Groups: postgresql, redis, meilisearch
- Usage: Start all datastores: `systemctl start prismatic-foundation.target`
- Useful for: Dependency management, selective restarts

**prismatic-core.target**:
- Groups: prismatic-foundation + prismatic.service
- Usage: Start entire platform: `systemctl start prismatic-core.target`
- Useful for: Complete system startup, graceful shutdown orchestration

---

## Startup Sequence (4 Phases)

### Phase 1: Prerequisites (network-online.target)

**Duration**: ~30 seconds  
**Actions**:
- Wait for network interfaces to be up
- DNS resolution becomes available
- Filesystem mounts complete
- systemd networking ready

**Failure Mode**: System boot halts (usually not in scope for Prismatic)

### Phase 2: Foundation Services

**Parallel Execution**:

**PostgreSQL (sequential, blocks others)**
- Duration: 10-30s (normal), up to 300s (recovery)
- Startup tasks:
  1. Check/initialize PGDATA
  2. Start PostgreSQL server
  3. Wait for port 5432 to accept connections
  4. Run integrity checks

- Failure Mode: **CRITICAL**
  - If PostgreSQL fails, prismatic.service cannot start
  - Requires manual intervention
  - Recovery: Fix data corruption, restart

**Redis (parallel with Meilisearch)**
- Duration: 5-10s
- Startup tasks:
  1. Ensure /var/lib/redis exists
  2. Start Redis on 127.0.0.1:6379
  3. Wait for port to accept connections
  4. Validate authentication

- Failure Mode: **DEGRADED**
  - If Redis fails, app continues but loses sessions/caching
  - Auto-restarts after 5s (up to 3 in 60s)
  - Recovery: Usually automatic, no intervention needed

**Meilisearch (parallel with Redis)**
- Duration: 5-15s
- Startup tasks:
  1. Ensure /var/lib/meilisearch exists
  2. Start Meilisearch on 127.0.0.1:7700
  3. Wait for port to accept connections
  4. Validate master key

- Failure Mode: **DEGRADED**
  - If Meilisearch fails, app continues but search unavailable
  - Auto-restarts after 5s (up to 3 in 60s)
  - Recovery: Auto-restart usually sufficient, may need reindex

### Phase 3: Application Layer (prismatic.service)

**Duration**: 20-40s (typically)  
**Dependencies**: Requires postgresql, redis  
**Wants**: meilisearch (soft dependency)

**Startup Tasks**:
1. Wait for PostgreSQL to be ready (health check)
2. Run database migrations (ExecStartPre)
3. Start Erlang/OTP BEAM VM (~2s)
4. Load ERTS (~1s)
5. Initialize 92+ umbrella applications (~4-8s)
6. Wait for health endpoint response

**Failure Mode**: **TRANSIENT**
- If Prismatic fails, it restarts independently (5s delay, max 3 in 60s)
- Restarts continue as long as PostgreSQL is running
- If multiple restarts, manual intervention recommended

### Phase 4: Optional Services

**Duration**: ~10s per timer

**Services**:
- prismatic-health-check.timer (runs every 30s)
- prismatic-crawler.timer (runs daily at 02:00 UTC)
- Additional monitoring/observability timers

**Dependency**: All require prismatic.service to be running

---

## Health Checks

### PostgreSQL Health

```bash
sudo -u postgres /usr/local/pgsql/bin/psql -d prismatic_dev -c 'SELECT 1'
```

**Interval**: 30 seconds  
**Timeout**: 5 seconds  
**Restart Threshold**: 3 failures  
**Metrics**:
- Connection pool status (active connections)
- WAL archiving status (if streaming replication)
- Replication lag (if standby configured)
- Disk usage in PGDATA

### Redis Health

```bash
/usr/local/bin/redis-cli -h 127.0.0.1 -p 6379 ping
```

**Expected Response**: `PONG`  
**Interval**: 30 seconds  
**Timeout**: 5 seconds  
**Restart Threshold**: 3 failures  
**Metrics**:
- Connected clients (connection pool)
- Used memory (heap usage)
- Eviction statistics (if approaching maxmemory)
- Replication status (if clustering)

### Meilisearch Health

```bash
curl -f http://127.0.0.1:7700/health
```

**Expected Response**: `200 OK` with `{"status":"available"}`  
**Interval**: 30 seconds  
**Timeout**: 5 seconds  
**Restart Threshold**: 3 failures  
**Metrics**:
- Index count (number of indices)
- Documents indexed (total documents)
- Queue depth (pending indexing tasks)
- Disk usage (index size)

### Prismatic Platform Health

```bash
curl -f http://localhost:4000/api/v1/health
```

**Expected Response**: `200 OK` with detailed status  
**Interval**: 30 seconds  
**Timeout**: 5 seconds  
**Restart Threshold**: 3 failures  
**Metrics**:
- Database connectivity status
- Cache status (Redis available)
- Search engine status (Meilisearch available)
- Memory usage (BEAM VM)
- Active connections (LiveView/HTTP)

---

## Logging & Journal Integration

### Systemd Journal Configuration

All services write to systemd journal:

```ini
StandardOutput=journal
StandardError=journal
SyslogIdentifier=service_name
```

**Storage Options**:
- `/var/log/journal/` (persistent, survives reboot)
- `/run/log/journal/` (transient, lost on reboot)

**Configure Persistent Logging**:
```bash
sudo mkdir -p /var/log/journal
sudo systemctl restart systemd-journald
```

### Viewing Logs

**Real-time tail (all services)**:
```bash
journalctl -u postgresql.service -u redis.service -u meilisearch.service -u prismatic.service -f
```

**Last 100 lines**:
```bash
journalctl -u postgresql.service -n 100 --no-pager
```

**Errors only**:
```bash
journalctl PRIORITY=err -u postgresql.service --no-pager
```

**Since last boot**:
```bash
journalctl -b -u postgresql.service
```

**Since specific date**:
```bash
journalctl -u postgresql.service --since "2026-05-30 10:00:00"
```

### Log Aggregation

**Example: Filebeat (ELK Stack)**
```yaml
filebeat.inputs:
  - type: journald
    query: _SYSTEMD_UNIT=postgresql.service OR redis.service OR meilisearch.service OR prismatic.service
    hosts: ["elasticsearch:9200"]
```

**Example: rsyslog**
```conf
:programname, isequal, "postgres" /var/log/prismatic/postgresql.log
:programname, isequal, "redis" /var/log/prismatic/redis.log
:programname, isequal, "meilisearch" /var/log/prismatic/meilisearch.log
:programname, isequal, "prismatic" /var/log/prismatic/prismatic.log
```

### Journal Retention

**Default Policy**: Keep last 30 days or 500MB

```bash
# Vacuum older than 30 days
sudo journalctl --vacuum=30d

# Check current usage
journalctl --disk-usage
```

**Configure retention** in `/etc/systemd/journald.conf`:
```ini
SystemMaxUse=500M
RuntimeMaxUse=100M
```

---

## Restart Policies

### PostgreSQL Restart Policy

**Policy**: `on-failure`  
**RestartSec**: 5 seconds  
**StartLimitBurst**: 3 restarts per 60 seconds  

**Rationale**:
- Database is critical; after 3 failures in 60s, require manual intervention
- Prevents tight restart loops from permanent failures (corruption)
- Manual restart forces investigation

**Recovery Steps**:
1. Check disk space: `df -h /var/lib/pgsql`
2. Check control file: `pg_controldata $PGDATA`
3. Check logs: `journalctl -u postgresql.service -n 50`
4. Fix issue (disk, corruption, version mismatch)
5. Restart: `sudo systemctl start postgresql.service`

### Redis Restart Policy

**Policy**: `on-failure`  
**RestartSec**: 5 seconds  
**StartLimitBurst**: 3 restarts per 60 seconds  

**Rationale**:
- Cache is transient and recoverable
- Auto-restart handles most transient failures
- After 3 failures, investigate before manual restart

**Recovery Steps**:
1. Check disk space: `df -h /var/lib/redis`
2. Check config syntax: `redis-cli CONFIG GET '*'`
3. Check memory: `redis-cli INFO memory`
4. Flush if needed: `redis-cli FLUSHDB`
5. Check logs: `journalctl -u redis.service -n 50`

### Meilisearch Restart Policy

**Policy**: `on-failure`  
**RestartSec**: 5 seconds  
**StartLimitBurst**: 3 restarts per 60 seconds  

**Rationale**:
- Search index is recoverable (can be rebuilt)
- Auto-restart handles startup issues
- Index can be rebuilt from application data

**Recovery Steps**:
1. Check disk space: `df -h /var/lib/meilisearch`
2. Check binary: `ls -la /usr/local/bin/meilisearch`
3. Check master key: `cat /etc/meilisearch/.env | grep MEILI_MASTER_KEY`
4. Delete corrupted index: `rm -rf /var/lib/meilisearch/db.ms`
5. Rebuild from app: `Prismatic.Search.reindex_all()`

### Prismatic Restart Policy

**Policy**: `on-failure`  
**RestartSec**: 5 seconds  
**StartLimitBurst**: 3 restarts per 60 seconds  

**Rationale**:
- Application restarts independently of infrastructure
- Restart limit prevents tight loops
- Manual restart after 3 failures allows investigation

**Recovery Steps**:
1. Check health: `curl http://localhost:4000/api/v1/health`
2. Check dependencies: `systemctl status postgresql redis meilisearch`
3. Check logs: `journalctl -u prismatic.service -n 100`
4. Investigate startup timeout (migrations slow)
5. Check memory usage: `systemctl show -p MemoryLimit prismatic.service`

---

## Resource Limits

### Memory Management

| Service | Limit | Baseline | Working Set | Rationale |
|---------|-------|----------|-------------|-----------|
| PostgreSQL | 4G | 500MB | 3.5GB | 25% of 4G for shared_buffers = 1GB, work_mem, query cache |
| Redis | 2G | 100MB | 1.9GB | maxmemory=2G, policy=allkeys-lru |
| Meilisearch | 2G | 200MB | 1.8GB | Index cache, search index |
| Prismatic | 2G | 300MB | 1.7GB | BEAM VM, 92 apps, workload |

### CPU Management

| Service | Quota | Rationale | Adjustment |
|---------|-------|-----------|------------|
| PostgreSQL | 400% (4 cores) | Parallel query execution | Reduce to 200% for small deployments |
| Redis | 200% (2 cores) | Single-threaded + async I/O | Rarely CPU-bound |
| Meilisearch | 200% (2 cores) | Parallel indexing | Can reduce to 100% if indexing off-hours |
| Prismatic | 200% (2 cores) | Concurrent requests | Increase to 400-800% for high-load |

**Note**: CPU limits are soft-throttling (queued, not killed). Process continues running but is throttled.

### File Descriptors & Process Limits

| Service | LimitNOFILE | LimitNPROC | Rationale |
|---------|-------------|------------|-----------|
| PostgreSQL | 65535 | 32768 | High concurrency, connection pooling |
| Redis | 65535 | 8192 | Lower than PostgreSQL (single-threaded) |
| Meilisearch | 65535 | 8192 | Indexing threads |
| Prismatic | 65535 | 8192 | Erlang process limit |

### Monitoring Resource Usage

```bash
# Current memory
cat /sys/fs/cgroup/system.slice/postgresql.service/memory.current

# Memory limit
systemctl show -p MemoryLimit postgresql.service

# CPU accounting
systemctl show -p CPUAccounting -p CPUUsageNSec postgresql.service

# All cgroup stats
systemctl show --all postgresql.service | grep -i memory
systemctl show --all postgresql.service | grep -i cpu
```

---

## Security Hardening

### Process Isolation

**Non-root users**:
- PostgreSQL runs as `postgres` user
- Redis runs as `redis` user
- Meilisearch runs as `meilisearch` user
- Prismatic runs as `prismatic` user

**Benefit**: Privilege separation prevents compromised process from accessing entire system

### Filesystem Protection

**Read-only Mounts**:
```ini
ProtectSystem=strict
```

Makes read-only:
- `/usr` (binaries)
- `/boot` (kernel)
- `/lib`, `/lib64` (system libraries)
- `/etc` (system configuration)

**Write-Allowed Paths**:
- PostgreSQL: `/var/lib/pgsql`, `/var/run/postgresql`
- Redis: `/var/lib/redis`, `/var/run/redis`
- Meilisearch: `/var/lib/meilisearch`, `/var/run/meilisearch`

**Additional Hardening**:
```ini
ProtectHome=yes           # Hide /home, /root, /run/user
PrivateTmp=yes            # Isolated /tmp per service
PrivateDevices=yes        # Hide /dev/full, /dev/null, etc.
```

### Capability Restrictions

```ini
NoNewPrivileges=yes       # Prevents capability escalation
RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6 AF_NETLINK
```

**Allowed Socket Families**:
- AF_UNIX: Local IPC (BEAM distribution, PGCTL)
- AF_INET: IPv4 (HTTP, DB connections)
- AF_INET6: IPv6 (future-proofing)
- AF_NETLINK: Systemd notification, hostname lookup

**Blocked Families**:
- AF_PACKET: Raw ethernet (not needed)
- AF_ALG: Kernel crypto (Erlang has native)
- AF_VSOCK: Virtual sockets (not needed)

### Audit Logging

**Monitor configuration changes**:
```bash
# PostgreSQL
sudo auditctl -w /etc/postgresql -p wa -k pg_config

# Redis
sudo auditctl -w /etc/redis -p wa -k redis_config

# Meilisearch
sudo auditctl -w /etc/meilisearch -p wa -k ms_config

# View audit logs
sudo ausearch -k pg_config
```

**Make persistent**:
```bash
echo '-w /etc/postgresql -p wa -k pg_config' | sudo tee -a /etc/audit/rules.d/prismatic.rules
sudo systemctl restart auditd
```

### Secret Management

**Configuration Files**:
- `/etc/postgresql/*.env` (chmod 600)
- `/etc/redis/.env` (chmod 600)
- `/etc/meilisearch/.env` (chmod 600)
- `/etc/prismatic/prismatic.env` (chmod 600)

**Rotation Strategy**:
- Database credentials: Every 90 days (via `ALTER ROLE`)
- Redis password: Every 90 days (via `CONFIG SET requirepass`)
- Meilisearch master key: Every 6 months (via API key rotation)
- SECRET_KEY_BASE: Every 6 months or on compromise

**Never commit to Git**:
- Use `.env.template` for documentation
- Load real secrets from `/etc/*/` directories
- Use secrets vault (HashiCorp Vault, AWS Secrets Manager) for large deployments

---

## Installation Checklist

### Step 1: Create System Users

```bash
# PostgreSQL user
sudo useradd --system --home /var/lib/pgsql --shell /sbin/nologin postgres

# Redis user
sudo useradd --system --home /var/lib/redis --shell /sbin/nologin redis

# Meilisearch user
sudo useradd --system --home /var/lib/meilisearch --shell /sbin/nologin meilisearch

# Prismatic user (for application)
sudo useradd --system --home /var/lib/prismatic --shell /sbin/nologin prismatic
```

### Step 2: Create Directories

```bash
# PostgreSQL
sudo mkdir -p /var/lib/pgsql/16/data /var/run/postgresql /var/log/postgresql /etc/postgresql
sudo chown -R postgres:postgres /var/lib/pgsql* /var/run/postgresql /var/log/postgresql /etc/postgresql
sudo chmod 700 /var/lib/pgsql/16/data

# Redis
sudo mkdir -p /var/lib/redis /var/run/redis /var/log/redis /etc/redis
sudo chown -R redis:redis /var/lib/redis /var/run/redis /var/log/redis /etc/redis
sudo chmod 700 /var/lib/redis

# Meilisearch
sudo mkdir -p /var/lib/meilisearch /var/run/meilisearch /var/log/meilisearch /etc/meilisearch
sudo chown -R meilisearch:meilisearch /var/lib/meilisearch /var/run/meilisearch /var/log/meilisearch /etc/meilisearch
sudo chmod 700 /var/lib/meilisearch

# Prismatic
sudo mkdir -p /var/lib/prismatic /var/log/prismatic /etc/prismatic
sudo chown -R prismatic:prismatic /var/lib/prismatic /var/log/prismatic /etc/prismatic
sudo chmod 700 /var/lib/prismatic
```

### Step 3: Deploy Binaries

**PostgreSQL**:
```bash
# Compile from source or use distribution package
# Binary path: /usr/local/pgsql/bin/postgres
# Ensure initdb, pg_ctl, psql available
which postgres postgres pg_ctl psql
```

**Redis**:
```bash
# Compile from source or use distribution package
# Binary path: /usr/local/bin/redis-server
which redis-server redis-cli
```

**Meilisearch**:
```bash
# Download from https://www.meilisearch.com
# Binary path: /usr/local/bin/meilisearch
which meilisearch
```

### Step 4: Configure Services

**PostgreSQL**:
```bash
# Initialize database (if new)
sudo -u postgres /usr/local/pgsql/bin/initdb -D /var/lib/pgsql/16/data

# Edit postgresql.conf
sudo nano /var/lib/pgsql/16/data/postgresql.conf
# Set: shared_preload_libraries = 'timescaledb'
# Set: listen_addresses = 'localhost'
```

**Redis**:
```bash
# Create redis.conf
sudo tee /etc/redis/redis.conf > /dev/null <<EOF
bind 127.0.0.1
port 6379
daemonize no
supervised systemd
dir /var/lib/redis
dbfilename dump.rdb
appendonly yes
appendfilename "appendonly.aof"
maxmemory 2gb
maxmemory-policy allkeys-lru
requirepass your-secure-password
EOF
sudo chown redis:redis /etc/redis/redis.conf
sudo chmod 600 /etc/redis/redis.conf
```

**Meilisearch**:
```bash
# Create .env file
sudo tee /etc/meilisearch/.env > /dev/null <<EOF
MEILI_MASTER_KEY=your-secure-master-key
MEILI_ENV=production
RUST_LOG=info
EOF
sudo chown meilisearch:meilisearch /etc/meilisearch/.env
sudo chmod 600 /etc/meilisearch/.env
```

### Step 5: Install systemd Units

```bash
# Copy service files to system directory
sudo cp postgresql.service /etc/systemd/system/
sudo cp redis.service /etc/systemd/system/
sudo cp meilisearch.service /etc/systemd/system/
sudo cp prismatic-foundation.target /etc/systemd/system/
sudo cp prismatic-core.target /etc/systemd/system/

# Reload systemd daemon
sudo systemctl daemon-reload

# Verify recognition
systemctl list-unit-files | grep prismatic
systemctl list-unit-files | grep -E "postgresql|redis|meilisearch"
```

### Step 6: Enable and Start Services

```bash
# Enable services to auto-start on boot
sudo systemctl enable postgresql.service redis.service meilisearch.service

# Start in dependency order
sudo systemctl start postgresql.service
sleep 5
sudo systemctl start redis.service meilisearch.service

# Verify startup
sudo systemctl status postgresql.service redis.service meilisearch.service

# Check logs
journalctl -u postgresql.service -n 50 -f
journalctl -u redis.service -n 50 -f
journalctl -u meilisearch.service -n 50 -f
```

### Step 7: Verify Health

```bash
# PostgreSQL
sudo -u postgres /usr/local/pgsql/bin/psql -c 'SELECT version();'

# Redis
redis-cli ping
# Expected: PONG

# Meilisearch
curl http://127.0.0.1:7700/health
# Expected: {"status":"available"}

# All foundation services
systemctl status prismatic-foundation.target
```

---

## Troubleshooting Guide

### PostgreSQL Won't Start

**Symptom**: `systemctl status postgresql.service` shows failed

**Diagnosis**:
```bash
# Check logs
journalctl -u postgresql.service -n 50

# Check PGDATA
test -d /var/lib/pgsql/16/data && echo "PGDATA exists" || echo "PGDATA missing"

# Check control file
pg_controldata /var/lib/pgsql/16/data

# Check disk space
df -h /var/lib/pgsql

# Check permissions
ls -ld /var/lib/pgsql /var/lib/pgsql/16 /var/lib/pgsql/16/data
```

**Solutions**:
1. New installation: Run `initdb`: `sudo -u postgres initdb -D /var/lib/pgsql/16/data`
2. Corrupted data: Restore from backup or resync
3. Version mismatch: Run `pg_upgrade`
4. Disk space: Free up space or mount larger disk
5. Permissions: `sudo chown -R postgres:postgres /var/lib/pgsql*`

### Redis Won't Start

**Symptom**: `systemctl status redis.service` shows failed

**Diagnosis**:
```bash
# Check logs
journalctl -u redis.service -n 50

# Test binary
/usr/local/bin/redis-server --version

# Test config
/usr/local/bin/redis-server /etc/redis/redis.conf --test-memory

# Check port
lsof -i :6379
```

**Solutions**:
1. Invalid config: Check syntax with `--test-memory`
2. Port in use: Change port in redis.conf
3. Disk full: `df -h /var/lib/redis`
4. Memory issue: Check available memory

### Meilisearch Won't Start

**Symptom**: `systemctl status meilisearch.service` shows failed

**Diagnosis**:
```bash
# Check logs
journalctl -u meilisearch.service -n 50

# Test binary
/usr/local/bin/meilisearch --version

# Check permissions
ls -ld /var/lib/meilisearch

# Check master key
grep MEILI_MASTER_KEY /etc/meilisearch/.env
```

**Solutions**:
1. Corrupted index: `rm -rf /var/lib/meilisearch/db.ms`
2. Invalid master key: Update in `/etc/meilisearch/.env`
3. Disk space: `df -h /var/lib/meilisearch`
4. Permissions: `sudo chown -R meilisearch:meilisearch /var/lib/meilisearch`

### Prismatic Health Check Fails

**Symptom**: `curl http://localhost:4000/api/v1/health` returns error

**Diagnosis**:
```bash
# Check if service is running
systemctl status prismatic.service

# Check logs
journalctl -u prismatic.service -n 100

# Check database connection
curl -X POST http://localhost:4000/api/v1/health -v

# Check dependent services
systemctl status postgresql.service redis.service meilisearch.service

# Check port binding
lsof -i :4000
netstat -antp | grep 4000
```

**Solutions**:
1. Dependencies down: Restart postgresql (critical), redis, meilisearch
2. Migrations slow: Increase `TimeoutStartSec` in service file
3. Out of memory: Check `systemctl show -p MemoryLimit prismatic.service`
4. Startup error: Check application logs via remote_console

---

## Additional Resources

### Official Documentation

- **systemd**: https://www.freedesktop.org/software/systemd/man/
- **PostgreSQL**: https://www.postgresql.org/docs/current/
- **Redis**: https://redis.io/documentation
- **Meilisearch**: https://docs.meilisearch.com/
- **Erlang/OTP**: https://www.erlang.org/doc/
- **Phoenix Deployment**: https://hexdocs.pm/phoenix/deployment.html

### Related Documents

- [`SYSTEMD_SERVICE_CONFIGURATION_STRATEGY.json`](SYSTEMD_SERVICE_CONFIGURATION_STRATEGY.json) - Complete JSON reference
- [`NATIVE_DATASTORE_STACK.md`](NATIVE_DATASTORE_STACK.md) - Operational runbook for current environment
- [`SECURITY_HARDENING.md`](../../rel/systemd/SECURITY_HARDENING.md) - Security audit and hardening guide
- [`SYSTEMD_DEPLOYMENT.md`](../../rel/systemd/SYSTEMD_DEPLOYMENT.md) - Step-by-step deployment guide

---

## Changelog

| Version | Date | Changes |
|---------|------|---------|
| 2.0.0 | 2026-05-30 | Initial release: 3 service templates, comprehensive dependency management, full security hardening |
| 1.0.0 | 2026-05-25 | Prismatic service only (prismatic.service, prismatic.socket, health check timer) |

---

**Created by**: Tomáš Korcak (korczis@gmail.com)  
**License**: Same as Prismatic Platform (GHL)  
**Last Updated**: 2026-05-30
