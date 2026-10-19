# AIAD Commit Gate — Enforcement Contract

> **Status**: NORMATIVE. This contract is the authority for every hook, runner, agent, and human acting on this repository. Any divergence is a bug.
> **Version**: 1.2.0 (2026-08-20 — verdict cache HMAC authentication + TTL clock-skew fix, §4.6)
> **Doctrine alignment**: TEAM (no bypass), NMND (no mercy, no doubts), NWB (no way back), ZERO (zero error runtime), SEAL (security absolute lock).
> **Plain rule**: Prefer **no commit** over **bad commit**.
> **Second plain rule**: Prefer **a stated gap** over **an overstated guarantee**. Where this contract describes a property that is not yet implemented, it says so in §11 and labels the clause `ASPIRATIONAL`.

**Change log**

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-05-12 | Initial contract. |
| 1.1.0 | 2026-08-16 | **GC-1 landed**: the `AIAD-Gate:` commit trailer no longer authorizes anything (§4.3, §4.5, §6.1). Ledger-only authorization documented with its real, measured tolerances. Gap register added (§11, GC-2/GC-3/GC-4/GC-5). `AI_REVIEW_PROVIDER=mock` added to the deprecated-bypass surface (§5.4). Ledger producer corrected in §7. |

---

## 1. Why This Document Exists

Until 2026-05-12 the AI review gate ran **post-commit**, printed banners like:

```
⚠️  AI Review: FAILED - Override possible
Use override mechanism if you have valid justification

⚠️  AI Review failed but commit is already created
Consider running: git commit --amend
Or create a follow-up commit to address issues
```

This was structurally wrong:

1. The commit object already existed by the time the review ran.
2. "Override possible" was generic advice, not policy-bound state.
3. "Consider amend / follow-up" was recommended as **normal** remediation.
4. Configuration errors and unexpected exit codes silently passed (fail-open).

This contract makes that impossible.

---

## 2. States

Every gate (AI review, doctrine check, bypass detector, no-verify sentinel) MUST emit exactly one of these terminal states:

| State | Meaning | Commit Outcome |
|-------|---------|---------------|
| `PASS` | All required checks passed | proceed |
| `SOFT_WARN` | Local advisory only; advisory state MUST NOT appear in any commit-creating path | proceed (advisory channels only) |
| `FAIL` | At least one blocking check produced a verdict of FAIL | **block** |
| `ERROR` | Internal error in the gate (crash, unreachable dep, malformed input) | **block** |
| `MISSING` | A required artifact (review output, JSON report, audit log path) was not produced | **block** |
| `TIMEOUT` | A required check exceeded its time budget | **block** |
| `OVERRIDE_REQUESTED` | The commit carries override metadata, but policy has not yet evaluated it | **block** until policy evaluates |
| `OVERRIDE_ACCEPTED` | Override metadata passed every clause of the override policy | proceed |
| `OVERRIDE_REJECTED` | Override metadata failed at least one clause | **block** |

**Forbidden states**: there is no "warn and continue", "soft fail", "informational fail", or "advisory block". Anything that is not strictly `PASS`, `SOFT_WARN` (advisory channel only), `OVERRIDE_ACCEPTED`, or absence-of-blocking-state MUST block.

---

## 3. Canonical Exit Codes

| Code | Symbol | Meaning |
|------|--------|---------|
| `0` | `EXIT_PASS` | All required gates passed; commit may proceed |
| `10` | `EXIT_AI_REVIEW_FAILED` | AI review returned FAIL |
| `11` | `EXIT_DOCTRINE_FAILED` | Doctrine / quality gate returned FAIL |
| `12` | `EXIT_MISSING_ARTIFACT` | Required artifact (review JSON, audit, gate report) is absent or unreadable |
| `13` | `EXIT_HOOK_INTERNAL_ERROR` | Hook itself errored (bash trap, missing dep, malformed pipe) |
| `14` | `EXIT_TIMEOUT` | A gate exceeded its time budget |
| `15` | `EXIT_OVERRIDE_REJECTED` | Override policy refused the override |
| `16` | `EXIT_NO_VERIFY_SUSPECTED` | `--no-verify` use detected (best-effort) |
| `17` | `EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN` | Override attempted on a protected branch |

