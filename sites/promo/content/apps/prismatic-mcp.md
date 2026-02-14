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

Prismatic MCP implements the Model Context [Protocol](@/glossary/protocol.md), providing a standardized interface for AI models (Claude, GPT, etc.) to interact with the Prismatic Platform. It exposes 27 tools covering [OSINT](@/glossary/osint.md) queries, security operations, entity management, and platform administration through the MCP specification.

## Key Features

### Tool Categories
- **OSINT Tools** - Query OSINT sources, search entities, collect intelligence
- **Security Tools** - Run scans, check ratings, assess compliance
- **Storage Tools** - Read/write entities, query [knowledge graph](@/glossary/knowledge-graph.md)
- **Admin Tools** - Platform health, configuration, monitoring

### Protocol Compliance
- Full MCP specification compliance
- Streaming response support
- Tool parameter validation
- Error handling with structured messages

### Security
- Role-based tool access control
- Audit logging for all tool invocations
- [Rate limiting](@/glossary/rate-limiting.md) per client
- Input sanitization and validation

## Available Tools (27)

| Category | Tools | Examples |
|----------|-------|---------|
| OSINT | 8 | search_entity, query_source, collect_intelligence |
| Security | 6 | check_rating, scan_surface, assess_compliance |
| Storage | 5 | get_entity, store_entity, query_graph |
| Analysis | 4 | analyze_risk, correlate_signals, detect_anomaly |
| Admin | 4 | platform_health, get_config, list_agents |

## Usage

```bash
# Start MCP server
./scripts/start-mcp-server.sh

# Connect from Claude
claude --mcp-server prismatic-mcp
```

```elixir
# Programmatic tool invocation
{:ok, result} = PrismaticMcp.invoke("search_entity", %{
  query: "example.com",
  sources: ["shodan", "censys"]
})
```
