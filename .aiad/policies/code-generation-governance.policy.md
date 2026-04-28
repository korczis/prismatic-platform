# Politika správy generování kódu / Code Generation Governance Policy

**Version**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Status**: ACTIVE
**Related**: [SEAL Doctrine](seal-security-enforcement.policy.md)

---

## 🇨🇿 Manažerské shrnutí

Tato politika definuje řízený rámec pro generování kódu za běhu na Prismatic platformě. AI-generovaný kód, sebevyvíjející se moduly (SEADF), genetická optimalizace (MENDEL) a samoléčení formou hot-reloadu vyžadují legitimní použití `Code.compile_*` a `Code.eval_*`, které jsou jinak pilířem SEAL striktně zakázány. Politika tento konflikt řeší zavedením auditovaného výjimečného režimu — generování kódu je povoleno **pouze** v modulech, které prokazatelně splňují všechny požadavky na bezpečnost, validaci, telemetrii a možnost rollbacku.

**Hierarchie bezpečnosti** definuje sedm úrovní (T1 až T7) podle míry rizika. Preferovány jsou kompilační makra a `quote/unquote` (T1, žádné riziko), poté AST-based runtime kompilace přes `Code.compile_quoted` (T2) a `Module.create/3` (T3). Vyšší rizikové úrovně — `Code.compile_string` (T4) a `Code.eval_file` se známými cestami (T5) — vyžadují explicitní zdůvodnění. **Absolutně zakázány** zůstávají `Code.eval_string` (T6) a `Code.eval_file` s uživatelskou cestou (T7).

**Požadavky na správu** musí splňovat každý bod generování kódu. (1) **Marker SEAL** — povinný komentář `# SEAL:CODE_EVAL_OK` s identifikací komponenty, účelem a odkazem na tuto politiku. (2) **Validace vstupu** — generovaný kód nesmí obsahovat nesanitizovaný uživatelský řetězec; cesty k souborům musí být validovány proti allowlistu. (3) **Bezpečnostní validace** — SEADF CodeGenerator používá SafetyValidator L3+ s 11 kontrolami nebezpečných vzorů; HotReloadCoordinator vyžaduje zdravotní brány (CPU/paměť/error-rate/latence/GC). (4) **Auditní stopa** — všechny události generování emitují telemetrii `[:prismatic, :code_generation, :compile]` s metadaty modulu, zdroje a tieru. (5) **Schopnost rollbacku** — generované moduly musí být odstranitelné přes `:code.purge/1` a `:code.delete/1`, stavové změny reverzibilní snapshot/restore vzorem.

**Autorizované body** zahrnují SEADF CodeGenerator (T2), HotReloadCoordinator (T4), Evolution Steroids (T4), Benchmark Runner (T5) a Release Seeds (T5). Standardní Phoenix/Mix vzory (`mix.lock`, `seeds.exs`, Benchee, `.credo.exs`) NEJSOU touto politikou regulovány — mají hardcoded cesty kontrolované vývojářem. **Vynucování** probíhá přes `just validate-seal` a `mix check.doctrines --pillar seal` na úrovni AST.

## Original English specification

## Purpose

SEADF self-evolution, MENDEL genetic optimization, and hot-reload self-healing
**require** controlled code generation at runtime. This policy defines the governance
framework that reconciles SEAL (no code injection) with legitimate platform evolution needs.

## Architecture Decision

Code generation for self-evolution is a **monitored, audited exception** to SEAL's
blanket ban on `Code.eval_*` / `Code.compile_*`. The exception applies ONLY to
modules that pass all governance requirements below.

## Safety Hierarchy (Prefer Higher Tiers)

| Tier | Mechanism | Risk | When to Use |
|------|-----------|------|-------------|
| T1 | Macros / `quote`/`unquote` | NONE | Compile-time generation (preferred) |
| T2 | `Code.compile_quoted` (AST) | LOW | Runtime module generation from validated AST |
| T3 | `Module.create/3` | LOW | Runtime module creation from quoted expressions |
| T4 | `Code.compile_string` | MEDIUM | Runtime compilation of generated source strings |
| T5 | `Code.eval_file` (known paths) | MEDIUM | Loading config/seed/benchmark files |
| T6 | `Code.eval_string` | HIGH | **BANNED** - use T2-T4 instead |
| T7 | `Code.eval_file` (user paths) | CRITICAL | **BANNED** - validate path against allowlist |

## Governance Requirements

Every code generation point MUST satisfy ALL of the following:

### 1. SEAL Marker (Mandatory)
```elixir
# SEAL:CODE_EVAL_OK - [COMPONENT]: [PURPOSE]. Governance: code-generation-governance.policy.md
```

### 2. Input Validation
- Generated code MUST NOT contain user-supplied strings without sanitization
- Config file paths MUST be validated against an allowlist of known locations
- AST-based generation (T2) preferred over string-based (T4)

### 3. Safety Validation
- SEADF CodeGenerator: SafetyValidator L3+ (11 dangerous patterns checked)
- HotReloadCoordinator: Health gates (CPU/memory/error-rate/latency/GC)
- Evolution steroids: Generated from hardcoded template (no external input)

### 4. Audit Trail
All code generation events MUST emit telemetry:
```elixir
:telemetry.execute(
  [:prismatic, :code_generation, :compile],
  %{duration: duration},
  %{module: module_name, source: :seadf | :hot_reload | :evolution, tier: :t2}
)
```

### 5. Rollback Capability
- Generated modules MUST be unloadable via `:code.purge/1` + `:code.delete/1`
- State changes MUST be reversible (snapshot/restore pattern)

## Authorized Code Generation Points

| Module | Tier | Purpose | SEAL Marker |
|--------|------|---------|-------------|
| SEADF CodeGenerator | T2 | Autonomous agent creation | `SEAL:CODE_EVAL_OK` |
| HotReloadCoordinator | T4 | Zero-downtime self-healing | `SEAL:CODE_EVAL_OK` |
| Evolution Steroids | T4 | Dynamic cache optimization | `SEAL:CODE_EVAL_OK` |
| Benchmark Runner | T5 | Benchmark file execution | `SEAL:CODE_EVAL_OK` |
| Release Seeds | T5 | Database seeding (standard Phoenix) | `SEAL:CODE_EVAL_OK` |

## Banned Patterns

```elixir
# BANNED: Code.eval_string with any input
Code.eval_string(anything)                    # Use Code.compile_quoted instead

# BANNED: Code.eval_file with user-provided path
Code.eval_file(user_input)                    # Validate against allowlist

# BANNED: Code generation without SEAL marker
Code.compile_string(generated)                # Add SEAL:CODE_EVAL_OK + justification
```

## Standard Elixir Patterns (NOT governed by this policy)

These are standard Elixir/Mix patterns and do NOT require SEAL markers:
- `Code.eval_file("mix.lock")` - Standard lock file reading
- `Code.eval_file("priv/repo/seeds.exs")` - Standard Phoenix seeding
- `Code.eval_file("benchmarks/*.exs")` - Standard Benchee execution
- `Code.eval_file(".credo.exs")` - Standard Credo config loading

These paths are hardcoded and controlled by the developer, not by external input.

## Enforcement

```bash
just validate-seal            # Detects unmarked Code.eval/compile usage
mix check.doctrines --pillar seal  # AST-level SEAL enforcement
```

## Review Cadence

This policy MUST be reviewed when:
- New code generation points are added
- SafetyValidator is modified
- SEAL doctrine is updated
- Security audit is conducted
