# Prismatic API - Fly.io Deployment Guide

## Overview

This guide provides comprehensive instructions for deploying the Prismatic API service to Fly.io. The Prismatic API is an auto-introspecting REST gateway that automatically discovers and exposes all public functions from Prismatic* facade modules as REST endpoints with full OpenAPI 3.0 documentation.

## Architecture

```
┌──────────────────────────────────────────────┐
│            Fly.io Edge Network               │
│                  (HTTPS)                      │
└─────────────────┬────────────────────────────┘
                  │
                  ▼
┌──────────────────────────────────────────────┐
│         Prismatic API Service                │
│              Port 4004                       │
│                                              │
│  ┌────────────────────────────────────────┐  │
│  │      Auto-Discovery Engine             │  │
│  │  • Scans all Prismatic* modules        │  │
│  │  • Extracts @spec and @doc             │  │
│  │  • Builds OpenAPI schemas              │  │
│  └────────────────────────────────────────┘  │
│                                              │
│  ┌────────────────────────────────────────┐  │
│  │        ETS Registry Cache              │  │
│  │  • O(1) endpoint lookups               │  │
│  │  • Pre-warmed at startup               │  │
│  └────────────────────────────────────────┘  │
│                                              │
│  ┌────────────────────────────────────────┐  │
│  │      Generic Dispatch Controller       │  │
│  │  • Routes /api/v1/:app/:action         │  │
│  │  • Parameter validation                │  │
│  │  • Response formatting                 │  │
│  └────────────────────────────────────────┘  │
│                                              │
│  ┌────────────────────────────────────────┐  │
│  │         Swagger UI Interface           │  │
│  │  • Interactive API documentation       │  │
│  │  • Live testing interface              │  │
│  └────────────────────────────────────────┘  │
└──────────────────────────────────────────────┘
```

## Prerequisites

1. **Fly.io CLI**: Install the Fly CLI
   ```bash
   curl -L https://fly.io/install.sh | sh
   ```

2. **Fly.io Account**: Create an account and authenticate
   ```bash
   fly auth login
   ```

3. **Local Testing**: Ensure the API works locally
   ```bash
   cd prismatic-platform
   mix test apps/prismatic_api/test --warnings-as-errors
   ```

## Deployment Steps

### Option 1: Automated Deployment Script

We provide a deployment script that handles the entire process:

```bash
# Deploy to staging
./scripts/deploy-prismatic-api.sh staging

# Deploy to production
./scripts/deploy-prismatic-api.sh production
```

The script will:
- Create the Fly app if it doesn't exist
- Set up required secrets
- Create persistent volumes
- Build and deploy the Docker image
- Verify the deployment with health checks

### Option 2: Manual Deployment

#### Step 1: Create the Fly App

```bash
# For production
fly apps create prismatic-api --org personal

# For staging
fly apps create prismatic-api-staging --org personal
```

#### Step 2: Set Secrets

```bash
# Generate and set secret key base
fly secrets set SECRET_KEY_BASE=$(openssl rand -hex 64) --app prismatic-api

# Optional: Set database URL if using PostgreSQL for caching
fly secrets set DATABASE_URL="postgres://..." --app prismatic-api
```

#### Step 3: Create Persistent Volume

```bash
fly volumes create prismatic_api_cache \
  --app prismatic-api \
  --region fra \
  --size 1
```

#### Step 4: Deploy the Application

```bash
# Deploy using the API-specific configuration
fly deploy --config fly-api.toml --app prismatic-api
```

#### Step 5: Verify Deployment

```bash
# Check application status
fly status --app prismatic-api

# View logs
fly logs --app prismatic-api

# Test health endpoint
curl https://prismatic-api.fly.dev/api/v1/health

# Check discovered endpoints
curl https://prismatic-api.fly.dev/api/v1/endpoints | jq .
```

## Configuration

### Environment Variables

The following environment variables can be configured in `fly-api.toml`:

| Variable | Default | Description |
|----------|---------|-------------|
| `API_PORT` | `4004` | Internal port for the API service |
| `API_SERVICE_ENABLED` | `true` | Enable the API service |
| `SWAGGER_UI_ENABLED` | `true` | Enable Swagger UI interface |
| `AUTO_SCAN_ON_START` | `true` | Auto-discover endpoints at startup |
| `RESCAN_INTERVAL_MS` | `300000` | Module rescan interval (5 minutes) |
| `API_CORS_ORIGINS` | `*` | Allowed CORS origins |
| `API_RATE_LIMIT` | `1000` | Requests per minute per client |
| `API_DISPATCH_TIMEOUT` | `30000` | Timeout for API function calls (30s) |
| `API_CACHE_TTL` | `300` | Cache TTL for discovered endpoints (5m) |

### Scaling

