# Absolutní zákaz --no-verify (--no-verify Absolute Prohibition Policy)

**Version**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

**AIAD SIX SIGMA PSYCHO MODE - SECURITY POLICY**

## 🇨🇿 Manažerské shrnutí

Tato policy ustanovuje **absolutní, neměnný zákaz** používání flagu `--no-verify` (a jeho zkrácené formy `-n`) v jakékoliv git operaci na Prismatic Platform. Pokrývá `git commit`, `git push`, `git merge`, `git cherry-pick`, `git revert` a `git am`. Důvod je jednoduchý: `--no-verify` obchází pre-commit hooks vynucující quality gates, obchází pre-push hooks bránící špatnému kódu dostat se do remote repository, obchází veškerou kvalitativní enforcement zabudovanou do platformy a vytváří technický dluh povolením nevalidovaného kódu. Toto je přímé porušení doctriny **NO MERCY, NO DOUBTS**.

Politika je doplněna zákazem environment proměnných: `GIT_SKIP_HOOKS`, `HUSKY_SKIP_HOOKS`, `PRE_COMMIT_ALLOW_NO_CONFIG`, `SKIP_HOOKS` a `NO_VERIFY`. Pre-commit-bypass-guard hook (`.githooks/pre-commit-bypass-guard`) detekuje pokus o bypass na vícero úrovních: kontroluje běžné prostředí, skenuje staged files na bypass patterny a zaznamenává pokus do audit trailu (`.aiad/audit/no_verify_attempts.jsonl` a `bypass_attempts.jsonl`, format jsonl s timestamp, violation_type, user, hostname, command, blocked fields, permanent retention).

Enforcement je implementován v šesti vrstvách. **Layer 1 (Shell Guard)** — `.git-no-verify-guard` shell funkce sourcovaná v profilu zachytí git příkazy před jejich spuštěním. **Layer 2 (Git Hooks)** — pre-commit a pre-push bypass guard hooks. **Layer 3 (Git Wrapper)** — `scripts/git-no-verify-guard.sh` slouží jako náhrada za `git` a blokuje při detekci `--no-verify`. **Layer 4 (Direnv)** — `.envrc` automaticky načítaný direnv chrání environment před bypass proměnnými. **Layer 5 (CI/CD)** — GitLab CI job `.gitlab-ci/no-verify-detector.yml` selže pokud `--no-verify` byl použit. **Layer 6 (AIAD)** — Six Sigma PSYCHO MODE integrovaná detekce, 3NL Framework pattern recognition a Mycelial Network propagace security eventů.

Při detekci bypass pokusu následuje okamžité blokování operace, audit log zápis s plným kontextem, vytvoření critical incidentu a alert security týmu (pokud je konfigurován). Eskalace je třístupňová: Level 1 — immediate block, Level 2 — critical incident, Level 3 — security team notification. Argumenty "pre-commit je pomalý", "spěchám", "je to malá oprava", "hook má bug", "někdo to zreviewuje" nebo "CI to chytí" jsou explicitně neplatné. Pokud hook selže, **opravte underlying issue**. Toto pravidlo nemá review cycle — je immutable a platné navždy.

## Original English specification

## Machine-Readable Specification

`policy-spec yaml id: "no-verify-absolute-prohibition" version: "1.0.0" classification: "CRITICAL_SECURITY" authority: "ARCHER SUPREME ABSOLUTE" doctrine: "no-mercy-no-doubts" enforcement: level: "absolute" bypass_allowed: false exceptions: [] violation_severity: "critical" auto_block: true scope: - git_commands - shell_scripts - ci_cd_pipelines - ide_configurations - automation_tools - documentation banned_flags: git_commit: - "--no-verify" - "-n" # Short form of --no-verify for commit git_push: - "--no-verify" git_merge: - "--no-verify" git_cherry_pick: - "--no-verify" git_revert: - "--no-verify" git_am: - "--no-verify" banned_environment_variables: - GIT_SKIP_HOOKS - HUSKY_SKIP_HOOKS - PRE_COMMIT_ALLOW_NO_CONFIG - SKIP_HOOKS - NO_VERIFY enforcement_layers: layer_1_shell_guard: type: "shell_function" file: ".git-no-verify-guard" enforcement: "intercept and block" layer_2_git_hooks: pre_commit: ".githooks/pre-commit-bypass-guard" pre_push: ".githooks/pre-push-bypass-guard" enforcement: "blocking" layer_3_git_wrapper: script: "scripts/git-no-verify-guard.sh" enforcement: "intercept and block" layer_4_direnv: file: ".envrc" enforcement: "environment protection" layer_5_ci_cd: gitlab: ".gitlab-ci/no-verify-detector.yml" enforcement: "pipeline blocking" layer_6_aiad: six_sigma: "integrated bypass detection" three_nl: "pattern recognition" enforcement: "audit + blocking" audit_trail: location: ".aiad/audit/" files: - "no_verify_attempts.jsonl" - "bypass_attempts.jsonl" format: "jsonl" retention: "permanent" fields: - timestamp - violation_type - user - hostname - command - blocked violations: on_detection: - log_to_audit_trail - block_operation - create_incident - alert_security escalation: level_1: "Immediate block" level_2: "Create critical incident" level_3: "Security team notification" integration: six_sigma: enabled: true mode: "PSYCHO" check: "mandatory" three_nl: enabled: true layer_1: "pattern detection" layer_2: "semantic analysis" layer_3: "intent classification" direnv: enabled: true protection: "environment hardening" mycelial: enabled: true propagation: "security events" metadata: created_at: "2025-12-27" created_by: "ARCHER SUPREME" last_updated: "2025-12-27" review_cycle: "never (absolute policy)"`

