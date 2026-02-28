---
name: deploy-meilisearch
description: Platform.
---

# /deploy-meilisearch - Standalone Meilisearch Deployment

**Purpose**: Deploy and manage standalone Meilisearch search engine on Fly.io for the Prismatic
Platform.

## Command Usage

```bash
/deploy-meilisearch [--create] [--update] [--scale]
```

## Overview

Deploys Meilisearch as a separate Fly.io application with:

- Persistent volume for index data
- Internal networking (only accessible by Prismatic app)
- Auto-scaling configuration
- Health monitoring

## Pre-Deployment Checklist

1. **Configuration Verification**
  - ✅ `fly.meilisearch.toml` exists and is valid
  - ✅ API key is generated and secure
  - ✅ Volume size is appropriate for data
1. **Network Setup**
  - ✅ Fly.io organization matches main app
  - ✅ Private networking is configured
  - ✅ Internal DNS is resolvable

## Deployment Steps

### Step 1: Create Meilisearch App (First Time)

```bash
# Create the Meilisearch app
fly apps create prismatic-meilisearch

# Create persistent volume
fly volumes create meilisearch_data \
  --size 10 \
  --region fra \
  --app prismatic-meilisearch

# Set API key secret
fly secrets set MEILI_MASTER_KEY=<generated-key> \
  --app prismatic-meilisearch
```

### Step 2: Deploy Meilisearch

```bash
# Deploy using the Meilisearch config
fly deploy -c fly.meilisearch.toml --remote-only

# Verify deployment
fly status --app prismatic-meilisearch
```

### Step 3: Configure Main App Connection

```bash
# Set Meilisearch URL in main app
fly secrets set \
  MEILISEARCH_URL=http://prismatic-meilisearch.internal:7700 \
  MEILISEARCH_API_KEY=<same-key-as-above> \
  --app prismatic
```

### Step 4: Verify Connection

```bash
# SSH into main app and test connection
fly ssh console --app prismatic

# In the console:
curl http://prismatic-meilisearch.internal:7700/health
```

## Meilisearch Configuration

### fly.meilisearch.toml

```toml
app = 'prismatic-meilisearch'
primary_region = 'fra'

[build]
  image = 'getmeili/meilisearch:v1.11'

[env]
  MEILI_ENV = 'production'
  MEILI_DB_PATH = '/meili_data'
  MEILI_HTTP_ADDR = '0.0.0.0:7700'
  MEILI_NO_ANALYTICS = 'true'

[[mounts]]
  source = 'meilisearch_data'
  destination = '/meili_data'
  initial_size = '10gb'

[http_service]
  internal_port = 7700
  force_https = false
  auto_stop_machines = 'off'
  auto_start_machines = true
  min_machines_running = 1

[[vm]]
  memory = '2gb'
  cpu_kind = 'shared'
  cpus = 2
```

## Index Management

### Create Search Indexes

Once deployed, create the necessary indexes:

```bash
# SSH into Meilisearch container
fly ssh console --app prismatic-meilisearch

# Or use the Elixir app to create indexes
```

### Configure Indexes

```elixir
# In your Elixir app
defmodule Prismatic.Meilisearch.Setup do
  def create_indexes do
    # OSINT Investigations Index
    Meilisearch.create_index("investigations", %{
      primaryKey: "id",
      searchableAttributes: [
        "title",
        "description",
        "findings"
      ],
      filterableAttributes: [
        "status",
        "investigation_type",
        "created_at"
      ],
      sortableAttributes: [
        "created_at",
        "updated_at"
      ]
    })

    # More indexes...
  end
end
```

## Scaling Operations

### Vertical Scaling (Increase Resources)

```bash
# Scale memory
fly scale memory 4096 --app prismatic-meilisearch

# Scale CPUs
fly scale vm dedicated-cpu-2x --app prismatic-meilisearch
```

### Volume Expansion

