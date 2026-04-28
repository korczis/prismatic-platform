---
policy-spec:
  id: universal-app-quality-standard
  version: "1.0.0"
  name: "Universal App Quality Standard"
  category: quality
  enforcement: mandatory
  authority: supreme
  scope: all-umbrella-apps
  doctrine: "no-mercy-no-doubts"
  created: "2026-02-07"
  last_updated: "2026-02-07"
  author: "ARCHER SUPREME"
  classification: "P0 - ABSOLUTE"
  bypass: "NONE"
  exceptions: "NONE"
---

# Universal App Quality Standard — Doktrína univerzálních standardů kvality umbrella aplikací

**Policy ID**: `universal-app-quality-standard`
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: ABSOLUTE SUPREME — No exceptions, no bypasses, no waivers
**Enforcement**: MANDATORY for ALL 99 umbrella applications
**Doctrine**: NO MERCY, NO DOUBTS
**Classification**: P0 — ABSOLUTE
**Created**: 2026-02-07

---

## 🇨🇿 Manažerské shrnutí

**Universal App Quality Standard** je **zastřešující doktrína kvality** pro celou Prismatic Platformu — definuje single source of truth pro požadavky kvality napříč všemi 99 umbrella aplikacemi (aktuálně 92 v provozu, plánovaných 99). Žádná aplikace, bez ohledu na doménu, velikost, zralost ani historii, nesmí stát mimo tyto standardy. Tento dokument má **ABSOLUTE SUPREME** autoritu, což znamená, že přepisuje per-app konvence, historické výjimky i neformální ujednání. Neexistují grandfather klauzule, dočasná povolení ani bypass mechanismy.

Doktrína je strukturovaná do 19 sekcí pokrývajících kompletní spektrum kvalitativních dimenzí: **mix.exs standardní konfigurace** (sjednocená napříč všemi apps — aliases, deps, compile flags), **kompilační požadavky** (`--warnings-as-errors` mandatorní, žádné výjimky), **statická analýza** (Credo strict mode, Dialyzer s `--halt-exit-status`, formátování přes `mix format --check-formatted`), **testovací požadavky** (TACH compliance — unit + property + integration + E2E + benchmark coverage), **dokumentační požadavky** (DOCS pillar — `@moduledoc`, `@doc`, `@spec`, doctesty), **code style** (FLLM CSS hygiene + naming conventions), **Quality DNA** (per-app `current-state.json` snímky kvality), **OTP/Elixir best practices** (odkazem na `elixir-best-practices.policy.md`), **performance** (PERF pillar — žádné N+1, žádné unbounded `Repo.all`), **security** (SEAL pillar — žádné SQL injection, žádné hardcoded secrets) a **compliance scoring** (kvantifikované metriky pro každou aplikaci).

V praxi to znamená, že **každá z 92 umbrella aplikací musí projít stejnou validační maticí**: pre-commit hook (9 blokujících pilířů) + CI pipeline (`mix check.doctrines` validuje 17 z 18 pilířů) + per-app `mix health.score` výpočet. Pokud aplikace klesne pod platform minimum (typicky score < 70), je v `current-state.json` označena jako non-compliant a její další PR jsou blokovány až do remediace. Tento přístup zajišťuje, že přidání 93. nebo 99. aplikace nesnižuje celkovou kvalitu platformy — **každá nová app dědí kompletní standard od commitu nula**.

Klíčové integrace: doktrína odkazuje a zastřešuje všechny ostatní pilíře (3NL, NMND, NWB, FLLM, M5M, NCLB, TACH, ZERO, PERF, SEAL, DEPS, DOCS, OTEL, GITL, KNOW, RDME, NLLB, HYGIENE — celkem 18 pilířů). Generátor nových umbrella aplikací (`/app-scaffold` skill) automaticky aplikuje kompletní standard na vygenerovaný projekt včetně mix.exs aliases, .githooks, .claude/quality-dna struktury, README.md s parent navigation linky a CLAUDE.md template. Migrační guide (Appendix D) poskytuje deterministický postup pro povýšení non-compliant aplikací na úplnou compliance ve lhůtě 30 dnů od identifikace gap.

Důležité upozornění pro vývojáře a AI agenty: **tento dokument je SUPREME authority — pokud jakýkoli jiný policy soubor, README, CLAUDE.md sekce nebo agent prompt obsahuje protichůdný požadavek, vítězí Universal App Quality Standard.** Přepsání je možné pouze cestou explicitní revize tohoto dokumentu se schválením od ARCHER SUPREME, ne ad-hoc per-PR rozhodnutím. Tato hierarchie je záměrná — bez ní by 99-app umbrella ekosystém rychle divergoval do stovek per-app variant kvality.

### Praktický dopad doktríny

Každá nová aplikace v platformě (`/app-scaffold` skill generuje skeleton) okamžitě dědí kompletní sadu standardů: standardní mix.exs šablonu se sjednocenými aliases (`mix quality`, `mix test`, `mix check`, `mix format`), pre-commit hook v `.githooks/`, kvalitativní DNA snapshot v `.claude/quality-dna/current-state.json`, README.md s navigačními odkazy na rodičovský umbrella i sourozenecké aplikace, a CLAUDE.md s odkazem na tento policy dokument. Tím je zaručeno, že vývojář (lidský nebo AI agent) přicházející do nové aplikace najde identické rozhraní jako v ostatních 91 aplikacích — žádné per-app speciality, žádné hádanky, kde je co.

Existující aplikace, které ještě plně nesplňují standard, jsou identifikovány periodickým auditem (`mix prismatic.stats.validate` + `mix health.score` napříč umbrella) a jejich gap je trackován v `.claude/quality-dna/`. Migrační lhůta činí 30 dnů od identifikace nedostatku — během této doby může aplikace fungovat v provozu, ale nesmí přijmout žádné nové funkční rozšíření, dokud není gap uzavřen. Tato „freeze-until-fixed" politika je zásadní pro zabránění technického dluhu, který by se jinak v 92-app ekosystému kumuloval rychleji než schopnost ho splácet. Každý uzavřený gap je validován regresním testem a zápisem do quality DNA snapshotu, čímž vzniká auditní stopa demonstrující skutečnou — ne pouze deklarovanou — soulad s doktrínou.

---

## Original English specification

---

## Table of Contents

