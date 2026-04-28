# MYCELIALIZE NO-STUBS — Žádné stuby v mycelial síti (Mycelialize No-Stubs Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika rozšiřuje NMND (žádná milost, žádné pochyby) na mycelial pattern propagation systém Prismatic Platform. Mycelialize je mechanismus, kterým platforma synchronizuje vzory napříč 92 umbrella aplikacemi — když se v jedné aplikaci osvědčí pattern (např. supervisor strategy, telemetry naming, error handling), mycelial network propaguje tento pattern do dalších aplikací, kde dává smysl.

Princip „no stubs": žádný node v mycelial síti nesmí být stub implementation. Pokud platforma propaguje pattern do `apps/prismatic_dd/`, ta aplikace musí mít plnou implementaci, ne jen prázdný skeleton. Stuby vytvářejí false positive signály — analyzer vidí, že pattern existuje (soubor je tam), ale runtime ho nedokáže použít. Lepší je explicitně označit aplikaci jako „pattern not applicable" než ji zahltit nefunkčními stubsy.

V praxi mycelialize-no-stubs hook scanuje aplikace označené jako pattern-recipients a kontroluje, že jejich implementace má nenulové behavior — funkce vrací data, GenServers handlují messages, supervisors mají skutečné child specs. Pre-commit hook blokuje commit, který by přidal stub do mycelial pathu.

Politika je cross-pillar s NMND (no zástupné implementace), TACH (každá nová funkce má test), DOCS (každý nový modul má @moduledoc). Mycelial network je akcelerátor — pomáhá propagovat dobré vzory rychleji — ale jen pokud nepřipouští degradaci kvality v procesu.

## Original English specification
**Classification**: MANDATORY - COSMIC CLEARANCE
**Effective**: 2025-12-13 (IMMEDIATE)
**Authority**: ARCHER SUPREME DX DIRECTIVE
**Enforcement**: ABSOLUTE - ZERO TOLERANCE

---

## POLICY STATEMENT

**ALL `/mycelialize*` slash commands are PROHIBITED from introducing any new stubs, mocks, or placeholders.**

**ALL `/mycelialize*` slash commands MUST fix any existing stubs, mocks, or placeholders encountered during execution.**

---

## PROHIBITED PATTERNS

The following patterns are **STRICTLY FORBIDDEN** in any code generated or modified by `/mycelialize*` commands:

### 1. Empty Function Bodies
```elixir
# FORBIDDEN
def some_function(arg) do
  # TODO: implement
end

def another_function(_arg), do: :ok

def placeholder_function(_), do: nil
```

### 2. Stub Implementations
```elixir
# FORBIDDEN
def fetch_data(_params) do
  {:ok, %{}}  # stub
end

def process(_input) do
  :not_implemented
end

defp stub_response, do: %{status: "stub"}
```

### 3. Mock Data
```elixir
# FORBIDDEN
def get_results do
  [
    %{id: 1, name: "Mock Item 1"},
    %{id: 2, name: "Mock Item 2"}
  ]
end

@mock_data %{fake: true}
```

### 4. Placeholder Comments
```elixir
# FORBIDDEN
# TODO: implement this later
# FIXME: add real implementation
# PLACEHOLDER: replace with actual logic
# STUB: temporary implementation
```

### 5. Fake Responses
```elixir
# FORBIDDEN
def api_call(_endpoint) do
  {:ok, "fake response"}
end

def health_check, do: :healthy  # without actual check
```

---

## REQUIRED BEHAVIOR

### When Encountering Existing Stubs/Mocks/Placeholders

1. **DETECT** - Identify all stub/mock/placeholder patterns in touched files
2. **ANALYZE** - Determine what real implementation is needed
3. **IMPLEMENT** - Write complete, production-ready implementation
4. **VERIFY** - Ensure implementation compiles and passes tests
5. **DOCUMENT** - Add proper documentation for the implementation

### When Writing New Code

