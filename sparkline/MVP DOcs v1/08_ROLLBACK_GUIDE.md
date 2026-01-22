# Sparkline Rollback Guide

## Overview

This guide provides procedures to rollback to the stable snapshot of Sparkline taken on January 21, 2025, in case of critical failures or regressions.

## Current Snapshot Information

**Date**: January 21, 2025
**Git Commit**: Current HEAD (to be captured)
**Database Version**: Schema version with all migrations up to Jan 21
**Key Features**:
- JWT authentication fully implemented
- Credit system operational
- Dodo billing integration configured
- Counterfactual analysis fixed
- Canonical JSON contracts enforced

## Capture Current State

Before making changes, capture the current stable state:

```bash
# Save current git commit
git rev-parse HEAD > STABLE_COMMIT_20250121.txt

# Tag the current state
git tag -a stable-2025-01-21 -m "Stable snapshot before changes"
git push origin stable-2025-01-21

# Backup database schema
pg_dump $DATABASE_URL --schema-only > backup/schema_20250121.sql

# Backup critical configuration
cp -r config backup/config_20250121/
cp .env backup/env_20250121

# Create manifest
cat > backup/manifest_20250121.json << EOF
{
  "date": "2025-01-21",
  "git_commit": "$(git rev-parse HEAD)",
  "git_branch": "$(git branch --show-current)",
  "db_migration": "$(mix ecto.migrations | tail -1)",
  "elixir_version": "$(elixir --version | head -1)",
  "phoenix_version": "$(mix deps | grep phoenix | head -1)",
  "modified_files": $(git status --porcelain | wc -l)
}
EOF
```

## Rollback Procedures

### 1. Code Rollback

#### Quick Rollback (Git)

```bash
# Save current work (if needed)
git stash save "Pre-rollback changes $(date +%Y%m%d)"

# Rollback to stable tag
git checkout stable-2025-01-21

# Or rollback to specific commit
git checkout $(cat STABLE_COMMIT_20250121.txt)

# Force update if necessary (CAUTION)
git reset --hard stable-2025-01-21
```

#### Selective Rollback

```bash
# Rollback specific files only
git checkout stable-2025-01-21 -- lib/sparkline_web/router.ex
git checkout stable-2025-01-21 -- lib/sparkline_web/controllers/

# Rollback specific directories
git checkout stable-2025-01-21 -- lib/sparkline/billing/
git checkout stable-2025-01-21 -- lib/sparkline_web/plugs/
```

### 2. Database Rollback

#### Migration Rollback

```bash
# Check current migration status
mix ecto.migrations

# Rollback to specific version
mix ecto.rollback --to 20250121000000

# Or rollback last N migrations
mix ecto.rollback --step 3

# Rollback all migrations since date
mix ecto.rollback --to-exclusive $(mix ecto.migrations | grep "2025-01-21" | tail -1 | awk '{print $1}')
```

#### Full Schema Restore

```bash
# Drop and recreate database (DESTRUCTIVE)
mix ecto.drop
mix ecto.create

# Restore schema from backup
psql $DATABASE_URL < backup/schema_20250121.sql

# Run migrations up to stable point
mix ecto.migrate --to 20250121235959
```

### 3. Configuration Rollback

```bash
# Restore configuration files
cp -r backup/config_20250121/* config/

# Restore environment variables
cp backup/env_20250121 .env
source .env

# Restore secrets (if using secret management)
./scripts/restore_secrets.sh 20250121
```

### 4. Dependency Rollback

```bash
# Restore mix.exs and mix.lock
git checkout stable-2025-01-21 -- mix.exs mix.lock

# Clean and reinstall dependencies
mix deps.clean --all
mix deps.get
mix deps.compile
```

### 5. Asset Rollback

```bash
# Restore frontend assets
git checkout stable-2025-01-21 -- assets/

# Rebuild assets
cd assets && npm install && npm run deploy
mix phx.digest
```

## Production Rollback (Fly.io)

### Immediate Rollback

```bash
# List recent releases
fly releases --app sparkline

# Find stable release (around Jan 21)
STABLE_VERSION=v123  # Replace with actual version

# Deploy stable version
fly deploy --app sparkline --image registry.fly.io/sparkline:$STABLE_VERSION
```

### Database Rollback on Fly

```bash
# Connect to production console
fly ssh console --app sparkline

# Inside container
/app/bin/sparkline remote
```

Then in Elixir console:
```elixir
# Check migrations
Ecto.Migrator.migrations(Sparkline.Repo)

# Rollback to specific version
Ecto.Migrator.down(Sparkline.Repo, 20250122000000, Sparkline.Repo.Migrations.ProblematicMigration)
```

### Using Fly Backup

```bash
# List database backups
fly postgres backups list --app sparkline-db

# Restore from backup
fly postgres backups restore <backup-id> --app sparkline-db
```

## Staging Rollback

```bash
# For staging environment
fly deploy --app sparkline-staging --image registry.fly.io/sparkline-staging:$STABLE_VERSION

# Rollback staging database
fly ssh console --app sparkline-staging
mix ecto.rollback --step 5
```

## Verification After Rollback

### 1. System Health

```bash
# Check API health
curl https://api.sparkline.com/health

# Check critical endpoints
curl -X POST https://api.sparkline.com/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email": "test@example.com", "password": "test"}'
```

### 2. Database Integrity

