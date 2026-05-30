# Prismatic Platform - systemd Deployment Guide

## Overview

This directory contains production-ready systemd service units for deploying the Prismatic Platform on Linux systems. The suite includes:

- **prismatic.service**: Main service unit for the Prismatic application
- **prismatic.socket**: Optional socket activation for lazy startup
- **prismatic-health-check.timer**: Periodic health check runner
- **prismatic-health-check.service**: One-shot health check service
- **prismatic.env.template**: Configuration template (copy to /etc/prismatic/prismatic.env)
- **prismatic-start-stop.sh**: Management script with graceful shutdown

## Architecture

### Service Dependencies

```
system boot
    ↓
network-online.target
    ↓
postgresql.service (if local)
    ↓
redis.service (if local)
    ↓
prismatic.service ← multi-user.target
    ↓
prismatic-health-check.timer (optional)
```

Prismatic requires:
- **Database**: PostgreSQL 13+ with Ecto-compatible driver
- **Cache**: Redis 6+ for session storage, caching, distributed state
- **Network**: Internet connectivity for external API calls (OSINT, intelligence gathering)

### Service Characteristics

| Aspect | Value | Rationale |
|--------|-------|-----------|
| Type | simple | BEAM VM manages its own process lifetime |
| Restart | on-failure | Critical service; restart on crash |
| RestartSec | 5s | Brief delay to avoid rapid restart loops |
| TimeoutStartSec | 30s | Allow for database migrations, cache warmup |
| TimeoutStopSec | 15s | Graceful shutdown of Oban jobs, WebSocket cleanup |
| User | prismatic | Non-root privilege separation |
| MemoryLimit | 2GB | Typical umbrella: 300MB baseline + 1200MB workload |
| CPUQuota | 200% | 2 cores (adjust based on deployment) |

## Installation

### 1. Prepare System User

```bash
# Create the 'prismatic' user and group (if not exists)
sudo useradd --system --home /var/lib/prismatic --shell /sbin/nologin prismatic

# Create directories
sudo mkdir -p /opt/prismatic
sudo mkdir -p /var/lib/prismatic
sudo mkdir -p /var/log/prismatic
sudo mkdir -p /etc/prismatic

# Set ownership
sudo chown -R prismatic:prismatic /opt/prismatic
sudo chown -R prismatic:prismatic /var/lib/prismatic
sudo chown -R prismatic:prismatic /var/log/prismatic
sudo chown -R prismatic:prismatic /etc/prismatic

# Set permissions
sudo chmod 750 /var/lib/prismatic
sudo chmod 755 /opt/prismatic
sudo chmod 755 /etc/prismatic
```

### 2. Deploy Release Binary

The Prismatic release is compiled as a tarball (via `mix release`). Deploy it to `/opt/prismatic`:

```bash
# From your CI/CD pipeline or local development:
mix release --path /opt/prismatic

# Or, if using a pre-built release:
tar -xzf prismatic-0.6.0.tar.gz -C /opt/prismatic

# Verify structure
ls -la /opt/prismatic/
# bin/  lib/  releases/  erts-*/  ...
```

### 3. Configure Environment

Copy and customize the environment file:

```bash
# Copy template
sudo cp rel/systemd/prismatic.env.template /etc/prismatic/prismatic.env

# Edit with production values
sudo nano /etc/prismatic/prismatic.env

# Set restrictive permissions (readable only by prismatic user)
sudo chmod 600 /etc/prismatic/prismatic.env
sudo chown prismatic:prismatic /etc/prismatic/prismatic.env
```

**Critical environment variables to set:**

```bash
# Database
DATABASE_URL=ecto://prismatic:PASSWORD@postgres.example.com:5432/prismatic_prod

# Redis
REDIS_HOST=redis.example.com
REDIS_PASSWORD=your-redis-password

# Phoenix
PHX_HOST=prismatic.example.com
PHX_PORT=4000
PHX_SCHEME=https
SECRET_KEY_BASE=<generate with: mix phx.gen.secret>

# Clustering (if multi-node)
RELEASE_COOKIE=<generate with: openssl rand -base64 32>
```

### 4. Install systemd Units

