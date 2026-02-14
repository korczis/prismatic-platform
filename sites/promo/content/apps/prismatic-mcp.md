+++
title = "Prismatic MCP"
weight = 45
[extra]
icon = "puzzle-piece"
color = "violet"
description = "Model Context Protocol server providing 27 tools for AI-platform integration"
category = "AI"
files = "160"
status = "Production"
+++

## Overview

Prismatic MCP implements the Model Context [Protocol](@/glossary/protocol.md), providing a standardized interface for AI models (Claude, GPT, local [Ollama](@/glossary/ollama.md) models) to interact with the Prismatic Platform. It exposes 27 tools covering [OSINT](@/glossary/osint.md) queries, security operations, entity management, and platform administration through the MCP specification.

The Model Context Protocol is an open standard that enables AI assistants to interact with external tools and data sources in a structured, validated, and auditable manner. Prismatic MCP transforms the platform's capabilities into MCP-compliant tool definitions, allowing any MCP-capable AI client to query OSINT sources, run security scans, manage entities, and monitor platform health through a single standardized interface.

## MCP Server Architecture

### Server Components

```
MCP Client (Claude/GPT) --> Transport Layer --> Router --> Tool Handler --> Platform API --> Result
         |                       |                |            |                |             |
    JSON-RPC 2.0            stdio/SSE       Tool lookup    Validation    Prismatic.*     Formatted
    Messages               transport         + dispatch    + auth       facade call      response
```

| Component | Implementation | Purpose |
|-----------|---------------|---------|
| **Transport** | stdio (local), SSE (remote) | Client-server communication |
| **Router** | Pattern-matched tool dispatch | Route requests to correct handler |
| **Validator** | JSON Schema parameter validation | Input sanitization and type checking |
| **Auth Layer** | [RBAC](@/glossary/rbac.md)-based tool access | Role-based tool authorization |
| **Handlers** | Per-tool implementation modules | Tool logic and platform API calls |
| **Serializer** | Structured result formatting | Convert Elixir results to MCP format |

### Tool Discovery

MCP clients discover available tools through the `tools/list` endpoint. Prismatic MCP generates tool definitions from platform module introspection:

```elixir
# Auto-generated tool definition from Prismatic facade
%{
  name: "search_entity",
  description: "Search for entities across OSINT sources",
  inputSchema: %{
    type: "object",
    properties: %{
      query: %{type: "string", description: "Entity name, domain, or identifier"},
      sources: %{type: "array", items: %{type: "string"}, description: "OSINT sources to query"},
      max_results: %{type: "integer", default: 10, description: "Maximum results to return"}
    },
    required: ["query"]
  }
}
```

## Available Tools (27)

### OSINT Tools (8)

| Tool | Parameters | Returns | Platform API |
|------|-----------|---------|-------------|
| **`search_entity`** | query, sources, max_results | Entity matches with [confidence scores](@/glossary/confidence-scoring.md) | `Prismatic.OSINT.search/2` |
| **`query_source`** | source, query, params | Raw source results | `Prismatic.OSINT.query_source/3` |
| **`collect_intelligence`** | target, domains, depth | Multi-domain intelligence report | `Prismatic.OSINT.collect/2` |
| **`entity_profile`** | identifier, type | Comprehensive entity profile | `Prismatic.OSINT.profile/2` |
| **`domain_recon`** | domain, scan_types | Domain reconnaissance results | `Prismatic.OSINT.domain_recon/2` |
| **`certificate_search`** | domain, include_expired | [Certificate transparency](@/glossary/certificate-transparency.md) results | `Prismatic.OSINT.cert_search/2` |
| **`dns_enumeration`** | domain, record_types | [DNS](@/glossary/dns-enumeration.md) enumeration results | `Prismatic.OSINT.dns_enum/2` |
| **`whois_lookup`** | domain | [WHOIS](@/glossary/whois.md) registration data | `Prismatic.OSINT.whois/1` |

### Security Tools (6)

