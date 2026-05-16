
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

**MANDATORY FIRST ACTION** (binding for `/prismatic-api`):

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


# Prismatic API Command - Auto-Introspecting REST API Operations

## Command Specification

```yaml
command-spec:
  id: "prismatic-api"
  name: "prismatic-api"
  version: "1.0.0"
  category: "api-infrastructure"
  authority: "tactical"
  classification: "AIAD_ENHANCED"

  description: "Auto-introspecting OpenAPI REST API gateway management and operations"

  agent_id: "prismatic-api-introspector"

  parameters:
    - name: "action"
      type: "string"
      required: true
      enum: ["status", "endpoints", "rescan", "spec", "test"]
      description: "API operation to perform"

    - name: "format"
      type: "string"
      required: false
      enum: ["json", "yaml", "table"]
      default: "table"
      description: "Output format for results"

    - name: "module"
      type: "string"
      required: false
      description: "Filter to specific module (e.g. PrismaticLabs)"

    - name: "verbose"
      type: "boolean"
      required: false
      default: false
      description: "Include extended details in output"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Purpose

Provides complete management and monitoring of the `prismatic_api` auto-introspecting REST API gateway. This command interacts with the `PrismaticApi` facade module to query the endpoint registry, trigger rescans, generate OpenAPI specifications, and perform health checks across all auto-discovered Prismatic* facade modules.

## Core Operations

### 1. Status - Registry Statistics

```bash
# Show registry overview with module and endpoint counts
/prismatic-api status

# Detailed status with per-module breakdown
/prismatic-api status --verbose

# JSON output for automation
/prismatic-api status --format=json
```

**Output**:
```
PRISMATIC API REGISTRY STATUS
------------------------------
Port:              4004
Modules Scanned:   23
Endpoints Active:  127
Last Scan:         2026-01-31T14:22:00Z
Scan Duration:     1.2s
OpenAPI Spec:      Valid (3.0.0)
Health:            OK

Module Breakdown:
  PrismaticLabs         - 12 endpoints
  Prismatic             - 18 endpoints
  PrismaticPerimeter    -  9 endpoints
  PrismaticAuth         -  6 endpoints
  ...
```

### 2. Endpoints - List All Discovered Endpoints

```bash
# List all auto-discovered endpoints
/prismatic-api endpoints

# Filter to specific module
/prismatic-api endpoints --module=PrismaticLabs

# JSON output with full metadata (typespecs, docs)
/prismatic-api endpoints --format=json --verbose
```

**Output**:
```
DISCOVERED API ENDPOINTS (127 total)
--------------------------------------
METHOD  PATH                                         MODULE              FUNCTION
POST    /api/v1/prismatic_labs/create_session         PrismaticLabs       create_session/1
GET     /api/v1/prismatic_labs/get_session            PrismaticLabs       get_session/1
GET     /api/v1/prismatic_labs/list_active_sessions   PrismaticLabs       list_active_sessions/0
DELETE  /api/v1/prismatic_labs/terminate_session      PrismaticLabs       terminate_session/2
POST    /api/v1/prismatic_labs/execute_in_session     PrismaticLabs       execute_in_session/2
GET     /api/v1/prismatic/health_check               Prismatic           health_check/0
...
```

### 3. Rescan - Force Re-Discovery

```bash
# Force full module re-scan
/prismatic-api rescan

# Rescan specific module only
/prismatic-api rescan --module=PrismaticLabs

# Rescan with verbose diff output
/prismatic-api rescan --verbose
```

**Output**:
```
REGISTRY RESCAN COMPLETE
-------------------------
Duration:       1.4s
Modules Found:  24 (+1 new)
Endpoints:      131 (+4 new)
Removed:        0

Changes:
  + PrismaticApi.Registry: 4 new endpoints (new module)
  ~ PrismaticLabs: 0 changes
  ~ Prismatic: 0 changes
```

### 4. Spec - Generate OpenAPI Specification

```bash
# Output OpenAPI spec as JSON
/prismatic-api spec --format=json

# Output OpenAPI spec as YAML
/prismatic-api spec --format=yaml

# Validate spec without outputting
/prismatic-api spec --validate-only
```

**Output (JSON)**:
```json
{
  "openapi": "3.0.0",
  "info": {
    "title": "Prismatic Platform API",
    "version": "1.0.0",
    "description": "Auto-generated API from Prismatic* facade modules"
  },
  "servers": [
    { "url": "http://localhost:4004", "description": "Development" }
  ],
  "paths": {
    "/api/v1/prismatic_labs/create_session": {
      "post": {
        "tags": ["PrismaticLabs"],
        "summary": "Create a new lab session",
        "operationId": "prismatic_labs_create_session",
        "requestBody": { "..." : "..." },
        "responses": { "..." : "..." }
      }
    }
  }
}
```

### 5. Test - Health Check and Connectivity

```bash
# Run health check against all endpoints
/prismatic-api test

