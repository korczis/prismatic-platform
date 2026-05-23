# MCP Tool Type System Design

**Document Version**: 1.0.0
**Created**: 2026-05-23
**Platform**: Prismatic Platform v19.2.0
**Scope**: Comprehensive type safety for MCP tool surface

---

## Executive Summary

Návrh robustního typového systému pro MCP nástroje s komprehenzivní schema validací a bezpečností. Systém poskytuje bezpečnost bez obětování flexibility pro operační nástroje.

### Key Requirements Addressed

- ✅ JSON Schema pro všechny tool input/output
- ✅ Elixir typespecs pro interní API
- ✅ Runtime validace s jasnými error zprávami
- ✅ Tool parameter coercion a defaults
- ✅ Response envelope typing
- ✅ Error type taxonomy

---

## Current State Analysis

### Existing Type Architecture

Analyzovaná stávající architektura v `apps/prismatic_mcp/`:

#### 1. Tool Specification (`Prismatic.MCP.ToolSpec`)

**Strengths**:
- Centralized tool metadata structure
- JSON Schema integration
- OpenAPI schema conversion
- Authorization and audit classification

**Weaknesses**:
- Limited runtime type checking
- No parameter coercion framework
- Basic error normalization
- Missing schema evolution strategy

#### 2. Execution Layer (`Prismatic.MCP.Executor`)

**Strengths**:
- Unified execution pipeline
- Structured result envelopes
- Comprehensive audit trail
- Timeout and authorization checks

**Weaknesses**:
- Basic JSON schema validation only
- Limited error taxonomy (7 codes)
- No parameter defaults application
- Simple error normalization

#### 3. Cooperation Framework (`PrismaticMcp.Cooperation.ToolContract`)

**Strengths**:
- Anti-hallucination validation
- Structured schema definitions
- Enum constraint support
- Tool contract registry

**Weaknesses**:
- Limited to 3 cooperation tools
- Basic type validation only
- No complex type coercion
- Static schema definitions

### Error Taxonomy Analysis

**Current error codes identified**:
```
TOOL_NOT_FOUND, DANGEROUS_TOOL_BLOCKED, INSUFFICIENT_SCOPE,
INVALID_INPUT, SCHEMA_VALIDATION_FAILED, TOOL_ERROR,
TIMEOUT, TOOL_CRASH, DRY_RUN
```

**Current validation patterns**:
- Binary schema validation (pass/fail)
- Simple type checking (:string, :integer, :boolean, :map)
- Basic constraint validation (max_length, min, max, enum)
- Limited error context

---

## Proposed Type System Architecture

### 1. Schema Registry & Management

#### Enhanced Schema Registry
```elixir
defmodule Prismatic.MCP.SchemaRegistry do
  @moduledoc """
  Centralized schema registry with versioning and evolution support.
  """

  @type schema_version :: String.t()  # "1.0.0"
  @type schema_id :: String.t()       # "tool.platform.describe"
  
  @type schema_definition :: %{
    id: schema_id(),
    version: schema_version(),
    json_schema: map(),
    elixir_types: keyword(),
    coercion_rules: keyword(),
    defaults: map(),
    backward_compatible: [schema_version()],
    deprecation_warnings: [String.t()]
  }

  @spec register_schema(schema_definition()) :: :ok | {:error, term()}
  def register_schema(definition)
  
  @spec get_schema(schema_id(), schema_version() | :latest) :: 
    {:ok, schema_definition()} | {:error, :not_found}
  def get_schema(id, version)
  
  @spec validate_evolution(schema_id(), schema_definition()) :: 
    :ok | {:error, :breaking_change, [String.t()]}
  def validate_evolution(id, new_definition)
end
```

#### Schema Definition DSL
```elixir
defmodule Prismatic.MCP.Schema do
  @moduledoc """
  DSL for defining robust tool schemas with type safety.
  """
  
  defmacro defschema(name, opts \\ [], do: block) do
    # Generate schema definition with type safety
  end
  
  # Example usage:
  defschema "platform.describe", version: "1.1.0" do
    field :format, :string, default: "json", enum: ["json", "yaml", "pretty"]
    field :include_metrics, :boolean, default: false
    field :verbose, :boolean, default: false, coerce: [:string, :integer]
  end
end
```

### 2. Parameter Validation Framework

