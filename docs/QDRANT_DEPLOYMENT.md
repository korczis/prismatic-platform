# Qdrant Vector Database Deployment on Fly.io

**Date**: 2025-12-23
**Status**: Ready for Deployment
**URL**: https://prismatic-qdrant-prod.fly.dev

---

## 📋 Overview

Qdrant is a high-performance vector similarity search engine optimized for AI/ML applications. This deployment provides:

- ✅ **Persistent Storage**: 10GB unified volume (data + snapshots)
- ✅ **High Availability**: Auto-start/stop with minimum 1 instance
- ✅ **Health Monitoring**: HTTP health checks every 30s
- ✅ **Dual Protocol**: HTTP REST API (port 6333) + gRPC (port 6334)
- ✅ **Production Ready**: Frankfurt region, 2GB RAM, 2 CPUs

---

## 🚀 Quick Start

### 1. Create Qdrant App and Volumes

```bash
./scripts/deploy-qdrant.sh create
```

This will:
- Create `prismatic-qdrant-prod` app on Fly.io
- Create `qdrant_data` volume (10GB) in Frankfurt for data and snapshots

### 2. Deploy Qdrant

```bash
./scripts/deploy-qdrant.sh deploy
```

This will:
- Deploy official `qdrant/qdrant:latest` Docker image
- Mount persistent volume (10GB for data + snapshots)
- Configure HTTP + gRPC services
- Start health monitoring

### 3. Verify Deployment

```bash
./scripts/deploy-qdrant.sh status
```

Or manually:
```bash
# Check app status
fly status --app prismatic-qdrant-prod

# Test health endpoint
curl https://prismatic-qdrant-prod.fly.dev/healthz

# View logs
fly logs --app prismatic-qdrant-prod
```

---

## 🔌 Connection Details

### HTTP REST API

**Endpoint**: `https://prismatic-qdrant-prod.fly.dev`

**Health Check**:
```bash
curl https://prismatic-qdrant-prod.fly.dev/healthz
```

**List Collections**:
```bash
curl https://prismatic-qdrant-prod.fly.dev/collections
```

### gRPC API

**Endpoint**: `grpc://prismatic-qdrant-prod.fly.dev:6334`

**Elixir Client Example**:
```elixir
# Add to mix.exs
{:qdrant_ex, "~> 0.1.0"}

# Connect
{:ok, conn} = Qdrant.Connection.new(
  host: "prismatic-qdrant-prod.fly.dev",
  port: 6334,
  https: true
)

# Create collection
Qdrant.create_collection(conn, "my_vectors", %{
  vectors: %{size: 768, distance: "Cosine"}
})
```

---

## 📊 Configuration

### Fly.io Configuration (`fly.qdrant.toml`)

```toml
app = 'prismatic-qdrant-prod'
primary_region = 'fra'

[build]
  image = 'qdrant/qdrant:latest'

[env]
  QDRANT__SERVICE__HTTP_PORT = '6333'
  QDRANT__SERVICE__GRPC_PORT = '6334'
  QDRANT__STORAGE__STORAGE_PATH = '/qdrant/storage'

[[mounts]]
  source = 'qdrant_data'
  destination = '/qdrant/storage'
  initial_size = '10gb'
```

### Environment Variables

| Variable | Value | Description |
|----------|-------|-------------|
| `QDRANT__SERVICE__HTTP_PORT` | 6333 | HTTP API port |
| `QDRANT__SERVICE__GRPC_PORT` | 6334 | gRPC API port |
| `QDRANT__STORAGE__STORAGE_PATH` | /qdrant/storage | Data directory |
| `QDRANT__LOG_LEVEL` | INFO | Logging level |

### Volumes

| Volume | Size | Purpose |
|--------|------|---------|
| `qdrant_data` | 10GB | Vector data storage + snapshots (unified volume) |

---

## 🔧 Management Commands

### Deployment Script

```bash
# Create app and volumes (first time only)
./scripts/deploy-qdrant.sh create

# Deploy/update Qdrant
./scripts/deploy-qdrant.sh deploy

# Check status and logs
./scripts/deploy-qdrant.sh status

# Destroy app and volumes (DESTRUCTIVE!)
./scripts/deploy-qdrant.sh destroy
```

### Manual Fly.io Commands

```bash
# Deploy from config
fly deploy --config fly.qdrant.toml --app prismatic-qdrant-prod

# SSH into machine
fly ssh console --app prismatic-qdrant-prod

# Scale vertically
fly scale memory 4096 --app prismatic-qdrant-prod

# Scale horizontally (not recommended for Qdrant)
fly scale count 2 --app prismatic-qdrant-prod

# View secrets (if any)
fly secrets list --app prismatic-qdrant-prod

# Set API key (optional)
fly secrets set QDRANT__SERVICE__API_KEY=***REMOVED*** --app prismatic-qdrant-prod
```

---

## 📚 Qdrant Usage Examples

### Create Collection

```bash
curl -X PUT 'https://prismatic-qdrant-prod.fly.dev/collections/documents' \
  -H 'Content-Type: application/json' \
  -d '{
    "vectors": {
      "size": 768,
      "distance": "Cosine"
    }
  }'
```

### Insert Vectors

