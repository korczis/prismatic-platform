+++
title = "/scan-mycelium"
weight = 1220
[extra]
category = "Documentation"
description = "Mycelial pattern scanning across documentation and code"
syntax = "/scan-mycelium [options]"
authority = "L2+"
agent = "mycelium-scanner"
status = "Production"
usage = "low"
+++

## Overview

**/scan-mycelium** is a production command in the **Documentation** category of the Prismatic Platform. It performs comprehensive pattern scanning across both documentation and source code, identifying recurring structures, anti-patterns, improvement opportunities, and cross-cutting concerns that the [mycelial network](@/glossary/mycelial-network.md) can propagate. The scanner bridges the gap between code patterns and their documentation, ensuring that improvements discovered in one domain are visible to and actionable by the propagation system.

This command operates under the **L2+** authority level and is executed by the `mycelium-scanner` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The mycelium-scanner agent has read access to the entire codebase and documentation corpus, enabling it to identify patterns that span multiple applications and documentation sections.

The scanning process is the discovery phase of the mycelial lifecycle. Before patterns can be propagated (via [/mycelialize](@/commands/mycelialize.md)), evolved (via [/mycelialize-living](@/commands/mycelialize-living.md)), or verified (via [/mycelialize-formal](@/commands/mycelialize-formal.md)), they must first be identified and catalogued. `/scan-mycelium` serves this critical role, feeding the mycelial network with fresh pattern discoveries.

## Architecture

The scanner operates as a multi-pass analysis system that examines code and documentation through different analytical lenses.

### Scanner Architecture

```
             /scan-mycelium
                    |
           Scan Orchestrator
                    |
          +--------+--------+
          |        |        |
       Code      Doc      Cross
       Scanner   Scanner   Scanner
          |        |        |
    +-----+---+ +--+--+ +--+--+
    |     |   | |  |  | |  |  |
   AST  Regex Doc  MD  Code Doc
   Scan  Scan Parse Scan Link Link
    |     |   | |  |  | |  |  |
    +-----+---+-+--+--+-+--+--+
                    |
           Pattern Classifier
                    |
          +--------+--------+
          |        |        |
       Known    Novel    Anti
       Patterns Patterns Patterns
          |        |        |
          +--------+--------+
                    |
           Pattern Registry Update
```

### Scan Modes

| Mode | Target | Analysis Type | Performance |
|------|--------|---------------|-------------|
| **AST Scan** | Elixir source files | Abstract syntax tree pattern matching | 1,000 files/sec |
| **Regex Scan** | All text files | Regular expression pattern detection | 5,000 files/sec |
| **Doc Parse** | Markdown/documentation | Structure and content pattern analysis | 2,000 files/sec |
| **Cross-Reference** | Code + documentation pairs | Consistency and coverage analysis | 500 pairs/sec |

## Usage

```bash
# Full scan across code and documentation
/scan-mycelium

# Scan code patterns only
/scan-mycelium --mode code

# Scan documentation patterns only
/scan-mycelium --mode docs

# Scan for anti-patterns specifically
/scan-mycelium --focus anti-patterns

# Scan specific application
/scan-mycelium --app prismatic_web

# Scan with verbose pattern details
/scan-mycelium --verbose

# Output as JSON for pipeline integration
/scan-mycelium --format json

# Scan recently changed files only
/scan-mycelium --since 7d

# Export discovered patterns
/scan-mycelium --export ./patterns/

# Dry run showing scan plan
/scan-mycelium --dry-run
```

### Practical Examples

```bash
# Discover improvement patterns in quality-related code
/scan-mycelium --app prismatic_safety --focus improvements --verbose

# Find anti-patterns introduced in the last week
/scan-mycelium --since 7d --focus anti-patterns --format json

# Full documentation consistency scan
/scan-mycelium --mode docs --cross-reference --verbose

# Scan for patterns suitable for mycelial propagation
/scan-mycelium --propagation-candidates --export ./candidates/
```

## Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `--mode` | `enum` | `all` | Scan mode: `code`, `docs`, `cross`, `all` |
| `--focus` | `enum` | `all` | Focus area: `patterns`, `anti-patterns`, `improvements`, `consistency`, `all` |
| `--app` | `string` | all | Specific application to scan |
| `--since` | `duration` | all | Scan only files modified within period |
| `--format` | `enum` | `text` | Output format: `text`, `json`, `markdown` |
| `--verbose` | `flag` | false | Detailed pattern descriptions and examples |
| `--export` | `path` | none | Export patterns to directory |
| `--dry-run` | `flag` | false | Show scan plan without executing |
| `--min-confidence` | `float` | 0.5 | Minimum confidence for reported patterns |
| `--max-results` | `integer` | 100 | Maximum patterns to report |
| `--cross-reference` | `flag` | false | Enable code-documentation cross-referencing |
| `--propagation-candidates` | `flag` | false | Filter to patterns suitable for propagation |
| `--parallel` | `integer` | 4 | Number of parallel scan workers |

## Execution Flow

### Phase 1: File Discovery

The scanner enumerates target files using the Git tree index for performance. Files are categorized by type (Elixir source, test, documentation, configuration) and queued for appropriate scan modes.

