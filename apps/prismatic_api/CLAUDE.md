# CLAUDE.md - Prismatic API

**Version**: 1.0.0
**Status**: In Development
**Created**: 2026-01-31
**Port**: 4004

---

## Navigation

| Link | Description |
|------|-------------|
| [Main Project](../../CLAUDE.md) | Platform overview |
| [Apps Overview](../README.md) | All applications |
| [Prismatic Web](../prismatic_web/CLAUDE.md) | Web interface (port 4000) |
| [Prismatic Labs](../prismatic_labs/CLAUDE.md) | Sandboxed lab environments |
| [Prismatic Auth](../prismatic_auth/CLAUDE.md) | Authentication and authorization |
| [AIAD Agent](.../../.aiad/agents/prismatic-api-introspector.agent.md) | Introspector agent definition |
| [AIAD Command](../../.aiad/commands/prismatic-api.cmd.md) | `/prismatic-api` command |

---

## Overview

`prismatic_api` is a standalone Phoenix application that automatically discovers all public functions across every `Prismatic*` facade module via Elixir runtime introspection and exposes them as a fully documented OpenAPI 3.0 REST API. Zero manual configuration per module.

### Design Principles

| Principle | Description |
|-----------|-------------|
| **Zero Configuration** | No manual endpoint registration. Add a public function with `@spec` and it appears in the API. |
| **Code Is The Spec** | `@spec`, `@doc`, and `@moduledoc` are the single source of truth for the OpenAPI specification. |
| **Generic Dispatch** | One controller dispatches all requests. No per-module controller boilerplate. |
| **Type Safety** | Every parameter and response is validated against the Elixir typespec-derived OpenAPI schema. |
| **Standalone Port** | Runs on port 4004 independent of `prismatic_web` (port 4000). No routing conflicts. |

### Key Characteristics

- **Auto-Discovery**: Scans all loaded `prismatic_*` OTP applications at startup
- **Full Introspection**: Uses `Code.fetch_docs/1`, `Code.Typespec.fetch_specs/1`, `Module.__info__/1`
- **OpenAPI 3.0**: Generates valid spec with schemas, tags, examples, and security definitions
- **Hot Rescan**: Registry can be refreshed at runtime without restart
- **Swagger UI**: Built-in interactive API explorer at `/api/v1/swagger`

---

## Architecture

### High-Level Component Diagram

```
                            HTTP Request
                                |
                                v
                     +---------------------+
                     | Phoenix Endpoint     |
                     | (port 4004)          |
                     +---------------------+
                                |
                     +---------------------+
                     | Auth Plug Pipeline   |
                     | (inherited from      |
                     |  prismatic_auth)      |
                     +---------------------+
                                |
                     +---------------------+
                     | Router               |
                     | /api/v1/:app/:action |
                     | /api/v1/openapi.json |
                     | /api/v1/swagger      |
                     | /api/v1/health       |
                     | /api/v1/endpoints    |
                     +---------------------+
                                |
                     +---------------------+
                     | DispatchController   |
                     | (single generic      |
                     |  controller)          |
                     +---------------------+
                                |
                     +---------------------+
                     | Registry (GenServer) |
                     | {app, action} ->     |
                     |  {mod, fun, arity,   |
                     |   spec, doc}         |
                     +---------------------+
                                |
                     +---------------------+
                     | Target Module        |
                     | apply(mod, fun, args)|
                     +---------------------+
```

### Key Components

#### 1. Discovery Engine

The Discovery Engine runs at application startup and on demand (`rescan`). It traverses all loaded OTP applications, filters for Prismatic* modules, and populates the Registry.

**Module**: `PrismaticApi.Scanner`

```elixir
# Discovery flow
:application.loaded_applications()
|> Enum.filter(fn {app, _, _} -> String.starts_with?(to_string(app), "prismatic") end)
|> Enum.flat_map(fn {app, _, _} ->
  {:ok, modules} = :application.get_key(app, :modules)
  modules
end)
|> Enum.filter(&PrismaticApi.ModuleFilter.facade?/1)
|> Enum.flat_map(&PrismaticApi.Scanner.extract_functions/1)
```

#### 2. Module Filter (`PrismaticApi.ModuleFilter`)

Determines whether a module is an API-worthy facade or an internal implementation detail.

