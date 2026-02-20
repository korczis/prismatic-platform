# Forbidden Patterns Enforcement - Policy

**Policy ID**: `forbidden-patterns-enforcement-v1`
**Version**: 1.0.0
**Status**: MANDATORY
**Authority**: ABSOLUTE SUPREME
**Last Updated**: 2026-02-20
**Sig Nihl Classification**: L3 (Publicly Shareable)
**Bypass**: NONE - NO EXCEPTIONS

---

## Policy Statement

Production code MUST NOT contain mocks, stubs, placeholders, naive implementations, or hardcoded values.
This policy is:
- **NON-BYPASSABLE**: No mechanism exists to skip this requirement
- **ALWAYS ACTIVE**: Enforced on every session, every commit, every scan
- **ABSOLUTE**: No exceptions, no overrides, no "later"
- **AUTOMATED**: Enforced via pre-commit hook and quality gates

---

## Doctrine Alignment

This policy enforces the NO MERCY, NO DOUBTS doctrine requirements:

| Doctrine Rule | This Policy Enforces |
|---------------|---------------------|
| Zero Stubs/Mocks | Detection of `Mox.defmock`, stub raises in lib/ |
| Production-Ready | No placeholder comments, no naive markers |
| No Excuses | No FIXME/HACK/WORKAROUND/XXX markers |
| Complete Execution | No "not implemented" raises |

---

## Pattern Categories

### Category 1: Mocks (BLOCK)

| Pattern | Scope | Description |
|---------|-------|-------------|
| `Mox.defmock` | lib/ only | Mock definition in production code |

**Rationale**: Mock definitions belong in test files only. Production code must use real implementations or behaviour-based dependency injection.

### Category 2: Stubs (BLOCK)

| Pattern | Scope | Description |
|---------|-------|-------------|
| `raise "not implemented"` | lib/ only | Incomplete implementation |
| `raise :not_implemented` | lib/ only | Incomplete implementation |

**Rationale**: Every function must be fully implemented. "Not implemented" is not a valid production state.

### Category 3: Placeholder Comments (BLOCK)

| Pattern | Scope | Description |
|---------|-------|-------------|
| `# PLACEHOLDER` | all | Placeholder marker |
| `# STUB` | all | Stub marker |
| `# MOCK` | all | Mock marker |
| `# FIXME` | all | Known issue not addressed |
| `# HACK` | all | Non-standard solution |
| `# WORKAROUND` | all | Temporary workaround |
| `# XXX` | all | Attention-needed marker |

**Rationale**: These markers indicate incomplete or substandard code. Fix the issue, don't mark it for later.

### Category 4: Naive Markers (BLOCK)

| Pattern | Scope | Description |
|---------|-------|-------------|
| `# naive` | lib/ only | Naive implementation |
| `# temporary` | lib/ only | Temporary code |
| `# quick and dirty` | lib/ only | Expedient but low-quality code |

**Rationale**: All code must be production-ready from the moment of creation. Naive/temporary implementations are not acceptable.

### Category 5: Hardcoded Localhost (WARN)

| Pattern | Scope | Description |
|---------|-------|-------------|
| `"http://localhost..."` | lib/ only | Hardcoded development URL |

**Rationale**: URLs should come from configuration (`Application.get_env`, `System.get_env`) not hardcoded strings.

**Exclusions**: Lines containing `System.get_env`, `@base_url`, `@default_`, `Application.get_env`.

### Category 6: Test Skips (WARN)

| Pattern | Scope | Description |
|---------|-------|-------------|
| `@tag :skip` | test/ only | Skipped test without issue reference |

**Rationale**: Skipped tests must reference an issue tracking their re-enablement (e.g., `# GH-123`, `# JIRA-456`).

---

## Whitelisted Locations

| Path Pattern | Reason |
|-------------|--------|
| `lib/mix/tasks/quality/` | Quality tooling may reference patterns in documentation |
| `prismatic_credo/lib/` | Credo check implementations detect these patterns |
| `adapters/global/` | Third-party adapter wrappers |
| `sdk/` | SDK implementations |
| `config/` | Configuration files (localhost URLs acceptable) |
| `garden/` | Legacy archived code (not actively maintained) |
| `deps/` / `_build/` | Third-party dependencies and build artifacts |

## Whitelisted Content

Lines matching these patterns are excluded from violations:

| Pattern | Reason |
|---------|--------|
| `@moduledoc` / `@doc` | Documentation context |
| `iex>` | Doctest examples |
| `System.get_env` | Proper configuration usage |
| `@base_url` / `@default_` | Module attribute configuration |
| `Application.get_env` | Runtime configuration |

---

## Enforcement Infrastructure

### Pre-commit Hook

**File**: `.githooks/pre-commit-forbidden-patterns`
**Integration**: Phase 8 in `.githooks/pre-commit`
**Speed**: <2s (scans staged files only)
**Action**: BLOCK commit if blocking violations found

### Mix Task (Full Scan)

**Task**: `mix quality.forbidden_patterns`
**Options**: `--count-only`, `--category <name>`
**Integration**: `mix quality.gates` (quality score deduction)

### Quality Score Impact

| Severity | Impact |
|----------|--------|
| BLOCK violation | 2 QDP per violation, max 20 deduction |
| WARN violation | 0 QDP (informational only) |

---

## Enforcement Levels

| Violation | Consequence | Recovery |
|-----------|-------------|----------|
| Mock in lib/ | BLOCKED | Move to test/ or use behaviour injection |
| Stub raise in lib/ | BLOCKED | Implement the function fully |
| Placeholder comment | BLOCKED | Fix the issue and remove the marker |
| Naive marker | BLOCKED | Replace with production-quality implementation |
| Hardcoded localhost | WARNING | Move to config, use System.get_env |
| Skip without issue | WARNING | Add issue reference to @tag |
| Attempted bypass | REJECTED | Protocol is non-bypassable |

---

## Agent Compliance

ALL code-generating agents MUST:

1. **NEVER** generate code containing forbidden patterns
2. **SCAN** output before delivery for forbidden markers
3. **REPLACE** any placeholder patterns with real implementations
4. **USE** `Application.get_env` / `System.get_env` for configuration values

---

## AIAD Enforcement Block

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  policy: "forbidden-patterns-enforcement-v1"
  authority: "ABSOLUTE SUPREME"
  bypass: "NONE"
```

---

**Authority**: ABSOLUTE SUPREME | **Bypass**: NONE | **Exceptions**: NONE
