# GitLab CI Hardening Report — 2026-05-09

> 🇨🇿 **Shrnutí**: GitLab pipeline padal před spuštěním project skriptů kvůli tomu, že generický tag `docker` nasměroval 10 jobů na lokální Mac ARM runner (Tomass-MacBook-Pro), kde Docker daemon vrátil EOF na pull helper image. Změna nahradila tento tag explicitním `saas-linux-medium-amd64`, přidala lint script + self-check job, dokumentovala správnou konfiguraci lokálního runneru. Žádný projektový kód nebyl změněn. Heavy joby zůstávají gated podle původní politiky.

**Mission**: Make `.gitlab-ci.yml` and includes internally consistent, prevent local Mac runner hijack, keep core quality gates intact.
**Worktree**: `wt/claude/ci-hardening/20260509-143246`
**Status**: All acceptance criteria met. Ready for `/commit`.

---

## 1. Original failure

```
Running with gitlab-runner 18.11.1 on local runner Tomass-MacBook-Pro
Docker executor with image elixir:1.17-otp-27
Helper image: registry.gitlab.com/gitlab-org/gitlab-runner/gitlab-runner-helper:arm64-v18.11.1
ERROR: failed to pull helper image with policy always
       error during connect: Post "http://%2Fvar%2Frun%2Fdocker.sock/v1.51/images/create?...": EOF
```

**Classification**: Infrastructure / runner-routing failure — the pipeline never reaches Elixir build because the GitLab Runner agent on `Tomass-MacBook-Pro` cannot pull the helper image from a misbehaving local Docker daemon. This is **not** an Elixir or project-script failure.

---

## 2. Root cause

The `.gitlab-ci.yml` `default:` block correctly tagged most jobs with `saas-linux-medium-amd64` (218 jobs inherit this safely). However, **10 jobs across 3 included files used the bare `docker` runner tag**:

| File | Jobs | Frequency |
|------|------|-----------|
| `.gitlab-ci/skip-quality-gates-enforcer.yml` | `skip_quality_gates_enforcer` (1 job) | every push/MR — high traffic |
| `.gitlab-ci/sparkline-contracts.yml` | `contract:validate`, `contract:test`, `contract:breaking-check`, `contract:coverage`, `contract:freeze-enforcement` (5 jobs) | MR + main branch |
| `.gitlab-ci/version-management.yml` | `auto-version-bump`, `manual-patch-bump`, `manual-minor-bump`, `manual-major-bump` (4 jobs) | main + manual |

The `Tomass-MacBook-Pro` runner is registered with the `docker` tag — a default that GitLab Runner's installer often suggests for Docker-executor runners. Any job tagged `docker` is therefore eligible to land on the local Mac. When `skip_quality_gates_enforcer` (which fires on every push and MR) hit the local runner, Docker Desktop's socket returned EOF before the helper image pull completed, killing the pipeline before any project script ran.

The 10 jobs do not actually need a privileged Docker daemon — they run shell scripts and `mix` tasks that work fine on a stock GitLab SaaS runner.

---

## 3. Changes summary

### 3.1 Files modified (4)

| File | Change | Lines |
|------|--------|-------|
| `.gitlab-ci.yml` | Hardened `default:` block (interruptible, retry only on infra failure); added canonical runner-routing policy comment; added `ci:config:self-check` job (.pre, blocking on MR/main/web/api/schedule); added `ci:runner:diagnostics` manual job for local Mac runner | +76 / −0 |
| `.gitlab-ci/skip-quality-gates-enforcer.yml` | `docker` → `saas-linux-medium-amd64` (1 occurrence) | +1 / −1 |
| `.gitlab-ci/sparkline-contracts.yml` | `docker` → `saas-linux-medium-amd64` (5 occurrences) | +5 / −5 |
| `.gitlab-ci/version-management.yml` | `docker` → `saas-linux-medium-amd64` (4 occurrences) | +4 / −4 |

### 3.2 Files created (2)

| File | Purpose | Lines |
|------|---------|-------|
| `scripts/ci/lint_gitlab_ci.sh` | POSIX-shell linter — checks no bare `docker` tag, `local-macos-arm64` only on diagnostics, default routes to SaaS, all heavy includes gated, root YAML parses. Token-free. | ~190 |
| `docs/ci/LOCAL_RUNNER.md` | Reference doc for local Mac runner config: tag policy, `config.toml` snippet, diagnostic commands, GitLab UI checklist | ~170 |
| `docs/ci/GITLAB_CI_HARDENING_REPORT.md` | This report | — |

### 3.3 Files NOT changed

