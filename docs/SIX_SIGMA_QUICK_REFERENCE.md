# Six Sigma Quality Gates - Quick Reference

**Version**: 1.0.0 | **Status**: Production | **Target**: 100/100 Quality Score

---

## Essential Commands

```bash
# Full validation (RECOMMENDED)
mix quality.gates

# With verbose output
mix quality.gates --verbose

# Quick pre-commit check
mix compile --warnings-as-errors --force && mix credo --strict && mix test
```

---

## The 13 Quality Domains

| Domain | Command | Fix Pattern |
|--------|---------|-------------|
| Memory Safety | `mix quality.memory_safety` | `String.to_atom` -> `String.to_existing_atom` |
| Timing Patterns | `mix quality.timing_patterns` | `Process.sleep` -> `Process.send_after` |
| TODO Format | `mix quality.todo_triage` | `# TODO:` -> `# TODO(PLAT-XXX):` |
| Compilation | `mix compile --warnings-as-errors` | Remove unused vars/functions |
| Credo | `mix credo --strict` | Follow style guide |
| Dialyzer | `mix dialyzer` | Add/fix @spec annotations |
| Typespec | `mix quality.typespec_coverage` | Add @spec to public functions |
| Formatting | `mix format --check-formatted` | Run `mix format` |
| Tests | `mix test --cover` | Fix failing tests |

---

## Common Fixes

### Memory Safety
```elixir
# BAD
String.to_atom(user_input)

# GOOD
String.to_existing_atom(validated_input)
```

### Timing Patterns
```elixir
# BAD
Process.sleep(1000)

# GOOD
Process.send_after(self(), :continue, 1000)
```

### TODO Format
```elixir
# BAD
# TODO: fix this

# GOOD
# TODO(PLAT-123): Implement caching [priority:high]
```

### Typespec
```elixir
# BAD
def process(data) do ...

# GOOD
@spec process(map()) :: {:ok, result()} | {:error, term()}
def process(data) do ...
```

---

## Exit Codes

| Code | Meaning | Action |
|------|---------|--------|
| `0` | All gates passed | Commit allowed |
| `1` | Gate(s) failed | Fix before commit |
| `2` | Critical failure | Immediate fix required |

---

## Quality Score

| Score | Status | Action |
|-------|--------|--------|
| 95-100 | EXCELLENT | Maintain |
| 80-94 | GOOD | Address warnings |
| 60-79 | FAIR | Prioritize fixes |
| <60 | CRITICAL | Immediate attention |

---

## Nuclear Cache Reset (Dialyzer Issues)

```bash
rm -rf _build/dev/lib/YOUR_APP/ebin
rm -rf priv/plts/dialyzer.plt
mix dialyzer
```

---

## Pre-Commit Hook Setup

```bash
./scripts/setup-quality-gates.sh
```

---

## CI/CD Gate Requirements

All PRs must pass:
1. Zero compilation warnings (all environments)
2. Zero Credo strict violations
3. Zero Dialyzer errors
4. All tests passing
5. 90%+ typespec coverage

---

**Doctrine**: NO MERCY, NO DOUBTS | **Target**: 100/100 | **Standard**: Six Sigma (3.4 DPMO)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