**Inclusion Criteria**:
- Module name starts with `Prismatic` or `PrismaticWeb`
- Module has `@moduledoc` (not `false`)
- Module exports at least one public function with `@spec`

**Exclusion Criteria**:
- Contains `.Impl.`, `.Internal.`, `.Private.` in path
- Is a Protocol, Behaviour, or Schema module
- Is a Migration, Test, or Mix task module
- Has `@moduledoc false`

#### 3. Function Filter (`PrismaticApi.FunctionFilter`)

Filters individual functions within an accepted module.

**Inclusion Criteria**:
- Public function (exported)
- Has `@spec` annotation
- Arity between 0 and 8
- Has `@doc` (or inherits from module docs)

**Exclusion Criteria**:
- Name starts with `__` (dunder methods)
- OTP callbacks: `child_spec/1`, `init/1`, `handle_call/3`, `handle_cast/2`, `handle_info/2`
- Protocol implementations
- Functions with `@doc false`

#### 4. Type Mapper (`PrismaticApi.TypeMapper`)

Converts Elixir `@spec` type annotations to OpenAPI 3.0 JSON Schema definitions.

**Core Type Mappings**:

| Elixir Type | OpenAPI Type | Notes |
|-------------|-------------|-------|
| `atom()` | `string` | With `format: "atom"` |
| `binary()` / `String.t()` | `string` | Default string |
| `integer()` | `integer` | |
| `float()` | `number` | With `format: "float"` |
| `boolean()` | `boolean` | |
| `list(T)` | `array` | With `items` from T |
| `map()` | `object` | |
| `keyword()` | `object` | With `additionalProperties: true` |
| `%Struct{}` | `object` | With `properties` from struct fields |
| `{:ok, T} \| {:error, E}` | Response envelope | Success/error schemas |
| `T \| nil` | Nullable T | With `nullable: true` |

**Complex Type Handling**:
- Union types (`a | b | c`) mapped to `oneOf`
- Tuple types mapped to fixed-length arrays
- Recursive types handled with `$ref`
- Custom types resolved by following type definitions

#### 5. Registry (`PrismaticApi.Registry`)

GenServer maintaining the endpoint lookup table. ETS-backed for fast concurrent reads.

```elixir
# Registry entry structure
%PrismaticApi.Registry.Entry{
  app: "prismatic_labs",
  action: "create_session",
  module: PrismaticLabs,
  function: :create_session,
  arity: 1,
  http_method: :post,
  spec: {:type, _, :fun, [input_types, return_type]},
  doc: "Create a new lab session...",
  request_schema: %OpenApiSpex.Schema{...},
  response_schema: %OpenApiSpex.Schema{...}
}
```

#### 6. DispatchController (`PrismaticApi.DispatchController`)

Single Phoenix controller that handles all `/api/v1/:app/:action` requests.

```elixir
# Dispatch flow
def call(conn, %{"app" => app, "action" => action}) do
  with {:ok, entry} <- Registry.lookup(app, action),
       {:ok, params} <- extract_params(conn, entry),
       {:ok, coerced} <- coerce_params(params, entry.spec),
       {:ok, result} <- dispatch(entry.module, entry.function, coerced) do
    render_success(conn, result, entry.response_schema)
  else
    {:error, :not_found} -> send_resp(conn, 404, "Endpoint not found")
    {:error, :validation, errors} -> send_resp(conn, 422, encode_errors(errors))
    {:error, reason} -> send_resp(conn, 400, encode_error(reason))
  end
end
```

---

## URL Pattern

All auto-discovered endpoints follow a single URL convention:

```
/api/v1/:app/:action
```

Where:
- `:app` is the snake_case OTP application name (e.g., `prismatic_labs`)
- `:action` is the function name (e.g., `create_session`)

### Fixed Routes

| Route | Purpose |
|-------|---------|
| `GET /api/v1/health` | Health check with registry stats |
| `GET /api/v1/endpoints` | List all discovered endpoints |
| `GET /api/v1/openapi.json` | OpenAPI 3.0 spec (JSON) |
| `GET /api/v1/openapi.yaml` | OpenAPI 3.0 spec (YAML) |
| `GET /api/v1/swagger` | Swagger UI interactive explorer |
| `POST /api/v1/admin/rescan` | Force registry rescan (admin only) |

