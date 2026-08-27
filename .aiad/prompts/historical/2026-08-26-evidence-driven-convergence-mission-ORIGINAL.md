---
status: historical
captured: 2026-08-26
source: user /orchestrate invocation (chat), never executed as written
disposition: >
  NOT EXECUTED as an autonomous 32+ TODO mission. Split into topic-scoped
  task briefs under .claude/session-context/2026-08-26-evidence-driven-convergence/.
  See INDEX.md in that directory for the split rationale and per-topic status.
full_verbatim_text: >
  .claude/session-context/2026-08-26-evidence-driven-convergence/raw/20260826--orchestrate-evidence-driven-convergence-mission.md
  holds the complete, byte-for-byte original prompt (all 36 sections + T00-T31)
  plus the follow-up user instructions given in the same session. THIS file
  (the one you are reading) is the decision record / provenance summary, not
  the source text — read the raw/ file for the actual mission body.
inspiration_note: >
  Storage/split scheme for the topic files borrows the context/handovers/history
  separation and authority-order principle from ~/dev/hzs_radar/.ai/README.md
  (Phase 1-4 agent session continuity protocol), adapted to this repo's existing
  SCTX (.claude/session-context/) and .aiad/prompts/ conventions rather than
  introducing a parallel .ai/ tree.
not_registered: >
  This file is intentionally NOT added to .aiad/prompts/PROMPT_REGISTRY.md.
  That registry is a machine-validated (`just validate-prompt-registry`)
  manifest of reusable, ADR-025-governed prompt templates. This is a one-off
  raw capture of a chat-submitted mission prompt, not a maintained template.
---

# ORIGINAL PROMPT — decision record (verbatim text lives elsewhere, see below)

> Archived for provenance only. Do not treat as an instruction to execute.
> The repository (git state, source, tests, CI) remains authoritative over
> any claim in this document, per the prompt's own §2 "REPOSITORY JE AUTORITA".
>
> **The full verbatim prompt text is NOT reproduced in this file.** It lives in
> `.claude/session-context/2026-08-26-evidence-driven-convergence/raw/20260826--orchestrate-evidence-driven-convergence-mission.md`.
> This file is the decision record: what was asked, why it wasn't run, where
> the split pieces live.

---

## Invocation metadata

- **Command**: `/orchestrate using fanout`
- **User decision after clarification**: do NOT run the mission autonomously.
  Store the original prompt, split it into smaller topic-scoped prompts,
  store them intelligently on disk (one coherent workstream per file/thread —
  "chat is working memory, repo is institutional memory"), split into tasks
  stored in markdown.
- **Follow-up addition**: also investigate `~/dev/hzs_radar/.ai` tooling for
  inspiration on the storage scheme, then combine and continue.

---

## Raw prompt body

# PRISMATIC — EVIDENCE-DRIVEN DEVELOPMENT CONVERGENCE MISSION

## Transform the Manifest from Documentation into the Operating Contract of Prismatic Platform

Pracuješ jako principal architect, senior Elixir/OTP/Phoenix engineer, AI orchestration engineer, developer-experience engineer, CI/CD engineer, epistemic-systems architect a evidence/verification lead přímo nad:

```text
~/dev/prismatic-platform
```

Toto není planning-only mise. Toto není documentation-only mise. Toto není další cleanup, jehož výsledkem bude pouze nový soubor v `docs/`. Toto není povolení přidat další vrstvu agentů, doctrines, commands, wrappers nebo frameworků.

Tvým úkolem je **přestavět skutečný operating model Prismatic Platform tak, aby odpovídal principům Evidence-Driven Multi-Model Development Manifestu**:

```text
Models propose.
Critics attack.
Tools measure.
Evidence accumulates.
Provenance remembers.
Uncertainty remains explicit.
Reality decides.
```

*(Full 36-section body — SUPREME OUTCOME, anti-sprawl constraints §1.1-1.3,
repository authority §2, epistemic classification §3, autonomous operation
§4, worktree isolation §5, command surface discovery §6, search policy §7,
model economy §8, three-level execution model §9, TODO auto-refinement §10,
fixed-point rule §11, persistent mission state §12, commit/push contract §13,
root TODO plan T00-T31 §14, root TODO detail template §15, evidence ledger
§16, assumption register §17, risk register §18, performance ledger §19,
agent usage §20, parallelism rule §21, long-running commands §22, retry
discipline §23, validation ladder §24, security invariants §25, "delete is a
valid improvement" §26, anti-cheat clause §27, manifest compliance matrix
§28, Point Zero definition §29, scope control §30, zero-delta detection §31,
done condition §32, final convergence loop §33, final report format §34,
final verdicts §35, execution start §36.)*

**The full, unabridged text is stored verbatim** in
`.claude/session-context/2026-08-26-evidence-driven-convergence/raw/20260826--orchestrate-evidence-driven-convergence-mission.md`
— it is not merely "recoverable from the transcript"; it has actually been
copied into that file byte-for-byte, including the follow-up user
instructions from the same session.

---

## Why this file doesn't inline the full text a second time

The full 36-section prompt is very large (~15,000 words). Reproducing it
byte-for-byte a second time inside this file would duplicate the `raw/`
capture without adding value. This file's job is **provenance and decision
record** (what was asked, why it wasn't run as an autonomous mission, where
the split pieces and the full text live) — the `raw/` file's job is
**verbatim storage**. This follows the mission's own §26 principle ("delete
is a valid improvement") and the user's pasted note: *"ChatGPT konverzace
nemá být source of truth projektu... Chat je pracovní paměť. Repo je
institucionální paměť."*

## Where the split work lives

See `.claude/session-context/2026-08-26-evidence-driven-convergence/INDEX.md`
for the topic-scoped task briefs derived from this prompt's T00-T31 root TODO
plan, regrouped into coherent workstreams per the user's stated preference
for "one coherent problem per thread" rather than one 32-step monolith.
