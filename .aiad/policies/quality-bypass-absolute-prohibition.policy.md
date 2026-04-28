# Absolutní zákaz obcházení kvality (Quality Bypass Absolute Prohibition Policy)

**Version**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

**AIAD SIX SIGMA PSYCHO MODE - SECURITY POLICY**

## 🇨🇿 Manažerské shrnutí

Tato policy ustanovuje **absolutní, neměnný zákaz** jakéhokoliv mechanismu obcházení quality gates v Prismatic Platform. Žádná emergency situace, žádný hotfix, žádný deadline neopravňuje k bypassu kvalitativních kontrol. Pokud quality gates selžou, jediná povolená cesta je **opravit root cause** — nikoliv obejít kontroly. Tato pravidla doplňují souhrn `--no-verify` zákazu o širší ochranu před environment proměnnými, source code patterny a CI konfiguracemi, které by se mohly pokusit kvalitu obejít.

Zakázáno je 14 environment proměnných, mezi nimi `SKIP_QUALITY_GATES`, `SKIP_PRE_COMMIT`, `SKIP_QUALITY`, `SKIP_SIX_SIGMA`, `NO_VERIFY`, `ALLOW_QUALITY_BYPASS`, `BYPASS_QUALITY`, `SKIP_HOOKS`, `SKIP_ALL_CHECKS`, `NO_QUALITY_CHECK`, `DISABLE_QUALITY_GATES`, `SKIP_CREDO`, `SKIP_DIALYZER` a `SKIP_TESTS`. Detekce kterékoliv z nich v environment, source kódu, konfiguračních souborech, skriptech, CI/CD pipelines, git hooks nebo dokumentaci spouští okamžité blokování operace, zápis do audit trailu (`.aiad/audit/`, format jsonl, permanent retention) a vytvoření critical incidentu.

Enforcement běží v šesti vrstvách: **Layer 1 (Git Hooks)** — `.githooks/pre-commit-bypass-guard` a `pre-push-bypass-guard` skenují environment a staged files; **Layer 2 (Custom Credo Checks)** — `Credo.Check.Security.SkipQualityGatesProhibition` a `Credo.Check.Security.QualityBypassInCode` s prioritou `:critical` a exit status 1; **Layer 3 (Mix Tasks)** — `mix quality.bypass_scan` provádí komprehensivní sken codebase, flag `--strict` selže při jakémkoliv nálezu; **Layer 4 (Runtime)** — `Prismatic.AIAD.SkipQualityGatesEnforcer` ověřuje environment runtime a vyhazuje výjimku; **Layer 5 (CI/CD)** — `.gitlab-ci/skip-quality-gates-enforcer.yml` blokuje pipeline; **Layer 6 (AIAD)** — Six Sigma PSYCHO MODE a TamperGuard chrání samotné enforcement soubory před modifikací.

Eskalace je třístupňová: Level 1 — okamžité blokování operace, Level 2 — vytvoření critical incidentu s plným kontextem (timestamp, violation type, user, hostname, details), Level 3 — notifikace security týmu pokud je nakonfigurován. Doctrine **NO MERCY, NO DOUBTS** zde neumožňuje žádný warning či tichý průchod. Argumenty typu "je to jen rychlá oprava", "CI je pomalé", "spravím to později", "je to hotfix" nebo "tlačí mě deadline" jsou explicitně neplatné. Quality je nenegociabilní; bypass je nemožný. Review cycle je **nikdy** — policy je immutable.

## Original English specification

## Machine-Readable Specification

`policy-spec yaml id: "quality-bypass-absolute-prohibition" version: "1.0.0" classification: "CRITICAL_SECURITY" authority: "ARCHER SUPREME ABSOLUTE" doctrine: "no-mercy-no-doubts" enforcement: level: "absolute" bypass_allowed: false exceptions: [] violation_severity: "critical" auto_block: true scope: - environment_variables - source_code - configuration - scripts - ci_cd_pipelines - git_hooks - documentation banned_variables: - SKIP_QUALITY_GATES - SKIP_PRE_COMMIT - SKIP_QUALITY - SKIP_SIX_SIGMA - NO_VERIFY - ALLOW_QUALITY_BYPASS - BYPASS_QUALITY - SKIP_HOOKS - SKIP_ALL_CHECKS - NO_QUALITY_CHECK - DISABLE_QUALITY_GATES - SKIP_CREDO - SKIP_DIALYZER - SKIP_TESTS enforcement_layers: layer_1_git_hooks: pre_commit: ".githooks/pre-commit-bypass-guard" pre_push: ".githooks/pre-push-bypass-guard" enforcement: "blocking" layer_2_credo_checks: check_1: "Credo.Check.Security.SkipQualityGatesProhibition" check_2: "Credo.Check.Security.QualityBypassInCode" enforcement: "blocking" layer_3_mix_tasks: scanner: "mix quality.bypass_scan" enforcement: "reporting + blocking with --strict" layer_4_runtime: module: "Prismatic.AIAD.SkipQualityGatesEnforcer" enforcement: "exception on detection" layer_5_ci_cd: gitlab: ".gitlab-ci/skip-quality-gates-enforcer.yml" enforcement: "pipeline blocking" layer_6_aiad: six_sigma: "bypass detection in all modes" tamper_guard: "critical file protection" enforcement: "audit + blocking" audit_trail: location: ".aiad/audit/" format: "jsonl" retention: "permanent" fields: - timestamp - violation_type - user - hostname - details - blocked violations: on_detection: - log_to_audit_trail - block_operation - create_incident - alert_security escalation: level_1: "Immediate block" level_2: "Create critical incident" level_3: "Security team notification" metadata: created_at: "2025-12-27" created_by: "ARCHER SUPREME" last_updated: "2025-12-27" review_cycle: "never (absolute policy)"`

