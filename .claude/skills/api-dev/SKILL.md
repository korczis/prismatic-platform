---
name: api-dev
description: REST API development - endpoint creation, OpenAPI specs, auto-discovery, testing for prismatic_api
argument-hint: [OPERATION] [--endpoint=name] [--module=PrismaticModule] [--test]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: platform-ops
---

## Prismatic API Development

Auto-introspecting REST API gateway on port 4004 with OpenApiSpex integration.

## Core Operations

### Check API Status
```bash
# List all discovered endpoints
/api-dev endpoints

# Rescan for new facade modules
/api-dev rescan

# Generate OpenAPI spec
/api-dev spec
```

### Add New Endpoint
```bash
# Create facade module (auto-discovered by API)
/api-dev create --module=PrismaticNewFeature --endpoint=new_feature

# Add specific action
/api-dev add-action --module=PrismaticPerimeter --action=scan_domain
```

### Architecture

```
Scanner → Registry (ETS) → DispatchController → safe_apply(Module, :function, args) → JSON
           ↓
    TypeMapper → OpenApiSpex Schema
           ↓
    ApiSpec → SwaggerUI
```

**Auto-Discovery**: Boot-time scan of all `Prismatic*` facade modules via:
- `Code.fetch_docs/1` - documentation
- `Code.Typespec.fetch_specs/1` - type specs
- `Module.__info__/1` - function list

### API Routes

- `GET /api/v1/health` - Health check
- `GET /api/v1/endpoints` - List discovered endpoints
- `GET|POST /api/v1/:app/:action` - Generic dispatch
- `GET /api/openapi` - OpenAPI 3.0 JSON spec
- `GET /api/swaggerui` - Interactive Swagger UI

### Testing
```bash
# Test API endpoints
/api-dev test

# Test specific endpoint
/api-dev test --endpoint=perimeter/discover
```

```bash
curl http://localhost:4004/api/v1/health
curl http://localhost:4004/api/v1/endpoints
curl -X POST http://localhost:4004/api/v1/perimeter/discover \
  -H "Content-Type: application/json" \
  -d '{"domain": "example.com"}'
```

## Key Paths

- **API app**: `apps/prismatic_api/`
- **Scanner**: `apps/prismatic_api/lib/prismatic_api/scanner.ex`
- **Registry**: `apps/prismatic_api/lib/prismatic_api/registry.ex`
- **Dispatch**: `apps/prismatic_api/lib/prismatic_api/dispatch_controller.ex`
- **OpenAPI spec**: `apps/prismatic_api/lib/prismatic_api/api_spec.ex`
- **Docs**: `apps/prismatic_api/CLAUDE.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
