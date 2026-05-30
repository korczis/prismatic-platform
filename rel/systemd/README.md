# Prismatic Platform - systemd Service Suite

Production-ready systemd service units, configuration templates, and documentation for deploying the Prismatic Platform on Linux systems.

## Overview

This directory contains everything needed to run Prismatic as a managed system service:

- **Service units** (.service, .socket, .timer) with detailed inline documentation
- **Configuration templates** for environment setup
- **Management scripts** for start/stop/restart with health checks
- **Comprehensive guides** for deployment, security, and troubleshooting

## Files

### Core Service Units

| File | Purpose | Type |
|------|---------|------|
| `prismatic.service` | Main application service (Erlang/OTP node running 92+ apps) | systemd unit |
| `prismatic.socket` | Optional socket activation for lazy startup | systemd unit |
| `prismatic-health-check.timer` | Periodic health check scheduler | systemd timer |
| `prismatic-health-check.service` | One-shot health check runner | systemd unit |

### Configuration & Scripts

| File | Purpose |
|------|---------|
| `prismatic.env.template` | Environment configuration template (copy to /etc/prismatic/prismatic.env) |
| `prismatic-start-stop.sh` | Management script for start/stop/restart operations |

### Documentation

| File | Purpose |
|------|---------|
| `SYSTEMD_DEPLOYMENT.md` | Complete deployment guide (installation, usage, monitoring, troubleshooting) |
| `QUICK_REFERENCE.md` | Quick reference for common operations and commands |
| `SECURITY_HARDENING.md` | Security hardening guide with defense-in-depth strategies |
| `README.md` | This file |

## Quick Start

### 1-Minute Installation

```bash
# Create system user
sudo useradd --system prismatic

# Create directories
sudo mkdir -p /opt/prismatic /var/lib/prismatic /var/log/prismatic /etc/prismatic
sudo chown -R prismatic:prismatic /var/lib/prismatic /var/log/prismatic /etc/prismatic

# Deploy release (from your build pipeline)
tar -xzf prismatic-0.6.0.tar.gz -C /opt/prismatic

# Configure environment
cp prismatic.env.template /etc/prismatic/prismatic.env
# Edit: nano /etc/prismatic/prismatic.env (set DATABASE_URL, REDIS_HOST, etc.)
chmod 600 /etc/prismatic/prismatic.env

# Install systemd units
sudo cp *.service *.timer /etc/systemd/system/
sudo systemctl daemon-reload

# Run migrations
sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"

# Start service
sudo systemctl enable prismatic.service
sudo systemctl start prismatic.service

# Verify
sudo systemctl status prismatic.service
curl http://localhost:4000/api/v1/health
```

### Common Operations

```bash
# Start/stop/restart
sudo systemctl {start,stop,restart} prismatic

# View status and logs
sudo systemctl status prismatic
sudo journalctl -u prismatic -f

# Check health
curl http://localhost:4000/api/v1/health | jq .

# Edit configuration
sudo nano /etc/prismatic/prismatic.env
sudo systemctl restart prismatic
```

See **QUICK_REFERENCE.md** for more commands.

## Architecture

### Service Design

The Prismatic systemd service implements several architectural patterns:

#### 1. Type=simple with Restart=on-failure

- Erlang/OTP VM manages its own process lifetime
- systemd watches the BEAM process
- On crash, systemd restarts (with exponential backoff)
- Essential for high-availability deployments

#### 2. Graceful Shutdown (ExecStop)

The service implements a two-phase shutdown:

```
SIGTERM → ExecStop script
  ↓
Erlang OTP shutdown handlers
  ↓
App supervision tree cleanup (drain connections, finish jobs)
  ↓
BEAM VM exit (all processes stopped)
  ↓
systemd considers service "inactive"
```

If shutdown takes longer than `TimeoutStopSec` (15s), systemd sends SIGKILL.

#### 3. Security Hardening

**Enabled by default**:
- Non-root user (privilege separation)
- Read-only filesystem (ProtectSystem=strict)
- Capability dropping (no raw sockets, module loading, etc.)
- Namespace isolation (PrivateTmp, PrivateDevices)
- Address family filtering (TCP, Unix sockets only)
- Resource limits (2GB memory, 2 cores CPU)

See **SECURITY_HARDENING.md** for deep-dive and additional hardening options.

#### 4. Multi-App Umbrella Support

Prismatic is a 92-app umbrella running in a single Erlang node:

