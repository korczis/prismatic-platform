# Prismatic Perimeter - Deployment Guide

## Overview

This guide covers deploying Prismatic Perimeter as a standalone service to Fly.io staging and production environments.

## Architecture

**Standalone Service**: Perimeter runs independently with its own Phoenix endpoint
- Port: 4001 (internal)
- Exposed endpoints: `/health`, `/api/perimeter/docs`, `/api/perimeter/openapi.json`
- Memory: 2GB (configurable)
- Storage: 2GB persistent volume for data
- Region: Frankfurt (fra) - European data sovereignty

## Prerequisites

### Required Tools

```bash
# Install Fly CLI
curl -L https://fly.io/install.sh | sh

# Authenticate with Fly.io
fly auth login

# Verify Elixir/Mix
elixir --version  # Should be 1.17+
mix --version
```

### Environment Variables

```bash
# Optional - script will generate if not set
export PERIMETER_SECRET_KEY_BASE="***REMOVED***-base"
export PERIMETER_RELEASE_COOKIE="your-release-cookie"
```

## Deployment to Staging

### One-Command Deployment

```bash
./scripts/deploy-perimeter-staging.sh
```

This script will:
1. ✅ Check prerequisites (Fly CLI, authentication, config files)
2. ✅ Create Fly.io app if it doesn't exist
3. ✅ Create persistent volume (2GB)
4. ✅ Deploy secrets (SECRET_KEY_BASE, RELEASE_COOKIE)
5. ✅ Build and deploy application
6. ✅ Run smoke tests (health, Swagger UI, OpenAPI spec)
7. ✅ Display deployment summary

### Manual Step-by-Step Deployment

If you prefer manual control:

#### 1. Create App

```bash
fly apps create prismatic-perimeter-staging --org linhbadass
```

#### 2. Create Volume

```bash
fly volumes create perimeter_staging_data \
  --region fra \
  --size 2 \
  --app prismatic-perimeter-staging
```

#### 3. Set Secrets

```bash
# Generate secrets
SECRET_KEY_BASE=$(mix phx.gen.secret)
RELEASE_COOKIE=$(mix phx.gen.secret | head -c 32)

# Deploy secrets
fly secrets set \
  -a prismatic-perimeter-staging \
  SECRET_KEY_BASE="$SECRET_KEY_BASE" \
  RELEASE_COOKIE="$RELEASE_COOKIE" \
  PHX_HOST="prismatic-perimeter-staging.fly.dev"
```

#### 4. Build Release

```bash
MIX_ENV=prod mix release perimeter --overwrite
```

#### 5. Deploy

```bash
fly deploy -a prismatic-perimeter-staging --config fly.perimeter.staging.toml
```

## Verification

### Health Checks

```bash
# Health endpoint
curl https://prismatic-perimeter-staging.fly.dev/health

# Expected response:
# {"status":"healthy","service":"prismatic_perimeter","timestamp":"2025-01-29T..."}
```

### Swagger UI

Open in browser:
```
https://prismatic-perimeter-staging.fly.dev/api/perimeter/docs
```

### OpenAPI Specification

```bash
curl https://prismatic-perimeter-staging.fly.dev/api/perimeter/openapi.json
```

### Application Status

```bash
# Check deployment status
fly status -a prismatic-perimeter-staging

# Monitor logs
fly logs -a prismatic-perimeter-staging

# View metrics
fly dashboard prismatic-perimeter-staging
```

## Configuration

### Fly.io Configuration

See `fly.perimeter.staging.toml`:

```toml
app = 'prismatic-perimeter-staging'
primary_region = 'fra'

[env]
  PHX_HOST = 'prismatic-perimeter-staging.fly.dev'
  PORT = '8080'
  PERIMETER_MODE = 'standalone'
  PERIMETER_PORT = '4001'

[http_service]
  internal_port = 4001
  force_https = true

[[vm]]
  memory = '2gb'
  cpu_kind = 'shared'
  cpus = 1
```

### Scaling

```bash
# Scale horizontally (add more machines)
fly scale count 2 -a prismatic-perimeter-staging

# Scale vertically (increase memory)
fly scale memory 4096 -a prismatic-perimeter-staging

# Scale down
fly scale count 1 -a prismatic-perimeter-staging
```

### Resource Limits

Current configuration:
- **Memory**: 2GB (suitable for moderate traffic)
- **CPU**: 1 shared CPU
- **Storage**: 2GB persistent volume
- **Concurrency**: 200 soft limit, 300 hard limit

Recommended scaling thresholds:
- **>100 requests/second**: Scale to 2+ machines
- **>70% memory usage**: Increase memory to 4GB
- **>80% CPU usage**: Add more machines or upgrade CPU

## Monitoring

### Built-in Health Checks

Fly.io automatically monitors:
- `/health` endpoint (every 15 seconds)
- `/api/perimeter/docs` endpoint (every 30 seconds)

### Manual Health Monitoring

