+++
title = "Prismatic API"
weight = 2
[extra]
icon = "server"
color = "blue"
description = "Auto-introspecting REST gateway with OpenAPI 3.0 documentation"
category = "Gateway"
files = "320"
status = "Development"
port = "4004"
+++

## Overview

Prismatic API is an auto-introspecting REST gateway that automatically discovers all public functions across Prismatic facade modules and exposes them as a fully documented OpenAPI 3.0 REST API. Zero manual configuration required.

## Key Features

### Auto-Discovery
- Boot-time scan of all `Prismatic*` facade modules
- ETS-cached function registry for performance
- Automatic endpoint generation
- Zero configuration required

### Type System Integration
- Elixir `@spec` AST → OpenAPI JSON Schema mapping
- Automatic parameter validation
- Response type documentation
- Complex type support

### Documentation
- Full OpenAPI 3.0 specification
- Interactive SwaggerUI at `/api/swaggerui`
- Function documentation extraction
- Example generation

## Architecture

```
Scanner → Registry (ETS) → DispatchController → safe_apply(Module, :function, args) → JSON
           ↓
    TypeMapper → OpenApiSpex Schema
           ↓
    ApiSpec → SwaggerUI
```

### Generic Dispatch
Single controller resolves `{app, action}` patterns:
- `GET /api/v1/:app/:action` for 0-2 parameter functions
- `POST /api/v1/:app/:action` for complex parameter functions

## Routes

| Endpoint | Purpose |
|----------|---------|
| `/api/v1/health` | Health check |
| `/api/v1/endpoints` | List discovered endpoints |
| `/api/v1/:app/:action` | Generic function dispatch |
| `/api/openapi` | OpenAPI 3.0 JSON spec |
| `/api/swaggerui` | Interactive documentation |

## Usage

```bash
# Health check
curl http://localhost:4004/api/v1/health

# List all discovered endpoints
curl http://localhost:4004/api/v1/endpoints

# Call any Prismatic function
curl -X POST http://localhost:4004/api/v1/perimeter/discover \
  -H "Content-Type: application/json" \
  -d '{"domain": "example.com"}'

# Get OpenAPI specification
curl http://localhost:4004/api/openapi
```

## Development Status

**Status**: Active Development
**Discovery**: 90+ modules automatically indexed
**Documentation**: Full OpenAPI 3.0 compliance
**Authentication**: Inherits `PrismaticWeb.Plugs.APIAuth`