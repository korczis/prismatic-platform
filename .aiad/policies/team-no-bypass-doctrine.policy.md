---
name: TEAM — Team Doctrine: Never Bypass Quality Gates
pillar: TEAM
authority: P0 (BLOCKING)
scope: All commits, all pushes, all CI runs
created: 2026-05-08
last_updated: 2026-05-08
related_pillars: [NMND, ZERO, SEAL, PERF, GITL]
related_policies:
  - page-load-performance.policy.md
  - cze-czech-language-excellence.policy.md
enforcement:
  - pre-commit: .githooks/pre-commit.d/46-team-no-bypass-check (BLOCKING)
  - ci: mix check.doctrines --pillar team
  - skill-integration: .claude/skills/commit, .claude/skills/deploy
  - audit-log: .trinity-hooks.log entries tagged [TEAM]
---

# TEAM — Team Doctrine: Never Bypass Quality Gates

> 🇨🇿 **Manažerské shrnutí**: Quality gates v platformě Prismatic (PERF
> rozpočet 250 ms, ZERO grep skenování runtime exceptions, SEAL grep
> skenování security antipatterns, NMND zákaz placeholder kódu, GITL
> traceability commit ↔ issue) jsou účinné jen tehdy, pokud se nikdy
> systematicky neobcházejí. V okamžiku, kdy se `SKIP_PERFORMANCE_CHECK=1`
> nebo `--no-verify` stane rutinní cestou ven z neúspěchu, gate ztrácí
> smysl a tech-dluh se akumuluje neviditelně. TEAM doktrína kodifikuje
> kulturní princip, který je v platformě implicitní od začátku, ale
> dosud nebyl strojově vynucován.
>
> **Konkrétní precedens (2026-05-08)**: během session pro `/fix logger
> serializace` agent narazil na pre-commit selhání PERF gate (legitimní
> 350ms server render na DD landing — pre-existující dluh ne agentova
> chyba) a navrhl použít `SKIP_PERFORMANCE_CHECK=1` k push commitu.
> Uživatel zasáhl: *"jsme tým, a tak vždy opravujeme i porušení doktrín
> ostatních lidí, opravujeme jejich shit když je třeba"*. Agent místo
> bypassu opravil skutečnou příčinu (blokující I/O v landing mountu —
> `LiveData.bundle()` volání ungated v dead-render path) a gate prošel
> přirozeně. Tato sekvence — neúspěch gate → diagnóza → oprava cizího
> dluhu → re-run gate → success — je **kanonický TEAM workflow**.
>
> **Týmový mindset**: sdílený codebase = sdílená zodpovědnost. Když gate
> spadne na _mém_ commitu kvůli _cizí_ pre-existující chybě, _moje_
> odpovědnost je opravit to (nebo otevřít issue + dokumentovaný narrow
> case), ne obejít. Doktríny jsou kolektivní vlastnictví; každé obejití
> bez náležité dokumentace narušuje důvěru ostatních členů týmu, kteří
> se na gate spoléhají.
>
> **Net effect**: gate zůstává smysluplný. Pokud někdo vidí v Git logu
> `[TEAM:NARROW_CASE]` tag, ví že (a) bylo to vědomé rozhodnutí, (b)
> důvod je dokumentován z uzavřeného enumu, (c) ostatní členové týmu to
> mohou auditovat zpětně. Bez tohoto pilíře by se ekosystém 21 doktrín
> postupně erodoval skrze tichá obejití.

## Proclaimed Claim

> When a quality gate fails, fix the underlying violation — regardless
> of who introduced it, even if it's pre-existing platform debt. Bypass
> mechanisms exist only for documented infrastructure narrow cases,
> never for legitimate violations.

## Why This Matters

### Concrete past failure (2026-05-08)

Agent attempting routine logger fix encountered PERF gate failure:
landing page server-render exceeded the 250 ms budget by ~100 ms. The
slow path was **pre-existing** — `decision_landing_live.ex:55` called
`LiveData.bundle()` (which walks 1000+ agent files + 200 commands +
every `apps/*/mix.exs`) ungated in the HTTP dead-render path. The
agent's logger commit was unrelated.

**Wrong path**: `SKIP_PERFORMANCE_CHECK=1 git push` — push the logger
fix and "deal with the perf debt later". This normalizes bypass and
hides the real bug.

**Right path** (the one taken after user intervention): diagnose the
violation → identify root cause (blocking I/O in mount) → fix
unrelated-to-the-original-task code (`if connected?(socket), do:
bundle(), else: skeleton()`) → re-run gate → ship cleanly. The PR now
contains _two_ commits: the logger fix AND the landing skeleton fix.
Both ship together. Both are tested. The gate stays meaningful.