```bash
# Check all health indicators
fly checks list -a prismatic-perimeter-staging

# Watch logs in real-time
fly logs -a prismatic-perimeter-staging --follow

# SSH into machine for debugging
fly ssh console -a prismatic-perimeter-staging
```

### Metrics

Access metrics dashboard:
```bash
fly dashboard prismatic-perimeter-staging
```

Metrics include:
- Request rate
- Response times
- Memory usage
- CPU usage
- Network I/O

## Troubleshooting

### Deployment Fails

```bash
# Check build logs
fly logs -a prismatic-perimeter-staging

# Verify secrets are set
fly secrets list -a prismatic-perimeter-staging

# Check machine status
fly status -a prismatic-perimeter-staging --all

# Restart application
fly apps restart prismatic-perimeter-staging
```

### Health Check Failures

```bash
# Check logs for errors
fly logs -a prismatic-perimeter-staging | grep ERROR

# Verify endpoint responds
curl -v https://prismatic-perimeter-staging.fly.dev/health

# SSH and check process
fly ssh console -a prismatic-perimeter-staging
ps aux | grep beam
```

### Out of Memory

```bash
# Check current usage
fly status -a prismatic-perimeter-staging

# Scale memory
fly scale memory 4096 -a prismatic-perimeter-staging

# Or restart to clear memory
fly apps restart prismatic-perimeter-staging
```

### Connection Timeouts

```bash
# Check health checks
fly checks list -a prismatic-perimeter-staging

# Increase timeout in fly.toml
# Edit http_service.checks.timeout and redeploy
```

## Rollback

If deployment fails or causes issues:

```bash
# List recent releases
fly releases -a prismatic-perimeter-staging

# Rollback to previous version
fly releases rollback <version> -a prismatic-perimeter-staging
```

## Production Deployment

### Checklist Before Production

- [ ] Staging has been running stable for 24+ hours
- [ ] All smoke tests pass
- [ ] Load testing completed
- [ ] Security review completed
- [ ] Secrets properly configured
- [ ] Monitoring and alerting configured
- [ ] Backup strategy defined
- [ ] Disaster recovery plan documented

### Production Configuration

Create `fly.perimeter.production.toml` with:
- App name: `prismatic-perimeter-production`
- Increased resources (4GB memory, 2 CPUs)
- Multiple regions for redundancy
- Stricter health check timeouts

### Production Deployment

```bash
# Create production script
cp scripts/deploy-perimeter-staging.sh scripts/deploy-perimeter-production.sh

# Update app name and config file
# Edit script to use fly.perimeter.production.toml

# Deploy
./scripts/deploy-perimeter-production.sh
```

## Maintenance

### Regular Tasks

**Daily**:
- Monitor logs for errors
- Check health check status
- Verify API response times

**Weekly**:
- Review resource usage trends
- Check for updates (Elixir, Phoenix, dependencies)
- Verify backup integrity

**Monthly**:
- Load testing
- Security audit
- Performance optimization review

### Updates

```bash
# Update dependencies
mix deps.update --all

# Test locally
mix test

# Deploy to staging first
./scripts/deploy-perimeter-staging.sh

# Monitor staging for 24 hours
# Then deploy to production
```

## Support

### Log Collection

```bash
# Export recent logs
fly logs -a prismatic-perimeter-staging > perimeter-logs-$(date +%Y%m%d).txt

# Export with timestamps
fly logs -a prismatic-perimeter-staging --timestamps > logs.txt
```

### Performance Profiling

```bash
# SSH into machine
fly ssh console -a prismatic-perimeter-staging

# Run Observer (requires X11 forwarding)
/app/bin/perimeter remote

# Check memory
:observer.start()
```

## Security

### Secrets Management

- ✅ Never commit secrets to git
- ✅ Use `fly secrets set` for sensitive values
- ✅ Rotate secrets regularly (every 90 days)
- ✅ Use different secrets for staging and production

### Network Security

- ✅ HTTPS enforced by default
- ✅ Health checks over HTTP (internal only)
- ✅ No public database access
- ✅ Private networking for inter-app communication

### Compliance

- ✅ Data stored in EU region (Frankfurt)
- ✅ GDPR compliant
- ✅ Audit logs enabled
- ✅ Encrypted at rest

## Cost Optimization

### Current Costs (Estimated)

Staging environment:
- **Compute**: ~$15/month (2GB shared CPU)
- **Storage**: ~$0.15/month (2GB volume)
- **Network**: ~$1/month (typical usage)
- **Total**: ~$16-20/month

### Optimization Tips

1. **Auto-stop machines**: Enable for staging
2. **Right-size resources**: Monitor usage and adjust
3. **Use shared CPU**: Sufficient for most workloads
4. **Regional placement**: Keep in single region for staging

## References

- [Fly.io Documentation](https://fly.io/docs/)
- [Phoenix Deployment Guide](https://hexdocs.pm/phoenix/deployment.html)
- [Elixir Releases](https://hexdocs.pm/mix/Mix.Tasks.Release.html)
- [Prismatic Perimeter CLAUDE.md](./CLAUDE.md)

---

**Last Updated**: 2025-01-29
**Maintained By**: Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