### HTTP Method Inference

The HTTP method is inferred from function name prefixes:

| Prefix Pattern | HTTP Method | Example |
|---------------|-------------|---------|
| `get_*`, `fetch_*`, `list_*`, `find_*` | GET | `list_active_sessions/0` |
| `create_*`, `add_*`, `insert_*` | POST | `create_session/1` |
| `update_*`, `set_*`, `modify_*` | PUT | `update_session_state/2` |
| `delete_*`, `remove_*`, `drop_*` | DELETE | `terminate_session/2` |
| _(default)_ | POST | `execute_in_session/2` |

---

## Dependencies

```elixir
# mix.exs
defp deps do
  [
    # Phoenix and HTTP
    {:phoenix, "~> 1.7"},
    {:bandit, "~> 1.5"},
    {:jason, "~> 1.4"},
    {:cors_plug, "~> 3.0"},

    # OpenAPI
    {:open_api_spex, "~> 3.18"},

    # Umbrella dependencies
    {:prismatic_auth, in_umbrella: true},
    {:prismatic_telemetry, in_umbrella: true}
  ]
end
```

### Runtime Dependencies (auto-discovered)

Any `prismatic_*` application loaded at runtime will have its facade modules auto-discovered. No compile-time dependency required on target modules.

---

## Application Structure

```
apps/prismatic_api/
|-- lib/
|   |-- prismatic_api/
|   |   |-- application.ex              # OTP Application with supervision tree
|   |   |-- scanner.ex                  # Module discovery engine
|   |   |-- registry.ex                 # GenServer endpoint registry (ETS-backed)
|   |   |-- module_filter.ex            # Module inclusion/exclusion rules
|   |   |-- function_filter.ex          # Function inclusion/exclusion rules
|   |   |-- type_mapper.ex              # Elixir @spec -> OpenAPI schema conversion
|   |   |-- spec.ex                     # OpenAPI 3.0 spec builder
|   |   |-- dispatcher.ex               # Parameter extraction and function invocation
|   |   |-- response_encoder.ex         # Result wrapping and HTTP status mapping
|   |   |-- telemetry.ex                # Telemetry event definitions
|   |   |-- health.ex                   # Health check implementation
|   |   `-- config.ex                   # Runtime configuration
|   |-- prismatic_api_web/
|   |   |-- endpoint.ex                 # Phoenix Endpoint (port 4004)
|   |   |-- router.ex                   # Route definitions
|   |   |-- controllers/
|   |   |   |-- dispatch_controller.ex  # Generic dispatch controller
|   |   |   |-- health_controller.ex    # Health and status endpoints
|   |   |   `-- spec_controller.ex      # OpenAPI spec serving
|   |   |-- plugs/
|   |   |   |-- auth_plug.ex            # Authentication (delegates to prismatic_auth)
|   |   |   |-- request_validator.ex    # OpenApiSpex request validation
|   |   |   `-- telemetry_plug.ex       # Request telemetry emission
|   |   `-- views/
|   |       |-- error_json.ex           # Error response formatting
|   |       `-- dispatch_json.ex        # Success response formatting
|   `-- prismatic_api.ex                # Public facade module
|-- test/
|   |-- unit/
|   |   |-- scanner_test.exs            # Module discovery tests
|   |   |-- registry_test.exs           # Registry operations tests
|   |   |-- module_filter_test.exs      # Module filtering tests
|   |   |-- function_filter_test.exs    # Function filtering tests
|   |   |-- type_mapper_test.exs        # Type conversion tests
|   |   |-- spec_test.exs               # OpenAPI spec generation tests
|   |   |-- dispatcher_test.exs         # Dispatch logic tests
|   |   `-- response_encoder_test.exs   # Response encoding tests
|   |-- integration/
|   |   |-- discovery_test.exs          # Full scan integration test
|   |   |-- dispatch_test.exs           # End-to-end dispatch test
|   |   `-- openapi_spec_test.exs       # Spec validity integration test
|   |-- property/
|   |   |-- type_mapper_property_test.exs  # Property-based type mapping
|   |   `-- dispatch_property_test.exs     # Property-based dispatch
|   `-- support/
|       |-- conn_case.ex                # Test connection setup
|       `-- test_modules.ex             # Mock facade modules for testing
|-- config/
|   |-- config.exs                      # Base configuration
|   |-- dev.exs                         # Development (port 4004)
|   |-- test.exs                        # Test configuration
|   `-- runtime.exs                     # Runtime/production config
`-- mix.exs                             # Application definition
```

---

## Supervision Tree

```elixir
PrismaticApi.Application
|-- PrismaticApi.Registry           # GenServer: endpoint lookup table
|-- PrismaticApi.Telemetry          # Telemetry event attachment
`-- PrismaticApiWeb.Endpoint        # Phoenix Endpoint (port 4004)
```

