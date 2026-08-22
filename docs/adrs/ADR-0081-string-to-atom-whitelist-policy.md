# ADR-031: String.to_atom Whitelist Policy

**Status**: ✅ ACCEPTED
**Date**: 2025-10-19
**Decision Makers**: Static Gatekeeper, Security Architect
**Scope**: All production code (lib/ directories)

---

## Context

### Problem Statement

Comprehensive codebase scan revealed **175 String.to_atom calls** across the platform. This function creates **unbounded atoms** from runtime strings, posing a critical memory exhaustion vulnerability.

### Atom Table Fundamentals

**BEAM VM Atom Constraints**:
- Atom table limit: **1,048,576 atoms** (1M)
- Atoms are **never garbage collected** (permanent for VM lifetime)
- Each atom consumes memory (stored in global atom table)
- Once atom table is full → **VM crash** (no graceful degradation)

**Attack Vector**:
```elixir
# Malicious user input creates unbounded atoms
def process_event(event_name) when is_binary(event_name) do
  String.to_atom(event_name)  # ❌ CRITICAL VULNERABILITY
end

# Attacker sends:
# POST /events {"event": "malicious_1"}
# POST /events {"event": "malicious_2"}
# ... (repeat 1M times) ...
# POST /events {"event": "malicious_1000000"}
# → VM atom table exhausted → crash
```

### Evidence from Codebase Scan

```bash
# Scan results (2025-10-19)
Total String.to_atom calls: 175
  - In lib/: 42 violations (CRITICAL)
  - In config/: 78 (acceptable - config time only)
  - In test/: 55 (acceptable - controlled environment)

High-risk locations:
  apps/prismatic/lib/prismatic/osint/investigation.ex:89
    # Dynamic source type conversion from user input
    String.to_atom(source_type)

  apps/prismatic_web/lib/prismatic_web/live/dynamic_filter_live.ex:156
    # Filter field names from query params
    String.to_atom(field_name)

  apps/prismatic/lib/prismatic/modalities.ex:234
    # Modality type from external API
    String.to_atom(modality_name)
```

### Real-World Impact

**Memory Exhaustion Attack Scenario**:
1. Attacker discovers endpoint accepting dynamic field names
2. Automated script generates unique strings: `"field_1"`, `"field_2"`, ...
3. Each request creates new atom: `:field_1`, `:field_2`, ...
4. After ~1M requests (achievable in hours): atom table full
5. Next atom creation attempt → **VM crash** → service outage

**Production Incidents** (from Elixir community):
- **Phoenix router CVE-2018-20301**: Dynamic path parameters → atom exhaustion
- **Plug CVE-2017-1000052**: Header name conversion → DoS attack
- **Custom APIs**: JSON key atoms from user input → gradual memory leak

---

## Decision

**BAN String.to_atom/1 in production code; REQUIRE String.to_existing_atom/1 with explicit whitelists**

### Enforcement Mechanisms

1. **Pre-commit Hook** (`.githooks/pre-commit`):
   ```bash
   ATOM_VIOLATIONS=$(grep -rn "String\.to_atom(" lib/ apps/*/lib/ | \
                     grep -v "^test/\|^config/\|^priv/repo/migrations/")
   if [ -n "$ATOM_VIOLATIONS" ]; then
     exit 1  # Block commit
   fi
   ```

2. **CI Pipeline** (`.github/workflows/quality-gates.yml`):
   ```yaml
   - name: STATIC ANALYSIS - Memory Safety
     run: |
       VIOLATIONS=$(grep -rn "String\.to_atom(" lib/ apps/*/lib/ | \
                    grep -v "^test/\|^config/\|^priv/repo/migrations/")
       if [ -n "$VIOLATIONS" ]; then
         echo "❌ String.to_atom creates unbounded atoms → memory leak"
         echo "$VIOLATIONS"
         exit 1
       fi
   ```