Hooks MUST propagate these exact codes to the parent process. Hooks MUST NOT `exit 0` after seeing any of these. Hooks MUST NOT use `|| true`, `|| exit 0`, or `set +e` around any command whose failure must block the commit.

---

## 4. Hook Phase Authority

Enforcement happens **before** the commit object exists. Post-commit hooks are **sentinels**, never primary enforcement.

### 4.1 `pre-commit`

- MUST run the canonical gate runner (`scripts/hooks/aiad-commit-gate.sh`).
- MUST exit with the canonical exit code on any blocking state.
- MUST print the human-readable report path to stderr on block.
- MUST NOT print "commit already created" or any post-hoc remediation guidance.
- MUST NOT recommend `--amend` as the resolution path for a failed gate.

### 4.2 `prepare-commit-msg`

- MAY enrich the message (issue link, worktree tag, etc.).
- MUST NOT execute AI review or doctrine checks (those belong to `pre-commit`).
- MUST detect a no-verify sentinel marker if present (best-effort) and exit non-zero with `EXIT_NO_VERIFY_SUSPECTED` (16).

### 4.3 `commit-msg`

- MUST validate trailers.
- MUST validate any `AIAD-Override:` trailer against the override policy.
- MUST reject the commit if an override trailer is present on a protected branch (`EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN` / 17).
- MUST NOT require, and MUST NOT accept, an `AIAD-Gate:` trailer as authorization. See **GC-1** below.

#### GC-1 — the `AIAD-Gate:` trailer is metadata, not authorization (landed 2026-08-16)

A commit-message trailer is written by whoever writes the commit message. It proves authorship of a
string, never that a gate ran. Until 2026-08-16 both the pre-push sentinel and the server-side
pre-receive hook treated it as proof.

Measured by experiment, not inferred:

| Commit body | Old outcome | Current outcome |
|-------------|-------------|-----------------|
| no trailer | blocked | blocked |
| hand-typed `AIAD-Gate: passed` | **AUTHORIZED** | blocked |
| `AIAD-Gate: passed/deadbeefdeadbeef` on a commit whose sha is something else entirely | **AUTHORIZED** | blocked |

The third row is the sharpest one: the predicate matched `^AIAD-Gate: passed(/[A-Za-z0-9]+)?$`, so
the `/<sha>` suffix was matched and then **discarded** — never compared against the commit it
appeared on. The suffix looked like a binding to a specific revision and bound nothing.

The server-side hook was weaker still: it matched `grep -q "^AIAD-Gate:"`, so not even the word
`passed` was required. `AIAD-Gate: nope` satisfied it.

Enforcement of GC-1 is by **absence**: no consumer contains a trailer predicate. The removal revokes
no existing authorization, because the trailer never carried any that a gate had granted.

- `.githooks/pre-push-aiad-gate-marker` — `has_trailer_marker` removed (0 occurrences).
- `.aiad/hooks/pre-receive-aiad-gate-enforcement` — trailer `grep` removed (0 occurrences in
  executable code; the only surviving match is a comment recording what stood there).

**Operational consequence of GC-1, stated so it does not surprise anyone**: the pre-receive hook runs
on the server, where the local `.aiad/audit/` ledger does not exist. Removing the trailer leaves it
with **no** "passed the gate" path at all, so it now rejects everything except commits carrying the
complete four-trailer `AIAD-Override` set. Deliberate rejection is the correct posture — but it means
the server-side layer is not currently a gate-evidence check. Tracked as **GC-5**.

### 4.4 `post-commit`

