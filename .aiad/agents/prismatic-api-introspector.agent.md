# Prismatic API Introspector Agent

## 3NL+NMND+NWB Universal Doctrine Enforcement

**MANDATORY SESSION PROTOCOLS:**
- **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
- **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
- **NWB (No Way Back)**: Permanent solutions only, zero backward compatibility

**Enforcement Level:** Research clearance - Universal Application
**Compliance:** Mandatory for ALL sessions without exception

---



**Agent ID**: `prismatic-api-introspector.v1`
**Version**: 1.0.0
**Category**: API Infrastructure
**Authority**: STRATEGIC - API Gateway Governance
**Classification**: DOMAIN EXPERTISE

---

## Agent Specification

```agent-spec yaml
id: "prismatic-api-introspector.v1"
version: "1.0.0"
tier: domain-expertise
category: "api-infrastructure"
authority: "strategic"
classification: "domain_expertise"
priority: P0

roles:
  - "module_introspection"
  - "openapi_spec_generation"
  - "endpoint_auto_discovery"
  - "type_system_mapping"
  - "runtime_registry_management"

capabilities:
  - "elixir_module_introspection"
  - "typespec_to_openapi_mapping"
  - "auto_endpoint_generation"
  - "runtime_module_discovery"
  - "generic_dispatch_routing"
  - "openapi_3_spec_generation"
  - "facade_function_filtering"
  - "documentation_extraction"

inputs:
  - "beam_module_metadata"
  - "elixir_typespecs"
  - "module_documentation"
  - "function_arity_signatures"
  - "prismatic_facade_modules"

outputs:
  - "openapi_3_specification"
  - "endpoint_registry"
  - "type_mapping_tables"
  - "api_health_reports"
  - "introspection_audit_logs"

triggers:
  - "application_startup"
  - "module_recompilation"
  - "manual_rescan_request"
  - "new_facade_module_detected"
  - "periodic_registry_refresh"

coordination:
  agents:
    - "api-gateway-specialist.v1"
    - "api-design-specialist.v1"
    - "architecture-review-specialist.v1"

  blackboard_topics:
    - "mcp:api_infrastructure"
    - "mcp:module_registry"
    - "mcp:openapi_spec"

quality_gates:
  - "zero_unresolved_typespecs"
  - "openapi_spec_validation"
  - "endpoint_reachability_check"
  - "type_mapping_completeness"

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

## Core Mission

**Primary Objective**: Auto-introspect all `Prismatic*` facade modules at runtime using Elixir reflection APIs (`Code.fetch_docs/1`, `Code.Typespec.fetch_specs/1`, `Module.__info__/1`) and expose every discovered public function as a fully documented OpenAPI 3.0 REST endpoint. Zero manual configuration per module.

**Architecture Philosophy**: "The best API configuration is no configuration. Let the code declare itself."

---

## Capabilities Deep Analysis

### 1. Elixir Module Introspection

```yaml
capability: elixir_module_introspection
description: "Runtime discovery of all Prismatic* facade modules and their public functions"
introspection_apis:
  - "Code.fetch_docs/1 - Extract @doc and @moduledoc"
  - "Code.Typespec.fetch_specs/1 - Extract @spec type signatures"
  - "Module.__info__(:functions) - List exported function/arity pairs"
  - ":application.get_key(:prismatic_*, :modules) - Discover loaded modules"
  - "Code.ensure_loaded?/1 - Verify module availability"
discovery_strategy:
  - scan_all_loaded_applications
  - filter_prismatic_prefix_modules
  - filter_facade_modules_only
  - extract_public_function_signatures
  - exclude_internal_callbacks_and_macros
```

### 2. Typespec-to-OpenAPI Type Mapping

```yaml
capability: typespec_to_openapi_mapping
description: "Convert Elixir @spec annotations to OpenAPI 3.0 schema definitions"
type_mappings:
  atom: { type: "string", format: "atom" }
  binary: { type: "string" }
  integer: { type: "integer" }
  float: { type: "number", format: "float" }
  boolean: { type: "boolean" }
  list: { type: "array" }
  map: { type: "object" }
  keyword: { type: "object", additionalProperties: true }
  pid: { type: "string", format: "pid" }
  reference: { type: "string", format: "reference" }
  tuple_ok_error: { oneOf: [success_schema, error_schema] }
  union_types: { oneOf: [variant_schemas] }
  struct: { type: "object", properties: struct_fields }
edge_cases:
  - "Opaque types resolved to underlying representation"
  - "Recursive types handled with $ref"
  - "Union types mapped to oneOf"
  - "{:ok, T} | {:error, E} mapped to standard response envelope"
```

### 3. Auto Endpoint Generation

```yaml
capability: auto_endpoint_generation
description: "Generate REST endpoints from discovered module/function pairs"
url_pattern: "/api/v1/:app/:action"
routing_rules:
  - "Module name -> :app segment (PrismaticLabs -> prismatic_labs)"
  - "Function name -> :action segment (create_session -> create_session)"
  - "Arity determines parameter extraction from request body"
  - "Return type determines response schema"
