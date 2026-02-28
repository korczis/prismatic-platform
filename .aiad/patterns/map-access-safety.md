# Map Access Safety Pattern Library

**Created**: 2025-11-28
**Pattern Source**: DELTA SQUAD tactical success + Phase 1 AIAD Evolution Analysis
**Purpose**: Comprehensive transformation patterns for UnsafeMapAccess elimination
**Usage**: Reference for `unsafe-map-access-specialist` agent and manual transformations

---

## Overview

This pattern library documents all known Elixir map access patterns and their safe transformations. Each pattern includes:
- Detection regex
- Transformation rule
- Risk level
- Automation suitability
- Examples

---

## Pattern Categories

### Category A: Fully Automatable (LOW RISK)

These patterns can be safely transformed by automated tools with high confidence.

### Category B: Semi-Automatable (MEDIUM RISK)

These patterns require context awareness but can be automated with additional checks.

### Category C: Manual Only (HIGH RISK)

These patterns require human review due to semantic complexity.

---

## Pattern A1: Simple Key Access

**Classification**: AUTOMATED | LOW RISK | HIGH CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "simple-key-access"
  category: "A"
  automation: "full"
  risk: "low"
  confidence: 0.98
```

### Detection

```regex
(?<![.\w])(\w+)\[(:[a-z_][a-z0-9_]*)\](?!\s*\|\|)(?!\s*\[)
```

### Transformation

| Before | After |
|--------|-------|
| `opts[:dry_run]` | `Map.get(opts, :dry_run)` |
| `config[:timeout]` | `Map.get(config, :timeout)` |
| `params[:user_id]` | `Map.get(params, :user_id)` |
| `data[:key]` | `Map.get(data, :key)` |

### Examples

```elixir
# BEFORE (Unsafe)
def process(opts) do
  dry_run = opts[:dry_run]
  timeout = opts[:timeout]
  debug = opts[:debug]
end

# AFTER (Safe)
def process(opts) do
  dry_run = Map.get(opts, :dry_run)
  timeout = Map.get(opts, :timeout)
  debug = Map.get(opts, :debug)
end
```

### Edge Cases

- L Do NOT transform if variable is not a map (e.g., Keyword list)
- L Do NOT transform if followed by `||` (see Pattern A2)
- L Do NOT transform if followed by another `[` (see Pattern C4)

---

## Pattern A2: Access with Scalar Default

**Classification**: AUTOMATED | LOW RISK | HIGH CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "scalar-default-access"
  category: "A"
  automation: "full"
  risk: "low"
  confidence: 0.95
```

### Detection

```regex
(\w+)\[(:[a-z_]+)\]\s*\|\|\s*(:[\w_]+|nil|true|false|\d+(?:\.\d+)?|%\{\}|\[\])
```

### Transformation

| Before | After |
|--------|-------|
| `opts[:timeout] \|\| 5000` | `Map.get(opts, :timeout, 5000)` |
| `opts[:retries] \|\| 3` | `Map.get(opts, :retries, 3)` |
| `opts[:enabled] \|\| true` | `Map.get(opts, :enabled, true)` |
| `opts[:fallback] \|\| nil` | `Map.get(opts, :fallback, nil)` |
| `opts[:status] \|\| :pending` | `Map.get(opts, :status, :pending)` |
| `opts[:data] \|\| %{}` | `Map.get(opts, :data, %{})` |
| `opts[:list] \|\| []` | `Map.get(opts, :list, [])` |

### Scalar Default Values (Automatable)

```elixir
# These defaults are safe for automation:
integer    -> 0, 1, 100, 5000
float      -> 0.0, 1.5, 3.14
atom       -> :ok, :error, :pending, :default
boolean    -> true, false
nil        -> nil
empty_map  -> %{}
empty_list -> []
```

### Examples

```elixir
# BEFORE (Unsafe)
def configure(opts) do
  timeout = opts[:timeout] || 5000
  retries = opts[:retries] || 3
  enabled = opts[:enabled] || true
  status = opts[:status] || :pending
end

# AFTER (Safe)
def configure(opts) do
  timeout = Map.get(opts, :timeout, 5000)
  retries = Map.get(opts, :retries, 3)
  enabled = Map.get(opts, :enabled, true)
  status = Map.get(opts, :status, :pending)
end
```

### Edge Cases

- L Do NOT transform if default is a function call (see Pattern C2)
- L Do NOT transform if default is a complex data structure
-   Keep `||` for defaults that need to handle `false` as falsy

---

## Pattern A3: String Key Access

**Classification**: AUTOMATED | LOW RISK | MEDIUM CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "string-key-access"
  category: "A"
  automation: "full"
  risk: "low"
  confidence: 0.90
```

### Detection

```regex
(\w+)\["([^"]+)"\](?!\s*\|\|)(?!\s*\[)
```

### Transformation

| Before | After |
|--------|-------|
| `data["user_id"]` | `Map.get(data, "user_id")` |
| `params["name"]` | `Map.get(params, "name")` |
| `json["status"]` | `Map.get(json, "status")` |

### Examples

```elixir
# BEFORE (Unsafe)
def parse_response(data) do
  user_id = data["user_id"]
  name = data["name"]
  status = data["status"]
end

# AFTER (Safe)
def parse_response(data) do
  user_id = Map.get(data, "user_id")
  name = Map.get(data, "name")
  status = Map.get(data, "status")
end
```

---

## Pattern B1: Nested Access (Single Level)

**Classification**: SEMI-AUTOMATED | MEDIUM RISK | MEDIUM CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "nested-single-access"
  category: "B"
  automation: "context-aware"
  risk: "medium"
  confidence: 0.80
```

### Detection

```regex
\w+\.\w+\[:[a-z_]+\]
```

### Transformation

| Before | After |
|--------|-------|
| `event.payload[:data]` | `Map.get(event.payload, :data)` |
| `response.body[:status]` | `Map.get(response.body, :status)` |
| `socket.assigns[:user]` | `Map.get(socket.assigns, :user)` |

### Examples

```elixir
# BEFORE (Unsafe)
def handle_event(event) do
  data = event.payload[:data]
  type = event.payload[:type]
end

# AFTER (Safe)
def handle_event(event) do
  data = Map.get(event.payload, :data)
  type = Map.get(event.payload, :type)
end
```

### Automation Considerations

-   Must verify `.field` is a map, not a function call
-   Context-dependent: `socket.assigns` is always a map
-   May require type checking for unknown structs

---

## Pattern B2: Conditional Access

**Classification**: SEMI-AUTOMATED | MEDIUM RISK | MEDIUM CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "conditional-access"
  category: "B"
  automation: "context-aware"
  risk: "medium"
  confidence: 0.75
```

### Detection

```regex
if\s+(\w+)\[(:[a-z_]+)\]
```

### Transformation

| Before | After |
|--------|-------|
| `if opts[:enabled]` | `if Map.get(opts, :enabled)` |
| `if config[:debug]` | `if Map.get(config, :debug)` |
| `unless data[:skip]` | `unless Map.get(data, :skip)` |

### Examples

```elixir
# BEFORE (Unsafe)
def process(opts) do
  if opts[:enabled] do
    run()
  end

  unless opts[:skip] do
    process_more()
  end
end

# AFTER (Safe)
def process(opts) do
  if Map.get(opts, :enabled) do
    run()
  end

  unless Map.get(opts, :skip) do
    process_more()
  end
end
```

### Automation Considerations

-   Check for boolean semantics (truthy vs exact true)
-   Consider `Map.get/3` with explicit default when needed

---

## Pattern C1: Chained Access (Multi-Level)

**Classification**: MANUAL | HIGH RISK | LOW CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "chained-access"
  category: "C"
  automation: "none"
  risk: "high"
  confidence: 0.40
```

### Detection

```regex
\w+(\[\w+\])+\[\w+\]
```

### Problem

```elixir
# This is dangerous:
data[:level1][:level2][:level3]
# If data[:level1] is nil, accessing [:level2] will fail
```

### Solutions

**Option 1: get_in/2 (Recommended)**
```elixir
# BEFORE
data[:level1][:level2][:level3]

# AFTER
get_in(data, [:level1, :level2, :level3])
```

**Option 2: Kernel.get_in with Access**
```elixir
# With default value
get_in(data, [:level1, :level2, :level3]) || default_value
```

**Option 3: Pattern Matching (Safest)**
```elixir
# BEFORE
value = data[:level1][:level2][:level3]

# AFTER
value = case data do
  %{level1: %{level2: %{level3: v}}} -> v
  _ -> nil
end
```

### Manual Review Required

-   Analyze nil handling requirements
-   Determine appropriate default behavior
-   Consider `get_in/2` vs explicit pattern matching

---

## Pattern C2: Function Call Default

**Classification**: MANUAL | HIGH RISK | LOW CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "function-call-default"
  category: "C"
  automation: "none"
  risk: "high"
  confidence: 0.30
```

### Detection

```regex
(\w+)\[(:[a-z_]+)\]\s*\|\|\s*\w+\([^)]*\)
```

### Problem

```elixir
# Function call default should NOT use Map.get/3
opts[:handler] || create_default_handler()
# If key exists with nil/false, we still want default!
```

### Solutions

**Option 1: Keep `||` for function defaults**
```elixir
# BEFORE
opts[:handler] || create_default_handler()