### Phase 2: Code Pattern Scanning

Elixir source files are parsed into ASTs and analyzed for structural patterns. The scanner maintains a library of known patterns (both positive and anti-patterns) and uses fuzzy matching to identify variants. Novel structures that appear frequently across the codebase are flagged as potential new patterns.

### Phase 3: Documentation Pattern Scanning

Documentation files are parsed for structural patterns: heading hierarchies, cross-reference density, content coverage, and terminology consistency. Documentation that diverges from platform conventions is flagged for review.

### Phase 4: Cross-Reference Analysis

When enabled, the scanner correlates code modules with their documentation. Missing documentation for public modules, outdated documentation that does not match current code, and undocumented public functions are all identified.

### Phase 5: Pattern Classification

Discovered patterns are classified into three categories:
- **Known Patterns** -- Match existing entries in the pattern library (with confidence scores)
- **Novel Patterns** -- New structures appearing frequently enough to warrant cataloguing
- **Anti-Patterns** -- Structures matching known problematic patterns

### Phase 6: Registry Update

Classified patterns are submitted to the mycelial network registry. Known patterns have their occurrence counts updated. Novel patterns are queued for human review. Anti-patterns are flagged for remediation through [/quality-evolve](@/commands/quality-evolve.md).

## Integration Points

| Component | Integration Type | Description |
|-----------|-----------------|-------------|
| [/mycelialize](@/commands/mycelialize.md) | Downstream | Discovered patterns feed into propagation |
| [/mycelialize-living](@/commands/mycelialize-living.md) | Downstream | Novel patterns become evolution candidates |
| [/mycelialize-formal](@/commands/mycelialize-formal.md) | Downstream | Critical patterns queued for formal verification |
| [/propagate-pattern](@/commands/propagate-pattern.md) | Downstream | Positive patterns propagated across codebase |
| [/quality-evolve](@/commands/quality-evolve.md) | Downstream | Anti-patterns trigger quality evolution cycles |
| [/chronic](@/commands/chronic.md) | Peer | Documentation hygiene scan results feed into mycelium |
| [Git Trees](@/glossary/git-trees.md) | Infrastructure | Fast file enumeration |
| [Telemetry](@/glossary/telemetry.md) | Monitoring | Scan metrics and pattern discovery rates |

## Best Practices

### Regular Scanning

Schedule mycelium scans after major feature additions or refactoring campaigns. New code often introduces patterns (both good and bad) that the existing mycelial network has not seen.

### Anti-Pattern Focus

Use `--focus anti-patterns` before quality evolution cycles to provide the evolution system with a fresh list of targets. This ensures evolution efforts are directed at real, current problems rather than stale data.

### Cross-Reference Discipline

Enable `--cross-reference` periodically (weekly) to catch documentation drift. Code changes without corresponding documentation updates are a persistent quality issue in large codebases.

### Confidence Tuning

The default confidence threshold of 0.5 provides a balance between discovery and noise. For production pattern library updates, increase to 0.8. For exploratory scanning of novel patterns, decrease to 0.3.

## Error Handling

| Error Code | Description | Resolution |
|------------|-------------|------------|
| `AST_PARSE_ERROR` | Cannot parse Elixir file AST | Check file for syntax errors |
| `REGISTRY_FULL` | Pattern registry at capacity | Archive old patterns; increase capacity |
| `SCAN_TIMEOUT` | Individual file scan exceeded timeout | Check file for unusual size or complexity |
| `CROSS_REF_MISMATCH` | Code-documentation cross-reference inconsistency | Update documentation to match code |
| `NO_PATTERNS_FOUND` | No patterns detected in scope | Expand scope or reduce confidence threshold |

## Advanced Usage

### Custom Pattern Definitions

Add custom patterns to the scan library:

```bash
/scan-mycelium --custom-patterns ./my-patterns.yaml
```

### Incremental Scanning

Scan only the delta since the last scan:

```bash
/scan-mycelium --incremental --since last-scan
```

### Pattern Trend Analysis

Track pattern frequency over time:

```bash
/scan-mycelium --trend-analysis --history 30d --format json
```

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations. Anti-patterns are flagged without exception.
- **NO DOUBTS**: Full investigation before action, evidence-based results. Patterns are reported with confidence scores and evidence locations.

## Related Commands

- [/mycelialize](@/commands/mycelialize.md) - Biological-inspired pattern propagation at 500K patterns/sec with emergence detection
- [/mycelialize-formal](@/commands/mycelialize-formal.md) - [Lean4](@/glossary/lean4.md) + Prolog [formal verification](@/glossary/formal-verification.md) for mathematically proven pattern propagation
- [/chronic](@/commands/chronic.md) - Chronic documentation scan and technical hygiene maintenance
- [/find-lowfruit](@/commands/find-lowfruit.md) - Identify low-hanging fruit improvements across codebase
- [/propagate-pattern](@/commands/propagate-pattern.md) - Propagate successful patterns across the ecosystem
- [/quality-evolve](@/commands/quality-evolve.md) - Quality-focused evolution targeting specific quality domains
- [/optimize](@/commands/optimize.md) - Performance optimization with measurement validation