```bash
# Connect to database
psql $DATABASE_URL

# Check table structure
\d+ users
\d+ analyses
\d+ credit_transactions

# Verify data integrity
SELECT COUNT(*) FROM users;
SELECT COUNT(*) FROM analyses WHERE created_at > '2025-01-21';
```

### 3. Feature Verification

Run the verification playbook:
```bash
./scripts/verify_sparkline.sh
```

Key features to verify:
- [ ] JWT authentication works
- [ ] API key authentication works
- [ ] Credit system functional
- [ ] Analysis endpoints working
- [ ] Billing webhooks active
- [ ] Counterfactual analysis correct

## Partial Rollback Strategies

### Rollback Specific Features

```bash
# Rollback only authentication
git checkout stable-2025-01-21 -- lib/sparkline/auth/
git checkout stable-2025-01-21 -- lib/sparkline_web/plugs/*auth*.ex

# Rollback only billing
git checkout stable-2025-01-21 -- lib/sparkline/billing/
git checkout stable-2025-01-21 -- lib/sparkline_web/controllers/api/v1/billing_controller.ex
```

### Feature Flags Disable

```elixir
# In config/runtime.exs
config :sparkline, :feature_flags,
  new_billing_system: false,
  jwt_v2: false,
  enhanced_analysis: false
```

### Circuit Breaker

```elixir
# Emergency disable in router
defmodule SparklineWeb.Router do
  # Add emergency bypass
  if System.get_env("EMERGENCY_ROLLBACK") == "true" do
    forward "/", SparklineWeb.LegacyRouter
  else
    # Normal routing...
  end
end
```

## Rollback Checklist

### Pre-Rollback
- [ ] Identify the issue requiring rollback
- [ ] Document current state
- [ ] Notify team of rollback plan
- [ ] Backup current database
- [ ] Stop background jobs

### During Rollback
- [ ] Set maintenance mode
- [ ] Rollback code
- [ ] Rollback database if needed
- [ ] Restore configuration
- [ ] Clear caches
- [ ] Restart services

### Post-Rollback
- [ ] Verify system health
- [ ] Test critical features
- [ ] Check data integrity
- [ ] Monitor error rates
- [ ] Document rollback completion
- [ ] Plan forward fix

## Emergency Contacts

If rollback fails or causes issues:

1. **Check Logs**:
```bash
fly logs --app sparkline --tail
```

2. **Database Admin**:
```bash
fly postgres connect --app sparkline-db
```

3. **Emergency Shutdown**:
```bash
fly scale count 0 --app sparkline
```

4. **Support Channels**:
- Fly.io Status: https://status.fly.io
- Database backups: Automated daily at 02:00 UTC

## Recovery Timeline

Typical rollback durations:

| Component | Duration | Impact |
|-----------|----------|--------|
| Code only | 5-10 min | Minimal |
| Config only | 5 min | Minimal |
| Database schema | 15-30 min | Service interruption |
| Full rollback | 30-60 min | Complete downtime |
| With data restore | 1-3 hours | Extended downtime |

## Rollback Scripts

### save_rollback_point.sh

```bash
#!/bin/bash
# Save current state as rollback point

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_DIR="backup/$TIMESTAMP"

mkdir -p $BACKUP_DIR

# Save git state
git rev-parse HEAD > "$BACKUP_DIR/git_commit.txt"
git status --porcelain > "$BACKUP_DIR/git_status.txt"

# Save database schema
pg_dump $DATABASE_URL --schema-only > "$BACKUP_DIR/schema.sql"

# Save configuration
cp -r config "$BACKUP_DIR/"
cp .env "$BACKUP_DIR/"

# Save mix deps
cp mix.lock "$BACKUP_DIR/"

echo "Rollback point saved to $BACKUP_DIR"
```

### quick_rollback.sh

```bash
#!/bin/bash
# Quick rollback to stable snapshot

set -e

echo "🔄 Starting rollback to stable-2025-01-21..."

# Stop services
echo "Stopping services..."
# systemctl stop sparkline (or appropriate command)

# Rollback code
echo "Rolling back code..."
git fetch origin
git checkout stable-2025-01-21

# Restore dependencies
echo "Restoring dependencies..."
mix deps.get
mix compile

# Rollback database if needed
read -p "Rollback database? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
  mix ecto.rollback --to 20250121235959
fi

# Clear caches
echo "Clearing caches..."
mix phx.digest.clean --all
redis-cli FLUSHALL

# Restart services
echo "Restarting services..."
# systemctl start sparkline

echo "✅ Rollback complete!"
```

## Preventing Future Issues

### 1. Pre-deployment Validation

Always run before deploying:
```bash
mix test
mix credo --strict
mix dialyzer
mix doctor
```

### 2. Staged Rollouts

Deploy to staging first:
```bash
fly deploy --app sparkline-staging
# Monitor for 24 hours
fly deploy --app sparkline
```

### 3. Backup Schedule

Ensure automatic backups:
```cron
0 2 * * * /app/scripts/backup_database.sh
0 */6 * * * /app/scripts/backup_config.sh
```

### 4. Monitoring

Set up alerts for:
- Error rate > 1%
- Response time > 500ms
- Credit balance anomalies
- Failed authentication > 10/min

## Documentation

After any rollback:

1. Document the issue that triggered rollback
2. Document the rollback procedure used
3. Create incident report
4. Update this guide with lessons learned
5. Plan permanent fix

Store in: `/docs/incidents/YYYY-MM-DD-rollback.md`