3. **Mix Task** (`mix hygiene.scan --strict`):
   ```elixir
   @atom_pattern ~r/String\.to_atom\(/
   def scan_memory_safety(file_path) do
     unless whitelist_path?(file_path) do
       case Regex.scan(@atom_pattern, File.read!(file_path)) do
         [] -> :ok
         matches -> {:violation, :unbounded_atoms, matches}
       end
     end
   end
   ```

### Whitelist (Exceptions)

**ONLY allowed in**:
- `config/**/*.exs` - Configuration files (compile-time constants)
- `test/support/**/*.ex` - Test fixtures (controlled environment)
- `priv/repo/migrations/**/*.exs` - Database migrations (one-time execution)

**NEVER allowed in**:
- `lib/**/*.ex` - Production application code
- `apps/*/lib/**/*.ex` - Umbrella application code
- Any code path processing user input

---

## Consequences

### Positive Outcomes

1. **Memory Safety**: Prevents atom table exhaustion attacks
2. **Predictable Memory Usage**: Bounded atom creation
3. **Fail-Fast**: `ArgumentError` on invalid atom (better than silent leak)
4. **Explicit Contracts**: Whitelist documents all valid atoms

### Required Refactoring Patterns

#### Pattern 1: Explicit Atom Whitelist

**Before** (FORBIDDEN - memory leak):
```elixir
defmodule OSINT.Investigation do
  def create_investigation(params) do
    source_type = String.to_atom(params["source_type"])  # ❌ UNBOUNDED
    %Investigation{source_type: source_type}
  end
end
```

**After** (REQUIRED):
```elixir
defmodule OSINT.Investigation do
  @valid_source_types ~w(legal comprehensive profile email company)a

  def create_investigation(params) do
    case validate_source_type(params["source_type"]) do
      {:ok, source_type} ->
        {:ok, %Investigation{source_type: source_type}}
      {:error, reason} ->
        {:error, reason}
    end
  end

  defp validate_source_type(type_string) when type_string in @valid_source_types do
    # String already in whitelist, safe to use as atom
    {:ok, type_string}
  end

  defp validate_source_type(type_string) when is_binary(type_string) do
    try do
      # Convert to existing atom (fails if atom doesn't exist)
      atom = String.to_existing_atom(type_string)
      if atom in @valid_source_types do
        {:ok, atom}
      else
        {:error, :invalid_source_type}
      end
    rescue
      ArgumentError -> {:error, :unknown_source_type}
    end
  end

  defp validate_source_type(_), do: {:error, :invalid_input}
end
```

#### Pattern 2: Compile-Time Atom Registration

**Before** (FORBIDDEN):
```elixir
defmodule DynamicFilter do
  def apply_filter(data, field_name, value) do
    field_atom = String.to_atom(field_name)  # ❌ UNBOUNDED
    Enum.filter(data, fn item -> Map.get(item, field_atom) == value end)
  end
end
```

**After** (REQUIRED):
```elixir
defmodule DynamicFilter do
  # Register all valid filter fields at compile time
  @valid_fields ~w(
    id name email status created_at updated_at
    category priority assigned_to
  )a

  def apply_filter(data, field_name, value) when field_name in @valid_fields do
    Enum.filter(data, fn item -> Map.get(item, field_name) == value end)
  end

  def apply_filter(_data, field_name, _value) do
    {:error, :invalid_field, "Field '#{field_name}' not in whitelist: #{inspect(@valid_fields)}"}
  end

  # Public API for field validation
  def valid_field?(field_name) when field_name in @valid_fields, do: true
  def valid_field?(_), do: false

  def list_valid_fields, do: @valid_fields
end
```

#### Pattern 3: Safe Atom Conversion with Fallback

**Before** (FORBIDDEN):
```elixir
defmodule Modalities do
  def load_modality(config) do
    type = String.to_atom(config["type"])  # ❌ UNBOUNDED
    build_modality(type, config)
  end
end
```