# Test specific module endpoints
/prismatic-api test --module=PrismaticLabs

# Verbose test with response times
/prismatic-api test --verbose
```

**Output**:
```
API HEALTH CHECK
-----------------
Server:     http://localhost:4004
Status:     HEALTHY
Response:   12ms

Endpoint Reachability:
  /api/v1/health            OK   (8ms)
  /api/v1/openapi.json      OK   (45ms)
  /api/v1/endpoints         OK   (12ms)

Registry Health:
  Modules Loaded:    23/23  (100%)
  Specs Valid:       127/127 (100%)
  Type Maps Clean:   127/127 (100%)
```

## Implementation Mapping

### Mix Tasks Integration

```elixir
# Command maps to PrismaticApi facade functions
%{
  "status"    => "PrismaticApi.status/0",
  "endpoints" => "PrismaticApi.list_endpoints/0",
  "rescan"    => "PrismaticApi.Registry.rescan/0",
  "spec"      => "PrismaticApi.Spec.generate/1",
  "test"      => "PrismaticApi.health_check/0"
}
```

### HTTP Equivalents

Each command action has a corresponding HTTP endpoint on port 4004:

| Command | HTTP Equivalent |
|---------|----------------|
| `/prismatic-api status` | `GET http://localhost:4004/api/v1/health` |
| `/prismatic-api endpoints` | `GET http://localhost:4004/api/v1/endpoints` |
| `/prismatic-api rescan` | `POST http://localhost:4004/api/v1/admin/rescan` |
| `/prismatic-api spec` | `GET http://localhost:4004/api/v1/openapi.json` |
| `/prismatic-api test` | `GET http://localhost:4004/api/v1/health?deep=true` |

## Quality Assurance

### Test Coverage Requirements (100%)

- Unit tests for all command actions
- Integration tests for registry operations
- Property tests for type mapping accuracy
- Performance tests for scan and dispatch latency
- Contract tests for OpenAPI spec conformance

### Performance Targets

- **Scan Time**: <2 seconds for full module discovery
- **Dispatch Latency**: <5ms overhead per request
- **Registry Lookup**: <1ms per endpoint resolution
- **Spec Generation**: <500ms for complete OpenAPI JSON
- **Health Check**: <100ms for full connectivity test

## Agent Integration

The `/prismatic-api` command works with the `prismatic-api-introspector` agent to provide:

- **Module Discovery**: Runtime introspection of all Prismatic* facade modules
- **Type Mapping**: Automatic Elixir @spec to OpenAPI schema conversion
- **Generic Dispatch**: Single controller routing to any discovered function
- **Spec Generation**: Complete OpenAPI 3.0 specification from code
- **Health Monitoring**: Endpoint reachability and registry integrity checks

## Usage Examples

### Development Workflow

```bash
# Check API status after starting the server
/prismatic-api status

# After adding new facade functions, rescan
/prismatic-api rescan

# Verify new endpoints appeared
/prismatic-api endpoints --module=PrismaticNewModule

# Generate updated spec for frontend team
/prismatic-api spec --format=json > openapi.json

# Verify everything is healthy
/prismatic-api test --verbose
```

### CI/CD Integration

```bash
# Validate API spec in CI pipeline
/prismatic-api spec --validate-only

# Ensure all endpoints respond
/prismatic-api test

# Check for endpoint regressions
/prismatic-api endpoints --format=json | diff - expected-endpoints.json
```

## Success Metrics

- **Zero Manual Config**: All endpoints auto-discovered from code
- **Complete Coverage**: Every Prismatic* facade function accessible via REST
- **Spec Validity**: OpenAPI 3.0 spec passes all validation rules
- **Sub-5ms Overhead**: Dispatch adds minimal latency
- **100% Test Coverage**: All command actions thoroughly tested

## Evolution Notes

**Classification**: AIAD_ENHANCED - Critical API infrastructure component
**Agent**: prismatic-api-introspector (P0)
**Authority**: Tactical - API gateway operations
**Coverage**: 100% test coverage required (critical component)

---

*Complete auto-introspecting REST API gateway command for zero-configuration endpoint discovery, OpenAPI spec generation, and health monitoring across the Prismatic platform.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