- No application code (`apps/**`, `lib/**`) touched.
- No quality / security / test jobs weakened.
- No new `allow_failure: true` added.
- No doctrine bypass tags introduced (no `[skip ci]`, no `--no-verify`, no `[skip-cze]`).
- Heavy job gating preserved exactly as before — the existing 8 include-level rules in root `.gitlab-ci.yml:39-102` remain in force (`integration.yml`, `deploy.yml`, `ultra-monitoring.yml`, `ultra-performance.yml`, `evolution.yml`, `enterprise-pipeline.yml`, `tamper-guard.yml`, `chatgpt-sync.yml`, `release.yml`).

---

## 4. Runner routing policy (post-hardening)

```
saas-linux-medium-amd64    →  GitLab SaaS Linux AMD64 (medium)   [default]
saas-linux-small-amd64     →  GitLab SaaS Linux AMD64 (small)    [.resource_small template]
saas-linux-large-amd64     →  GitLab SaaS Linux AMD64 (large)    [.resource_large template]
local-macos-arm64          →  Tomass-MacBook-Pro                  [ci:runner:diagnostics ONLY]
docker                     →  FORBIDDEN                           [hijack vector — was root cause]
```

The `ci:config:self-check` job runs on every MR / main-branch / web / api / schedule pipeline and will fail the pipeline if anyone reintroduces:
- a bare `docker` runner tag
- `local-macos-arm64` on any job other than `ci:runner:diagnostics`
- a missing local include
- an ungated heavy include
- a `default:` block that doesn't route to SaaS AMD64

---

## 5. Job gating policy (preserved, unchanged)

These were already correctly gated by the prior CI architecture (verified in the audit phase, preserved unchanged in this hardening):

| Category | Files | Gating |
|----------|-------|--------|
| Heavy stages | integration / deploy / ultra-monitoring / ultra-performance / evolution / enterprise-pipeline / tamper-guard / chatgpt-sync / release | `schedule`/`web`/`api`/`tag` only (file-level) |
| Review apps | `review-apps.yml` | `merge_request_event`/`web` only |
| Always-on | security / docs-enforcement / shellcheck / doctrine-enforcement / repo-hygiene / sparkline-contracts / templates / test | All pipelines |
| Warmup | `warmup:ultra` / `warmup:build` / `warmup:plt` | MR + main + schedule, `allow_failure: true` |

The audit identified two evolution-domain jobs (`healing:autoheal`, `guardian:quality`) that fire on every push without gating, but both are `allow_failure: true` and explicitly designed as autonomous-recovery / monitoring hooks — they cannot block pipelines. **Left unchanged** to stay within the no-policy-change scope of this mission.

---

## 6. Validation

| Step | Command | Result |
|------|---------|--------|
| YAML syntax — root | `python3 -c 'import yaml; yaml.safe_load(open(".gitlab-ci.yml"))'` | ✅ pass |
| YAML syntax — all 37 CI files (with GitLab `!reference` tag tolerance) | custom Python loader script | ✅ all 37 parse |
| Lint script — first run | `sh scripts/ci/lint_gitlab_ci.sh` | ✅ failures=0, warnings=0 |
| `glab ci lint` | `glab ci lint .gitlab-ci.yml` | ✅ "CI/CD YAML is valid!" |
| Bare `docker` tag scan | `grep -E '^[[:space:]]+- docker[[:space:]]*$' .gitlab-ci/*.yml` | ✅ 0 hits |
| `local-macos-arm64` scan | `grep -E '^[[:space:]]+- local-macos-arm64' .gitlab-ci.yml` | ✅ 1 hit (only `ci:runner:diagnostics`) |
| Heavy includes gated | lint script check #7 | ✅ all 9 gated |
| Default block | grep `default:` + 6 lines | ✅ tags `saas-linux-medium-amd64`, interruptible, retry only on infra failures |

**Repository validation (mix compile)**: Skipped per mission constraint — "do not touch application code." The CI YAML changes do not invoke `mix` from a context that requires compilation.

---

## 7. Acceptance criteria