| Tool | Parameters | Returns | Platform API |
|------|-----------|---------|-------------|
| **`check_rating`** | target, framework | [Security rating](@/glossary/security-rating.md) (A-F, 300-900) | `PrismaticPerimeter.rating/2` |
| **`scan_surface`** | target, scan_types | Attack surface discovery results | `PrismaticPerimeter.scan/2` |
| **`assess_compliance`** | target, frameworks | Compliance assessment ([NIS2](@/glossary/compliance-framework.md), [ZKB](@/glossary/zkb.md)) | `PrismaticPerimeter.compliance/2` |
| **`vulnerability_check`** | target, severity | [Vulnerability](@/glossary/vulnerability-assessment.md) findings | `PrismaticPerimeter.vulns/2` |
| **`exposure_check`** | target | Exposed services and data leaks | `PrismaticPerimeter.exposure/1` |
| **`threat_intel`** | indicator, type | [Threat intelligence](@/glossary/threat-intelligence.md) report | `PrismaticPerimeter.threat/2` |

### Storage Tools (5)

| Tool | Parameters | Returns | Platform API |
|------|-----------|---------|-------------|
| **`get_entity`** | id, type | Entity record | `PrismaticStorage.get/2` |
| **`store_entity`** | entity, type | Storage confirmation | `PrismaticStorage.put/2` |
| **`query_graph`** | query, depth, filters | [Knowledge graph](@/glossary/knowledge-graph.md) traversal results | `PrismaticStorage.graph_query/2` |
| **`search_entities`** | query, filters, limit | Full-text search results | `PrismaticStorage.search/2` |
| **`entity_relationships`** | id, depth, types | Relationship graph | `PrismaticStorage.relationships/3` |

### Analysis Tools (4)

| Tool | Parameters | Returns | Platform API |
|------|-----------|---------|-------------|
| **`analyze_risk`** | target, domains | [Risk score](@/glossary/risk-score.md) with evidence | `Prismatic.Analysis.risk/2` |
| **`correlate_signals`** | signals, method | Correlated findings | `Prismatic.Analysis.correlate/2` |
| **`detect_anomaly`** | entity, baseline | Anomaly report | `Prismatic.Analysis.anomaly/2` |
| **`confidence_assess`** | claim, evidence | [NABLA](@/glossary/nabla-infinity.md)-compliant confidence score | `PrismaticNabla.assess/2` |

### Admin Tools (4)

| Tool | Parameters | Returns | Platform API |
|------|-----------|---------|-------------|
| **`platform_health`** | -- | Health status across all subsystems | `Prismatic.Health.check/0` |
| **`get_config`** | key, domain | Configuration value | `Prismatic.Config.get/2` |
| **`list_agents`** | domain, tier, status | [Agent registry](@/glossary/agent-registry.md) query results | `Prismatic.Agents.list/1` |
| **`quality_status`** | -- | Quality score, [QDP](@/glossary/quality-debt.md), domain breakdown | `Prismatic.Quality.status/0` |

## Security

### Role-Based Access Control

Tool access is governed by [RBAC](@/glossary/rbac.md) with per-tool permissions:

| Role | OSINT Tools | Security Tools | Storage Tools | Analysis Tools | Admin Tools |
|------|-------------|----------------|---------------|----------------|-------------|
| **Reader** | search, profile | check_rating | get_entity, search | -- | health, quality |
| **Analyst** | All 8 | All 6 | get, search, graph | All 4 | health, quality |
| **Admin** | All 8 | All 6 | All 5 | All 4 | All 4 |

### Audit Logging

Every tool invocation is logged with full context for compliance and forensics:

```elixir
# Audit log entry for every MCP tool call
%{
  timestamp: ~U[2026-02-14 10:23:45Z],
  tool: "search_entity",
  client_id: "claude-session-abc123",
  role: :analyst,
  parameters: %{query: "example.com", sources: ["shodan", "censys"]},
  result_status: :ok,
  duration_ms: 1234,
  result_count: 5,
  provenance: %{session: "...", request_id: "..."}
}
```

### Input Validation

| Validation | Description | Enforcement |
|-----------|-------------|-------------|
| **Schema Validation** | Parameters match JSON Schema definition | HARD -- reject malformed requests |
| **[Rate Limiting](@/glossary/rate-limiting.md)** | Per-client request throttling | Token bucket per client |
| **Input Sanitization** | SQL injection, path traversal prevention | All string inputs sanitized |
| **Size Limits** | Maximum parameter sizes enforced | Per-parameter configurable |
| **Type Coercion** | Safe type conversion for numeric/boolean inputs | Schema-guided coercion |