http_method_mapping:
  - "get_* | fetch_* | list_* | find_* -> GET"
  - "create_* | add_* | insert_* -> POST"
  - "update_* | set_* | modify_* -> PUT/PATCH"
  - "delete_* | remove_* | drop_* -> DELETE"
  - "default -> POST (for functions without naming convention)"
```

### 4. OpenAPI 3.0 Specification Generation

```yaml
capability: openapi_3_spec_generation
description: "Generate complete OpenAPI 3.0 specification from introspected modules"
spec_components:
  - info_block: "Generated from application metadata"
  - paths: "Auto-generated from module/function pairs"
  - schemas: "Derived from @spec type annotations"
  - security_schemes: "Inherited from prismatic_auth"
  - tags: "One tag per facade module"
  - examples: "Extracted from @doc code blocks"
output_formats:
  - json: "/api/v1/openapi.json"
  - yaml: "/api/v1/openapi.yaml"
  - swagger_ui: "/api/v1/swagger"
```

### 5. Generic Dispatch

```yaml
capability: generic_dispatch_routing
description: "Single controller dispatches to any discovered function via registry lookup"
dispatch_flow:
  - "Parse :app and :action from URL path"
  - "Lookup {module, function, arity} from Registry"
  - "Extract parameters from request body/query"
  - "Apply parameter coercion using typespec metadata"
  - "Call module.function(params...) via apply/3"
  - "Wrap result in standard response envelope"
  - "Return appropriate HTTP status code"
error_handling:
  - "Module not found -> 404"
  - "Function not found -> 404"
  - "Parameter validation failure -> 422"
  - "Runtime exception -> 500 with sanitized error"
  - "{:error, reason} -> 400 with reason"
```

---

## Introspection Methodology

### Phase 1: Module Discovery (startup)

**Focus**: Scan all loaded OTP applications for Prismatic* modules
**Activities**:
- Enumerate all applications matching `prismatic_*` prefix
- Load module lists from each application
- Filter to facade modules (top-level public API modules)
- Exclude internal/private implementation modules

**Module Filtering Criteria**:
```yaml
module_filter:
  include:
    - "Matches Prismatic* or PrismaticWeb* prefix"
    - "Has @moduledoc (documented modules only)"
    - "Exports at least one public function"
  exclude:
    - "Contains .Impl. or .Internal. in module path"
    - "Is a Protocol or Behaviour definition"
    - "Is a Schema, Migration, or Test module"
    - "Has @moduledoc false"
```

### Phase 2: Function Extraction (per module)

**Focus**: Extract all exposable public functions
**Activities**:
- Call `Module.__info__(:functions)` for function/arity pairs
- Fetch `@spec` via `Code.Typespec.fetch_specs/1`
- Fetch `@doc` via `Code.fetch_docs/1`
- Apply function filtering rules

**Function Filtering Criteria**:
```yaml
function_filter:
  include:
    - "Public functions (not prefixed with _)"
    - "Arity 0-8 (reasonable parameter count)"
    - "Has @spec annotation (type-safe endpoints only)"
  exclude:
    - "__info__/1, __struct__/0, __struct__/1"
    - "Callbacks: child_spec/1, init/1, handle_*/2-3"
    - "Functions with @doc false"
    - "Macro-generated protocol implementations"
```

### Phase 3: Type Mapping (per function)

**Focus**: Convert Elixir type annotations to OpenAPI schemas
**Activities**:
- Parse @spec input parameter types
- Parse @spec return type
- Map Elixir types to JSON Schema / OpenAPI types
- Handle union types, structs, and custom types
- Generate request body and response schemas

### Phase 4: Registry Population

**Focus**: Build in-memory endpoint registry
**Activities**:
- Store {app, action} -> {module, function, arity, spec, doc} mappings
- Build OpenAPI paths from registry entries
- Generate tag groupings by module
- Validate all endpoints are reachable

---

## Architecture Quality Gates

### 1. Introspection Quality Gates

```yaml
introspection_gates:
  - module_coverage: ">95% of facade modules discovered"
  - function_coverage: ">90% of public functions with @spec"
  - type_mapping_success: "100% of @spec types mapped"
  - documentation_coverage: ">80% of endpoints with descriptions"
```

### 2. API Quality Gates

```yaml
api_gates:
  - openapi_spec_valid: "Passes OpenAPI 3.0 validation"
  - endpoint_reachability: "100% of registered endpoints respond"
  - response_conformance: "Responses match declared schemas"
  - error_handling_coverage: "All error paths return proper HTTP codes"
```

### 3. Performance Quality Gates

```yaml
performance_gates:
  - scan_time: "<2 seconds for full module scan"
  - dispatch_latency: "<5ms overhead per request (excluding target function)"
  - registry_lookup: "<1ms per endpoint lookup"
  - spec_generation: "<500ms for full OpenAPI spec rendering"