# AFTER (keep || for function calls)
Map.get(opts, :handler) || create_default_handler()
```

**Option 2: Use Map.get_lazy/3**
```elixir
# BEFORE
opts[:handler] || create_default_handler()

# AFTER (lazy evaluation)
Map.get_lazy(opts, :handler, &create_default_handler/0)
```

### Manual Review Required

-   Analyze if function has side effects
-   Determine if lazy evaluation is appropriate
-   Consider nil/false handling requirements

---

## Pattern C3: Interpolation Context

**Classification**: MANUAL | MEDIUM RISK | MEDIUM CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "interpolation-access"
  category: "C"
  automation: "none"
  risk: "medium"
  confidence: 0.50
```

### Detection

```regex
#\{[^}]*\w+\[:[a-z_]+\][^}]*\}
```

### Transformation

| Before | After |
|--------|-------|
| `"User: #{user[:name]}"` | `"User: #{Map.get(user, :name)}"` |
| `"ID: #{data[:id]}"` | `"ID: #{Map.get(data, :id)}"` |

### Examples

```elixir
# BEFORE (Unsafe)
def log_user(user) do
  Logger.info("Processing user: #{user[:name]} (#{user[:id]})")
end

# AFTER (Safe)
def log_user(user) do
  Logger.info("Processing user: #{Map.get(user, :name)} (#{Map.get(user, :id)})")
end
```

