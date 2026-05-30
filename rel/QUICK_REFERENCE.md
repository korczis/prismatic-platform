# Prismatic Platform - Release Quick Reference

## Build

```bash
# Production
MIX_ENV=prod make release-prod

# Staging
MIX_ENV=staging make release-staging

# Development
MIX_ENV=dev make release-dev
```

## Deploy

```bash
# Extract to /opt/prismatic
tar xzf _build/prod/rel/prismatic/releases/0.6.0/prismatic-0.6.0.tar.gz \
  -C /opt/prismatic

# Create .env (replace with real values)
cat > /opt/prismatic/.env <<'EOF'
SECRET_KEY_BASE=$(openssl rand -base64 32)
DB_HOST=localhost
DB_USER=postgres
DB_PASSWORD=postgres
DB_NAME=prismatic_prod
PORT=4000
EOF

chmod 600 /opt/prismatic/.env
```

## Validate

```bash
# Pre-startup check
/opt/prismatic/bin/validate

# Runtime status
/opt/prismatic/bin/status

# Detailed diagnostics
/opt/prismatic/bin/status --detailed

# Continuous monitoring
/opt/prismatic/bin/status --watch
```

## Run

```bash
# Foreground
/opt/prismatic/bin/prismatic start

# Background
/opt/prismatic/bin/prismatic daemon

# Interactive shell
/opt/prismatic/bin/prismatic start_iex

# Stop
/opt/prismatic/bin/prismatic stop

# Restart
/opt/prismatic/bin/prismatic restart
```

## Migrations

```bash
# Run pending migrations
/opt/prismatic/bin/migrate

# Check status
/opt/prismatic/bin/eval "
  Prismatic.Repo.all(Ecto.Migration.SchemaMigration) |> Enum.count()
"
```

## Health

```bash
# Health probe (for load balancers)
/opt/prismatic/bin/health
# Exit 0 = healthy, Exit 1 = unhealthy

# Health HTTP endpoint
curl http://localhost:4000/health

# Status report
/opt/prismatic/bin/status
```

## Admin Commands

```bash
# Evaluate code
/opt/prismatic/bin/eval "IO.puts('Hello')"

# Connect to running node
/opt/prismatic/bin/prismatic remote
iex(prismatic@localhost)1>

# Call module function
/opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"
```

## Environment Variables

**Required:**
- `SECRET_KEY_BASE` - Min 32 bytes, base64

**Database:**
- `DB_HOST` - Default: localhost
- `DB_PORT` - Default: 5432
- `DB_USER` - Default: postgres
- `DB_PASSWORD` - Default: postgres
- `DB_NAME` - Default: prismatic_prod
- `DB_POOL_SIZE` - Default: 25

**Web:**
- `PORT` - Default: 4000
- `BIND_ADDR` - Default: 0.0.0.0
- `URL_SCHEME` - Default: https
- `URL_HOST` - Default: localhost
- `URL_PORT` - Default: 443

**Release:**
- `PRISMATIC_HOME` - Release root
- `RELEASE_ENV` - prod/staging/dev
- `RELEASE_NODE` - Erlang node name
- `RELEASE_COOKIE` - Cookie for clustering
- `SHUTDOWN_TIMEOUT` - Default: 30000 (ms)

## File Locations

```
/opt/prismatic/
├── bin/prismatic          # Main executable
├── bin/migrate            # Migration runner
├── bin/status             # Status checker
├── bin/health             # Health probe
├── bin/validate           # Pre-startup validator
├── .env                   # Runtime config
├── logs/                  # Application logs
└── var/                   # Runtime state
```

## Common Issues

| Problem | Solution |
|---------|----------|
| Port in use | `PORT=4001 ./bin/prismatic start` |
| DB won't connect | Check `DB_*` vars in `.env` |
| Out of memory | Reduce `DB_POOL_SIZE` |
| Slow startup | Run `/opt/prismatic/bin/migrate` first |
| Won't start | Run `/opt/prismatic/bin/validate` |

## Logs

```bash
# Foreground output
./bin/prismatic start

# Systemd journal
journalctl -u prismatic -f

# Daemon log
tail -f /opt/prismatic/logs/daemon.log
```

## Systemd Unit

```ini
[Unit]
Description=Prismatic Platform
After=network.target

[Service]
Type=simple
User=app
WorkingDirectory=/opt/prismatic
EnvironmentFile=/opt/prismatic/.env
ExecStart=/opt/prismatic/bin/prismatic start
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl start prismatic
sudo systemctl status prismatic
sudo systemctl restart prismatic
sudo systemctl stop prismatic
```

## Docker

```dockerfile
FROM elixir:1.17 as builder

# Build release
WORKDIR /app
COPY . .
RUN mix deps.get && mix compile && mix release

# Runtime image
FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y \
    ca-certificates curl postgresql-client
RUN rm -rf /var/lib/apt/lists/*

COPY --from=builder /app/_build/prod/rel/prismatic /app/

ENV PRISMATIC_HOME=/app
EXPOSE 4000
ENTRYPOINT ["/app/bin/prismatic"]
CMD ["start"]
```

## Performance Checklist

- [ ] `DB_POOL_SIZE` optimized (cores × 4)
- [ ] ERTS compiled with dynamic pool
- [ ] BEAM files stripped (20-30% smaller)
- [ ] Protocol consolidation enabled
- [ ] Memory limits set in systemd
- [ ] Logs rotated via logrotate
- [ ] Monitoring/alerting configured
- [ ] Backup strategy in place

## Security Checklist

- [ ] `SECRET_KEY_BASE` cryptographically random
- [ ] `.env` file `chmod 600`
- [ ] Database password strong and unique
- [ ] TLS/SSL enabled for database
- [ ] HTTPS enforced in production
- [ ] HSTS headers enabled
- [ ] CSP policy configured
- [ ] Secrets never in git history

---

**Version**: 0.6.0 | **Last Updated**: 2026-05-30
