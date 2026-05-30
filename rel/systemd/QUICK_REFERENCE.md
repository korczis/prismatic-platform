# Prismatic systemd - Quick Reference

## Installation Checklist

- [ ] Create `prismatic` user: `sudo useradd --system prismatic`
- [ ] Create directories: `/opt/prismatic`, `/var/lib/prismatic`, `/var/log/prismatic`, `/etc/prismatic`
- [ ] Deploy release: `tar -xzf prismatic-*.tar.gz -C /opt/prismatic`
- [ ] Configure environment: Copy `prismatic.env.template` to `/etc/prismatic/prismatic.env` and edit
- [ ] Set permissions: `sudo chmod 600 /etc/prismatic/prismatic.env`
- [ ] Copy systemd units: `sudo cp rel/systemd/*.service rel/systemd/*.timer /etc/systemd/system/`
- [ ] Reload systemd: `sudo systemctl daemon-reload`
- [ ] Run migrations: `sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"`
- [ ] Enable service: `sudo systemctl enable prismatic.service`
- [ ] Start service: `sudo systemctl start prismatic.service`
- [ ] Verify: `sudo systemctl status prismatic.service`

## Common Commands

| Task | Command |
|------|---------|
| Start | `sudo systemctl start prismatic` |
| Stop | `sudo systemctl stop prismatic` |
| Restart | `sudo systemctl restart prismatic` |
| Status | `sudo systemctl status prismatic` |
| View logs | `sudo journalctl -u prismatic -f` |
| Edit config | `sudo nano /etc/prismatic/prismatic.env` |
| Check health | `curl http://localhost:4000/api/v1/health` |
| View unit | `sudo systemctl cat prismatic` |
| Edit unit | `sudo systemctl edit prismatic` |

## Environment Variables (Required)

```bash
# Database
DATABASE_URL=ecto://user:pass@host:5432/prismatic_prod

# Redis
REDIS_HOST=localhost
REDIS_PORT=6379
REDIS_PASSWORD=your-password

# Phoenix
PHX_HOST=localhost:4000
PHX_PORT=4000
SECRET_KEY_BASE=$(mix phx.gen.secret)

# Clustering (multi-node only)
RELEASE_COOKIE=$(openssl rand -base64 32)
```

## File Locations

| Item | Path |
|------|------|
| Release binary | `/opt/prismatic` |
| Configuration | `/etc/prismatic/prismatic.env` |
| Persistent data | `/var/lib/prismatic` |
| Logs | Journal (systemd) |
| Service unit | `/etc/systemd/system/prismatic.service` |
| Management script | `/opt/prismatic/bin/prismatic-start-stop.sh` |

## Health Check

```bash
# Automated (every 5 minutes)
sudo systemctl enable prismatic-health-check.timer

# Manual
curl http://localhost:4000/api/v1/health | jq .
```

## Troubleshooting

### Service won't start
```bash
# Check logs
journalctl -u prismatic -n 50 --no-pager

# Check database
psql $DATABASE_URL -c "SELECT 1"

# Check Redis
redis-cli -h $REDIS_HOST ping

# Check port
lsof -i :4000
```

### High memory usage
```bash
# Increase limit
sudo systemctl edit prismatic.service
# Add/change: MemoryLimit=3G
sudo systemctl restart prismatic
```

### Slow startup
```bash
# Check migrations
sudo -u prismatic /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrations_status()"

# Increase timeout
sudo systemctl edit prismatic.service
# Change: TimeoutStartSec=60
sudo systemctl restart prismatic
```

## Performance Monitoring

```bash
# Memory usage
watch cat /sys/fs/cgroup/system.slice/prismatic.service/memory.current

# CPU quota
systemctl show -p CPUQuota prismatic

# Process info
ps aux | grep prismatic

# Network connections
netstat -antp | grep :4000
```

## Log Analysis

```bash
# Last 50 lines
journalctl -u prismatic -n 50 --no-pager

# Follow in real-time
journalctl -u prismatic -f

# Last hour
journalctl -u prismatic --since "1 hour ago"

# Errors only
journalctl -u prismatic -p err

# Search for pattern
journalctl -u prismatic | grep "pattern"
```

## Security Checklist

- [ ] Environment file permissions: `chmod 600 /etc/prismatic/prismatic.env`
- [ ] User: Service runs as non-root `prismatic` user
- [ ] AppArmor / SELinux: Configure if enforced
- [ ] Firewall: Restrict port 4000 to trusted networks
- [ ] Database password: Use strong password, rotate quarterly
- [ ] Redis password: Use strong password if public network
- [ ] SECRET_KEY_BASE: Use `mix phx.gen.secret`, rotate on compromise
- [ ] Audit logging: Monitor `/etc/prismatic` and `/opt/prismatic` changes
- [ ] Backups: Regular backup of `/etc/prismatic/prismatic.env`

## Configuration Examples

### Development (localhost)
```bash
PHX_HOST=localhost:4000
PHX_PORT=4000
PHX_SCHEME=http
DATABASE_URL=ecto://postgres:password@localhost:5432/prismatic_dev
REDIS_HOST=localhost
LOG_LEVEL=debug
```

### Production (HTTPS reverse proxy)
```bash
PHX_HOST=prismatic.example.com
PHX_PORT=4000
PHX_SCHEME=https
DATABASE_URL=ecto://prismatic:STRONG_PASSWORD@postgres.prod:5432/prismatic_prod
REDIS_HOST=redis.prod
REDIS_PASSWORD=STRONG_REDIS_PASSWORD
LOG_LEVEL=warn
```

### Multi-node cluster
```bash
# On all nodes, same:
RELEASE_COOKIE=shared-cookie
LIBCLUSTER_STRATEGY=dns

# On each node, unique:
NODENAME=prismatic@node1
RELEASE_NODE=prismatic@node1.internal
```

## Cgroup Resource Limits

Current defaults:
- Memory: 2GB
- CPU: 200% (2 cores)
- Max processes: 2000

Adjust in `/etc/systemd/system/prismatic.service.d/override.conf`:

```ini
[Service]
MemoryLimit=3G
CPUQuota=300%
TasksMax=3000
```

Then: `sudo systemctl daemon-reload && sudo systemctl restart prismatic`

## Clustering Status

```bash
# Check cluster members
/opt/prismatic/bin/prismatic remote_console
1> Node.list()

# Monitor in observer
1> :observer.start()
```

## Getting Help

1. **Check logs**: `journalctl -u prismatic -n 100`
2. **Check status**: `systemctl status prismatic`
3. **Check connectivity**: `curl -v http://localhost:4000/api/v1/health`
4. **Review guide**: This file and `SYSTEMD_DEPLOYMENT.md`
5. **Open issue**: https://github.com/korczis/prismatic-platform/issues