1. **COMPLETE** - Every function must have full implementation
2. **FUNCTIONAL** - Code must actually perform its stated purpose
3. **TESTED** - Include or update tests for new functionality
4. **DOCUMENTED** - Add @doc and @moduledoc as appropriate

---

## ENFORCEMENT MECHANISM

### Pre-Execution Check
Before any `/mycelialize*` command executes:
```elixir
def pre_execution_check(command, scope) do
  # Scan for existing stubs in scope
  existing_stubs = scan_for_stubs(scope)

  if length(existing_stubs) > 0 do
    {:must_fix, existing_stubs}
  else
    :proceed
  end
end
```

### Post-Execution Validation
After any `/mycelialize*` command completes:
```elixir
def post_execution_validation(modified_files) do
  new_stubs = Enum.flat_map(modified_files, &detect_stubs/1)

  if length(new_stubs) > 0 do
    raise PolicyViolation,
      message: "Mycelialize command introduced #{length(new_stubs)} new stubs",
      violations: new_stubs
  end
end
```

### Detection Patterns
```elixir
@stub_patterns [
  ~r/# TODO:/i,
  ~r/# FIXME:/i,
  ~r/# PLACEHOLDER/i,
  ~r/# STUB/i,
  ~r/:not_implemented/,
  ~r/raise "not implemented"/i,
  ~r/def \w+\(_.*\), do: (:ok|nil|\{\}|\[\]|:error)/,
  ~r/\{:ok, %\{\}\}/,
  ~r/"fake|mock|stub|placeholder"/i
]
```

---

## VIOLATION CONSEQUENCES

### Immediate Effects
- Command execution is **ROLLED BACK**
- All changes are **REVERTED**
- Violation is **LOGGED** to `.claude/violations/`

### Required Remediation
- Developer must provide real implementation
- All detected stubs must be fixed before proceeding
- Verification must pass before command can complete

---

## EXAMPLES

### WRONG - Will Be Rejected
```elixir
# /mycelialize propagate introduces:
defp broadcast_event(_topic, _message) do
  # TODO: implement MCP broadcast
  :ok
end
```

### CORRECT - Will Be Accepted
```elixir
# /mycelialize propagate implements:
defp broadcast_event(topic, message) do
  case :httpc.request(
    :post,
    {~c"http://localhost:4000/api/mcp/exec",
     [{~c"Content-Type", ~c"application/json"}],
     ~c"application/json",
     Jason.encode!(%{tool: "blackboard.broadcast", args: %{topic: topic, message: message}})},
    [{:timeout, 5000}],
    []
  ) do
    {:ok, {{_, 200, _}, _, _}} -> :ok
    {:ok, {{_, status, _}, _, body}} -> {:error, {:http_error, status, body}}
    {:error, reason} -> {:error, {:connection_failed, reason}}
  end
end
```

---

## INTEGRATION WITH AIAD

### Manifest Entry
Add to `.aiad/manifest.toml`:
```toml
[policies.mycelialize_no_stubs]
id = "mycelialize-no-stubs"
name = "Mycelialize No-Stubs Policy"
classification = "MANDATORY"
enforcement = "ABSOLUTE"
applies_to = ["mycelialize*", "mycelialize-living*", "mycelialize-formal*"]
```

### Agent Enforcement
All agents executing `/mycelialize*` commands must:
1. Load this policy before execution
2. Run pre-execution stub detection
3. Fix all detected stubs during execution
4. Run post-execution validation
5. Reject any changes that violate policy

---

## AUDIT TRAIL

All `/mycelialize*` executions are logged:
- Command invoked
- Stubs detected (before)
- Stubs fixed (during)
- New stubs introduced (violation if any)
- Final validation result

Logs stored in: `.claude/audit/mycelialize-executions/`

---

**This policy is MANDATORY and takes effect IMMEDIATELY.**

**Zero tolerance for stubs, mocks, or placeholders in mycelialize commands.**

**All existing violations must be fixed upon encounter.**

---

*Policy Author*: ARCHER SUPREME DX DIRECTIVE
*Enforcement Authority*: COSMIC CLEARANCE
*Review Date*: N/A (Permanent Policy)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
