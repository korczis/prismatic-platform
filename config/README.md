# config/ - Configuration Directory

**Platform**: Prismatic Platform
**Purpose**: Environment-specific and feature configuration files
**Last Updated**: 2026-01-02

---

## Overview

This directory contains all configuration files for the Prismatic Platform umbrella application. Configuration is organized by environment (dev, test, prod) and by feature domain.

---

## Core Configuration Files

### Environment Files

| File | Purpose | Load Order |
|------|---------|------------|
| `config.exs` | Base configuration shared across all environments | 1st |
| `dev.exs` | Development-specific settings | 2nd |
| `test.exs` | Test environment settings | 2nd |
| `prod.exs` | Production environment settings | 2nd |
| `runtime.exs` | Runtime configuration (environment variables) | 3rd (at runtime) |

### Platform-Specific Files

| File | Purpose |
|------|---------|
| `darwin.exs` | macOS-specific configuration |
| `m3_production.exs` | M3 production deployment configuration |
| `transcendence_production.exs` | Transcendence layer production settings |

---

## Feature Configuration

### MCP (Model Context Protocol)

| File | Purpose |
|------|---------|
| `mcp_coordination.exs` | MCP server coordination and tool registration |

### OSINT Tools

| File | Purpose |
|------|---------|
| `osint_tools.manifest.toml` | OSINT tool manifest with capabilities |
| `osint_tools.versions` | OSINT tool version tracking |

### Background Jobs

| File | Purpose |
|------|---------|
| `oban.exs` | Oban job processing configuration |
| `ops.exs` | Operations and maintenance job configuration |

### Quality & Safety

| File | Purpose |
|------|---------|
| `quality_gates_whitelist.exs` | Quality gate exception rules |
| `hygiene_whitelist.exs` | Code hygiene check exceptions |
| `hawkeye_circuit_breakers.exs` | HAWKEYE circuit breaker thresholds |

### Reference Data

| File | Purpose |
|------|---------|
| `reference_data.exs` | Static reference data configuration |

---

## Subdirectories

### `hardcoded_extraction/`

Contains configuration for extracting hardcoded values from the codebase during compilation.

### `investigation_types/`

Contains investigation type definitions and schemas for the investigation system.

---

## Configuration Hierarchy

```
config.exs (base)
    ├── dev.exs
    │   └── darwin.exs (platform-specific)
    ├── test.exs
    └── prod.exs
        ├── m3_production.exs
        └── transcendence_production.exs
            └── runtime.exs (environment variables)
```

---

## Usage Examples

### Accessing Configuration

```elixir
# Get application config
Application.get_env(:prismatic, :key)

# Get nested config
Application.get_env(:prismatic_web, PrismaticWebWeb.Endpoint)[:url]

# Runtime configuration (from runtime.exs)
System.get_env("DATABASE_URL")
```

### Adding New Configuration

1. Add base config to `config.exs`
2. Override per-environment in `dev.exs`, `test.exs`, `prod.exs`
3. Use `runtime.exs` for environment variables and secrets

---

## Best Practices

1. **Never commit secrets** - Use `runtime.exs` with environment variables
2. **Use config providers** - For external configuration sources
3. **Keep configs DRY** - Base config in `config.exs`, only overrides in env files
4. **Document non-obvious settings** - Add comments explaining why values were chosen
5. **Version control all non-secret configs** - Track configuration changes

---

## Related Documentation

- [CLAUDE.md](../CLAUDE.md) - Main project documentation
- [Runtime Configuration](https://hexdocs.pm/elixir/Config.html) - Elixir config docs
- [Phoenix Configuration](https://hexdocs.pm/phoenix/deployment.html) - Phoenix deployment

---

*Configuration is the foundation of reliable deployments.*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