```bash
# Copy systemd units to /etc/systemd/system
sudo cp rel/systemd/prismatic.service /etc/systemd/system/
sudo cp rel/systemd/prismatic.socket /etc/systemd/system/
sudo cp rel/systemd/prismatic-health-check.timer /etc/systemd/system/
sudo cp rel/systemd/prismatic-health-check.service /etc/systemd/system/

# Copy management script
sudo cp rel/systemd/prismatic-start-stop.sh /opt/prismatic/bin/
sudo chmod +x /opt/prismatic/bin/prismatic-start-stop.sh

# Reload systemd daemon to recognize new units
sudo systemctl daemon-reload

# Verify units are recognized
systemctl list-unit-files | grep prismatic
```

### 5. Set Up Database & Redis

```bash
# PostgreSQL: Create user and database
sudo -u postgres psql <<EOF
CREATE USER prismatic WITH PASSWORD 'your-secure-password';
CREATE DATABASE prismatic_prod OWNER prismatic;
GRANT ALL PRIVILEGES ON DATABASE prismatic_prod TO prismatic;
EOF

# Redis: Configure authentication (if not already)
# Edit /etc/redis/redis.conf, set requirepass, restart Redis
sudo systemctl restart redis

# Run Prismatic database migrations
sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"
```

### 6. Enable & Start Services

```bash
# Enable Prismatic to auto-start on boot
sudo systemctl enable prismatic.service

# Enable health checks (optional)
sudo systemctl enable prismatic-health-check.timer

# Start the service
sudo systemctl start prismatic.service

# Verify startup
sudo systemctl status prismatic.service
sudo journalctl -u prismatic.service -f  # Follow logs
```

## Usage

### Starting / Stopping

```bash
# Start service
sudo systemctl start prismatic.service

# Stop service gracefully
sudo systemctl stop prismatic.service

# Restart service
sudo systemctl restart prismatic.service

# Check status
sudo systemctl status prismatic.service

# View logs
sudo journalctl -u prismatic.service -f
```

### Health Checks

```bash
# Manual health check
curl http://localhost:4000/api/v1/health | jq .

# View timer schedule
sudo systemctl status prismatic-health-check.timer

# View timer logs
sudo journalctl -u prismatic-health-check.service -f

# Manually trigger health check
sudo systemctl start prismatic-health-check.service
```

### Configuration Changes

For configuration changes (DATABASE_URL, REDIS_PASSWORD, etc.):

1. Edit `/etc/prismatic/prismatic.env`
2. Reload systemd: `sudo systemctl daemon-reload`
3. Restart service: `sudo systemctl restart prismatic.service`

For application code changes:

1. Rebuild release: `mix release`
2. Deploy to `/opt/prismatic`
3. Restart service: `sudo systemctl restart prismatic.service`

## Monitoring & Alerting

### Resource Monitoring

```bash
# Monitor memory usage
watch -n 1 'ps aux | grep prismatic | grep -v grep'

# Monitor CPU
top -p $(systemctl show -p MainPID prismatic.service | cut -d= -f2)

# Monitor network connections
netstat -antp | grep LISTEN | grep -E ':4000|:4004'
```

### systemd Integration

```bash
# Get cgroup memory limit
cat /sys/fs/cgroup/system.slice/prismatic.service/memory.max

# Get current memory usage
cat /sys/fs/cgroup/system.slice/prismatic.service/memory.current

# Monitor cgroup statistics
watch cat /sys/fs/cgroup/system.slice/prismatic.service/memory.stat
```

### Log Aggregation

Integrate with log aggregation tools:

```bash
# ELK Stack (Filebeat)
# /etc/filebeat/filebeat.yml:
filebeat.inputs:
  - type: log
    enabled: true
    paths:
      - /var/log/prismatic/*.log

# Datadog Agent
# /etc/datadog-agent/datadog.yaml:
logs_enabled: true
logs_config:
  - type: file
    path: /var/log/prismatic/*.log
    service: prismatic-platform
    source: elixir
```

### Alert Examples

Create alerts in your monitoring system (Prometheus, Datadog, New Relic):