1. [Overview](#1-overview)
2. [Mix.exs Standard Configuration](#2-mixexs-standard-configuration)
3. [Compilation Requirements](#3-compilation-requirements)
4. [Static Analysis Requirements](#4-static-analysis-requirements)
5. [Testing Requirements](#5-testing-requirements)
6. [Documentation Requirements](#6-documentation-requirements)
7. [Code Style Requirements](#7-code-style-requirements)
8. [Quality DNA Requirements](#8-quality-dna-requirements)
9. [OTP/Elixir Best Practices](#9-otpelixir-best-practices)
10. [Performance Requirements](#10-performance-requirements)
11. [Security Requirements](#11-security-requirements)
12. [Compliance Scoring](#12-compliance-scoring)
13. [Enforcement Protocol](#13-enforcement-protocol)
14. [Verification Commands](#14-verification-commands)
15. [CLAUDE.md Template](#15-claudemd-template)
16. [Appendix A: Complete App Inventory](#appendix-a-complete-app-inventory)
17. [Appendix B: Quality DNA Schema](#appendix-b-quality-dna-schema)
18. [Appendix C: Common Violations Reference](#appendix-c-common-violations-reference)
19. [Appendix D: Migration Guide for Non-Compliant Apps](#appendix-d-migration-guide-for-non-compliant-apps)

---

## 1. Overview

### 1.1 Purpose

This policy defines the **single source of truth** for quality requirements across ALL 99 umbrella applications in the Prismatic Platform. Every application, regardless of domain, size, maturity, or ownership, MUST comply with every requirement defined in this document.

The purpose of uniform quality standards is threefold:

1. **Consistency**: Every app looks, feels, and behaves the same way from a quality perspective. A developer can move between any two apps and immediately understand the structure, tooling, and expectations.

2. **Reliability**: Uniform compilation settings, test coverage, static analysis, and documentation ensure that the entire umbrella compiles cleanly, tests pass reliably, and regressions are caught early.

3. **Velocity**: Standardized mix.exs configuration, aliases, and quality gates eliminate per-app decision fatigue and reduce onboarding friction for both human developers and AI agents.

### 1.2 Authority

This policy has **ABSOLUTE** authority. It supersedes any per-app conventions, historical exceptions, or informal agreements. There are no grandfather clauses, no temporary waivers, and no bypass mechanisms.

| Attribute | Value |
|-----------|-------|
| **Authority Level** | ABSOLUTE SUPREME |
| **Bypass Mechanism** | NONE EXISTS |
| **Exception Process** | NONE EXISTS |
| **Waiver Process** | NONE EXISTS |
| **Override Authority** | NONE - This policy cannot be overridden |
| **Compliance Deadline** | IMMEDIATE for new apps; 30 days for existing non-compliant apps |

### 1.3 Scope

This policy applies to every directory under `apps/` in the Prismatic Platform umbrella:

- All 99 current umbrella applications
- All future applications added to the umbrella
- All applications regardless of domain (core, web, storage, OSINT, AI, social, etc.)
- All applications regardless of maturity (MVP, in-development, production, experimental)
- All applications regardless of ownership (platform team, specialists, AI-generated)

### 1.4 Relationship to Other Policies

This policy incorporates and extends requirements from:

| Policy | Relationship |
|--------|-------------|
| `elixir-best-practices.policy.md` | Subsumes OTP/Elixir rules (Section 9) |
| `quality.md` | Subsumes QDP elimination rules |
| `no-mercy-no-doubts-enforcement.policy.md` | Implements NMND for app-level quality |
| `mandatory-regression-tests.policy.md` | Referenced in Section 5.8 |
| `atom-safety-mandatory.policy.md` | Referenced in Section 4.5 |
| `cascade-quality.md` | Referenced in Section 4 |
| `quality-bypass-absolute-prohibition.policy.md` | Reinforced by Section 13 |

### 1.5 Definitions

| Term | Definition |
|------|-----------|
| **App** | An OTP application under `apps/` in the umbrella |
| **mix.exs** | The project definition file at the root of each app |
| **Quality Gate** | An automated check that MUST pass before code is accepted |
| **Quality DNA** | Per-app JSON state file tracking quality metrics over time |
| **CLAUDE.md** | Per-app documentation file following the standardized template |
| **HARD enforcement** | Violation blocks commits, merges, and deployments |
| **SOFT enforcement** | Violation triggers warnings and must be addressed within a sprint |
| **Public module** | A module without `@moduledoc false` that exposes public functions |
| **Public function** | A function without `@doc false` exported by a module |
| **Facade module** | The top-level module of an app (e.g., `PrismaticApi`) |

---

## 2. Mix.exs Standard Configuration

Every app's `mix.exs` MUST contain a standardized set of fields in `project/0`, `application/0`, and `aliases/0`. This section defines the exact requirements for each.

### 2.1 Required `project/0` Fields

```elixir
def project do
  [
    app: :app_name,                                           # REQUIRED: OTP app name (atom)
    version: "0.1.0",                                         # REQUIRED: SemVer version string
    build_path: "../../_build",                                # REQUIRED: Umbrella build path
    config_path: "../../config/config.exs",                    # REQUIRED: Umbrella config path
    deps_path: "../../deps",                                   # REQUIRED: Umbrella deps path
    lockfile: "../../mix.lock",                                # REQUIRED: Umbrella lockfile path
    elixir: "~> 1.19",                                        # REQUIRED: Minimum Elixir 1.19
    elixirc_paths: elixirc_paths(Mix.env()),                   # REQUIRED: Environment-aware paths
    elixirc_options: [warnings_as_errors: true],               # REQUIRED: Zero warning tolerance
    start_permanent: Mix.env() == :prod,                       # REQUIRED: Crash on failure in prod
    test_coverage: [tool: ExCoveralls],                        # REQUIRED: Coverage tracking
    preferred_cli_env: [coveralls: :test,                      # RECOMMENDED: CLI env preferences
                        "coveralls.detail": :test,
                        "coveralls.html": :test],
    dialyzer: [plt_file: {:no_warn, "priv/plts/dialyzer.plt"}], # REQUIRED: Dialyzer PLT config
    aliases: aliases(),                                        # REQUIRED: Standard aliases
    deps: deps()                                               # REQUIRED: Dependencies
  ]
end
```

#### Field-by-Field Explanation

| Field | Enforcement | Rationale |
|-------|-------------|-----------|
| `app` | HARD | OTP application identity. Must match directory name (snake_case). |
| `version` | HARD | SemVer string. All apps start at `"0.1.0"` and increment per release. |
| `build_path` | HARD | Must point to umbrella `_build`. Ensures unified compilation. |
| `config_path` | HARD | Must point to umbrella `config/config.exs`. Ensures shared configuration. |
| `deps_path` | HARD | Must point to umbrella `deps`. Ensures single dependency resolution. |
| `lockfile` | HARD | Must point to umbrella `mix.lock`. Prevents per-app lock divergence. |
| `elixir` | HARD | Must be `"~> 1.19"`. Platform minimum Elixir version. |
| `elixirc_paths` | HARD | Must use `elixirc_paths/1` function for environment-aware compilation paths. |
| `elixirc_options` | HARD | Must include `[warnings_as_errors: true]`. Zero warning tolerance. |
| `start_permanent` | HARD | Must be `Mix.env() == :prod`. Ensures crash-on-failure in production. |
| `test_coverage` | HARD | Must be `[tool: ExCoveralls]`. Uniform coverage tracking. |
| `dialyzer` | HARD | Must configure PLT file path. Enables type checking. |
| `aliases` | HARD | Must call `aliases/0` function. Standard quality aliases required. |
| `deps` | HARD | Must call `deps/0` function. No inline dependency lists. |

### 2.2 Required `elixirc_paths/1` Function

```elixir
defp elixirc_paths(:test), do: ["lib", "test/support"]
defp elixirc_paths(_), do: ["lib"]
```

- Test support modules live in `test/support/` and are compiled only in test environment.
- Some apps may add `"lib/dev"` for development-only modules. This is acceptable:

```elixir
defp elixirc_paths(:test), do: ["lib", "lib/dev", "test/support"]
defp elixirc_paths(:dev), do: ["lib", "lib/dev"]
defp elixirc_paths(_), do: ["lib"]
```

### 2.3 Required `application/0` Function

```elixir
def application do
  [
    extra_applications: [:logger, :runtime_tools]              # REQUIRED minimum
  ]
end
```

- Apps with an OTP application module MUST include `mod: {AppName.Application, []}`.
- Apps without a supervision tree (pure libraries) omit the `mod` key.
- Additional `:extra_applications` may be added as needed (e.g., `:crypto`, `:ssl`).

### 2.4 Required `aliases/0` Function

```elixir
defp aliases do
  [
    quality: ["format --check-formatted", "credo --strict", "dialyzer"],
    "quality.fast": ["format --check-formatted", "credo --strict"],
    test: ["test"]
  ]
end
```

**Mandatory aliases**:

| Alias | Commands | Purpose |
|-------|----------|---------|
| `quality` | `format --check-formatted`, `credo --strict`, `dialyzer` | Full quality gate check |
| `quality.fast` | `format --check-formatted`, `credo --strict` | Quick quality check (no dialyzer) |

**Optional but recommended aliases**:

| Alias | Commands | Purpose |
|-------|----------|---------|
| `setup` | `deps.get`, `ecto.setup` | First-time project setup |
| `ecto.setup` | `ecto.create`, `ecto.migrate`, `run priv/repo/seeds.exs` | Database setup |
| `ecto.reset` | `ecto.drop`, `ecto.setup` | Database reset |
| `test` | `ecto.create --quiet`, `ecto.migrate --quiet`, `test` | Test with DB setup |

### 2.5 Required Dependencies

Every app MUST include these dev/test dependencies:

```elixir
defp deps do
  [
    # ... app-specific dependencies ...

    # REQUIRED: Development and testing
    {:excoveralls, "~> 0.16", only: :test},

    # REQUIRED: Static analysis (if not inherited from umbrella root)
    # Note: credo and dialyxir are typically umbrella-level dependencies

    # RECOMMENDED: Property-based testing
    {:stream_data, "~> 1.1", only: [:test, :dev]},

    # RECOMMENDED: Documentation generation
    {:ex_doc, "~> 0.31", only: :dev, runtime: false}
  ]
end
```

### 2.6 Forbidden mix.exs Patterns

The following patterns are **FORBIDDEN** in any app's mix.exs:

| Pattern | Reason |
|---------|--------|
| `elixirc_options: [warnings_as_errors: false]` | Violates zero-warning policy |
| `elixirc_options: []` (without warnings_as_errors) | Must explicitly enable warnings_as_errors |
| Hardcoded `elixirc_paths` (not using function) | Must be environment-aware |
| Missing `build_path: "../../_build"` | Must use umbrella build path |
| Missing `deps_path: "../../deps"` | Must use umbrella deps path |
| `elixir: "~> 1.17"` or lower | Must be `"~> 1.19"` |
| Missing `test_coverage` | Coverage tracking is mandatory |
| Missing `dialyzer` config | Dialyzer is mandatory |
| Inline dependency list (no `deps/0` function) | Must use function for maintainability |

---

## 3. Compilation Requirements

### 3.1 Zero Warnings Policy

Every app MUST compile with zero warnings across ALL environments:

```bash
# Development
MIX_ENV=dev mix compile --warnings-as-errors --force

# Test
MIX_ENV=test mix compile --warnings-as-errors --force

# Production
MIX_ENV=prod mix compile --warnings-as-errors --force
```

**Enforcement**: HARD - Any warning is a compile-time error that blocks all downstream operations.

### 3.2 Warning Categories

The following warning categories are captured and treated as errors:

| Category | Example | Enforcement |
|----------|---------|-------------|
| **Unused variables** | `warning: variable "x" is unused` | HARD |
| **Unused imports** | `warning: unused alias Foo` | HARD |
| **Unused functions** | `warning: function foo/1 is unused` | HARD |
| **Deprecated functions** | `warning: Foo.bar/1 is deprecated` | HARD |
| **Pattern match issues** | `warning: this clause cannot match` | HARD |
| **Missing return** | `warning: expression after return is never executed` | HARD |
| **Type mismatches** | `warning: incompatible types` | HARD |
| **Undefined functions** | `warning: Foo.bar/1 is undefined` | HARD |
| **Module attribute warnings** | `warning: module attribute @foo was set but never used` | HARD |
| **Behaviour warnings** | `warning: function foo/1 required by behaviour Bar is not implemented` | HARD |

### 3.3 Dependency Resolution

- All dependencies MUST resolve cleanly (`mix deps.get` exits 0).
- No version conflicts between umbrella apps.
- No deprecated dependency versions when alternatives exist.
- Umbrella dependencies use `in_umbrella: true` -- never Git or Hex references to sibling apps.

### 3.4 Clean Compilation Verification

After any change, the following MUST succeed:

```bash
# Full clean compile (catches stale BEAM files)
mix compile --force --warnings-as-errors

# Incremental compile (catches new issues)
mix compile --warnings-as-errors
```

### 3.5 Nuclear Cache Protocol

When persistent compilation errors or stale BEAM artifacts are suspected:

```bash
# Nuclear cache clean for specific app
rm -rf _build/dev/lib/<app_name>/ebin

# Nuclear cache clean for all apps (last resort)
rm -rf _build && mix deps.get && mix compile --warnings-as-errors

# Nuclear PLT clean (dialyzer issues)
rm -rf priv/plts/dialyzer.plt
```

---

## 4. Static Analysis Requirements

### 4.1 Credo Configuration

Every app MUST pass Credo in strict mode:

```bash
mix credo --strict
```

- Apps inherit the root `.credo.exs` configuration.
- Per-app `.credo.exs` overrides are FORBIDDEN unless explicitly approved and documented.
- Zero Credo issues at any priority level (A, B, C, D, F).

### 4.2 Dialyzer Configuration

Every app MUST pass Dialyzer with the shared PLT:

```bash
mix dialyzer
```

- PLT file stored at `priv/plts/dialyzer.plt` (per-app) or shared umbrella PLT.
- All `@spec` annotations MUST be consistent with actual function behavior.
- No `@dialyzer` suppression attributes unless explicitly documented with rationale.

### 4.3 Formatter Compliance

Every app MUST be fully formatted:

```bash
mix format --check-formatted
```

- Uses the root `.formatter.exs` configuration.
- Per-app `.formatter.exs` is acceptable only for app-specific import formatting.
- No manual formatting deviations.

### 4.4 Forbidden Code Patterns

The following patterns are FORBIDDEN in `lib/` code across all apps:

| Pattern | Reason | Enforcement |
|---------|--------|-------------|
| `String.to_atom(dynamic_input)` | Atom table exhaustion vulnerability | HARD |
| `String.to_existing_atom(user_input)` | Still vulnerable to probing attacks | HARD |
| `Process.sleep/1` in lib/ code | Blocks BEAM scheduler, use GenServer timeouts or `:timer` | HARD |
| `IO.puts/1` or `IO.inspect/1` in lib/ | Use Logger instead | HARD |
| `Map.get(map, key)` without default when map structure is unknown | Unsafe map access, use pattern matching or `Map.get/3` | SOFT |
| `elem(tuple, index)` on user-provided data | Use pattern matching instead | SOFT |
| `Code.eval_string/1` on any external input | Remote code execution vulnerability | HARD |
| `apply(module, function, args)` on user-provided module/function | Arbitrary code execution | HARD |
| `:erlang.binary_to_term/1` on untrusted data | Deserialization vulnerability | HARD |
| Bare `rescue` without specific exception types | Silences unexpected errors | SOFT |
| `try/catch` around entire function body | Anti-pattern; let it crash | SOFT |
| `length(list) > 0` or `length(list) == 0` | O(n) operation; use pattern matching or `Enum.empty?/1` | HARD |
| `Enum.count(enum) > 0` | Same as above; use `Enum.any?/1` or pattern matching | SOFT |

### 4.5 Atom Safety (Mandatory)

Per the `atom-safety-mandatory.policy.md`:

- NEVER use `String.to_atom/1` on dynamic/user-provided data.
- Use `String.to_existing_atom/1` only when the atom is guaranteed to exist.
- Prefer explicit atom maps for known conversions:

```elixir
# CORRECT
@status_map %{"active" => :active, "inactive" => :inactive}
def parse_status(status_string), do: Map.fetch!(@status_map, status_string)

# FORBIDDEN
def parse_status(status_string), do: String.to_atom(status_string)
```

### 4.6 CASCADE Pattern Detection

The following patterns are automatically detected and flagged by the quality system:

| Pattern | Detection | Priority |
|---------|-----------|----------|
| **Type Mismatch** | Dialyzer + custom checks | P0 |
| **Dead Code** | Credo + compilation warnings | P1 |
| **Empty Check** | `length() > 0` and variants | P1 |
| **Timer Replacement** | `Process.sleep` in lib/ | P1 |
| **Nuclear Cache** | Stale BEAM artifacts | P2 |

---

## 5. Testing Requirements

### 5.1 Test Directory Structure

Every app MUST have a `test/` directory with at least one test file:

```
apps/<app_name>/
  test/
    <app_name>/           # Mirror lib/ structure
      module_a_test.exs
      module_b_test.exs
      subdir/
        module_c_test.exs
    support/              # Test helpers and fixtures
      conn_case.ex        # (Phoenix apps)
      data_case.ex        # (Ecto apps)
      fixtures.ex         # Test data builders
    test_helper.exs       # Test configuration
```

### 5.2 Test Coverage Requirements

| Metric | Minimum | Target | Enforcement |
|--------|---------|--------|-------------|
| **Line coverage** | 60% | 90%+ | SOFT (60%), HARD (below 40%) |
| **Function coverage** | 70% | 95%+ | SOFT |
| **Module coverage** | 80% (public modules with tests) | 100% | SOFT |
| **Critical path coverage** | 100% | 100% | HARD |

Coverage is tracked via ExCoveralls:

```bash
MIX_ENV=test mix coveralls
MIX_ENV=test mix coveralls.html  # HTML report
MIX_ENV=test mix coveralls.json  # JSON report for CI
```

### 5.3 Test Quantity Requirements

| App Category | Minimum Tests | Rationale |
|-------------|---------------|-----------|
| **Core/Foundation** (prismatic_core, prismatic_storage_core) | 50+ | Foundation reliability |
| **Storage Adapters** (prismatic_storage_*) | 30+ | Data integrity |
| **Web Apps** (prismatic_web, prismatic_*_web) | 40+ | UI reliability |
| **Domain Apps** (prismatic_osint_*, ai_*) | 20+ | Domain logic correctness |
| **Library Apps** (prismatic_traits, prismatic_algorithms) | 15+ | API contract verification |
| **Minimal Apps** (new, experimental) | 5+ | Basic smoke tests |

### 5.4 Test Categories

Every app SHOULD have tests in these categories (where applicable):

| Category | Purpose | Location | Enforcement |
|----------|---------|----------|-------------|
| **Unit tests** | Individual module/function testing | `test/<app>/` | HARD (at least 1 per public module) |
| **Integration tests** | Cross-module interaction testing | `test/integration/` | SOFT |
| **Property-based tests** | Generative testing for complex logic | `test/property/` | SOFT (HARD for algorithms) |
| **Contract tests** | Behaviour/protocol compliance | `test/<app>/` | HARD (for behaviours) |
| **Regression tests** | Prevent bug recurrence | `test/<app>/` | HARD (per regression policy) |

### 5.5 Test Quality Standards

Every test MUST:

| Requirement | Enforcement |
|-------------|-------------|
| Have a descriptive test name explaining WHAT is being tested | HARD |
| Follow Arrange-Act-Assert (AAA) pattern | SOFT |
| Be independent (no test ordering dependencies) | HARD |
| Clean up after itself (no side effects leaking between tests) | HARD |
| Not use `Process.sleep/1` for timing (use `assert_receive` or `eventually`) | HARD |
| Use `async: true` where possible for parallel execution | SOFT |
| Not rely on external services (mock at boundaries) | HARD |

### 5.6 Test Naming Convention

```elixir
describe "function_name/arity" do
  test "returns {:ok, result} when input is valid" do
    # ...
  end

  test "returns {:error, :invalid_input} when input is nil" do
    # ...
  end

  test "raises ArgumentError when arity exceeds limit" do
    # ...
  end
end
```

### 5.7 ExCoveralls Configuration

Every app with `test_coverage: [tool: ExCoveralls]` in mix.exs MUST also have `coveralls.json` at the app root (or inherit from umbrella root):

```json
{
  "coverage_options": {
    "minimum_coverage": 60,
    "treat_no_relevant_lines_as_covered": true
  },
  "skip_files": [
    "test/support",
    "lib/mix/tasks"
  ]
}
```

### 5.8 Regression Test Requirements

Per the `mandatory-regression-tests.policy.md`:

- EVERY bug fix MUST include a regression test.
- The regression test MUST fail before the fix is applied.
- The regression test MUST pass after the fix is applied.
- The regression test MUST be documented in the commit message.

---

## 6. Documentation Requirements

### 6.1 CLAUDE.md Requirement

Every app MUST have a `CLAUDE.md` file at its root directory. The exact template is defined in [Section 15](#15-claudemd-template).

| Attribute | Requirement | Enforcement |
|-----------|-------------|-------------|
| File exists | `apps/<app>/CLAUDE.md` | HARD |
| Sections complete | All required sections present | HARD |
| Content meaningful | Not placeholder/stub content | SOFT |
| Updated with changes | Reflects current state | SOFT |

### 6.2 Module Documentation

Every public module (without `@moduledoc false`) MUST have a `@moduledoc`:

```elixir
defmodule PrismaticExample.MyModule do
  @moduledoc """
  Brief one-line description of the module.

  Longer description explaining the module's purpose, responsibilities,
  and how it fits into the broader architecture.

  ## Examples

      iex> PrismaticExample.MyModule.hello()
      :world

  ## Architecture Notes

  This module is part of the [domain] subsystem and interacts with
  [other modules] via [mechanism].
  """
end
```

**Requirements**:

| Element | Requirement | Enforcement |
|---------|-------------|-------------|
| `@moduledoc` present | On every public module | HARD |
| First line | Brief description (one sentence) | SOFT |
| Body | Explains purpose and responsibilities | SOFT |
| Examples | At least one usage example | SOFT |

### 6.3 Function Documentation

Every public function MUST have `@doc` and `@spec`:

```elixir
@doc """
Fetches a user by their unique identifier.

Returns `{:ok, user}` if found, `{:error, :not_found}` otherwise.

## Parameters

  - `user_id` - The UUID of the user to fetch.
  - `opts` - Optional keyword list:
    - `:preload` - List of associations to preload (default: `[]`).

## Examples

    iex> fetch_user("550e8400-e29b-41d4-a716-446655440000")
    {:ok, %User{id: "550e8400-e29b-41d4-a716-446655440000", name: "Jan"}}

    iex> fetch_user("nonexistent")
    {:error, :not_found}
"""
@spec fetch_user(String.t(), keyword()) :: {:ok, User.t()} | {:error, :not_found}
def fetch_user(user_id, opts \\ []) do
  # ...
end
```

**Requirements**:

| Element | Requirement | Enforcement |
|---------|-------------|-------------|
| `@doc` present | On every public function | HARD |
| `@spec` present | On every public function | HARD |
| Parameter docs | Document each parameter | SOFT |
| Return value docs | Document return types | SOFT |
| Examples | At least one example | SOFT |

### 6.4 Callback Documentation

Every callback implementation MUST use `@impl true`:

```elixir
@impl true
def init(opts) do
  {:ok, %{opts: opts}}
end

@impl true
def handle_call(:get_state, _from, state) do
  {:reply, state, state}
end
```

**Enforcement**: HARD - Missing `@impl true` on behaviour callbacks generates a compilation warning, which is treated as an error by `warnings_as_errors: true`.

### 6.5 Type Documentation

Complex types MUST be documented with `@typedoc`:

```elixir
@typedoc """
A security rating grade from A (best) to F (worst).
"""
@type grade :: :a | :b | :c | :d | :e | :f

@typedoc """
Complete security rating assessment for an organization.
"""
@type rating :: %{
  grade: grade(),
  score: 300..900,
  factors: [factor()],
  assessed_at: DateTime.t()
}
```

### 6.6 Internal Module Documentation

Modules marked with `@moduledoc false` are exempt from documentation requirements but MUST still have:

- `@spec` on all public functions (even if internal-use-only).
- `@impl true` on all callback implementations.
- Inline comments for complex logic explaining "why", not "what".

---

## 7. Code Style Requirements

### 7.1 Formatter Compliance

All code MUST be formatted with `mix format`. The root `.formatter.exs` governs all apps:

```bash
mix format --check-formatted
```

No deviations. No manual formatting. The formatter is the authority.

### 7.2 Naming Conventions

#### 7.2.1 Forbidden Module Name Suffixes

| Suffix | Status | Alternative |
|--------|--------|-------------|
| `Manager` | FORBIDDEN | Use domain-specific name (e.g., `SessionCoordinator`, `TaskOrchestrator`) |
| `Handler` | FORBIDDEN | Use domain-specific name (e.g., `EventProcessor`, `MessageRouter`) |
| `Utils` | FORBIDDEN | Group by domain (e.g., `DateHelpers` -> `Temporal`, `StringUtils` -> specific module) |
| `Helper` | FORBIDDEN | Same as Utils - group by responsibility |
| `Service` (without domain prefix) | FORBIDDEN | Always prefix with domain (e.g., `SecurityRatingService`) |
| `Base` (as a module name) | DISCOURAGED | Use behaviours instead |
| `Common` | FORBIDDEN | Split into specific modules |

#### 7.2.2 Module Naming Pattern

```elixir
# CORRECT: Domain-specific, descriptive names
defmodule PrismaticPerimeter.SecurityRatingCalculator do
defmodule PrismaticOsintCore.SourceRegistry do
defmodule PrismaticStorage.AdapterCoordinator do

# FORBIDDEN: Generic, non-descriptive names
defmodule PrismaticPerimeter.Utils do
defmodule PrismaticOsintCore.Manager do
defmodule PrismaticStorage.Helper do
```

#### 7.2.3 Function Naming

| Convention | Example | Enforcement |
|-----------|---------|-------------|
| Verbs for actions | `create_session/1`, `delete_record/1` | SOFT |
| `?` suffix for boolean returns | `valid?/1`, `active?/1` | HARD |
| `!` suffix for raising versions | `fetch!/1`, `create!/1` | HARD |
| `get_` prefix returns value or nil | `get_user/1` | SOFT |
| `fetch_` prefix returns `{:ok, _} \| {:error, _}` | `fetch_user/1` | SOFT |
| `list_` prefix returns list | `list_users/0` | SOFT |

### 7.3 Error Handling Pattern

All functions that can fail MUST use the `{:ok, result} | {:error, reason}` pattern:

```elixir
# CORRECT
@spec create_user(map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
def create_user(attrs) do
  %User{}
  |> User.changeset(attrs)
  |> Repo.insert()
end

# FORBIDDEN: Returning nil for errors
def create_user(attrs) do
  case Repo.insert(User.changeset(%User{}, attrs)) do
    {:ok, user} -> user
    {:error, _} -> nil  # FORBIDDEN - swallows error information
  end
end
```

### 7.4 Pure Functions

Functions in domain logic modules MUST be pure (deterministic, no side effects) wherever possible:

```elixir
# CORRECT: Pure function
@spec calculate_risk_score([Evidence.t()]) :: float()
def calculate_risk_score(evidence_list) do
  evidence_list
  |> Enum.map(& &1.severity_weight)
  |> Enum.sum()
  |> normalize_score()
end

# Side effects belong at system edges (controllers, GenServer callbacks, etc.)
```

### 7.5 Guard Clauses

Use guard clauses for type validation on public function boundaries:

```elixir
# CORRECT
def process_score(score) when is_float(score) and score >= 0.0 and score <= 1.0 do
  # ...
end

# CORRECT: Multiple clauses with guards
def format_grade(:a), do: "A - Excellent"
def format_grade(:b), do: "B - Good"
def format_grade(grade) when is_atom(grade), do: "#{grade |> Atom.to_string() |> String.upcase()}"
```

### 7.6 No Magic Numbers

All numeric constants MUST be defined as module attributes:

```elixir
# CORRECT
@max_retry_attempts 3
@timeout_ms 5_000
@min_confidence_score 0.95

def retry_operation(op) do
  Enum.reduce_while(1..@max_retry_attempts, {:error, :not_started}, fn attempt, _acc ->
    # ...
  end)
end

# FORBIDDEN
def retry_operation(op) do
  Enum.reduce_while(1..3, {:error, :not_started}, fn attempt, _acc ->  # Magic number!
    # ...
  end)
end
```

### 7.7 Pipe Operator Usage

- Use pipes for data transformation chains (3+ steps).
- Do NOT use pipes for single operations.
- First argument in a pipe MUST be data, not a function call.

```elixir
# CORRECT: Pipe chain for transformation
users
|> Enum.filter(&active?/1)
|> Enum.sort_by(& &1.name)
|> Enum.map(&format_user/1)

# CORRECT: Single operation without pipe
result = Enum.map(list, &transform/1)

# FORBIDDEN: Starting pipe with function call
Repo.all(User)
|> Enum.filter(&active?/1)  # Acceptable - Repo.all returns data

String.trim(input)
|> String.downcase()  # Discouraged for only 2 steps; acceptable but not preferred
```

### 7.8 Early Returns

Prefer early returns over deeply nested conditions:

```elixir
# CORRECT: Early return pattern
def process(input) do
  with {:ok, validated} <- validate(input),
       {:ok, enriched} <- enrich(validated),
       {:ok, result} <- execute(enriched) do
    {:ok, result}
  end
end

# FORBIDDEN: Deep nesting
def process(input) do
  case validate(input) do
    {:ok, validated} ->
      case enrich(validated) do
        {:ok, enriched} ->
          case execute(enriched) do
            {:ok, result} -> {:ok, result}
            error -> error
          end
        error -> error
      end
    error -> error
  end
end
```

---

## 8. Quality DNA Requirements

### 8.1 File Requirement

Every app MUST have a Quality DNA state file at:

```
apps/<app_name>/.claude/quality-dna/current-state.json
```

### 8.2 Standard Schema

```json
{
  "last_check": "2026-02-07T10:00:00.000000Z",
  "generated_at": "2026-02-07T10:00:05.000000Z",
  "quality_score": 100,
  "enforcement_level": "optimal",
  "check_count": 42,
  "auto_evolution_count": 7,
  "emergency_blocks_active": false,
  "platform_state": {
    "quality_floor": 95,
    "warning_threshold": 98,
    "check_interval_minutes": 5
  },
  "guardian_version": "1.0.0",
  "app_name": "prismatic_example",
  "domains": {
    "compilation": {"status": "clean", "warnings": 0},
    "credo": {"status": "clean", "violations": 0},
    "dialyzer": {"status": "clean", "violations": 0},
    "test_coverage": {"status": "tracked", "percentage": 87.5},
    "documentation": {"moduledoc_coverage": 100, "spec_coverage": 95},
    "security": {"atom_safety": true, "no_eval": true}
  }
}
```

### 8.3 Schema Field Definitions

| Field | Type | Description | Required |
|-------|------|-------------|----------|
| `last_check` | ISO 8601 datetime | When last quality check ran | YES |
| `generated_at` | ISO 8601 datetime | When this file was generated | YES |
| `quality_score` | 0-100 integer | Composite quality score | YES |
| `enforcement_level` | string | `optimal`, `warning`, `critical`, `emergency` | YES |
| `check_count` | integer | Total quality checks performed | YES |
| `auto_evolution_count` | integer | Automatic improvements applied | YES |
| `emergency_blocks_active` | boolean | Whether commit blocking is active | YES |
| `platform_state` | object | Quality Floor Guardian configuration | YES |
| `guardian_version` | string | Version of Quality Floor Guardian | YES |
| `app_name` | string | OTP application name | YES |
| `domains` | object | Per-domain quality metrics | YES |

### 8.4 Quality Score Calculation

The quality score (0-100) is calculated from the compliance scoring in [Section 12](#12-compliance-scoring). The Quality Floor Guardian monitors this score and triggers enforcement actions based on thresholds.

### 8.5 Automatic Updates

Quality DNA files are updated automatically by:

1. **Quality Floor Guardian** - Periodic checks (every 5 minutes when running).
2. **Pre-commit hooks** - On every commit attempt.
3. **CI pipeline** - On every push.
4. **Manual trigger** - `mix quality.enforce_standard`.

---

## 9. OTP/Elixir Best Practices

### 9.1 Process Architecture

| Rule | Description | Enforcement |
|------|-------------|-------------|
| **Process per entity** | Every stateful entity gets its own process | HARD |
| **No shared mutable state** | Processes communicate via messages, not shared state | HARD |
| **Supervision tree first** | Design supervision tree BEFORE writing code | HARD |
| **Let it crash** | Don't defensively catch errors in process logic; let supervisor handle | HARD |
| **Named processes** | Use Registry or named processes for discoverability | SOFT |

### 9.2 GenServer Rules

| Rule | Enforcement |
|------|-------------|
| Use GenServer ONLY when state AND lifecycle exist | HARD |
| Separate client API from server callbacks | HARD |
| Use `call/2` for synchronous, `cast/2` for async fire-and-forget | HARD |
| Keep `handle_*` callbacks fast (no blocking operations) | HARD |
| Document state shape in `@moduledoc` | SOFT |
| Implement `@impl true` on ALL callbacks | HARD |
| Use `{:ok, state}` from `init/1`, never crash in init | HARD |

### 9.3 Supervision Strategy

| Strategy | When to Use |
|----------|-------------|
| `:one_for_one` | Children are independent (default choice) |
| `:one_for_all` | All children must be in sync (coordinated services) |
| `:rest_for_one` | Children have ordered dependencies |

### 9.4 Functional Purity

| Domain | Side Effects Allowed? |
|--------|-----------------------|
| Domain logic modules (`lib/<app>/domain/`) | NO - Pure functions only |
| Boundary modules (controllers, GenServer callbacks) | YES - Side effects at edges |
| Storage/persistence modules | YES - IO at system boundaries |
| Utility/helper modules | NO - Pure functions only |

### 9.5 The Meta-Rule

> **If the same solution could be written identically in Node.js, it is WRONG.**

Every module must leverage Elixir's unique strengths:

- Pattern matching over conditional logic
- Processes over shared state
- Behaviours over inheritance
- Protocols over type checking
- Supervision over error handling
- Message passing over function calls for state coordination
- Streams/Flow for data processing over imperative loops
- ETS for concurrent reads over in-process state

### 9.6 Context vs. Module vs. Process

| Concept | Definition | Example |
|---------|-----------|---------|
| **Context** | Boundary of responsibility | `Prismatic.Investigations` |
| **Module** | Implementation detail | `Prismatic.Investigations.Case` |
| **Process** | Runtime entity | `Prismatic.Investigations.RunCoordinator` |

NEVER conflate these concepts. A context is NOT a module. A module is NOT a process.

### 9.7 Startup Discipline

- Application startup (`Application.start/2`) MUST be fast (<5 seconds).
- Heavy initialization (loading large datasets, building caches) MUST happen asynchronously after startup.
- Use `Task.start_link/1` or dedicated GenServer for deferred initialization.
- NEVER block the supervision tree startup.

---

## 10. Performance Requirements

### 10.1 Query Patterns

| Pattern | Status | Alternative |
|---------|--------|-------------|
| N+1 queries | FORBIDDEN | Use `Ecto.Query.preload/3` or `join` |
| `Repo.all()` without limit | DISCOURAGED | Use pagination (`Scrivener` or manual LIMIT/OFFSET) |
| Full table scans in production | FORBIDDEN | Add appropriate indexes |
| Missing indexes on foreign keys | FORBIDDEN | Every FK MUST have an index |

### 10.2 ETS Usage

- Use ETS for hot data that requires concurrent reads.
- ETS tables MUST be owned by a supervisor or dedicated process.
- Use `read_concurrency: true` for read-heavy tables.
- Use `write_concurrency: true` for write-heavy tables.
- NEVER use ETS as a substitute for a proper database.

### 10.3 Telemetry Events

Every app MUST emit telemetry events for key operations:

```elixir
# Required telemetry event pattern
:telemetry.execute(
  [:app_name, :operation, :start | :stop | :exception],
  %{system_time: System.system_time()},   # measurements
  %{operation: :operation_name}             # metadata
)
```

Minimum required events:

| Event | When | Enforcement |
|-------|------|-------------|
| `[:app_name, :request, :start]` | Beginning of significant operation | SOFT |
| `[:app_name, :request, :stop]` | Completion with duration measurement | SOFT |
| `[:app_name, :request, :exception]` | Unhandled exception in operation | SOFT |

### 10.4 GenServer Callback Performance

| Rule | Enforcement |
|------|-------------|
| No blocking calls in `handle_call/3` (>100ms) | HARD |
| No blocking calls in `handle_cast/2` (>100ms) | HARD |
| No HTTP requests in GenServer callbacks | HARD - Use Task.async |
| No database queries that might be slow in callbacks | SOFT - Prefer Task.async for queries |

### 10.5 Memory Management

| Rule | Enforcement |
|------|-------------|
| No unbounded process mailboxes | HARD |
| Stream large datasets (don't load entirely into memory) | HARD |
| Clean up ETS entries when no longer needed | SOFT |
| Monitor process memory for GenServers holding state | SOFT |

---

## 11. Security Requirements

### 11.1 No Hardcoded Secrets

| Rule | Enforcement |
|------|-------------|
| No API keys in source code | HARD |
| No passwords in source code | HARD |
| No tokens in source code | HARD |
| No connection strings with credentials in source code | HARD |
| Use `System.get_env/1` or `System.fetch_env!/1` for secrets | HARD |
| Never log secrets (even at debug level) | HARD |

### 11.2 Input Validation

| Rule | Enforcement |
|------|-------------|
| Validate all external input at system boundaries | HARD |
| Use Ecto changesets for structured validation | SOFT |
| Use guard clauses for type validation | SOFT |
| Reject unexpected input types early | HARD |
| Sanitize user input before storage | HARD |

### 11.3 Code Execution Safety

| Pattern | Status | Enforcement |
|---------|--------|-------------|
| `Code.eval_string/1` on user input | FORBIDDEN | HARD |
| `Code.eval_file/1` on user-controlled paths | FORBIDDEN | HARD |
| `apply/3` with user-controlled module/function | FORBIDDEN | HARD |
| `:erlang.binary_to_term/1` on untrusted data | FORBIDDEN | HARD |
| `:erlang.binary_to_term/2` with `[:safe]` on untrusted data | ALLOWED | - |
| Dynamic module creation from user input | FORBIDDEN | HARD |

### 11.4 Database Security

| Rule | Enforcement |
|------|-------------|
| Use parameterized queries (Ecto handles this) | HARD |
| Never concatenate user input into SQL strings | HARD |
| Use `Ecto.Query.fragment/1` with parameters, not string interpolation | HARD |
| Validate all query parameters at the boundary | HARD |

### 11.5 File System Security

| Rule | Enforcement |
|------|-------------|
| Validate file paths to prevent traversal attacks | HARD |
| Never use user input directly in file paths | HARD |
| Use `Path.expand/1` and verify within expected directory | HARD |
| Set appropriate file permissions on created files | SOFT |

### 11.6 Authentication and Authorization

| Rule | Enforcement |
|------|-------------|
| All API endpoints require authentication (unless explicitly public) | HARD |
| Use RBAC for authorization decisions | HARD |
| Log all authentication failures | HARD |
| Rate limit authentication endpoints | HARD |

---

## 12. Compliance Scoring

### 12.1 Scoring Matrix

| # | Criterion | Points | Enforcement | Verification Method |
|---|-----------|--------|-------------|---------------------|
| 1 | Elixir version `~> 1.19` in mix.exs | 5 | HARD | Parse mix.exs |
| 2 | `warnings_as_errors: true` in mix.exs | 10 | HARD | Parse mix.exs |
| 3 | Dialyzer config in mix.exs | 10 | HARD | Parse mix.exs |
| 4 | `test_coverage: [tool: ExCoveralls]` in mix.exs | 5 | HARD | Parse mix.exs |
| 5 | `quality` alias in mix.exs | 5 | HARD | Parse mix.exs |
| 6 | `CLAUDE.md` exists with required sections | 10 | HARD | File check + section scan |
| 7 | Quality DNA file exists | 5 | HARD | File check |
| 8 | Zero compilation warnings | 15 | HARD | `mix compile --warnings-as-errors` |
| 9 | Credo clean (strict mode) | 10 | HARD | `mix credo --strict` |
| 10 | `@moduledoc` on all public modules | 10 | SOFT | AST scan |
| 11 | `@spec` on all public functions | 10 | SOFT | AST scan |
| 12 | `@impl true` on all callback implementations | 5 | SOFT | AST scan |
| **TOTAL** | | **100** | | |

### 12.2 Score Thresholds

| Score Range | Grade | Status | Meaning |
|-------------|-------|--------|---------|
| **100** | PERFECT | Green | Full compliance. No action needed. |
| **95-99** | EXCELLENT | Green | Minor soft-enforcement items. Address opportunistically. |
| **80-94** | PASS | Yellow | Meets minimum. Must address HARD violations immediately. |
| **60-79** | FAILING | Orange | Below minimum. Merge blocked. 7-day remediation deadline. |
| **40-59** | CRITICAL | Red | Seriously non-compliant. Commit blocked. Immediate remediation. |
| **0-39** | EMERGENCY | Red | Fundamentally non-compliant. All operations blocked. |

### 12.3 HARD vs. SOFT Enforcement

| Enforcement | Meaning | Consequence of Violation |
|-------------|---------|--------------------------|
| **HARD** | MUST comply. No exceptions. | Commits blocked. Merges blocked. CI fails. |
| **SOFT** | SHOULD comply. Track for improvement. | Warning issued. Tracked in Quality DNA. Sprint deadline. |

### 12.4 Score Calculation Formula

```
total_score = sum(criterion_score for each criterion)

where criterion_score =
  full_points if fully compliant,
  0 if non-compliant (HARD criteria),
  partial_points if partially compliant (SOFT criteria)
```

Partial scoring for SOFT criteria:

| Criterion | Partial Scoring |
|-----------|----------------|
| `@moduledoc` coverage | `10 * (modules_with_moduledoc / total_public_modules)` |
| `@spec` coverage | `10 * (functions_with_spec / total_public_functions)` |
| `@impl` coverage | `5 * (callbacks_with_impl / total_callbacks)` |

---

## 13. Enforcement Protocol

### 13.1 Enforcement Levels

| Level | Score | Actions |
|-------|-------|---------|
| **OPTIMAL** | 95-100 | Monitor only. Quality DNA updated. No interventions. |
| **WARNING** | 80-94 | Alert issued. Deadline set (14 days). Quality DNA updated with warning state. |
| **CRITICAL** | 60-79 | Merge requests blocked. Deadline set (7 days). Escalation to tech lead. Quality DNA enters critical state. |
| **EMERGENCY** | <60 | ALL commits blocked for affected app. Immediate remediation required. Quality Floor Guardian activates emergency mode. Quality DNA enters emergency state with `emergency_blocks_active: true`. |

### 13.2 Automated Enforcement Points

| Enforcement Point | When | What Happens |
|-------------------|------|-------------|
| **Pre-commit hook** | Before every commit | Runs `quality.fast` alias. Blocks commit on failure. |
| **CI pipeline** | On every push | Runs full `quality` alias + tests. Blocks merge on failure. |
| **Quality Floor Guardian** | Every 5 minutes | Monitors quality scores. Triggers alerts and blocks. |
| **Session lifecycle** | On session start/end | Runs baseline check and evolution scan. |

### 13.3 Violation Resolution Protocol

When a violation is detected:

1. **IDENTIFY**: Automated tooling identifies the specific violation and affected criterion.
2. **CLASSIFY**: Violation is classified as HARD or SOFT.
3. **NOTIFY**: Developer/AI agent is notified with specific file, line, and remediation guidance.
4. **TRACK**: Violation is recorded in Quality DNA.
5. **REMEDIATE**: Developer/AI agent fixes the violation.
6. **VERIFY**: Automated tooling verifies the fix.
7. **UPDATE**: Quality DNA is updated with new score.

### 13.4 Escalation Path

```
Violation Detected
    |
    v
SOFT violation? ----YES----> Warning + 14-day deadline
    |                              |
    NO                        Deadline passed?
    |                              |
    v                         YES: Escalate to HARD
HARD violation? ----YES----> Block commits/merges
    |                              |
    v                        Unresolved after 7 days?
EMERGENCY (<60)?                   |
    |                         YES: Escalate to EMERGENCY
    YES
    |
    v
Block ALL operations for app
Immediate escalation to platform lead
```

### 13.5 Bypass Prohibition

Per the `quality-bypass-absolute-prohibition.policy.md`:

- There is NO mechanism to bypass quality gates.
- `--no-verify` is ABSOLUTELY FORBIDDEN.
- `--skip-quality` does not exist and MUST NOT be created.
- Any attempt to bypass quality enforcement is a L4 SUPREME REVIEW violation.

---

## 14. Verification Commands

### 14.1 Per-App Verification

```bash
# Check single app compliance
mix quality.enforce_standard --app prismatic_example

# Auto-fix violations where possible
mix quality.enforce_standard --app prismatic_example --fix

# Verbose output with per-criterion detail
mix quality.enforce_standard --app prismatic_example --verbose

# JSON output for CI integration
mix quality.enforce_standard --app prismatic_example --format json
```

### 14.2 Platform-Wide Verification

```bash
# Check ALL 99 apps
mix quality.enforce_standard

# Check all apps with auto-fix
mix quality.enforce_standard --fix

# Generate compliance report
mix quality.enforce_standard --report

# Check only HARD criteria (fast check)
mix quality.enforce_standard --hard-only
```

### 14.3 Specific Checks

```bash
# Standardize mix.exs across all apps
mix quality.standardize_mix

# Standardize mix.exs for specific app
mix quality.standardize_mix --app prismatic_example

# Preview changes without applying
mix quality.standardize_mix --dry-run

# Run quality gates (compilation + credo + dialyzer)
mix quality.gates

# Run quality gates for specific app
mix quality.gates --app prismatic_example

# Check CLAUDE.md compliance
mix quality.enforce_standard --check docs

# Check Quality DNA compliance
mix quality.enforce_standard --check quality-dna
```

### 14.4 CI Integration

```yaml
# .gitlab-ci.yml snippet
quality_standard:
  stage: quality
  script:
    - mix quality.enforce_standard --format json --output quality-report.json
    - 'test $(jq ".total_score" quality-report.json) -ge 80'
  artifacts:
    paths:
      - quality-report.json
    reports:
      junit: quality-report.json
```

### 14.5 Quick Reference

| What to Check | Command | Enforcement |
|---------------|---------|-------------|
| Full compliance | `mix quality.enforce_standard` | All criteria |
| mix.exs only | `mix quality.standardize_mix --dry-run` | Section 2 |
| Compilation | `mix compile --warnings-as-errors --force` | Section 3 |
| Credo | `mix credo --strict` | Section 4.1 |
| Dialyzer | `mix dialyzer` | Section 4.2 |
| Formatting | `mix format --check-formatted` | Section 4.3 |
| Tests | `mix test` | Section 5 |
| Coverage | `MIX_ENV=test mix coveralls` | Section 5.2 |
| All quality gates | `mix quality.gates` | Sections 3-4 |

---

## 15. CLAUDE.md Template

Every app MUST have a `CLAUDE.md` file following this exact template. Sections marked REQUIRED must be present; sections marked RECOMMENDED should be present for apps with sufficient complexity.

````markdown
# CLAUDE.md - <App Display Name>

**Version**: <version>
**Status**: <In Development | MVP | Production | Experimental | Deprecated>
**Created**: <YYYY-MM-DD>
**Port**: <port number, if applicable>

---

## Navigation

| Link | Description |
|------|-------------|
| [Main Project](../../CLAUDE.md) | Platform overview |
| [Apps Overview](../README.md) | All applications |

---

## Overview                                                    <!-- REQUIRED -->

Brief description of what this app does, its role in the platform,
and its primary responsibilities. 3-5 sentences minimum.

### Key Characteristics

| Characteristic | Value |
|---------------|-------|
| **Domain** | <domain> |
| **Type** | <library \| service \| web \| api> |
| **OTP Application** | <yes \| no> |
| **Dependencies** | <count> umbrella deps |
| **Public Modules** | <count> |
| **Lines of Code** | <count> |

---

## Architecture                                                <!-- REQUIRED -->

### Supervision Tree (if OTP application)

```
<AppName>.Application (Supervisor)
+-- <child processes>
```

### Key Components

Brief description of major modules and their responsibilities.

---

## API Reference                                               <!-- REQUIRED -->

### Public Functions

Document the primary public API of the facade module(s).

```elixir
# Example usage
{:ok, result} = AppName.primary_function(args)
```

---

## Configuration                                               <!-- RECOMMENDED -->

### Application Configuration

```elixir
config :<app_name>,
  key: value
```

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `VAR_NAME` | `default` | Description |

---

## Dependencies                                                <!-- REQUIRED -->

### Umbrella Dependencies

| Dependency | Purpose |
|-----------|---------|
| `:prismatic_core` | Core utilities |

### External Dependencies

| Dependency | Version | Purpose |
|-----------|---------|---------|
| `:phoenix` | `~> 1.7` | Web framework |

---

## Testing                                                     <!-- REQUIRED -->

### Running Tests

```bash
mix test apps/<app_name>/test/
```

### Test Categories

| Category | Count | Description |
|----------|-------|-------------|
| Unit | <count> | Module-level tests |
| Integration | <count> | Cross-module tests |

---

## Quality                                                     <!-- REQUIRED -->

### Current Score

| Criterion | Status |
|-----------|--------|
| Compilation (zero warnings) | <pass/fail> |
| Credo (strict) | <pass/fail> |
| Dialyzer | <pass/fail> |
| Test coverage | <percentage>% |
| @moduledoc coverage | <percentage>% |
| @spec coverage | <percentage>% |

---

## Troubleshooting                                             <!-- RECOMMENDED -->

### Common Issues

Document known issues and their solutions.

---

## Links                                                       <!-- RECOMMENDED -->

- [Related App 1](../related_app_1/CLAUDE.md)
- [AIAD Agent](../../.aiad/agents/<agent>.agent.md)

---

*Built with precision. Ready for the future.*
*Version <version> | <date>*
````

### 15.1 Required Sections

| Section | Purpose | Minimum Content |
|---------|---------|----------------|
| **Overview** | What the app does | 3-5 sentences + key characteristics table |
| **Architecture** | How the app is structured | Supervision tree (if OTP) + component descriptions |
| **API Reference** | How to use the app | Primary public functions with examples |
| **Dependencies** | What the app depends on | Umbrella + external dependency tables |
| **Testing** | How to test the app | Test commands + category counts |
| **Quality** | Current quality status | Criterion status table |

### 15.2 Recommended Sections

| Section | When Required |
|---------|--------------|
| **Configuration** | When app has configurable settings |
| **Troubleshooting** | When common issues exist |
| **Links** | When related resources exist |
| **Navigation** | Always recommended for discoverability |

### 15.3 CLAUDE.md Quality Scoring

| Criterion | Points |
|-----------|--------|
| File exists | 3/10 |
| All REQUIRED sections present | 4/10 |
| Content is meaningful (not stubs) | 2/10 |
| RECOMMENDED sections present | 1/10 |
| **Total** | **10/10** |

---

## Appendix A: Complete App Inventory

All 99 umbrella applications subject to this policy:

| # | App | Domain | Type |
|---|-----|--------|------|
| 1 | `ai_alignment_core` | AI Safety | Library |
| 2 | `ai_drift` | AI Monitoring | Service |
| 3 | `ai_drift_web` | AI Monitoring | Web |
| 4 | `ai_interpretability` | AI Safety | Library |
| 5 | `ai_metacognitive` | AI Safety | Library |
| 6 | `ai_safety` | AI Safety | Library |
| 7 | `ai_transparency` | AI Safety | Library |
| 8 | `ai_value_align` | AI Safety | Library |
| 9 | `prismatic` | Core | Service |
| 10 | `prismatic_3nl` | Framework | Library |
| 11 | `prismatic_agents` | Agents | Service |
| 12 | `prismatic_algorithms` | Core | Library |
| 13 | `prismatic_annihilation` | Testing | Library |
| 14 | `prismatic_api` | API | Web |
| 15 | `prismatic_audio` | Media | Library |
| 16 | `prismatic_audit` | Governance | Service |
| 17 | `prismatic_auth` | Security | Service |
| 18 | `prismatic_bifurcation` | Analytics | Library |
| 19 | `prismatic_blackboard` | Patterns | Library |
| 20 | `prismatic_browser` | Crawling | Service |
| 21 | `prismatic_cer` | Compliance | Library |
| 22 | `prismatic_claude` | AI Integration | Service |
| 23 | `prismatic_compliance` | Governance | Library |
| 24 | `prismatic_compression` | Data | Library |
| 25 | `prismatic_core` | Foundation | Library |
| 26 | `prismatic_crawler` | Crawling | Service |
| 27 | `prismatic_crawler_core` | Crawling | Library |
| 28 | `prismatic_credo` | Quality | Library |
| 29 | `prismatic_czech_autocrawler` | OSINT/Czech | Service |
| 30 | `prismatic_czech_courts` | OSINT/Czech | Service |
| 31 | `prismatic_dark` | Security | Service |
| 32 | `prismatic_dd` | Due Diligence | Service |
| 33 | `prismatic_deduction` | Logic | Library |
| 34 | `prismatic_detection_engine` | Security | Service |
| 35 | `prismatic_embodiment` | AI | Library |
| 36 | `prismatic_evil` | Security Testing | Library |
| 37 | `prismatic_hawkeye` | Visitor Intelligence | Service |
| 38 | `prismatic_hawkeye_web` | Visitor Intelligence | Web |
| 39 | `prismatic_influence` | Analytics | Library |
| 40 | `prismatic_ir_pvm` | Reasoning | Service |
| 41 | `prismatic_ir_pvm_web` | Reasoning | Web |
| 42 | `prismatic_kernel` | Foundation | Library |
| 43 | `prismatic_labs` | Sandbox | Service |
| 44 | `prismatic_lean` | Formal Verification | Library |
| 45 | `prismatic_lean4` | Formal Verification | Library |
| 46 | `prismatic_logic_prolog` | Logic | Library |
| 47 | `prismatic_manipulation` | Analytics | Library |
| 48 | `prismatic_mcp` | Protocol | Service |
| 49 | `prismatic_modalities` | AI | Library |
| 50 | `prismatic_monte_carlo` | Statistics | Library |
| 51 | `prismatic_mycelial_nx` | ML | Library |
| 52 | `prismatic_nabla` | Epistemic | Library |
| 53 | `prismatic_narrative` | Analytics | Library |
| 54 | `prismatic_ollama` | AI/Local | Service |
| 55 | `prismatic_osint_business_financial` | OSINT | Library |
| 56 | `prismatic_osint_core` | OSINT | Library |
| 57 | `prismatic_osint_czech_legal` | OSINT/Czech | Library |
| 58 | `prismatic_osint_eu_institutions` | OSINT/EU | Library |
| 59 | `prismatic_osint_monitoring` | OSINT | Service |
| 60 | `prismatic_osint_network` | OSINT | Library |
| 61 | `prismatic_osint_social_media` | OSINT | Library |
| 62 | `prismatic_osint_sources` | OSINT | Library |
| 63 | `prismatic_override` | Core | Library |
| 64 | `prismatic_perimeter` | EASM | Service |
| 65 | `prismatic_perimeter_core` | EASM | Library |
| 66 | `prismatic_perimeter_web` | EASM | Web |
| 67 | `prismatic_presales` | Business | Service |
| 68 | `prismatic_prisc` | Core | Library |
| 69 | `prismatic_property_intelligence` | Intelligence | Service |
| 70 | `prismatic_quality_intelligence` | Quality | Service |
| 71 | `prismatic_safety` | Safety | Service |
| 72 | `prismatic_signals` | Analytics | Library |
| 73 | `prismatic_storage` | Storage | Service |
| 74 | `prismatic_storage_core` | Storage | Library |
| 75 | `prismatic_storage_duckdb` | Storage | Library |
| 76 | `prismatic_storage_ecto` | Storage | Library |
| 77 | `prismatic_storage_ets` | Storage | Library |
| 78 | `prismatic_storage_kuzudb` | Storage | Library |
| 79 | `prismatic_storage_meilisearch` | Storage | Library |
| 80 | `prismatic_storage_redis` | Storage | Library |
| 81 | `prismatic_suppression` | Security | Library |
| 82 | `prismatic_telemetry` | Observability | Library |
| 83 | `prismatic_test_versioning` | Testing | Library |
| 84 | `prismatic_tidewave` | Integration | Library |
| 85 | `prismatic_tooling` | Development | Library |
| 86 | `prismatic_tracking` | Analytics | Service |
| 87 | `prismatic_traits` | Core | Library |
| 88 | `prismatic_transcendence` | AI | Library |
| 89 | `prismatic_visitor_intelligence` | Intelligence | Service |
| 90 | `prismatic_web` | Web | Web |
| 91 | `social_agents` | Social | Service |
| 92 | `social_core` | Social | Library |
| 93 | `social_driver` | Social | Service |
| 94 | `social_fb` | Social | Library |
| 95 | `social_test_support` | Social/Testing | Library |
| 96 | `social_ui` | Social | Web |
| 97 | `social_vault` | Social | Library |
| 98 | `sparkline` | Data Processing | Service |
| 99 | (reserved for next app) | - | - |

---

## Appendix B: Quality DNA Schema

### B.1 Full JSON Schema

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "Quality DNA State",
  "description": "Per-app quality tracking state for the Prismatic Platform",
  "type": "object",
  "required": [
    "last_check",
    "generated_at",
    "quality_score",
    "enforcement_level",
    "check_count",
    "auto_evolution_count",
    "emergency_blocks_active",
    "platform_state",
    "guardian_version"
  ],
  "properties": {
    "last_check": {
      "type": "string",
      "format": "date-time",
      "description": "ISO 8601 timestamp of last quality check"
    },
    "generated_at": {
      "type": "string",
      "format": "date-time",
      "description": "ISO 8601 timestamp of file generation"
    },
    "quality_score": {
      "type": "integer",
      "minimum": 0,
      "maximum": 100,
      "description": "Composite quality score (0-100)"
    },
    "enforcement_level": {
      "type": "string",
      "enum": ["optimal", "warning", "critical", "emergency"],
      "description": "Current enforcement level based on quality score"
    },
    "check_count": {
      "type": "integer",
      "minimum": 0,
      "description": "Total number of quality checks performed"
    },
    "auto_evolution_count": {
      "type": "integer",
      "minimum": 0,
      "description": "Number of automatic quality improvements applied"
    },
    "emergency_blocks_active": {
      "type": "boolean",
      "description": "Whether commit blocking is active for this app"
    },
    "platform_state": {
      "type": "object",
      "required": ["quality_floor", "warning_threshold", "check_interval_minutes"],
      "properties": {
        "quality_floor": {
          "type": "integer",
          "minimum": 0,
          "maximum": 100,
          "description": "Minimum acceptable quality score"
        },
        "warning_threshold": {
          "type": "integer",
          "minimum": 0,
          "maximum": 100,
          "description": "Score below which warnings are issued"
        },
        "check_interval_minutes": {
          "type": "integer",
          "minimum": 1,
          "description": "Interval between quality checks in minutes"
        }
      }
    },
    "guardian_version": {
      "type": "string",
      "description": "Version of Quality Floor Guardian"
    },
    "app_name": {
      "type": "string",
      "description": "OTP application name"
    },
    "domains": {
      "type": "object",
      "description": "Per-domain quality metrics",
      "properties": {
        "compilation": {
          "type": "object",
          "properties": {
            "status": { "type": "string", "enum": ["clean", "warnings", "errors"] },
            "warnings": { "type": "integer", "minimum": 0 }
          }
        },
        "credo": {
          "type": "object",
          "properties": {
            "status": { "type": "string", "enum": ["clean", "violations"] },
            "violations": { "type": "integer", "minimum": 0 }
          }
        },
        "dialyzer": {
          "type": "object",
          "properties": {
            "status": { "type": "string", "enum": ["clean", "violations"] },
            "violations": { "type": "integer", "minimum": 0 }
          }
        },
        "test_coverage": {
          "type": "object",
          "properties": {
            "status": { "type": "string", "enum": ["tracked", "untracked"] },
            "percentage": { "type": "number", "minimum": 0, "maximum": 100 }
          }
        },
        "documentation": {
          "type": "object",
          "properties": {
            "moduledoc_coverage": { "type": "number", "minimum": 0, "maximum": 100 },
            "spec_coverage": { "type": "number", "minimum": 0, "maximum": 100 }
          }
        },
        "security": {
          "type": "object",
          "properties": {
            "atom_safety": { "type": "boolean" },
            "no_eval": { "type": "boolean" }
          }
        }
      }
    }
  }
}
```

### B.2 Enforcement Level Mapping

| Quality Score | Enforcement Level | Actions |
|---------------|-------------------|---------|
| 95-100 | `optimal` | Monitor only |
| 80-94 | `warning` | Alerts + deadline |
| 60-79 | `critical` | Block merges |
| 0-59 | `emergency` | Block all commits, `emergency_blocks_active: true` |

---

## Appendix C: Common Violations Reference

### C.1 mix.exs Violations

| Violation | Impact | Fix |
|-----------|--------|-----|
| Missing `elixirc_options: [warnings_as_errors: true]` | -10 points | Add to `project/0` |
| Missing `dialyzer` config | -10 points | Add `dialyzer: [plt_file: {:no_warn, "priv/plts/dialyzer.plt"}]` |
| Missing `test_coverage` | -5 points | Add `test_coverage: [tool: ExCoveralls]` |
| Missing `quality` alias | -5 points | Add `quality` alias to `aliases/0` |
| Elixir version below 1.19 | -5 points | Change to `elixir: "~> 1.19"` |
| Missing umbrella paths | -5 points (each) | Add `build_path`, `deps_path`, etc. |

### C.2 Compilation Violations

| Violation | Impact | Fix |
|-----------|--------|-----|
| Unused variable | -1 point per warning | Prefix with `_` or remove |
| Unused import/alias | -1 point per warning | Remove the import/alias |
| Deprecated function | -2 points per warning | Use replacement function |
| Undefined function | -3 points per warning | Fix the function call |
| Missing behaviour callback | -2 points per warning | Implement the callback |

### C.3 Credo Violations

| Priority | Impact | Example |
|----------|--------|---------|
| A (critical) | -3 points each | Duplicated code, high complexity |
| B (important) | -2 points each | Missing @moduledoc, long functions |
| C (refactoring) | -1 point each | Variable naming, nesting depth |
| D (warning) | -0.5 points each | TODO comments, debug output |

### C.4 Documentation Violations

| Violation | Impact | Fix |
|-----------|--------|-----|
| Missing CLAUDE.md | -10 points | Create from template (Section 15) |
| Missing Quality DNA | -5 points | Create from schema (Appendix B) |
| Missing @moduledoc | -1 point per module | Add @moduledoc |
| Missing @spec | -0.5 points per function | Add @spec |
| Missing @impl true | -0.5 points per callback | Add @impl true |

---

## Appendix D: Migration Guide for Non-Compliant Apps

### D.1 Phase 1: mix.exs Standardization (Day 1)

1. Open `apps/<app>/mix.exs`.
2. Add missing fields to `project/0` per Section 2.1.
3. Add `elixirc_paths/1` function per Section 2.2.
4. Add `aliases/0` function per Section 2.4.
5. Add required dependencies per Section 2.5.
6. Run `mix deps.get`.
7. Run `mix compile --warnings-as-errors` and fix all warnings.

### D.2 Phase 2: Static Analysis (Day 2-3)

1. Run `mix format` to auto-format all files.
2. Run `mix credo --strict` and fix all violations.
3. Run `mix dialyzer` and fix all warnings.
4. Fix all forbidden patterns per Section 4.4.

### D.3 Phase 3: Documentation (Day 4-5)

1. Create `CLAUDE.md` from template (Section 15).
2. Create `.claude/quality-dna/current-state.json` from schema (Appendix B).
3. Add `@moduledoc` to all public modules.
4. Add `@spec` to all public functions.
5. Add `@impl true` to all callback implementations.

### D.4 Phase 4: Testing (Day 6-7)

1. Ensure `test/` directory exists with `test_helper.exs`.
2. Create at least one meaningful test per public module.
3. Run `MIX_ENV=test mix coveralls` to verify coverage.
4. Add regression tests for any known bugs.

### D.5 Phase 5: Verification (Day 7)

1. Run `mix quality.enforce_standard --app <app_name> --verbose`.
2. Verify score >= 80 (PASS threshold).
3. Fix any remaining violations.
4. Commit and push.

### D.6 Compliance Timeline

| App Status | Deadline | Consequence if Missed |
|-----------|----------|----------------------|
| New app (just created) | IMMEDIATE | Cannot merge until compliant |
| Existing app (score >= 80) | No deadline | Maintain or improve |
| Existing app (score 60-79) | 7 days | Merge blocked until fixed |
| Existing app (score < 60) | 3 days | All commits blocked |

---

## Document History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2026-02-07 | ARCHER SUPREME | Initial comprehensive policy |

---

## Enforcement Block

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  authority: absolute-supreme
  bypass: none
  exceptions: none
  scope: all-99-umbrella-apps
```

---

*This document is the SINGLE SOURCE OF TRUTH for quality requirements across the Prismatic Platform. NO MERCY, NO DOUBTS.*

*Universal App Quality Standard v1.0.0 | 2026-02-07 | ARCHER SUPREME*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
