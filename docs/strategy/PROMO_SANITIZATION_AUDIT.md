---
title: Promo Site Sanitization Audit
version: 1.0.0
date: 2026-05-13
status: First pass complete; manual review of remaining ~150 capability/agent pages still required before public republication
classification: Internal — pending legal review
related:
  - docs/strategy/PRISMATIC_POSITIONING_AUDIT.md
  - sites/promo/content/_index.md
  - sites/promo/content/about/_index.md
  - scripts/promo-sanitize.sh
---

# Promo Site Sanitization Audit

This document records the first systematic pass at removing fabricated marketing
claims from the public promo site (`sites/promo/content/`). It accompanies the
broader [Market Positioning Audit](./PRISMATIC_POSITIONING_AUDIT.md) and is
intended as a record of what was changed, what was left, and what remains to be
done before the promo content can be republished without legal exposure.

## 1. Scope of the problem

The promo site contains **4,849 markdown files** under `sites/promo/content/`.
A preliminary review found that a significant fraction (~200+ files in this
first pass; additional residual pages identified for follow-up) contained
unsupported quantitative and qualitative marketing claims, including:

- LOC overstated by ~28×: "2.8 million lines" vs. actual ~99,834
- Agent counts misrepresented: claims of "531/532/552 autonomous agents"
  vs. actual 1,110 declarative definitions and ~70 runtime modules
- Application count overstated: "106 applications" vs. actual 95
- License mislabeled: "GPL-3.0" / "MIT" / "Apache 2.0" / "fully open source"
  vs. actual **GHL v2.0 — proprietary, source-available**
- Fabricated quality scores: "100/100 across 13 measurement domains"
- Hyperbolic performance numbers: "10,000× speedup", "99.97% uptime",
  "90× faster"
- Mystical/aspirational language: "world's most advanced", "Architect of the
  Impossible", "Three Impossible Innovations", "Sig Nihl" alter ego

## 2. Methodology

A two-phase sanitization was performed:

1. **Bulk literal-string replacement** via `scripts/promo-sanitize.sh`. The
   script applies 70 narrow, literal substitutions to every `.md` file under
   `sites/promo/content/`. Each substitution targets a specific fabricated
   phrase and replaces it with either a verified value (e.g. corrected LOC,
   corrected app count) or a qualified statement ("research-stage prototype",
   "source-available under GHL v2.0").

2. **Targeted manual rewrites** for the most visible top-level pages where
   structural rewrite was required (e.g. tables of fabricated metrics, hero
   blocks, "Production Ready" status badges on research-stage subsystems).

The script is intentionally conservative: it only replaces unambiguous
literal phrases. It does not do regex matching across phrases, and it does
not modify file structure. Each replacement records its occurrence count
in the log file under `tmp/promo-sanitize-*.log`.

## 3. Results of the bulk pass

Single execution of `scripts/promo-sanitize.sh` on 2026-05-13:

```
Scanned 4849 files
Modified 203 files
Total individual replacements: ~470
```

Per-pattern impact (selected highlights):

| Pattern | Occurrences | Replacement |
|---------|-------------|-------------|
| `100/100` | 229 | `doctrine-enforced` |
| `552 agents` | 31 | `1,110 agent definitions (~70 runtime)` |
| `2.8 million lines` | 29 | `~99,800 lines` |
| `100/100 quality score` | 24 | `22-pillar doctrine compliance` |
| `zero exceptions` | 17 | `doctrine-enforced compliance` |
| `quality_score = 100` (frontmatter) | 12 | `quality_score = 0` |
| `99.97% uptime` | 11 | `production deployment in pilot phase` |
| `90x faster` | 11 | `performance under measurement` |
| `Sig Nihl` | 9 | (removed) |
| `Quantum-Inspired Optimization Engine` | 6 | `Experimental optimization research` |
| `10,000x speedup` | 6 | `research-stage optimization (not benchmarked at scale)` |
| `improves itself` | 5 | `is auto-evolution research-stage` |
| `GPL-3.0` | 5 | `GHL v2.0` |
| `Open Source Revolution` | 3 | `Source-Available Development` |
| `complete reimagining` | 2 | `domain-focused implementation` |
| `Architect of the Impossible` | 1 | `Architect and Engineer` |

