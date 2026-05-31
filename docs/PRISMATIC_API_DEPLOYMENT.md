# Prismatic API Deployment Guide

**Last Updated**: 2026-02-01
**Status**: ✅ CI/CD Configured | ⏳ CNAME Pending

---

## Overview

Prismatic API is an auto-introspecting OpenAPI REST Gateway that automatically discovers all `Prismatic*` facade modules and exposes them via a fully documented REST API with Swagger UI.

**Key Features:**
- Auto-discovery of all Prismatic* modules at boot
- Dynamic OpenAPI 3.0 spec generation
- Swagger UI at `/api/swaggerui`
- Zero manual configuration per module
- Health checks and endpoint registry

---

## Deployment Architecture

### Environments

| Environment | App Name | URL | Auto-Deploy |
|-------------|----------|-----|-------------|
| **Staging** | `prismatic-api-staging` | https://prismatic-api-staging.fly.dev | ✅ On merge to `main` |
| **Production** | `prismatic-api` | https://api.prismatic-platform.com | ✅ After staging success |

### GitLab CI/CD Pipeline

```
main branch merge
    ↓
quality:check + tests pass
    ↓
deploy:api:staging
    ├─ Deploy to prismatic-api-staging.fly.dev
    ├─ Health checks (/api/v1/health)
    ├─ Swagger UI verification
    └─ OpenAPI spec validation
    ↓
deploy:api:production (auto)
    ├─ Deploy to prismatic-api.fly.dev
    ├─ Custom domain: api.prismatic-platform.com
    ├─ 20 health checks (200s monitoring)
    └─ Requires 3+ consecutive passes
```

**Configuration**: `.gitlab-ci/deploy.yml` lines 293-443

---

## CNAME Setup Instructions

### DNS Configuration Required

You need to add a CNAME record in your DNS provider for `prismatic-platform.com`:

| Type | Name | Target | TTL |
|------|------|--------|-----|
| CNAME | `api` | `prismatic-api.fly.dev` | 3600 |

### Setup Steps

#### 1. Access Your DNS Provider

Log into your DNS provider for `prismatic-platform.com` (e.g., Cloudflare, Route53, Namecheap, etc.)

#### 2. Add CNAME Record

**Example for Cloudflare:**
```
Type: CNAME
Name: api
Target: prismatic-api.fly.dev
Proxy status: DNS only (gray cloud)
TTL: Auto
```

**Example for Route53:**
```
Record name: api
Record type: CNAME
Value: prismatic-api.fly.dev
TTL: 300
Routing policy: Simple
```

**Example for Namecheap:**
```
Host: api
Type: CNAME Record
Value: prismatic-api.fly.dev
TTL: Automatic
```

#### 3. Add Custom Domain in Fly.io

After DNS is configured, run:

```bash
fly certs create api.prismatic-platform.com --app prismatic-api
```

This will:
- Issue SSL certificate automatically
- Validate DNS configuration
- Enable HTTPS for custom domain

#### 4. Verify DNS Propagation

```bash
# Check CNAME record
dig api.prismatic-platform.com CNAME

# Should return:
# api.prismatic-platform.com. 3600 IN CNAME prismatic-api.fly.dev.
```

#### 5. Verify SSL Certificate

```bash
# Check certificate status
fly certs show api.prismatic-platform.com --app prismatic-api

# Wait for status: Ready
```

---

## API Endpoints

### Staging

| Endpoint | URL |
|----------|-----|
| **Base** | https://prismatic-api-staging.fly.dev |
| **Health** | https://prismatic-api-staging.fly.dev/api/v1/health |
| **Endpoints** | https://prismatic-api-staging.fly.dev/api/v1/endpoints |
| **Swagger UI** | https://prismatic-api-staging.fly.dev/api/swaggerui |
| **OpenAPI Spec** | https://prismatic-api-staging.fly.dev/api/openapi |

### Production (After CNAME Setup)

| Endpoint | URL |
|----------|-----|
| **Base** | https://api.prismatic-platform.com |
| **Health** | https://api.prismatic-platform.com/api/v1/health |
| **Endpoints** | https://api.prismatic-platform.com/api/v1/endpoints |
| **Swagger UI** | https://api.prismatic-platform.com/api/swaggerui |
| **OpenAPI Spec** | https://api.prismatic-platform.com/api/openapi |

---

## Testing After Deployment

### 1. Health Check

```bash
curl https://api.prismatic-platform.com/api/v1/health
```

Expected response:
```json
{
  "status": "healthy",
  "timestamp": "2026-02-01T19:30:00Z"
}
```

### 2. List Discovered Endpoints

```bash
curl https://api.prismatic-platform.com/api/v1/endpoints | jq
```

Expected: List of all auto-discovered Prismatic* module endpoints

### 3. Swagger UI

Open in browser:
```
https://api.prismatic-platform.com/api/swaggerui
```

### 4. OpenAPI Spec

```bash
curl https://api.prismatic-platform.com/api/openapi | jq '.openapi'
# Expected: "3.0.0"
```

---

## Manual Deployment

If you need to deploy manually:

### Staging

```bash
fly deploy --config fly-api.staging.tmp --app prismatic-api-staging
```

### Production

```bash
fly deploy --config fly-api.toml --app prismatic-api
```

---

## Rollback

If deployment fails, use GitLab CI/CD manual action or:

```bash
# List releases
fly releases list --app prismatic-api

# Rollback to previous version
fly releases rollback <version> --app prismatic-api --yes
```

---

## Configuration Files

| File | Purpose |
|------|---------|
| `fly-api.staging.tmp` | Staging deployment config |
| `fly-api.toml` | Production deployment config |
| `Dockerfile.api` | Multi-stage Docker build |
| `.gitlab-ci/deploy.yml` | CI/CD pipeline configuration |

---

## Troubleshooting

### Issue: CNAME not resolving

**Solution:**
```bash
# Verify DNS propagation
dig api.prismatic-platform.com CNAME +short

# Should return: prismatic-api.fly.dev
```

### Issue: SSL certificate not ready

**Solution:**
```bash
# Check certificate status
fly certs show api.prismatic-platform.com --app prismatic-api

# If stuck, delete and recreate
fly certs delete api.prismatic-platform.com --app prismatic-api
fly certs create api.prismatic-platform.com --app prismatic-api
```

### Issue: Health checks failing

**Solution:**
```bash
# Check logs
fly logs --app prismatic-api

# Verify machine status
fly status --app prismatic-api
```

---

## Support

- **Documentation**: `apps/prismatic_api/CLAUDE.md`
- **Logs**: `fly logs --app prismatic-api`
- **Status**: `fly status --app prismatic-api`
- **Metrics**: `fly dashboard --app prismatic-api`

---

**Generated**: 2026-02-01 | **By**: ARCHER SUPREME Deployment Automation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
