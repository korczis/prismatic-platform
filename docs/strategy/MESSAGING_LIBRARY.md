---
title: Prismatic Messaging Library
version: 1.1.0
date: 2026-05-14
status: Living document
classification: Internal — promo content drafting reference
related:
  - docs/strategy/PROMO_SANITIZATION_AUDIT.md
  - scripts/promo-sanitize.sh
  - .githooks/pre-commit.d/55-promo-claim-validation
---

# Prismatic Messaging Library

Canonical reference for what may be claimed about Prismatic Platform in
public-facing copy (promo site, READMEs, conference abstracts, social media,
AIAD agent definitions). Proactive complement to the reactive sanitization
script and pre-commit hook: tells you what to write, not just what to avoid.

> **Rule of thumb**: if a claim isn't in this library, it shouldn't go to
> the promo site without explicit review. Add new claims here first; then
> use them in copy.

## 1. Capability tiers

Every claim is tagged with one of four maturity tiers. The tier governs
what may be said about it.

| Tier | Meaning | What you may claim |
|------|---------|--------------------|
| **Production** | Deployed, exercised, supported. Real users have used the feature. | Concrete capability statements. Verifiable counts. Documented limitations. |
| **Pilot** | Built, partially deployed, used in 1–3 specific engagements. | Capability statements scoped to the engagement. Reference the pilot context. |
| **Research-stage** | Implemented as prototype or in research branches. No production use. | Only as a research direction, with explicit "not delivered" caveat. |
| **Aspirational** | Roadmap. No code yet, or only sketches. | Only in roadmap sections clearly labelled as such. Not in capability copy. |

If a feature spans tiers, describe each component at its own tier — do not
average up.

## 2. Verified counts (re-verify before each public publication)

| Metric | Value | Verification |
|--------|-------|--------------|
| Umbrella applications | **95** | `ls apps/ \| wc -l` |
| Agent definition files | **1,110** | `ls .aiad/agents/*.agent.md \| wc -l` |
| Runtime agent modules | **~70** | Documented in `apps/prismatic_agents/lib/` |
| AIAD commands (mix + slash) | **231** | `.claude/COMMAND_REGISTRY.md` |
| OSINT adapters total | **130** | `find apps/prismatic_osint_sources -name "*_adapter.ex" \| wc -l` |
| Czech OSINT adapters | **40** | Subset of above, under `czech/` |
| Global OSINT adapters | **86** | Subset of above, under `global/` |
| Sanctions adapters | **3** | Subset of above |
| Lines of Elixir | **~99,800** | `find apps -name '*.ex' -o -name '*.exs' \| xargs wc -l` |
| Test files | **6,457** | `find . -name "*_test.exs" \| wc -l` |
| Doctrine pillars (CI-enforced) | **17** | `mix check.doctrines` |
| Doctrine pillars (pre-commit blocking) | **8** | per `mix.exs:481` |
| Doctrine pillars (total documented) | **22** | including 3NL and CZE |

**Do not** publish numbers that aren't in this table without first
re-running the verification command and updating the table.

## 3. Approved claims by domain

### 3.1 OSINT & due diligence

✅ **May say**:
- "Integrates 130 OSINT adapter modules including 40 Czech government
  registries (ARES, justice.cz, ISIR, ČÚZK, ČTÚ, ÚOHS, ERÚ, SÚKL, CEDR,
  datové schránky)."
- "Compresses manual due-diligence work across Czech sources with
  auditable risk reports."
- "Verified pilot engagement: REDACTED s.r.o. case via
  `mix prismatic_dd.persist_REDACTED_case`."
- "Risk scoring is deterministic and produces full evidence trails."

❌ **May not say**:
- "Largest OSINT toolkit ever built" — unverified comparative claim.
- "157 adapters" — wrong count.
- "All Czech sources" — there are sources not yet integrated.
- "Real-time intelligence" — most adapters are pull-based with caching.

### 3.2 Compliance frameworks

✅ **May say**:
- "Implements compliance assessment for NIS2, ZKB, and ZKB 264/2025 via
  framework definitions, evidence extraction, and control matching."
- "Compliance modules: 35 modules with 51 tests in
  `apps/prismatic_compliance/`."

❌ **May not say**:
- "Certified for NIS2 / ZKB compliance" — no certification authority.
- "Replaces a compliance auditor" — the platform supports auditors.
- "Guaranteed regulatory compliance" — customer's responsibility.

### 3.3 Agent orchestration

✅ **May say**:
- "1,110 AIAD agent definition files specify autonomous workflows
  declaratively. Approximately 70 are instantiated as GenServer-based
  runtime modules; the remainder describe planned or research-stage
  workflows."
- "Four-strategy orchestration: parallel, sequential, competitive,
  consensus."
