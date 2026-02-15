+++
title = "/quality-evolve"
weight = 570
[extra]
category = "Evolution"
description = "Quality-focused evolution targeting specific quality domains"
syntax = "/quality-evolve [options]"
authority = "L3"
agent = "evolution-orchestrator"
status = "Production"
usage = "medium"
+++

## Overview

**/quality-evolve** is a production command in the **Evolution** category of the Prismatic Platform. It drives targeted evolution cycles focused on improving specific [quality domains](@/glossary/quality-domains.md), systematically identifying quality deficiencies, generating improvement candidates, validating their effectiveness through automated testing, and promoting successful improvements into the production codebase. Unlike general-purpose evolution commands such as [/evolve](@/commands/evolve.md), which operate across the entire platform, `/quality-evolve` concentrates its efforts on a single quality domain per execution cycle, enabling deeper analysis and more effective improvements.

This command operates under the **L3** authority level and is executed by the `evolution-orchestrator` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The L3 authority level grants the command permission to modify source code, update quality configurations, and trigger compilation and test cycles as part of the evolution process.

The Prismatic Platform tracks quality across 13 domains: Dialyzer, [Credo](@/glossary/credo.md), Compilation, DateTime Precision, Guard Functions, `@impl` Coverage, Memory Safety, Performance, Regression Prevention, Timing Patterns, TODO Management, Typespec Coverage, and Unsafe Map Access. Each domain has specific metrics, detection rules, and improvement strategies. `/quality-evolve` encapsulates the domain-specific knowledge needed to improve any of these 13 areas.

## Architecture

The quality evolution system operates as a feedback loop: measure, analyze, generate improvements, test, and promote.

### Evolution Loop Architecture

```
              /quality-evolve
                    |
           Domain Selector
                    |
           Quality Measurer
                    |
          +--------+--------+
          |        |        |
       Defect   Pattern   Benchmark
       Scanner  Analyzer  Collector
          |        |        |
          +--------+--------+
                    |
          Improvement Generator
                    |
          +--------+--------+
          |        |        |
       Code     Config    Pattern
       Fixer    Tuner     Propagator
          |        |        |
          +--------+--------+
                    |
           Validation Gate
                    |
          +--------+--------+
          |        |        |
       Compile   Test     Quality
       Check     Suite    Score
          |        |        |
          +--------+--------+
                    |
           Promotion Decision
```

### Domain-Specific Strategies

| Domain | Strategy | Typical Improvement Per Cycle |
|--------|----------|------------------------------|
| **Dialyzer** | Type annotation addition, spec correction | 5-20 violations fixed |
| **Credo** | Code style normalization, complexity reduction | 10-50 issues resolved |
| **Compilation** | Warning elimination, deprecation updates | 2-10 warnings fixed |
| **Memory Safety** | Unsafe access replacement, guard addition | 3-15 patterns fixed |
| **Typespec Coverage** | `@spec` generation from runtime analysis | 10-30 specs added |
| **Performance** | Hot path optimization, query tuning | 5-15% improvement |
| **Guard Functions** | Guard clause addition for public functions | 5-20 guards added |

## Usage

```bash
# Evolve all quality domains (one cycle each)
/quality-evolve

# Evolve specific domain
/quality-evolve --domain dialyzer

# Evolve with specific iteration count
/quality-evolve --domain credo --iterations 5

# Dry run showing proposed improvements
/quality-evolve --domain memory-safety --dry-run

# Evolve with aggressive improvement strategy
/quality-evolve --domain typespec --strategy aggressive

# Evolve specific application only
/quality-evolve --domain compilation --app prismatic_web

# Show current quality scores per domain
/quality-evolve --status

# Evolve with detailed progress reporting
/quality-evolve --domain performance --verbose
```

### Practical Examples

```bash
# Fix all Dialyzer violations across the platform
/quality-evolve --domain dialyzer --iterations 10 --strategy aggressive

# Improve typespec coverage for a specific application
/quality-evolve --domain typespec --app prismatic_api --strategy targeted

# Run safe evolution cycle with preview
/quality-evolve --domain memory-safety --dry-run --verbose

# Multi-domain evolution campaign
/quality-evolve --domains dialyzer,credo,typespec --iterations 3
```

## Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `--domain` | `string` | all | Quality domain to target |
| `--domains` | `string` | all | Comma-separated list of domains |
| `--app` | `string` | all | Specific umbrella application to evolve |
| `--iterations` | `integer` | 3 | Number of evolution cycles per domain |
| `--strategy` | `enum` | `balanced` | Evolution strategy: `conservative`, `balanced`, `aggressive`, `targeted` |
| `--dry-run` | `flag` | false | Show proposed improvements without executing |
| `--status` | `flag` | false | Display current quality scores |
| `--verbose` | `flag` | false | Detailed progress reporting |
| `--max-changes` | `integer` | 50 | Maximum code changes per cycle |
| `--rollback-on-regression` | `flag` | true | Rollback if quality score decreases |
| `--commit` | `flag` | false | Auto-commit improvements after validation |
| `--report` | `path` | none | Export evolution report to file |

## Execution Flow

### Phase 1: Domain Assessment

The target domain is assessed for current quality score, violation count, and improvement potential. Historical trends are analyzed to identify whether the domain is improving, stable, or degrading.