**After** (REQUIRED):
```elixir
defmodule Modalities do
  @known_modalities %{
    "text" => :text,
    "audio" => :audio,
    "video" => :video,
    "image" => :image,
    "multimodal" => :multimodal
  }

  def load_modality(config) do
    case safe_to_atom(config["type"]) do
      {:ok, type} -> {:ok, build_modality(type, config)}
      {:error, reason} -> {:error, reason}
    end
  end

  # Option 1: Map-based lookup (recommended)
  defp safe_to_atom(type_string) do
    case Map.fetch(@known_modalities, type_string) do
      {:ok, atom} -> {:ok, atom}
      :error -> {:error, :unknown_modality}
    end
  end

  # Option 2: Guard clause with compile-time list
  @valid_types Map.values(@known_modalities)
  defp safe_to_atom_alt(type_string) when is_binary(type_string) do
    try do
      atom = String.to_existing_atom(type_string)
      if atom in @valid_types do
        {:ok, atom}
      else
        {:error, :unknown_modality}
      end
    rescue
      ArgumentError -> {:error, :unknown_modality}
    end
  end
end
```

#### Pattern 4: Ecto Enum (Database-Backed Validation)

**Before** (FORBIDDEN):
```elixir
defmodule Investigation do
  use Ecto.Schema

  schema "investigations" do
    field :status, :string  # Validated at app level
  end

  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [:status])
    |> validate_inclusion(:status, ["pending", "active", "completed"])
    |> update_change(:status, &String.to_atom/1)  # ❌ UNBOUNDED
  end
end
```

**After** (REQUIRED - Ecto.Enum):
```elixir
defmodule Investigation do
  use Ecto.Schema
  import Ecto.Changeset

  schema "investigations" do
    field :status, Ecto.Enum, values: [:pending, :active, :completed, :archived]
  end

  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [:status])
    |> validate_required([:status])
    # Ecto.Enum handles string → atom conversion safely with whitelist
  end
end

# Migration
def change do
  create table(:investigations) do
    add :status, :string  # Stored as string in DB
  end

  # Optionally add CHECK constraint for belt-and-suspenders safety
  execute("""
    ALTER TABLE investigations
    ADD CONSTRAINT status_enum_check
    CHECK (status IN ('pending', 'active', 'completed', 'archived'))
  """)
end
```

#### Pattern 5: Configuration Loading (Allowed Exception)