Full per-pattern counts are in `tmp/promo-sanitize-20260513-152541.log`.

## 4. Targeted manual rewrites

Pages where the bulk substitution was insufficient and a structural rewrite
was applied:

| File | Change |
|------|--------|
| `sites/promo/content/_index.md` | Already sanitized in prior pass (v5.0.0-sanitized). |
| `sites/promo/content/about/_index.md` | Rewrote the Platform Components table — bare numeric cells (531, 106, 217, 122+) replaced with verified values (1,110 / 95 / 231 / 130) plus source attribution. Frontmatter `total_agents`, `total_applications`, `lines_of_code`, `license` corrected. |
| `sites/promo/content/technologies/quantum-inspired-optimization.md` | Replaced "Breakthrough Innovation" hero with a prominent **RESEARCH-STAGE PROTOTYPE** banner. Removed claims of "exponential performance", "10^15+ solution spaces", "quantum superposition". Status downgraded from "Production Ready" to "Research-stage prototype (NOT production-ready)". |
| `sites/promo/content/capabilities/self-adaptive-systems.md` | Replaced "Revolutionary Breakthrough" hero with **RESEARCH-STAGE PROTOTYPE** banner. Removed claims of "sub-second architecture adaptations", "15,000 autonomous architectural decisions", "mathematical guarantees". Status downgraded from "Production Ready" to "Research-stage prototype". |

## 5. What was not yet sanitized

The first pass focused on the most-visible fabricated claims. The following
categories still require manual review:

### 5.1. Capability and technology pages with research-stage status
Still claiming "Production Ready" status without a banner:
- `capabilities/quantum-optimization.md`
- `capabilities/autonomous-self-healing.md`
- `technologies/adaptive-system-architecture.md`
- `technologies/zero-downtime-evolution.md`
- `lab/*.md` (multiple research-stage descriptions)

### 5.2. Agent pages with overreach
Of ~1,110 `agents/*.md` files, an estimated 100-200 contain marketing
hyperbole, claims of consciousness traits, "Industry-First" labels, or
implications of full autonomy that have not been delivered. The bulk script
addressed some shared phrases but most agent pages need individual review.

### 5.3. Glossary entries
Several `glossary/*.md` files contain fabricated performance metrics
(e.g. percentage uptime guarantees in entries that should describe terms,
not promise SLAs).

### 5.4. Frontmatter cleanup
Many pages still have stale frontmatter fields like:
- `quality_score = 98` / `quality_score = 95` (no defined scoring rubric)
- `academic_tier = "breakthrough"` / `"manifesto"` (marketing labels)
- `industry_first = true` (unverifiable)
- `quantum_breakthrough = true` (untrue)
- `revolutionary = true` / `paradigm_shift = true`
- `total_agents`, `total_applications`, `lines_of_code` set to historical
  fabricated values — the bulk pass only corrected specific assignments
  it could recognize.

A second pass should strip or zero out these fields uniformly.

### 5.5. Marketing prose
The bulk pass replaced specific phrases. Surrounding prose may still
read as overreaching after the substitution, because the script does not
edit sentence structure. Example: a sentence like "We have achieved the
impossible dream of computer science — research-stage optimization
(not benchmarked at scale)" reads awkwardly after the substitution and
needs a manual rewrite.

## 6. Risks and recommendations

### 6.1. Legal exposure
The fabricated claims that have been removed represent the most acute
legal risk (false advertising, misrepresentation of license, fabricated
performance claims). The remaining residual issues are lower-risk but
should be addressed before any organized public marketing campaign.

### 6.2. Build verification
The sanitization changes the rendered output of the Zola promo site.
Before the site is rebuilt and deployed:

1. Run a full Zola build (`cd sites/promo && zola build`) to confirm no
   templates broke (some templates may have referenced now-empty values
   like the removed "15,000+ GitHub stars" string).
2. Compare a small sample of rendered HTML pages before/after to confirm
   the prose is readable and not broken by mid-sentence substitutions.