### Cumulative debt vs gate erosion

Every undocumented bypass is a one-way ratchet toward erosion:

1. **Day 1**: agent A bypasses PERF gate "just this once, urgent ship".
2. **Day 7**: agent B sees agent A bypassed, concludes bypass is
   acceptable, bypasses CZE.
3. **Day 30**: bypass is an established workflow, gate failures are
   routinely papered over, real performance regressions slip into
   production.
4. **Day 90**: someone runs `mix check.doctrines` and gets 200+
   violations, all from "approved" bypasses. Gate is dead.

The doctrine PERF/ZERO/SEAL gates are designed to be _binary_: pass or
fail. A grey middle ("kinda passes if you set this env var") destroys
their value. TEAM enforces that the binary stays binary.

### Tragedy of the commons

In a 92-app umbrella codebase, no individual commit "owns" the gate.
If every contributor bypasses for their own pressing reason, the gate
collapses for everyone — even the contributors who never personally
bypassed. The Nash equilibrium without TEAM is universal bypass.
TEAM creates the cooperative equilibrium: "I fix yours, you fix mine,
nobody bypasses, gate stays sharp".

## Banned Patterns (regex — canonical list, cited by hook)

The pre-commit hook + CI scan **fails** on any of:

| # | Pattern | Example violation | Where caught |
|---|---------|-------------------|--------------|
| 1 | `SKIP_PERFORMANCE_CHECK=1` w/o `[TEAM:NARROW_CASE]` tag in commit msg body | `SKIP_PERFORMANCE_CHECK=1 git push` (no commit msg tag) | pre-commit hook 46 |
| 2 | `SKIP_PRECOMMIT_LAYER2=1` w/o `[TEAM:NARROW_CASE]` tag | `SKIP_PRECOMMIT_LAYER2=1 git commit` | pre-commit hook 46 |
| 3 | `--no-verify` flag in any context (universal block) | `git commit --no-verify -m "..."` | pre-commit hook 01 (universal) + 46 |
| 4 | `GITL:EXEMPT` w/o GitLab issue reference | Commit msg containing bare `GITL:EXEMPT` (no `Refs #1234`) | commit-msg hook (existing) + 46 |
| 5 | `[skip-cze]` outside documented narrow case | Commit msg `[skip-cze]` w/o `[TEAM:NARROW_CASE] <reason>` adjacent | CZE hook 44 + 46 |
| 6 | Silent budget raise in code without TODO + GitLab issue | Editing `@server_render_budget_ms 100` to `250` w/o `# TODO(perf): ... Tracked in GitLab #NNNN` | code review (manual) + 46 (when staged) |
| 7 | Bypass env var set in CI YAML without inline comment + tracker link | `SKIP_*=1` in `.gitlab-ci.yml` step env w/o `# TEAM: tracked in #NNNN` | CI lint stage |
| 8 | Multiple consecutive commits with same `[TEAM:NARROW_CASE]` reason (≥3) | 3 commits in a row tagged `build-lock` — indicates systemic issue not narrow case | post-commit audit (advisory) |

## Allowed Patterns

| Pattern | Use case |
|---------|----------|
| Fix the actual root cause and re-run the gate | **Default** — the doctrine demands this first |
| Commit message body contains `[TEAM:NARROW_CASE] build-lock` (env var bypass) | Concurrent agent's `mix deps.compile` holds build lock; PERF cannot scan |
| Commit message body contains `[TEAM:NARROW_CASE] concurrent-agent-whitespace` | Sister agent re-formatted file mid-edit; bypass for unrelated-whitespace-only diff |
| Commit message body contains `[TEAM:NARROW_CASE] infrastructure-flake` | Known DNS/network flake on test runner; bypass for CI-only re-run |
| Commit message body contains `[TEAM:NARROW_CASE] dev-reloader-noise` | Phoenix dev reloader fired mid-commit; commit unrelated to reload trigger |
| Budget raise WITH adjacent GitLab issue + TODO comment | See `apps/prismatic/lib/mix/tasks/performance/check.ex:68-71` precedent (DD routes raised to 5000ms with `# TODO(perf): ... Tracked in GitLab #1508`) |
| Open ESCALATE-issue and ask in chat (not bypass) | When stuck and root cause is unclear |

### Reference allowed precedent (DD routes budget raise)

The DD routes have a documented budget raise from 250ms → 5000ms in
`apps/prismatic/lib/mix/tasks/performance/check.ex:68-71`. This is
**allowed** because:

1. There is an inline `# TODO(perf): ...` comment explaining the temporary higher budget.
2. There is a GitLab tracker reference `Tracked in GitLab #1508`.
3. The raise is scoped (specific routes), not global.
4. The issue is open and visible in `mix check.doctrines --pillar team --list-budgets`.

This is the **canonical pattern** for budget exceptions: scope it,
document it, link it to a tracker, make it visible to the next reader.

## Whitelist Annotation

For genuinely-narrow infrastructure cases that cannot be fixed in the
current commit (e.g. mid-flight build-lock from a sibling agent):

- Include `[TEAM:NARROW_CASE] <reason>` in the commit message **body**
  (not subject line — keeps subject within 72-char convention).
- Reasons MUST be from this documented enum:
  - `build-lock` — sibling agent holds `mix deps.compile` lock
  - `concurrent-agent-whitespace` — diff is whitespace-only from auto-format collision
  - `infrastructure-flake` — known transient infra issue (DNS, runner restart)
  - `dev-reloader-noise` — Phoenix dev reloader artifact, not in lib/
  - `release-tag-only` — tagging a release commit; gate ran on parent commit
- Reason MUST be ≥10 characters and MUST NOT contain banned tokens:
  `TODO`, `FIXME`, `XXX`, `temporarily`, `quick fix`, `for now`, `will fix`.
- The hook accepts the tag; doctrine review may still question the
  choice (NCLB-style audit trail).

### Examples of legitimate whitelist use

```
fix(observability): wire CrashLoopDetector into supervision tree

Adds sliding-window velocity gate over `errors` PubSub topic; alerts
fire when ≥10 crashes of same {module, reason_prefix} within 60s.

[TEAM:NARROW_CASE] build-lock
The PERF gate could not scan because sibling agent's `mix deps.compile`
held the build lock at commit time. Verified manually via `time mix
phx.server` showing 240ms steady-state. Re-running the gate post-merge
will pass cleanly.

Refs #1638
```

```
chore(format): apply mix format to crash_loop_detector.ex

Whitespace-only diff arising from concurrent agent's auto-format pass
that didn't land before this commit was prepared.

[TEAM:NARROW_CASE] concurrent-agent-whitespace

Refs #1638
```

### Banned whitelist patterns

```
[TEAM:NARROW_CASE] TODO will fix in next sprint   # banned: contains TODO + temporal hand-wave
[TEAM:NARROW_CASE] urgent                         # too short (<10 chars + no enum match)
[TEAM:NARROW_CASE] performance issue              # not from documented enum
[TEAM:NARROW_CASE] (no reason)                    # blank — hook rejects
```

## Implementation Patterns

### Check before commit

```bash
# Pre-flight: validate doctrine compliance before staging
mix check.doctrines --pillar team
mix check.doctrines --all  # comprehensive 21-pillar sweep

# If gate fails: diagnose the failing pillar
mix check.doctrines --pillar perf --verbose
# (Identify root cause, fix it, re-run)

# Only when narrow case is genuine:
git commit -m "$(cat <<'EOF'
fix(scope): description

Body explaining the fix.

[TEAM:NARROW_CASE] build-lock
Detailed reason why a narrow-case bypass is required.

Refs #NNNN
EOF
)"
```

### Apply narrow-case bypass via commit message tag

```bash
# Tag MUST be in commit body, not subject line
git commit -m "$(cat <<'EOF'
fix(observability): wire CrashLoopDetector

Body description.

[TEAM:NARROW_CASE] build-lock
Sibling agent held build lock; PERF gate could not scan. Re-run on
merge will pass.

Refs #1638
EOF
)"

# Hook 46 reads commit message via $GIT_AUTHOR_DATE-aware lookup,
# detects the tag, validates reason is from enum, allows commit.
```

### Escalate when stuck (don't bypass — ask)

```
# In chat, prefer:
"I'm hitting a PERF gate failure on `decision_landing_live.ex`. The
violation is pre-existing (blocking I/O in mount). I'd rather fix it
than bypass — looking at it now. ETA 15 min."

# Over:
"PERF gate is blocking my unrelated logger fix. Setting
SKIP_PERFORMANCE_CHECK=1 to ship."

# The first message preserves doctrine integrity. The second erodes it.
```

### Skill-level integration (`/commit`, `/deploy`)

Both `.claude/skills/commit/SKILL.md` and `.claude/skills/deploy/SKILL.md`
include a Step-6 reminder:

```
## Step 6: TEAM doctrine enforcement (P0 BLOCKING)

Before completing the commit/deploy:
- If a quality gate failed, FIRST attempt to fix the root cause.
- Bypass mechanisms (SKIP_*, --no-verify) are FORBIDDEN unless commit
  body contains `[TEAM:NARROW_CASE] <reason from enum>`.
- "We are the team" — pre-existing debt is YOUR debt when the gate
  trips on YOUR commit.
- See `.aiad/policies/team-no-bypass-doctrine.policy.md`.
```

## Enforcement Mechanisms (3 layers)

### 1. Pre-commit hook (BLOCKING)

`.githooks/pre-commit.d/46-team-no-bypass-check`

Greps the commit message and current shell environment for banned
bypass patterns. Specifically:

1. Reads `$GIT_INDEX_FILE` and active `MERGE_MSG`/`COMMIT_EDITMSG`.
2. Checks if any `SKIP_*` env var is set in the parent shell exporting
   to the git invocation.
3. If yes, scans the commit message body for `[TEAM:NARROW_CASE]
   <reason>` from the enum.
4. If reason is missing, malformed, or not from enum, exits non-zero
   with a copy-pasteable fix template.
5. If reason is valid, logs the bypass to `.trinity-hooks.log` with
   timestamp, author, reason, and exits 0.
6. Universal `--no-verify` block runs in hook 01 (already present);
   hook 46 is the secondary check focused on env vars and commit msg
   tags.

**Bypass-the-bypass-check** is itself FORBIDDEN: there is no escape
hatch from hook 46. If hook 46 is failing legitimately, fix the issue
or open a chat ESCALATE-issue.

### 2. CI module — `mix check.doctrines --pillar team`

`apps/prismatic/lib/mix/tasks/check/doctrines/team.ex`

Implements:

1. Scan recent commits (last 50) for `[TEAM:NARROW_CASE]` tags.
2. Validate each tag's reason against the documented enum.
3. Flag clusters of ≥3 consecutive same-reason tags (indicates
   systemic issue, not narrow case — should be a tracked GitLab
   issue, not a per-commit bypass).
4. Cross-reference with `.trinity-hooks.log` to confirm the pre-commit
   hook fired and was satisfied (audit trail integrity).
5. Exit non-zero if any violation found in CI; exit 0 with summary in
   advisory mode locally.

```bash
# Local advisory
mix check.doctrines --pillar team
# Output: 12 narrow-case bypasses in last 50 commits — 0 violations.

# CI strict
CI=true mix check.doctrines --pillar team
# Exits 1 on any violation; pipeline fails.
```

### 3. Skill integration — `/commit` and `/deploy` skills

`.claude/skills/commit/SKILL.md` Step 6 (and parallel `.claude/skills/deploy/SKILL.md`)
includes the TEAM-doctrine reminder. When the skill detects:

- A failed quality gate, AND
- An attempt to set `SKIP_*` env var or pass `--no-verify`

it interrupts and prompts:

```
[TEAM] Quality gate failed: <pillar> on <file>:<line>.

Fix the root cause (preferred) or document narrow case in commit body
with `[TEAM:NARROW_CASE] <reason from enum>`.

Enum: build-lock | concurrent-agent-whitespace | infrastructure-flake
    | dev-reloader-noise | release-tag-only

Continue with fix? [Y/n]
```

This shifts the default from "easy bypass" to "easy fix".

## Violation Response Levels

| Level | Trigger | Response |
|-------|---------|----------|
| **L1 BLOCK** | Pre-commit hook 46 detects `SKIP_*` env w/o `[TEAM:NARROW_CASE]` tag | Commit refused; user must fix root cause or add documented tag |
| **L2 BLOCK** | CI `mix check.doctrines --pillar team` detects bypass in authored commit | PR cannot merge; pipeline failure |
| **L3 BLOCK** | `--no-verify` flag detected in any pre-commit context | Universal block via hook 01; commit refused |
| **L4 ADVISORY** | Reviewer notices undocumented narrow-case tag (reason too vague) | Comment requesting documentation expansion; merge can proceed if reason is enum-valid |
| **L5 ADVISORY** | Cluster of ≥3 same-reason `[TEAM:NARROW_CASE]` tags in 50 commits | Open GitLab issue: pattern indicates systemic issue, not narrow case |
| **L6 SYSTEMIC** | Multiple authors bypassing same gate over a week | Architecture review — gate may be miscalibrated; revisit budget or fix infrastructure |

## Doctrine Anchors (CLAUDE.md, pillar list)

