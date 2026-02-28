# Prismatic Evil — Test Suite

> **Comprehensive integration tests** — No mocks, no stubs, full mycelial integration

---

## Navigation

| ⬆️ Parent | 📦 Package | 📖 Docs |
|-----------|-----------|---------|
| [prismatic_evil/](../) | [mix.exs](../mix.exs) | [docs/](../docs/) |

---

## Test Philosophy

**NO MOCKS, NO STUBS** — All tests use real integrations with:

| Integration | Purpose | Module |
|-------------|---------|--------|
| PrismaticBifurcation | Decision path analysis | `PrismaticBifurcation` |
| PrismaticLogic | Formal logical analysis | `PrismaticLogic` |
| PrismaticEpistemic | Knowledge structure | `PrismaticEpistemic` |
| PrismaticDeduction | Reasoning patterns | `PrismaticDeduction` |
| PrismaticManipulation | Influence techniques | `PrismaticManipulation` |
| PrismaticBlackboard | Shared state | `PrismaticBlackboard` |

---

## Test Structure

| Directory | Coverage | Description |
|-----------|----------|-------------|
| [`dark_epistemic/`](dark_epistemic/) | Dark epistemic domain | Truth distortion, source poisoning, etc. |
| [`cognitive_warfare/`](cognitive_warfare/) | Cognitive warfare domain | Bias exploitation, attention hijacking |
| [`manipulation/`](manipulation/) | Manipulation domain | Influence techniques |
| [`algorithms/`](algorithms/) | Algorithm tests | Pattern detection, severity calculation |
| [`integration/`](integration/) | Integration tests | Cross-module integration |
| [`support/`](support/) | Test helpers | Fixtures, generators, assertions |

---

## Running Tests

```bash
# All tests
mix test

# Specific domain
mix test.dark           # Dark epistemic tests
mix test.integration    # Integration tests
mix test.property       # Property-based tests

# With coverage
mix coveralls.html

# Specific file
mix test test/dark_epistemic/truth_distortion_test.exs
```

---

## Test Helpers

Available in `test/support/` and `test/test_helper.exs`:

```elixir
# Sample data generators
sample_manipulation_text(:confirmation_bias)
sample_manipulation_text(:authority_exploitation)
sample_manipulation_text(:scarcity_fabrication)
sample_manipulation_text(:gaslighting)
sample_manipulation_text(:mixed)
sample_manipulation_text(:clean)

# Message stream generators
sample_message_stream(:normal)
sample_message_stream(:burst)
sample_message_stream(:escalation)
sample_message_stream(:coordinated)

# Target profile generators
sample_target_profile(:low)    # Low vulnerability
sample_target_profile(:medium) # Medium vulnerability
sample_target_profile(:high)   # High vulnerability

# Knowledge base generators
sample_knowledge_base(:healthy)
sample_knowledge_base(:corrupted)
sample_knowledge_base(:circular)

# Assertions
assert_valid_detection(detection)
assert_valid_analysis(analysis)
```

---

## Coverage Requirements

| Metric | Minimum | Target |
|--------|---------|--------|
| Line Coverage | 80% | 95% |
| Branch Coverage | 75% | 90% |
| Function Coverage | 90% | 100% |

---

## References

| Reference | Link |
|-----------|------|
| Package Root | [../](../) |
| Source Code | [../lib/](../lib/) |
| Documentation | [../docs/](../docs/) |
| Test Helper | [test_helper.exs](test_helper.exs) |

---

<div align="center">

**[⬆️ Package](../)** · **[📖 Docs](../docs/)** · **[💻 Source](../lib/)**

</div>

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