**Allowed in config/** (compile-time only):
```elixir
# config/config.exs - ✅ ALLOWED (config time, not runtime)
config :my_app, :adapters, %{
  cache: String.to_atom("ETS"),  # ✅ Config file exception
  database: String.to_atom("PostgreSQL")
}

# But better to use atoms directly:
config :my_app, :adapters, %{
  cache: :ets,  # ✅ PREFERRED
  database: :postgresql
}
```

### Migration Impact

**Files Requiring Refactoring** (42 total in lib/):

```
Critical Priority (user input paths):
  - apps/prismatic/lib/prismatic/osint/investigation.ex (3 instances)
  - apps/prismatic_web/lib/prismatic_web/live/dynamic_filter_live.ex (5 instances)
  - apps/prismatic/lib/prismatic/modalities.ex (2 instances)

High Priority (external data):
  - apps/prismatic/lib/prismatic/agents/*.ex (8 instances)
  - apps/prismatic_web/lib/prismatic_web/contexts/*.ex (6 instances)

Medium Priority (internal APIs):
  - apps/prismatic/lib/prismatic/llm/*.ex (12 instances)
  - apps/prismatic_storage/lib/prismatic_storage/*.ex (6 instances)
```

**Estimated Effort**: 5-8 days (systematic refactoring with testing)

### Monitoring and Alerting

**Runtime Monitoring**:
```elixir
defmodule AtomMonitor do
  use GenServer

  def init(_) do
    # Check atom count every minute
    :timer.send_interval(60_000, :check_atoms)
    {:ok, %{threshold: 900_000}}  # Alert at 90% capacity
  end

  def handle_info(:check_atoms, state) do
    atom_count = :erlang.system_info(:atom_count)
    atom_limit = :erlang.system_info(:atom_limit)
    usage_ratio = atom_count / atom_limit

    if usage_ratio > 0.9 do
      Logger.error("CRITICAL: Atom table usage at #{Float.round(usage_ratio * 100, 2)}%",
        atom_count: atom_count,
        atom_limit: atom_limit
      )
      # Trigger alert (PagerDuty, Slack, etc.)
    end

    {:noreply, state}
  end
end

# Telemetry event
:telemetry.execute(
  [:vm, :atom_table, :usage],
  %{count: atom_count, limit: atom_limit},
  %{ratio: usage_ratio}
)
```

**Dashboard Metrics**:
- Current atom count
- Atom limit
- Usage ratio (%)
- Growth rate (atoms/hour)
- Alert on >80% usage

---

## Alternatives Considered

### Alternative 1: Rate Limiting Atom Creation

**Rejected**: Doesn't prevent attack, only slows it down. Atoms still never freed.

### Alternative 2: Custom Atom Table with Eviction

**Rejected**: Not supported by BEAM VM. Atoms are permanent by design.

### Alternative 3: Dynamic Module Generation

**Rejected**: Worse problem - each module creates multiple atoms. Compounds issue.

### Alternative 4: Allow with Runtime Monitoring Only

**Rejected**: Reactive (detect after damage) vs proactive (prevent). Prevention superior.

---

## Compliance Verification

### Local Development
```bash
# Pre-commit hook scans staged files
git commit -m "feature: add investigation source"
# → Blocks if String.to_atom in lib/
```

### Continuous Integration
```bash
# CI job fails on memory safety violations
.github/workflows/quality-gates.yml
  → STATIC ANALYSIS - Memory Safety job
  → Exit 1 if String.to_atom in lib/
```

### Security Audit Checklist

- [ ] All user input paths validated against whitelist
- [ ] All external API data converted safely
- [ ] All database enums use Ecto.Enum
- [ ] Atom count monitoring enabled
- [ ] Alert threshold configured (<90%)
- [ ] Documentation updated with valid atom lists

---

## Best Practices

### ✅ DO

```elixir
# Compile-time atom list
@valid_atoms ~w(foo bar baz)a

# Validate before use
def process(input) when input in @valid_atoms do
  # Safe - input is whitelisted atom
end

# String.to_existing_atom with rescue
try do
  atom = String.to_existing_atom(input)
  if atom in @valid_atoms, do: atom, else: raise ArgumentError
rescue
  ArgumentError -> {:error, :invalid_atom}
end

# Map-based lookup
@atom_map %{"foo" => :foo, "bar" => :bar}
def safe_convert(input), do: Map.fetch(@atom_map, input)

# Ecto.Enum for database fields
field :status, Ecto.Enum, values: [:pending, :active]
```

### ❌ DON'T

```elixir
# ❌ NEVER convert user input directly
String.to_atom(params["field_name"])

# ❌ NEVER convert external API data
String.to_atom(api_response["type"])

# ❌ NEVER convert query parameters
String.to_atom(conn.params["sort_by"])

# ❌ NEVER create atoms in loops
Enum.map(items, fn item -> String.to_atom(item.name) end)

# ❌ NEVER trust external data sources
String.to_atom(csv_row["category"])
```

---

## References

- **Elixir Atoms Documentation**: https://hexdocs.pm/elixir/Atom.html
- **Phoenix Router CVE-2018-20301**: https://elixirforum.com/t/phoenix-router-cve-2018-20301
- **Erlang Atom Limit**: https://www.erlang.org/doc/efficiency_guide/advanced.html#atoms
- **Hygiene Implementation Report**: `/HYGIENE_IMPLEMENTATION_REPORT.md`
- **Pre-commit Hook**: `/.githooks/pre-commit`
- **CI Workflow**: `/.github/workflows/quality-gates.yml`

---

## Revision History

| Version | Date       | Author              | Changes                              |
|---------|------------|---------------------|--------------------------------------|
| 1.0     | 2025-10-19 | Static Gatekeeper   | Initial decision and enforcement     |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
