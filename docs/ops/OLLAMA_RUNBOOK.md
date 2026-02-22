# Ollama Local LLM Operations Runbook

**Version:** 1.0.0
**Last Updated:** 2026-01-21
**Owner:** Platform Engineering
**Review Cycle:** Quarterly
**Classification:** PRODUCTION INFRASTRUCTURE

---

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Deployment Procedures](#deployment-procedures)
4. [Model Management](#model-management)
5. [Health Monitoring](#health-monitoring)
6. [Troubleshooting](#troubleshooting)
7. [Scaling & Performance](#scaling--performance)
8. [Emergency Procedures](#emergency-procedures)
9. [Cost Management](#cost-management)

---

## Overview

### Purpose

This runbook provides operational procedures for managing the Ollama Local LLM service deployed on Fly.io. Ollama provides cost-optimized local AI inference for the Prismatic Platform.

### Service Details

| Property | Value |
|----------|-------|
| **App Name** | `prismatic-ollama` |
| **Region** | `fra` (Frankfurt) |
| **GPU** | L40S (48GB VRAM) |
| **Memory** | 16GB RAM |
| **Storage** | 50GB persistent volume |
| **Internal URL** | `http://prismatic-ollama.internal:11434` |

### Success Criteria

- Response time < 5 seconds for code generation
- Availability > 99.5%
- GPU utilization < 80% sustained
- Model load time < 60 seconds

---

## Architecture

### Network Topology

```
┌─────────────────────────────────────────────────────────────┐
│                    FLY.IO INTERNAL NETWORK                  │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  ┌─────────────────┐          ┌─────────────────┐          │
│  │ prismatic-      │   HTTP   │ prismatic-      │          │
│  │ staging         │ ───────► │ ollama          │          │
│  │                 │  :11434  │ (GPU: L40S)     │          │
│  └─────────────────┘          └─────────────────┘          │
│           │                            │                    │
│           │                            │                    │
│  ┌─────────────────┐          ┌─────────────────┐          │
│  │ prismatic-      │   HTTP   │ ollama_models   │          │
│  │ production      │ ───────► │ (50GB Volume)   │          │
│  │                 │  :11434  │                 │          │
│  └─────────────────┘          └─────────────────┘          │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

### Components

| Component | Description | Location |
|-----------|-------------|----------|
| Ollama Service | Local LLM inference engine | `prismatic-ollama.fly.dev` |
| Models Volume | Persistent model storage | `ollama_models` (50GB) |
| OllamaAdapter | Elixir API client | `apps/prismatic/lib/prismatic/llm/adapters/ollama_adapter.ex` |
| Embeddings Provider | Vector embeddings client | `apps/prismatic/lib/prismatic/embeddings/providers/ollama.ex` |

---

## Deployment Procedures

### Initial Setup (First Time)

```bash
# 1. Create app and volume
./scripts/deploy-ollama.sh create

# 2. Deploy Ollama service
./scripts/deploy-ollama.sh deploy

# 3. Install recommended models
./scripts/deploy-ollama.sh models

# 4. Verify health
./scripts/deploy-ollama.sh health

# 5. Configure main apps
fly secrets set OLLAMA_BASE_URL=http://prismatic-ollama.internal:11434 --app prismatic-staging
fly secrets set OLLAMA_BASE_URL=http://prismatic-ollama.internal:11434 --app prismatic-production
```

### Routine Deployment

```bash
# Deploy updates
./scripts/deploy-ollama.sh deploy

# Check status
./scripts/deploy-ollama.sh status
```

### Rollback

```bash
# List recent deployments
fly releases list --app prismatic-ollama

# Rollback to previous version
fly deploy --image registry.fly.io/prismatic-ollama:v<version> --app prismatic-ollama
```

---

## Model Management

### Installed Models

| Model | Size | Use Case | VRAM Usage |
|-------|------|----------|------------|
| `qwen3:8b` | 4.7GB | Code generation, analysis | ~8GB |
| `deepseek-coder:6.7b` | 3.8GB | Specialized coding | ~7GB |
| `nomic-embed-text` | 275MB | Text embeddings | ~1GB |

### Installing New Models

```bash
# SSH into Ollama container
fly ssh console --app prismatic-ollama

# Pull a model
ollama pull llama3:8b

# List installed models
ollama list

# Remove a model
ollama rm modelname
```

### Model Selection Guidelines

| Task | Recommended Model | Alternative |
|------|-------------------|-------------|
| Code generation | `qwen3:8b` | `deepseek-coder:6.7b` |
| Code review | `qwen3:8b` | `llama3:8b` |
| Documentation | `qwen3:8b` | `mistral:7b` |
| Embeddings | `nomic-embed-text` | `bge-m3` |

---

## Health Monitoring

### Health Endpoints

| Endpoint | Method | Expected Response |
|----------|--------|-------------------|
| `/api/tags` | GET | 200 OK with model list |
| `/api/version` | GET | 200 OK with version info |

### Health Check Commands

```bash
# Quick health check
curl -s http://prismatic-ollama.internal:11434/api/tags | jq

# Test inference
curl http://prismatic-ollama.internal:11434/api/generate \
  -d '{"model": "qwen3:8b", "prompt": "Hello", "stream": false}'

# Check GPU usage
fly ssh console --app prismatic-ollama -C "nvidia-smi"
```

### Monitoring Alerts

| Metric | Warning | Critical |
|--------|---------|----------|
| Response time | > 10s | > 30s |
| GPU utilization | > 80% | > 95% |
| Memory usage | > 12GB | > 15GB |
| Error rate | > 1% | > 5% |

---

## Troubleshooting

### Common Issues

#### Issue: Ollama Not Responding

**Symptoms:**
- Connection timeout
- 502/503 errors

**Diagnosis:**
```bash
fly status --app prismatic-ollama
fly logs --app prismatic-ollama | tail -50
```

**Resolution:**
```bash
# Restart the machine
fly machine restart --app prismatic-ollama

# If persistent, redeploy
./scripts/deploy-ollama.sh deploy
```

#### Issue: Model Not Loading

**Symptoms:**
- "Model not found" errors
- Long model load times

**Diagnosis:**
```bash
fly ssh console --app prismatic-ollama -C "ollama list"
fly ssh console --app prismatic-ollama -C "df -h"
```

**Resolution:**
```bash
# Re-pull the model
fly ssh console --app prismatic-ollama -C "ollama pull qwen3:8b"

# Clear model cache and re-pull
fly ssh console --app prismatic-ollama -C "rm -rf /root/.ollama/models/blobs/*"
fly ssh console --app prismatic-ollama -C "ollama pull qwen3:8b"
```

#### Issue: GPU Not Available

**Symptoms:**
- Slow inference (CPU fallback)
- "CUDA not available" in logs

**Diagnosis:**
```bash
fly ssh console --app prismatic-ollama -C "nvidia-smi"
```

**Resolution:**
```bash
# Redeploy to get fresh GPU allocation
./scripts/deploy-ollama.sh deploy

# If persistent, check GPU availability
fly platform vm-sizes
```

#### Issue: Out of Memory

**Symptoms:**
- OOM kills in logs
- Service restarts

**Diagnosis:**
```bash
fly logs --app prismatic-ollama | grep -i "memory\|oom\|killed"
```

**Resolution:**
```bash
# Reduce max loaded models
fly ssh console --app prismatic-ollama -C "export OLLAMA_MAX_LOADED_MODELS=2"

# Or increase VM memory in fly.ollama.toml
# memory = '32gb'
./scripts/deploy-ollama.sh deploy
```

---

## Scaling & Performance

### Current Configuration

```toml
[[vm]]
  memory = '16gb'
  cpu_kind = 'performance'
  cpus = 4
  gpu_kind = 'l40s'
  gpus = 1
```

### Scaling Options

| Config | Memory | GPU | Cost/hr | Use Case |
|--------|--------|-----|---------|----------|
| Basic | 16GB | L40S | ~$2.50 | Standard workloads |
| Enhanced | 32GB | L40S | ~$3.00 | Large models |
| Premium | 32GB | A100-40GB | ~$3.50 | High throughput |

### Performance Tuning

```bash
# Increase parallelism (in fly.ollama.toml)
OLLAMA_NUM_PARALLEL = '8'

# Enable flash attention
OLLAMA_FLASH_ATTENTION = '1'

# Increase loaded models (if VRAM permits)
OLLAMA_MAX_LOADED_MODELS = '4'
```

---

## Emergency Procedures

### Service Down

**RTO Target:** < 5 minutes

1. **Assess impact:**
   ```bash
   fly status --app prismatic-ollama
   fly logs --app prismatic-ollama | tail -100
   ```

2. **Attempt restart:**
   ```bash
   fly machine restart --app prismatic-ollama
   ```

3. **If restart fails, redeploy:**
   ```bash
   ./scripts/deploy-ollama.sh deploy
   ```

4. **Verify recovery:**
   ```bash
   ./scripts/deploy-ollama.sh health
   ```

### Failover to Cloud LLM

If Ollama is unavailable, the LLM Router automatically falls back to cloud providers:

1. **Verify fallback is working:**
   ```elixir
   # In IEx
   Prismatic.LLM.Router.route_request(%{complexity: :simple})
   # Should return cloud provider when Ollama unhealthy
   ```

2. **Force cloud routing (temporary):**
   ```bash
   # Set empty OLLAMA_BASE_URL to disable
   fly secrets set OLLAMA_BASE_URL="" --app prismatic-staging
   ```

3. **Restore Ollama routing:**
   ```bash
   fly secrets set OLLAMA_BASE_URL=http://prismatic-ollama.internal:11434 --app prismatic-staging
   ```

---

## Cost Management

### Current Costs

| Resource | Unit Cost | Monthly Estimate |
|----------|-----------|------------------|
| L40S GPU | $2.50/hr | ~$1,800/mo (24/7) |
| Storage (50GB) | $0.15/GB/mo | ~$7.50/mo |
| Network | Internal free | $0 |
| **Total** | | **~$1,810/mo** |

### Cost Optimization

1. **Auto-stop for dev/staging:**
   ```toml
   # fly.ollama.toml
   auto_stop_machines = true
   min_machines_running = 0
   ```

2. **Scheduled scaling:**
   ```bash
   # Scale down during off-hours
   fly scale count 0 --app prismatic-ollama

   # Scale up for business hours
   fly scale count 1 --app prismatic-ollama
   ```

3. **Right-size GPU:**
   - L40S: $2.50/hr - Best value for 7B-13B models
   - A100-40GB: $3.50/hr - Only for 30B+ models

---

## Appendix

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `OLLAMA_BASE_URL` | `http://localhost:11434` | Ollama API endpoint |
| `OLLAMA_DEFAULT_MODEL` | `qwen3:8b` | Default model for requests |
| `OLLAMA_TIMEOUT` | `120000` | Request timeout (ms) |
| `OLLAMA_CODE_MODEL` | `qwen3:8b` | Model for code tasks |
| `OLLAMA_EMBEDDINGS_MODEL` | `nomic-embed-text` | Model for embeddings |

### Related Files

| File | Purpose |
|------|---------|
| `fly.ollama.toml` | Fly.io deployment config |
| `scripts/deploy-ollama.sh` | Deployment script |
| `apps/prismatic/lib/prismatic/llm/adapters/ollama_adapter.ex` | Elixir adapter |
| `apps/prismatic/lib/prismatic/embeddings/providers/ollama.ex` | Embeddings provider |
| `.aiad/agents/ollama-coordinator.agent.md` | AIAD agent spec |
| `.aiad/commands/ollama.cmd.md` | AIAD command spec |

### Useful Commands

```bash
# Deployment
./scripts/deploy-ollama.sh create   # First-time setup
./scripts/deploy-ollama.sh deploy   # Deploy service
./scripts/deploy-ollama.sh models   # Install models
./scripts/deploy-ollama.sh status   # Check status
./scripts/deploy-ollama.sh health   # Health check

# Fly.io operations
fly status --app prismatic-ollama
fly logs --app prismatic-ollama
fly ssh console --app prismatic-ollama
fly proxy 11434:11434 --app prismatic-ollama

# Ollama CLI (via SSH)
ollama list                         # List models
ollama pull <model>                 # Install model
ollama rm <model>                   # Remove model
ollama show <model>                 # Model info
```

---

**Document Owner:** Platform Engineering
**Last Review:** 2026-01-21
**Next Review:** 2026-04-21

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