```yaml
# Prometheus alert rule
- alert: PrismaticServiceDown
  expr: up{job="prismatic"} == 0
  for: 2m
  annotations:
    summary: "Prismatic service is down"

- alert: PrismaticHighMemory
  expr: container_memory_usage_bytes{pod="prismatic"} > 2e9
  for: 5m
  annotations:
    summary: "Prismatic memory usage exceeds 2GB"

- alert: PrismaticHealthCheckFailed
  expr: prismatic_health_check_status != 0
  for: 1m
  annotations:
    summary: "Prismatic health check failed"
```

## Troubleshooting

### Service fails to start

```bash
# Check logs
sudo journalctl -u prismatic.service -n 50 --no-pager

# Common issues:
# 1. Database unreachable: Check DATABASE_URL in /etc/prismatic/prismatic.env
#    $ psql $DATABASE_URL -c "SELECT 1"
# 2. Redis unreachable: Check REDIS_HOST, REDIS_PASSWORD
#    $ redis-cli -h $REDIS_HOST ping
# 3. Port already in use: Check if another process is listening on 4000
#    $ netstat -antp | grep 4000
# 4. File permissions: Check /opt/prismatic and /etc/prismatic ownership
#    $ ls -la /opt/prismatic /etc/prismatic
```

### Service restarts frequently

```bash
# Check restart policy
systemctl show -p Restart -p RestartSec prismatic.service

# Check for crash logs
sudo journalctl -u prismatic.service -n 100 --no-pager | grep -i error

# Common issues:
# 1. Out of memory: Check memory limit vs actual usage
#    $ cat /sys/fs/cgroup/system.slice/prismatic.service/memory.current
# 2. Database connection pool exhausted: Increase DB_POOL_SIZE
# 3. Oban job failures: Check application logs for failing background jobs
```

### High memory usage

```bash
# Check memory limit and current usage
systemctl show -p MemoryLimit prismatic.service
cat /sys/fs/cgroup/system.slice/prismatic.service/memory.current

# Increase memory limit if needed
sudo systemctl edit prismatic.service
# Add/modify: MemoryLimit=3G
sudo systemctl restart prismatic.service

# Profile memory usage
# Option 1: Use :observer in Erlang
#   $ /opt/prismatic/bin/prismatic remote_console
#   1> observer.start().
# Option 2: Use systemd memory accounting
#   $ systemctl show -p MemoryDetails prismatic.service
```

### Slow startup / migrations timing out

```bash
# Check database migration status
sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrations_status()"

# Increase startup timeout if migrations take >30s
sudo systemctl edit prismatic.service
# Modify: TimeoutStartSec=60
sudo systemctl daemon-reload
sudo systemctl restart prismatic.service

# Manually run migrations
sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"
```

### Health check failures

```bash
# Manual health check
curl -v http://localhost:4000/api/v1/health

# Check if endpoint is responding
curl -i http://localhost:4000/api/v1/health

# Check database connectivity from Prismatic
sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Repo.query!(\"SELECT 1\") |> IO.inspect()"

# Check Redis connectivity
sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Cache.Redis.ping() |> IO.inspect()"
```

## Security Hardening

### AppArmor Profile (Optional)

```bash
# Create /etc/apparmor.d/opt.prismatic
sudo cp rel/systemd/apparmor-prismatic /etc/apparmor.d/opt.prismatic
sudo apparmor_parser -r /etc/apparmor.d/opt.prismatic
```

### SELinux Policy (Optional)

```bash
# Create custom SELinux policy for Prismatic
# (Requires audit2allow, policycoreutils)
sudo semanage fcontext -a -t var_lib_t "/var/lib/prismatic(/.*)?"
sudo restorecon -Rv /var/lib/prismatic
```

### Firewall Rules

```bash
# UFW (Ubuntu)
sudo ufw allow from 127.0.0.1 to 127.0.0.1 port 4000  # Localhost only
sudo ufw allow from 10.0.0.0/8 to any port 4000       # Internal network (adjust CIDR)

# iptables
sudo iptables -I INPUT -i lo -p tcp --dport 4000 -j ACCEPT
sudo iptables -I INPUT -s 10.0.0.0/8 -p tcp --dport 4000 -j ACCEPT
sudo iptables -I INPUT -p tcp --dport 4000 -j DROP
```

