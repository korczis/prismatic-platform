+++
title = "Clean Run"
weight = 5
[extra]
category = "doctrine"
description = "Zero runtime warnings, zero info/debug logs, --warnings-as-errors compilation"
related_terms = ["cascade", "cascade-pattern", "qdp", "dialyzer", "typespec", "autoevolve", "autoheal", "code-coverage", "property-based-testing", "mix", "supervisor"]
+++

## Definition

A Clean Run is the mandatory compilation and runtime standard requiring zero warnings, zero extraneous info/debug log output, and successful compilation with the `--warnings-as-errors` flag across the entire Prismatic Platform. No runtime warnings, no informational log noise, and no compiler warnings are permitted in any code that enters the platform. This standard ensures that genuine warnings indicating real problems are never buried under noise, maintaining the highest possible signal-to-noise ratio across the codebase.

The Clean Run standard addresses a pervasive problem in large software systems: warning fatigue. When a codebase produces dozens or hundreds of warnings during compilation, developers stop reading them. Critical warnings about type mismatches, unused variables that indicate logic errors, or deprecated function usage are lost in a sea of noise. By maintaining absolute zero warnings, Clean Run ensures that any warning that does appear is immediately visible, immediately investigated, and immediately resolved. There is no baseline noise level to habituate to.

Clean Run is not merely a quality preference -- it is a structural enforcement integrated into the platform's compilation pipeline, pre-commit hooks, CI/CD quality gates, and continuous monitoring systems. Code that produces warnings cannot be compiled in production mode, cannot pass pre-commit validation, cannot merge into the main branch, and cannot be deployed. The enforcement is absolute and non-bypassable, governed by the [NO MERCY](@/glossary/no-mercy.md) doctrine.

## Enforcement Layers

Clean Run is enforced at multiple independent layers, creating defense-in-depth against warning introduction:

### Layer 1: Compiler Enforcement

The Elixir compiler's `--warnings-as-errors` flag converts all compiler warnings to compilation errors. When this flag is active, any warning -- unused variable, deprecated function call, unreachable clause, missing return type -- causes compilation to fail entirely.

```bash
# Clean Run compilation command
mix compile --warnings-as-errors --force

# Common warnings that become errors:
# - warning: variable "x" is unused (Elixir.SomeModule)
# - warning: function foo/1 is unused
# - warning: module SomeModule is not available or is being defined
# - warning: Enum.uniq/2 is deprecated, use Enum.uniq_by/2
```

The `--force` flag ensures complete recompilation, preventing stale artifacts from masking new warnings. This is particularly important in the context of [CASCADE](@/glossary/cascade.md) Nuclear Cache patterns, where incremental compilation can produce inconsistent results.

### Layer 2: Static Analysis (Credo)

Credo enforces code consistency, readability, and design rules in strict mode. Clean Run requires zero Credo violations:

```bash
# Clean Run Credo check
mix credo --strict

# Credo categories enforced:
# - Consistency: naming, spacing, module structure
# - Readability: function complexity, nesting depth
# - Refactoring: code duplication, long parameter lists
# - Design: alias organization, module dependencies
# - Warning: IO.inspect left in code, dbg() calls
```

Credo's strict mode enables all optional checks and reduces thresholds for complexity warnings. This catches not just errors but code quality issues that would degrade maintainability over time.

### Layer 3: Type Analysis (Dialyzer)

[Dialyzer](@/glossary/dialyzer.md) performs success typing analysis across all modules, detecting type inconsistencies that the compiler cannot catch. Clean Run requires zero Dialyzer violations:

```bash
# Clean Run Dialyzer check
mix dialyzer

# Dialyzer detects:
# - Type mismatches between @spec and implementation
# - Unreachable code branches due to type constraints
# - Pattern match failures guaranteed by types
# - Invalid function calls (wrong argument types)
```

Dialyzer analysis is computationally expensive (minutes for a full platform analysis), but the [AutoHeal](@/glossary/autoheal.md) system maintains the PLT (Persistent Lookup Table) incrementally to keep check times reasonable during development.

### Layer 4: Pre-Commit Hooks

Pre-commit hooks execute a subset of Clean Run checks on staged files before allowing a commit. These hooks run automatically and cannot be bypassed (the `--no-verify` flag is absolutely forbidden per platform doctrine):

```bash
# Pre-commit hook execution (simplified)
# 1. Compile staged files with --warnings-as-errors
# 2. Run Credo on staged files
# 3. Check for CASCADE pattern violations
# 4. Verify no runtime log noise patterns
# 5. Block commit if any check fails
```

### Layer 5: CI/CD Quality Gates

The CI/CD pipeline runs the complete Clean Run validation suite on every push, including full compilation, complete Credo analysis, full Dialyzer run, and test suite execution. This catches any violations that might have slipped past local pre-commit hooks due to environment differences.

### Layer 6: Quality Floor Guardian

The Quality Floor Guardian continuously monitors the platform's quality metrics, including Clean Run compliance. If a regression is detected -- for example, a newly introduced warning that was not caught by pre-commit hooks -- the Guardian triggers an [AutoHeal](@/glossary/autoheal.md) intervention and escalates according to severity:

| Quality Score | Level | Response |
|---------------|-------|----------|
| 100-99% | OPTIMAL | Monitor only |
| 98-99% | WARNING | Alert + investigation |
| 95-98% | CRITICAL | Auto-evolution trigger |
| <95% | EMERGENCY | Block commits + escalate |

## Runtime Silence

Clean Run extends beyond compilation to runtime behavior. The standard requires that application code produces no extraneous log output during normal operation:

- **No debug-level logs in production code**: Debug logging must be explicitly gated behind configuration flags
- **No info-level noise**: Routine operations should not produce info-level log output; info is reserved for significant state changes
- **No IO.inspect residue**: Development debugging calls must be removed before commit
- **No dbg() calls**: Elixir's debug macro must not appear in committed code
- **Intentional logging only**: Every log statement must serve a documented purpose at an appropriate level

```elixir
# VIOLATION: Runtime noise
def process(data) do
  IO.inspect(data, label: "processing")  # Debug residue
  Logger.info("Processing data")          # Noise: routine operation
  Logger.debug("Data: #{inspect(data)}")  # Ungated debug output
  do_work(data)
end

# CLEAN: Intentional logging only
def process(data) do
  result = do_work(data)
  Logger.warning("Processing failed: #{inspect(reason)}", module: __MODULE__)
  result
end
```

This runtime silence standard ensures that when log output does appear, it signals a genuine event worth investigating -- not routine operational noise that gets ignored.

## Scope and Scale

Clean Run is enforced uniformly across the entire platform:

| Metric | Value |
|--------|-------|
| **Umbrella Applications** | 89+ (all compliant) |
| **Elixir Source Files** | 6,652+ `.ex` files |
| **Total Elixir Files** | 13,223+ (including `.exs`) |
| **Compiler Warnings** | 0 (zero) |
| **Credo Violations** | 0 (zero) |
| **Dialyzer Violations** | 0 (zero) |
| **Quality Score** | 100/100 (PERFECT) |
| **Quality Domains Clean** | 13/13 (ALL) |

Maintaining zero warnings across this scale is not trivial. Every new module, every dependency update, and every refactoring must preserve the Clean Run standard. The [CASCADE](@/glossary/cascade.md) methodology and [AutoEvolve](@/glossary/autoevolve.md) system work together to detect and eliminate warnings as they arise, maintaining the standard automatically rather than through manual vigilance.

## Relationship to QDP

Clean Run compliance is directly connected to the platform's [QDP](@/glossary/qdp.md) (Quality Debt Points) metric. Each compiler warning, Credo violation, or Dialyzer error contributes to QDP accumulation. The [CASCADE](@/glossary/cascade.md) methodology eliminated 905 QDP to achieve the current 0 QDP state, and Clean Run enforcement prevents new QDP from accumulating.

The relationship is bidirectional: Clean Run enforcement prevents QDP introduction, and QDP elimination (through CASCADE) is necessary to achieve Clean Run status. A codebase with accumulated quality debt cannot achieve Clean Run until that debt is systematically eliminated.

## Relationship to NO MERCY Doctrine

Clean Run is one of the primary enforcement mechanisms of the [NO MERCY](@/glossary/no-mercy.md) doctrine's quality requirements. The doctrine mandates:

- Zero tolerance for incomplete implementations
- All quality gates must pass before any merge
- No excuses -- fix immediately, never defer to "later"
- Every line of code is production-ready from the moment of creation

Clean Run operationalizes these principles at the compilation and static analysis level. A warning is an incomplete implementation. A Credo violation is a quality gate failure. Runtime log noise is deferred cleanup. Clean Run converts these doctrine principles into automated enforcement that operates without human judgment or intervention.

## Best Practices

**Enable Early**: Activate `--warnings-as-errors` from the beginning of a project, not retroactively. Retrofitting zero-warning enforcement onto a codebase with hundreds of existing warnings requires a dedicated elimination campaign.

**Force Full Recompilation**: Run `mix compile --warnings-as-errors --force` periodically (especially before commits) to catch warnings that incremental compilation misses due to stale artifacts.

**Treat Test Code Equally**: Apply the same Clean Run standards to test files as production code. Test code with warnings degrades over time and becomes unreliable.

**Monitor Continuously**: Use the Quality Floor Guardian to detect warning regressions between explicit checks. Continuous monitoring catches issues faster than periodic manual checks.

## Use Cases

- **Pre-Commit Validation**: Enforcing zero warnings before any code enters the repository, preventing quality debt accumulation
- **CI/CD Quality Gates**: Blocking merges that introduce warnings, Credo violations, or Dialyzer errors
- **Platform Quality Scoring**: Contributing to the 100/100 quality score across 13 quality domains
- **Deployment Confidence**: Ensuring production releases are built from warning-free codebases
- **Developer Discipline**: Maintaining a culture where warnings are treated as errors, keeping the signal-to-noise ratio at maximum

## Related Concepts

- [CASCADE](@/glossary/cascade.md) -- Methodology that eliminated 905 QDP to achieve Clean Run
- [CASCADE Pattern](@/glossary/cascade-pattern.md) -- Specific anti-patterns that violated Clean Run
- [QDP](@/glossary/qdp.md) -- Quality Debt Points prevented by Clean Run enforcement
- [Dialyzer](@/glossary/dialyzer.md) -- Type analysis tool contributing to zero-violation standard
- [Typespec](@/glossary/typespec.md) -- Type annotations validated as part of Clean Run
- [AutoEvolve](@/glossary/autoevolve.md) -- Evolution system maintaining Clean Run through automatic detection
- [AutoHeal](@/glossary/autoheal.md) -- Self-repair system triggered by Clean Run regressions
- [Mix](@/glossary/mix.md) -- Build tool executing Clean Run compilation checks
- [Code Coverage](@/glossary/code-coverage.md) -- Coverage metric complementing Clean Run quality checks
- [Property-Based Testing](@/glossary/property-based-testing.md) -- Testing technique validating Clean Run fixes
- [Supervisor](@/glossary/supervisor.md) -- OTP patterns replacing anti-patterns caught by Clean Run

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Capabilities](@/capabilities/_index.md) -- Platform quality capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)