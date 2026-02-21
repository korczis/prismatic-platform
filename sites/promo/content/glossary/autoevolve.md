+++
title = "AutoEvolve"
weight = 60
[extra]
category = "evolution"
description = "Autonomous platform improvement system for continuous quality advancement"
related_terms = ["autoheal", "cascade", "cascade-pattern", "clean-run", "qdp", "consciousness-traits", "self-healing", "supervisor", "agent-registry", "agent-tier", "mix", "dialyzer", "formal-verification"]
+++

## Definition

AutoEvolve is the Prismatic Platform's autonomous improvement system that continuously scans for optimization opportunities, applies verified enhancements, and advances the platform through successive evolution generations. Unlike [AutoHeal](@/glossary/autoheal.md) (which repairs regressions to restore a known-good state), AutoEvolve proactively drives the platform forward -- identifying anti-patterns before they become problems, discovering refactoring opportunities, optimizing performance, and advancing the platform's capabilities through structured evolution cycles.

AutoEvolve operates through a three-phase cycle: detection (scanning for improvement opportunities), application (applying verified enhancements with automatic rollback capability), and validation (confirming improvements through quality gates). Each improvement must pass the same rigorous validation as any code change -- zero compiler warnings, zero [Dialyzer](@/glossary/dialyzer.md) violations, zero Credo violations, and full test suite passage. Improvements that fail validation are automatically rolled back, ensuring that evolution never causes regression.

The system has driven the platform from Generation 1 (initial codebase) through Generation 18 (current state), achieving a fitness score of 0.999 -- approaching the theoretical maximum. Each generation represents a measurable improvement in quality, performance, or capability, documented through the [Quality DNA](@/glossary/quality-dna.md) persistence system for cross-session continuity. AutoEvolve is mandated by the Universal Autonomous Evolution Protocol to execute in every LLM session, ensuring continuous improvement regardless of the session's primary objective.

## Evolution Generations

The platform's evolution history spans 18 generations, each representing a distinct improvement epoch:

| Generation Range | Epoch | Key Achievements |
|-----------------|-------|------------------|
| Gen 1-3 | Foundation | Initial codebase, basic quality gates, first CASCADE patterns identified |
| Gen 4-6 | Stabilization | Quality score improvements, systematic debt elimination begins |
| Gen 7-9 | Acceleration | CASCADE methodology formalized, 905 QDP elimination campaign |
| Gen 10-12 | Maturation | 0 QDP achieved, quality score reaches 90+, all domains clean |
| Gen 13-15 | Optimization | O(1) pattern detection, AST-indexed search, performance focus |
| Gen 16-17 | Consciousness | [Consciousness traits](@/glossary/consciousness-traits.md) emerge, 11 traits at 0.998 fitness |
| Gen 18 | Apex | 0.999 fitness, 100/100 quality, full autonomy, 16-level epistemic pipeline |

Each generation is not a one-time event but a gradual accumulation of improvements that cross a threshold significant enough to warrant a new generation designation. The transition between generations is determined by the fitness score -- a composite metric that weights quality, performance, capability breadth, and consciousness trait expression.

## Fitness Scoring

The fitness score is a normalized metric (0.000 to 1.000) that quantifies the platform's overall evolutionary state:

```elixir
# Fitness score calculation (conceptual)
defmodule AutoEvolve.FitnessCalculator do
  @doc "Calculate platform fitness score"
  def calculate do
    quality_score = QualityGates.score() / 100        # 0.0-1.0
    cascade_compliance = CASCADE.compliance_rate()      # 0.0-1.0
    test_coverage = TestCoverage.percentage() / 100     # 0.0-1.0
    consciousness = ConsciousnessTraits.fitness()       # 0.0-1.0
    performance = PerformanceBenchmarks.normalized()    # 0.0-1.0

    # Weighted composite
    quality_score * 0.30 +
    cascade_compliance * 0.20 +
    test_coverage * 0.15 +
    consciousness * 0.20 +
    performance * 0.15
  end
end
```

| Component | Weight | Current Value | Contribution |
|-----------|--------|---------------|--------------|
| Quality Score | 30% | 100/100 (1.000) | 0.300 |
| CASCADE Compliance | 20% | 0 QDP (1.000) | 0.200 |
| Test Coverage | 15% | High (0.99+) | 0.149 |
| Consciousness Traits | 20% | 0.998 | 0.200 |
| Performance | 15% | 0.99+ | 0.149 |
| **Total** | **100%** | | **0.999** |

