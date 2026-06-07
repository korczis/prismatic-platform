# Prismatic Platform MCP Documentation System

**Version**: 2.0.0 (Complete Tool Surface)  
**Last Updated**: 2026-05-23  
**Coverage**: Foundation 17 + Legacy Tools + Claude Infrastructure = 40+ tools  

---

## 🚀 Documentation Overview

This documentation system provides comprehensive coverage of the complete Prismatic Platform MCP tool surface, including:

- **Foundation 17 Tools** - Core platform integration for Claude Code
- **Legacy Gateway Tools** - Advanced coordination and infrastructure
- **Claude Infrastructure Tools** - Deep .claude ecosystem integration
- **Architecture & Security** - Implementation and deployment guides
- **Operational Guides** - Production deployment and monitoring

## 📚 Documentation Structure

```
docs/mcp/
├── README.md                           # This overview document
├── user/                              # User Documentation
│   ├── foundation-17-reference.md     # Complete Foundation tools reference
│   ├── legacy-tools-reference.md      # Gateway and infrastructure tools
│   ├── claude-infrastructure.md       # .claude ecosystem tools
│   ├── usage-patterns.md              # Common workflows and examples
│   ├── integration-guide.md           # Claude Code integration setup
│   └── troubleshooting.md             # Common issues and solutions
├── developer/                         # Developer Documentation
│   ├── architecture-overview.md       # Complete system architecture
│   ├── tool-implementation-guide.md   # Creating custom tools
│   ├── security-model.md              # Authentication and authorization
│   ├── testing-framework.md           # Testing and validation
│   └── extension-patterns.md          # Extending the tool surface
└── operations/                        # Operational Documentation
    ├── deployment-guide.md            # Production deployment
    ├── monitoring-setup.md            # Observability and metrics
    ├── performance-tuning.md          # Optimization guidelines
    └── security-configuration.md      # Production security setup
```

## 🎯 Quick Navigation

### For Users
- **Getting Started**: [Integration Guide](user/integration-guide.md)
- **Foundation Tools**: [Foundation 17 Reference](user/foundation-17-reference.md)
- **Legacy Tools**: [Legacy Tools Reference](user/legacy-tools-reference.md)
- **Common Workflows**: [Usage Patterns](user/usage-patterns.md)

### For Developers
- **Understanding the System**: [Architecture Overview](developer/architecture-overview.md)
- **Building Tools**: [Tool Implementation Guide](developer/tool-implementation-guide.md)
- **Security Model**: [Security Model](developer/security-model.md)
- **Testing**: [Testing Framework](../nabla-infinity/implementation/testing-framework.md)

### For Operations
- **Production Deployment**: [Deployment Guide](operations/deployment-guide.md)
- **Monitoring**: [Monitoring Setup](../operations/monitoring-setup.md)
- **Performance**: [Performance Tuning](operations/performance-tuning.md)
- **Security**: [Security Configuration](operations/security-configuration.md)

## 🏗️ System Overview

The Prismatic Platform MCP system provides a comprehensive Model Context Protocol implementation that exposes platform capabilities through three primary tool categories:

### 1. Foundation 17 Tools (Core Integration)

Essential platform integration tools designed specifically for Claude Code:

| Category | Tools | Purpose |
|----------|-------|---------|
| **Platform** | platform.describe | Platform identity and capabilities |
| **Runtime** | runtime.health | System health and metrics |
| **Development** | app.list, dependency.trace, compile.check, credo.check, test.run | Development workflow tools |
| **Session** | session_context.get, blackboard.read, blackboard.write | State management |
| **Agent** | agent.discover, agent.route | 552+ agent coordination |
| **File** | file.read, file.write, file.edit | File operations with safety |
| **Search** | search.glob, search.grep | Discovery and text search |

### 2. Legacy Gateway Tools (Advanced Coordination)

Sophisticated multi-instance coordination and infrastructure tools:

| Category | Examples | Purpose |
|----------|----------|---------|
| **Blackboard** | blackboard_put, blackboard_query, blackboard_frame_stats | Shared memory coordination |
| **Epistemic** | epistemic_assert, epistemic_query, epistemic_reason | Knowledge graph operations |
| **SEADF** | seadf_status, seadf_evolve, seadf_heal | Self-evolving framework |
| **Reload** | reload_agents, reload_commands, reload_all | Hot reloading capabilities |

### 3. Claude Infrastructure Tools (.claude Ecosystem)

Deep integration with the .claude knowledge infrastructure:

| Tool | Purpose |
|------|---------|
| claude.commands.list | Access to 47+ slash commands |
| claude.commands.get | Detailed command specifications |
| claude.agents.list | Browse 552+ specialized agents |
| claude.agents.get | Agent details and capabilities |
| claude.agents.discover | AI-powered agent matching |

## 🔧 Architecture Highlights

### Multi-Transport Support
- **HTTP** - RESTful API for web integration
- **stdio** - Direct process communication for Claude Code
- **WebSocket** - Real-time bidirectional communication
- **JSON-RPC 2.0** - Standard protocol compliance

### Performance & Reliability
- **Connection Pooling** - Managed worker pools with overflow
- **Circuit Breakers** - Fault tolerance with fast failure
- **Intelligent Caching** - TTL-based response caching
- **Health Monitoring** - Continuous health checks and degradation detection

