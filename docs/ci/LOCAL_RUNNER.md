# Local GitLab Runner — Configuration Reference

> 🇨🇿 **Tento dokument popisuje, jak správně nakonfigurovat on-prem GitLab Runner na Mac ARM (Tomass-MacBook-Pro), aby nehijackoval normální CI joby určené pro GitLab SaaS Linux AMD64 runnery. Bilingvní formát: vysvětlení česky, technické snippety v angličtině.**

**Status**: Mandatory configuration reference
**Audience**: Anyone registering a self-hosted GitLab Runner against this project
**Owner**: Tomáš Korcak (korczis)
**Last updated**: 2026-08-30
**Prerequisite**: [Colima](../development/colima-setup.md) provides the local Docker daemon (`colima start`). The runner's `executor = "docker"` talks to whatever `docker` CLI/socket is active — no Docker Desktop required.

---

## 0. Current architecture (2026-08-30, Build OS convergence)

**GitLab-hosted (SaaS) shared/instance runners are disabled project-side** —
`shared_runners_enabled: false` on `korczis/prismatic-platform` (project 74495585), set
via `PUT /projects/:id` and confirmed with a fresh `GET`, not just a YAML convention.
`group_runners_enabled` is moot: this project's namespace is a personal (`user`-kind)
namespace, not a group, so there is no group-runner path either.

Baseline architecture:

```
MacBook   = developer / control client
GitLab    = scheduler / control plane (CI orchestration only, executes nothing itself)
lundra    = Linux AMD64 CI compute plane (only place ordinary CI jobs actually run)
```

Invariant this enforces: **lundra online → eligible (tagged) jobs run there. lundra
offline, or a job still carries an unmigrated `saas-linux-medium-amd64` tag → the job
stays `pending`, forever if need be. GitLab-hosted compute never silently claims it** —
because the fleet that used to be able to is now switched off at the project level, not
merely asked nicely via `tags:`. See §3c for the incremental job-by-job migration this
makes necessary (jobs not yet retagged to `prismatic-linux-amd64` simply queue until
they are), and the evidence ledger
(`.claude/session-context/2026-08-30-lundra-gitlab-builder-genesis.md`) for the full
SaaS-compute-quota incident that motivated this and the fail-closed proof.

One known residual gap, found during the same audit, **not yet closed** (blocked by the
Claude Code permission classifier on the mutating API call — needs a human or an
explicitly re-authorized follow-up): project-scoped runner id `50756079` (undocumented,
tags `local`/`macos`, currently offline/stale) has `run_untagged: true` +
`active: true`. It is not part of the SaaS fleet and unaffected by
`shared_runners_enabled`, so if it were ever brought back online it could silently claim
an untagged job. Fix is a plain `PUT /runners/50756079` with `run_untagged=false`
(+ `paused=true`); not executed yet.

---

## TL;DR / Shrnutí

Since 2026-08-30 the repository default routes every ordinary CI job to **lundra**
(`prismatic-linux-amd64` tag, runner id 55592133) and GitLab-hosted runners are disabled
for the project (§0). Historically (2026-05-09 → 2026-08-30) the default was GitLab SaaS
(`saas-linux-medium-amd64`); the Mac-runner rules below were written for that era and
still hold. The local Mac runner must:

1. Use **only** the tag `local-macos-arm64`
2. Have `run_untagged = false`
3. **Never** carry `prismatic-linux-amd64`, `prismatic-local-deploy`, any `saas-linux-*`
   tag, or the bare tag `docker`

If the local runner is misconfigured, normal CI jobs (especially the historical bare-`docker`-tagged jobs) will land on the local Docker executor and fail at the helper-image pull stage — exactly the failure observed on 2026-05-09:

```
Running with gitlab-runner 18.11.1 on local runner Tomass-MacBook-Pro
Docker executor with image elixir:1.17-otp-27
Helper image: registry.gitlab.com/.../gitlab-runner-helper:arm64-v18.11.1
ERROR: failed to pull helper image with policy always
       error during connect: Post "http://%2Fvar%2Frun%2Fdocker.sock/v1.51/images/create?...": EOF
```

This was an **infrastructure / runner-routing failure**, not an Elixir build failure.

---

## 1. Required runner config (`config.toml`)

The runner config file lives at `~/.gitlab-runner/config.toml` (per-user installs) or
`/etc/gitlab-runner/config.toml` (root installs). Replace the project's
runner block with the following snippet:

