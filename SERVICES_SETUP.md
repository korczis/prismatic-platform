# Services Setup Guide

This document explains how to start all required services for the Prismatic Platform.

## Quick Start

### Using Helper Scripts

```bash
# Start all core services (PostgreSQL, Redis, Meilisearch)
./scripts/start-services.sh

# Verify all services are running
./scripts/verify-services.sh
```

### Manual Docker Compose

```bash
# Start core services only
docker-compose up -d postgres redis meilisearch

# Start all services including optional ones
docker-compose up -d

# Stop all services
docker-compose down

# View logs
docker-compose logs -f
```

## Required Services

### 1. PostgreSQL (Port 5432)

**Image**: `postgres:16-alpine` (dev) or `timescale/timescaledb:latest-pg17` (CI/test)

**Environment Variables**:

```bash
DATABASE_URL=postgres://prismatic:prismatic@localhost:5432/prismatic_dev
POSTGRES_DB=prismatic_dev
POSTGRES_USER=prismatic
POSTGRES_PASSWORD=prismatic
```

**Health Check**:

```bash
pg_isready -U prismatic -d prismatic_dev
```

### 2. Redis (Port 6379)

**Image**: `redis:7-alpine`

**Environment Variables**:

```bash
REDIS_URL=redis://localhost:6379/0
```

**Health Check**:

```bash
redis-cli ping
```

### 3. Meilisearch (Port 7700)

**Image**: `getmeili/meilisearch:v1.5`

**Environment Variables**:

```bash
MEILISEARCH_URL=http://localhost:7700
MEILISEARCH_API_KEY=prismatic_search_key
MEILI_MASTER_KEY=prismatic_search_key
MEILI_ENV=development
```

**Health Check**:

```bash
curl -f http://localhost:7700/health
```

## Optional Services

### KuzuDB (Port 8000)

Graph database for network analysis.

```bash
docker-compose up -d kuzudb
```

### Livebook (Port 8080)

Interactive development and examples.

```bash
docker-compose up -d livebook
```

Access at: http://localhost:8080

### Monitoring Stack

Start Grafana, Prometheus, and Jaeger:

```bash
docker-compose up -d grafana prometheus jaeger
```

- **Grafana**: http://localhost:3000 (admin/prismatic)
- **Prometheus**: http://localhost:9090
- **Jaeger**: http://localhost:16686

## CI/CD Configuration

### GitHub Actions Services

The CI/CD pipeline automatically starts required services:

- PostgreSQL (timescale/timescaledb:latest-pg17)
- Meilisearch (getmeili/meilisearch:v1.5)

See `.github/workflows/ci.yml` for configuration.

### GitLab CI Services

The GitLab CI uses the same services:

```yaml
services:
  - name: timescale/timescaledb:latest-pg17
    alias: postgres
  - name: getmeili/meilisearch:v1.5
    alias: meilisearch
```

See `.gitlab-ci.yml` for configuration.

## Troubleshooting

### Port Conflicts

If ports are already in use:

```bash
# Check what's using a port
sudo lsof -i :5432

# Or use different ports in docker-compose.yml
ports:
  - "15432:5432"  # PostgreSQL on port 15432 instead
```

### Service Not Starting

Check service logs:

```bash
docker-compose logs postgres
docker-compose logs redis
docker-compose logs meilisearch
```

### Database Connection Issues

Verify PostgreSQL is accepting connections:

```bash
# From host
psql -h localhost -U prismatic -d prismatic_dev

# Inside container
docker-compose exec postgres psql -U prismatic -d prismatic_dev
```

### Reset All Data

Remove all volumes and restart:

```bash
docker-compose down -v
docker-compose up -d
```

## Environment-Specific Configuration

### Development

```bash
# .env.dev
MIX_ENV=dev
DATABASE_URL=postgres://prismatic:prismatic@localhost:5432/prismatic_dev
REDIS_URL=redis://localhost:6379/0
MEILISEARCH_URL=http://localhost:7700
MEILISEARCH_API_KEY=prismatic_search_key
```

### Test

```bash
# .env.test
MIX_ENV=test
DATABASE_URL=postgres://postgres:postgres@localhost:5432/prismatic_test
REDIS_URL=redis://localhost:6379/1
MEILISEARCH_URL=http://localhost:7700
MEILISEARCH_API_KEY=test-master-key
```

### Production

See `fly.toml` and deployment documentation for production configuration.

## Service Dependencies

```
Phoenix Application
    ├── PostgreSQL (required)
    ├── Redis (required)
    ├── Meilisearch (required)
    ├── KuzuDB (optional)
    └── MCP Servers (optional)
        ├── prismatic-mcp
        ├── context7
        ├── filesystem
        ├── github
        └── postgres
```

## Next Steps

After starting services:

1. **Create databases**:
1.
```bash
mix ecto.create
```
1. **Run migrations**:
1.
```bash
mix ecto.migrate
```
1. **Start Phoenix server**:
1.
```bash
mix phx.server
```
1. **Verify everything works**:
1.
```bash
./scripts/verify-services.sh
curl http://localhost:4000/health
```

## References

- Docker Compose: `docker-compose.yml`, `docker-compose.dev.yml`
- GitHub Actions: `.github/workflows/ci.yml`
- GitLab CI: `.gitlab-ci.yml`
- MCP Setup: `.claude/docs/MCP-SETUP.md`

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