- "GenServer-based lifecycle with ETS registry and telemetry."

❌ **May not say**:
- "1,110 autonomous agents" — most are definition files.
- "Fully autonomous platform" — agents require explicit invocation.
- "AI consciousness" / "consciousness traits" — anthropomorphic.
- "COSMIC++" / "MAXIMUM INTELLIGENCE" — classification tier inflation.

### 3.4 Performance & reliability

✅ **May say**:
- "Performance budgets enforced at pre-commit (page load <250ms,
  server render <100ms, LiveView mount <150ms) via the PERF pillar."
- "22-pillar doctrine framework with 8 pre-commit blocking pillars and
  17 CI-enforced pillars."

❌ **May not say**:
- "99.97% uptime" — no SLA published.
- "10,000× speedup" / "90× faster" / "exponential performance".
- "Production-grade" without qualifying which subsystem.
- "Zero downtime" — there is no such guarantee.

### 3.5 Quality & verification

✅ **May say**:
- "22-pillar doctrine framework enforced via pre-commit hooks and CI
  (`mix check.doctrines`)."
- "Pre-commit hooks reject commits violating any blocking pillar."

❌ **May not say**:
- "100/100 quality score" — no such metric.
- "Zero defects" — defects exist.
- "Mathematically proven correct" — no formal proofs delivered.

### 3.6 License & openness

✅ **May say**:
- "Licensed under GHL v2.0 — proprietary; source-available.
  ALL RIGHTS RESERVED to Tomáš Korcak (korczis)."
- "Source is published for transparency, audit, and authorized use."

❌ **May not say**:
- "Open source" / "fully open source" — the GHL is source-available.
- "GPL-3.0 licensed" / "MIT licensed" — wrong license.
- "Community-governed" — single-author + AI-orchestrated.

### 3.7 Research-stage subsystems

The following are **research stage** and must always be described as
such:

- **NABLA epistemic framework** — research on belief-graph consistency.
- **Trinity Gate verification** — triple-redundant fact-checking prototype.
- **SEADF (Self-Evolving Architecture Decision Framework)** — research.
- **Quantum-inspired optimization** — classical algorithms; no quantum
  hardware; no quantum advantage claimed.
- **Color-team adversarial agents** — research-stage.
- **Auto-evolution / self-modifying supervision** — research direction.

When mentioning these, lead with the **RESEARCH-STAGE PROTOTYPE** banner:

```markdown
> ⚠️ **RESEARCH-STAGE PROTOTYPE** — This page describes experimental
> work, not a delivered production capability. No benchmarks published.
> Production purchase decisions should not depend on this subsystem.
```

## 4. Tone & style guidelines

### Lead with verifiable specifics

✅ "40 Czech government registry adapters with circuit-breaker
protection and rate limiting."

❌ "Industry-leading OSINT coverage across all Czech sources."

### Quantify only with sources

✅ "~99,800 lines of Elixir (verified via `find apps -name '*.ex'
-o -name '*.exs' | xargs wc -l`)."

❌ "~99,800 lines" with no verification command.

### Name limitations explicitly

✅ "Production runtime; current deployed agent count is small. Most
agent definitions describe planned workflows."

❌ "Production-ready with 1,110 agents."

### Czech-first for human-facing copy

✅ "Prismatic Platform integruje 40 českých registrů..."
(lead with Czech, follow with English for technical terms).

(Per CZE doctrine pillar #19, in P0 paths the lead language is Czech
with English reserved for code identifiers and technical idioms.)

## 5. Drafting workflow

When drafting public-facing copy:

1. **Identify each claim** — break the draft into atomic claims.
2. **Match against this library** — find each claim in §3.
3. **If unmatched** — find a sourced replacement, or add the claim
   here (with verification) before publishing.
4. **Run the sanitization script** — `bash scripts/promo-sanitize.sh`
   catches phrases already known to be problematic.
5. **Commit** — the pre-commit hook (`55-promo-claim-validation`)
   checks against banned phrases.
6. **Review** — a human reviewer should validate any new claim
   category against the source of truth (the codebase).

## 6. Updating this library

- Add new approved claims as features ship and are verified.
- Demote claims to "may not say" when a feature is removed or proven
  unverifiable.
- Re-verify the counts in §2 quarterly, or before any major public
  publication.

## 7. References

- [Promo Sanitization Audit](./PROMO_SANITIZATION_AUDIT.md)
- [Sanitization script](../../scripts/promo-sanitize.sh)
- [Pre-commit hook](../../.githooks/pre-commit.d/55-promo-claim-validation)

---

**Author:** Tomáš Korcak (korczis), with sanitization automation
**Status:** Living document; update before each public publication
**License:** GHL v2.0