The `Registry` GenServer starts first, performs the initial module scan, and populates its ETS table before the Endpoint begins accepting requests. This ensures all endpoints are available from the first request.

---

## Configuration

### Development

```elixir
# config/dev.exs
config :prismatic_api, PrismaticApiWeb.Endpoint,
  http: [port: 4004],
  debug_errors: true,
  code_reloader: true,
  check_origin: false

config :prismatic_api,
  auto_scan_on_start: true,
  rescan_interval_ms: :disabled,  # Manual rescan only in dev
  swagger_ui_enabled: true
```

### Production

```elixir
# config/runtime.exs
config :prismatic_api, PrismaticApiWeb.Endpoint,
  url: [host: System.get_env("API_HOST", "localhost"), port: 443],
  http: [port: String.to_integer(System.get_env("API_PORT", "4004"))],
  secret_key_base: System.fetch_env!("API_SECRET_KEY_BASE")

config :prismatic_api,
  auto_scan_on_start: true,
  rescan_interval_ms: 300_000,  # Rescan every 5 minutes in prod
  swagger_ui_enabled: System.get_env("SWAGGER_UI", "false") == "true"
```

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `API_PORT` | `4004` | HTTP listen port |
| `API_HOST` | `localhost` | Public hostname |
| `API_SECRET_KEY_BASE` | _(required in prod)_ | Phoenix secret key |
| `SWAGGER_UI` | `false` | Enable Swagger UI in production |
| `API_CORS_ORIGINS` | `*` | Allowed CORS origins |
| `API_RATE_LIMIT` | `100` | Requests per minute per client |

---

## Testing

### Running Tests

```bash
# All tests
mix test apps/prismatic_api/test/

# Unit tests only
mix test apps/prismatic_api/test/unit/

# Integration tests
mix test apps/prismatic_api/test/integration/

# Property-based tests
mix test apps/prismatic_api/test/property/

# With coverage
mix test apps/prismatic_api/test/ --cover
```

### Test Strategy

| Layer | Focus | Tools |
|-------|-------|-------|
| **Unit** | Individual component logic | ExUnit, Mox |
| **Integration** | Full scan-to-dispatch flow | ExUnit, Phoenix.ConnTest |
| **Property** | Type mapping correctness | StreamData |
| **Contract** | OpenAPI spec conformance | OpenApiSpex.TestAssertions |

### Key Test Scenarios

```elixir
# Scanner discovers modules correctly
test "discovers PrismaticLabs as facade module"
test "excludes PrismaticLabs.Executors.PlaybookExecutor as internal"
test "excludes modules with @moduledoc false"

# TypeMapper converts types correctly
test "maps String.t() to {type: string}"
test "maps {:ok, map()} | {:error, atom()} to response envelope"
test "maps list(integer()) to {type: array, items: {type: integer}}"

# DispatchController routes correctly
test "POST /api/v1/prismatic_labs/create_session dispatches to PrismaticLabs.create_session/1"
test "returns 404 for unknown module"
test "returns 422 for invalid parameters"

# OpenAPI spec is valid
test "generated spec passes OpenAPI 3.0 validation"
test "all paths have operationId"
test "all schemas reference valid types"
```

---

## Integration with Prismatic Labs

`prismatic_labs` is a primary integration target, exposing its session management and code execution APIs through the auto-discovered REST interface.

### Auto-Discovered Endpoints from PrismaticLabs