```erlang
Applications included in release:
  prismatic           % Core engine
  prismatic_web       % Main Phoenix app (port 4000)
  prismatic_api       % REST API (port 4004)
  prismatic_agents    % Agent orchestration
  prismatic_academy   % Interactive learning
  prismatic_osint_core % Intelligence gathering
  prismatic_crawler   % Web crawling
  prismatic_safety    % Safety monitoring (transient, restarts independently)
  % ... 84 more applications
```

All apps start/stop together as a single service. If an app fails:
- Its supervisor restarts it (before systemd even notices)
- If supervisor fails, systemd restarts entire node

## Configuration

### Essential Variables

See `prismatic.env.template` for all options. Minimum production config:

```bash
# Database (PostgreSQL 13+)
DATABASE_URL=ecto://user:password@postgres.example.com:5432/prismatic_prod

# Cache (Redis 6+)
REDIS_HOST=redis.example.com
REDIS_PASSWORD=strong-password

# Phoenix web endpoint
PHX_HOST=prismatic.example.com
PHX_PORT=4000
PHX_SCHEME=https
SECRET_KEY_BASE=$(mix phx.gen.secret)

# Distributed clustering (if multi-node)
RELEASE_COOKIE=$(openssl rand -base64 32)

# Observability
LOG_LEVEL=warn
OTEL_SERVICE_NAME=prismatic-platform
```

### Resource Tuning

In `/etc/systemd/system/prismatic.service.d/override.conf`:

```ini
[Service]
# Memory: Adjust based on workload
MemoryLimit=3G          # Increase for heavy OSINT workloads

# CPU: Adjust for deployment size
CPUQuota=400%           # 4 cores (increase for high-throughput)

# Connections: For high concurrency
TasksMax=4000           # More processes

# Startup: For slow databases
TimeoutStartSec=60      # Longer timeout for migrations
```

Apply changes:
```bash
sudo systemctl daemon-reload
sudo systemctl restart prismatic.service
```

## Deployment Scenarios

### Single-Node Development

```bash
DATABASE_URL=ecto://postgres:postgres@localhost:5432/prismatic_dev
REDIS_HOST=localhost
PHX_HOST=localhost:4000
LOG_LEVEL=debug

# No clustering needed
```

### High-Availability Production (Multiple Nodes)

```bash
# On all nodes:
RELEASE_COOKIE=shared-cookie
LIBCLUSTER_STRATEGY=dns          # DNS-based discovery

# On each node:
NODENAME=prismatic@node1
PHX_HOST=prismatic.example.com   # Same for all (reverse proxy routes)

# Database (shared PostgreSQL)
DATABASE_URL=ecto://prismatic:pwd@postgres.rds:5432/prismatic_prod

# Cache (shared Redis)
REDIS_HOST=redis.elasticache:6379

# SystemD units on each node start independently; libcluster brings them together
```

### Kubernetes Deployment (Helm)

For Kubernetes, adapt the systemd approach:
- Replace systemd units with Kubernetes Deployment
- Use ConfigMap for environment variables
- Use persistent volumes for /var/lib/prismatic
- Service discovery via DNS (Kubernetes DNS)

See: `/opt/prismatic/docs/kubernetes-deployment.md` (not in this suite).

## Monitoring & Observability

### Health Endpoint

```bash
curl -s http://localhost:4000/api/v1/health | jq .
# Returns:
# {
#   "status": "ok|degraded|critical",
#   "uptime_seconds": 3600,
#   "memory_percent": 45,
#   "database_latency_ms": 3,
#   "redis_latency_ms": 1,
#   "worker_queue_depth": 42,
#   ...
# }
```

### Periodic Health Checks

Enable the timer to run health checks every 5 minutes:

```bash
sudo systemctl enable prismatic-health-check.timer
sudo systemctl start prismatic-health-check.timer

# View check results
journalctl -u prismatic-health-check.service -f
```

### Resource Monitoring

```bash
# Memory usage (live)
watch cat /sys/fs/cgroup/system.slice/prismatic.service/memory.current

# CPU quota and usage
systemctl show -p CPUQuota prismatic.service
cat /sys/fs/cgroup/system.slice/prismatic.service/cpu.stat

# Process info
ps aux | grep prismatic
lsof -i :4000 -i :4004
```

### Log Aggregation

Systemd journal integrates with log aggregators:

```bash
# View all logs
journalctl -u prismatic --since "1 hour ago" -f

# Parse JSON logs (if configured)
journalctl -u prismatic -o json | jq '.MESSAGE' | jq -r .

# Export to external system
journalctl -u prismatic -o json | curl -X POST -d @- http://elasticsearch:9200/_bulk
```

