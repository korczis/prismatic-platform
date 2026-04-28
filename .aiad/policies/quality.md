# AIAD Quality Policy — Doménová politika kvality (AIAD Quality Policy ENFORCED)

**Verze**: 2.2.0 (CZE bilingual upgrade 2026-04-28) — ŽÁDNÁ MILOST, ŽÁDNÉ POCHYBY VYNUCENO

## 🇨🇿 Manažerské shrnutí

Tato politika je doménová quality policy AIAD frameworku — kombinuje principy z TACH (testovací doktrína), DOCS (dokumentační standard) a PERF (výkonové zábrany) do jednotné kvalitativní vrstvy specifické pro AIAD agentní ekosystém. Slouží jako reference pro development workflow všech agentů, příkazů a AIAD nástrojů.

Klíčové požadavky: každý nový AIAD agent v `.aiad/agents/<doména>/<jméno>.agent.md` musí mít validní YAML frontmatter (name, description, role, capabilities, system prompt template), musí být discovery-validated přes `mix aiad.index --dry-run`, musí mít hand-crafted test ve `test/aiad/<doména>/<jméno>_test.exs` pokrývající typické use-cases a edge cases. Bez těchto requirements pre-commit hook commit blokuje.

Pro AIAD příkazy: každý příkaz v `.aiad/commands/<jméno>.cmd.md` musí mít specifikaci s parameter schemou, expected behavior, error handling, a integration tests. Příkazy bez testů jsou považovány za experimental a CI gate blokuje jejich produkční použití.

Politika také definuje quality metrics pro AIAD ecosystem health — agent invocation success rate, average response latency, context utilization efficiency, error categorization. Tyto metriky se sledují přes telemetry events a vizualizují v Quality Dashboard na `/hub/quality-reports`. Pokud klíčová metrika klesne pod baseline, alert ovi do Slack.

Cross-pillar dependencies: NMND (žádné stub agenty), NCLB (každé tvrzení agenta evidence-backed), KNOW (každý nový agent má glossary entry vysvětlující jeho doménu).

## Original English specification

**Version**: 2.1.0 (original) - NO MERCY, NO DOUBTS Enforcement
**Last Updated**: 2025-12-22
**Enforcement Level**: MANDATORY P0 - No Exceptions
**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

This policy defines **MANDATORY** quality standards and progressive elimination requirements for ALL AIAD operations under the **NO MERCY, NO DOUBTS** doctrine.

## NO MERCY Quality Principles

| Principle | Enforcement |
|-----------|-------------|
| **Zero Tolerance** | No incomplete implementations, no quality violations |
| **Complete Execution** | Finish completely or do not deliver |
| **No Excuses** | Fix immediately, never defer to "later" |
| **Verified Results** | All claims backed by tests and verification |

## 🚨 MANDATORY Progressive Quality Debt Elimination

**EVERY AIAD agent operation MUST eliminate quality debt using UNIFIED ADAPTIVE SCALING**

### Progressive Elimination Requirements (P0 - ABSOLUTE)

```
Total Quality Debt Points (QDP) = TODO Points + Static Analysis Points

TODO Points:
- TODO without ticket: 2 QDP
- TODO with ticket: 1 QDP

Static Analysis Points:
- Critical warning: 2 QDP
- Standard warning: 1.5 QDP
- Minor violation: 1 QDP
```

### Adaptive Scaling Enforcement Rules

| Total QDP | Per-Session Quota | Phase | Strategy | ENFORCEMENT |
|-----------|-------------------|-------|----------|-------------|
| **>500** | **30 QDP** | Crisis | Emergency cleanup | MANDATORY |
| **300-500** | **20 QDP** | Aggressive | Heavy elimination | MANDATORY |
| **150-300** | **15 QDP** | Accelerated | Fast reduction | MANDATORY |
| **75-150** | **10 QDP** | Standard | Balanced approach | MANDATORY |
| **<75** | **ALL remaining** | Final Push | Zero tolerance | MANDATORY |

### Mandatory Verification Protocol

**BEFORE marking ANY task as complete**:

1. ✅ **Scan** codebase for TODOs: `find . -name "*.ex" -o -name "*.exs" | xargs grep -n "# TODO"`
2. ✅ **Scan** for static analysis violations: language-specific linters
3. ✅ **Calculate** total QDP (TODOs + violations)
4. ✅ **Determine** required quota based on total QDP
5. ✅ **Select** quality debt items meeting quota
6. ✅ **Implement** solutions for all selected items
7. ✅ **Remove** TODO comments and fix violations
8. ✅ **Verify** all quality gates pass
9. ✅ **Document** in project-specific elimination log
10. ✅ **Confirm** QDP quota met with calculations

**If ANY checkbox is unchecked → Task is INCOMPLETE**

## Compilation Standards

- **Zero warnings** in all compilation modes (dev/test/prod)
- All code must pass static analysis
- No deprecated API usage

## 🔒 MANDATORY Regression Test Enforcement

**EVERY bug fix and error correction MUST include comprehensive regression tests**

### Regression Test Requirements (P0 - ABSOLUTE)

**BEFORE fixing ANY bug, warning, or error**:

1. ✅ **Create failing test** that reproduces the exact issue
2. ✅ **Implement comprehensive test coverage** for the affected component
3. ✅ **Include edge cases** and boundary conditions
4. ✅ **Add property-based tests** for critical functions
5. ✅ **Verify test fails** before implementing the fix
6. ✅ **Implement the fix**
7. ✅ **Verify test passes** after the fix
8. ✅ **Add to CI/CD pipeline** to prevent future regressions

### Automatic Regression Prevention

**ALL quality debt elimination MUST be covered by regression tests**:

- **TODO elimination**: Test the completed functionality
- **Warning fixes**: Test the corrected behavior
- **Static analysis fixes**: Test the improved code paths
- **Performance fixes**: Benchmark tests to prevent degradation

**If ANY bug returns after being fixed → MANDATORY root cause analysis and enhanced test coverage**

## Testing Requirements

- Test coverage ≥ 85% for new code (≥ 100% for bug fixes)
- All tests must pass before merge
- Property-based tests for critical paths
- Regression tests for ALL bug fixes (MANDATORY)

## Code Style

- Follow language-specific style guides
- Use linters and formatters
- Consistent naming conventions

## Documentation

- All public APIs must be documented
- Complex logic requires inline comments
- Update CHANGELOG for user-facing changes

## Performance

- No blocking operations in hot paths
- Memory-safe patterns only
- Profile performance-critical code

## Security

- No secrets in code or logs
- Input validation on all boundaries
- Follow least-privilege principle

## 🎯 Quality Debt Elimination Pattern Library

**Reference the validated pattern library for systematic debt elimination**:

### Parser Error Prevention Patterns
- **Regex Sigil Correction**: Use `~r/pattern/` not `/pattern/`
- **Map Key Validation**: Use `"hyphenated-key"` not `hyphenated-key:`
- **Code Block Integrity**: Verify merge conflict markers removed

### CASCADE Effect Patterns (10-20x leverage)
- **Type Consistency CASCADE**: Fix foundation function return types
- **Length Check CASCADE**: Replace `length(list) > 0` with `[_ | _] = list`
- **Mock Data CASCADE**: Use realistic mock data structures
- **Natural Compiler CASCADE**: Clean builds reveal true warning count

### Function Refactoring Templates
- **Large Function Decomposition**: Extract helpers for > 50 LOC functions
- **Nested Conditional Extraction**: Flatten with `with` chains
- **Duplication Extraction**: DRY principle for 2+ occurrences
- **Complex Expression Simplification**: Named functions for readability
- **Error Handling Normalization**: Consistent `{:error, reason}` format

### Quality Gate Enforcement
- **Zero-Warning Policy**: `mix compile --warnings-as-errors --force`
- **TODO Compliance**: `TODO(TICKET-123): Description [priority:X]`
- **Static Analysis**: `mix credo --strict` + language-specific linters
- **Test Coverage**: 85% minimum (100% for bug fixes)

### Pattern Library References
- **[Quality Debt Elimination Patterns](.claude/patterns/quality-debt-elimination-patterns.md)**
- **[Function Refactoring Templates](.claude/patterns/function-refactoring-templates.md)**
- **[CASCADE Effect Patterns](.claude/patterns/archer-supreme-cascade-patterns.md)**
- **[Map Access Safety Patterns](.aiad/patterns/map-access-safety.md)** (NEW)

---

## 🗺️ UnsafeMapAccess Elimination Policy (ENFORCED)

**BRACKET MAP ACCESS (`map[:key]`) IS A CREDO VIOLATION**

### Policy Statement