### Audit Logging

```bash
# Monitor access to sensitive files
sudo auditctl -w /etc/prismatic/prismatic.env -p wa -k prismatic_env_changes
sudo auditctl -w /opt/prismatic -p wa -k prismatic_release_changes

# View audit logs
sudo ausearch -k prismatic_env_changes | tail -20
```

## Advanced: Multi-Node Clustering

For distributed Prismatic deployments, configure clustering:

```bash
# /etc/prismatic/prismatic.env on all nodes:
RELEASE_COOKIE=your-shared-cookie-here

# DNS-based discovery (Kubernetes):
LIBCLUSTER_STRATEGY=dns
LIBCLUSTER_TOPOLOGY=prismatic_cluster

# Manual node list (advanced):
LIBCLUSTER_STRATEGY=manual
LIBCLUSTER_NODES="prismatic@node1,prismatic@node2,prismatic@node3"
```

Verify clustering:

```bash
# From any Prismatic node:
/opt/prismatic/bin/prismatic remote_console

# In the console:
1> Node.list()
[:prismatic@node2, :prismatic@node3]

2> :observer.start()
# Visual cluster topology
```

## Performance Tuning

### CPU Limits

For high-throughput deployments, increase CPU quota:

```bash
# Check current quota
systemctl show -p CPUQuota prismatic.service

# Edit to increase
sudo systemctl edit prismatic.service
# Modify: CPUQuota=400%  (4 cores)

# Apply
sudo systemctl daemon-reload
sudo systemctl restart prismatic.service
```

### Memory Tuning

```bash
# Monitor memory footprint
watch -n 1 'cat /sys/fs/cgroup/system.slice/prismatic.service/memory.{current,max}'

# Adjust MemoryLimit based on workload
sudo systemctl edit prismatic.service
# Modify: MemoryLimit=3G or 4G

# Configure swappiness (prevent swap usage)
echo vm.swappiness=10 | sudo tee -a /etc/sysctl.conf
sudo sysctl -p
```

### Database Connection Pooling

Tune in /etc/prismatic/prismatic.env:

```bash
# Increase for high concurrency
DB_POOL_SIZE=30

# Adjust backpressure thresholds
DB_QUEUE_TARGET=100
DB_QUEUE_INTERVAL=500
```

## Maintenance

### Regular Tasks

```bash
# Weekly: Check disk usage
df -h /opt/prismatic /var/lib/prismatic /var/log/prismatic

# Monthly: Rotate logs
sudo journalctl --vacuum=30d

# Quarterly: Update release
# 1. Build new release: mix release
# 2. Deploy: tar -xzf prismatic-X.Y.Z.tar.gz -C /opt/prismatic
# 3. Restart: sudo systemctl restart prismatic.service
```

### Backup Strategy

```bash
# Backup application release (immutable)
sudo tar -czf /backup/prismatic-release-$(date +%Y%m%d).tar.gz \
  -C /opt prismatic

# Backup configuration
sudo tar -czf /backup/prismatic-config-$(date +%Y%m%d).tar.gz \
  -C /etc prismatic

# Backup persistent state (if applicable)
sudo tar -czf /backup/prismatic-state-$(date +%Y%m%d).tar.gz \
  -C /var/lib prismatic
```

## References

- **systemd Documentation**: https://www.freedesktop.org/software/systemd/man/
- **Erlang/OTP Production Guide**: https://www.erlang.org/doc/system_principles/system_principles.html
- **Elixir Releases**: https://hexdocs.pm/mix/Mix.Tasks.Release.html
- **Phoenix Deployment**: https://hexdocs.pm/phoenix/deployment.html
- **Prismatic Platform Docs**: https://github.com/korczis/prismatic-platform

## Support

For issues or questions:

1. Check systemd logs: `journalctl -u prismatic.service`
2. Review this guide's Troubleshooting section
3. Consult Prismatic platform documentation
4. Open an issue on GitHub: https://github.com/korczis/prismatic-platform/issues
