# Deployment Quick Reference Card

**Platform**: Prismatic Perimeter on Fly.io  
**Last Updated**: 2026-01-01

---

## Emergency Commands

```bash
# Immediate rollback
fly releases rollback --app prismatic-production

# Scale down (emergency)
fly scale count 1 --app prismatic-production

# View logs (real-time)
fly logs --app prismatic-production

# SSH into instance
fly ssh console --app prismatic-production

# Check status
fly status --app prismatic-production
```

---

## Daily Operations

### Check Health
```bash
# Liveness
curl https://prismatic-production.fly.dev/health/live

# Readiness
curl https://prismatic-production.fly.dev/health/ready

# Full report
curl https://prismatic-production.fly.dev/health.json
```

### View Logs
```bash
# Last hour
fly logs --app prismatic-production --since 1h

# Follow logs
fly logs --app prismatic-production --follow

# Filter errors
fly logs --app prismatic-production | grep ERROR
```

### Monitor Resources
```bash
# VM status
fly vm status --app prismatic-production

# Current deployment
fly status --app prismatic-production

# Release history
fly releases --app prismatic-production
```

---

## Deployment Commands

### Staging
```bash
# Deploy
fly deploy --config fly.staging.toml

# With monitoring
fly deploy --config fly.staging.toml && \
  fly logs --app prismatic-staging
```

### Production
```bash
# Deploy (manual approval in GitLab CI/CD)
fly deploy --config fly.production.toml

# Force deploy (bypass CI)
fly deploy --config fly.production.toml --force

# Deploy specific version
fly deploy --config fly.production.toml --image registry.gitlab.com/...
```

---

## Database Operations

### Run Migrations
```bash
# Staging
fly ssh console --app prismatic-staging \
  -C "/app/bin/prismatic eval 'Prismatic.Release.migrate()'"

# Production
fly ssh console --app prismatic-production \
  -C "/app/bin/prismatic eval 'Prismatic.Release.migrate()'"
```

### Database Console
```bash
# Connect to database
fly postgres connect --app prismatic-production-db

# Check connection
fly ssh console --app prismatic-production \
  -C "/app/bin/prismatic eval \"Prismatic.Repo.query!('SELECT 1')\""
```

### Create Admin User
```bash
fly ssh console --app prismatic-production
/app/bin/prismatic remote

Prismatic.Accounts.create_admin_user(%{
  email: "admin@example.com",
  password: "secure-password"
})
```

---

## Secrets Management

### Set Secrets
```bash
# Production
fly secrets set --app prismatic-production \
  SECRET_KEY_BASE="$(mix phx.gen.secret)" \
  ANTHROPIC_API_KEY="your-key"

# Staging
fly secrets set --app prismatic-staging \
  SECRET_KEY_BASE="$(mix phx.gen.secret)"
```

### List Secrets
```bash
fly secrets list --app prismatic-production
```

### Remove Secret
```bash
fly secrets unset SECRET_NAME --app prismatic-production
```

---

## Scaling Operations

### Scale Instances
```bash
# Increase to 4 instances
fly scale count 4 --app prismatic-production

# Scale specific region
fly scale count 2 --region fra --app prismatic-production

# Auto-scaling (max 10)
fly autoscale set min=2 max=10 --app prismatic-production
```

### Scale Resources
```bash
# Increase memory
fly scale memory 8192 --app prismatic-production

# Change VM type
fly scale vm dedicated-cpu-4x --app prismatic-production
```

---

## Troubleshooting

### Application Won't Start
```bash
# 1. Check logs
fly logs --app prismatic-production

# 2. Check releases
fly releases --app prismatic-production

# 3. SSH into instance
fly ssh console --app prismatic-production

# 4. Check processes
/app/bin/prismatic rpc 'IO.inspect(Application.started_applications())'
```

### Database Issues
```bash
# Test connection
fly postgres connect --app prismatic-production-db

# Check pool
fly ssh console --app prismatic-production \
  -C "/app/bin/prismatic rpc 'IO.inspect(Prismatic.Repo.__adapter__().checked_out?())'"
```

### Performance Issues
```bash
# Remote console
fly ssh console --app prismatic-production
/app/bin/prismatic remote
:observer.start()

# Check memory
:recon.proc_count(:memory, 10)

# Check processes
:recon.proc_count(:reductions, 10)
```

---

## GitLab CI/CD

### Trigger Deployment
```bash
# Push to main (automatic staging)
git push origin main

# Manual production deployment
# Navigate to GitLab → CI/CD → Pipelines → deploy:production → Play
```

### Pipeline Status
```bash
# View in GitLab
https://gitlab.com/korczis/prismatic-platform/-/pipelines

# Trigger manually
curl -X POST \
  -F token=<token> \
  -F ref=main \
  https://gitlab.com/api/v4/projects/<project_id>/trigger/pipeline
```

---

## Health Check Endpoints

| Endpoint | Purpose | Response Time | Dependencies |
|----------|---------|---------------|--------------|
| `/health/live` | Liveness | <100ms | None |
| `/health/ready` | Readiness | <500ms | DB, Phoenix, PubSub |
| `/health.json` | Full Report | <1s | All systems |
| `/metrics` | Prometheus | <200ms | None |

---

## Environment URLs

| Environment | URL | Purpose |
|-------------|-----|---------|
| Staging | https://prismatic-staging.fly.dev | Pre-production testing |
| Production | https://prismatic-production.fly.dev | Live SaaS platform |

---

## Support Contacts

| Service | Contact |
|---------|---------|
| Fly.io Support | support@fly.io |
| Documentation | /DEPLOYMENT.md |
| Emergency | See DEPLOYMENT.md |

---

## Cost Summary

| Environment | Monthly Cost |
|-------------|--------------|
| Staging | ~$20 |
| Production | ~$120 |
| **Total** | **~$140** |

---

**ARCHER SUPREME - Quick Reference**  
For complete documentation, see `/DEPLOYMENT.md`

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
