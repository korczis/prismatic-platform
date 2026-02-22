---
name: docker-ops
description: Container operations - Docker build, Fly.io deployment, release management, health checks
argument-hint: [OPERATION] [--env=staging|production] [--build] [--deploy] [--health]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: infrastructure
---

## Container & Deployment Operations

Docker builds and Fly.io deployment for staging and production environments.

## Core Operations

### Build
```bash
# Build Docker image
/docker-ops build

# Build with specific tag
/docker-ops build --tag=v2.5.0
```

### Deploy
```bash
# Deploy to staging
/docker-ops deploy --env=staging

# Deploy to production (requires confirmation)
/docker-ops deploy --env=production

# Health check after deploy
/docker-ops health --env=production
```

### Release Management
```bash
# Create Elixir release
/docker-ops release

# Check release status
/docker-ops status
```

## Environments

| Environment | URL | Fly App |
|-------------|-----|---------|
| **Staging** | prismatic-staging.fly.dev | prismatic-staging |
| **Production** | prismatic-prod.fly.dev | prismatic |

## Fly.io Commands

```bash
fly deploy --app prismatic-staging        # Deploy staging
fly deploy --app prismatic                # Deploy production
fly status --app prismatic                # Check status
fly logs --app prismatic                  # View logs
fly ssh console --app prismatic           # SSH access
fly scale count 2 --app prismatic         # Scale instances
```

## Docker Build

```bash
docker build -t prismatic-platform .
docker run -p 4000:4000 prismatic-platform
```

### Dockerfile Key Stages

1. **deps** - Fetch and compile dependencies
2. **build** - Compile application with `MIX_ENV=prod`
3. **release** - Create Elixir release
4. **runtime** - Minimal runtime image (Alpine)

## Key Paths

- **Dockerfile**: `Dockerfile` (root)
- **Fly config**: `fly.toml` (root)
- **Release config**: `rel/` directory
- **Docker ignore**: `.dockerignore`
- **CI/CD**: `.gitlab-ci.yml`

## Health Checks

| Endpoint | Expected | Timeout |
|----------|----------|---------|
| `/api/v1/health` | 200 OK | < 10ms |
| `/` | 200 OK | < 250ms |

## Performance SLA

All pages on prismatic-prod.fly.dev MUST load under 250ms. Server-side render under 100ms.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