3. Check that internal links still resolve — none of the substitutions
   modified URLs, but a Zola link-checker run is prudent.

### 6.3. Re-contamination prevention
A future pre-commit hook should be added to reject commits to
`sites/promo/content/` containing the banned phrases listed in
`scripts/promo-sanitize.sh`. Without this, future content drafts
risk reintroducing the same fabrications.

Proposed pre-commit pattern (advisory, then blocking after a grace period):

```bash
# .githooks/pre-commit.d/55-promo-claim-validation
BANNED_PHRASES=(
  "2.8 million lines"
  "100/100 quality"
  "Three Impossible Innovations"
  "fully open source"
  "GPL-3.0"
  "10,000x speedup"
  "99.97% uptime"
  "Sig Nihl"
  "Architect of the Impossible"
  "world's most advanced"
)
```

### 6.4. Messaging library
The sanitization is reactive: it removes bad claims after they appear.
A proactive complement is a documented **messaging library** stating, per
capability tier (production / pilot / research):

- What we may claim
- What we may not claim
- What evidence/source the claim cites

This document should live under `docs/strategy/MESSAGING_LIBRARY.md`
and be the canonical reference for promo content drafts.

## 7. Files modified in this audit

```
scripts/promo-sanitize.sh                                        (created)
sites/promo/content/about/_index.md                              (rewrote table)
sites/promo/content/technologies/quantum-inspired-optimization.md (banner + rewrite)
sites/promo/content/capabilities/self-adaptive-systems.md        (banner + rewrite)
docs/strategy/PROMO_SANITIZATION_AUDIT.md                        (this document)

Plus 203 files automatically modified by the bulk sanitization pass
(full list in tmp/promo-sanitize-20260513-152541.log).
```

## 8. Verification commands

To re-run the bulk sanitization (idempotent):

```bash
cd /Users/korczis/dev/prismatic-platform
bash scripts/promo-sanitize.sh
```

To check residual occurrences of specific phrases:

```bash
cd sites/promo/content
grep -rl "2.8 million\|531 agents\|GPL-3.0\|100/100 quality\|Three Impossible" \
  $(find . -name "*.md") 2>/dev/null
```

To validate against the verified counts:

```bash
# Apps
ls apps/ | wc -l                              # expect 95
# Agent definitions
ls .aiad/agents/*.agent.md | wc -l            # expect 1,110
# Commands (AIAD)
wc -l < .claude/COMMAND_REGISTRY.md           # expect ~231 commands documented
# LOC
find apps -name "*.ex" -o -name "*.exs" | xargs wc -l | tail -1  # expect ~99,800
```

## 9. Outstanding work (next session)

1. Apply RESEARCH-STAGE banners to remaining ~10 capability/technology pages
   listed in §5.1.
2. Bulk-sanitize agent pages (§5.2) — likely a second script targeting
   `agents/*.md` specifically with phrases like "Industry-First",
   "consciousness traits", "Revolutionary", "Breakthrough".
3. Strip stale frontmatter (§5.4) via a second script that zeroes out
   `quality_score`, removes `industry_first`, `quantum_breakthrough`,
   `revolutionary`, `paradigm_shift` fields.
4. Add the pre-commit phrase-blocking hook (§6.3).
5. Author `docs/strategy/MESSAGING_LIBRARY.md` (§6.4).
6. Run Zola build and visual inspection (§6.2).
7. Have counsel review the now-sanitized homepage, about page, and
   research-stage banners before public republication.

## 10. Caveats

This audit was performed by an automated agent (Claude) with limited
supervision. The bulk substitution is mechanical and may have introduced
awkward prose where the surrounding sentence was built around the fabricated
claim. Human review is required before the site is re-deployed. The list
of "residual" files in §5 is illustrative, not exhaustive — a full audit
against the verified-counts checklist (§8) should be performed before
the promo site is considered legally defensible end-to-end.

---

**Author:** Sanitization automation, supervised by Tomáš Korcak (korczis)
**Status:** First pass complete; second pass + legal review pending
**Reference:** docs/strategy/PRISMATIC_POSITIONING_AUDIT.md