## Troubleshooting

### Service Won't Start

1. Check logs:
   ```bash
   journalctl -u prismatic.service -n 50 --no-pager
   ```

2. Verify dependencies:
   ```bash
   psql $DATABASE_URL -c "SELECT 1"  # Database
   redis-cli -h $REDIS_HOST ping     # Redis
   ```

3. Check file permissions:
   ```bash
   ls -la /opt/prismatic /etc/prismatic /var/lib/prismatic
   ```

4. Run migrations manually:
   ```bash
   sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"
   ```

### High Memory Usage

```bash
# Check limit
systemctl show -p MemoryLimit prismatic.service

# Current usage
cat /sys/fs/cgroup/system.slice/prismatic.service/memory.current

# Increase limit if needed
sudo systemctl edit prismatic.service
# Modify: MemoryLimit=4G
sudo systemctl daemon-reload && sudo systemctl restart prismatic.service
```

### Slow Startup

```bash
# Check for long-running migrations
sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrations_status()"

# Increase timeout
sudo systemctl edit prismatic.service
# Modify: TimeoutStartSec=60
sudo systemctl daemon-reload && sudo systemctl restart prismatic.service
```

See **SYSTEMD_DEPLOYMENT.md** for comprehensive troubleshooting.

## Security

### Security-By-Default

The Prismatic systemd configuration includes:

- **Non-root execution** (privilege separation)
- **Read-only root filesystem** (prevent persistence attacks)
- **Capability dropping** (no raw sockets, kernel modules, etc.)
- **Namespace isolation** (private tmp, devices, home)
- **Network restrictions** (TCP/IPv6 only, no raw packets)
- **Resource limits** (prevent resource exhaustion attacks)
- **Audit logging** (track configuration changes)

### Additional Hardening

See **SECURITY_HARDENING.md** for:

- seccomp syscall filtering
- AppArmor / SELinux integration
- Secret management best practices
- Firewall configuration
- Compliance checklists (OWASP, CIS)

## References

### Official Documentation

- **systemd Manual**: https://www.freedesktop.org/software/systemd/man/
- **Erlang/OTP**: https://www.erlang.org/doc
- **Elixir Releases**: https://hexdocs.pm/mix/Mix.Tasks.Release.html
- **Phoenix Deployment**: https://hexdocs.pm/phoenix/deployment.html

### Guides in This Suite

1. **SYSTEMD_DEPLOYMENT.md** - Complete deployment walkthrough
2. **QUICK_REFERENCE.md** - Common commands and operations
3. **SECURITY_HARDENING.md** - Security best practices and hardening
4. **README.md** - This file

### External Resources

- **Red Hat SELinux Guide**: https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/8/html/security_hardening/
- **OWASP Top 10**: https://owasp.org/www-project-top-ten/
- **CIS Linux Benchmark**: https://www.cisecurity.org/cis-benchmarks/

## Support

### Getting Help

1. **Check logs**: `journalctl -u prismatic -n 100`
2. **Review guides**: Start with QUICK_REFERENCE.md, then SYSTEMD_DEPLOYMENT.md
3. **Troubleshoot**: See SYSTEMD_DEPLOYMENT.md troubleshooting section
4. **Security issues**: See SECURITY_HARDENING.md
5. **Report bugs**: https://github.com/korczis/prismatic-platform/issues

### Debugging

Enable debug logging:

```bash
sudo systemctl edit prismatic.service
# Add: Environment="RUST_LOG=debug"
sudo systemctl restart prismatic.service
journalctl -u prismatic.service -f
```

Remote access to running Prismatic node:

```bash
/opt/prismatic/bin/prismatic remote_console
# IEx prompt appears
1> :observer.start()  # Visual monitoring
```

## Contributing

Improvements to systemd configuration, documentation, or security hardening are welcome.

Contribution guidelines:
1. Test changes on both single-node and multi-node deployments
2. Verify security hardening doesn't break functionality
3. Update documentation to reflect changes
4. Add regression tests if applicable

## License

Same as Prismatic Platform (see LICENSE file in root).

---

**Version**: 1.0.0  
**Last Updated**: 2026-05-30  
**Compatibility**: Prismatic 0.6.0+, Linux with systemd 230+, PostgreSQL 13+, Redis 6+  
**Maintainer**: Tomáš Korcak (korczis@gmail.com)
