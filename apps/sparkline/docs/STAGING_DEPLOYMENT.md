# Sparkline Staging Environment Documentation

## Overview

The Sparkline staging environment provides a complete, isolated testing environment that mirrors production capabilities while maintaining complete separation from production data and infrastructure.

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     STAGING ENVIRONMENT                      │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌──────────────────┐         ┌──────────────────┐        │
│  │   sparkline-     │◄────────┤  sparkline-      │        │
│  │   staging        │         │  staging-db      │        │
│  │   (Fly App)      │         │  (PostgreSQL)    │        │
│  └──────────────────┘         └──────────────────┘        │
│           │                                                 │
│           ▼                                                 │
│  ┌──────────────────┐                                      │
│  │ sparkline_staging│                                      │
│  │ _data            │                                      │
│  │ (Volume)         │                                      │
│  └──────────────────┘                                      │
│                                                            │
│  URL: https://sparkline-staging.fly.dev                   │
│                                                            │
└────────────────────────────────────────────────────────────┘
```

## Quick Start

### 1. Initial Setup

Run the automated setup script:

```bash
cd /Users/linhnguyen/dev/prismatic-platform/sparkline
./scripts/setup-staging.sh
```

This will:
- Create the staging app on Fly.io
- Provision a PostgreSQL database
- Create persistent volumes
- Generate secret templates

### 2. Configure Secrets

Edit the generated `staging-secrets.txt` file with your staging credentials:

```bash
# Required secrets
SECRET_KEY_BASE=<generated-automatically>
DATABASE_URL=<set-by-fly-postgres-attach>

# API Keys (use test/sandbox keys)
ANTHROPIC_API_KEY=sk-ant-test-xxx
OPENAI_API_KEY=sk-test-xxx

# Email (use sandbox account)
MAILGUN_API_KEY=test-xxx
MAILGUN_DOMAIN=sandbox.mailgun.org

# Payments (Dodo test environment)
DODO_API_KEY=test_xxx
DODO_WEBHOOK_SECRET=whsec_test_xxx
```

Import secrets to Fly.io:

```bash
flyctl secrets import --app sparkline-staging < staging-secrets.txt
```

### 3. Deploy to Staging

#### Manual Deployment

```bash
# Deploy using staging configuration
flyctl deploy --remote-only \
    --config fly.staging.toml \
    --app sparkline-staging

# Or use the helper script
./deploy-staging.sh
```

#### Automated CI/CD Deployment

1. Add the Fly API token to GitHub secrets:
   ```bash
   flyctl tokens create deploy-staging
   # Copy token and add as FLY_API_TOKEN_STAGING in GitHub settings
   ```

2. Push to staging branch:
   ```bash
   git checkout -b staging
   git push origin staging
   ```

## Environment Configuration

### Key Differences from Production

| Setting | Production | Staging | Notes |
|---------|------------|---------|-------|
| **App Name** | sparkline | sparkline-staging | Complete isolation |
| **Database** | sparkline-db | sparkline-staging-db | Separate database |
| **URL** | sparkline.fly.dev | sparkline-staging.fly.dev | Different domain |
| **VM Size** | 2GB RAM, 2 CPUs | 1GB RAM, 1 CPU | Cost optimization |
| **Min Machines** | 2 | 1 | Single instance |
| **Dodo Environment** | production | test | Test payment flow |
| **Vision Rate Limit** | 100/hour | 50/hour | Lower limits |
| **Daily Cost Limit** | $100 | $50 | Reduced spending |

### Feature Flags

All feature flags are enabled in staging for full testing:

```yaml
FF_ANTHROPIC_ENABLED: 'true'
FF_ANTHROPIC_ROLLOUT: '100'
FF_PREFLIGHT_ENABLED: 'true'
FF_PREFLIGHT_ROLLOUT: '100'
FF_VISION_ENABLED: 'true'
FF_VISION_ROLLOUT: '100'
```

## Database Management

### Migrations

Migrations run automatically on deploy via release command:

```elixir
release_command = '/app/bin/sparkline eval "Sparkline.Release.migrate()"'
```

Manual migration:

```bash
flyctl ssh console --app sparkline-staging \
    --command "/app/bin/sparkline eval 'Sparkline.Release.migrate()'"
```

### Seeding Test Data

Seed the staging database with test data:

```bash
# Use the helper script
./seed-staging.sh

# Or manually
flyctl ssh console --app sparkline-staging \
    --command "/app/bin/sparkline eval 'Sparkline.Release.seed()'"
```

### Database Access

Connect to the staging database:

```bash
# Get connection string
flyctl postgres connect --app sparkline-staging-db

# Or proxy connection
flyctl proxy 5432 --app sparkline-staging-db
# Then connect with: psql postgres://postgres:password@localhost:5432
```

## Monitoring & Health Checks

### Health Endpoint

The staging environment includes health monitoring:

```bash
# Check health status
curl https://sparkline-staging.fly.dev/webhooks/health

