# Database Migration Guide - Prismatic IR/PVM

## Overview

This document provides comprehensive migration procedures for deploying the Prismatic IR/PVM database schema to production environments.

## Table of Contents

- [Migration Overview](#migration-overview)
- [Pre-Migration Checklist](#pre-migration-checklist)
- [Migration Execution](#migration-execution)
- [Rollback Procedures](#rollback-procedures)
- [Verification](#verification)
- [Troubleshooting](#troubleshooting)

---

## Migration Overview

### Database Schema

The IR/PVM application requires the following database schema:

**Tables**:
1. `tenants` - Multi-tenancy support
2. `users` - User accounts
3. `ir_cases` - Intermediate Representation workflow definitions
4. `pvm_programs` - Compiled PVM bytecode programs
5. `executions` - Workflow execution instances
6. `workflow_versions` - Version control for workflows

**Migrations**:
- `20251114000001_create_tenants_and_users.exs`
- `20251114000002_create_ir_cases.exs`
- `20251114000003_create_pvm_programs.exs`
- `20251114000004_create_executions.exs`
- `20251114000005_create_workflow_versions.exs`
- `20251114120000_add_updated_at_index.exs`

### Migration Dependencies

**Required**:
- PostgreSQL 14+ (recommended: PostgreSQL 16)
- Database user with `CREATE`, `ALTER`, `DROP` permissions
- Elixir 1.19+ with Ecto 3.12+
- Network access to PostgreSQL server

**Environment Variables**:
```bash
DATABASE_URL=postgresql://user:password@host:port/database
POOL_SIZE=10  # Optional, defaults to 10
```

---

## Pre-Migration Checklist

### 1. Database Preparation

**Local Development**:
```bash
# Create database
createdb prismatic_ir_pvm_dev

# Or via mix
mix ecto.create
```

**Staging**:
```bash
# Fly.io PostgreSQL
flyctl postgres create \
  --name prismatic-ir-pvm-staging-db \
  --region iad \
  --initial-cluster-size 1 \
  --vm-size shared-cpu-1x \
  --volume-size 10

# Attach to app
flyctl postgres attach prismatic-ir-pvm-staging-db \
  --app prismatic-ir-pvm-staging
```

**Production**:
```bash
# Fly.io PostgreSQL with HA
flyctl postgres create \
  --name prismatic-ir-pvm-production-db \
  --region iad \
  --initial-cluster-size 2 \
  --vm-size dedicated-cpu-2x \
  --volume-size 50

# Attach to app
flyctl postgres attach prismatic-ir-pvm-production-db \
  --app prismatic-ir-pvm-production
```

### 2. Backup Existing Data (If Applicable)

**Before running migrations in production**:

```bash
# Backup via Fly.io
flyctl postgres db create-snapshot \
  --app prismatic-ir-pvm-production-db

# Or manual backup
pg_dump -h <host> -U <user> -d <database> > backup_$(date +%Y%m%d_%H%M%S).sql

# Verify backup
ls -lh backup_*.sql
```

### 3. Verify Connection

```bash
# Test connection
mix run -e "PrismaticIrPvm.Repo.query!(\"SELECT 1\")"

# Or via psql
psql $DATABASE_URL -c "SELECT version();"
```

### 4. Check Migration Status

```bash
# List pending migrations
mix ecto.migrations

# Expected output if no migrations run yet:
# Status    Migration ID    Migration Name
# --------------------------------------------------
# down      20251114000001  create_tenants_and_users
# down      20251114000002  create_ir_cases
# down      20251114000003  create_pvm_programs
# down      20251114000004  create_executions
# down      20251114000005  create_workflow_versions
# down      20251114120000  add_updated_at_index
```

---

## Migration Execution

### Development Environment

```bash
# Run all pending migrations
mix ecto.migrate

# Expected output:
# [info] == Running 20251114000001 PrismaticIrPvm.Repo.Migrations.CreateTenantsAndUsers.change/0 forward
# [info] create table tenants
# [info] create table users
# [info] == Migrated 20251114000001 in 0.1s
# ... (similar for other migrations)
```

### Staging Environment

**Option 1: Automated (via release script)**:
```bash
# Deploy with migrations
flyctl deploy --config fly.staging.toml

# Migrations run automatically via release_command in fly.toml
```

**Option 2: Manual (via SSH)**:
```bash
# SSH into staging environment
flyctl ssh console --config fly.staging.toml

# Run migrations
/app/bin/migrate

# Or via remote command
flyctl ssh console --config fly.staging.toml -C "/app/bin/migrate"
```

### Production Environment

**IMPORTANT**: Always use manual migration in production for control and safety.

**Step-by-Step Procedure**:

1. **Put application in maintenance mode** (if applicable):
   ```bash
   # Set maintenance flag
   flyctl secrets set MAINTENANCE_MODE=true --app prismatic-ir-pvm-production

   # Or deploy maintenance page
   ```

2. **Verify database backup**:
   ```bash
   # Create snapshot
   flyctl postgres db create-snapshot --app prismatic-ir-pvm-production-db

   # List snapshots to verify
   flyctl postgres db list-snapshots --app prismatic-ir-pvm-production-db
   ```

3. **Run migrations**:
   ```bash
   # Connect to production
   flyctl ssh console --config fly.production.toml

   # Run migrations with verbose output
   /app/bin/migrate

   # Expected output:
   # [info] == Running migrations for PrismaticIrPvm.Repo
   # [info] == Running 20251114000001 PrismaticIrPvm.Repo.Migrations.CreateTenantsAndUsers.change/0 forward
   # [info] create table tenants
   # [info] create table users
   # [info] == Migrated 20251114000001 in 0.2s
   # ... (similar for other migrations)
   # [info] Migrations completed successfully
   ```

4. **Verify migrations**:
   ```bash
   # Check schema
   /app/bin/prismatic_ir_pvm eval "PrismaticIrPvm.Repo.query!(\"SELECT tablename FROM pg_tables WHERE schemaname = 'public';\")"

   # Check indexes
   /app/bin/prismatic_ir_pvm eval "PrismaticIrPvm.Repo.query!(\"SELECT indexname FROM pg_indexes WHERE schemaname = 'public';\")"
   ```

5. **Exit maintenance mode**:
   ```bash
   # Remove maintenance flag
   flyctl secrets unset MAINTENANCE_MODE --app prismatic-ir-pvm-production
   ```

---

## Rollback Procedures

### Rollback Single Migration

```bash
# Rollback last migration
mix ecto.rollback

# Rollback to specific version
mix ecto.rollback --to 20251114000005

# Rollback N migrations
mix ecto.rollback --step 2
```

### Production Rollback

**Emergency Rollback Procedure**:

1. **Immediate rollback** (if migration just ran):
   ```bash
   flyctl ssh console --config fly.production.toml

   # Rollback last migration
   /app/bin/prismatic_ir_pvm eval "PrismaticIrPvm.Release.rollback(PrismaticIrPvm.Repo, 1)"
   ```

2. **Restore from backup** (if data corruption):
   ```bash
   # Stop application
   flyctl apps stop --app prismatic-ir-pvm-production

   # Restore from snapshot
   flyctl postgres db restore-snapshot <snapshot-id> \
     --app prismatic-ir-pvm-production-db

   # Restart application
   flyctl apps start --app prismatic-ir-pvm-production
   ```

3. **Verify rollback**:
   ```bash
   # Check migration status
   flyctl ssh console --config fly.production.toml -C "/app/bin/prismatic_ir_pvm eval \"Ecto.Migrator.migrations(PrismaticIrPvm.Repo)\""
   ```

---

## Verification

### Post-Migration Checks

**1. Table Verification**:
```bash
# Development
mix run -e "PrismaticIrPvm.Repo.query!(\"SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;\")" | grep -E "tenants|users|ir_cases|pvm_programs|executions|workflow_versions"

# Expected tables:
# - tenants
# - users
# - ir_cases
# - pvm_programs
# - executions
# - workflow_versions
# - schema_migrations
```

**2. Index Verification**:
```bash
# Check critical indexes
mix run -e "PrismaticIrPvm.Repo.query!(\"SELECT indexname FROM pg_indexes WHERE schemaname = 'public' ORDER BY indexname;\")"

# Expected indexes (partial list):
# - ir_cases_tenant_id_updated_at_index
# - ir_cases_tenant_id_status_updated_at_index
# - executions_case_id_index
# - executions_tenant_id_index
```

**3. Foreign Key Verification**:
```bash
# Check foreign keys
mix run -e "PrismaticIrPvm.Repo.query!(\"SELECT conname FROM pg_constraint WHERE contype = 'f';\")"

# Expected foreign keys:
# - users_tenant_id_fkey
# - ir_cases_tenant_id_fkey
# - ir_cases_created_by_fkey
# - pvm_programs_case_id_fkey
# - executions_case_id_fkey
# - executions_program_id_fkey
```

**4. Data Integrity Verification**:
```bash
# Test insert/select
mix run -e "
  tenant = PrismaticIrPvm.Repo.insert!(%PrismaticIrPvm.Schemas.Tenant{name: \"Test Tenant\"})
  user = PrismaticIrPvm.Repo.insert!(%PrismaticIrPvm.Schemas.User{tenant_id: tenant.id, email: \"test@example.com\", name: \"Test User\"})
  IO.puts(\"Tenant ID: #{tenant.id}, User ID: #{user.id}\")
  PrismaticIrPvm.Repo.delete!(user)
  PrismaticIrPvm.Repo.delete!(tenant)
  IO.puts(\"Verification successful\")
"
```

**5. Performance Verification**:
```bash
# Check query performance on indexes
mix run -e "
  PrismaticIrPvm.Repo.query!(\"EXPLAIN ANALYZE SELECT * FROM ir_cases WHERE tenant_id = '00000000-0000-0000-0000-000000000000' ORDER BY updated_at DESC LIMIT 20;\")
" | grep "Index Scan"

# Should show "Index Scan using ir_cases_tenant_id_updated_at_index"
```

---

## Troubleshooting

### Common Issues

#### Issue 1: Migration Fails - Table Already Exists

**Error**:
```
** (Postgrex.Error) ERROR 42P07 (duplicate_table) relation "tenants" already exists
```

**Solution**:
```bash
# Check existing tables
mix run -e "PrismaticIrPvm.Repo.query!(\"SELECT tablename FROM pg_tables WHERE schemaname = 'public';\")"

# If tables exist, mark migrations as run
mix ecto.migrate --prefix public --log-migrations-sql

# Or manually insert into schema_migrations
mix run -e "PrismaticIrPvm.Repo.query!(\"INSERT INTO schema_migrations (version, inserted_at) VALUES (20251114000001, NOW());\")"
```

#### Issue 2: Connection Refused

**Error**:
```
** (DBConnection.ConnectionError) connection not available
```

**Solution**:
```bash
# Check DATABASE_URL
echo $DATABASE_URL

# Test connection
psql $DATABASE_URL -c "SELECT 1;"

# Verify Fly.io database
flyctl postgres db list --app prismatic-ir-pvm-staging-db

# Check if database is attached
flyctl postgres attach prismatic-ir-pvm-staging-db --app prismatic-ir-pvm-staging
```

#### Issue 3: Permission Denied

**Error**:
```
** (Postgrex.Error) ERROR 42501 (insufficient_privilege) permission denied for schema public
```

**Solution**:
```bash
# Grant permissions
psql $DATABASE_URL -c "GRANT ALL ON SCHEMA public TO <user>;"
psql $DATABASE_URL -c "GRANT ALL ON ALL TABLES IN SCHEMA public TO <user>;"

# Or use superuser for migrations (not recommended for production)
```

#### Issue 4: Migration Timeout

**Error**:
```
** (DBConnection.ConnectionError) connection timeout
```

**Solution**:
```bash
# Increase timeout
export DATABASE_TIMEOUT=60000

# Or in config
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  timeout: 60_000,
  connect_timeout: 60_000
```

#### Issue 5: Index Creation Slow

**Symptom**: Migration hangs during index creation

**Solution**:
```bash
# Create indexes concurrently (requires separate migration)
# Edit migration file:

def change do
  # Use :concurrently for large tables (requires custom SQL)
  execute "CREATE INDEX CONCURRENTLY IF NOT EXISTS ir_cases_tenant_id_updated_at_index ON ir_cases (tenant_id, updated_at);"
end

# Note: Cannot run in transaction, requires special handling
```

---

## Migration Best Practices

### 1. Always Test First

**Order of Environments**:
1. Local development
2. Staging
3. Production

**Never skip staging deployment!**

### 2. Backup Before Production

**Automated Backups**:
```bash
# Fly.io automatic snapshots
flyctl postgres db create-snapshot --app prismatic-ir-pvm-production-db

# Cron backup (recommended)
0 0 * * * flyctl postgres db create-snapshot --app prismatic-ir-pvm-production-db
```

### 3. Monitor Migration Progress

**Real-time Monitoring**:
```bash
# Watch migration logs
flyctl logs --config fly.production.toml | grep migration

# Monitor database activity
psql $DATABASE_URL -c "SELECT * FROM pg_stat_activity WHERE state = 'active';"
```

### 4. Use Transactions

**All migrations run in transactions by default**:
```elixir
defmodule PrismaticIrPvm.Repo.Migrations.CreateTable do
  use Ecto.Migration

  def change do
    # Automatically wrapped in transaction
    create table(:example)
  end
end
```

**Disable transactions for concurrent operations**:
```elixir
def change do
  @disable_ddl_transaction true

  # Create index without locking table
  execute "CREATE INDEX CONCURRENTLY ..."
end
```

### 5. Version Control

**Track All Migrations**:
```bash
# Commit migrations to git
git add priv/repo/migrations/
git commit -m "Add IR/PVM database schema migrations"

# Tag releases
git tag -a v0.1.0-schema -m "Initial IR/PVM schema"
```

---

## Advanced Topics

### Data Migration (Not Schema)

**Separate data migrations from schema migrations**:

```elixir
# Migration for schema change
defmodule AddStatusToIrCases do
  use Ecto.Migration

  def change do
    alter table(:ir_cases) do
      add :status, :string, default: "draft"
    end
  end
end

# Separate module for data migration
defmodule BackfillIrCaseStatus do
  use Ecto.Migration

  def up do
    # Update existing records
    execute "UPDATE ir_cases SET status = 'draft' WHERE status IS NULL;"
  end

  def down do
    # Rollback if needed
    execute "UPDATE ir_cases SET status = NULL WHERE status = 'draft';"
  end
end
```

### Blue-Green Migrations

**For zero-downtime deployments**:

1. **Phase 1**: Add new column (optional)
2. **Phase 2**: Deploy code that writes to both old and new
3. **Phase 3**: Backfill data
4. **Phase 4**: Deploy code that reads from new only
5. **Phase 5**: Remove old column

### Large Table Migrations

**For tables with millions of rows**:

```elixir
defmodule AddIndexToLargeTable do
  use Ecto.Migration
  @disable_ddl_transaction true
  @disable_migration_lock true

  def change do
    # Create index without locking table
    execute "CREATE INDEX CONCURRENTLY IF NOT EXISTS large_table_idx ON large_table (column);"
  end
end
```

---

## Database Maintenance

### Vacuum and Analyze

**After large migrations**:
```bash
# Analyze tables for query planner
psql $DATABASE_URL -c "ANALYZE ir_cases;"
psql $DATABASE_URL -c "ANALYZE executions;"

# Vacuum to reclaim space
psql $DATABASE_URL -c "VACUUM ANALYZE;"
```

### Monitoring

**Query Performance**:
```sql
-- Slow queries
SELECT query, mean_exec_time, calls
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 10;

-- Table sizes
SELECT tablename,
       pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;
```

---

## Security Considerations

### 1. Credentials Management

**Never commit credentials**:
```bash
# Use environment variables
export DATABASE_URL="postgresql://..."

# Or Fly.io secrets
flyctl secrets set DATABASE_URL="postgresql://..." --app prismatic-ir-pvm-production
```

### 2. Minimal Permissions

**Production database user**:
```sql
-- Create dedicated user
CREATE USER ir_pvm_app WITH PASSWORD 'secure_password';

-- Grant minimal permissions
GRANT CONNECT ON DATABASE prismatic_ir_pvm TO ir_pvm_app;
GRANT USAGE ON SCHEMA public TO ir_pvm_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO ir_pvm_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO ir_pvm_app;
```

### 3. SSL Connections

**Always use SSL in production**:
```elixir
# config/prod.exs
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  ssl: true,
  ssl_opts: [
    verify: :verify_peer,
    cacerts: :public_key.cacerts_get()
  ]
```

---

## Appendix: Migration Files

### 20251114000001 - Tenants and Users

Creates multi-tenancy foundation:
- `tenants` table with UUID primary key
- `users` table with foreign key to tenants
- Indexes on tenant_id for performance

### 20251114000002 - IR Cases

Creates IR workflow definitions:
- `ir_cases` table with JSONB for nodes/edges
- Foreign keys to tenants and users
- GIN index on JSONB for search

### 20251114000003 - PVM Programs

Creates compiled bytecode storage:
- `pvm_programs` table
- Foreign key to ir_cases
- JSONB for instructions

### 20251114000004 - Executions

Creates execution tracking:
- `executions` table
- Foreign keys to cases and programs
- JSONB for state and result
- Status enum for lifecycle

### 20251114000005 - Workflow Versions

Creates version control:
- `workflow_versions` table
- Foreign key to ir_cases
- Version number tracking
- Immutable history

### 20251114120000 - Performance Indexes

Adds composite indexes:
- `(tenant_id, updated_at)` for pagination
- `(tenant_id, status, updated_at)` for filtered lists
- Significant performance improvement for LiveView

---

**Last Updated**: 2025-11-14
**Maintainer**: DELTA Squad - Production Deployment Team
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
