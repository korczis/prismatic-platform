# Aplikace prismatic_api — Auto-introspekční REST API gateway (Prismatic API)

[![Status](https://img.shields.io/badge/status-Development-orange.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Port](https://img.shields.io/badge/Port-4004-green.svg)]()

## 🇨🇿 Manažerské shrnutí

Aplikace `prismatic_api` je samostatná Phoenix aplikace běžící na portu 4004, která **automaticky objevuje** všechny veřejné funkce napříč každým `Prismatic*` facade modulem prostřednictvím Elixir runtime introspekce (`Code.fetch_docs/1`, `Code.Typespec.fetch_specs/1`, `Module.__info__/1`) a vystavuje je jako plně dokumentované REST API podle OpenAPI 3.0 specifikace — **bez jakékoli manuální konfigurace per modul**. Celá design filosofie stojí na pěti principech: Zero Configuration (přidaná funkce s `@spec` se objeví v API), Code Is The Spec (`@spec` + `@doc` + `@moduledoc` jako single source of truth pro OpenAPI), Generic Dispatch (jeden controller pro všechny requesty), Type Safety (validace přes typespec-derived schémata) a Standalone Port (nezávislost na `prismatic_web` portu 4000).

Architektonicky se skládá z Discovery Engine (skenuje všechny loaded `prismatic_*` OTP aplikace při startu), Module/Function Filteru (rozhoduje, co je facade vs. internal), TypeMapperu (převádí Elixir `@spec` AST → OpenAPI JSON Schema, včetně union types `oneOf`, tuple→array, recursive types `$ref`, struct fields), ETS-backed Registry GenServeru (sub-millisecond endpoint lookup), DispatchControlleru (jediný generic controller pro routing `/api/v1/:app/:action` → `apply(mod, fun, args)`), HTTP method inference (`get_*`/`fetch_*`→GET, `create_*`→POST, `update_*`→PUT, `delete_*`→DELETE) a built-in Swagger UI na `/api/v1/swagger`. Performance targets: full module scan <2s, registry lookup <1ms, dispatch overhead <5ms, spec generation <500ms.

Typické use-cases: automatické vystavení všech 128 OSINT tools jako REST endpoints (`POST /api/v1/osint/execute_tool`), invocace DD investigation z externího klienta (`POST /api/v1/prismatic_dd/start_investigation`), runtime explorace dostupných API přes `/api/v1/endpoints` + Swagger UI, hot rescan registry bez restartu (`POST /api/v1/admin/rescan`), generování OpenAPI spec pro SDK auto-generation. Modul integruje `prismatic_auth` (autentizace inherited via Plug pipeline), `prismatic` (Repo access), `prismatic_dd`/`prismatic_labs`/`prismatic_academy` (auto-discovered API targets) a `prismatic_telemetry` (request lifecycle events). Důležité: opravdovou hodnotou je eliminace per-endpoint boilerplate — přidat nový facade modul znamená pouze napsat funkci s `@spec` a `@doc`.

**Auto-introspecting REST API gateway -- discovers all Prismatic facade modules and exposes them as OpenAPI 3.0 endpoints with zero manual configuration.**

## Navigation

| Link | Description |
|------|-------------|
| [Apps Overview](../README.md) | All applications |
| [Platform Root](../../README.md) | Main documentation |
| [CLAUDE.md](./CLAUDE.md) | Architecture and development guide |
| [Prismatic Web](../prismatic_web/README.md) | Web interface (port 4000) |
| [AIAD Agent](../../.aiad/agents/prismatic-api-introspector.agent.md) | Introspector agent |
| [AIAD Command](../../.aiad/commands/prismatic-api.md) | `/prismatic-api` command |

---

## Overview

`prismatic_api` is a standalone Phoenix application that automatically discovers all public functions across every `Prismatic*` facade module via Elixir runtime introspection (`Code.fetch_docs/1`, `Code.Typespec.fetch_specs/1`, `Module.__info__/1`) and exposes them as a fully documented OpenAPI 3.0 REST API. Zero manual configuration per module.

### Design Principles

| Principle | Description |
|-----------|-------------|
| Zero Configuration | No manual endpoint registration. Add a public function with `@spec` and it appears. |
| Code Is The Spec | `@spec`, `@doc`, and `@moduledoc` are the single source of truth for OpenAPI. |
| Generic Dispatch | One controller dispatches all requests. No per-module boilerplate. |
| Type Safety | Every parameter and response validated against typespec-derived OpenAPI schema. |
| Standalone Port | Runs on port 4004 independent of `prismatic_web` (port 4000). |

### Key Features

| Feature | Description | Status |
|---------|-------------|--------|
| Auto-Discovery | Scans all loaded `prismatic_*` OTP applications at startup | Implemented |
| Full Introspection | Uses Code.fetch_docs, Code.Typespec.fetch_specs, Module.__info__ | Implemented |
| OpenAPI 3.0 | Valid spec with schemas, tags, examples, security definitions | Implemented |
| Hot Rescan | Registry refreshed at runtime without restart | Implemented |
| Swagger UI | Built-in interactive API explorer at `/api/v1/swagger` | Implemented |
| Type Mapping | Elixir @spec AST to OpenAPI JSON Schema conversion | Implemented |
| Generic Dispatch | Single controller resolves {app, action} to module.function(args) | Implemented |

## Architecture

```
lib/prismatic_api/
├── application.ex            # OTP Application with supervision tree
├── router.ex                 # Route definitions
├── endpoint.ex               # Phoenix Endpoint (port 4004)
├── telemetry.ex              # Telemetry event definitions
├── implementation_status.ex  # Feature status tracking
├── ai/                       # AI-powered doc generation
│   ├── changelog_generator.ex
│   ├── doc_generator.ex
│   ├── example_generator.ex
│   └── tutorial_builder.ex
├── asset_discovery/          # Asset discovery endpoints
├── controllers/              # Phoenix controllers
├── discovery/                # Module discovery engine
├── enterprise/               # Enterprise features
├── graphql/                  # GraphQL support
├── monitoring/               # Health and monitoring
├── plugins/                  # Plugin system
├── plugs/                    # Auth, validation, telemetry plugs
├── realtime/                 # Real-time features
├── sdk/                      # SDK generation
├── security/                 # Security middleware
├── spec/                     # OpenAPI spec builder
├── types/                    # Type mapping system
└── versioning/               # API versioning
```

### Supervision Tree

```
PrismaticApi.Application
├── PrismaticApi.Registry           # GenServer: endpoint lookup table (ETS-backed)
├── PrismaticApi.Telemetry          # Telemetry event attachment
└── PrismaticApiWeb.Endpoint        # Phoenix Endpoint (port 4004)
```

### Request Flow

```
HTTP Request -> Phoenix Endpoint -> Auth Plug -> Router
    -> DispatchController -> Registry.lookup(app, action)
    -> extract_params -> coerce_params -> apply(mod, fun, args)
    -> render_success/render_error
```

## Quick Start

### Routes

| Route | Method | Description |
|-------|--------|-------------|
| `/api/v1/health` | GET | Health check with registry stats |
| `/api/v1/endpoints` | GET | List all discovered endpoints |
| `/api/v1/:app/:action` | GET/POST | Generic dispatch (method inferred from function name) |
| `/api/v1/openapi.json` | GET | OpenAPI 3.0 spec (JSON) |
| `/api/v1/swagger` | GET | Swagger UI interactive explorer |
| `/api/v1/admin/rescan` | POST | Force registry rescan (admin only) |

### Usage Examples

```bash
# Health check
curl http://localhost:4004/api/v1/health

# List all discovered endpoints
curl http://localhost:4004/api/v1/endpoints

# Call any Prismatic facade function
curl -X POST http://localhost:4004/api/v1/prismatic_dd/start_investigation \
  -H "Content-Type: application/json" \
  -d '{"target_type": "company", "identifier": "06853919"}'

# Get OpenAPI spec
curl http://localhost:4004/api/v1/openapi.json
```

### HTTP Method Inference

| Function Name Prefix | HTTP Method | Example |
|----------------------|-------------|---------|
| `get_*`, `fetch_*`, `list_*`, `find_*` | GET | `list_active_sessions/0` |
| `create_*`, `add_*`, `insert_*` | POST | `create_session/1` |
| `update_*`, `set_*`, `modify_*` | PUT | `update_session_state/2` |
| `delete_*`, `remove_*`, `drop_*` | DELETE | `terminate_session/2` |
| _(default)_ | POST | `execute_in_session/2` |

## Configuration

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `API_PORT` | `4004` | HTTP listen port |
| `API_HOST` | `localhost` | Public hostname |
| `API_SECRET_KEY_BASE` | _(required in prod)_ | Phoenix secret key |
| `SWAGGER_UI` | `false` | Enable Swagger UI in production |
| `API_CORS_ORIGINS` | `*` | Allowed CORS origins |
| `API_RATE_LIMIT` | `100` | Requests per minute per client |

### Elixir Config

```elixir
config :prismatic_api, PrismaticApiWeb.Endpoint,
  http: [port: 4004],
  secret_key_base: "..."

config :prismatic_api,
  auto_scan_on_start: true,
  rescan_interval_ms: :disabled,
  swagger_ui_enabled: true
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `phoenix` ~> 1.7 | Web framework |
| `bandit` ~> 1.0 | HTTP server |
| `open_api_spex` ~> 3.18 | OpenAPI spec generation |
| `jason` ~> 1.4 | JSON encoding |
| `ecto_sql` ~> 3.11 | Database access (Phase 2) |
| `req` ~> 0.4 | HTTP client |
| `prismatic_web` | Auth plugs (umbrella) |
| `prismatic` | Repo access (umbrella) |
| `prismatic_dd` | Auto-discovered API target (umbrella) |
| `prismatic_labs` | Auto-discovered API target (umbrella) |
| `prismatic_academy` | Auto-discovered API target (umbrella) |

## Testing

```bash
# All tests
mix test apps/prismatic_api

# Unit tests
mix test apps/prismatic_api/test/unit/

# Integration tests
mix test apps/prismatic_api/test/integration/

# Property-based tests
mix test apps/prismatic_api/test/property/

# With coverage
mix test apps/prismatic_api --cover

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

### Test Strategy

| Layer | Focus | Tools |
|-------|-------|-------|
| Unit | Individual component logic | ExUnit, Mox |
| Integration | Full scan-to-dispatch flow | ExUnit, Phoenix.ConnTest |
| Property | Type mapping correctness | StreamData |
| Contract | OpenAPI spec conformance | OpenApiSpex.TestAssertions |

## Performance Targets

| Operation | Target |
|-----------|--------|
| Full Module Scan | <2s |
| Registry Lookup | <1ms (ETS concurrent read) |
| Dispatch Overhead | <5ms |
| Spec Generation | <500ms |
| Health Check | <50ms |

## Platform Integration

This application is integrated into the Prismatic Platform ecosystem:

- **[Full Documentation](CLAUDE.md)** -- Complete architecture, type mapping, troubleshooting
- **[Prismatic Web](../prismatic_web/README.md)** -- Web interface (port 4000)
- **[Prismatic Labs](../prismatic_labs/README.md)** -- Primary integration target for API discovery
- **[Prismatic DD](../prismatic_dd/README.md)** -- Due diligence endpoints exposed via auto-discovery
- **[Prismatic Auth](../prismatic_auth/README.md)** -- Authentication layer

## Doctrine Compliance

- **NO MERCY, NO DOUBTS** -- Universal execution doctrine enforced
- **Zero Configuration** -- Code declares itself; no manual registration
- **Quality Gates** -- 100/100 quality score maintained

---

| Navigation | Link |
|------------|------|
| Platform Documentation | [../../CLAUDE.md](../../CLAUDE.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [../../.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |

---

**Built with Elixir/OTP** | **Zero Configuration** | **Code Declares Itself**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout

## Benchmarks

See [bench/](bench/) for performance benchmarks and load tests.

## Supplementary Trees

- [`config/`](./config/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_academy`](../prismatic_academy/README.md)
- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_dd`](../prismatic_dd/README.md)
- [`prismatic_labs`](../prismatic_labs/README.md)
- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Api.Deploy`
- `Mix.Tasks.Api.Keys`
- `PrismaticApi`
- `PrismaticApi.AI.ChangelogGenerator`
- `PrismaticApi.AI.DocGenerator`
- `PrismaticApi.AI.ExampleGenerator`
- `PrismaticApi.AI.TutorialBuilder`
- `PrismaticApi.Analytics.UsagePredictor`
- `PrismaticApi.Application`
- `PrismaticApi.AssetDiscovery.Analyzers.DnsAnalyzer`
- `PrismaticApi.AssetDiscovery.Analyzers.HttpAnalyzer`
- `PrismaticApi.AssetDiscovery.Analyzers.TlsAnalyzer`
- `PrismaticApi.AssetDiscovery.Asset`
- `PrismaticApi.AssetDiscovery.Discovery`
- `PrismaticApi.AssetDiscovery.Pipeline`
- `PrismaticApi.Cache.CacheManager`
- `PrismaticApi.Cache.RegistryCache`
- `PrismaticApi.Cache.ResponseCache`
- `PrismaticApi.Controllers.AssetDiscoveryController`
- `PrismaticApi.Controllers.BlogController`
- `PrismaticApi.Controllers.DdController`
- `PrismaticApi.Controllers.DecisionController`
- `PrismaticApi.Controllers.DispatchController`
- `PrismaticApi.Controllers.EvolutionController`
- `PrismaticApi.Controllers.FallbackController`
- `PrismaticApi.Controllers.McpController`
- `PrismaticApi.Controllers.QualityController`
- `PrismaticApi.Controllers.StatsController`
- `PrismaticApi.Controllers.TelemetryController`
- `PrismaticApi.Deployment.CanaryRelease`
- `PrismaticApi.DevTools.ApiExplorer`
- `PrismaticApi.DevTools.MockServer`
- `PrismaticApi.Discovery.EndpointDef`
- `PrismaticApi.Discovery.FunctionFilter`
- `PrismaticApi.Discovery.Inspector`
- `PrismaticApi.Discovery.ModuleFilter`
- `PrismaticApi.Discovery.Registry`
- `PrismaticApi.Discovery.Scanner`
- `PrismaticApi.Endpoint`
- `PrismaticApi.Enterprise.ApiKeyManager`
- `PrismaticApi.Enterprise.MultiTenant`
- `PrismaticApi.Enterprise.RateLimitTiers`
- `PrismaticApi.ErrorJSON`
- `PrismaticApi.Errors.ErrorCatalog`
- `PrismaticApi.Errors.ErrorReporter`
- `PrismaticApi.Errors.ErrorTranslator`
- `PrismaticApi.Errors.RetryHandler`
- `PrismaticApi.GraphQL.Controller`
- `PrismaticApi.GraphQL.ResolverBuilder`
- `PrismaticApi.GraphQL.Router`
- `PrismaticApi.GraphQL.SchemaGenerator`
- `PrismaticApi.GraphQL.TypeTranslator`
- `PrismaticApi.Guides.IntelligenceFusionGuide`
- `PrismaticApi.Health`
- `PrismaticApi.ImplementationStatus`
- `PrismaticApi.Monitoring.AlertManager`
- `PrismaticApi.Monitoring.DashboardData`
- `PrismaticApi.Monitoring.HealthChecker`
- `PrismaticApi.Monitoring.PerformanceTracker`
- `PrismaticApi.Monitoring.PrometheusMetrics`
- `PrismaticApi.Plugins.Middleware`
- `PrismaticApi.Plugins.MiddlewareChain`
- `PrismaticApi.Plugins.Plugin`
- `PrismaticApi.Plugins.PluginManager`
- `PrismaticApi.Plugs.ApiVersion`
- `PrismaticApi.Plugs.McpLoopbackGuard`
- `PrismaticApi.Plugs.McpRateLimit`
- `PrismaticApi.Plugs.McpTokenAuth`
- `PrismaticApi.Plugs.Pagination`
- `PrismaticApi.Plugs.ParamCoercion`
- `PrismaticApi.Plugs.Serializer`
- `PrismaticApi.Plugs.TelemetryPlug`
- `PrismaticApi.Pools.ResourceMonitor`
- `PrismaticApi.Pools.WorkerPool`
- `PrismaticApi.Realtime.ApiChannel`
- `PrismaticApi.Realtime.EventBroadcaster`
- `PrismaticApi.Realtime.Socket`
- `PrismaticApi.Realtime.SubscriptionManager`
- `PrismaticApi.Realtime.SystemChannel`
- `PrismaticApi.Release`
- `PrismaticApi.Router`
- `PrismaticApi.SDK.ElixirGenerator`
- `PrismaticApi.SDK.Publisher`
- `PrismaticApi.SDK.PythonGenerator`
- `PrismaticApi.SDK.TypeScriptGenerator`
- `PrismaticApi.Security.APIShield`
- `PrismaticApi.Security.ApiAuthPlug`
- `PrismaticApi.Security.ApiHardening`
- `PrismaticApi.Security.ApiKey`
- `PrismaticApi.Security.ApiKeyManager`
- `PrismaticApi.Security.AuthorizationError`
- `PrismaticApi.Security.HtmlEncoder`
- `PrismaticApi.Security.JWTManager`
- `PrismaticApi.Security.OAuth2Provider`
- `PrismaticApi.Security.RBACEnforcer`
- `PrismaticApi.Security.RateLimitBackend`
- `PrismaticApi.Security.RateLimitBackend.ETS`
- `PrismaticApi.Security.RateLimitBackend.Postgres`
- `PrismaticApi.Security.RateLimitBackend.Redis`
- `PrismaticApi.Security.RateLimiter`
- `PrismaticApi.Spec.ApiSpec`
- `PrismaticApi.Spec.IntelligenceFusionSchema`
- `PrismaticApi.Spec.McpPaths`
- `PrismaticApi.Spec.OperationBuilder`
- `PrismaticApi.Spec.SchemaBuilder`
- `PrismaticApi.Spec.TagBuilder`
- `PrismaticApi.Telemetry`
- `PrismaticApi.Types.Mapper`
- `PrismaticApi.Types.TypeCache`
- `PrismaticApi.Versioning.DeprecationManager`
- `PrismaticApi.Versioning.VersionRouter`
- `PrismaticApi.Versioning.VersionRouter.Plug`
- `PrismaticApiWeb`
- `PrismaticApiWeb.HealthController`
- `PrismaticApiWeb.Plugs.SecurityHeaders`
- `RateLimitEntry`
<!-- /RDME:MODULE-INDEX -->