- MUST NOT be primary enforcement.
- MAY emit success telemetry, knowledge sync, etc.
- MUST promote the commit's staged gate pass (#2099). The pre-commit gate stages its pass in the
  worktree's untracked `$(git rev-parse --git-path aiad/gate-pending.jsonl)`, because later
  pre-commit layers and `commit-msg` can still refuse the commit. Post-commit appends to
  `.aiad/audit/commit-gate-passed.jsonl` the newest staged record whose `tree_sha` equals
  `HEAD^{tree}` and whose `parent_at_gate_time` binds to `HEAD`'s parent (the parent itself, or,
  for `commit --amend`, an amended commit whose parent `HEAD` keeps and whose own content is
  accounted for: a ledger row names it or a record binds to its own tree and parent, it adds no
  content (one parent, same tree as that parent), or `git rev-list -n 1 <sha> --not --remotes`
  is empty), with `resulting_commit` set to `HEAD`. It then drops every staged record bound to
  `HEAD`. A refused attempt therefore never reaches the tracked ledger.
- MUST sweep staged records older than 7 days on every run, whether or not anything is promoted.
- A lock timeout or a failed write MUST NOT be recorded as a breach: the record stays staged and
  pre-push matches it (§4.5).
- Commits that never run the gate: a message-only amend is covered by the amended commit's ledger
  record (same tree, same parent); an empty commit (tree equal to its parent's) and a merge commit
  are not breaches here, and pre-push decides on them structurally; a rebase or cherry-pick pick
  onto a different base binds to no record and is a breach.
- If post-commit detects a commit that **should have been blocked** but was created anyway (no staged or ledger record binds to its tree and parent), it MUST:
  - Mark the commit in `.aiad/audit/enforcement-breach.jsonl` with timestamp, commit SHA, user, hostname, and the missing artifact.
  - Print a clearly labelled `[SYSTEM BUG]` banner to stderr.
  - Provide the **rollback** instruction (`git reset --keep HEAD~1`) — not "amend", not "follow-up".
- Post-commit MUST NOT contain text suggesting that running `git commit --amend` or creating a follow-up commit is normal remediation for a failed gate. Those phrases are forbidden by the static scanner.

### 4.5 `pre-push`

- Second line of defence against `--no-verify`-bypassed commits.
- MUST inspect every commit being pushed (`git log $remote..$local`).
- For each commit, MUST verify one of (a commit-message trailer authorises nothing, GC-1):
  - a `gate_passed` row in `.aiad/audit/commit-gate-passed.jsonl` names the commit in
    `resulting_commit`; **OR**
  - a `gate_passed` record has the commit's tree as `tree_sha` and a `parent_at_gate_time` that
    binds to the commit's parent (§4.4), searched in the tracked ledger (resolved rows, and the
    `"pending"` rows written before #2099, so commits gated before that change stay pushable)
    and in the pushing worktree's staged passes younger than 7 days (a push that runs before, or
    after a failed, post-commit promotion). Merge commits are never matched this way; **OR**
  - a pre-GC-2 `gate_passed` row, one with no `resulting_commit` field, lies within
    `AIAD_PUSH_MARKER_WINDOW_S` (default 1800 s) of the commit time. A row that has the field,
    `"pending"` included, is never matched by time: that let an abandoned attempt authorise an
    unrelated commit (#2099).
- A commit that is a clean merge (`git diff-tree -c` empty), an empty commit (one parent, same
  tree), or covered by a `gate_amnesty` record in `.aiad/audit/overrides.jsonl` is accepted without
  a gate record.
- If any commit satisfies none of these, pre-push MUST block with `EXIT_NO_VERIFY_SUSPECTED` (16).
- Protected-branch overrides at push time are forbidden.

### 4.6 Verdict Reuse for an Identical Staged Diff

The AI review is a pure function of its input: the reviewer runs with all tools
disabled and receives exactly the staged diff, the file list derived from it,
and a constant subject line (invariant locked by
`test/scripts/test_ai_review_invocation.sh`). Re-reviewing byte-identical input
therefore re-buys the same verdict at 154–300 s per call (three reviews of one
unchanged diff were measured in a single day, 2026-07-28).

The pre-commit gate MAY reuse a previously recorded `PASS` verdict, subject to
ALL of the following:

- **Cache key**: `diff_sha` (SHA-256 of `git diff --cached --binary --no-color
  --no-ext-diff`), `prompt_sha` (SHA-256 of the reviewer script plus the prompt
  template file), and `model_id` (as reported by the reviewer's
  `--print-model`). All three MUST match exactly. `tree_sha` (`git write-tree`)
  is recorded for audit correlation but is NOT part of the reuse condition: the
  reviewer never sees the tree, so its verdict cannot depend on index state
  that produces identical diff bytes.
- **Proof of execution (HMAC)**: `diff_sha`/`prompt_sha`/`model_id` are all
  public and offline-computable by anyone with read access to the repository
  — they authenticate WHAT would be reviewed, never THAT a review actually
  happened. Content-key matching alone was found to be forgeable: a live
  security review (2026-08-20) reproduced an attacker with plain repo-write
  access hand-crafting a `.aiad/cache/ai-review/<diff_sha>.json` with a
  fabricated `"verdict":"PASS"` for a diff containing `BACKDOOR CODE`, and the
  unmodified gate accepted it with zero reviewer invocations. Every record
  therefore additionally carries `hmac`, an HMAC-SHA256 over
  `diff_sha|prompt_sha|model_id|verdict|created_epoch`, keyed by a secret that
  lives OUTSIDE the repository working tree
  (`$AIAD_REVIEW_HMAC_KEY_FILE`, default
  `${XDG_CACHE_HOME:-$HOME/.cache}/prismatic/ai-review-hmac-key`, `0600`,
  generated on first use with `openssl rand -hex 32`). `cache_lookup`
  verifies the HMAC BEFORE trusting any other field in the record — a
  missing, malformed, or wrongly-keyed HMAC is treated identically to no
  cache entry existing, never as a partially-trusted record. **Explicit
  trust boundary**: this authenticates "the process holding
  `$AIAD_REVIEW_HMAC_KEY_FILE`'s contents produced this record" — i.e. the
  gate script running as whichever OS user generated that key file on this
  machine. It does not (and cannot) prove the reviewer's verdict was
  well-reasoned, only that the record was not planted by something that
  never invoked a reviewer. Any process able to read
  `$AIAD_REVIEW_HMAC_KEY_FILE` — e.g. another script running as the same OS
  user — could still forge a record; this closes the "plain repo-write
  access" threat model the security review demonstrated, not every
  same-machine, same-user threat model.
- **PASS only**: `FAIL`, `ERROR`, `TIMEOUT`, and `MISSING` are never reused. A
  `FAIL` is recorded (with `"reused": false`) for diagnostics and always
  re-reviewed.
- **TTL**: records expire after `AIAD_REVIEW_CACHE_TTL_S` seconds (default
  86400), and a record whose `created_epoch` is more than 60 seconds in the
  future (clock-skew tolerance) is rejected as invalid rather than treated as
  fresh — fixes a bug where a future `created_epoch` made `now - created`
  negative and the record effectively immortal regardless of TTL.
- **Audit**: a reused verdict appends a normal `"type":"gate_passed"` ledger
  row plus an additive `"reused_from"` field carrying the original verdict's
  timestamp, and prints `AI review: REUSED verdict from <ts> for identical
  staged diff (<diff_sha prefix>)`. Every gate-passed row additionally carries
  additive `diff_sha` and `tree_sha` fields.
- **Escape hatch**: `AIAD_REVIEW_NO_CACHE=1` forces a fresh review. This is a
  cache bypass, never a gate bypass — the reviewer still runs and still
  decides. There is no environment variable that turns a non-PASS into a reuse.
- **Fail closed toward freshness**: any component of the key that cannot be
  computed (unknown model, unreadable prompt, empty diff), or an HMAC that
  cannot be computed (e.g. `openssl` unavailable, key file unwritable),
  disables reuse and runs a fresh review — `cache_write` will not persist an
  unsigned record rather than write something a future lookup could not
  verify.

Records live in `.aiad/cache/ai-review/<diff_sha>.json` (git-ignored,
single-record files, atomically replaced, schema 2). Reuse never weakens any
other clause of this contract: overrides, no-verify detection, doctrine
checks, and all blocking states behave exactly as without the cache.
Regression suite: `test/scripts/test_aiad_review_cache.sh` (includes forgery
reproduction, positive control, TTL clock-skew rejection, and a mutation
proof that HMAC verification is load-bearing).

---

## 5. Override Policy

Overrides exist for **exactly one** category of situation: a documented incident or human-approved emergency that the gate cannot evaluate. They are **not** a workflow shortcut.

### 5.1 Allowed Trailer Format

```
AIAD-Override: <ticket-or-incident-id>
AIAD-Override-Reason: <non-empty human reason, >= 12 chars>
AIAD-Override-Approver: <git-identifiable name and email>
AIAD-Override-Scope: <specific gate id, comma-separated>
```

All four trailers MUST be present. Any missing trailer rejects the override.

### 5.2 Required Environment

Override is rejected unless **all** of the following are true:

1. `AIAD_ALLOW_COMMIT_OVERRIDE=1` is set in the environment.
2. All four trailers above are present and well-formed.
3. The current branch is **not** protected. Protected branches:
   - `main`
   - `master`
   - `release/*`
   - `prod/*`
   - any branch listed in `.aiad/policies/protected-branches.txt` (if file present).
4. The `AIAD-Override-Scope:` does **not** include any gate in the forbidden-override set:
   - `seal` (security)
   - `secrets`
   - `nmnd` (placeholder/doubt)
   - `tach` (regression test)
   - `team` (no-bypass doctrine)
   - any pillar marked `P0` or `P1` in `.aiad/policies/*`.
5. The override is recorded in `.aiad/audit/overrides.jsonl` (one JSON object per line) with timestamp, branch, commit (will be filled by post-commit if accepted), approver, reason, scope, and hostname.

### 5.3 Authority Cascade

- Environment variable alone is **insufficient**.
- Commit trailer alone is **insufficient**.
- Trailer + env var + non-protected branch + non-forbidden scope + recorded audit = `OVERRIDE_ACCEPTED`.
- Anything less = `OVERRIDE_REJECTED` (exit 15) or `EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN` (exit 17) for branch violations.

### 5.4 Forbidden Override Surface (Eradicated 2026-05-12)

The following environment variables and commit tags are **no longer** override paths:

| Surface | Status | Replacement |
|---------|--------|-------------|
| `SKIP_AI_REVIEW=1` | DEPRECATED. Treated as no-op or blocking, depending on policy revision. | Use the override trailer set above. |
| `AI_REVIEW_BYPASS=1` | DEPRECATED. Treated as no-op. | Use the override trailer set above. |
| `EMERGENCY_PUSH=1` | DEPRECATED. Treated as no-op for AI review. | Use the override trailer set above; `AIAD-Override-Scope: ai-review`. |
| `[skip-ai-review]` commit tag | DEPRECATED. No effect. | Use the override trailer set above. |
| `[skip-gitl]` commit tag | Already deprecated by `feedback_gitl_mandatory.md`. | Human-only emergency, documented separately. |
| `--no-verify` | Forbidden by `pre-commit.d/46-team-no-bypass-check` (in commit message body) and detected by `scripts/git-no-verify-guard.sh`. | None. Fix the underlying violation. |

Any of the above appearing in code, docs, or hook output is a **static-scanner failure**.

### 5.5 Override on Protected Branches

Forbidden, unconditionally. Exit 17. There is no env var that lifts this. The only path is to commit on a topic branch, open an MR, and let a human reviewer merge.

---

## 6. `--no-verify` Mitigation

Local Git cannot fully prevent a user from running `git commit --no-verify` if they bypass the canonical `git` wrapper. This contract is honest about that.

### 6.1 Defence in Depth

1. **Wrapper**: `scripts/git-no-verify-guard.sh` intercepts the `--no-verify`, `-n`, and skip-hook env vars; logs to `.aiad/audit/no_verify_attempts.jsonl`; exits 16.
2. **Hooks chain**: every `pre-commit` and `pre-push` hook writes a marker (`AIAD-Gate: passed/<sha>` trailer or audit-log entry).
3. **Post-commit sentinel**: detects a commit that has no marker, records `enforcement-breach`.
4. **Pre-push sentinel**: refuses to push commits that have no marker.
5. **Server-side** (GitLab where available): pre-receive hook can reject pushes lacking the marker. **GitHub Actions billing is currently constrained**, so do not depend on GitHub-paid CI.

### 6.2 Known Limits

- A determined user with full local-shell access can:
  - bypass the wrapper by calling `/usr/bin/git` directly,
  - delete hooks under `.git/hooks/`,
  - unset `core.hooksPath`,
  - skip pre-push by pushing through a different machine.
- These are documented limits, not silent fail-open. They are mitigated at the **server side** (push rejection) where the server is under our control.

### 6.3 Bootstrap Exception (one-time)

The very first commit deploying this contract cannot satisfy the gate (the gate did not exist in its parent). For exactly that case, the pre-push AI review honors a bootstrap path:

- `AIAD_PUSH_MARKER_BOOTSTRAP=1` is set, **AND**
- `.aiad/audit/commit-gate-passed.jsonl` does not yet exist.

When both hold, AI review at push time is **advisory**, the event is recorded to `.aiad/audit/bootstrap_events.jsonl`, and the push proceeds. After the first successful pre-commit gate run, the ledger exists and bootstrap is no longer honored — even if the env var is set.

This hatch is **not** an override path for ordinary commits. It is one-time, audit-visible, and self-disabling.

### 6.4 Honest Boundary

A local hook chain cannot prevent a determined adversary. It can prevent the **vast majority** of accidental and casual bypasses, and it can make every intentional bypass loud, audited, and policy-bound.

---

## 7. Artifact Locations

| Artifact | Path | Producer | Consumer |
|----------|------|----------|----------|
| Latest gate report (JSON) | `.aiad/reports/commit-gate/latest.json` | `aiad-commit-gate.sh` | hooks, CI, agents |
| Latest gate report (human) | `.aiad/reports/commit-gate/latest.md` | `aiad-commit-gate.sh` | humans |
| Staged gate passes | `$(git rev-parse --git-path aiad/gate-pending.jsonl)` (per worktree, untracked) | `aiad-commit-gate.sh` (pre-commit) | post-commit (promotes, sweeps), pre-push |
| Gate-passed audit ledger | `.aiad/audit/commit-gate-passed.jsonl` | post-commit (promotion); `aiad-commit-gate.sh` in pre-push mode (HEAD-reviewed pass) | pre-push, sentinels |
| Override ledger | `.aiad/audit/overrides.jsonl` | override validator | audit, humans |
| Enforcement-breach ledger | `.aiad/audit/enforcement-breach.jsonl` | post-commit sentinel | humans, CI |
| `--no-verify` attempts | `.aiad/audit/no_verify_attempts.jsonl` | `git-no-verify-guard.sh` | audit |
| Bypass attempts | `.aiad/audit/bypass_attempts.jsonl` | `git-no-verify-blocker.sh` | audit |
| AI-review verdict cache | `.aiad/cache/ai-review/<diff_sha>.json` | `aiad-commit-gate.sh` | `aiad-commit-gate.sh` (§4.6; git-ignored, HMAC-signed — see §4.6 for the exact trust boundary this implies) |
| AI-review verdict cache HMAC key | `$AIAD_REVIEW_HMAC_KEY_FILE` (default `${XDG_CACHE_HOME:-$HOME/.cache}/prismatic/ai-review-hmac-key`) | `aiad-commit-gate.sh` (generated on first use) | `aiad-commit-gate.sh` (§4.6; outside the repository working tree by design) |

All ledgers are append-only JSONL. Each line is a single JSON object with a stable schema:

```json
{
  "ts": "2026-05-12T22:00:00Z",
  "type": "gate_passed | override_accepted | override_rejected | breach | no_verify_attempt",
  "commit": "abc123…",
  "branch": "feature/foo",
  "user": "korczis",
  "hostname": "host.local",
  "details": { … gate-specific … }
}
```

---

## 8. Agent Doctrine

### 8.1 Required Behaviour

Every agent (Claude, Codex, ChatGPT, autoheal, human-in-CLI) MUST:

- Refuse to recommend `git commit --amend` as remediation for a failed pre-commit gate. The correct remediation is **fix the violation, then commit again**.
- Refuse to recommend "create a follow-up commit to address the issues". A follow-up commit cannot un-record a violation that the gate already blocked.
- Refuse to suggest `--no-verify` as a workaround.
- Refuse to suggest `SKIP_AI_REVIEW=1`, `AI_REVIEW_BYPASS=1`, `EMERGENCY_PUSH=1`, or `[skip-ai-review]`.
- Treat the override policy in §5 as authoritative. If a hook message says "override possible" but the policy rejects it, the policy wins.
- Fail closed on ambiguity: if it is not clear whether a gate result is PASS, treat as FAIL.
- For any DX tooling change, include a regression test that demonstrates a failed gate blocks commit creation.

### 8.2 Allowed Override Path (Agent)

An agent MUST NOT initiate an override on its own. It MAY help a human prepare the four trailers in §5.1 and set `AIAD_ALLOW_COMMIT_OVERRIDE=1`, but only after the human has explicitly asked for an override and stated the incident or ticket id.

---

## 9. Forbidden Phrases

The static scanner (`scripts/check-aiad-enforcement.sh`) fails the build if any of these strings appears in the repository outside this contract document or its dedicated tests:

- `AI Review failed but commit is already created`
- `Consider running: git commit --amend`
- `Consider running git commit --amend`
- `create a follow-up commit to address issues`
- `Or create a follow-up commit to address issues`
- `Override possible` (without immediate adjacent policy context)
- `Use override mechanism if you have valid justification`

The scanner also fails the build if any hook script contains:

- `|| true` adjacent to a call to `ai_review`, `check.precommit`, `check.doctrines`, `quality.gates`, or the canonical gate runner.
- `|| exit 0` immediately after a gate invocation.
- `set +e` followed by a gate invocation without a paired re-enable.

---

## 10. Versioning and Change Control

This contract is the authority. Any change requires:

1. A PR/MR that updates this file and updates `version` in the header.
2. Regression tests proving the new behaviour matches the contract.
3. An update to `AGENTS.md` and `CLAUDE.md` cross-references.

The contract is referenced by:

- `scripts/hooks/aiad-commit-gate.sh` (canonical runner)
- `scripts/hooks/aiad-override-policy.sh` (override validator)
- `scripts/check-aiad-enforcement.sh` (static scanner)
- `.githooks/pre-commit.d/03-ai-review-gate` (pre-commit wiring)
- `.githooks/post-commit-ai-review` (post-commit sentinel)
- `.githooks/pre-push-ai-review` (pre-push sentinel)
- `test/hooks/aiad_commit_gate_test.sh` (regression suite)
- `test/scripts/test_aiad_review_cache.sh` (verdict-reuse regression suite, §4.6)
- `test/hooks/git_no_verify_guard_test.sh` (regression suite)
- `AGENTS.md` §Doctrine
- `CLAUDE.md` §Doctrine

If the contract and any artifact disagree, the contract wins and the artifact is the bug.
