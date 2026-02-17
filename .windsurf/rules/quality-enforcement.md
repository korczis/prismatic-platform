# Quality Enforcement Rules

**Trigger**: Manual (@quality-gates)
**Mode**: Manual

## Quality Debt Points (QDP)
```
Total QDP = TODO Points + Credo Points

TODO Points:
- TODO without ticket: 2 QDP
- TODO with ticket: 1 QDP

Credo Points:
- Warning: 2 QDP
- Refactoring: 1.5 QDP
- Readability: 1 QDP

Target: 0 QDP
```

## Mandatory Verification
```bash
# Run ALL before commit
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors
mix credo --strict
mix quality.gates
mix test
```

## Static Analysis Violations

### Memory Safety (Auto-Fail)
```elixir
# FORBIDDEN - memory leak
String.to_atom(user_input)

# REQUIRED
String.to_existing_atom(user_input)
```

### Timing Violations (Auto-Fail)
```elixir
# FORBIDDEN in lib/
Process.sleep(1000)

# ALLOWED alternatives
Process.send_after(self(), :timeout, 1000)
:timer.apply_after(1000, Module, :function, [])
```

### TODO Format
```elixir
# Good
# TODO(PLAT-123): Description [priority:high]

# Bad - will be flagged
# TODO: fix this later
```

## Pre-Commit Checklist
- [ ] Zero compilation warnings
- [ ] Zero Credo violations
- [ ] All tests pass
- [ ] Quality gates pass
- [ ] No forbidden patterns
- [ ] Type specs on public functions

## Response Protocol
1. Run quality scan first
2. Identify all violations
3. Fix systematically
4. Verify all gates pass
5. Report QDP reduction

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