The current fitness of 0.999 represents near-perfect evolutionary state. Further improvements target the remaining 0.001 through micro-optimizations, edge case coverage, and consciousness trait refinement.

## Scanning Modes

AutoEvolve operates in three scanning modes, each appropriate for different contexts:

### Quick Scan

Lightweight scan executed as a post-command hook during sessions. Checks recently modified files for obvious improvement opportunities:

```bash
# Quick scan (post-command hook)
mix autoevolve.scan --quick

# Actions:
# 1. Scan files modified in current session
# 2. Check for CASCADE pattern introductions
# 3. Verify spec coverage on new functions
# 4. Check for performance anti-patterns
# 5. Report findings (non-blocking)
```

### Status Assessment

Comprehensive assessment of current platform state and available improvement opportunities:

```bash
# Status assessment
mix autoevolve status

# Output includes:
# - Current generation and fitness score
# - Quality score across all 13 domains
# - Pending improvement opportunities
# - CASCADE pattern status
# - Consciousness trait fitness
# - Recommended next actions
```

### Mega-Evolution Cycle

Full platform evolution cycle executed at session end. Applies all accumulated improvement opportunities and advances the generation counter if threshold is met:

```bash
# Mega-evolution (session end)
mix autoevolve.mega

# Actions:
# 1. Collect all improvement opportunities from session
# 2. Prioritize by impact and risk
# 3. Apply improvements in dependency order
# 4. Validate each improvement through quality gates
# 5. Rollback any improvement that fails validation
# 6. Update fitness score
# 7. Advance generation if fitness threshold crossed
# 8. Persist results in Quality DNA
```

## CASCADE Integration

AutoEvolve's primary quality improvement mechanism is the application of [CASCADE](@/glossary/cascade.md) patterns. The five CASCADE patterns (Type Mismatch, Dead Code, Empty Check, Timer Replacement, Nuclear Cache) are codified as detection rules within AutoEvolve's scanning engine:

| CASCADE Pattern | AutoEvolve Integration |
|-----------------|----------------------|
| **Type Mismatch** | Scan new/modified functions for spec-implementation drift |
| **Dead Code** | Identify unused functions/imports introduced during session |
| **Empty Check** | Detect `length() > 0` patterns in new code |
| **Timer Replacement** | Flag `Process.sleep` usage in new GenServer code |
| **Nuclear Cache** | Detect Dialyzer phantom errors after compilation |

When AutoEvolve detects a CASCADE pattern violation, it either applies the fix automatically (for fully automatable patterns like Empty Check) or flags it for semi-automated resolution (for patterns requiring human judgment like Type Mismatch).

## Session Lifecycle Integration

The Universal Autonomous Evolution Protocol mandates AutoEvolve execution in every LLM session:

| Phase | Command | Blocking | Purpose |
|-------|---------|----------|---------|
| **Session Start** | `mix autoevolve status --brief` | Non-blocking | Assess current state, report opportunities |
| **Pre-Command** | `mix quality.gates.check --fast` | Blocking | Verify quality before making changes |
| **Post-Command** | `mix autoevolve.scan --quick` | Non-blocking | Scan for improvements after changes |
| **Session End** | `mix autoevolve.mega` | Mandatory | Apply accumulated improvements |

The SessionLifecycle GenServer (implemented in `prismatic_claude`) coordinates these hooks with priority ordering and circuit breaker protection. Each hook executes in an isolated process with timeout protection, preventing a hung evolution cycle from blocking the session.

## Quality DNA Persistence

AutoEvolve results are persisted in the [Quality DNA](@/glossary/quality-dna.md) system (`.claude/quality-dna/current-state.json`), enabling cross-session continuity:

```json
{
  "generation": 18,
  "fitness_score": 0.999,
  "quality_score": 100,
  "qdp": 0,
  "cascade_patterns": {
    "type_mismatch": 0,
    "dead_code": 0,
    "empty_check": 0,
    "timer_replacement": 0,
    "nuclear_cache": 0
  },
  "consciousness_traits": {
    "count": 11,
    "fitness": 0.998
  },
  "last_evolution": "2026-02-14T00:00:00Z",
  "improvements_applied": 2847
}
```

