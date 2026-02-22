# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Prismatic Evil** is an experimental/educational dark epistemic research framework. Part of the Prismatic Platform umbrella project. Studies cognitive warfare, manipulation techniques, and deception patterns for AI safety research and psychological analysis.

**Author Context**: Created by a certified psychologist and researcher for serious academic study of adversarial epistemic systems.

## Build & Development Commands

```bash
# Development
mix deps.get                    # Fetch dependencies
mix compile                     # Compile
mix test                        # Run all tests
mix test.dark                   # Dark epistemic tests only
mix test.integration            # Integration tests
mix test.property               # Property-based tests

# Quality
mix quality                     # Format + Credo + Dialyzer
mix credo --strict              # Strict code analysis
mix dialyzer                    # Type checking

# Research
mix research.analyze            # Run analysis pipeline
mix research.report             # Generate research report

# Documentation
mix docs                        # Generate ExDoc
```

## Architecture

### Data-Driven Design

All patterns loaded from `priv/data/` JSON files:
- `cognitive_biases.json` - 42 cognitive biases with exploitation vectors
- `manipulation_techniques.json` - 48 manipulation techniques
- `deception_patterns.json` - 36 deception patterns

Access via `PrismaticEvil.Config`:
```elixir
Config.cognitive_biases()           # All biases
Config.get_bias("confirmation_bias") # Specific bias
Config.manipulation_techniques()     # All techniques
Config.all_linguistic_patterns()     # Aggregated patterns
```

### Module Structure

```
lib/prismatic_evil/
├── prismatic_evil.ex           # Main API facade
├── config.ex                   # Data-driven configuration
├── application.ex              # OTP Application
├── algorithms/
│   └── pattern_detector.ex     # Detection algorithms
├── dark_epistemic/             # Knowledge corruption
├── cognitive_warfare/          # Cognitive attacks
├── manipulation/               # Influence techniques
├── deception/                  # Deception patterns
├── exploitation/               # Vulnerability targeting
└── countermeasures/            # Defense mechanisms
```

### Mycelial Integration

Full integration with Prismatic umbrella apps:

| Dependency | Integration |
|------------|-------------|
| `prismatic_bifurcation` | Decision path corruption analysis |
| `prismatic_logic` | Formal logical analysis, fallacy detection |
| `prismatic_epistemic` | Knowledge structure analysis |
| `prismatic_deduction` | Reasoning pattern detection |
| `prismatic_manipulation` | Influence technique correlation |
| `prismatic_blackboard` | Shared state for multi-agent analysis |
| `prismatic_traits` | Behavioral trait modeling |
| `prismatic_algorithms` | Pattern detection algorithms |
| `prismatic_audit` | Research audit trails |

### Key APIs

```elixir
# Main analysis
PrismaticEvil.analyze(content, depth: :deep)
PrismaticEvil.detect_patterns(content)
PrismaticEvil.simulate_attack(type, profile)
PrismaticEvil.generate_defense(patterns)

# Pattern detection
PatternDetector.detect_linguistic_patterns(text)
PatternDetector.detect_temporal_patterns(messages)
PatternDetector.analyze_epistemic_network(kb)
PatternDetector.calculate_severity(detections)

# Domain-specific
DarkEpistemic.analyze(content)
CognitiveWarfare.detect(messages)
Manipulation.analyze_discourse(messages)
Deception.analyze_gaslighting(history)
```

## Testing

**NO MOCKS, NO STUBS** — All tests use real integrations.

Test helpers in `test/test_helper.exs`:
- `sample_manipulation_text(:type)` - Generate test content
- `sample_message_stream(:pattern)` - Generate message streams
- `sample_target_profile(:vulnerability)` - Generate profiles
- `sample_knowledge_base(:health)` - Generate knowledge bases

## Key Files

| File | Purpose |
|------|---------|
| `lib/prismatic_evil.ex` | Main API facade |
| `lib/prismatic_evil/config.ex` | Data-driven configuration |
| `lib/prismatic_evil/algorithms/pattern_detector.ex` | Core detection algorithms |
| `priv/data/*.json` | Pattern definitions (data-driven) |
| `docs/ethical_framework.md` | Research ethics |

## Ethical Constraints

This is a **research tool** — not for offensive use. All operations require research context. See `docs/ethical_framework.md` for full guidelines.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
