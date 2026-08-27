---
name: git
description: "Unified git workflow hub. Use when the user types /git with any subcommand (status, commit, push, hooks, doctor, log) or just /git for a status overview. Also load for questions about hook installation, pre-push failures, or --no-verify."
argument-hint: "[status|commit|push|hooks|doctor|log] [args]"
user_invocable: true
---

# /git — Unified Git Workflow Hub

Single entry point for the git lifecycle in this repo. Delegates to existing infrastructure —
adds no new enforcement layer of its own.

## Subcommand Routing

Parse `$ARGS`. Default to `status` if no args.

| Input | Action |
|-------|--------|
| `/git` or `/git status` | Run **STATUS** below |
| `/git commit [args]` | Invoke the `/commit` skill with args (bare `git commit` is blocked — see COMMIT) |
| `/git push` | Run **PUSH** below |
| `/git hooks` | Run **HOOKS** below (what actually runs, verified against the scripts) |
| `/git doctor` | Run **DOCTOR** below (diagnose a failing hook or push) |
| `/git log [n]` | Run **LOG** below |

---

## STATUS (default)

```bash
git status -s
git diff --cached --stat
git log --oneline -5
git rev-list --count @{u}..HEAD 2>/dev/null   # ahead of upstream
git rev-list --count HEAD..@{u} 2>/dev/null   # behind upstream
git branch --show-current
```

Present a compact dashboard: branch, ahead/behind, staged/modified/untracked counts, last 3-5 commits.

---

## COMMIT

Committing goes through the **`/commit` skill** — invoke it with the `Skill` tool. A bare
`git commit` is intercepted by the `block-git-commit.sh` PreToolUse hook, which requires the
`CLAUDE_COMMIT_SKILL=1` sentinel that only `/commit` sets. Do not attempt to work around it.

After any hook failure: fix the violation, re-stage, make a **new commit**. Never `git commit --amend`
after a hook failure — the failed attempt was never created, so amend would rewrite the *previous*
real commit.

---

## PUSH

```bash
mix compile --warnings-as-errors --force   # fail fast before invoking the real pre-push hook
git log --oneline @{u}..HEAD               # what will be pushed
git push origin $(git branch --show-current)
```

`.githooks/pre-push` then runs for real (Trinity-branded legacy script, still the live pre-push
hook): compilation, quality gates, per-commit AI review, and the AIAD gate-marker check
(`.githooks/pre-push-aiad-gate-marker` — every pushed commit needs a marker written by the
`03-ai-review-gate` pre-commit script). `--no-verify` is forbidden platform-wide; if push is
blocked, fix the cause, do not bypass.

Branches are created from `origin/main`, never from local `main` — the local `main` ref carries
stale fixture commits (thousands of commits behind `origin/main`) and is not a valid base. Verify
what actually exists on the remote with `git ls-remote`, never by trusting a local ref:

```bash
git ls-remote origin main
git ls-remote origin refs/heads/<branch>
```

---

## HOOKS

Ground truth, read from the scripts directly — do not trust older docs that describe symlink
installation:

```bash
git config core.hooksPath        # → .githooks (repo-wide, set via `just hooks-install`)
grep -n '\.githooks/pre-commit\.d/' .githooks/pre-commit
```

`.githooks/pre-commit` runs a fast grep-based ZERO/SEAL scan, then (if `mix` is available)
`mix check.precommit`, then dispatches **exactly four** scripts from `.githooks/pre-commit.d/`
by literal name — the other ~35 files in that directory are dead weight, never invoked:

1. `03-ai-review-gate` — canonical AIAD commit gate (blocking; produces the marker `pre-push` checks for)
2. `44-cze-language-check` — CZE pillar, advisory (`|| true`)
3. `47-burl-base-url-hygiene` — BURL pillar, blocking
4. `48-cdup-component-duplication` — CDUP pillar, blocking

`mix check.precommit` (the real gate, in `mix.exs`) runs: `format --check-formatted`,
`compile --warnings-as-errors --force`, `check.doctrines --changed --pillar
zero,seal,perf,hygiene,nmnd,tach,deps,rdme`, several `scripts/validate-*.sh check` ratchets, and
`truth.validate`. `mix check.ci` is the full CI-equivalent (adds more pillars + `credo` +
`health.score --min 60` + the test suite) — run it with `just ci` before opening an MR.

To check or (re)install hooks: `just hooks-check`, `just hooks-install`, `just hooks-uninstall`
(these set/unset `core.hooksPath`, not symlinks).

---

## DOCTOR

When a push or commit fails and the cause is not obvious:

```bash
just hooks-check                      # is core.hooksPath even set?
mix check.precommit                   # reproduce the pre-commit gate locally
just ci                               # reproduce the full CI gate locally (mix check.ci)
cat .aiad/audit/enforcement-breach.jsonl | tail -20   # recent gate breaches, if the file exists
```

If the AI-review gate itself times out or misbehaves, read
`docs/ai-review/ENFORCEMENT_CONTRACT.md` before reaching for any bypass — legacy bypass envvars
(`SKIP_AI_REVIEW`, `AI_REVIEW_BYPASS`, `EMERGENCY_PUSH`, `[skip-ai-review]`) are deprecated per the
TEAM no-bypass doctrine. The only sanctioned override is the `AIAD-Override-*` trailer set plus
`AIAD_ALLOW_COMMIT_OVERRIDE=1`, and it is subject to protected-branch checks.

---

## LOG

```bash
git log --oneline -${N:-10} --format="%h %s"
```

---

## Rules

- This skill is a ROUTER. It delegates to `/commit` and to the real git hooks — it does not
  duplicate or reimplement their logic.
- Never suggest `--no-verify`, `SKIP_PRECOMMIT_LAYER2=1`, or any other blanket bypass for a real
  violation. Narrow documented exceptions live in
  `.aiad/policies/team-no-bypass-doctrine.policy.md`.
- Keep STATUS/HOOKS/DOCTOR output concise — a dashboard, not a wall of text.