```bash
# Scale to multiple instances
fly scale count 2 --app prismatic-api

# Adjust VM resources
fly scale vm shared-cpu-2x --app prismatic-api
fly scale memory 4096 --app prismatic-api
```

## API Endpoints

Once deployed, the following endpoints are available:

### Public Endpoints (No Auth)

- `GET https://prismatic-api.fly.dev/api/v1/health` - Health check
- `GET https://prismatic-api.fly.dev/api/v1/endpoints` - List all discovered endpoints
- `GET https://prismatic-api.fly.dev/api/openapi` - OpenAPI 3.0 specification
- `GET https://prismatic-api.fly.dev/api/swaggerui` - Swagger UI interface

### Protected Endpoints (Auth Required)

- `GET/POST https://prismatic-api.fly.dev/api/v1/:app/:action` - Dispatch to module functions

Example:
```bash
# Call a discovered endpoint
curl -X POST https://prismatic-api.fly.dev/api/v1/prismatic_labs/create_session \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -d '{"lab_type": "elixir", "timeout": 300000}'
```

## Monitoring

### View Logs

```bash
# Stream logs
fly logs --app prismatic-api

# View last 100 lines
fly logs --app prismatic-api --lines 100
```

### Check Metrics

```bash
# View application metrics
fly dashboard metrics --app prismatic-api

# Check status
fly status --app prismatic-api
```

### SSH Access

```bash
# SSH into the running container
fly ssh console --app prismatic-api

# Run remote IEx session
fly ssh console --app prismatic-api --pty -C "/app/bin/prismatic_api remote"
```

## Troubleshooting

### Module Discovery Issues

If modules are not being discovered:

1. Check that modules have `@moduledoc` and `@spec` annotations
2. Verify module naming follows Prismatic* convention
3. Force a rescan:
   ```bash
   curl -X POST https://prismatic-api.fly.dev/api/v1/admin/rescan
   ```

### Health Check Failures

If health checks are failing:

1. Check logs: `fly logs --app prismatic-api`
2. Verify registry is initialized: Check for "Registry operational" in logs
3. Ensure sufficient memory: `fly scale memory 2048 --app prismatic-api`

### Performance Issues

1. Scale horizontally: `fly scale count 2 --app prismatic-api`
2. Increase VM resources: `fly scale vm shared-cpu-2x --app prismatic-api`
3. Check cache hit rates in metrics
4. Verify ETS table is being populated correctly

### Connection Issues

1. Verify DNS: `nslookup prismatic-api.fly.dev`
2. Check TLS certificate: `openssl s_client -connect prismatic-api.fly.dev:443`
3. Test with curl: `curl -v https://prismatic-api.fly.dev/api/v1/health`

## Rollback

If deployment issues occur:

```bash
# List releases
fly releases --app prismatic-api

# Rollback to previous version
fly deploy --app prismatic-api --image registry.fly.io/prismatic-api:v[PREVIOUS_VERSION]
```

## Security Considerations

1. **Authentication**: The API uses bearer token authentication inherited from `prismatic_auth`
2. **Rate Limiting**: Default 1000 requests/minute per client
3. **CORS**: Configure `API_CORS_ORIGINS` for production
4. **Secrets**: Never commit secrets to version control
5. **TLS**: All traffic is encrypted via Fly's edge network

## Cost Optimization

1. **Auto-stop**: Machines stop when idle to save costs
2. **Shared CPU**: Use shared CPU for non-critical environments
3. **Volume Size**: Start with 1GB volume, increase as needed
4. **Region Selection**: Deploy close to users to reduce latency

## Integration Testing

Test the deployed API:

```bash
# Health check
curl https://prismatic-api.fly.dev/api/v1/health

# List endpoints
curl https://prismatic-api.fly.dev/api/v1/endpoints | jq '.endpoints | length'

# Test Swagger UI
open https://prismatic-api.fly.dev/api/swaggerui

# Test a specific endpoint (example)
curl -X GET https://prismatic-api.fly.dev/api/v1/prismatic_perimeter/security_rating?domain=example.com \
  -H "Authorization: Bearer YOUR_TOKEN"
```

## Continuous Deployment

For CI/CD integration:

```yaml
# .gitlab-ci.yml example
deploy-api:
  stage: deploy
  script:
    - curl -L https://fly.io/install.sh | sh
    - fly auth token $FLY_API_TOKEN
    - fly deploy --config fly-api.toml --app prismatic-api
  only:
    - main
```

## Support

- **Fly.io Status**: https://status.fly.io/
- **Fly.io Community**: https://community.fly.io/
- **Project Issues**: Create an issue in the GitLab repository

## Conclusion

The Prismatic API service provides a zero-configuration REST gateway for all Prismatic modules. With automatic endpoint discovery, OpenAPI documentation, and Swagger UI, it offers a complete API solution that scales with your codebase. The deployment to Fly.io ensures global availability, automatic scaling, and minimal operational overhead.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
