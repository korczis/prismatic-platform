# Pre-Commit Hooks

Pre-commit validation pipeline for the 18-pillar doctrine enforcement system.

## Navigation

- **Parent**: [Git Hooks](../README.md)

## Two-Tier Enforcement Architecture

The main pre-commit hook (`.githooks/pre-commit`) uses `mix check.doctrines` with a two-tier system:

### Tier 1: BLOCKING (12 pillars - commit rejected on violation)

| Pillar | Scope |
|--------|-------|
| ZERO | Runtime error prevention (bare rescue, String.to_atom, unsafe binary_to_term) |
| SEAL | Security enforcement (SQL injection, hardcoded secrets, code eval) |
| HYGIENE | Repository cleanliness (.DS_Store, Thumbs.db, __MACOSX, build artifacts) |
| NMND | No Mercy No Doubts (TODO/FIXME/HACK/stub in lib/) |
| DEPS | Dependency hygiene (overrides, version constraints, unstable git deps) |
| RDME | README enforcement (README.md presence in umbrella apps) |
| PERF | Performance anti-patterns (N+1, unbounded queries, length==0) |
| TACH | Test coverage enforcement (unit, property, integration) |
| DOCS | Documentation completeness (@moduledoc, @doc, @spec) |
| NWB | Permanent architecture validation |
| NCLB | Evidence-based claim validation |
| FLLM | Flowbite design system compliance |

### Tier 2: ADVISORY (5 pillars - warnings only, does not block)

| Pillar | Scope |
|--------|-------|
| OTEL | Observability enforcement (telemetry, logging) |
| GITL | Traceability linkage (commit-issue linkage) |
| KNOW | Knowledge coverage (glossary, academy topics, labs) |
| M5M | Max 5 minutes execution discipline |
| NLLB | No Link Left Behind (internal link integrity) |

## Bash Fallback Scripts

The individual scripts in this directory are only executed as a **fallback** when `mix` is unavailable (e.g., in environments without Elixir installed). When `mix` is available, the main hook uses `mix check.doctrines` exclusively.

| # | Script | Doctrine | Mode |
|---|--------|----------|------|
| 01 | universal-doctrine-enforcement | 3NL+NMND+NWB | BLOCKING |
| 05 | nmnd-enforcement | NMND | BLOCKING |
| 10 | fllm-compliance | FLLM | BLOCKING |
| 10 | javascript-production | JS Quality | BLOCKING |
| 15 | m5m-enforcement | M5M | BLOCKING |
| 20 | tach-enforcement | TACH | BLOCKING |
| 22 | zero-enforcement | ZERO | BLOCKING |
| 24 | perf-enforcement | PERF | BLOCKING |
| 26 | seal-enforcement | SEAL | BLOCKING |
| 28 | deps-enforcement | DEPS | BLOCKING |
| 30 | docs-enforcement | DOCS | BLOCKING |
| 32 | otel-enforcement | OTEL | BLOCKING |
| 34 | gitl-enforcement | GITL | BLOCKING |
| 36 | know-enforcement | KNOW | BLOCKING |
| 38 | rdme-enforcement | RDME | BLOCKING |
| 50 | apple-metadata-prevention | Metadata | BLOCKING |
| 75 | perf-doctrine-enhanced | PERF+ | BLOCKING |
| 95 | nclb-validation | NCLB | BLOCKING |

Note: The bash fallback scripts mark all pillars as BLOCKING since they lack the nuanced diff-only analysis that `mix check.doctrines --changed` provides. The two-tier distinction only applies when `mix` is available.
