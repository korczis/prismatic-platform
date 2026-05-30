# Prismatic Platform systemd Service Suite - Complete Index

**Version**: 1.0.0 | **Date**: 2026-05-30 | **Location**: `/rel/systemd/`

## File Structure (10 files, 3,258 lines, 132 KB)

### Systemd Service Units (4 files)

1. **prismatic.service** (533 lines)
   - Main application service with 40+ security hardening options
   - Includes detailed inline documentation for every setting
   - Configured for Erlang/OTP, multi-app umbrella, graceful shutdown
   - Resource limits: 2GB memory, 200% CPU (2 cores), 2000 processes

2. **prismatic.socket** (149 lines)
   - Optional socket activation for lazy startup
   - TCP socket binding on localhost:4000
   - Useful for development, optional for production

3. **prismatic-health-check.timer** (82 lines)
   - Periodic health check scheduler
   - Runs every 5 minutes (configurable)
   - Integrates with systemd timers framework

4. **prismatic-health-check.service** (119 lines)
   - One-shot health check runner
   - Calls /api/v1/health endpoint
   - Logs results to systemd journal

### Configuration & Scripts (2 files)

5. **prismatic.env.template** (519 lines)
   - Comprehensive environment configuration template
   - 60+ documented variables with examples, rationale, defaults
   - Covers: Erlang/OTP, Phoenix, Database, Redis, Observability, Clustering
   - Copy to /etc/prismatic/prismatic.env and customize for your deployment
   - Security notes and best practices throughout

6. **prismatic-start-stop.sh** (306 lines)
   - Production-ready management script
   - Commands: start, stop, restart, status, logs
   - Features: graceful shutdown, health checks, error handling, logging
   - Exit codes: 0=success, 1=error, 2=timeout, 3=health fail, 4=state error

### Documentation (4 guides)

7. **README.md** (389 lines)
   - Suite overview and quick start (1-minute installation)
   - Architecture explanation and file descriptions
   - Configuration, deployment scenarios, monitoring, troubleshooting
   - Security features, monitoring integration, references

8. **SYSTEMD_DEPLOYMENT.md** (461 lines)
   - Complete deployment guide with step-by-step instructions
   - Installation checklist (6 phases)
   - Usage examples and common operations
   - Comprehensive troubleshooting section with solutions
   - Security hardening, clustering, performance tuning, maintenance

9. **QUICK_REFERENCE.md** (164 lines)
   - Quick lookup for common operations
   - Installation checklist, common commands, environment variables
   - File locations, health checks, troubleshooting quick starts
   - Performance monitoring, security checklist
   - Configuration examples (dev/prod/cluster)

10. **SECURITY_HARDENING.md** (536 lines)
    - Defense-in-depth security guide with 10 layers of hardening
    - Explains each security option and its rationale
    - AppArmor/SELinux profiles, seccomp filters, firewall integration
    - Secret management, audit logging, compliance checklists
    - Deployment validation script, threat models, mitigations

## Quick Navigation

### I need to...

**Deploy Prismatic for the first time**
→ Start with [README.md](README.md) (overview)
→ Follow [SYSTEMD_DEPLOYMENT.md](SYSTEMD_DEPLOYMENT.md) (step-by-step)

**Remember common commands**
→ [QUICK_REFERENCE.md](QUICK_REFERENCE.md) (all common tasks in one place)