---

## Policy Statement

**THE --no-verify FLAG IS ABSOLUTELY PROHIBITED.**

This policy establishes an **immutable, non-negotiable prohibition** against any attempt to use the
`--no-verify` flag or any equivalent mechanism to bypass git hooks on the Prismatic Platform. There
are **NO EXCEPTIONS** under any circumstances.

---

## Why --no-verify is Banned

The `--no-verify` flag: - **Bypasses pre-commit hooks** that enforce quality gates - **Bypasses
pre-push hooks** that prevent bad code from reaching remote - **Circumvents all quality
enforcement** built into the platform - **Creates technical debt** by allowing unvalidated code - **Violates the NO MERCY, NO DOUBTS doctrine**

---

## Banned Patterns

### Git Commands with --no-verify

| Command | Banned Form | |---------|-------------| | `git commit` | `git commit --no-verify`, `git
commit -n` | | `git push` | `git push --no-verify` | | `git merge` | `git merge --no-verify` | |
`git cherry-pick` | `git cherry-pick --no-verify` | | `git revert` | `git revert --no-verify` | |
`git am` | `git am --no-verify` |

### Environment Variables

| Variable | Purpose (BANNED) | |----------|------------------| | `GIT_SKIP_HOOKS` | Skip git hooks
| | `HUSKY_SKIP_HOOKS` | Skip Husky hooks | | `PRE_COMMIT_ALLOW_NO_CONFIG` | Allow no pre-commit
config | | `SKIP_HOOKS` | Generic hook skip | | `NO_VERIFY` | Generic verify skip |

---

## Enforcement Layers

### Layer 1: Shell Guard

```bash
# .git-no-verify-guard
# Source in shell profile to intercept git commands
source /path/to/prismatic-platform/.git-no-verify-guard
```

### Layer 2: Git Hooks

```bash
# Pre-commit hook
.githooks/pre-commit-bypass-guard

# Pre-push hook
.githooks/pre-push-bypass-guard
```

### Layer 3: Git Wrapper Script

```bash
# Use as git replacement
scripts/git-no-verify-guard.sh commit -m "message"
# → Blocks if --no-verify detected
```

### Layer 4: Direnv Protection

```bash
# .envrc
# Automatically loaded by direnv
# Blocks bypass environment variables
```

### Layer 5: CI/CD Pipeline

```yaml
# GitLab CI job that fails if --no-verify was used
no-verify-detector:
  script:
    - ./scripts/detect-no-verify-usage.sh
```

### Layer 6: AIAD Integration

- Six Sigma PSYCHO MODE: Integrated detection - 3NL Framework: Pattern recognition - Mycelial
Network: Security event propagation

---

## Violation Response

When `--no-verify` usage is detected:

1. **IMMEDIATE BLOCK**: Operation is stopped 2. **AUDIT LOG**: Violation recorded with full context
3. **INCIDENT CREATION**: Critical incident created 4. **SECURITY ALERT**: Security team notified
(if configured)

---

## No Exceptions

This policy has **ZERO EXCEPTIONS**. The following are NOT valid reasons for using `--no-verify`:

- ❌ "Pre-commit hook is slow" - ❌ "I'm in a hurry" - ❌ "It's just a small fix" - ❌ "The hook has a
bug" - ❌ "Someone else will review it" - ❌ "CI will catch it" - ❌ ANY OTHER REASON

**If a hook fails, FIX THE UNDERLYING ISSUE.**

---

## Doctrine

**NO MERCY, NO DOUBTS**

- **No Mercy**: Zero tolerance for `--no-verify` usage - **No Doubts**: Absolute certainty in
enforcement

Quality is non-negotiable. Hook bypass is impossible.

---

## Authority

- **Policy Authority**: ARCHER SUPREME ABSOLUTE - **Enforcement**: PSYCHO MODE - **Classification**:
CRITICAL SECURITY - **Review Cycle**: NEVER (immutable policy)

---

*This policy is enforced automatically by multiple layers of protection.* *--no-verify attempts are logged, blocked, and trigger security escalation.*

**`git commit --no-verify` WILL NEVER WORK.**

---

*Created: 2025-12-27* *Authority: ARCHER SUPREME COSMIC CLEARANCE* *Classification: PSYCHO MODE ABSOLUTE ENFORCEMENT*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
