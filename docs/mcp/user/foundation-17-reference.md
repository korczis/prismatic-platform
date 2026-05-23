# Foundation 17 Tools - Complete Reference

**Version**: 2.0.0  
**Target**: Claude Code 1.4.1+  
**Status**: Production Ready ✅  
**Coverage**: All 17 Foundation tools with complete examples  

---

## Overview

The Foundation 17 tools provide essential platform integration for Claude Code, enabling direct access to Prismatic Platform capabilities through standardized MCP tools. These tools are always available, schema-validated, and optimized for AI consumption.

**Key Benefits**:
- 🏗️ **Platform Introspection** - Real-time system state and capabilities
- 🧪 **Development Integration** - Compile, test, and quality checks
- 📁 **Safe File Operations** - Read, write, edit with path validation
- 🔍 **Intelligent Search** - Glob patterns and regex search
- 🤖 **Agent Coordination** - Access to 552+ specialized agents
- 📊 **Session Management** - Persistent context and state sharing
- ⚡ **Zero Configuration** - Auto-discovery with intelligent fallbacks

---

## Tool Index

| # | Tool | Category | Type | Timeout | Description |
|---|------|----------|------|---------|-------------|
| 1 | [platform.describe](#1-platformdescribe) | platform | observe | 5s | Platform identity and capabilities |
| 2 | [runtime.health](#2-runtimehealth) | runtime | observe | 10s | System health and performance metrics |
| 3 | [app.list](#3-applist) | development | observe | 15s | List umbrella apps with metadata |
| 4 | [dependency.trace](#4-dependencytrace) | development | observe | 20s | Trace app/module dependencies |
| 5 | [compile.check](#5-compilecheck) | development | observe | 60s | Mix compile with structured output |
| 6 | [credo.check](#6-credocheck) | development | observe | 30s | Credo static analysis |
| 7 | [test.run](#7-testrun) | development | observe | 120s | Execute targeted tests |
| 8 | [session_context.get](#8-session_contextget) | session | observe | 5s | Current session context |
| 9 | [blackboard.read](#9-blackboardread) | session | observe | 5s | Read shared blackboard state |
| 10 | [blackboard.write](#10-blackboardwrite) | session | mutate | 5s | Write to blackboard with audit |
| 11 | [agent.discover](#11-agentdiscover) | agent | discover | 10s | Discover available agents |
| 12 | [agent.route](#12-agentroute) | agent | coordinate | 10s | Route tasks to best-matched agent |
| 13 | [file.read](#13-fileread) | file | observe | 15s | Read file content safely |
| 14 | [file.write](#14-filewrite) | file | mutate | 15s | Write content with backup |
| 15 | [file.edit](#15-fileedit) | file | mutate | 15s | Edit with string replacement |
| 16 | [search.glob](#16-searchglob) | search | discover | 10s | Find files using patterns |
| 17 | [search.grep](#17-searchgrep) | search | discover | 20s | Text search with regex |

---

## 1. platform.describe

**Return platform identity, version, transports, and capabilities summary**

### Parameters
None required.

### Schema
```json
{
  "type": "object",
  "properties": {}
}
```

### Usage
```bash
# Basic platform info
claude mcp call prismatic-platform platform.describe '{}'
```

### Response Example
```json
{
  "name": "Prismatic Platform",
  "version": "19.2.0",
  "environment": "dev",
  "elixir_version": "1.16.3",
  "otp_release": "26",
  "node": "nonode@nohost",
  "umbrella_apps": 92,
  "transports": ["stdio", "http"],
  "foundation_tools": 17,
  "uptime_seconds": 3661,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Use Cases
- Verify platform connectivity and version
- Check available transports before advanced operations
- Monitor platform uptime and health
- Validate environment configuration

---

## 2. runtime.health

**Return runtime health summary: services status, memory, schedulers, uptime**

### Parameters
- `verbose` (boolean, optional) - Include detailed memory and scheduler info (default: false)

### Schema
```json
{
  "type": "object",
  "properties": {
    "verbose": {
      "type": "boolean",
      "description": "Include detailed memory and scheduler info",
      "default": false
    }
  }
}
```

### Usage
```bash
# Basic health check
claude mcp call prismatic-platform runtime.health '{}'

# Detailed health information
claude mcp call prismatic-platform runtime.health '{"verbose": true}'
```

### Response Example (Basic)
```json
{
  "status": "healthy",
  "node": "nonode@nohost",
  "uptime_seconds": 3661,
  "schedulers": 8,
  "process_count": 1247,
  "memory_mb": {
    "total": 156,
    "processes": 89,
    "ets": 12,
    "atom": 2
  },
  "applications_running": 42,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Response Example (Verbose)
```json
{
  "status": "healthy",
  "node": "nonode@nohost",
  "uptime_seconds": 3661,
  "schedulers": 8,
  "process_count": 1247,
  "memory_mb": {
    "total": 156,
    "processes": 89,
    "ets": 12,
    "atom": 2
  },
  "applications_running": 42,
  "scheduler_utilization": {
    "average": 15.2,
    "max": 45.7,
    "min": 2.1
  },
  "ets_table_count": 84,
  "port_count": 15,
  "atom_count": 1_048_576,
  "gc_runs": 12847,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Use Cases
- Monitor system health before intensive operations
- Debug performance issues
- Capacity planning and resource monitoring
- Pre-flight checks for deployment

---

## 3. app.list

**List umbrella apps with status, module count, and dependency info**

### Parameters
- `filter` (string, optional) - Filter by app name substring
- `include_metadata` (boolean, optional) - Include detailed metadata (default: false)

### Schema
```json
{
  "type": "object",
  "properties": {
    "filter": {
      "type": "string",
      "description": "Filter apps by name substring"
    },
    "include_metadata": {
      "type": "boolean",
      "description": "Include detailed app metadata",
      "default": false
    }
  }
}
```

### Usage
```bash
# List all apps
claude mcp call prismatic-platform app.list '{}'

# Filter by name
claude mcp call prismatic-platform app.list '{"filter": "web"}'

# Include detailed metadata
claude mcp call prismatic-platform app.list '{"include_metadata": true}'
```

### Response Example
```json
{
  "apps": [
    {
      "name": "prismatic_web",
      "path": "apps/prismatic_web",
      "has_lib": true,
      "has_test": true,
      "has_readme": true,
      "status": "loaded",
      "module_count": 47
    },
    {
      "name": "prismatic_core",
      "path": "apps/prismatic_core",
      "has_lib": true,
      "has_test": true,
      "has_readme": true,
      "status": "loaded",
      "module_count": 23
    }
  ],
  "total": 2,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Use Cases
- Discover relevant apps for development tasks
- Validate app structure and status
- Navigate large umbrella projects
- Planning development scope and dependencies

---

## 4. dependency.trace

**Trace app or module dependencies**

### Parameters
- `app` (string, optional) - Umbrella app name to trace
- `module` (string, optional) - Module name to trace
- `depth` (integer, optional) - Maximum dependency depth (default: 3)

**Note**: Must provide either `app` or `module`, not both.

### Schema
```json
{
  "type": "object",
  "properties": {
    "app": {
      "type": "string",
      "description": "Umbrella app name to trace"
    },
    "module": {
      "type": "string",
      "description": "Module name to trace"
    },
    "depth": {
      "type": "integer",
      "description": "Maximum dependency depth",
      "default": 3,
      "minimum": 1,
      "maximum": 10
    }
  },
  "oneOf": [
    {"required": ["app"]},
    {"required": ["module"]}
  ]
}
```

### Usage
```bash
# Trace app dependencies
claude mcp call prismatic-platform dependency.trace '{"app": "prismatic_web"}'

# Trace module dependencies
claude mcp call prismatic-platform dependency.trace '{"module": "PrismaticWeb.Router"}'

# Deep dependency trace
claude mcp call prismatic-platform dependency.trace '{"app": "prismatic_web", "depth": 5}'
```

### Response Example
```json
{
  "subject": "prismatic_web",
  "type": "app",
  "dependencies": [
    {
      "name": "prismatic_core",
      "type": "umbrella_app",
      "path": "apps/prismatic_core"
    },
    {
      "name": "phoenix",
      "type": "external_dep",
      "version": "~> 1.7"
    },
    {
      "name": "phoenix_live_view",
      "type": "external_dep", 
      "version": "~> 0.20"
    }
  ],
  "dependents": [
    {
      "name": "prismatic_api",
      "type": "umbrella_app",
      "path": "apps/prismatic_api"
    }
  ],
  "depth": 3,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Use Cases
- Understand app/module relationships
- Impact analysis before changes
- Circular dependency detection
- Architecture documentation

---

## 5. compile.check

**Run mix compile with structured output**

### Parameters
- `app` (string, optional) - Specific app to compile
- `warnings_as_errors` (boolean, optional) - Treat warnings as errors (default: false)
- `force` (boolean, optional) - Force recompilation (default: false)

### Schema
```json
{
  "type": "object",
  "properties": {
    "app": {
      "type": "string",
      "description": "Specific app to compile"
    },
    "warnings_as_errors": {
      "type": "boolean",
      "description": "Treat warnings as errors",
      "default": false
    },
    "force": {
      "type": "boolean",
      "description": "Force recompilation",
      "default": false
    }
  }
}
```

### Usage
```bash
# Compile all apps
claude mcp call prismatic-platform compile.check '{}'

# Compile specific app
claude mcp call prismatic-platform compile.check '{"app": "prismatic_web"}'

# Strict compilation (warnings as errors)
claude mcp call prismatic-platform compile.check '{"warnings_as_errors": true}'

# Force recompilation
claude mcp call prismatic-platform compile.check '{"force": true}'
```

### Response Example (Success)
```json
{
  "status": "success",
  "compiled_files": [
    "lib/prismatic_web/router.ex",
    "lib/prismatic_web/endpoint.ex"
  ],
  "warnings": [],
  "compilation_time_ms": 2847,
  "apps_compiled": ["prismatic_web", "prismatic_core"],
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Response Example (With Warnings)
```json
{
  "status": "success_with_warnings",
  "compiled_files": ["lib/my_module.ex"],
  "warnings": [
    {
      "file": "lib/my_module.ex",
      "line": 15,
      "column": 8,
      "message": "variable \"unused_var\" is unused",
      "severity": "warning"
    }
  ],
  "compilation_time_ms": 1254,
  "apps_compiled": ["prismatic_web"],
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Response Example (Error)
```json
{
  "status": "error",
  "errors": [
    {
      "file": "lib/broken_module.ex",
      "line": 10,
      "column": 15,
      "message": "undefined function nonexistent_function/1",
      "severity": "error"
    }
  ],
  "compilation_time_ms": 856,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Use Cases
- Pre-commit quality checks
- Continuous integration validation
- Development workflow automation
- Code quality enforcement

---

## 6. credo.check

**Run Credo static analysis**

### Parameters
- `app` (string, optional) - Specific app to analyze
- `strict` (boolean, optional) - Use strict mode (default: false)
- `format` (string, optional) - Output format: "json" | "short" (default: "json")

### Schema
```json
{
  "type": "object",
  "properties": {
    "app": {
      "type": "string",
      "description": "Specific app to analyze"
    },
    "strict": {
      "type": "boolean",
      "description": "Use strict mode",
      "default": false
    },
    "format": {
      "type": "string",
      "enum": ["json", "short"],
      "description": "Output format",
      "default": "json"
    }
  }
}
```

### Usage
```bash
# Run Credo on all apps
claude mcp call prismatic-platform credo.check '{}'

# Strict mode for specific app
claude mcp call prismatic-platform credo.check '{"app": "prismatic_core", "strict": true}'

# Short format output
claude mcp call prismatic-platform credo.check '{"format": "short"}'
```

### Response Example (Success)
```json
{
  "status": "success",
  "issues": [],
  "summary": {
    "total_files": 47,
    "files_with_issues": 0,
    "total_issues": 0
  },
  "execution_time_ms": 3421,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Response Example (With Issues)
```json
{
  "status": "issues_found",
  "issues": [
    {
      "category": "warning",
      "check": "Credo.Check.Warning.UnusedEnumOperation",
      "filename": "lib/my_module.ex",
      "line_no": 25,
      "column": 5,
      "message": "Only use `Enum.map/2` for side effects. Use `Enum.each/2` instead.",
      "severity": "normal",
      "priority": "normal"
    }
  ],
  "summary": {
    "total_files": 47,
    "files_with_issues": 1,
    "total_issues": 1
  },
  "execution_time_ms": 3891,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Use Cases
- Code quality analysis
- Style consistency enforcement
- Pre-commit validation
- Technical debt identification

---

## 7. test.run

**Execute targeted tests with scoping**

### Parameters
- `path` (string, required) - Test file or directory path
- `name` (string, optional) - Test name pattern to match
- `seed` (integer, optional) - Random seed for test order
- `max_failures` (integer, optional) - Stop after N failures

### Schema
```json
{
  "type": "object",
  "properties": {
    "path": {
      "type": "string",
      "description": "Test file or directory path",
      "pattern": "^.*_test\\.exs$|^test/.*$"
    },
    "name": {
      "type": "string",
      "description": "Test name pattern to match"
    },
    "seed": {
      "type": "integer",
      "description": "Random seed for test order",
      "minimum": 0
    },
    "max_failures": {
      "type": "integer", 
      "description": "Stop after N failures",
      "minimum": 1,
      "default": 10
    }
  },
  "required": ["path"]
}
```

### Usage
```bash
# Run specific test file
claude mcp call prismatic-platform test.run '{"path": "test/prismatic_web/router_test.exs"}'

# Run tests in directory
claude mcp call prismatic-platform test.run '{"path": "test/prismatic_web/"}'

# Run with name filter
claude mcp call prismatic-platform test.run '{"path": "test/", "name": "authentication"}'

# Run with specific seed
claude mcp call prismatic-platform test.run '{"path": "test/unit/", "seed": 42}'
```

### Response Example (Success)
```json
{
  "status": "passed",
  "summary": {
    "total": 15,
    "passed": 15,
    "failed": 0,
    "skipped": 0
  },
  "execution_time_ms": 2847,
  "seed": 123456,
  "test_files": [
    "test/prismatic_web/router_test.exs",
    "test/prismatic_web/endpoint_test.exs"
  ],
  "coverage": {
    "percentage": 87.5,
    "lines_covered": 245,
    "lines_total": 280
  },
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Response Example (With Failures)
```json
{
  "status": "failed",
  "summary": {
    "total": 15,
    "passed": 13,
    "failed": 2,
    "skipped": 0
  },
  "failures": [
    {
      "test": "test authentication with invalid credentials",
      "file": "test/auth_test.exs",
      "line": 25,
      "message": "Expected {:error, :invalid_credentials}, got {:ok, %User{}}",
      "stacktrace": ["auth_test.exs:25", "auth.ex:42"]
    }
  ],
  "execution_time_ms": 3124,
  "seed": 789012,
  "timestamp": "2026-05-23T15:30:00Z"
}
```

### Use Cases
- Targeted test execution during development
- CI/CD pipeline integration
- Regression testing
- Test-driven development workflows

---

## 8. session_context.get

**Get current session context and objective**

### Parameters
- `include_history` (boolean, optional) - Include recent session history (default: false)

### Schema
```json
{
  "type": "object",
  "properties": {
    "include_history": {
      "type": "boolean",
      "description": "Include recent session history",
      "default": false
    }
  }
}
```

### Usage
```bash
# Get current session context
claude mcp call prismatic-platform session_context.get '{}'

# Include session history
claude mcp call prismatic-platform session_context.get '{"include_history": true}'
```

### Response Example
```json
{
  "session_id": "session_2026-05-23_15-30-00",
  "objective": "Implement MCP documentation system",
  "status": "active",
  "created_at": "2026-05-23T15:30:00Z",
  "last_activity": "2026-05-23T15:35:42Z",
  "context": {
    "working_directory": "/Users/dev/prismatic-platform",
    "git_branch": "main",
    "git_commit": "d90dc7941e",
    "environment": "dev"
  },
  "metadata": {
    "user_id": "claude_code_instance_1",
    "session_type": "development",
    "tools_used": ["platform.describe", "runtime.health"]
  },
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Response Example (With History)
```json
{
  "session_id": "session_2026-05-23_15-30-00",
  "objective": "Implement MCP documentation system",
  "status": "active",
  "created_at": "2026-05-23T15:30:00Z",
  "last_activity": "2026-05-23T15:35:42Z",
  "context": {
    "working_directory": "/Users/dev/prismatic-platform",
    "git_branch": "main", 
    "git_commit": "d90dc7941e",
    "environment": "dev"
  },
  "history": [
    {
      "timestamp": "2026-05-23T15:32:15Z",
      "action": "tool_call",
      "tool": "platform.describe",
      "result": "success"
    },
    {
      "timestamp": "2026-05-23T15:34:20Z",
      "action": "tool_call",
      "tool": "app.list",
      "result": "success"
    }
  ],
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Session state recovery
- Context-aware tool execution
- Audit trail tracking
- Multi-instance coordination

---

## 9. blackboard.read

**Read from shared blackboard state**

### Parameters
- `frame` (string, required) - Frame name
- `key` (string, optional) - Specific key (omit to list all)

### Schema
```json
{
  "type": "object",
  "properties": {
    "frame": {
      "type": "string",
      "description": "Frame name",
      "pattern": "^[a-zA-Z0-9_-]+$"
    },
    "key": {
      "type": "string",
      "description": "Specific key to read (omit to list all)"
    }
  },
  "required": ["frame"]
}
```

### Usage
```bash
# List all entries in frame
claude mcp call prismatic-platform blackboard.read '{"frame": "session"}'

# Read specific key
claude mcp call prismatic-platform blackboard.read '{"frame": "session", "key": "objective"}'

# Read investigation frame
claude mcp call prismatic-platform blackboard.read '{"frame": "investigation"}'
```

### Response Example (List All)
```json
{
  "frame": "session",
  "entries": {
    "objective": {
      "value": "Implement MCP documentation system",
      "type": "string",
      "created_at": "2026-05-23T15:30:00Z",
      "updated_at": "2026-05-23T15:30:00Z",
      "created_by": "claude_code_instance_1"
    },
    "status": {
      "value": "in_progress",
      "type": "string", 
      "created_at": "2026-05-23T15:31:00Z",
      "updated_at": "2026-05-23T15:35:00Z",
      "created_by": "claude_code_instance_1"
    }
  },
  "total_entries": 2,
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Response Example (Specific Key)
```json
{
  "frame": "session",
  "key": "objective",
  "value": "Implement MCP documentation system",
  "type": "string",
  "created_at": "2026-05-23T15:30:00Z",
  "updated_at": "2026-05-23T15:30:00Z",
  "created_by": "claude_code_instance_1",
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Cross-instance state sharing
- Session persistence
- Investigation coordination
- Task tracking and coordination

---

## 10. blackboard.write

**Write to shared blackboard with audit trail**

### Parameters
- `frame` (string, required) - Frame name
- `key` (string, required) - Key name
- `value` (any, required) - Value to store
- `ttl_seconds` (integer, optional) - Time to live in seconds

### Schema
```json
{
  "type": "object", 
  "properties": {
    "frame": {
      "type": "string",
      "description": "Frame name",
      "pattern": "^[a-zA-Z0-9_-]+$"
    },
    "key": {
      "type": "string",
      "description": "Key name",
      "pattern": "^[a-zA-Z0-9_.-]+$"
    },
    "value": {
      "description": "Value to store (any JSON type)"
    },
    "ttl_seconds": {
      "type": "integer",
      "description": "Time to live in seconds",
      "minimum": 1,
      "maximum": 86400
    }
  },
  "required": ["frame", "key", "value"]
}
```

### Usage
```bash
# Store string value
claude mcp call prismatic-platform blackboard.write '{
  "frame": "session",
  "key": "objective",
  "value": "Implement MCP documentation"
}'

# Store complex object
claude mcp call prismatic-platform blackboard.write '{
  "frame": "investigation",
  "key": "findings",
  "value": {
    "status": "in_progress",
    "evidence_files": ["report.md", "analysis.json"],
    "confidence": 0.85,
    "next_steps": ["verify_claims", "cross_reference"]
  }
}'

# Store with TTL
claude mcp call prismatic-platform blackboard.write '{
  "frame": "cache",
  "key": "temp_data",
  "value": {"processed_at": "2026-05-23T15:36:00Z"},
  "ttl_seconds": 3600
}'
```

### Response Example
```json
{
  "status": "success",
  "frame": "session",
  "key": "objective", 
  "previous_value": null,
  "new_value": "Implement MCP documentation",
  "created_at": "2026-05-23T15:36:00Z",
  "created_by": "claude_code_instance_1",
  "expires_at": null,
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Session state persistence
- Cross-instance coordination
- Investigation tracking
- Temporary data caching

---

## 11. agent.discover

**Discover available agents and capabilities**

### Parameters
- `capability` (string, optional) - Filter by capability keyword
- `domain` (string, optional) - Filter by domain
- `authority_level` (string, optional) - Filter by authority level
- `limit` (integer, optional) - Maximum results (default: 20)

### Schema
```json
{
  "type": "object",
  "properties": {
    "capability": {
      "type": "string",
      "description": "Filter by capability keyword"
    },
    "domain": {
      "type": "string",
      "enum": ["osint", "security", "development", "analytics", "web", "infrastructure", "llm"],
      "description": "Filter by domain"
    },
    "authority_level": {
      "type": "string", 
      "enum": ["supreme", "high", "medium", "standard"],
      "description": "Filter by authority level"
    },
    "limit": {
      "type": "integer",
      "description": "Maximum number of results",
      "default": 20,
      "minimum": 1,
      "maximum": 100
    }
  }
}
```

### Usage
```bash
# Discover all agents
claude mcp call prismatic-platform agent.discover '{}'

# Find OSINT agents
claude mcp call prismatic-platform agent.discover '{"domain": "osint", "limit": 10}'

# Find high-authority security agents
claude mcp call prismatic-platform agent.discover '{"domain": "security", "authority_level": "high"}'

# Search by capability
claude mcp call prismatic-platform agent.discover '{"capability": "czech_registry"}'
```

### Response Example
```json
{
  "agents": [
    {
      "id": "czech_business_intelligence_specialist",
      "name": "Czech Business Intelligence Specialist",
      "domain": "osint",
      "authority_level": "high",
      "capabilities": [
        "czech_business_registry_search",
        "company_ownership_analysis", 
        "financial_data_extraction"
      ],
      "description": "Specialized in Czech business registry and corporate intelligence",
      "status": "active",
      "classification": "specialist"
    },
    {
      "id": "supreme_osint_coordinator",
      "name": "Supreme OSINT Coordinator",
      "domain": "osint",
      "authority_level": "supreme",
      "capabilities": [
        "multi_source_coordination",
        "intelligence_synthesis",
        "strategic_analysis"
      ],
      "description": "Coordinates complex OSINT operations across multiple sources",
      "status": "active",
      "classification": "supreme"
    }
  ],
  "total": 2,
  "query": {
    "domain": "osint",
    "limit": 20
  },
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Find specialized agents for specific tasks
- Browse available capabilities
- Agent selection and routing
- Capability assessment

---

## 12. agent.route

**Route task to best-matched agent**

### Parameters
- `task` (string, required) - Task description
- `domain` (string, optional) - Preferred domain hint
- `requirements` (array, optional) - Required capabilities
- `max_suggestions` (integer, optional) - Maximum agent suggestions (default: 5)

### Schema
```json
{
  "type": "object",
  "properties": {
    "task": {
      "type": "string",
      "description": "Detailed task description",
      "minLength": 10
    },
    "domain": {
      "type": "string",
      "enum": ["osint", "security", "development", "analytics", "web", "infrastructure", "llm"],
      "description": "Preferred domain hint"
    },
    "requirements": {
      "type": "array",
      "items": {"type": "string"},
      "description": "Required capabilities"
    },
    "max_suggestions": {
      "type": "integer",
      "description": "Maximum number of agent suggestions", 
      "default": 5,
      "minimum": 1,
      "maximum": 10
    }
  },
  "required": ["task"]
}
```

### Usage
```bash
# Route security analysis task
claude mcp call prismatic-platform agent.route '{
  "task": "Analyze security vulnerabilities in authentication system and recommend fixes",
  "domain": "security"
}'

# Route with specific requirements
claude mcp call prismatic-platform agent.route '{
  "task": "Search Czech business registry for company ownership data",
  "requirements": ["czech_registry_access", "ownership_analysis"]
}'

# Route development task
claude mcp call prismatic-platform agent.route '{
  "task": "Optimize database query performance for user search functionality",
  "domain": "development",
  "max_suggestions": 3
}'
```

### Response Example
```json
{
  "task": "Analyze security vulnerabilities in authentication system",
  "recommended_agents": [
    {
      "agent_id": "security_audit_specialist", 
      "match_score": 0.95,
      "reasoning": "Perfect match for authentication security analysis with vulnerability assessment capabilities",
      "capabilities_matched": [
        "vulnerability_assessment",
        "authentication_analysis", 
        "security_recommendations"
      ]
    },
    {
      "agent_id": "application_security_expert",
      "match_score": 0.87,
      "reasoning": "Strong application security expertise with authentication focus",
      "capabilities_matched": [
        "application_security",
        "auth_system_review"
      ]
    }
  ],
  "routing_strategy": "capability_based_scoring",
  "total_evaluated": 47,
  "domain_hint_used": "security",
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Intelligent task delegation
- Agent selection optimization
- Capability-based routing
- Load balancing across agents

---

## 13. file.read

**Read file content with path validation**

### Parameters
- `path` (string, required) - File path (relative or absolute)
- `encoding` (string, optional) - File encoding (default: "utf8")
- `max_size_mb` (integer, optional) - Maximum file size in MB (default: 10)

### Schema
```json
{
  "type": "object",
  "properties": {
    "path": {
      "type": "string",
      "description": "File path (relative or absolute)"
    },
    "encoding": {
      "type": "string", 
      "enum": ["utf8", "latin1", "ascii"],
      "description": "File encoding",
      "default": "utf8"
    },
    "max_size_mb": {
      "type": "integer",
      "description": "Maximum file size in MB",
      "default": 10,
      "minimum": 1,
      "maximum": 100
    }
  },
  "required": ["path"]
}
```

### Usage
```bash
# Read configuration file
claude mcp call prismatic-platform file.read '{"path": "config/config.exs"}'

# Read with size limit
claude mcp call prismatic-platform file.read '{"path": "logs/app.log", "max_size_mb": 5}'

# Read with specific encoding
claude mcp call prismatic-platform file.read '{"path": "data/legacy.txt", "encoding": "latin1"}'
```

### Response Example
```json
{
  "path": "config/config.exs",
  "content": "import Config\n\nconfig :prismatic_web,\n  PrismaticWeb.Endpoint,\n  url: [host: \"localhost\"],\n  render_errors: [view: PrismaticWeb.ErrorView, accepts: ~w(html json), layout: false],\n  pubsub_server: Prismatic.PubSub,\n  live_view: [signing_salt: \"secret\"]\n",
  "size_bytes": 256,
  "encoding": "utf8",
  "last_modified": "2026-05-23T14:25:00Z",
  "checksum": "sha256:a1b2c3d4e5f6...",
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Configuration file inspection
- Code analysis and review
- Log file examination
- Documentation reading

---

## 14. file.write

**Write content to file with backup creation**

### Parameters
- `path` (string, required) - File path
- `content` (string, required) - Content to write
- `create_backup` (boolean, optional) - Create backup if file exists (default: true)
- `encoding` (string, optional) - File encoding (default: "utf8")

### Schema
```json
{
  "type": "object",
  "properties": {
    "path": {
      "type": "string",
      "description": "File path to write to"
    },
    "content": {
      "type": "string",
      "description": "Content to write"
    },
    "create_backup": {
      "type": "boolean",
      "description": "Create backup if file exists",
      "default": true
    },
    "encoding": {
      "type": "string",
      "enum": ["utf8", "latin1", "ascii"],
      "description": "File encoding",
      "default": "utf8"
    }
  },
  "required": ["path", "content"]
}
```

### Usage
```bash
# Write new file
claude mcp call prismatic-platform file.write '{
  "path": "tmp/mcp_test.txt",
  "content": "Hello from Claude Code MCP!\nGenerated at: 2026-05-23"
}'

# Overwrite with backup
claude mcp call prismatic-platform file.write '{
  "path": "config/test_config.exs",
  "content": "import Config\n\n# Test configuration\nconfig :app, test: true\n",
  "create_backup": true
}'

# Write without backup
claude mcp call prismatic-platform file.write '{
  "path": "tmp/temp.txt",
  "content": "Temporary data",
  "create_backup": false
}'
```

### Response Example
```json
{
  "path": "config/test_config.exs",
  "status": "success",
  "bytes_written": 64,
  "encoding": "utf8",
  "backup_created": "config/test_config.exs.backup.2026-05-23T15-36-00Z",
  "checksum": "sha256:b2c3d4e5f6g7...",
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Configuration file updates
- Code generation and scaffolding
- Documentation creation
- Data file creation

---

## 15. file.edit

**Edit file with exact string replacement**

### Parameters
- `path` (string, required) - File path
- `old_string` (string, required) - Text to replace
- `new_string` (string, required) - Replacement text
- `replace_all` (boolean, optional) - Replace all occurrences (default: false)
- `create_backup` (boolean, optional) - Create backup before edit (default: true)

### Schema
```json
{
  "type": "object",
  "properties": {
    "path": {
      "type": "string",
      "description": "File path to edit"
    },
    "old_string": {
      "type": "string",
      "description": "Text to replace"
    },
    "new_string": {
      "type": "string", 
      "description": "Replacement text"
    },
    "replace_all": {
      "type": "boolean",
      "description": "Replace all occurrences",
      "default": false
    },
    "create_backup": {
      "type": "boolean",
      "description": "Create backup before edit",
      "default": true
    }
  },
  "required": ["path", "old_string", "new_string"]
}
```

### Usage
```bash
# Single replacement
claude mcp call prismatic-platform file.edit '{
  "path": "lib/my_module.ex",
  "old_string": "def old_function(arg)",
  "new_string": "def new_function(arg)"
}'

# Replace all occurrences
claude mcp call prismatic-platform file.edit '{
  "path": "config/config.exs",
  "old_string": "debug: false",
  "new_string": "debug: true",
  "replace_all": true
}'

# Edit without backup
claude mcp call prismatic-platform file.edit '{
  "path": "tmp/temp.txt", 
  "old_string": "TODO",
  "new_string": "DONE",
  "create_backup": false
}'
```

### Response Example
```json
{
  "path": "lib/my_module.ex",
  "status": "success",
  "replacements_made": 1,
  "backup_created": "lib/my_module.ex.backup.2026-05-23T15-36-00Z",
  "old_checksum": "sha256:c3d4e5f6g7h8...",
  "new_checksum": "sha256:d4e5f6g7h8i9...",
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Precise code modifications
- Configuration updates
- Refactoring operations
- Bug fixes and patches

---

## 16. search.glob

**Find files using glob patterns**

### Parameters
- `pattern` (string, required) - Glob pattern
- `base_path` (string, optional) - Base directory (default: ".")
- `max_results` (integer, optional) - Maximum results (default: 1000)
- `include_hidden` (boolean, optional) - Include hidden files (default: false)

### Schema
```json
{
  "type": "object",
  "properties": {
    "pattern": {
      "type": "string",
      "description": "Glob pattern (e.g., '**/*.ex', 'test/*_test.exs')"
    },
    "base_path": {
      "type": "string",
      "description": "Base directory to search from",
      "default": "."
    },
    "max_results": {
      "type": "integer",
      "description": "Maximum number of results",
      "default": 1000,
      "minimum": 1,
      "maximum": 10000
    },
    "include_hidden": {
      "type": "boolean",
      "description": "Include hidden files (starting with .)",
      "default": false
    }
  },
  "required": ["pattern"]
}
```

### Usage
```bash
# Find all Elixir files
claude mcp call prismatic-platform search.glob '{"pattern": "**/*.ex"}'

# Find test files in specific directory
claude mcp call prismatic-platform search.glob '{
  "pattern": "*_test.exs",
  "base_path": "test/prismatic_mcp"
}'

# Find configuration files
claude mcp call prismatic-platform search.glob '{"pattern": "config/*.exs"}'

# Include hidden files
claude mcp call prismatic-platform search.glob '{
  "pattern": ".*",
  "base_path": ".",
  "include_hidden": true
}'
```

### Response Example
```json
{
  "pattern": "**/*.ex",
  "base_path": ".",
  "files": [
    {
      "path": "lib/prismatic_web/router.ex",
      "relative_path": "lib/prismatic_web/router.ex",
      "size_bytes": 2847,
      "last_modified": "2026-05-23T14:30:00Z"
    },
    {
      "path": "lib/prismatic_web/endpoint.ex", 
      "relative_path": "lib/prismatic_web/endpoint.ex",
      "size_bytes": 1924,
      "last_modified": "2026-05-23T13:15:00Z"
    },
    {
      "path": "apps/prismatic_mcp/lib/prismatic/mcp/foundation.ex",
      "relative_path": "apps/prismatic_mcp/lib/prismatic/mcp/foundation.ex",
      "size_bytes": 64738,
      "last_modified": "2026-05-23T15:20:00Z"
    }
  ],
  "total_found": 3,
  "search_time_ms": 45,
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Code discovery and navigation
- File organization analysis
- Build system file collection
- Documentation gathering

---

## 17. search.grep

**Search for text patterns in files**

### Parameters
- `pattern` (string, required) - Regex pattern to search
- `paths` (array, optional) - File/directory paths to search
- `case_sensitive` (boolean, optional) - Case sensitivity (default: true)
- `max_matches` (integer, optional) - Maximum matches (default: 100)
- `context_lines` (integer, optional) - Lines of context around matches (default: 0)

### Schema
```json
{
  "type": "object",
  "properties": {
    "pattern": {
      "type": "string",
      "description": "Regular expression pattern to search for"
    },
    "paths": {
      "type": "array",
      "items": {"type": "string"},
      "description": "File or directory paths to search",
      "default": ["."]
    },
    "case_sensitive": {
      "type": "boolean",
      "description": "Case sensitive search",
      "default": true
    },
    "max_matches": {
      "type": "integer",
      "description": "Maximum number of matches to return",
      "default": 100,
      "minimum": 1,
      "maximum": 1000
    },
    "context_lines": {
      "type": "integer",
      "description": "Number of context lines around each match",
      "default": 0,
      "minimum": 0,
      "maximum": 10
    }
  },
  "required": ["pattern"]
}
```

### Usage
```bash
# Search for function definitions
claude mcp call prismatic-platform search.grep '{
  "pattern": "def [a-zA-Z_]+",
  "paths": ["lib/"]
}'

# Case-insensitive search for TODOs
claude mcp call prismatic-platform search.grep '{
  "pattern": "TODO|FIXME",
  "paths": ["lib/", "test/"],
  "case_sensitive": false,
  "max_matches": 50
}'

# Search with context
claude mcp call prismatic-platform search.grep '{
  "pattern": "@spec",
  "paths": ["lib/prismatic/mcp/foundation.ex"],
  "context_lines": 2
}'
```

### Response Example
```json
{
  "pattern": "def [a-zA-Z_]+",
  "matches": [
    {
      "file": "lib/prismatic_web/router.ex",
      "line_number": 15,
      "line_content": "  def api_routes do",
      "match": "def api_routes",
      "context": {
        "before": [
          "  # API routes",
          ""
        ],
        "after": [
          "    pipe_through :api",
          ""
        ]
      }
    },
    {
      "file": "lib/prismatic_mcp/foundation.ex",
      "line_number": 100,
      "line_content": "  def platform_describe(_params) do",
      "match": "def platform_describe",
      "context": {
        "before": [],
        "after": []
      }
    }
  ],
  "total_matches": 2,
  "files_searched": 47,
  "search_time_ms": 156,
  "query_summary": {
    "pattern": "def [a-zA-Z_]+",
    "paths": ["lib/"],
    "case_sensitive": true,
    "context_lines": 2
  },
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Use Cases
- Code pattern analysis
- Function and variable discovery
- TODO and FIXME tracking
- Code review and documentation

---

## Error Handling

All Foundation 17 tools follow consistent error response patterns:

### Error Response Format
```json
{
  "error": {
    "type": "validation_error" | "execution_error" | "timeout_error" | "permission_error",
    "message": "Human readable error description",
    "code": "ERROR_CODE_CONSTANT",
    "details": {
      "field": "specific error details"
    }
  },
  "timestamp": "2026-05-23T15:36:00Z"
}
```

### Common Error Types

#### Validation Errors
- Missing required parameters
- Invalid parameter types or values
- Schema validation failures

#### Execution Errors
- File not found or inaccessible
- Compilation failures
- Test execution failures
- Platform internal errors

#### Timeout Errors
- Tool execution exceeds timeout limit
- External service timeouts
- Resource unavailability

#### Permission Errors
- File system access denied
- Insufficient permissions for operation
- Path validation failures

### Error Codes Reference

| Code | Description |
|------|-------------|
| `INVALID_PARAMETERS` | Parameter validation failed |
| `FILE_NOT_FOUND` | Requested file does not exist |
| `PATH_VALIDATION_FAILED` | Path outside allowed directories |
| `COMPILATION_FAILED` | Mix compile returned errors |
| `TEST_EXECUTION_FAILED` | Test run failed |
| `AGENT_NOT_FOUND` | Requested agent not available |
| `BLACKBOARD_FRAME_NOT_FOUND` | Blackboard frame does not exist |
| `TIMEOUT_EXCEEDED` | Operation exceeded timeout |
| `PERMISSION_DENIED` | Insufficient permissions |
| `PLATFORM_ERROR` | Internal platform error |

---

## Performance Guidelines

### Tool-Specific Performance

| Tool Category | Expected Latency | Optimization Tips |
|---------------|------------------|-------------------|
| **Platform/Runtime** | <50ms | Use caching for repeated calls |
| **Development** | 1-60s | Run in parallel when possible |
| **Session** | <10ms | Leverage blackboard for state |
| **Agent** | 10-100ms | Cache discovery results |
| **File** | 10-200ms | Monitor file sizes |
| **Search** | 10-500ms | Limit scope and results |

### Optimization Strategies

1. **Parallel Execution** - Run independent tools concurrently
2. **Intelligent Caching** - Leverage response caching for repeated operations
3. **Scope Limitation** - Use filters and limits to reduce processing
4. **Session State** - Use blackboard for cross-call persistence
5. **Progressive Enhancement** - Start with basic calls, add detail as needed

### Best Practices

- **Health Check First** - Always verify platform health before intensive operations
- **Graceful Degradation** - Handle timeouts and errors appropriately
- **Resource Awareness** - Monitor memory and CPU usage for large operations
- **Batching** - Group related operations for efficiency
- **Context Preservation** - Use session tools to maintain state across calls

---

## Security Considerations

### Authentication & Authorization
- All Foundation tools require valid MCP session
- File operations restricted to safe paths
- Agent routing limited by permissions

### Data Protection
- No sensitive data logged in tool responses
- File content truncated for large files
- Blackboard entries support TTL for sensitive data

### Audit Trail
- All tool executions logged with timestamps
- User attribution for state changes
- Complete parameter and response logging

---

*Complete Foundation 17 Tools Reference | Version 2.0.0 | Production Ready*
*Optimized for Claude Code integration | Schema validated | Performance tested*