```toml
concurrent = 2
check_interval = 0

[[runners]]
  name = "Tomass-MacBook-Pro"
  url  = "https://gitlab.com/"
  id   = <unchanged>
  token = "<unchanged>"
  executor = "docker"

  # CRITICAL: only this tag, do NOT add saas-linux-medium-amd64 or `docker`
  tags = ["local-macos-arm64"]

  # Only pick up jobs that explicitly request this runner.
  run_untagged = false

  # Lock to project; prevents runner from being assumed as a group runner.
  locked = false

  [runners.docker]
    image       = "elixir:1.17-otp-27"
    pull_policy = ["if-not-present", "always"]
    # ARM helper image required because executor host is Apple Silicon.
    helper_image = "registry.gitlab.com/gitlab-org/gitlab-runner/gitlab-runner-helper:arm64-v18.11.1"
    privileged   = false
    disable_cache = false
    volumes = ["/cache"]
```

After editing, restart the runner:

```bash
gitlab-runner restart
gitlab-runner verify
```

---

## 2. Why `run_untagged = false`

GitLab runners with `run_untagged = true` will pick up any job that has no
`tags:` declared at the job level. In this repo every normal job inherits
`default.tags = [saas-linux-medium-amd64]`, so they never appear "untagged"
to GitLab — but if a job ever forgets to declare tags AND the local runner has
`run_untagged = true`, the local runner will steal that job.

Setting `run_untagged = false` plus a single explicit tag (`local-macos-arm64`)
guarantees the local runner only fires for the **one** job that opts into it:
`ci:runner:diagnostics` in the root `.gitlab-ci.yml`.

---

## 3. Tag policy (CANONICAL)

Closed vocabulary — anything not in this table is a policy violation:

| Tag | Where used | Runner |
|---|---|---|
| `prismatic-linux-amd64` | `default:` block, `.elixir_base`, `.version-bump-base` — every ordinary job | lundra (id 55592133), Docker executor, `privileged=false`, `concurrent=2` |
| `prismatic-self-hosted` | generic alias on the same runner; no job uses it | lundra |
| `prismatic-local-deploy` | privileged/production trust boundary: `.fly_deploy_base` jobs, `build:docker`, `version:release`, `review:*` — see §3d | **none online** (fail-closed / pending) — historically runner 54544163 "prismatic-deploy (imac, protected)", locked, stale |
| `local-linux-amd64` | `ci:local-mirror:quality:*` ONLY (transitional; retired with that chain) | lundra |
| `local-macos-arm64` | `ci:runner:diagnostics` ONLY, allowlisted in `scripts/ci/ci-routing-allowlist.tsv` | Local Mac ARM (Tomass-MacBook-Pro, id 52981787) |
| ~~`saas-linux-*`~~ | **FORBIDDEN** (2026-08-30) — hosted runners are disabled project-side; a job carrying it queues forever | (GitLab SaaS, no longer eligible) |
| ~~`docker`~~ | **FORBIDDEN** | (was hijack vector pre-hardening) |

**Enforcement**: `scripts/ci/lint_gitlab_ci.sh` — literal checks 4–7 plus Check 8, which
runs `scripts/ci/check_ci_routing.py` on the *resolved effective configuration*
(`include:` precedence, `extends:` chains, `default:` inheritance) and fails on any job or
hidden template whose effective tags leave the vocabulary above, or that ends up untagged.
Exceptions live only in `scripts/ci/ci-routing-allowlist.tsv` (job, tag, mandatory reason).