Add **TEAM** to the universal doctrine pillar chain:

```
Before:
3NL + NMND + NWB + FLLM + M5M + NCLB + TACH + ZERO + PERF + SEAL +
DEPS + DOCS + OTEL + GITL + KNOW + RDME + NLLB + HYGIENE + CZE + BURL + CDUP

After:
3NL + NMND + NWB + FLLM + M5M + NCLB + TACH + ZERO + PERF + SEAL +
DEPS + DOCS + OTEL + GITL + KNOW + RDME + NLLB + HYGIENE + CZE + BURL + CDUP + TEAM
```

**Pillar count update**: 21 → 22.

**Pre-commit BLOCKING (now 9 pillars)**: ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME/**TEAM**.

(BURL and CDUP also block but operate on narrower file scopes; TEAM is
universal across all commits.)

**Quick-Reference table addition**:

| Pillar | Full Name | Pre-commit | CI |
|--------|-----------|------------|-----|
| TEAM | Team Doctrine — No Bypass | ✅ BLOCK | ✅ |

**CLAUDE.md statistics line update**:
```
**Doktrína**: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE+BURL+CDUP+TEAM** — 22 pilířů vynucování.
```

## Historical Context (Memory Bridge)

**User-memory entry**:
`~/.claude/projects/-Users-korczis-dev-prismatic-platform/memory/feedback_team_no_bypass.md`
(created 2026-05-08, capturing the exact session in which the doctrine
originated).

**Session reference**:
`~/.claude/projects/-Users-korczis-dev-prismatic-platform/memory/2026-05-08-landing-mount-blocking-io.md`
documents the precedent fix: agent diagnosed and fixed pre-existing
landing-mount blocking-I/O instead of bypassing PERF gate. This is the
**canonical TEAM workflow precedent**.

**Verbatim user directive that established the doctrine**:

> "you are banned from bypassing by doctrines! fix even transient
> errors, others people errors, Doctrine 'TEAM' - we are the team, so
> we always fix even other peoples doctrine violations, we fix their
> shit when required (ie. /commit and friends) this has to be enforced"

This directive elevates the implicit cultural norm to an explicit
P0 BLOCKING doctrine, with hook + CI + skill enforcement as listed
above.

## Related Pillars

- **NMND** (No Mercy, No Doubts) — TEAM is the operational dual:
  NMND bans placeholder code, TEAM bans placeholder bypasses.
- **ZERO** (Zero Error Runtime) — TEAM ensures the ZERO gate stays
  effective by preventing systematic bypass.
- **SEAL** (Security Enforcement Absolute Lock) — TEAM ensures the
  SEAL gate stays effective by preventing systematic bypass.
- **PERF** (Performance Engineering Runtime Fence) — TEAM ensures
  the PERF gate stays effective by preventing systematic bypass.
- **GITL** (GitLab Integration & Traceability) — TEAM enforces that
  every `GITL:EXEMPT` carries a tracker reference, closing a parallel
  loophole.
- **CZE** (Czech-Language Excellence) — TEAM enforces that `[skip-cze]`
  appears only with documented narrow-case reason, closing the same
  loophole at the language layer.

## See Also

- `.aiad/policies/page-load-performance.policy.md` — the PERF gate this
  doctrine protects from erosion.
- `.aiad/policies/cze-czech-language-excellence.policy.md` — example of
  a pillar that has its own bypass tag (`[skip-cze]`) with documented
  narrow-case requirement; TEAM extends this pattern universally.
- `.aiad/policies/burl-base-url-hygiene.policy.md` — sibling pillar
  with same enforcement architecture (pre-commit hook + CI + scoped
  whitelist annotation).
- `.aiad/policies/cdup-component-duplication-prevention.policy.md` —
  sibling pillar with whitelist annotation (`# CDUP_OK: <reason>`)
  precedent.
- `apps/prismatic/lib/mix/tasks/performance/check.ex:68-71` — canonical
  budget-raise precedent (DD routes 5000ms with TODO + GitLab #1508).
- `.githooks/pre-commit.d/01-no-verify-universal-block` — universal
  `--no-verify` block (existing); TEAM hook 46 layers env-var checks
  and commit-msg tag validation on top.
- `.trinity-hooks.log` — audit trail for TEAM bypass events.

---

*Pillar #22 TEAM — codifying the implicit team-ownership norm:
"we fix everyone's tech debt when a gate trips on our commit". The
gate stays sharp because no one bypasses without documented narrow
case. P0 BLOCKING enforcement; pre-commit hook 46 + CI module +
skill integration.*