```bash
# Extend volume size
fly volumes extend <volume-id> \
  --size 20 \
  --app prismatic-meilisearch
```

## Monitoring

### Health Checks

```bash
# Check Meilisearch health
curl http://prismatic-meilisearch.internal:7700/health

# Get stats
curl http://prismatic-meilisearch.internal:7700/stats \
  -H "Authorization: Bearer <api-key>"
```

### Performance Monitoring

```bash
# View logs
fly logs --app prismatic-meilisearch

# Monitor metrics
fly dashboard --app prismatic-meilisearch
```

## Backup & Recovery

### Backup Index Data

```bash
# Create snapshot
fly ssh console --app prismatic-meilisearch -C "
  curl -X POST http://localhost:7700/snapshots \
    -H 'Authorization: Bearer $MEILI_MASTER_KEY'
"

# Download snapshot
fly sftp get /meili_data/snapshots/latest.snap \
  --app prismatic-meilisearch
```

### Restore from Backup

```bash
# Upload snapshot
fly sftp put backup.snap /meili_data/dumps/ \
  --app prismatic-meilisearch

# Restore
fly ssh console --app prismatic-meilisearch -C "
  curl -X POST http://localhost:7700/dumps/<dump-file>/restore \
    -H 'Authorization: Bearer $MEILI_MASTER_KEY'
"
```

## Troubleshooting

### Connection Issues

```bash
# Verify internal networking
fly ssh console --app prismatic

# Test DNS resolution
nslookup prismatic-meilisearch.internal

# Test connection
curl -v http://prismatic-meilisearch.internal:7700/health
```

### Performance Issues

```bash
# Check index size
curl http://prismatic-meilisearch.internal:7700/indexes/investigations/stats \
  -H "Authorization: Bearer <api-key>"

# Monitor resource usage
fly metrics --app prismatic-meilisearch
```

### Index Corruption

```bash
# Clear and rebuild index
curl -X DELETE http://prismatic-meilisearch.internal:7700/indexes/investigations \
  -H "Authorization: Bearer <api-key>"

# Recreate index (run setup from Elixir app)
```

## Security Considerations

1. **API Key Management**
  - Generate strong master key
  - Use separate search-only keys for frontend
  - Rotate keys periodically
1. **Network Isolation**
  - Only accessible via internal Fly.io network
  - No public internet exposure
  - Firewall rules in place
1. **Data Protection**
  - Encrypted volumes
  - Regular backups
  - Access logging enabled

## Cost Optimization

```bash
# Auto-stop when idle (not recommended for production)
fly scale count 0 --app prismatic-meilisearch

# Use shared CPUs for cost savings
fly scale vm shared-cpu-1x --app prismatic-meilisearch

# Adjust memory based on index size
fly scale memory 1024 --app prismatic-meilisearch
```

## Integration with Main App

### Runtime Configuration

```elixir
# config/runtime.exs
config :prismatic_storage_meilisearch,
  url: System.get_env("MEILISEARCH_URL"),
  api_key: System.get_env("MEILISEARCH_API_KEY"),
  indexes: [
    investigations: "investigations",
    profiles: "profiles",
    documents: "documents"
  ]
```

### Usage in Application

```elixir
# Search investigations
Prismatic.Search.search_investigations("john doe", filters: %{
  status: ["active", "completed"],
  created_after: ~D[2024-01-01]
})
```

## Flags

- `--create`: Create new Meilisearch app and volume
- `--update`: Update existing Meilisearch deployment
- `--scale <size>`: Scale resources (small/medium/large)

## Related Commands

- `/deploy-production` - Deploy main application
- `/index-rebuild` - Rebuild search indexes
- `/search-test` - Test search functionality

## Success Criteria

- ✅ Meilisearch app created and running
- ✅ Volume mounted and accessible
- ✅ Internal networking configured
- ✅ Main app can connect
- ✅ Indexes created successfully
- ✅ Search queries working
- ✅ Health checks passing

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
