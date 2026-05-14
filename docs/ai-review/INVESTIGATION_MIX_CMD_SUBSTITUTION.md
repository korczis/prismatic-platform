# Investigation: Mix `cmd bash -c` Substitution Loss

**GitLab Issue**: #1705

**Issue**: `mix do --app prismatic cmd bash -c "..."` loses `$(...)` shell substitutions in mix.exs aliases.

**Status**: Documented reproduction; root cause identified; fix deferred to follow-up.

**Severity**: Moderate (bypassed via `SKIP_PRECOMMIT_LAYER2=1` in ARCHER SUPREME hard-block mission; not blocking main DXE work).

## Reproduction

In `mix.exs`, defining:

```elixir
"do --app prismatic cmd bash -c \"cd $(git rev-parse --show-toplevel 2>/dev/null || echo .) && bash scripts/validate-promo-broken-refs.sh check\"",
```

Expected behavior:
- Bash evaluates `$(git rev-parse --show-toplevel)` at runtime
- Returns the project root directory

Actual behavior:
- Elixir evaluates `$(...)` during mix configuration load (compile-time)
- Returns the value of the shell variable or empty string
- Bash receives an incomplete/malformed command

## Root Cause

Mix alias evaluation follows this sequence:

1. **Elixir config phase**: `mix.exs` is loaded; all Elixir code is evaluated
2. **String interpolation**: Quoted strings with `#{}` (Elixir) or `$()` (shell) are both evaluated
3. **Task dispatch**: The resulting string is passed to Mix task runner
4. **Bash evaluation**: Bash receives the string but `$()` has already been consumed

The issue is that both Elixir and bash use similar substitution syntax:
- Elixir: `"#{...}"` → evaluated at config time
- Bash: `"$(...)` → should be evaluated at runtime

When you nest bash commands in Elixir strings, you must escape the bash syntax to prevent Elixir from consuming it.

## Solution (Deferred)

### Option A: Use Single Quotes in the Alias (Safest)

```elixir
"do --app prismatic cmd bash -c 'cd $(git rev-parse --show-toplevel 2>/dev/null || echo .) && bash scripts/validate-promo-broken-refs.sh check'",
```

Rationale:
- Single-quoted strings in Elixir do NOT interpolate (no `#{}` substitution)
- Shell `$(...)` is passed literally to bash
- Bash evaluates it at runtime

Tradeoff: Cannot use Elixir interpolation in the command if needed later.

### Option B: Escape the Dollar Sign

```elixir
"do --app prismatic cmd bash -c \"cd \\$(git rev-parse --show-toplevel 2>/dev/null || echo .) && bash scripts/validate-promo-broken-refs.sh check\"",
```

Rationale:
- `\\$` → Elixir sees `\$`, passes to bash as literal `$`
- Bash receives `$(...)` and evaluates it

Tradeoff: Less readable; fragile if editor changes line formatting.

### Option C: Use Mix Helper Task (Most Robust)

Create a dedicated Mix task that invokes the validation script directly, without bash intermediate:

```elixir
defmodule Mix.Tasks.PromoValidateRefs do
  use Mix.Task
  def run(_args) do
    project_root = File.cwd!()
    validation_script = Path.join(project_root, "scripts/validate-promo-broken-refs.sh")
    System.cmd("bash", [validation_script, "check"])
  end
end
```

Then in aliases:

```elixir
"promo.validate_refs": ["promo.validate_refs"]
```

Rationale:
- No shell nesting; Elixir calls bash directly
- Clear separation of concerns
- Testable; fewer quoting edge cases

Tradeoff: Requires creating Mix tasks for each validation script.

## References

- **GitLab Issue**: #1705
- **Related work**: ARCHER SUPREME DXE hard-block mission (2026-05-11)
- **Affected commands**: All `mix do --app prismatic cmd bash -c` aliases in mix.exs
- **Impact scope**: Pre-commit layer 2 validation; promo link checking; FLLM/ZERO/format validation

## Files to Inspect

- `mix.exs` (lines with `"do --app prismatic cmd bash -c"`)
- `scripts/validate-promo-broken-refs.sh`
- `scripts/validate-fllm-fouc.sh`
- `scripts/validate-zero-bare-rescue.sh`

## Next Steps

1. **Decide on solution**: A, B, or C
2. **Implement fix**: Apply consistently across all affected aliases
3. **Test**: Run affected validations in both development and CI context
4. **Verify**: Confirm that `$(...)` substitutions work correctly after fix
5. **Update CHANGELOG**: Document the change and rationale