`ci:config:self-check` runs `lint_gitlab_ci.sh` on every MR / main-branch / web / api /
schedule pipeline. Check 9 of the linter runs the offline regression suites of both python
checks, `scripts/ci/test_check_ci_routing.sh` and `scripts/ci/test_check_runner_coverage.sh`
(#2106; before that nothing executed them). Run it locally with
`bash scripts/ci/lint_gitlab_ci.sh` before pushing: Checks 8 and 9 need python3 + PyYAML,
and Check 9 needs bash, so started as `sh` without bash on PATH it warns and skips them.

**Liveness**: routing says where a job may go; `just ci-runner-coverage`
(`scripts/ci/check_runner_coverage.py`, also run by `just doctor`) says whether anything is
there to take it. It resolves the same effective tags (`inherit: default:` included), reads
the project's runners and fails when a tag set that awaited jobs require is held by no
online, unpaused runner — the state that left every MR pipeline `pending` for three weeks in
#2090. A tag set only protected-refs runners hold is reported as `COVERED-PROTECTED` and
**fails** when any of its awaited jobs can run on an unprotected ref: those jobs, merge request
pipelines on topic branches among them, would stay pending. It passes when the rules of every
awaited job confine it to protected refs (`$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH` or
`$CI_COMMIT_REF_PROTECTED == "true"`; a tag condition does not count, because only GitLab's
protected-tag settings make a tag protected), and for `prismatic-local-deploy`, whose runner
is protected-refs only by design (§3d). On-request jobs never fail it; with no runner,
`prismatic-local-deploy` is reported as fail-closed; an unreadable runner list, an unreadable
include or a crash of the check is exit 2, never a pass.

The live path lists project runners only (`type=project_type`; shared runners are disabled
and the namespace has no group, see §0) and refuses to make more than 200
per-runner detail calls. A runner whose detail call answers 403 is skipped as a non-taker and
named in a `NOTE` line; a 403 on the listing itself is exit 2.

**Why there is no scheduled CI run of the coverage check.** The check exists to notice that
the runner which takes ordinary jobs is gone. A scheduled job would itself need that runner
(`prismatic-linux-amd64`, lundra), so the one failure it must report is the one that stops it
from running: it would sit `pending` exactly like every other pipeline did in #2090. Moving it
to GitLab-hosted runners is not available (hosted runners are disabled for this project, and
re-enabling them is a cost decision). The check therefore runs where the developer is: in
`just doctor` and on demand with `just ci-runner-coverage`.

---

## 3b. Linux AMD64 runner (lundra)

`lundra` (HP Elite 7500 MT, Linux Mint 22.3/Noble, x86_64, 8 vCPU / 15 GB RAM)
is a **dedicated builder host** (as of 2026-08-30) — not a shared desktop.
Docker (Ubuntu `docker.io` 29.1.3) and `gitlab-runner` 19.3.1 run as native
systemd services; `gitlab-runner` is a member of the `docker` group.

Registration (via the modern `glrt-` token workflow, `POST /user/runners`):

```
name:          prismatic-linux-amd64-lundra
runner_type:   project_type (korczis/prismatic-platform)
tag_list:      [local-linux-amd64, prismatic-self-hosted, prismatic-linux-amd64]
run_untagged:  false
executor:      docker
```

`local-linux-amd64` is reserved exclusively for `ci:local-mirror:quality:*`
(§3 table). `prismatic-self-hosted` / `prismatic-linux-amd64` were added
2026-08-30 (via `PUT /runners/:id`, not re-registration) for the forward-only
migration lane — see §3c.

Unlike the Mac diagnostics job, `ci:local-mirror:quality` (root
`.gitlab-ci.yml`) is a **real** mirror of the required SaaS quality suite
(`scripts/ci/local-gitlab-quality.sh`) — not a manual-only probe — so it
runs on `push`/`api`/`web` sources and is meant to actually pass. It is
`allow_failure: true` until it has a proven track record of passing on
lundra; flip that once verified stable.

**Concurrency and per-container limits** (`/etc/gitlab-runner/config.toml`,
host-local, not tracked in this repo): `concurrent = 2` (raised from the
initial `1` on 2026-08-30, after observing a small job queue behind a
running `ci:local-mirror:quality:build` — see evidence in
`.claude/session-context/2026-08-30-lundra-gitlab-builder-genesis.md`).
`[runners.docker]` caps each job container at `cpus = "4"` / `memory = "6g"`
so two concurrent jobs cannot jointly oversubscribe the host's 8 vCPU / 15GB
RAM. GitLab Runner hot-reloads `config.toml` changes without a service
restart — confirmed empirically, no `gitlab-runner restart` needed after
editing it.

Operational commands on the host:

```bash
sudo gitlab-runner list             # confirm registration
sudo gitlab-runner verify           # confirm auth against GitLab
sudo systemctl status docker gitlab-runner
sudo journalctl -u gitlab-runner --since "10 minutes ago"
```

Config lives at `/etc/gitlab-runner/config.toml` (root install). Do not
hand-edit the `token` line; re-run `gitlab-runner register` (or the GitLab
API) to rotate it, never commit it anywhere.

**Enforcement**: `scripts/ci/lint_gitlab_ci.sh` checks 4–6 above and is
invoked by `ci:config:self-check` on every MR / main-branch / web / api /
schedule pipeline.

---

## 3c. Forward-only CI migration lane (`prismatic-linux-amd64`)

Started 2026-08-30, per an explicit mission to move real "ordinary" jobs off
GitLab SaaS onto lundra — distinct from `ci:local-mirror:quality:*`
(`local-linux-amd64`), which was a non-blocking side-channel mirror, not part
of the gated pipeline.

**Phase 1 — incremental (2026-08-30, morning)**: while GitLab-hosted runners
were still enabled, a `default:` swap was deliberately avoided: lundra was
`concurrent = 1` (later 2), the pipeline has ~80 active jobs, and any job that
did not fit would have silently fallen back to — or been raced by — hosted
compute. Jobs were moved one small group at a time by adding
`tags: [prismatic-linux-amd64]` to that job, and lint Check 6 pinned the
`default:` block to `saas-linux-medium-amd64` so the swap could only ever be a
conscious change. The table below is that phase's proof trail.

**Phase 2 — convergence (2026-08-30, afternoon)**: after the acute SaaS
compute-quota incident (evidence ledger), hosted runners were disabled
project-side (§0), which removed the fallback risk entirely: a job lundra
cannot take now *queues* instead of burning hosted minutes. With that
circuit breaker in place the routing was flipped at the template level in one
reviewed change — `default:` and `.elixir_base` (the two points ~100 jobs
inherit from) now route to `prismatic-linux-amd64`; the `saas-linux-*`
`.resource_*` templates in `pipeline-efficiency.yml` were deleted; the
privileged/production jobs got their own fail-closed boundary tag (§3d);
dead/obsolete CI files were removed rather than migrated
(`enterprise-pipeline.yml` and 7 never-included files); and lint Check 6 was
inverted plus Check 8 (effective-config policy) added. In parallel the
operator's direct "vNext" edit of the root `.gitlab-ci.yml` on `main`
(`866eafc837`, same morning) set the same `default:`, added root-level
epoch-prefixed cache templates (`PRISMATIC_CI_CACHE_EPOCH`, per-branch key
with default-branch fallback), a cache-first `warmup:build` without
artifacts, `auto_cancel.on_job_failure: all`, and lundra-tagged
`.resource_*` root overrides that only tune `MAKEFLAGS`/
`ELIXIR_MAKE_CONCURRENCY`; the two were merged with main's file as the base.
Queueing behind `concurrent=2` is expected and is not a failure — it is the
fail-closed invariant working.

**Currently migrated jobs**:

| Job | Stage | Migrated | Why this one first |
|---|---|---|---|
| `ci:config:self-check` | `.pre` | 2026-08-30 | Smallest real gate job: alpine image, `GIT_DEPTH: 1`, 10m timeout, already written expecting a slow/self-hosted runner (see its own code comment, which predates this migration). Runs `lint_gitlab_ci.sh` — the exact script this migration keeps validating. Verified PASS: job 16190094455, 73.7s, `runner_id: 55592133`. |
| `submodule:integrity:guard` | `security` | 2026-08-30 | Same shape as `ci:config:self-check`: `alpine/git` image, no Elixir/BEAM compile, no services/secrets, 5m timeout, `allow_failure: false`. Runs on essentially every ordinary pipeline (MR/default-branch/schedule/web/api) — frequent real-world signal. |
| `repo-hygiene:check` | `quality` | 2026-08-30 | `alpine:3.20`, no compile, no services/secrets, 5m timeout, `allow_failure: false`. Runs on MR/default-branch/push. Verified PASS: job 16190189252, 80.3s, `runner_id: 55592133`. |
| `quality:shellcheck` / `:full` / `:quick` | `quality` | 2026-08-30 | All three extend `.shellcheck_base` (migrated once, covers all three): standalone `koalaman/shellcheck-alpine` image, no Elixir/BEAM, no services/secrets. |
| `docs:validate` / `:links` / `:build` / `:verify` / `:coverage-report` | `quality`/`audit` | 2026-08-30 | Wave 1 (Build OS convergence). All 5 extend `.elixir_base` + `.cache_all`, no DB service, no `check.doctrines`/`credo` invocation — verified by grepping each script body before migrating. |
| `no-verify-environment-check` / `:codebase-scan` / `:commit-history-check` / `:final-gate` | `.pre` | 2026-08-30 | Wave 1. All 4 extend `.no_verify_detection` (migrated once). `alpine:latest`, pure grep/git-log scanning — was explicitly untagged before (`# Removed docker tag - use default shared runners`, a pre-lundra-era comment), inheriting `default: saas-linux-medium-amd64`. |
| `pipeline:analytics`, `cache:performance`, `pipeline:token-analysis` | `verify` | 2026-08-30 | Wave 1. `alpine:3.20`/`.elixir_base`, no services, pure reporting scripts. |
| `performance:regression` | `verify` | 2026-08-30 | Wave 1 — with a caveat: **two unrelated jobs share this name** (one in `ultra-monitoring.yml` reads `pipeline_analytics.json`, one in `ultra-performance.yml` curls live prod). `ultra-performance.yml` loads later, so its job is authoritative and got the tag; the `ultra-monitoring.yml` copy's tag is currently inert (left in place, commented, in case the name collision is ever fixed). Pre-existing duplicate, not introduced by this migration — flagged for separate cleanup. |
| `cache:maintenance` | `.pre` | 2026-08-30 | Wave 1. `schedule`-only, `.elixir_base`, plain shell script, no services. |

Tag vocabulary audit (2026-08-30, Build OS convergence P2): `local-linux-amd64` is a
migration-era duplicate of `prismatic-linux-amd64` — both resolve to the same lundra
runner (`tag_list` carries both). Recommendation: retire `local-linux-amd64`, retag the
3 `ci:local-mirror:quality:*` jobs to `prismatic-linux-amd64`, and drop the unused tag
from the runner. **Not yet executed** — that chain is the one with the proven
fail-closed test, `lint_gitlab_ci.sh` has a dedicated Check 5b built around this exact
tag name, and several doc/code comments reference it by name; the rename needs its own
careful pass rather than folding into an unrelated batch.

**Since Phase 2 every ordinary job routes to lundra by inheritance**, so the table above
is history, not the current allowlist. What remains open is *dynamic* proof per job
class (P11/P12 of the Build OS mission — see the evidence ledger for the running
STEP SUMMARY): static/docs/hygiene jobs are proven (table above); `warmup:*`, the
`.ultra_quality_base` family (`quality:unified`, `doctrine:*`, `nmnd:*`, `credo:nmnd:*`,
`quality:dialyzer` — the ones with the documented 11–44 min runtime variance, which is
out of scope here), `test:unit`×8 / `test:*` / `integration:*` / `merge_train:*` with
Postgres + Meilisearch `services:`, `security:*`, `supply_chain:*`, `tamper_guard:*`,
`evolution:*`, `pages` and GitLab's own SAST/secret-detection template jobs are routed
but not yet individually proven green on lundra. Any of them that cannot pass there
is a code/test issue to fix or a job to retire — never a reason to re-enable hosted
compute. Full per-job classification and evidence:
`.claude/session-context/2026-08-30-lundra-gitlab-builder-genesis.md`.

To migrate another job: confirm it is safe to run on lundra given the current
`concurrent = 2` + per-container `cpus=4`/`memory=6g` limits (check its typical SaaS
duration, how often it runs, and whether it needs services this runner doesn't have),
add the `prismatic-linux-amd64` tag directly on that job (not `default:`), validate
with `sh scripts/ci/lint_gitlab_ci.sh` and GitLab's `POST /ci/lint` API, then prove it
with a real pipeline run (verify `runner_id` via the Jobs API, not tags alone) before
adding the next one. Update the table above in the same commit.

---

## 3d. Privileged / production trust boundary (`prismatic-local-deploy`)

The general lundra runner deliberately stays `privileged = false` with no host Docker
socket mounted (`volumes = ["/cache"]` only), because it executes untrusted merge-request
code. Jobs that genuinely need more were classified (2026-08-30) and moved to a distinct
capability tag instead of being run on the MR runner:

| Job(s) | Why it cannot run on the general runner |
|---|---|
| `deploy:preflight` / `:canary` / `:health-gate` / `:production` / `:verify-performance` / `:rollback` / `:api:staging` / `:api:production` (all via `.fly_deploy_base`) | `FLY_API_TOKEN` + `flyctl` against production Fly.io apps |
| `build:docker` | `docker:24-dind` service (privileged daemon) + `CI_REGISTRY_PASSWORD` push |
| `version:release` | `SSH_PRIVATE_KEY`, `GITLAB_TOKEN`, `docker build/push` to the project registry |
| `review:deploy` / `review:stop` / `review:cleanup` | `FLY_API_TOKEN` + `flyctl` from MR pipelines |

Everything else that merely *reads* production (`verify:release`, `performance:health`,
`performance:regression` — plain `curl` of a public URL, `FLY_APP_NAME` only) or holds a
repo-write token scoped by GitLab's protected-variable rules (`auto-version-bump`,
`release:auto-patch`) is ordinary compute and stays on `prismatic-linux-amd64`.

**Current state: fail-closed.** No online runner provides `prismatic-local-deploy`, so
these jobs stay `pending` when their (schedule/web/api/tag-gated, or manual) rules create
them. That is intentional until a dedicated deploy runner exists. When one is registered
it must be: a separate registration (its own token, `locked = true`, protected-refs only),
tagged only `prismatic-local-deploy`, `run_untagged = false`, and it should prefer a
rootless/unprivileged build path (BuildKit rootless, `kaniko`, or `podman`) over
`privileged = true` + dind. The tag name reuses the one the earlier "prismatic-deploy
(imac, protected)" runner (id 54544163, stale) was registered with, so no new vocabulary
was introduced.

---

## 4. Diagnostic / repair commands

If the local runner is causing failures, run these on `Tomass-MacBook-Pro` in order:

```bash
# 1. Verify Docker daemon is reachable
docker info

# 2. Pull the ARM helper image manually (this is what the runner does first)
docker pull registry.gitlab.com/gitlab-org/gitlab-runner/gitlab-runner-helper:arm64-v18.11.1

# 3. Pull the build image
docker pull elixir:1.17-otp-27

# 4. Restart the Colima Docker backend (resolves "EOF" socket errors after sleep/wake)
colima stop
colima start
# wait until docker info responds

# 5. Restart runner
gitlab-runner restart

# 6. Verify runner registration is alive
gitlab-runner verify
gitlab-runner list
```

If the Docker socket EOF errors persist after a restart, common causes:

| Symptom | Likely cause | Fix |
|---|---|---|
| EOF on `/var/run/docker.sock` immediately on first job | Colima VM stopped/asleep after macOS sleep | `colima stop && colima start` |
| Slow EOF after image-pull starts | Slow disk / Docker storage corruption | `docker system prune -a` then `colima restart` |
| EOF only on helper image | Wrong arch (amd64 helper on arm64 host) | Set `helper_image = "...:arm64-v18.11.1"` |
| Random EOF mid-job | Mixed amd64/arm64 images without Rosetta emulation | Recreate the VM with Rosetta support: `colima start --vm-type=vz --vz-rosetta` |

---

## 5. Diagnostic CI job

The repository ships a dedicated diagnostic job:

```yaml
# .gitlab-ci.yml
ci:runner:diagnostics:
  stage: .pre
  image: alpine:3.20
  tags:
    - local-macos-arm64
  rules:
    - if: '$CI_PIPELINE_SOURCE == "web"'
      when: manual
  allow_failure: true
```

It runs **only** when manually triggered from GitLab UI ("Run pipeline" → web)
and is the only legitimate way to route work to the local Mac runner. It
prints `uname -a`, the runner environment, and a probe of the helper image
pull.

If this job fails, the runner is misconfigured. If it succeeds but normal
jobs still land on the local runner and fail, the runner has acquired an
extra hijack tag (most likely `docker` or `saas-linux-medium-amd64`) — fix
the `tags = [...]` line in `config.toml` per §1.

---

## 6. GitLab UI checklist (after editing `config.toml`)

These steps cannot be done from `.gitlab-ci.yml`. The repo owner must
perform them via the GitLab web UI:

1. **Project → Settings → CI/CD → Runners**
   - Open the local runner (Tomass-MacBook-Pro)
   - Confirm tag list = `local-macos-arm64` (no other tags)
   - Confirm "Run untagged jobs" is **OFF**
2. **Project → Settings → CI/CD → Runners → Shared runners**
   - Confirm "Enable shared runners for this project" is **ON**
3. After tag fix: **CI/CD → Pipelines → "Run pipeline"** → trigger a new
   pipeline. The first job (`ci:config:self-check`) should now run on a
   SaaS runner and complete in <2 min.

---

## 7. Future protection

`scripts/ci/lint_gitlab_ci.sh` runs in CI on every push and will fail the
pipeline if anyone reintroduces the bare `docker` tag or applies
`local-macos-arm64` to any job other than `ci:runner:diagnostics`. The
script is dependency-free (POSIX shell + grep/sed/python3) and can be run
locally:

```bash
sh scripts/ci/lint_gitlab_ci.sh
```

Pre-push hooks may invoke this script to catch tag regressions before they
reach the remote.