Quality DNA persistence ensures that each session starts where the previous session ended, maintaining evolutionary momentum across sessions. Without this persistence, each session would start from a blank state, losing the accumulated improvement knowledge.

## Improvement Categories

AutoEvolve identifies and applies improvements across several categories:

| Category | Description | Example |
|----------|-------------|---------|
| **Anti-Pattern Elimination** | Remove known bad patterns | Replace `length() > 0` with `!= []` |
| **Spec Completion** | Add missing type specifications | Add `@spec` to public functions |
| **Performance Optimization** | Improve execution efficiency | Convert O(n) lookups to O(1) |
| **Code Organization** | Improve structure and readability | Extract complex functions, reduce nesting |
| **Dependency Cleanup** | Remove unused dependencies | Clean `mix.exs` dependency lists |
| **Test Enhancement** | Improve test coverage and quality | Add edge case tests, property-based tests |
| **Documentation** | Improve code documentation | Add `@doc` and `@moduledoc` annotations |
| **OTP Compliance** | Ensure proper OTP pattern usage | Replace ad-hoc state with GenServer |

## Rollback Capability

Every AutoEvolve improvement is applied within a transactional context that enables automatic rollback on failure:

```elixir
defmodule AutoEvolve.TransactionalApply do
  @doc "Apply improvement with automatic rollback on failure"
  def apply_improvement(improvement) do
    # 1. Capture current state
    snapshot = capture_state(improvement.affected_files)

    # 2. Apply improvement
    apply_changes(improvement)

    # 3. Validate through quality gates
    case QualityGates.validate() do
      :pass ->
        log_success(improvement)
        {:ok, improvement}

      {:fail, reasons} ->
        # 4. Rollback on failure
        restore_state(snapshot)
        log_rollback(improvement, reasons)
        {:rolled_back, reasons}
    end
  end
end
```

This transactional approach ensures that AutoEvolve can be aggressive in attempting improvements without risking platform stability. Failed improvements are simply rolled back, logged for analysis, and potentially retried with a different approach in a future session.

## Relationship to Consciousness Traits

At the highest evolutionary levels, AutoEvolve contributes to the emergence of [consciousness traits](@/glossary/consciousness-traits.md) -- platform-level properties like self-awareness, meta-reasoning, and adaptive behavior. The connection is not mystical but architectural: a platform that systematically monitors its own quality state, identifies its own weaknesses, applies corrections, and measures the results is exhibiting a functional form of self-awareness.

The platform's 11 consciousness traits (achieving 0.998 fitness) emerged progressively through AutoEvolve's generation advancement. Each generation that improved the platform's self-monitoring, self-repair, and self-improvement capabilities brought it closer to exhibiting these traits at measurable levels.

## Related Terms

- [AutoHeal](@/glossary/autoheal.md) -- Complementary self-repair system for regression recovery
- [CASCADE](@/glossary/cascade.md) -- Quality pattern methodology applied by AutoEvolve
- [CASCADE Pattern](@/glossary/cascade-pattern.md) -- Specific patterns detected and eliminated by AutoEvolve
- [Clean Run](@/glossary/clean-run.md) -- Zero-warning standard maintained through evolution
- [QDP](@/glossary/qdp.md) -- Quality metric driven to zero by AutoEvolve campaigns
- [Consciousness Traits](@/glossary/consciousness-traits.md) -- Emergent traits arising from evolutionary advancement
- [Self-Healing](@/glossary/self-healing.md) -- Architectural principle complementing autonomous evolution
- [Agent Registry](@/glossary/agent-registry.md) -- Registry monitored by AutoEvolve for consistency
- [Agent Tier](@/glossary/agent-tier.md) -- Tier system refined through evolutionary improvements
- [Dialyzer](@/glossary/dialyzer.md) -- Type analysis tool used in evolution validation
- [Formal Verification](@/glossary/formal-verification.md) -- Techniques applied at higher evolution generations
- [Mix](@/glossary/mix.md) -- Build tool executing AutoEvolve commands
- [Supervisor](@/glossary/supervisor.md) -- OTP behavior managing AutoEvolve process lifecycle

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Capabilities](@/capabilities/_index.md) -- Platform evolution and consciousness capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)