### Phase 2: Defect Scanning

Domain-specific scanners identify all current violations, categorize them by severity and fixability, and rank them by expected improvement impact.

### Phase 3: Improvement Generation

Based on the scan results, the improvement generator creates code modifications:

- **Automated Fixes** -- Deterministic corrections for well-understood patterns (e.g., adding missing `@spec`)
- **Heuristic Fixes** -- Best-effort corrections based on pattern analysis (e.g., reducing function complexity)
- **Configuration Updates** -- Tuning domain-specific settings for stricter enforcement

### Phase 4: Validation

Every proposed improvement passes through a validation gate:

1. **Compilation Check** -- `mix compile --warnings-as-errors` must pass
2. **Test Suite** -- All existing tests must continue to pass
3. **Quality Score** -- Domain quality score must not decrease
4. **Cross-Domain Impact** -- Changes must not introduce violations in other domains

### Phase 5: Promotion

Validated improvements are applied to the codebase. If `--commit` is enabled, changes are automatically committed with conventional commit messages. Quality DNA is updated to reflect the new state.

## Integration Points

| Component | Integration Type | Description |
|-----------|-----------------|-------------|
| [/quality-gates](@/commands/quality-gates.md) | Enforcement | Improvements validated against quality gates |
| [/quality-unified](@/commands/quality-unified.md) | Peer | Unified quality assessment feeds into evolution targets |
| [/quality-hbfs](@/commands/quality-hbfs.md) | Peer | Hottest-bug-first prioritization guides evolution |
| [/evolve](@/commands/evolve.md) | Framework | Part of broader ecosystem evolution |
| [/regression-check](@/commands/regression-check.md) | Validation | Regression checks validate improvements |
| [Quality Gates](@/glossary/quality-gates.md) | Enforcement | Gate compliance required for promotion |
| [Telemetry](@/glossary/telemetry.md) | Monitoring | Evolution metrics and quality trends |
| [NABLA Infinity](@/glossary/nabla-infinity.md) | Epistemic | Evidence-based improvement decisions |

## Best Practices

### Domain Prioritization

Focus on domains with the highest violation counts first. A single cycle targeting the domain with 50+ violations yields more improvement than spreading effort across domains with 2-3 violations each.

### Conservative First

Always start with `--strategy conservative` for unfamiliar domains. Conservative mode makes only high-confidence, well-tested improvements. Upgrade to `balanced` or `aggressive` once you understand the domain's improvement patterns.

### Iteration Count

Three iterations is usually optimal. The first iteration addresses the lowest-hanging fruit, the second handles moderate-difficulty improvements, and the third reaches diminishing returns. Additional iterations beyond 5 rarely produce meaningful gains.

### Cross-Domain Awareness

Quality domains are interconnected. Improving Dialyzer compliance often requires adding typespecs (affecting the Typespec Coverage domain). Use `--domains` to evolve related domains together.

## Error Handling

| Error Code | Description | Resolution |
|------------|-------------|------------|
| `DOMAIN_UNKNOWN` | Specified domain not recognized | Check domain name against the 13 supported domains |
| `REGRESSION_DETECTED` | Improvement caused quality score decrease | Automatic rollback if `--rollback-on-regression` enabled |
| `COMPILATION_FAILURE` | Generated fix introduced compilation error | Fix reverted; review generated code manually |
| `TEST_FAILURE` | Generated fix broke existing tests | Fix reverted; investigate test dependencies |
| `MAX_CHANGES_EXCEEDED` | Hit maximum changes per cycle limit | Increase `--max-changes` or run additional cycles |
| `APP_NOT_FOUND` | Specified application not in umbrella | Check application name spelling |

## Advanced Usage

### Custom Evolution Strategies

Define domain-specific evolution strategies:

```bash
# Target only high-severity violations
/quality-evolve --domain credo --severity high --strategy targeted

# Focus on specific Credo check categories
/quality-evolve --domain credo --checks readability,refactor
```

### Scheduled Evolution

Integrate quality evolution into the development workflow:

```bash
# Daily quality improvement cycle
/quality-evolve --domains dialyzer,credo --iterations 2 --commit --strategy conservative
```

### Evolution Metrics Export

Export detailed evolution metrics for analysis:

```bash
/quality-evolve --domain typespec --iterations 5 --report ./evolution-report.json --verbose
```

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations. Improvements that degrade any quality domain are rejected.
- **NO DOUBTS**: Full investigation before action, evidence-based results. Every improvement is validated through compilation, testing, and quality scoring.

## Related Commands

- [/evolve](@/commands/evolve.md) - Living AIAD ecosystem evolution with 5-phase cycle and GitLab [observability](@/glossary/observability.md)
- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/quality-unified](@/commands/quality-unified.md) - Unified quality command with quick, full, pre-commit and CI modes
- [/quality-hbfs](@/commands/quality-hbfs.md) - Hottest-bug-first search for quality assessment prioritization
- [/mycelialize](@/commands/mycelialize.md) - Biological-inspired pattern propagation at 500K patterns/sec with emergence detection
- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive [quality debt](@/glossary/quality-debt.md) elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom [Credo](@/glossary/credo.md) regression checks preventing 700+ violations