| HTTP | Path | Function | Description |
|------|------|----------|-------------|
| POST | `/api/v1/prismatic_labs/create_session` | `create_session/1` | Create lab session |
| GET | `/api/v1/prismatic_labs/get_session` | `get_session/1` | Get session info |
| GET | `/api/v1/prismatic_labs/list_active_sessions` | `list_active_sessions/0` | List active sessions |
| PUT | `/api/v1/prismatic_labs/update_session_state` | `update_session_state/2` | Update session state |
| DELETE | `/api/v1/prismatic_labs/terminate_session` | `terminate_session/2` | Terminate session |
| POST | `/api/v1/prismatic_labs/execute_in_session` | `execute_in_session/2` | Execute code in sandbox |
| GET | `/api/v1/prismatic_labs/get_resource_usage` | `get_resource_usage/1` | Check resource usage |
| GET | `/api/v1/prismatic_labs/get_system_metrics` | `get_system_metrics/0` | System-wide metrics |
| GET | `/api/v1/prismatic_labs/supported_lab_types` | `supported_lab_types/0` | List lab types |

---

## Performance Characteristics

### Benchmarks (Target)

| Operation | Target | Notes |
|-----------|--------|-------|
| Full Module Scan | <2s | All prismatic_* applications |
| Registry Lookup | <1ms | ETS concurrent read |
| Dispatch Overhead | <5ms | Parameter extraction + coercion + apply |
| Spec Generation | <500ms | Full OpenAPI JSON |
| Health Check | <50ms | Registry stats query |

### Scalability

- **Concurrent Requests**: Limited only by BEAM scheduler capacity
- **Registry Size**: ETS table, O(1) lookup regardless of endpoint count
- **Scan Cost**: Linear in number of modules, but runs only at startup or on demand
- **Memory**: ~1KB per registry entry, negligible for hundreds of endpoints

### Telemetry Events

```elixir
# Request lifecycle
[:prismatic_api, :request, :start]     # Request received
[:prismatic_api, :request, :stop]      # Response sent (includes duration)
[:prismatic_api, :request, :exception] # Unhandled exception

# Registry operations
[:prismatic_api, :registry, :scan]     # Module scan completed
[:prismatic_api, :registry, :lookup]   # Endpoint lookup

# Dispatch
[:prismatic_api, :dispatch, :call]     # Target function invoked
[:prismatic_api, :dispatch, :error]    # Dispatch error
```

---

## Security

### Authentication

Authentication is inherited from `prismatic_auth` via shared Plug pipeline:
- Bearer token authentication
- API key authentication
- Session-based authentication (for Swagger UI)

### Authorization

- Role-based access control inherited from platform RBAC
- Admin-only endpoints (rescan, config) require elevated privileges
- Per-module access control configurable via endpoint metadata

### Request Validation

- All request bodies validated against OpenAPI schemas before dispatch
- Parameter types coerced and validated against `@spec` definitions
- Malformed requests rejected with 422 and detailed error messages

### Rate Limiting

- Configurable per-client rate limiting
- Default: 100 requests/minute per API key
- Customizable per-endpoint via configuration

---

## Troubleshooting

### Module Not Discovered

```elixir
# Check if module is loaded
Code.ensure_loaded?(PrismaticNewModule)

# Check if module passes filter
PrismaticApi.ModuleFilter.facade?(PrismaticNewModule)

# Common causes:
# - Missing @moduledoc
# - No @spec on public functions
# - Module not in a prismatic_* application
```

### Type Mapping Failure

```elixir
# Check if @spec is parseable
Code.Typespec.fetch_specs(PrismaticNewModule)

# Common causes:
# - Complex custom types without resolution
# - Recursive types without base case
# - Opaque types that cannot be resolved
```

### Dispatch Error

```elixir
# Verify registry entry
PrismaticApi.Registry.lookup("prismatic_new_module", "my_function")

# Common causes:
# - Parameter count mismatch (arity)
# - Parameter type coercion failure
# - Target function raises an exception
```

---

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Platform overview
- **[Prismatic Labs](../prismatic_labs/CLAUDE.md)** - Primary integration target
- **[Prismatic Auth](../prismatic_auth/CLAUDE.md)** - Authentication layer
- **[Prismatic Web](../prismatic_web/CLAUDE.md)** - Web interface (port 4000)
- **[AIAD Agent](../../.aiad/agents/prismatic-api-introspector.agent.md)** - Agent definition
- **[AIAD Command](../../.aiad/commands/prismatic-api.cmd.md)** - Command definition

---

**Built with precision. Zero configuration. Code declares itself.**

*Version 1.0.0 | 2026-01-31*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