### Manual Review Required

-   Check for nil display requirements
-   Consider explicit nil handling: `Map.get(user, :name) || "unknown"`
-   Verify no formatting side effects

---

## Pattern C4: Multi-Bracket Access

**Classification**: MANUAL | HIGH RISK | LOW CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "multi-bracket-access"
  category: "C"
  automation: "none"
  risk: "high"
  confidence: 0.35
```

### Detection

```regex
(\w+)(\[:[a-z_]+\]){2,}
```

### Examples

```elixir
# BEFORE (Unsafe)
data[:outer][:inner]
config[:section][:option][:value]
```

### Transformation

See Pattern C1 (Chained Access) for solutions.

---

## Pattern C5: Capture Shorthand

**Classification**: MANUAL | MEDIUM RISK | MEDIUM CONFIDENCE

### Pattern Definition

```yaml
pattern:
  id: "capture-shorthand-access"
  category: "C"
  automation: "none"
  risk: "medium"
  confidence: 0.55
```

### Detection

```regex
&\s*&\d+\[:[a-z_]+\]
```

### Transformation

| Before | After |
|--------|-------|
| `Enum.map(items, & &1[:name])` | `Enum.map(items, &Map.get(&1, :name))` |
| `Enum.filter(items, & &1[:active])` | `Enum.filter(items, &Map.get(&1, :active))` |

### Examples

```elixir
# BEFORE (Unsafe)
def get_names(items) do
  Enum.map(items, & &1[:name])
end

# AFTER (Safe)
def get_names(items) do
  Enum.map(items, &Map.get(&1, :name))
end
```

### Alternative (More Readable)

```elixir
# Even better - explicit function
def get_names(items) do
  Enum.map(items, fn item -> Map.get(item, :name) end)
end
```

### Manual Review Required

-   Verify capture variable index
-   Consider readability improvement with explicit fn
-   Check for filter predicates requiring boolean

---

## Automation Decision Tree

```
                    Is it simple var[:key]?
                           
                          4            
                                       
             YES                        NO
                                       
    Has default (||)?          Is it struct.field[:key]?
                                       
        4                           4    
                                         
   YES        NO                 YES        NO
                                         
Is scalar?   AUTOMATE         Context     Complex
                             aware?      pattern
   4                                   
                           4       MANUAL
YES     NO               YES      NO     
                                     
AUTO  MANUAL           SEMI-    MANUAL   
                     AUTO             
       4     4          4         4      
```

---

## Quick Reference Card

### Safe to Automate

| Pattern | Example | Transform |
|---------|---------|-----------|
| Simple | `m[:k]` | `Map.get(m, :k)` |
| Int default | `m[:k] \|\| 0` | `Map.get(m, :k, 0)` |
| Atom default | `m[:k] \|\| :x` | `Map.get(m, :k, :x)` |
| Bool default | `m[:k] \|\| true` | `Map.get(m, :k, true)` |
| Nil default | `m[:k] \|\| nil` | `Map.get(m, :k, nil)` |
| Empty map | `m[:k] \|\| %{}` | `Map.get(m, :k, %{})` |
| Empty list | `m[:k] \|\| []` | `Map.get(m, :k, [])` |
| String key | `m["k"]` | `Map.get(m, "k")` |

### Requires Manual Review

| Pattern | Example | Reason |
|---------|---------|--------|
| Chained | `a.b[:c]` | Context needed |
| Multi-bracket | `m[:a][:b]` | Use get_in/2 |
| Func default | `m[:k] \|\| f()` | Side effects |
| Interpolation | `"#{m[:k]}"` | Nil handling |
| Capture | `& &1[:k]` | Syntax complexity |
| List default | `m[:k] \|\| [1,2]` | Complex value |
| Map default | `m[:k] \|\| %{a: 1}` | Complex value |

---

## Related Resources

- **Agent**: `.aiad/agents/unsafe-map-access-specialist.agent.md`
- **Script**: `scripts/unsafe_map_access_transformer.exs`
- **Credo Check**: `Credo.Check.Regression.UnsafeMapAccess`
- **Quality Gate**: `mix quality.gates`

---

**Pattern Library Version**: 1.0.0
**Last Updated**: 2025-11-28
**Patterns Documented**: 10 (5 automatable, 2 semi-auto, 5 manual)
**Source**: DELTA SQUAD tactical success + Phase 1 Evolution Analysis