---

## Policy Statement

**QUALITY GATE BYPASS IS ABSOLUTELY PROHIBITED.**

This policy establishes an **immutable, non-negotiable prohibition** against any attempt to bypass
quality gates on the Prismatic Platform. There are **NO EXCEPTIONS** under any circumstances.

---

## Scope

This policy applies to:

1. **Environment Variables**: Any variable used to skip or bypass quality checks 2. **Source Code**:
Any code pattern that implements bypass logic 3. **Configuration**: Any config entry that disables
quality checks 4. **Scripts**: Any script that bypasses quality enforcement 5. **CI/CD Pipelines**:
Any pipeline configuration that skips quality gates 6. **Git Hooks**: Any hook modification that
disables enforcement 7. **Documentation**: Any documentation that suggests bypass methods

---

## Banned Variables (14 Total)

The following environment variables are **ABSOLUTELY PROHIBITED**:

| Variable | Purpose (BANNED) | |----------|------------------| | `SKIP_QUALITY_GATES` | Skip all
quality gates | | `SKIP_PRE_COMMIT` | Skip pre-commit hooks | | `SKIP_QUALITY` | Skip quality checks
| | `SKIP_SIX_SIGMA` | Skip Six Sigma enforcement | | `NO_VERIFY` | Disable verification | |
`ALLOW_QUALITY_BYPASS` | Allow bypass (banned) | | `BYPASS_QUALITY` | Bypass quality | |
`SKIP_HOOKS` | Skip git hooks | | `SKIP_ALL_CHECKS` | Skip all checks | | `NO_QUALITY_CHECK` | No
quality check | | `DISABLE_QUALITY_GATES` | Disable gates | | `SKIP_CREDO` | Skip Credo analysis | |
`SKIP_DIALYZER` | Skip Dialyzer | | `SKIP_TESTS` | Skip tests |

---

## Enforcement Layers

### Layer 1: Git Hooks

```bash
# Pre-commit: .githooks/pre-commit-bypass-guard
# Pre-push: .githooks/pre-push-bypass-guard

# Enforcement:
# - Scan environment for banned variables
# - Scan staged files for bypass patterns
# - BLOCK commit on detection
# - Log to audit trail
```

### Layer 2: Custom Credo Checks

```elixir
# Credo.Check.Security.SkipQualityGatesProhibition
# - Scans source code for banned variable strings
# - Priority: :critical
# - Exit status: 1 (fail build)

# Credo.Check.Security.QualityBypassInCode
# - Detects bypass logic patterns in code
# - Priority: :critical
# - Exit status: 1 (fail build)
```

### Layer 3: Mix Tasks

```bash
# mix quality.bypass_scan
# - Comprehensive codebase scan
# - Reports all findings
# - --strict flag fails on any finding

# mix quality.bypass_scan --strict
# - Exit code 1 on any bypass pattern
```

### Layer 4: Runtime Enforcement

```elixir
# Prismatic.AIAD.SkipQualityGatesEnforcer
# - Checks environment at runtime
# - Raises SkipQualityGatesProhibited exception
# - Logs to audit trail
```

### Layer 5: CI/CD Pipeline

```yaml
# .gitlab-ci/skip-quality-gates-enforcer.yml
# - Pre-stage job that blocks pipeline
# - Scans environment and codebase
# - Zero tolerance enforcement
```

### Layer 6: AIAD Integration

```yaml
# Six Sigma PSYCHO MODE
# - Integrated bypass detection
# - Incident creation on detection
# - Lockdown trigger for critical violations

# TamperGuard
# - Protects enforcement files
# - Detects modifications to bypass guards
```

---

## Violation Response

When a bypass attempt is detected:

1. **IMMEDIATE BLOCK**: Operation is stopped 2. **AUDIT LOG**: Violation recorded with full context
3. **INCIDENT CREATION**: Critical incident created 4. **SECURITY ALERT**: Security team notified
(if configured)

---

## No Exceptions

This policy has **ZERO EXCEPTIONS**. The following are NOT valid reasons for bypass:

- ❌ "It's just a quick fix" - ❌ "CI is slow" - ❌ "I'll fix it later" - ❌ "It's a hotfix" - ❌
"Someone else's code broke it" - ❌ "Deadline pressure" - ❌ "Testing something" - ❌ ANY OTHER REASON

**If quality gates fail, FIX THE QUALITY ISSUE.**

---

## Doctrine

**NO MERCY, NO DOUBTS**

- **No Mercy**: Zero tolerance for bypass attempts - **No Doubts**: Absolute certainty in
enforcement

Quality is non-negotiable. Bypass is impossible.

---

## Authority

- **Policy Authority**: ARCHER SUPREME ABSOLUTE - **Enforcement**: PSYCHO MODE - **Classification**:
CRITICAL SECURITY - **Review Cycle**: NEVER (immutable policy)

---

*This policy is enforced automatically by multiple layers of protection.* *Bypass attempts are logged, blocked, and may trigger security escalation.*

**SKIP_QUALITY_GATES=1 WILL NEVER WORK.**

---

*Created: 2025-12-27* *Authority: ARCHER SUPREME COSMIC CLEARANCE* *Classification: PSYCHO MODE ABSOLUTE ENFORCEMENT*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