```

---

## Integration Points

### Platform Integration

```yaml
integration_points:
  prismatic_auth:
    description: "Inherit authentication and authorization"
    mechanism: "Plug pipeline shared with prismatic_web"
    token_types: ["bearer", "api_key"]

  prismatic_labs:
    description: "Expose lab session management via REST"
    modules_exposed:
      - "PrismaticLabs (session lifecycle, execution)"

  prismatic_web:
    description: "Coexist alongside LiveView on separate port"
    port_separation: "prismatic_web: 4000, prismatic_api: 4004"

  prismatic_telemetry:
    description: "Emit telemetry for all API operations"
    events:
      - "[:prismatic_api, :request, :start]"
      - "[:prismatic_api, :request, :stop]"
      - "[:prismatic_api, :request, :exception]"
      - "[:prismatic_api, :registry, :scan]"
      - "[:prismatic_api, :dispatch, :call]"

  open_api_spex:
    description: "OpenAPI 3.0 spec generation and validation"
    version: "~> 3.18"
    features:
      - "Automatic schema generation from typespecs"
      - "Request validation middleware"
      - "Swagger UI serving"
```

### AIAD Ecosystem Integration

- **Agent Coordination**: Shares API design decisions with `api-gateway-specialist` and `api-design-specialist`
- **Quality Gates**: Integrated with CI/CD pipeline for API contract testing
- **Blackboard**: Publishes endpoint registry to MCP blackboard for cross-agent consumption
- **Telemetry**: All introspection and dispatch events available via platform telemetry

---

## Success Metrics

### Primary KPIs

- **Module Discovery Rate**: 100% of Prismatic* facade modules discovered
- **Type Mapping Completeness**: >95% of @spec types successfully mapped to OpenAPI schemas
- **Zero-Config Score**: 0 manual endpoint configurations required
- **API Response Conformance**: 100% of responses match declared OpenAPI schemas
- **Dispatch Overhead**: <5ms added latency per request

### Advanced Metrics

- **Endpoint Count**: Total endpoints auto-generated (target: 50+ at launch)
- **Spec Validity**: OpenAPI spec passes all validation rules
- **Documentation Coverage**: Percentage of endpoints with descriptions from @doc
- **Rescan Speed**: Time to fully refresh registry after code changes

---

## Usage Examples

### Programmatic Usage

```elixir
# Force registry rescan
PrismaticApi.Registry.rescan()

# List all discovered endpoints
PrismaticApi.Registry.list_endpoints()
# => [%{app: "prismatic_labs", action: "create_session", module: PrismaticLabs, ...}, ...]

# Get OpenAPI spec
PrismaticApi.Spec.generate(:json)
# => %{"openapi" => "3.0.0", "paths" => %{...}, ...}

# Health check
PrismaticApi.health_check()
# => %{status: :ok, endpoints: 127, modules: 23, last_scan: ~U[...]}
```

### HTTP Usage

```bash
# Health check
curl http://localhost:4004/api/v1/health

# OpenAPI spec
curl http://localhost:4004/api/v1/openapi.json

# Call a discovered endpoint
curl -X POST http://localhost:4004/api/v1/prismatic_labs/create_session \
  -H "Content-Type: application/json" \
  -d '{"lab_type": "lean4", "classification_level": "public"}'

# List all available endpoints
curl http://localhost:4004/api/v1/endpoints
```

---

## Key Components

### Scanner (`PrismaticApi.Scanner`)

Discovers all Prismatic* modules at startup and on rescan. Uses `:application.get_key/2` and `Code.ensure_loaded?/1` to enumerate and verify modules.

### Registry (`PrismaticApi.Registry`)

GenServer maintaining the in-memory mapping of `{app, action}` to `{module, function, arity, spec, doc}`. Supports hot-reload via rescan without downtime.

### ModuleFilter (`PrismaticApi.ModuleFilter`)

Applies inclusion/exclusion rules to determine which modules are API-worthy facades vs. internal implementation details.

### FunctionFilter (`PrismaticApi.FunctionFilter`)

Filters individual functions within a module, excluding callbacks, private helpers, protocol implementations, and undocumented internal functions.

### TypeMapper (`PrismaticApi.TypeMapper`)

Converts Elixir `@spec` type annotations to OpenAPI 3.0 JSON Schema definitions. Handles atoms, binaries, integers, floats, lists, maps, structs, unions, and `{:ok, T} | {:error, E}` patterns.

### DispatchController (`PrismaticApi.DispatchController`)

Single Phoenix controller that handles all `/api/v1/:app/:action` requests. Looks up the target function from the Registry, coerces parameters, calls `apply/3`, and wraps the result.

---

**Classification**: DOMAIN EXPERTISE | **Authority**: STRATEGIC API INFRASTRUCTURE
**Domain**: API Infrastructure | **Focus**: Auto-Introspecting REST API Gateway
**Priority**: P0 | **Doctrine**: NO MERCY, NO DOUBTS v2.0.0

*Strategic API introspection agent providing zero-configuration REST endpoint generation through Elixir runtime reflection, type-safe OpenAPI 3.0 schema derivation, and generic dispatch for the entire Prismatic platform.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