#### Type-Safe Parameter Handler
```elixir
defmodule Prismatic.MCP.ParameterProcessor do
  @moduledoc """
  Advanced parameter processing with coercion, defaults, and validation.
  """

  @type processing_result :: {:ok, map()} | {:error, validation_errors()}
  
  @type validation_error :: %{
    field: String.t(),
    code: error_code(),
    message: String.t(),
    value: term(),
    expected: term(),
    context: map()
  }
  
  @type error_code :: 
    :missing_required | :type_mismatch | :constraint_violation |
    :coercion_failed | :enum_violation | :format_invalid |
    :dependency_violation | :custom_validation_failed

  @spec process_parameters(String.t(), map(), keyword()) :: processing_result()
  def process_parameters(tool_name, raw_params, opts \\ [])
  
  @spec apply_coercion(term(), atom(), keyword()) :: {:ok, term()} | {:error, term()}
  def apply_coercion(value, target_type, rules \\ [])
  
  @spec validate_field(term(), map(), String.t()) :: :ok | {:error, [validation_error()]}
  def validate_field(value, field_schema, field_name)
end
```

#### Coercion Rules Engine
```elixir
defmodule Prismatic.MCP.CoercionEngine do
  @moduledoc """
  Flexible type coercion with safety guarantees.
  """

  # String coercions
  @spec coerce_string(term()) :: {:ok, String.t()} | {:error, :coercion_failed}
  def coerce_string(value)
  
  # Boolean coercions  
  @spec coerce_boolean(term()) :: {:ok, boolean()} | {:error, :coercion_failed}
  def coerce_boolean(value)
  
  # Numeric coercions
  @spec coerce_integer(term()) :: {:ok, integer()} | {:error, :coercion_failed}
  def coerce_integer(value)
  
  # List coercions
  @spec coerce_list(term(), atom()) :: {:ok, [term()]} | {:error, :coercion_failed}
  def coerce_list(value, element_type)
  
  # Map coercions
  @spec coerce_map(term()) :: {:ok, map()} | {:error, :coercion_failed}  
  def coerce_map(value)
end
```

### 3. Response Envelope System

#### Enhanced Result Envelope
```elixir
defmodule Prismatic.MCP.ResultEnvelope do
  @moduledoc """
  Type-safe response envelope with comprehensive metadata.
  """

  @type t :: %__MODULE__{
    success: boolean(),
    tool: String.t(),
    version: String.t(),
    data: map() | nil,
    errors: [validation_error()],
    warnings: [validation_warning()], 
    metadata: envelope_metadata(),
    audit_trail: audit_entry()
  }
  
  @type envelope_metadata :: %{
    audit_id: String.t(),
    duration_ms: non_neg_integer(),
    timestamp: DateTime.t(),
    schema_version: String.t(),
    runtime_context: runtime_context()
  }
  
  @type runtime_context :: %{
    node: String.t(),
    environment: String.t(),
    process_id: String.t(),
    memory_usage_kb: non_neg_integer(),
    cpu_time_ms: non_neg_integer()
  }

  @spec new(atom(), String.t(), term(), keyword()) :: t()
  def new(status, tool_name, data_or_error, opts \\ [])
  
  @spec validate_envelope(t()) :: :ok | {:error, [validation_error()]}
  def validate_envelope(envelope)
end
```

### 4. Comprehensive Error Taxonomy