# Response:
# {"status":"ok","database":"connected","version":"1.0.0"}
```

### Logs

View staging logs:

```bash
# Live logs
flyctl logs --app sparkline-staging

# Recent logs
flyctl logs --app sparkline-staging --since 1h
```

### Metrics

View metrics dashboard:

```bash
flyctl dashboard metrics --app sparkline-staging
```

## Testing Workflows

### 1. API Testing

Test the simplified API key provisioning:

```bash
# Create API key (requires authentication)
curl -X POST https://sparkline-staging.fly.dev/api/v1/api-keys \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "workspace_id": "test-workspace-1",
    "name": "Staging Test Key",
    "permissions": ["read", "write"]
  }'
```

### 2. Vision Processing

Test vision analysis with a sample image:

```bash
# Upload and analyze image
curl -X POST https://sparkline-staging.fly.dev/api/v1/vision/analyze \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -F "image=@test-receipt.jpg"
```

### 3. Payment Integration

Test Dodo payment flow (uses test environment):

```bash
# Create test subscription
curl -X POST https://sparkline-staging.fly.dev/api/v1/subscriptions \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"plan": "pro", "test_mode": true}'
```

## Deployment Pipeline

### GitHub Actions Workflow

The staging deployment is triggered by:

1. **Push to staging branch**
   ```bash
   git checkout staging
   git push origin staging
   ```

2. **Push to develop branch**
   ```bash
   git checkout develop
   git push origin develop
   ```

3. **PR with label**
   Add `deploy-staging` label to any PR

4. **Manual trigger**
   Use GitHub Actions UI to manually trigger deployment

### Deployment Process

```mermaid
graph LR
    A[Code Push] --> B[Run Tests]
    B --> C{Tests Pass?}
    C -->|Yes| D[Build Docker Image]
    C -->|No| E[Fail]
    D --> F[Deploy to Fly.io]
    F --> G[Run Migrations]
    G --> H[Health Check]
    H --> I{Healthy?}
    I -->|Yes| J[Success]
    I -->|No| K[Rollback]
```

## Troubleshooting

### Common Issues

#### 1. Database Connection Errors

```bash
# Check database status
flyctl postgres list

# Restart database if needed
flyctl apps restart sparkline-staging-db
```

#### 2. Deployment Failures

```bash
# Check deployment status
flyctl status --app sparkline-staging

# View deployment logs
flyctl logs --app sparkline-staging --since 10m

# Rollback if needed
flyctl releases --app sparkline-staging
flyctl deploy --image IMAGE_REF --app sparkline-staging
```

#### 3. Secret Management

```bash
# List current secrets
flyctl secrets list --app sparkline-staging

# Update a specific secret
flyctl secrets set KEY=value --app sparkline-staging

# Unset a secret
flyctl secrets unset KEY --app sparkline-staging
```

### SSH Access

Access the staging container:

```bash
flyctl ssh console --app sparkline-staging

# Run Elixir console
/app/bin/sparkline remote

# Check environment
env | grep -E "(ENVIRONMENT|PHX_HOST|DATABASE_URL)"
```

## Security Considerations

1. **Isolated Secrets**: Staging uses completely separate secrets from production
2. **Test API Keys**: Only use test/sandbox API keys in staging
3. **Data Isolation**: No production data should ever be copied to staging
4. **Access Control**: Limit staging access to development team
5. **Regular Cleanup**: Periodically clean staging data to prevent accumulation

## Cost Management

The staging environment is optimized for cost:

- **Single VM instance** (vs. multiple in production)
- **Smaller VM size** (1GB RAM vs. 2GB)
- **Auto-stop machines** when not in use
- **Lower rate limits** for external APIs
- **Reduced cost limits** for vision processing

Estimated monthly cost: ~$10-15 (vs. ~$50+ for production)

## Maintenance

### Regular Tasks

Weekly:
- Review and clean up test data
- Check disk usage
- Review error logs

Monthly:
- Update staging secrets if needed
- Sync staging branch with main
- Review and update resource limits

### Staging Reset

To completely reset the staging environment:

```bash
# Delete old data
flyctl ssh console --app sparkline-staging \
    --command "/app/bin/sparkline eval 'Sparkline.Release.reset_staging()'"

# Re-run migrations
flyctl ssh console --app sparkline-staging \
    --command "/app/bin/sparkline eval 'Sparkline.Release.migrate()'"

# Re-seed data
flyctl ssh console --app sparkline-staging \
    --command "/app/bin/sparkline eval 'Sparkline.Release.seed()'"
```

## Support

For issues or questions:

1. Check deployment logs: `flyctl logs --app sparkline-staging`
2. Review health status: `curl https://sparkline-staging.fly.dev/webhooks/health`
3. Check GitHub Actions runs for CI/CD issues
4. Contact platform team for infrastructure issues

## Links

- **Staging URL**: https://sparkline-staging.fly.dev
- **Fly.io Dashboard**: https://fly.io/apps/sparkline-staging
- **GitHub Actions**: Check `.github/workflows/fly-deploy-staging.yml`
- **Production Docs**: See main deployment documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
