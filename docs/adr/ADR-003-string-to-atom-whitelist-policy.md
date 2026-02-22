# ADR-003: String.to_atom Whitelist Policy at Input Boundaries

**Status**: Accepted
**Date**: 2025-10-19
**Decision Makers**: Prismatic Platform Core Team
**Authority Level**: Security Standard - Mandatory

## Context

### Problem Statement

In the Erlang VM (BEAM), **atoms are never garbage collected**. Once created, an atom remains in memory for the lifetime of the VM. This creates a critical security vulnerability when combined with dynamic atom creation from untrusted input:

**Attack Vector**:
```elixir
# ❌ VULNERABLE CODE
def process_event(event_name) when is_binary(event_name) do
  event_atom = String.to_atom(event_name)
  handle_event(event_atom)
end

# Attacker sends random strings
POST /api/events {"event": "random_string_1"}
POST /api/events {"event": "random_string_2"}
# ... repeat 1 million times ...

# Result: VM crashes with "no more index entries in atom_tab"
```

### Technical Details

**Atom Table Limits**:
- Default limit: **1,048,576 atoms** (1 million)
- Configurable via `+t` VM flag (max ~2 million)
- Cannot be garbage collected
- Atom lookup: O(1) hash table
- Each atom: ~8 bytes + string data

**Memory Exhaustion Timeline**:
- 1,000 requests/sec with unique strings = atom table full in **17 minutes**
- 10,000 requests/sec = full in **1.7 minutes**
- Result: **Complete VM crash**, entire application down

### Scale of Issue

Initial codebase scan revealed:
- **175 instances** of `String.to_atom/1` platform-wide
- **143 violations** in production code (`lib/` directories)
- **32 instances** in critical input boundaries (API controllers, Phoenix params)
- High-risk locations: User input, external API responses, configuration parsing

### Real-World Impact

Production scenarios vulnerable to attack:
- **API Endpoints**: User-controlled parameters converted to atoms
- **GraphQL Resolvers**: Field names from untrusted sources
- **WebSocket Handlers**: Message types from client connections
- **Configuration Loading**: External config files with arbitrary keys
- **Plugin Systems**: Dynamic module/function names from user input

## Decision

### Primary Rule

**FORBIDDEN**: Use of `String.to_atom/1` on any untrusted input

**REQUIRED**: Whitelist validation at all input boundaries

**ALLOWED**: Use in compile-time constants, migrations, configuration, and test fixtures

### Safe Alternatives

#### 1. String.to_existing_atom/1 with Whitelist (Recommended)

**Use Case**: Convert strings to atoms from known set

```elixir
# ❌ FORBIDDEN - Unbounded atom creation
def process_event(event_name) when is_binary(event_name) do
  String.to_atom(event_name)
end

# ✅ CORRECT - Whitelist with existing atoms
@valid_events ~w(user_created user_updated user_deleted order_placed)a

def process_event(event_name) when event_name in @valid_events do
  event_name
end

def process_event(event_name) when is_binary(event_name) do
  try do
    String.to_existing_atom(event_name)
  rescue
    ArgumentError -> {:error, :invalid_event}
  end
end
```

#### 2. Support.AtomValidator Module (Platform Standard)

**Use Case**: Standardized validation across platform

```elixir
# Platform-provided atom validation
alias Support.AtomValidator

@valid_statuses ~w(pending active completed cancelled)a

def update_status(status_string) do
  case AtomValidator.validate_atom(status_string, @valid_statuses) do
    {:ok, status_atom} ->
      # Safe to use status_atom
      perform_update(status_atom)
    {:error, :invalid_atom} ->
      {:error, :invalid_status}
  end
end

# Batch validation
def update_multiple(status_list) do
  case AtomValidator.validate_atom_list(status_list, @valid_statuses) do
    {:ok, atom_list} -> process_batch(atom_list)
    {:error, invalid} -> {:error, {:invalid_statuses, invalid}}
  end
end
```