| # | Criterion | Status |
|---|-----------|--------|
| 1 | `.gitlab-ci.yml` parses | ✅ python3 + glab |
| 2 | All local include files exist | ✅ 26/26 (lint check #3) |
| 3 | Normal jobs default to `saas-linux-medium-amd64` | ✅ default block + post-fix on 10 jobs |
| 4 | Local Mac runner jobs are manual/debug only | ✅ only `ci:runner:diagnostics`, `when: manual` |
| 5 | No normal MR/default/security/quality job depends on `local-macos-arm64` | ✅ lint check #5 |
| 6 | Heavy jobs are gated | ✅ unchanged (preserved) |
| 7 | CI self-check job exists | ✅ `ci:config:self-check` in `.pre` stage |
| 8 | Local runner documentation exists | ✅ `docs/ci/LOCAL_RUNNER.md` |
| 9 | Final hardening report exists | ✅ this file |
| 10 | No quality gate silently weakened | ✅ no `allow_failure` additions, no rule relaxations |
| 11 | No application code changed | ✅ git status shows only CI / scripts / docs |

---

## 8. Required manual GitLab UI / runner actions

These cannot be done from `.gitlab-ci.yml` and must be performed by the repo owner (Tomáš Korcak) on `Tomass-MacBook-Pro`:

1. **Edit `~/.gitlab-runner/config.toml`** for the local Mac runner:
   - Replace `tags = [...]` with `tags = ["local-macos-arm64"]`
   - Set `run_untagged = false`
   - Confirm `helper_image = "registry.gitlab.com/gitlab-org/gitlab-runner/gitlab-runner-helper:arm64-v18.11.1"`
   - See `docs/ci/LOCAL_RUNNER.md` §1 for full snippet.
2. **Restart the runner**:
   ```bash
   gitlab-runner restart
   gitlab-runner verify
   ```
3. **GitLab Web UI → Project → Settings → CI/CD → Runners**:
   - Open the local runner. Confirm tag list = `local-macos-arm64` only.
   - Confirm "Run untagged jobs" = OFF.
   - Confirm "Enable shared runners for this project" = ON (for SaaS AMD64).
4. **If Docker daemon EOF persists**: restart Docker Desktop, run `docker pull registry.gitlab.com/gitlab-org/gitlab-runner/gitlab-runner-helper:arm64-v18.11.1` manually as a smoke test (see `docs/ci/LOCAL_RUNNER.md` §4 troubleshooting matrix).
5. **Retry the pipeline**: `glab ci run` or trigger from GitLab UI. The first job (`ci:config:self-check`) should now run on a SaaS runner and complete in <2 min.

---

## 9. Suggested commit message (single commit)

```
ci: harden gitlab runner routing and pipeline gating

Replace bare `docker` tag with `saas-linux-medium-amd64` on 10 jobs that
were hijacked by the local Mac ARM runner (Tomass-MacBook-Pro), causing
helper-image EOF failures before any project script ran.

Affected jobs:
- skip-quality-gates-enforcer.yml: skip_quality_gates_enforcer
- sparkline-contracts.yml: contract:{validate,test,breaking-check,coverage,freeze-enforcement}
- version-management.yml: {auto,manual-patch,manual-minor,manual-major}-version-bump

Add canonical runner-routing policy:
- default:tags = saas-linux-medium-amd64 with interruptible+retry on infra-only failures
- ci:config:self-check (.pre, blocking) — runs scripts/ci/lint_gitlab_ci.sh
- ci:runner:diagnostics (manual, web-trigger) — only legitimate use of local-macos-arm64
- scripts/ci/lint_gitlab_ci.sh (POSIX, token-free) — enforces tag policy + heavy-include gating
- docs/ci/LOCAL_RUNNER.md — local runner config reference
- docs/ci/GITLAB_CI_HARDENING_REPORT.md — full incident + change report

Validation: python3+glab YAML parse OK; lint script 0 failures / 0 warnings.
No application code touched. No quality gates weakened. Heavy job gating
preserved unchanged.
```

Or split atomically (recommended for review clarity) via `/commit`:

1. `ci: replace bare docker tag with saas-linux-medium-amd64 on 10 jobs` (3 included YAML files)
2. `ci: add runner-routing policy + self-check + diagnostics jobs` (root .gitlab-ci.yml)
3. `chore(ci): add lint_gitlab_ci.sh tag-policy enforcer` (scripts/ci/)
4. `docs(ci): document local Mac runner config + hardening report` (docs/ci/)

---

## 10. Out-of-scope follow-ups

These were noted during the audit but are out of mission scope (left for separate work):

- `healing:autoheal` and `guardian:quality` (evolution.yml) fire on every push without explicit gating. Both are `allow_failure: true` so non-blocking, but generate noise. Candidate for `schedule` + manual gating.
- `.gitlab-ci/quality-gates.yml` and `.gitlab-ci/six-sigma.yml` are flagged in audit as "deprecation candidates" superseded by `ultra-quality.yml`. Candidate for removal.
- `litellm.yaml` at repo root contains ANSI escape characters that prevent YAML parse. Pre-existing; unrelated to CI.
- 4 GitLab `!reference` custom-tag uses in `navigation.yml`, `quality-gates.yml`, `six-sigma.yml`. Valid GitLab YAML; PyYAML strict-mode rejects. The lint script tolerates this; no action needed.
- `pre-push` hook integration of `lint_gitlab_ci.sh` for catch-before-push. Optional enhancement.
