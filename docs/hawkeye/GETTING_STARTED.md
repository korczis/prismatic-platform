# HAWKEYE Getting Started Guide

**Greenfield Hawkeye visitor intelligence platform running on port 4001**

## Quick Start

### 1. Start the Server

```bash
# CRITICAL: Must use hawkeye_dev database (guard will crash otherwise)
PRISMATIC_MODE=hawkeye PORT=4001 DISABLE_DUCKDB=true mix phx.server
```

The server will start at: **http://localhost:4001**

### 2. Create a User

Navigate to: **http://localhost:4001/register**

- Enter your email and password
- Confirm your account via the email link (check dev mailbox at /dev/mailbox)
- Login at: **http://localhost:4001/login**

### 3. Smoke Testing

Run the automated smoke tests to verify everything is working:

```bash
# Default test on port 4001
SEED=1 scripts/hawkeye/smoke-4001.sh

# Test output shows 4 critical checks:
# ✅ Register page loads (HTTP 200)
# ✅ Assets available (app.js, app.css)
# ✅ WebSocket endpoint reachable
# ✅ LiveView connectivity confirmed
```

### 4. Isolation Verification

Verify Hawkeye is running in complete isolation from legacy systems:

```bash
mix hawkeye.isolation.verify

# Expected output:
# ✅ Port 4001 configuration correct
# ✅ No port 4000 references in config
# ✅ Database: hawkeye_dev
# ✅ Isolation: COMPLETE
```

## Configuration

### Environment Variables

| Variable | Value | Description |
|----------|-------|-------------|
| `PRISMATIC_MODE` | `hawkeye` | REQUIRED: Enables Hawkeye mode |
| `PORT` | `4001` | REQUIRED: Hawkeye runs on 4001 |
| `DISABLE_DUCKDB` | `true` | REQUIRED: Prevents DuckDB conflicts |
| `DATABASE_URL` | (auto) | Defaults to hawkeye_dev database |

### Database Requirements

- **Database Name**: `hawkeye_dev` (hardcoded requirement)
- **Migration**: Automatic on startup
- **Reset**: `mix ecto.reset` if needed

## Development Workflow

### Daily Development

```bash
# 1. Start services (if using Docker)
docker-compose up -d postgres redis

# 2. Start Hawkeye server
PRISMATIC_MODE=hawkeye PORT=4001 DISABLE_DUCKDB=true mix phx.server

# 3. Run smoke tests
SEED=1 scripts/hawkeye/smoke-4001.sh
```

### Testing Commands

```bash
# Verify configuration
mix hawkeye.verify_config

# Seed test user
mix hawkeye.seed_smoke_user

# Run isolation check
mix hawkeye.isolation.verify

# Full test suite
mix test --only hawkeye
```

## Troubleshooting

### Port Conflicts

If port 4001 is already in use:
```bash
# Check what's using the port
lsof -i :4001

# Kill the process if needed
kill -9 <PID>
```

### Database Issues

```bash
# Reset Hawkeye database
MIX_ENV=dev mix ecto.drop
MIX_ENV=dev mix ecto.create
MIX_ENV=dev mix ecto.migrate
```

### Guard Crashes

If the landing page guardian crashes:
- Verify `PRISMATIC_MODE=hawkeye` is set
- Confirm using `hawkeye_dev` database
- Check no legacy redirects are active

## Architecture Notes

### Greenfield Design

- **Port**: 4001 (completely separate from legacy 4000)
- **Database**: hawkeye_dev (isolated from main prismatic_dev)
- **Mode**: PRISMATIC_MODE=hawkeye enables Hawkeye-specific routes
- **Guards**: Landing page protection active, no legacy redirects

### Key Components

- **Auth**: Standard Phoenix auth at /register and /login
- **Dashboard**: Visitor intelligence at /visitor-intelligence
- **API**: GraphQL endpoint at /api/graphql
- **Dev Tools**: Mailbox at /dev/mailbox (dev only)

## Next Steps

1. **Explore Dashboard**: Login and navigate to /visitor-intelligence
2. **Generate Traffic**: Use simulation tools to create test data
3. **API Integration**: Configure external enrichment providers
4. **Customize**: Modify scoring algorithms and enrichment rules

## Support

For issues specific to greenfield Hawkeye:
- Check logs for `[HAWKEYE]` prefixed messages
- Verify isolation with `mix hawkeye.isolation.verify`
- Ensure all environment variables are set correctly

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