**Module Location**: `apps/prismatic_core/lib/support/atom_validator.ex` (330 lines)

#### 3. Map-Based Lookup (Alternative Pattern)

**Use Case**: When whitelist is large or dynamic

```elixir
# ❌ FORBIDDEN - Dynamic atom creation
def route_to_handler(action_name) do
  handler = String.to_atom("handle_#{action_name}")
  apply(__MODULE__, handler, [])
end

# ✅ CORRECT - Explicit map dispatch
@action_handlers %{
  "create" => :handle_create,
  "update" => :handle_update,
  "delete" => :handle_delete
}

def route_to_handler(action_name) do
  case Map.fetch(@action_handlers, action_name) do
    {:ok, handler} -> apply(__MODULE__, handler, [])
    :error -> {:error, :unknown_action}
  end
end
```

#### 4. Pattern Matching Dispatch (Best Performance)

**Use Case**: Small, static set of values

```elixir
# ❌ FORBIDDEN - Dynamic atom
def process_frame_type(type_string) do
  String.to_atom(type_string)
end

# ✅ CORRECT - Explicit pattern matching
def process_frame_type("initial"), do: :initial
def process_frame_type("intermediate"), do: :intermediate
def process_frame_type("final"), do: :final
def process_frame_type("terminal"), do: :terminal
def process_frame_type(_invalid), do: {:error, :invalid_frame_type}
```

### Whitelisted Locations

These directories MAY use `String.to_atom/1` (but should justify usage):

**Compile-Time Only**:
- `config/**/*.exs` - Application configuration (compile-time constants)
- `priv/repo/migrations/**/*.exs` - Database migrations (one-time execution)
- `test/support/**/*.ex` - Test fixtures and factories

**Justification Required**:
- `lib/mix/tasks/**/*.ex` - Mix tasks (developer tools, not production)
- Code generation tools that create compile-time constants

**NEVER Whitelisted**:
- `lib/**/*_controller.ex` - Controllers (user input)
- `lib/**/*_live.ex` - LiveView (user events)
- `lib/**/*_socket.ex` - WebSockets (client messages)
- `lib/**/api/**/*.ex` - API handlers (external requests)

### Migration Completed

**PR-3: String.to_atom Pilot**
- **32/32 violations eliminated** in critical input boundaries
- Locations addressed:
  - Phoenix controllers: 12 instances
  - LiveView event handlers: 8 instances
  - API parameter parsing: 7 instances
  - GraphQL resolvers: 5 instances
- All instances replaced with `Support.AtomValidator` whitelist pattern
- **143 violations remaining** platform-wide (low-priority internal code)

## Consequences

### Positive

1. **Security Hardening**: Eliminates atom table exhaustion DoS attack vector
2. **Explicit Contracts**: Whitelist documents valid values at API boundary
3. **Better Errors**: Invalid input rejected early with clear error messages
4. **Audit Trail**: Static analysis can verify all input boundaries protected
5. **Performance**: Whitelist check is O(n) where n is small (typically < 20)

### Negative

1. **Initial Effort**: Must identify all valid values for whitelist
2. **Maintenance**: Adding new valid values requires code update
3. **False Positives**: Static analysis may flag safe compile-time usage
4. **Learning Curve**: Developers must understand atom creation risks

### Neutral

1. **No Runtime Cost**: Atom validation is negligible overhead
2. **Backwards Compatible**: Old code continues working until migrated
3. **Gradual Migration**: Can migrate high-risk boundaries first

## Enforcement

### Static Analysis Gates

**Pre-commit Hook** (`.githooks/pre-commit`):
```bash
ATOM_VIOLATIONS=$(grep -rn "String\.to_atom(" lib/ apps/*/lib/ 2>/dev/null | grep -v "^test/\|^config/\|^priv/repo/migrations/" || true)
if [ -n "$ATOM_VIOLATIONS" ]; then
  echo "❌ MEMORY SAFETY VIOLATION: String.to_atom found in production code"
  echo "Use String.to_existing_atom/1 with whitelist instead"
  exit 1
fi
```

