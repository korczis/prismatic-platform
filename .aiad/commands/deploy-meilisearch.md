
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/deploy-meilisearch`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /deploy-meilisearch - Meilisearch Deployment Command

**Command**: `/deploy-meilisearch` **Agent**: `devops-deployment-specialist` **Category**:
deployment **Priority**: high

## Description

Deploy and configure Meilisearch search engine for the Prismatic Platform with full-text search
capabilities.

## Command Specification

`command-spec yaml command-spec: id: "deploy-meilisearch" name: "/deploy-meilisearch" version: "1.0.0" agent: "devops-deployment-specialist" invocation: prefix: "/" argument_hint: "[ENVIRONMENT] [OPTIONS]" model: "claude-sonnet-4-20250514" tools: [Bash, Read, Write, Edit] parameters: - name: "environment" position: 1 required: false type: "string" values: ["development", "staging", "production"] default: "development" description: "Deployment environment" options: - name: "--version" type: "string" default: "latest" description: "Meilisearch version to deploy" - name: "--master-key" type: "string" description: "Master key for Meilisearch (auto-generated if not provided)" - name: "--port" type: "integer" default: 7700 description: "Port for Meilisearch service" - name: "--docker" type: "boolean" default: true description: "Deploy using Docker" metadata: category: "deployment" priority: "high" source: ".claude/commands/deploy-meilisearch.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **devops-deployment-specialist** agent, which provides: - Meilisearch
installation and configuration - Index creation and management - Docker deployment support -
Environment-specific settings - Health check and validation

## Parameters

- **$1** (environment): development, staging, production (default: development)

## Options

- `--version=VERSION`: Meilisearch version (default: latest) - `--master-key=KEY`: Master key
(auto-generated if not provided) - `--port=PORT`: Service port (default: 7700) - `--docker`: Deploy
using Docker (default: true)

## Usage Examples

```bash
# Deploy to development (Docker)
/deploy-meilisearch development

# Deploy to staging
/deploy-meilisearch staging --master-key=$MEILI_MASTER_KEY

# Deploy specific version
/deploy-meilisearch production --version=1.4.0

# Custom port
/deploy-meilisearch development --port=7701

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Deployment Workflow

```
/deploy-meilisearch [environment]
    |
    v
PHASE 1: PREREQUISITES
    - Verify Docker availability
    - Check port availability
    - Generate/validate master key
    |
    v
PHASE 2: DEPLOYMENT
    - Pull Meilisearch image
    - Configure environment
    - Start container/service
    |
    v
PHASE 3: CONFIGURATION
    - Set up indexes
    - Configure search settings
    - Apply filterables/sortables
    |
    v
PHASE 4: VALIDATION
    - Health check
    - Test search functionality
    - Verify connectivity
    |
    v
PHASE 5: INTEGRATION
    - Update runtime config
    - Register with platform
    - Test adapter connectivity
```

## Docker Command

```bash
docker run -d \
  --name meilisearch \
  -p 7700:7700 \
  -v $(pwd)/meili_data:/meili_data \
  -e MEILI_MASTER_KEY=$MEILI_MASTER_KEY \
  getmeili/meilisearch:latest
```

## Configuration

```elixir
# config/runtime.exs
config :prismatic_storage_meilisearch,
  url: System.get_env("MEILISEARCH_URL", "http://localhost:7700"),
  api_key: System.get_env("MEILISEARCH_API_KEY")
```

## Health Check

```bash
curl http://localhost:7700/health
# Expected: {"status":"available"}
```

---

**Migration Information**: - **Source**: .claude/commands/deploy-meilisearch.md - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