```bash
curl -X PUT 'https://prismatic-qdrant-prod.fly.dev/collections/documents/points' \
  -H 'Content-Type: application/json' \
  -d '{
    "points": [
      {
        "id": 1,
        "vector": [0.05, 0.61, 0.76, ...],
        "payload": {"text": "Hello world"}
      }
    ]
  }'
```

### Search Vectors

```bash
curl -X POST 'https://prismatic-qdrant-prod.fly.dev/collections/documents/points/search' \
  -H 'Content-Type: application/json' \
  -d '{
    "vector": [0.05, 0.61, 0.76, ...],
    "limit": 10
  }'
```

---

## 🔐 Security

### API Key (Optional)

Set API key for authentication:
```bash
fly secrets set QDRANT__SERVICE__API_KEY=$(openssl rand -hex 32) --app prismatic-qdrant-prod
```

Use in requests:
```bash
curl https://prismatic-qdrant-prod.fly.dev/collections \
  -H "api-key: ***REMOVED***"
```

### Private Network (Recommended)

Connect from Prismatic Platform via Fly.io private network:
```elixir
# Use internal URL
config :my_app, :qdrant_url, "http://prismatic-qdrant-prod.internal:6333"
```

---

## 📈 Monitoring

### Health Checks

- **Endpoint**: `/healthz`
- **Interval**: 30 seconds
- **Timeout**: 10 seconds
- **Grace Period**: 60 seconds

### Metrics

Qdrant exposes Prometheus metrics at `/metrics`:
```bash
curl https://prismatic-qdrant-prod.fly.dev/metrics
```

### Logs

```bash
# Real-time logs
fly logs --app prismatic-qdrant-prod

# Last 100 lines
fly logs --app prismatic-qdrant-prod | tail -100

# Follow logs
fly logs --app prismatic-qdrant-prod -f
```

---

## 💾 Backup & Restore

### Create Snapshot

```bash
curl -X POST 'https://prismatic-qdrant-prod.fly.dev/collections/documents/snapshots'
```

### List Snapshots

```bash
curl 'https://prismatic-qdrant-prod.fly.dev/collections/documents/snapshots'
```

### Download Snapshot

```bash
curl 'https://prismatic-qdrant-prod.fly.dev/collections/documents/snapshots/snapshot-name' \
  --output snapshot.tar
```

### Restore from Snapshot

```bash
curl -X PUT 'https://prismatic-qdrant-prod.fly.dev/collections/documents/snapshots/upload' \
  --data-binary @snapshot.tar
```

---

## 🚨 Troubleshooting

### Health Check Failing

```bash
# Check app status
fly status --app prismatic-qdrant-prod

# Check logs for errors
fly logs --app prismatic-qdrant-prod | grep -i error

# Restart machine
fly machine restart <machine-id> --app prismatic-qdrant-prod
```

### Out of Disk Space

```bash
# Check volume usage
fly ssh console --app prismatic-qdrant-prod -C "df -h /qdrant/storage"

# Extend volume
fly volumes extend <volume-id> --size 20 --app prismatic-qdrant-prod
```

### Connection Timeout

```bash
# Check if service is running
curl -I https://prismatic-qdrant-prod.fly.dev/healthz

# Check if DNS resolves
nslookup prismatic-qdrant-prod.fly.dev

# Check from inside Fly.io network
fly ssh console --app prismatic-prod -C "curl http://prismatic-qdrant-prod.internal:6333/healthz"
```

---

## 📊 Performance Tuning

### Increase Memory

```bash
fly scale memory 4096 --app prismatic-qdrant-prod
```

### Increase CPUs

```bash
fly scale vm shared-cpu-2x --app prismatic-qdrant-prod
```

### Optimize for Speed

Add to `fly.qdrant.toml`:
```toml
[env]
  QDRANT__STORAGE__PERFORMANCE__MAX_SEARCH_THREADS = '4'
  QDRANT__STORAGE__OPTIMIZERS__DELETED_THRESHOLD = '0.3'
```

---

## 🔗 Integration with Prismatic Platform

### Elixir Client Setup

```elixir
# config/runtime.exs
config :prismatic, :qdrant,
  url: System.get_env("QDRANT_URL", "http://prismatic-qdrant-prod.internal:6333"),
  api_key: System.get_env("QDRANT_API_KEY")

# lib/prismatic/vector_store.ex
defmodule Prismatic.VectorStore do
  def search_similar(query_vector, collection, limit \\ 10) do
    url = "#{qdrant_url()}/collections/#{collection}/points/search"

    body = %{
      vector: query_vector,
      limit: limit,
      with_payload: true
    }

    HTTPoison.post(url, Jason.encode!(body), headers())
  end

  defp qdrant_url, do: Application.get_env(:prismatic, :qdrant)[:url]
  defp headers, do: [{"Content-Type", "application/json"}, {"api-key", api_key()}]
  defp api_key, do: Application.get_env(:prismatic, :qdrant)[:api_key] || ""
end
```

---

## 📖 Resources

- **Qdrant Documentation**: https://qdrant.tech/documentation/
- **REST API Reference**: https://qdrant.tech/documentation/concepts/api/
- **gRPC API Reference**: https://qdrant.tech/documentation/concepts/grpc/
- **Fly.io Documentation**: https://fly.io/docs/

---

**Deployment Status**: ⏸️ Ready for Creation
**Next Step**: Run `./scripts/deploy-qdrant.sh create`
**Owner**: Prismatic Platform Team
**Last Updated**: 2025-12-23

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