## Client Integration

### Claude Integration

```bash
# Start MCP server for Claude
./scripts/start-mcp-server.sh

# Connect from Claude CLI
claude --mcp-server prismatic-mcp

# Claude can now use all 27 tools:
# "Search for example.com across Shodan and Censys"
# --> Invokes search_entity tool automatically
```

### Programmatic Usage

```elixir
# Direct tool invocation from Elixir
{:ok, result} = PrismaticMcp.invoke("search_entity", %{
  query: "example.com",
  sources: ["shodan", "censys"],
  max_results: 20
})

# Batch tool invocation
{:ok, results} = PrismaticMcp.batch_invoke([
  {"search_entity", %{query: "example.com"}},
  {"check_rating", %{target: "example.com"}},
  {"dns_enumeration", %{domain: "example.com"}}
])
```

### MCP Server Configuration

```elixir
# MCP server configuration
config :prismatic_mcp, :server,
  transport: :stdio,           # or :sse for remote
  port: 3000,                  # SSE port (if applicable)
  tools_module: PrismaticMcp.Tools,
  auth_module: PrismaticMcp.Auth,
  rate_limit: %{
    requests_per_minute: 60,
    burst: 10
  },
  audit_log: true
```

## Performance

| Metric | Value | Notes |
|--------|-------|-------|
| **Tool Discovery** | < 10ms | Cached tool definitions |
| **Average Tool Latency** | 50-500ms | Depends on backend operation |
| **Concurrent Clients** | 50+ | [GenServer](@/glossary/behaviour.md) per client |
| **Throughput** | 100+ req/s | Per MCP server instance |
| **Audit Log Overhead** | < 1ms | Async ETS write |

## Architecture

| Component | Implementation |
|-----------|---------------|
| **MCP Server** | GenServer implementing MCP protocol |
| **Transport** | stdio (local) or SSE (remote) via Plug |
| **Tool Registry** | [ETS](@/glossary/ets.md)-cached tool definitions with hot reload |
| **Auth** | RBAC with [JWT](@/glossary/rbac.md) token validation |
| **[Telemetry](@/glossary/telemetry.md)** | Full event coverage for invocations, latency, errors |
| **[Audit Trail](@/glossary/audit-trail.md)** | Immutable audit log for all tool invocations |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **[Prismatic](@/apps/prismatic.md)** | Core platform API for OSINT and investigation tools |
| **[Prismatic Perimeter](@/apps/prismatic-perimeter.md)** | Security rating and [EASM](@/glossary/easm.md) tools |
| **[Prismatic Storage Core](@/apps/prismatic-storage-core.md)** | Entity storage and graph query tools |
| **[Prismatic Nabla](@/apps/prismatic-nabla.md)** | Confidence assessment and epistemic tools |
| **[Prismatic Ollama](@/apps/prismatic-ollama.md)** | Local AI inference for analysis tools |
| **[Prismatic Agents](@/apps/prismatic-agents.md)** | Agent listing and status tools |

## Related Components

- [Prismatic Ollama](@/apps/prismatic-ollama.md) - Local AI inference
- [Prismatic Claude](@/apps/prismatic-claude.md) - Claude AI integration
- [Prismatic API](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md)
- [Prismatic Web](@/apps/prismatic-web.md) - [LiveView](@/glossary/liveview.md) dashboards

## Related Agents

- [ChatGPT Analyze](@/agents/chatgpt-analyze.md) -- Provides AI model analysis capabilities that integrate with MCP tool definitions for cross-model intelligence
- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Designs the MCP tool adapter protocol ensuring consistent integration across heterogeneous AI clients
- [Cross-Pollination Specialist](@/agents/cross-pollination-specialist.md) -- Enables knowledge transfer between MCP-connected AI models and platform intelligence domains

## Related Capabilities

- [AIAD Standard](@/capabilities/aiad-standard.md) -- MCP tool definitions follow AIAD agent and command specifications for consistent platform integration
- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- 27 tools spanning OSINT, security, storage, analysis, and administration domains through a single protocol
- [Quality Gates](@/capabilities/quality-gates.md) -- Every MCP tool invocation passes through validation, rate limiting, and audit logging gates