#### Structured Error System
```elixir
defmodule Prismatic.MCP.ErrorTaxonomy do
  @moduledoc """
  Comprehensive error classification and handling system.
  """

  @type error_category :: 
    :validation | :authorization | :execution | :timeout | 
    :resource | :configuration | :network | :internal

  @type error_severity :: :info | :warning | :error | :critical

  @type structured_error :: %{
    code: String.t(),
    category: error_category(),
    severity: error_severity(), 
    message: String.t(),
    details: map(),
    context: error_context(),
    recovery: recovery_suggestion() | nil,
    related_errors: [String.t()]
  }
  
  @type error_context :: %{
    tool: String.t(),
    parameters: map(),
    timestamp: DateTime.t(),
    stack_trace: [String.t()] | nil,
    user_session: String.t() | nil
  }
  
  @type recovery_suggestion :: %{
    action: String.t(),
    description: String.t(),
    automated: boolean()
  }

  # Error code definitions
  @validation_errors %{
    "SCHEMA_PARSE_ERROR" => %{category: :validation, severity: :error},
    "REQUIRED_FIELD_MISSING" => %{category: :validation, severity: :error},
    "TYPE_MISMATCH" => %{category: :validation, severity: :error},
    "CONSTRAINT_VIOLATION" => %{category: :validation, severity: :error},
    "ENUM_VALUE_INVALID" => %{category: :validation, severity: :error},
    "FORMAT_VALIDATION_FAILED" => %{category: :validation, severity: :error},
    "COERCION_IMPOSSIBLE" => %{category: :validation, severity: :warning}
  }
  
  @authorization_errors %{
    "TOOL_NOT_FOUND" => %{category: :authorization, severity: :error},
    "ACCESS_DENIED" => %{category: :authorization, severity: :error},
    "INSUFFICIENT_SCOPE" => %{category: :authorization, severity: :error},
    "DANGEROUS_TOOL_BLOCKED" => %{category: :authorization, severity: :warning}
  }
  
  @execution_errors %{
    "TOOL_EXECUTION_FAILED" => %{category: :execution, severity: :error},
    "HANDLER_CRASH" => %{category: :execution, severity: :critical},
    "TIMEOUT_EXCEEDED" => %{category: :timeout, severity: :error},
    "RESOURCE_EXHAUSTED" => %{category: :resource, severity: :critical},
    "DEPENDENCY_UNAVAILABLE" => %{category: :resource, severity: :error}
  }

  @spec build_error(String.t(), String.t(), map(), keyword()) :: structured_error()
  def build_error(code, message, details, opts \\ [])
  
  @spec suggest_recovery(structured_error()) :: recovery_suggestion() | nil
  def suggest_recovery(error)
end
```

### 5. Type Safety Verification

#### Compile-Time Verification
```elixir
defmodule Prismatic.MCP.TypeChecker do
  @moduledoc """
  Compile-time type checking for tool definitions.
  """

  defmacro verify_tool_types(tool_module) do
    # Verify at compile time that all tools have proper types
  end
  
  @spec analyze_schema_consistency() :: {:ok, :consistent} | {:error, [String.t()]}
  def analyze_schema_consistency()
  
  @spec verify_backwards_compatibility(String.t(), String.t()) :: 
    :ok | {:error, [String.t()]}
  def verify_backwards_compatibility(tool_name, old_version)
end
```

#### Runtime Type Guards
```elixir
defmodule Prismatic.MCP.TypeGuards do
  @moduledoc """
  Runtime type guards for MCP operations.
  """
  
  defguard is_tool_name(name) when is_binary(name) and byte_size(name) > 0
  defguard is_valid_params(params) when is_map(params)
  defguard is_schema_version(version) when is_binary(version) and 
    version =~ ~r/^\d+\.\d+\.\d+$/
  
  @spec ensure_type_safety!(term(), atom()) :: term() | no_return()
  def ensure_type_safety!(value, expected_type)
end
```

---

## Implementation Strategy

### Phase 1: Foundation (Week 1)
1. **Schema Registry Core**
   - Basic registry structure
   - Schema definition format
   - Version management

2. **Error Taxonomy**
   - Complete error code definitions
   - Structured error building
   - Recovery suggestions

### Phase 2: Parameter Processing (Week 2)
1. **Validation Framework**
   - Enhanced parameter validation
   - Type coercion engine
   - Default value application

2. **Response Envelopes**
   - Enhanced envelope structure
   - Metadata enrichment
   - Validation guarantees

### Phase 3: Integration (Week 3)
1. **Tool Integration**
   - Update existing tools
   - Schema migration
   - Backward compatibility

2. **Testing & Verification**
   - Comprehensive test suite
   - Performance validation
   - Security review

### Phase 4: Advanced Features (Week 4)
1. **Schema Evolution**
   - Breaking change detection
   - Migration strategies
   - Deprecation warnings

2. **Performance Optimization**
   - Caching strategies
   - Validation shortcuts
   - Memory optimization

---

## Invariant Analysis

### Type System Invariants

#### **Encapsulation: 8/10**
- **Strong**: Schema definitions are centralized and immutable
- **Strong**: Parameter processing is isolated from tool execution
- **Weak**: Some legacy tools bypass validation framework
- **Improvement**: Enforce validation path for all tool calls