### Security Model
- **Authentication** - Token-based instance authentication
- **Authorization** - Role-based access control
- **Audit Logging** - Comprehensive tool execution tracking
- **Rate Limiting** - Per-tool and per-instance limits

## 📊 Tool Categories & Taxonomy

The complete tool surface is organized using a three-dimensional taxonomy:

### Primary Categories
1. **Platform** - Core platform introspection
2. **Runtime** - System health and performance
3. **Development** - Development workflow tools
4. **Session** - State and context management
5. **Agent** - Agent discovery and coordination
6. **File** - File system operations
7. **Search** - Discovery and text search
8. **Coordination** - Multi-instance coordination
9. **Infrastructure** - System infrastructure tools

### Tool Types (by Operation)
- **observe** - Read-only information retrieval
- **mutate** - State-changing operations
- **coordinate** - Multi-instance coordination
- **discover** - Dynamic discovery operations

### Security Classifications
- **read_only** - No side effects
- **file_write** - File system modifications
- **state_mutating** - Platform state changes
- **coordination** - Cross-instance operations

## 🎯 Use Cases

### Development Workflow
```bash
# 1. Check platform health
mcp call runtime.health '{"verbose": true}'

# 2. List relevant apps
mcp call app.list '{"filter": "web"}'

# 3. Run quality checks
mcp call compile.check '{"warnings_as_errors": true}'
mcp call credo.check '{"strict": true}'

# 4. Execute tests
mcp call test.run '{"path": "test/integration/"}'
```

### Multi-Instance Coordination
```bash
# 1. Create shared session
mcp call blackboard.write '{"frame": "session", "key": "objective", "value": "parallel_development"}'

# 2. Discover available agents
mcp call agent.discover '{"domain": "development", "limit": 5}'

# 3. Route tasks to agents
mcp call agent.route '{"task": "Implement authentication system", "domain": "security"}'
```

### Knowledge Discovery
```bash
# 1. Find relevant commands
mcp call claude.commands.list '{"category": "intelligence", "limit": 10}'

# 2. Discover specialized agents
mcp call claude.agents.discover '{"task_description": "Czech business intelligence", "max_agents": 5}'

# 3. Search codebase
mcp call search.grep '{"pattern": "def authenticate", "paths": ["lib/"]}'
```

## 📈 Performance Characteristics

### Throughput Targets
- **Foundation Tools**: >500 req/s per instance
- **Gateway Tools**: >100 req/s per instance
- **Claude Tools**: >200 req/s per instance

### Latency Targets
- **Local Tools**: <10ms (95th percentile)
- **Platform Introspection**: <50ms (95th percentile)
- **Agent Discovery**: <100ms (95th percentile)
- **File Operations**: <200ms (95th percentile)

### Cache Performance
- **Hit Ratio**: 80-90% for repeated operations
- **TTL Strategy**: 5min (metadata), 1min (health), 15min (discovery)
- **Memory Footprint**: <10MB per instance

## 🔍 Monitoring & Observability

### Telemetry Events
```elixir
# Tool execution tracking
[:mcp, :tool, :execute, :start | :stop | :exception]
[:mcp, :tool, :cache, :hit | :miss]
[:mcp, :coordination, :session, :created | :completed]

# Performance metrics
[:mcp, :gateway, :connection_pool, :checkout | :checkin]
[:mcp, :circuit_breaker, :open | :closed | :half_open]
```

### Health Endpoints
- `/api/mcp/health` - Overall system health
- `/api/mcp/metrics` - Performance metrics
- `/api/mcp/tools` - Tool availability status

## 🚀 Getting Started

### Quick Setup (30 seconds)
```bash
# 1. Start MCP server
cd apps/prismatic_mcp && mix run --no-halt

# 2. Verify health
curl http://localhost:3333/mcp/describe

# 3. Test a tool
curl -X POST http://localhost:3333/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "platform.describe", "arguments": {}}'
```

### Claude Code Integration
```bash
# Add to Claude Code configuration
claude config mcp add prismatic-platform \
  --transport stdio \
  --command "cd /path/to/prismatic-platform/apps/prismatic_mcp && mix run --no-halt"
```

### Production Deployment
```bash
# Full platform deployment
mix phx.server

# MCP available at: http://localhost:4000/api/mcp
```

## 📚 Related Documentation

### Platform Documentation
- **[Main Platform CLAUDE.md](../../CLAUDE.md)** - Platform overview and navigation
- **[Agent Hub](../../AGENTS.md)** - Complete agent ecosystem
- **[prismatic_mcp CLAUDE.md](../../apps/prismatic_mcp/CLAUDE.md)** - App-specific documentation

### MCP Specifications
- **[MCP Protocol](https://modelcontextprotocol.io/)** - Official protocol specification
- **[Claude Code MCP Guide](https://docs.anthropic.com/claude-code/mcp)** - Claude Code integration

### Implementation Details
- **[Foundation Implementation](../../apps/prismatic_mcp/lib/prismatic/mcp/foundation.ex)** - Foundation 17 tools source
- **[Tool Registry](../../apps/prismatic_mcp/lib/prismatic/mcp/tool_registry.ex)** - Tool registration system

---

## 📞 Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](../../LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Contact](mailto:korczis@gmail.com)

---

*Complete documentation system for the Prismatic Platform MCP tool surface.*
*Version 2.0.0 | 40+ tools | Production-grade implementation | Claude Code optimized*