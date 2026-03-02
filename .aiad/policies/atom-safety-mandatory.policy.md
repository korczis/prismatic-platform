# Atom Safety Mandatory Policy

| Attribute | Value |
|-----------|-------|
| **Policy ID** | MYCL-2026-004 |
| **Classification** | SECURITY |
| **Propagation Source** | Mycelial Network Analysis 2026-01-21 |
| **Enforcement Level** | ABSOLUTE |
| **Confidence** | 0.91 |
| **Signal** | network_stress_resolved (MODERATE) |

## Policy Statement

**ALL new Elixir code MUST use safe atom creation patterns. Unsafe `String.to_atom/1` usage is ABSOLUTELY PROHIBITED.**

This policy prevents atom table exhaustion attacks that can crash the BEAM VM.

## Violation Classification

| Level | Violation | Action |
|-------|-----------|--------|
| **CRITICAL** | `String.to_atom/1` with user input | IMMEDIATE BLOCK |
| **HIGH** | `String.to_atom/1` with external data | BLOCK + FIX |
| **MEDIUM** | `String.to_atom/1` without whitelist | WARNING + FIX |
| **LOW** | Unsafe map access with dynamic keys | WARNING |

## Mandatory Patterns

### Pattern 1: Known Set Whitelisting

**Use when**: Dealing with finite, known sets of values.

```elixir
# SAFE: Whitelist validation before atom creation
@known_fields ~w[confidence intensity frequency duration stability pattern_strength]

def to_field_atom(name) when is_binary(name) do
  if name in @known_fields do
    String.to_atom(name)
  else
    raise ArgumentError, "Unknown field: #{name}"
  end
end
```

### Pattern 2: Predefined Mapping

**Use when**: Transforming from one finite atom set to another.

```elixir
# SAFE: Compile-time mapping
@intent_field_mapping %{
  "viewed_pricing" => :pricing,
  "viewed_demo" => :demo,
  "viewed_enterprise" => :enterprise,
  "contact_form" => :contact,
  "sign_up" => :signup
}

def map_intent(intent_string) when is_binary(intent_string) do
  Map.get(@intent_field_mapping, intent_string, :unknown)
end
```

### Pattern 3: Safe Case Mapping

**Use when**: Converting enumerated strings to atoms.

```elixir
# SAFE: Explicit case statements with safe fallbacks
def to_input_type(type_string) do
  case type_string do
    "text" -> :text
    "image" -> :image
    "combined" -> :combined
    "audio" -> :audio
    _ -> :text  # Safe fallback
  end
end
```

### Pattern 4: String.to_existing_atom/1 with Fallback

**Use when**: Atoms should already exist in the system.

```elixir
# SAFE: Use existing atoms with rescue fallback
def to_module_atom(module_name) when is_binary(module_name) do
  String.to_existing_atom(module_name)
rescue
  ArgumentError -> :unknown_module
end
```

### Pattern 5: Safe Map Access

**Use when**: Accessing potentially missing map keys.

```elixir
# UNSAFE
tags[:async]

# SAFE: Explicit default
Map.get(tags, :async, false)

# SAFE: Pattern matching
case tags do
  %{async: value} -> value
  _ -> false
end
```

## Prohibited Patterns

```elixir
# PROHIBITED: Direct user input atomization
String.to_atom(user_input)

# PROHIBITED: External data atomization
String.to_atom(api_response["type"])

# PROHIBITED: Dynamic key atomization without whitelist
Enum.map(data, fn {k, v} -> {String.to_atom(k), v} end)

# PROHIBITED: Generic atomization with unsafe fallback
def to_atom_unsafe(string) do
  try do
    String.to_existing_atom(string)
  rescue
    _ -> String.to_atom(string)  # UNSAFE FALLBACK
  end
end
```

## Quality Gate Integration

### Pre-Commit Check

```bash
# Detect unsafe String.to_atom usage
grep -rn "String\.to_atom(" apps/ --include="*.ex" | \
  grep -v "@known_" | \
  grep -v "# safe:" | \
  grep -v "_test.exs"
```

### Mix Task

```bash
mix quality.memory_safety
# Result: ✅ No String.to_atom violations found
```

### Credo Check

```elixir
# .credo.exs
{Credo.Check.Warning.UnsafeToAtom, []}
```

## Exception Process

If `String.to_atom/1` is absolutely required:

1. **Document justification** in code comment with `# ATOM_SAFETY_EXCEPTION:`
2. **Limit input domain** to known finite set
3. **Add rate limiting** if processing external input
4. **Request security review** via PR comment
5. **Track in security audit log**

```elixir
# ATOM_SAFETY_EXCEPTION: Required for dynamic module loading
# Input limited to @allowed_modules whitelist
# Approved: 2026-01-21 by Security Team
def load_module(name) when name in @allowed_modules do
  String.to_atom("Elixir.#{name}")
end
```

## Propagation Targets

This policy applies to ALL new code in:

1. `apps/prismatic/` - Core application
2. `apps/prismatic_web/` - Web layer
3. `apps/prismatic_agents/` - Agent runtime
4. `apps/prismatic_osint_*/` - OSINT modules
5. `apps/prismatic_storage_*/` - Storage adapters
6. `sparkline/` - Sparkline application
7. All future modules

## Enforcement

| Check | Timing | Action |
|-------|--------|--------|
| **mix quality.memory_safety** | Pre-commit | BLOCK if violations |
| **Credo --strict** | Pre-commit | WARNING + FIX |
| **Code Review** | PR review | MANDATORY review |
| **Security Audit** | Weekly | TRACK violations |

## Metrics

### Before Policy (2025-01-17)

- Memory Safety QDP: 6 violations
- Attack vectors: 6 potential DoS paths

### After Policy (2025-01-18)

- Memory Safety QDP: 0 violations
- Attack vectors: 0 (ELIMINATED)
- Quality Score: 100/100 (LEGENDARY)

---

**Policy Status**: ACTIVE
**Enforcement**: ABSOLUTE - NO EXCEPTIONS
**Last Updated**: 2026-01-21
**Propagation Signal**: network_stress_resolved (MODERATE)

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