#### **Invariant Expression: 9/10**
- **Excellent**: JSON Schema + Elixir types express constraints clearly
- **Excellent**: Error codes are self-documenting
- **Strong**: Type signatures enforce parameter shapes
- **Minimal gap**: Complex inter-field validations need custom logic

#### **Invariant Usefulness: 9/10**
- **Excellent**: Prevents JSON injection and tool hallucination
- **Excellent**: Catches type mismatches at parameter boundary  
- **Strong**: Enables safe parameter coercion
- **Strong**: Facilitates debugging with structured errors

#### **Invariant Enforcement: 7/10**
- **Strong**: Schema validation at execution entry point
- **Strong**: Type coercion with fallback to errors
- **Weak**: Some legacy paths skip validation
- **Improvement**: Mandatory validation for all tool calls

### Strengths
1. **Comprehensive Error Context** - Structured errors with recovery suggestions
2. **Flexible Coercion** - Safe type conversion with detailed failure modes
3. **Schema Evolution** - Versioned schemas with compatibility checking
4. **Performance Awareness** - Validation shortcuts for trusted internal calls

### Concerns
1. **Migration Complexity** - Large number of existing tools need updates
2. **Performance Overhead** - Comprehensive validation may impact latency
3. **Schema Complexity** - Advanced features may overwhelm tool authors
4. **Backward Compatibility** - Need graceful degradation for legacy clients

### Recommended Improvements

#### 1. Mandatory Validation Gate
```elixir
# Ensure ALL tool calls pass through validation
defmodule Prismatic.MCP.ValidationGate do
  @moduledoc """
  Mandatory validation checkpoint - no bypass allowed.
  """
  
  def validate_and_execute(tool_name, params, opts) do
    with {:ok, processed} <- ParameterProcessor.process_parameters(tool_name, params),
         {:ok, result} <- Executor.execute_validated(tool_name, processed, opts) do
      {:ok, ResultEnvelope.new(:success, tool_name, result)}
    end
  end
end
```

#### 2. Performance-Optimized Validation
```elixir
# Fast path for internal trusted calls
defmodule Prismatic.MCP.FastPath do
  def execute_trusted(tool_name, validated_params, opts) do
    # Skip validation for pre-validated internal calls
    # Maintain audit trail but reduce latency
  end
end
```

#### 3. Progressive Schema Migration
```elixir
# Gradual migration strategy
defmodule Prismatic.MCP.SchemaMigration do
  def validate_with_fallback(tool_name, params) do
    case validate_with_new_schema(tool_name, params) do
      {:ok, result} -> {:ok, result}
      {:error, _} -> validate_with_legacy_schema(tool_name, params)
    end
  end
end
```

---

## Security Considerations

### Input Sanitization
- **JSON Schema validation** prevents injection attacks
- **Type coercion limits** prevent resource exhaustion
- **Parameter size limits** prevent memory attacks
- **Enum constraints** prevent unexpected values

### Error Information Leakage
- **Structured errors** avoid exposing internal state
- **Sanitized stack traces** remove sensitive paths
- **Context filtering** removes credentials from logs
- **Rate limiting** prevents error-based reconnaissance

### Schema Security
- **Immutable schemas** prevent runtime manipulation
- **Version pinning** prevents downgrade attacks
- **Authority checking** limits schema modification rights
- **Audit trails** track schema changes

---

## Testing Strategy

### Unit Testing
- **Schema validation** comprehensive edge cases
- **Type coercion** all conversion paths
- **Error generation** all error codes
- **Performance** validation overhead benchmarks

### Integration Testing
- **Tool compatibility** existing tool integration
- **Error propagation** end-to-end error flows
- **Schema evolution** migration scenarios
- **Backward compatibility** legacy client support

### Property Testing
- **Schema consistency** generated schemas are valid
- **Type safety** coercion preserves semantics
- **Error completeness** all error paths covered
- **Performance bounds** validation stays within limits

---

## Conclusion

Navržený typový systém poskytuje robustní základ pro MCP tool surface s těmito klíčovými benefity:

1. **Type Safety** - Comprehensive validation at parameter boundary
2. **Developer Experience** - Clear error messages and recovery suggestions  
3. **Maintainability** - Centralized schema management with evolution support
4. **Performance** - Optimized validation paths for different use cases
5. **Security** - Defense against injection and resource exhaustion attacks

Implementace bude postupná s důrazem na zpětnou kompatibilitu a minimální dopad na existující tooling.
