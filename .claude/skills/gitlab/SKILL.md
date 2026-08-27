---
name: gitlab
description: "GitLab issue, merge-request, and CI/CD pipeline operations via the glab CLI and mix tasks; also covers GITL commit-issue traceability audits. Use for /gitlab with any subcommand (issue, mr, ci, audit) or just /gitlab for status."
argument-hint: "[status | issue <action> | mr <action> | ci <action> | audit [N]]"
---

# /gitlab - Unified GitLab Workflow Hub

Single entry point pro GitLab operace — issues, merge requesty, CI/CD pipeline a GITL
traceability audit. Deleguje na existující infrastrukturu (`glab` CLI, `mix gitlab.issues`,
`scripts/gitl-create-issue.sh`, `justfile` recepty) — nepřidává novou vrstvu.

## Subcommand Routing

Parse `$ARGS`. Default to `status` if no args.

| Input | Action |
|-------|--------|
| `/gitlab` or `/gitlab status` | Run **STATUS** below |
| `/gitlab issue [action]` | Run **ISSUE** below |
| `/gitlab mr [action]` | Run **MR** below |
| `/gitlab ci [action]` | Run **CI** below |
| `/gitlab audit [N]` | Run **AUDIT** below |

---

## STATUS (default)

```bash
git branch --show-current
git rev-list --count @{u}..HEAD 2>/dev/null   # ahead
git rev-list --count HEAD..@{u} 2>/dev/null   # behind
glab issue list --state opened --per-page 5
just gitl-audit 20                            # commit-issue linkage rate
```

Present branch, ahead/behind, open issues, and GITL linkage rate as a short dashboard.

---

## ISSUE

**Preferred creation path** (rich 6-section body, auto-derives scope/type/priority/milestone,
prints `#NNN`, copies `Refs: #NNN` to clipboard):

```bash
just gitl-create-issue -t "fix(scope): clear specific statement of the problem"
```

Refuses duplicates by title (bypass with `--no-dedup`) and refuses templated fallback titles
unless `--allow-templated-title` is passed (see `scripts/gitl-create-issue.sh --help`).

**Raw CRUD** via the `mix gitlab.issues` task (needs `GITLAB_TOKEN` + `GITLAB_PROJECT_ID`):

```bash
mix gitlab.issues list [--state opened|closed|all] [--labels bug,feature] [--milestone "v1.0"]
mix gitlab.issues show <iid>
mix gitlab.issues create --title "..." [--description "..."] [--labels "bug,priority/P1"]
mix gitlab.issues close <iid>
mix gitlab.issues reopen <iid>
mix gitlab.issues comment <iid> --body "..."
mix gitlab.issues assign <iid> --user <username>
```

**Search before creating** (reuse an existing umbrella/parent issue when possible):

```bash
glab issue list --state opened --search "<keywords>" --per-page 10
```

**Label taxonomy** (per GITL policy, `.aiad/policies/gitl-traceability-doctrine.policy.md`):
`type/<feat|fix|refactor|docs|...>`, `scope/<app-or-domain>`, `priority/P0`..`priority/P3`.

---

## MR

Use the `glab` CLI directly for merge-request lifecycle:

```bash
glab mr create --title "..." --description "..."
glab mr list --state opened
glab mr view <mr-iid>
glab mr merge <mr-iid>
```

The only project MR template is `.gitlab/merge_request_templates/Default.md`. It requires local
CI/CD validation to pass **before** marking an MR ready — remote CI is the final witness, not the
first detector:

```bash
just install-hooks
just ci-parity-check
just ci-local-full
just ci-local-merge-result
just ci-local-gitlab-quality
```

---

## CI

**Canonical quality commands** (single source of truth — all hooks and CI jobs delegate to
these `mix.exs` aliases):

```bash
mix check.fast        # ~30s   — compile + format check
mix check.precommit   # ~2-3m  — + credo --strict + test   (= `just precommit`, `.githooks/pre-commit`)
mix check.ci          # ~5-10m — + test --cover + audit     (= `just ci`, GitLab quality:ci)
mix check.strict      # check.ci + quality.gates
```

**Local pipeline execution** (`.gitlab-ci.yml` stages: `.pre → security → quality → test →
build → deploy → verify → audit`):

```bash
just ci-list                    # list jobs parsed from .gitlab-ci.yml
just ci-local <job-name>        # run one job locally (gitlab-ci-local + Docker)
just ci-lint                    # server-side .gitlab-ci.yml syntax validation (glab ci lint)
just ci-trace                   # tail latest pipeline logs (glab ci trace)
just ci-runner-doctor           # check local GitLab Runner health
```

---

## AUDIT (GITL traceability)

```bash
just gitl-audit 50    # % of last N commits carrying a GitLab issue reference
```

Every commit MUST carry one of `Refs:`/`Closes:`/`Fixes:`/`Resolves:`/`Related:`/`Part of:`/`See:`
`#NNN` (NMND-strict, no bypass markers). Branches follow `{type}/{issue-number}-{description}`.
Full doctrine: `.aiad/policies/gitl-traceability-doctrine.policy.md`.

---

## Rules

- This skill is a ROUTER. It delegates to `glab`, `mix gitlab.issues`, `scripts/gitl-create-issue.sh`,
  and `justfile` recipes — it does not reimplement them.
- Do not invent GitLab API calls, webhook servers, or sync daemons that do not exist in this repo.
- Keep output concise — a dashboard, not a wall of text.