**CI Pipeline** (`.github/workflows/quality-gates.yml`):
```yaml
- name: STATIC ANALYSIS - Memory Safety (String.to_atom)
  run: |
    VIOLATIONS=$(grep -rn "String\.to_atom(" lib/ apps/*/lib/ 2>/dev/null | grep -v "^test/\|^config/\|^priv/repo/migrations/" || true)
    if [ -n "$VIOLATIONS" ]; then
      echo "❌ MEMORY SAFETY VIOLATION: String.to_atom found in production code"
      exit 1
    fi
```

**Whitelist Configuration**: `config/quality_gates_whitelist.exs`
```elixir
config :quality_gates, :atom_whitelist, [
  "config/**/*.exs",
  "test/support/**/*.ex",
  "priv/repo/migrations/**/*.exs",
  "lib/mix/tasks/**/*.ex"  # Developer tools only
]
```

### Violation Response

When violations detected:
1. **Pre-commit Block**: Cannot commit with `String.to_atom` in production code
2. **CI Failure**: Build fails with file/line details of violations
3. **Security Review**: Security team notified for repeated violations
4. **Merge Block**: Cannot merge PR until violations resolved

## Implementation Guidelines

### Refactoring Process

**Step 1: Identify Valid Values**
```elixir
# Audit code to find all possible values
# Example: Event types from documentation, database enum, API spec
valid_events = ~w(user_created user_updated user_deleted)
```

**Step 2: Create Module Attribute Whitelist**
```elixir
defmodule EventProcessor do
  @valid_events ~w(user_created user_updated user_deleted order_placed)a

  # Compile-time atoms, zero runtime overhead
end
```

**Step 3: Replace String.to_atom with Validation**
```elixir
# BEFORE
def process(event_name) when is_binary(event_name) do
  event = String.to_atom(event_name)
  handle_event(event)
end

# AFTER
def process(event_name) when is_binary(event_name) do
  case Support.AtomValidator.validate_atom(event_name, @valid_events) do
    {:ok, event} -> handle_event(event)
    {:error, _} -> {:error, :invalid_event}
  end
end
```

**Step 4: Add Tests**
```elixir
test "rejects invalid event names" do
  assert {:error, :invalid_event} = EventProcessor.process("invalid_event")
  assert {:error, :invalid_event} = EventProcessor.process("user_deleted_v2")
end

test "accepts valid event names" do
  assert {:ok, _} = EventProcessor.process("user_created")
end
```

### Best Practices

**Input Boundary Protection**:
```elixir
# Phoenix Controller
def create(conn, %{"event_type" => type} = params) do
  with {:ok, event_type} <- validate_event_type(type),
       {:ok, event} <- create_event(event_type, params) do
    json(conn, event)
  end
end

defp validate_event_type(type) do
  Support.AtomValidator.validate_atom(type, @valid_event_types)
end
```

**GraphQL Resolver Protection**:
```elixir
def resolve_field(%{field: field_name}, _, _) do
  case Support.AtomValidator.validate_atom(field_name, @allowed_fields) do
    {:ok, field_atom} -> fetch_field(field_atom)
    {:error, _} -> {:error, "Unknown field: #{field_name}"}
  end
end
```

**WebSocket Message Protection**:
```elixir
def handle_in("event:" <> event_type, payload, socket) do
  case Support.AtomValidator.validate_atom(event_type, @valid_events) do
    {:ok, event} ->
      process_event(event, payload, socket)
      {:noreply, socket}
    {:error, _} ->
      {:reply, {:error, %{reason: "Invalid event type"}}, socket}
  end
end
```

### Performance Considerations

**Whitelist Size Impact**:
- < 10 values: Negligible (microseconds)
- < 50 values: Still negligible
- < 100 values: Consider map-based lookup
- > 100 values: Use map or consider if atoms are appropriate