**Start/stop/manage the service**
→ Use `systemctl` directly OR review [QUICK_REFERENCE.md](QUICK_REFERENCE.md#common-commands)

**Troubleshoot a problem**
→ [QUICK_REFERENCE.md#troubleshooting](QUICK_REFERENCE.md) (quick starts)
→ [SYSTEMD_DEPLOYMENT.md#troubleshooting](SYSTEMD_DEPLOYMENT.md) (comprehensive)

**Harden security for production**
→ [SECURITY_HARDENING.md](SECURITY_HARDENING.md) (10 security layers)

**Understand the architecture**
→ [README.md#architecture](README.md) (service design patterns)

**Monitor and observe the service**
→ [README.md#monitoring--observability](README.md)
→ [SYSTEMD_DEPLOYMENT.md#monitoring--alerting](SYSTEMD_DEPLOYMENT.md)

**Configure environment variables**
→ [prismatic.env.template](prismatic.env.template) (all variables documented)
→ [QUICK_REFERENCE.md#environment-variables](QUICK_REFERENCE.md) (required variables)

**Understand what security features are enabled**
→ [prismatic.service](prismatic.service) (inline documentation in unit file)
→ [SECURITY_HARDENING.md](SECURITY_HARDENING.md) (detailed explanation)

## Files at a Glance

| File | Type | Purpose | Size |
|------|------|---------|------|
| prismatic.service | unit | Main service (40+ hardening options) | 19 KB |
| prismatic.socket | unit | Optional socket activation | 4.8 KB |
| prismatic-health-check.timer | unit | Health check scheduler | 2.6 KB |
| prismatic-health-check.service | unit | Health check runner | 3.9 KB |
| prismatic.env.template | config | Environment template (60+ vars) | 18 KB |
| prismatic-start-stop.sh | script | Management script | 9 KB |
| README.md | docs | Overview & quick start | 13 KB |
| SYSTEMD_DEPLOYMENT.md | docs | Complete deployment guide | 15 KB |
| QUICK_REFERENCE.md | docs | Common operations | 5.5 KB |
| SECURITY_HARDENING.md | docs | Security deep-dive | 17 KB |

## Key Features

### Systemd Units
- ✓ Type=simple with Restart=on-failure (native OTP management)
- ✓ Graceful shutdown with ExecStop
- ✓ Health checks (periodic via timer)
- ✓ Journal logging integration
- ✓ Resource limits (memory, CPU, processes)
- ✓ Security hardening (40+ options)

### Configuration
- ✓ 60+ environment variables
- ✓ Database (PostgreSQL), cache (Redis), observability
- ✓ Erlang/OTP clustering support
- ✓ Performance tuning options
- ✓ All variables documented with examples

### Security
- ✓ Non-root execution (privilege separation)
- ✓ Read-only filesystem (ProtectSystem=strict)
- ✓ Namespace isolation (PrivateTmp, PrivateDevices)
- ✓ Capability dropping
- ✓ Address family filtering
- ✓ Audit logging support
- ✓ AppArmor/SELinux integration

### Documentation
- ✓ Complete deployment guide (installation → production)
- ✓ Security hardening guide (10 layers)
- ✓ Quick reference (common operations)
- ✓ Troubleshooting (with solutions)
- ✓ Inline documentation in every file

## Compatibility

- **Prismatic**: 0.6.0+
- **Erlang/OTP**: 24.0+ (included in release)
- **systemd**: 230+ (modern features)
- **Linux**: Any with systemd (Ubuntu 20.04+, CentOS 8+, Debian 11+)
- **Database**: PostgreSQL 13+ (Ecto)
- **Cache**: Redis 6+ (Distributed state, sessions)

## Installation (5-Minute Summary)

```bash
# 1. Create user & directories
sudo useradd --system prismatic
sudo mkdir -p /opt/prismatic /var/lib/prismatic /var/log/prismatic /etc/prismatic

# 2. Deploy release
tar -xzf prismatic-0.6.0.tar.gz -C /opt/prismatic

# 3. Configure environment
cp prismatic.env.template /etc/prismatic/prismatic.env
nano /etc/prismatic/prismatic.env  # Edit DATABASE_URL, REDIS_HOST, etc.
chmod 600 /etc/prismatic/prismatic.env

# 4. Install systemd units
sudo cp *.service *.timer /etc/systemd/system/
sudo systemctl daemon-reload

# 5. Migrate database & start
sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"
sudo systemctl enable prismatic.service
sudo systemctl start prismatic.service

# 6. Verify
curl http://localhost:4000/api/v1/health
sudo systemctl status prismatic.service
```

For detailed instructions, see [SYSTEMD_DEPLOYMENT.md](SYSTEMD_DEPLOYMENT.md).

## Common Commands

```bash
# Start/stop/restart
sudo systemctl {start,stop,restart} prismatic

# Status and logs
sudo systemctl status prismatic
sudo journalctl -u prismatic -f

# Health check
curl http://localhost:4000/api/v1/health | jq .

# Edit configuration
sudo nano /etc/prismatic/prismatic.env
sudo systemctl restart prismatic

# Debug
/opt/prismatic/bin/prismatic remote_console
```

See [QUICK_REFERENCE.md](QUICK_REFERENCE.md) for more.

## Documentation Navigation

### For Deployment Teams
1. Start: [README.md](README.md) - Understand the suite
2. Install: [SYSTEMD_DEPLOYMENT.md](SYSTEMD_DEPLOYMENT.md) - Step-by-step
3. Reference: [QUICK_REFERENCE.md](QUICK_REFERENCE.md) - Common tasks

### For Operations
1. Start: [QUICK_REFERENCE.md](QUICK_REFERENCE.md) - Common commands
2. Troubleshoot: [SYSTEMD_DEPLOYMENT.md#troubleshooting](SYSTEMD_DEPLOYMENT.md) - Solutions
3. Monitor: [README.md#monitoring](README.md) - Observability setup

### For Security Teams
1. Review: [SECURITY_HARDENING.md](SECURITY_HARDENING.md) - 10 security layers
2. Validate: [prismatic.service](prismatic.service) - Inspect hardening options
3. Integrate: AppArmor/SELinux/firewall sections in guides

### For Developers
1. Understand: [README.md#architecture](README.md) - Service design
2. Configure: [prismatic.env.template](prismatic.env.template) - All variables
3. Debug: Remote console examples in guides

## Support & References

- **systemd docs**: https://www.freedesktop.org/software/systemd/man/
- **Erlang/OTP**: https://www.erlang.org/doc/system_principles/
- **Phoenix deployment**: https://hexdocs.pm/phoenix/deployment.html
- **Prismatic repo**: https://github.com/korczis/prismatic-platform
- **Issues/help**: https://github.com/korczis/prismatic-platform/issues

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-05-30 | Initial release: 4 units, 2 scripts, 4 guides |

## Checklist: Before Going to Production

- [ ] Database (PostgreSQL 13+) provisioned and accessible
- [ ] Redis (6+) provisioned and accessible
- [ ] Linux user `prismatic` created
- [ ] Directories created and ownership set
- [ ] Release binary deployed to `/opt/prismatic`
- [ ] Environment file configured: `/etc/prismatic/prismatic.env`
- [ ] Database migrations run successfully
- [ ] Systemd units installed and daemon reloaded
- [ ] Service starts and reaches "active" state
- [ ] Health endpoint responds (curl /api/v1/health)
- [ ] Logs are appearing in journalctl
- [ ] Security hardening reviewed and customized
- [ ] Monitoring and alerting configured
- [ ] Firewall rules in place
- [ ] Backup strategy defined

See [SYSTEMD_DEPLOYMENT.md](SYSTEMD_DEPLOYMENT.md) for complete installation.

---

**Built with**: systemd | Erlang/OTP | Elixir | Phoenix
**Created by**: Tomáš Korcak (korczis@gmail.com)
**License**: Same as Prismatic Platform (GHL)
