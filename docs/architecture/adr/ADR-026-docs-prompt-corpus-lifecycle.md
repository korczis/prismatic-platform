# ADR-026: docs/prompts Corpus Lifecycle

> 🇨🇿 **Shrnutí**: Rozhodnutí o životním cyklu korpusu `docs/prompts/**` (66 souborů, 33 skeleton
> adresářů z bulk importu 2025-09-30). Verdikt: **hybrid E+C** — extrakce unikátních znalostí do
> governed archivu `docs/archive/prompts/` a smazání 63 redundantních šablonových souborů;
> `docs/prompts/**` přestává být aktivním povrchem. Vynucuje
> `scripts/validate-docs-prompt-corpus.sh` (`just validate-docs-prompt-corpus`).

- **Status**: Accepted
- **Date**: 2026-07-19
- **Phase**: prompt-system Phase 02B (`docs/reports/prompt-system/phase-02b/`)
- **Evidence**: phase-02b reports 00-06 (manifest, provenance verified, duplication ≈99 %,
  zero non-generic consumers, 20/33 aspirational runtime alignment, knowledge extraction)

## Decisions (mission §13 points 1-18)

1. **`docs/prompts/**` ceases to be an active repository surface.** After this phase the path must
   not exist (the validator fails if it reappears without governance).
2. **A document prompt corpus** is a set of documentation-layer prompt/spec artifacts with declared
   lifecycle metadata. The imported skeleton corpus never met that bar (no owner, no consumer, no
   maintained content) and is dispositioned, not grandfathered.
3. **Classification of this corpus**: historical import (verified provenance: bulk commit
   `a98472df48`, 2025-09-30, likely from prismatic-legacy) — neither source, nor generated output of
   any in-repo generator, nor active specification.
4. **Allowed artifact types going forward**: none under `docs/prompts/` (surface retired). Executable
   prompt artifacts belong exclusively to the **ADR-025 AIAD contract** (`.aiad/prompts/*.prompt.md`
   + manifest). Historical prompt documents belong under `docs/archive/prompts/`.
5. **README+PROMPT.txt pairing is retired** — the pairing was scaffold symmetry, not information
   (63/66 files carried zero unique content).
6-8. **Ownership/status/consumers**: archive artifacts carry a required header block
   (`Status: HISTORICAL`, provenance commit, "no current implementation" disclaimer). Active
   ownership/consumer declarations are not applicable — nothing remains ACTIVE.
9. **Generator identification**: N/A — verified that no generator exists or ever existed; none is
   created (mission §19: absence of a generator is not a defect when generated output is unnecessary).
10. **Stale checklists**: naked `[ ]` items are forbidden in governed active documents; the archived
    copies keep their original text but the archive index explicitly voids checklist semantics
    ("inert historical claims, not status"). The validator blocks naked checkboxes outside the
    archive.
11. **Lifecycle states**: `ACTIVE | SPECIFICATION | HISTORICAL | DEPRECATED | GENERATED | ARCHIVED`.
    This corpus: 3 artifacts → `HISTORICAL` (archived), 1 template copy → `HISTORICAL`, 63 files →
    deleted (knowledge routed). No ambiguous states (DONE/READY/COMPLETE) are permitted.
12. **Archived when**: an artifact has historical/archaeological value but no consumer and no owner.
13. **Deleted when**: content is template duplication with unique blocks routed to an explicit
    destination and no consumer/reference impact (deletion ledger mandatory).
14. **Links/indexes**: `.claude/KNOWLEDGE_INDEX.md` contains zero corpus entries (verified — no
    update needed); `mix check.doctrines.nllb` remains the link gate for `docs/**`; archive files are
    self-contained (no relative links out) to stay NLLB-clean.
15. **New artifacts enter** only via: (a) ADR-025 for executable prompts, or (b) `docs/archive/prompts/`
    with the required historical header for archival additions. Anything else fails validation.
16. **Duplicate skeleton prevention**: the validator fails on any `PROMPT.txt` outside the archive
    and on any README/PROMPT pair pattern under `docs/prompts/`.
17. **Blocking validation**: `scripts/validate-docs-prompt-corpus.sh` (read-only; wired as
    `just validate-docs-prompt-corpus`; hook/CI integration deferred until run-time measured — see
    §25 of the mission; currently MANUAL+just).
18. **Out of scope**: runtime prompt systems (Phase 03), `.claude/prompts/` disposition (owner
    decision, still deferred), `apps/**` READMEs, docs/ root-level report pile.

## Options evaluated (mission §14)

| Criterion (weight) | A retain-active | B consolidate-to-domain-docs | **C archive** | D regenerate | **E delete-after-extraction** |
|---|---|---|---|---|---|
| Unique knowledge preservation (3) | 3 | 3 | 3 | 1 | 3 (via C for unique blocks) |
| Operator clarity (3) | 1 | 2 | 3 | 1 | 3 |
| Maintenance burden (2) | 0 | 1 | 3 | 0 | 3 |
| Consumer compatibility (2) | 3 | 2 | 3 | 3 | 3 (no consumers) |
| Provenance quality (1) | 1 | 2 | 3 | 0 | 3 |
| Drift risk (2) | 0 | 1 | 3 | 1 | 3 |
| Search/index noise (2) | 0 | 2 | 3 | 0 | 3 |
| Validation simplicity (2) | 1 | 1 | 3 | 0 | 3 |
| Runtime truth alignment (3) | 0 | 1 | 3 | 0 | 3 |
| Migration blast radius (2) | 3 | 1 | 3 | 2 | 3 |
| **Weighted total (max 66)** | **26** | **35** | **66** | **17** | **65** |

- **A rejected**: 20/33 domains aspirational, no owners, no consumers — "active specification" would
  be fiction requiring 33 owners for modules that don't exist.
- **B rejected as primary**: the unique content is design-intent for a never-built system; promoting
  it into current architecture docs would launder aspiration into documentation of reality. (B is
  used micro-scale: the one-liner domain map lives in the archive index, available for future
  domain-doc authors.)
- **D rejected**: no generator ever existed; no consumer needs generated output; creating one would
  violate mission §19.
- **DECISION: hybrid C+E** — archive the 4 knowledge-bearing artifacts (3 authored READMEs + 1
  canonical template) + a provenance-rich index; delete the 63 redundant instances with a full
  deletion ledger.

## Consequences

- `docs/archive/prompts/` becomes the corpus's sole footprint: `README.md` (index: provenance,
  disclaimer, 33-domain one-liner map, runtime-alignment snapshot), `PROMPT-TEMPLATE.txt`
  (canonical template, historical header), `agent-README.md`, `kernel-README.md`,
  `kernel-protocol-README.md` (verbatim, historical headers).
- 315 naked checkboxes leave the active documentation surface; retrieval noise drops by 63
  near-duplicate documents in every `docs/**` walker (docs.index, docs.validate, DuckDB knowledge
  import, link checker, release archive).
- Rollback: single revert of the batch-2 commit restores the corpus verbatim (documentation-only).