All bracket-style map access patterns (`map[:key]`) MUST be replaced with safe `Map.get/2` or `Map.get/3` calls to ensure explicit nil handling and code clarity.

### Violation Categories

| Category | Pattern | Risk | Action |
|----------|---------|------|--------|
| Simple Access | `map[:key]` | Low | AUTO: `Map.get(map, :key)` |
| Scalar Default | `map[:key] \|\| 5` | Low | AUTO: `Map.get(map, :key, 5)` |
| Chained Access | `struct.field[:key]` | Medium | MANUAL: Review context |
| Interpolation | `"#{map[:key]}"` | Medium | MANUAL: Review nil handling |
| Capture | `& &1[:key]` | Medium | MANUAL: Review syntax |
| Multi-Bracket | `map[:a][:b]` | High | MANUAL: Use `get_in/2` |
| Func Default | `map[:key] \|\| f()` | High | MANUAL: Consider lazy eval |

### QDP Impact

- **UnsafeMapAccess violation**: 2 QDP each
- **Current platform state**: ~3,132 violations = 6,264 QDP

### Automation Guidelines

**Safe to Automate (60% of violations)**:
- Simple `var[:key]` patterns (not chained)
- Scalar defaults: integers, atoms, booleans, nil, `%{}`, `[]`
- Not inside string interpolation
- Not in capture shorthand

**Requires Manual Review (40% of violations)**:
- Chained access: `struct.field[:key]`
- String interpolation: `"#{data[:key]}"`
- Capture shorthand: `& &1[:key]`
- Complex defaults (lists, maps, function calls)
- Multi-bracket: `data[:key1][:key2]`

### Enforcement Commands

```bash
# Analyze violations
mix run scripts/unsafe_map_access_transformer.exs --analyze

# Preview transformations
mix run scripts/unsafe_map_access_transformer.exs --dry-run

# Execute safe transformations
mix run scripts/unsafe_map_access_transformer.exs --no-dry-run --batch=50

# Credo check
mix credo --strict --only Credo.Check.Regression.UnsafeMapAccess
```

### Related Resources

- **Agent**: `.aiad/agents/unsafe-map-access-specialist.agent.md`
- **Patterns**: `.aiad/patterns/map-access-safety.md`
- **Script**: `scripts/unsafe_map_access_transformer.exs`
- **Command**: `/eliminate-unsafe-access`

---

## 🎯 Type System Stability Achievement (2026-03-11)

**MILESTONE**: Complete type system stabilization with permanent architectural guarantees

### Type System Components Stabilized

| Component | File | Status | Test Coverage |
|-----------|------|--------|---------------|
| **API Response Types** | `apps/prismatic_web/lib/prismatic_web/types/api_response_types.ex` | ✅ STABLE | 100% |
| **Glossary Types** | `apps/prismatic_web/lib/prismatic_web/types/glossary_types.ex` | ✅ STABLE | 100% |

### Key Achievements

1. **Comprehensive Error Handling**: All type constructors provide detailed error information
2. **Strong Invariants**: Illegal states are unrepresentable at compile time
3. **Validation at Boundaries**: All external input goes through validated type constructors
4. **Regression Protection**: 100% test coverage prevents future type system regressions
5. **Performance Optimization**: Type validation benchmarked and optimized

### Testing Standards Enhanced

**MANDATORY for Type System Components**:
- Property-based testing for type constructors
- Regression tests for all type system fixes
- Error path testing coverage
- Performance benchmarking for validation operations
- Comprehensive doctest coverage

### Type System Testing Pattern

```elixir
# Required pattern for type system regression tests
test "regression: type constructor handles invalid input safely" do
  # Reproduce the exact issue that was fixed
  invalid_input = create_problematic_input()

  # Verify graceful error handling
  assert {:error, detailed_reason} = TypeModule.new_type(invalid_input)
  assert is_binary(detailed_reason)
end

property "type validation maintains invariants" do
  check all input <- arbitrary_input_generator() do
    case TypeModule.new_type(input) do
      {:ok, validated} -> assert valid_type?(validated)
      {:error, reason} -> assert is_binary(reason)
    end
  end
end
```

---

*This is a declarative policy. Enforcement is handled by quality gates and CI/CD.*
*Pattern library integration: 2025-11-28*
*UnsafeMapAccess policy added: 2025-11-28*
*Type System Stability milestone: 2026-03-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
