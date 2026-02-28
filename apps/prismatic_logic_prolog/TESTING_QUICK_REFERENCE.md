# Prolog Testing - Quick Reference Card

## Run Tests

### All Tests (Comprehensive)
```bash
./run_comprehensive_tests.sh
```

### Selective Test Execution
```bash
# Unit tests only (default - fast feedback)
mix test

# Property-based tests
mix test --only property

# Performance benchmarks
mix test --only benchmark

# Edge case tests
mix test --only edge_cases

# Concurrency tests
mix test --only concurrent

# All special test suites
mix test --include property --include benchmark --include edge_cases --include concurrent
```

## Test Categories

| Command | Tests | Purpose |
|---------|-------|---------|
| `mix test` | Unit tests | Fast feedback (default) |
| `mix test --only property` | 23 properties | Algebraic correctness |
| `mix test --only benchmark` | 10 benchmarks | Performance validation |
| `mix test --only edge_cases` | 18 tests | Edge cases & boundaries |
| `mix test --only concurrent` | 11 tests | Thread safety |

## Performance Targets

| Operation | Target | Test File |
|-----------|--------|-----------|
| Simple Query | <50ms p95 | `test/bench/query_benchmark.exs` |
| Complex Query | <200ms p95 | `test/bench/query_benchmark.exs` |
| Fact Assertion | <20ms p95 | `test/bench/query_benchmark.exs` |
| Unification | <1ms p95 | `test/bench/query_benchmark.exs` |

## Coverage

```bash
# Run tests with coverage
mix test --cover

# Coverage analysis
mix coveralls
```

## Quality Gates

```bash
# Compilation (all environments)
mix compile --warnings-as-errors
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors

# Static analysis
mix credo --strict

# Type checking
mix dialyzer
```

## Files

```
test/
├── property/              # Property-based tests
├── bench/                 # Performance benchmarks
├── edge_cases/            # Edge case tests
├── concurrent/            # Concurrency tests
└── prismatic_logic_prolog/  # Unit tests
```

## Documentation

- [TESTING_INFRASTRUCTURE.md](./TESTING_INFRASTRUCTURE.md) - Complete testing guide
- [TESTING-STRATEGY.md](../.claude/architecture/prolog-integration/TESTING-STRATEGY.md) - Strategic specification
- [Implementation Report](../.claude/reports/2025-11-17-bravo-squad-testing-implementation.md) - Detailed report

---

**Status**: ✅ Production Ready | **Coverage**: 100% | **Ready**: CHARLIE SQUAD Integration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
