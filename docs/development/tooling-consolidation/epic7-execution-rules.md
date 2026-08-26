# EPIC 7 — Autonomous Execution Rules (E2)

**Written**: 2026-08-22 · **Worktree**: `claude-epic4-wos-consolidation-20260821-192140`

E2.1 as originally scoped ("create the EPIC 7 worktree via `just wt-new claude
epic7-turnaround`") does not apply to this pass: that worktree already
exists — this session is running inside it
(`claude-epic4-wos-consolidation-20260821-192140`), created earlier in the
program (see its registry `created_at: 2026-08-21T19:21:53Z` below).
Creating a second, redundant worktree for the same purpose would itself
violate the "no new parallel … implementation" rule this document exists to
record. E2.1 is therefore satisfied here as: confirm and document the
claim/registration state of the worktree already in use.

---

## E2.1 — Worktree/claim state of this session

Read directly from
`/Users/korczis/dev/prismatic-platform/.claude/worktrees/active/claude-epic4-wos-consolidation-20260821-192140.json`
(the registry file lives under the **main** repository root
`/Users/korczis/dev/prismatic-platform`, not inside this linked worktree's
own tree — `.claude/worktrees/active/` is not replicated per-worktree, which
is expected: `Prismatic.Dev.Env.registry_entry/2`
(`apps/prismatic_dev/lib/prismatic_dev/env.ex:288-304`) resolves
`main_root` via `git rev-parse --git-common-dir` specifically so every linked
worktree reads the one shared registry rather than each carrying its own):

```json
{
  "schema_version": 1,
  "id": "claude-epic4-wos-consolidation-20260821-192140",
  "path": "/Users/korczis/dev/prismatic-platform/../prismatic-worktrees/claude-epic4-wos-consolidation-20260821-192140",
  "branch": "wt/claude/epic4-wos-consolidation/20260821-192140",
  "base_branch": "main",
  "base_commit": "086d109c3a219fa60e931a0b622f38d2ac38e4ec",
  "created_at": "2026-08-21T19:21:53Z",
  "updated_at": "2026-08-21T19:21:53Z",
  "owner_agent": "claude",
  "purpose": "epic4-wos-consolidation",
  "status": "active",
  "claimed_paths": [],
  "blocked_paths": [],
  "merge_target": "main",
  "quality_last_run": null,
  "quality_status": "unknown",
  "last_known_head": "086d109c3a219fa60e931a0b622f38d2ac38e4ec",
  "notes": [],
  "emergency_override": false
}
```

**Finding: `claimed_paths` is an empty array.** The worktree is registered
and `status: "active"`, but declares no explicit path claim — contrary to
the task framing that assumed it claims `apps/prismatic_dev`, `scripts/dev`,
`docs/development/tooling-consolidation`. In practice, per this session's own
task instructions, path isolation for this pass was enforced by convention
(write only under `docs/development/tooling-consolidation/`) rather than by
a registry-level claim. This is a real gap, not a formality: `claimed_paths`
is exactly the field `54-worktree-claimed-paths` (a pre-commit hook, see
below) would consult to detect a collision with another worktree's claim,
and an empty array gives that hook nothing to check against for this
worktree.

Also confirmed live in this pass (`git` output captured directly, not
paraphrased):

- `pwd` → `/Users/korczis/dev/prismatic-worktrees/claude-epic4-wos-consolidation-20260821-192140`
- `git branch --show-current` → `wt/claude/epic4-wos-consolidation/20260821-192140`
- `git log -1` → `6144b3ded8` ("feat(wt): wt-new restores a warm build seed on cache hit" — P4.2's own commit)
- `git worktree list --porcelain` lists this path with `HEAD 6144b3ded8e56db2d897c7e2510d47cf20215b9f`, confirming the working directory, the registry JSON, and git's own worktree table all agree on identity.

(Full command output captured in `epic7-reality-recovery.md`, E3.1.)

---

## E2.2 — Forbidden-action list

Pulled from the plan's own framing, not invented. Two distinct sources carry
this list; neither is a numbered E-step, so both are quoted verbatim rather
than summarized:

**From the plan's "Rules in force for every step" preamble**
(`2026-08-20-epic7-turnaround-implementation-plan.md:41-45`):

> "no `--no-verify`; no shared writable `_build`; no new cache / validation /
> env / WOS implementation beside the canonical one; work happens in a
> dedicated worktree (`just wt-new claude epic7-turnaround`), not in root
> `main`; commits run in the background (`nohup` + `git commit -F`), max 1–2
> concurrent gates on this machine; every push verified by `git ls-remote`
> SHA == local HEAD."

**From E40's narrower "static anti-pattern checks" scope**
(line 336, the check E40.1 is meant to encode as a changed-file-scoped
validation node):

> "newly added shared writable `MIX_BUILD_PATH`, `rm -rf _build` in
> workflows, new quality shell pipelines, CI bypassing the validator, second
> fingerprint impl, time-based cache keys"

Combined forbidden-action list for this session:

1. `--no-verify` on any git operation.
2. A shared writable `_build` across worktrees (each worktree's `_build`
   must live under its own `tmp/worktrees/<id>/_build`, per
   `Prismatic.Dev.Env.build/1`, `env.ex:242-281`).
3. A second implementation of: cache, validation graph, env resolution, or
   WOS lifecycle — i.e. do not hand-roll a competing fingerprint/cache/scope
   mechanism instead of using `Prismatic.Dev.*`.
4. Working directly in root `main` for anything non-trivial (this task's own
   instructions independently enforce this: write only under
   `docs/development/tooling-consolidation/`).
5. A synchronous foreground commit that blocks on the multi-minute gate
   (background-launcher pattern — see E2.3).
6. A push without verifying `git ls-remote` SHA matches local HEAD
   afterward.
7. (E40's narrower list) new shared writable `MIX_BUILD_PATH`; `rm -rf
   _build` inside workflow scripts; a new ad hoc quality shell pipeline
   parallel to `Prismatic.Dev.Validation`; a CI job that bypasses the
   validator; a second fingerprint implementation; a cache key derived from
   a timestamp instead of content identity.

This pass touched only new files under
`docs/development/tooling-consolidation/` and ran no git-mutating commands
(no `add`/`commit`/`push`/`reset`/`checkout` — only read-only `log`/`status`/
`branch`/`worktree list`/`config --get`), so none of the above were at risk
of violation by this pass itself.

---

## E2.3 — Hook wiring reality: is a violation actually caught?

The task asked specifically to confirm whether `46-team-no-bypass-check` and
`scan-bypass-patterns.sh` are live and would catch a violation — "don't
assume." Both were read in full and traced to their actual invocation
points.

### `.githooks/pre-commit.d/46-team-no-bypass-check` — EXISTS BUT ORPHANED

The installed pre-commit hook is determined by `git config core.hooksPath`,
confirmed in this worktree to be `.githooks` (not `.git/hooks`). That means
the file that actually runs on every commit is `.githooks/pre-commit` — a
single monolithic script, version `4.1.0` per its own header comment — not
anything under `.githooks/pre-commit.d/` automatically.

Reading `.githooks/pre-commit` in full (175 lines) shows it explicitly
invokes exactly **four** of the forty files present in
`.githooks/pre-commit.d/`, each gated behind its own `[ -x "..." ]` check:

```
.githooks/pre-commit:141-143   03-ai-review-gate
.githooks/pre-commit:150-152   47-burl-base-url-hygiene
.githooks/pre-commit:158-160   48-cdup-component-duplication
.githooks/pre-commit:169-171   75-session-context-timestamp-enforcement
```

`46-team-no-bypass-check` is not among them. There is no `for f in
pre-commit.d/*` loop, no `run-parts`, nothing that iterates the directory —
each of the four wired hooks is called by an individually hardcoded `bash
.githooks/pre-commit.d/<name>` line. A file dropped into `pre-commit.d/`
without also adding a matching line to `.githooks/pre-commit` is inert.

The dispatcher's own comment at line 162-168, next to the SCTX wiring,
already documents this exact failure mode for a sibling hook:

> "CLAUDE.md has claimed this pillar is pre-commit-enforced since 2026-05-23;
> the script existed but was never wired into this dispatcher, so the claim
> was false — no session-context file has ever actually been blocked."

`46-team-no-bypass-check` is in the same state SCTX was in before that fix:
present on disk (5,742 bytes, executable, dated 2026-08-21 in this
worktree), fully implemented (reads `SKIP_PERFORMANCE_CHECK` /
`SKIP_PRECOMMIT_LAYER2` / `SKIP_QUALITY_CHECK`, checks for the
`[TEAM:NARROW_CASE]` tag, writes an audit line to `.trinity-hooks.log`), but
**never called by the installed dispatcher**. A grep for every caller of
`pre-commit.d/*` content across the repo (scripts, tests, mix tasks) found
no other invocation path either — no test harness runs it standalone, no CI
job sources it. It is orphaned, not merely "advisory."

**Consequence**: `SKIP_PERFORMANCE_CHECK=1 git commit` (or the other two
bypass vars) would NOT be caught by `46-team-no-bypass-check` today, because
that check never runs. Whether those variables are separately consulted
elsewhere (e.g. inside the scripts they claim to skip) was not audited in
this pass — 46's own detection layer specifically is confirmed dark.

### `scripts/ci/scan-bypass-patterns.sh` — LIVE, but CI-only (not pre-commit)

Unlike 46, this script has confirmed live callers:

- `.gitlab-ci/no-verify-detector.yml:114` — `VIOLATIONS=$(bash
  scripts/ci/scan-bypass-patterns.sh 2>&1) || true` inside a GitLab CI job.
- `test/scripts/test_bypass_scanner.sh:21` — a test harness that invokes it
  directly.

So this scanner does run, but only on push-to-CI (a GitLab job), not as a
local pre-commit gate. It would catch a bypass pattern that reached CI; it
would not stop a local commit from being made in the first place, and (per
the `epic7-reality-recovery.md` CI-quota finding already on record in the
plan at P5.4) CI quota is currently exhausted on the free plan, so this
detector's actual recent execution history could not be confirmed as
"passing" vs. "not running at all" in this pass.

### Net finding for E2.2/E2.3

Of the two named enforcement mechanisms, **one is live in a narrower scope
than assumed (CI, not pre-commit) and one is completely unwired**. This
matches the broader pattern already on record in this session's own prior
memory (34/40 `pre-commit.d/` hooks orphaned as of 2026-08-20) — this pass
independently re-derived the same conclusion for these two specific hooks
by reading the dispatcher source directly, rather than assuming the prior
finding still held.

---

## Background-commit-launcher pattern (documented, not re-demonstrated)

This pass performed no commits (per its own task instructions), so the
pattern below is documented from the established convention already visible
in this session's git history and the plan's own rules, not freshly
exercised here.

**Constraint**: `.githooks/pre-commit` Layer 2 runs `mix check.precommit`
synchronously (`.githooks/pre-commit:92-101`), which per this program's own
measurements (E4.0's audit) can cost multiple minutes — "6× `mix compile`, 3
with `--force` (≈11.5 min recompilation)" was measured for a single
unchanged-tree commit+push cycle. A foreground `git commit` blocking on this
exceeds normal interactive tool timeouts.

**Pattern**: launch the commit in the background and poll/wait rather than
block synchronously:

```bash
nohup git commit -F - > /path/to/commit.log 2>&1 <<'EOF' &
type(scope): summary

Body.

Co-Authored-By: Claude <noreply@anthropic.com>
EOF

# then poll:
#   tail -f /path/to/commit.log
# or wait for the background job and inspect exit status once it completes,
# rather than blocking the calling tool on the gate's full duration.
```

The plan's own rules preamble names this exact shape ("commits run in the
background (`nohup` + `git commit -F`)"), and the refinement log documents a
production version of it ("Sequential commit+push queue runner; rebase onto
origin/main before every push … runner also unions append-only ledgers
around rebase", 2026-08-20 "flow" entry). The `.aiad/audit/*.jsonl`
ledger-stash consideration referenced by E2.3's original framing is
addressed by a narrower, already-landed fix: P4.6 found and fixed the
dirty-tree check bug directly (`wt_dirty_status`/`wt_dirty_count` in
`scripts/wt/lib.sh` now exclude `.aiad/audit/*.jsonl` from the dirty-check
across all 5 call sites), which removes the need for a manual ledger-stash
step before a background commit in the WOS-managed path — a stash/pop dance
is only still needed for callers that do not go through `wt`'s dirty-check
helpers.