**Optimization Pattern**:
```elixir
# For large whitelists, use map lookup (O(1))
@valid_actions_map Map.new([
  {"create", :create},
  {"update", :update},
  # ... 100+ entries
])

def validate_action(action_string) do
  Map.fetch(@valid_actions_map, action_string)
end
```

## Security Analysis

### Attack Scenarios Prevented

**Scenario 1: API Atom Flooding**
```bash
# Attacker script
for i in {1..1000000}; do
  curl -X POST https://api.example.com/events \
    -d "{\"event\": \"random_event_$RANDOM\"}"
done

# WITHOUT protection: VM crashes in minutes
# WITH whitelist: All requests rejected, system stable
```

**Scenario 2: WebSocket Message Spam**
```javascript
// Attacker client
for (let i = 0; i < 1000000; i++) {
  socket.send(JSON.stringify({
    type: `message_type_${Math.random()}`
  }));
}

// WITHOUT protection: Atom table fills, VM crashes
// WITH validation: Messages rejected, attacker blocked
```

**Scenario 3: GraphQL Field Injection**
```graphql
# Attacker query with generated field names
query {
  user {
    field_random_1
    field_random_2
    # ... thousands of random fields
  }
}

# WITHOUT protection: New atoms created for each field
# WITH whitelist: Only known fields processed
```

### Defense in Depth

This ADR is part of layered security:

1. **Input Validation** (This ADR): Whitelist atom creation
2. **Rate Limiting**: Prevent request flooding
3. **Authentication**: Verify request source
4. **Monitoring**: Alert on unusual atom table growth
5. **VM Configuration**: Set conservative atom table limits

## References

- **Implementation**: `apps/prismatic_core/lib/support/atom_validator.ex`
- **Quality Gates**: `.githooks/pre-commit`, `.github/workflows/quality-gates.yml`
- **CLAUDE.md**: Section 4 - Zero-Warning + Static Analysis Policy
- **Erlang Efficiency Guide**: https://www.erlang.org/doc/efficiency_guide/advanced.html
- **Related ADRs**: ADR-005 (Static Analysis Enforcement Policy)

## Common Pitfalls

### Pitfall 1: Trusting Internal Services

```elixir
# ❌ DON'T assume internal services are safe
def process_webhook(external_service_response) do
  event = String.to_atom(external_service_response["event_type"])
  # External service could be compromised!
end

# ✅ DO validate even internal service responses
def process_webhook(external_service_response) do
  validate_and_process(external_service_response["event_type"])
end
```

### Pitfall 2: Configuration Files

```elixir
# ⚠️ CAREFUL with user-editable config files
def load_config(config_file) do
  config_file
  |> YamlParser.parse()
  |> Enum.map(fn {k, v} -> {String.to_atom(k), v} end)
  # If user can edit config_file, this is vulnerable!
end

# ✅ BETTER - Validate against schema
def load_config(config_file) do
  with {:ok, parsed} <- YamlParser.parse(config_file),
       {:ok, validated} <- validate_config_keys(parsed) do
    {:ok, validated}
  end
end
```

### Pitfall 3: Database Column Names

```elixir
# ❌ DON'T convert arbitrary column names
def dynamic_query(table, column_name) do
  # If column_name from user: vulnerable
  column_atom = String.to_atom(column_name)
  from(t in table, select: field(t, ^column_atom))
end

# ✅ DO use map-based column mapping
@allowed_columns %{
  "email" => :email,
  "username" => :username
}

def dynamic_query(table, column_name) do
  case Map.fetch(@allowed_columns, column_name) do
    {:ok, column} -> from(t in table, select: field(t, ^column))
    :error -> {:error, :invalid_column}
  end
end
```

## Revision History

- **2025-10-19**: Initial version - String.to_atom whitelist policy
- **2025-10-19**: Added migration status (32/32 critical violations eliminated)

---

**Authority**: This ADR has security-level authority - all input boundaries MUST validate atoms. Security team review required for any exceptions.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
