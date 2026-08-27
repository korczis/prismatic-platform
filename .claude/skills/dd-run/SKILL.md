---
name: dd-run
description: Due-diligence execution hub — case management, fast Czech-registry OSINT reports, and the 13-wave pre-LOI investigation methodology. Use for /dd-run subcommands (case, generate, investigate, risk-score).
argument-hint: "<entity>" [--type=company|person] [--case=ID] [--ico=ICO] [--generate|--investigate]
allowed-tools: Agent, Bash, Grep, Glob, Read, Edit, Write, WebFetch
version: 2.0.0
category: intelligence
---

# /dd-run — Due Diligence Execution Hub

Jeden vstupní bod pro spuštění due diligence: rychlé case management (`prismatic_dd` app), rychlý
Czech-registry report (< 90s) a plný pre-LOI 13-wave case (hodiny místo dnů). Reálná, revenue-bearing
doména nad ARES, ISIR, obchodním rejstříkem a soudními záznamy.

## Subcommand Routing

| Input | Action |
|-------|--------|
| `/dd-run "<entity>" --type=company\|person` | Run **CASE** (create/resume in `prismatic_dd`) |
| `/dd-run --generate --subject "<name>"` or `--ico <ICO>` | Run **GENERATE** (fast Czech report) |
| `/dd-run --investigate "<target>" [ico=] [thesis=] [investor=]` | Run **INVESTIGATE** (13-wave pre-LOI) |
| `/dd-run --case=ID --report` | Generate report for an existing case |
| `/dd-run "<entity>" --risk-score` | Run risk scoring only |

**Which one?** GENERATE for a fast screening report from Czech public registries. INVESTIGATE for a
full pre-LOI case that must produce a board/lawyer-ready decision package. CASE for ad-hoc case
tracking in the `prismatic_dd` LiveView UI. Never use INVESTIGATE for post-signing integration DD or
for natural persons — use `/person-investigate` for the latter.

---

## GENERATE — fast Czech OSINT report

Automated report generation, < 90s target, via `mix prismatic.dd.generate`.

```bash
mix prismatic.dd.generate --subject "ORLEN Česká republika a.s."
mix prismatic.dd.generate --ico 27082440 --out ./client_reports
```

**Real module chain** (`apps/prismatic/lib/mix/tasks/prismatic.dd.generate.ex`):
`Mix.Tasks.Prismatic.Dd.Generate` → `Prismatic.MA.EntityResolver` (name fuzzy-match or direct IČO) →
`Prismatic.MA.DataCollector` (parallel `Task.async` fan-out, 60s timeout) over
`Prismatic.OSINT.CzechLegal.Clients.{CommercialRegister, ISIR, CourtCases, Executors}` →
`Prismatic.MA.Reports.{ReportGenerator, PDFGenerator}`.

**Output**: `reports/YYYY-MM-DD-company-name/{report.md, report.json, report.pdf, run.log,
sources/*.json}`. Report sections: executive summary → corporate overview → legal & compliance
(insolvency/court/enforcement) → risk assessment (0-100 composite) → data-source status → conclusion.

### Known gap — do not silently treat a failed source as clean

`Prismatic.MA.DataCollector.extract_ok/2` (same file, ~L182) defaults a failed fetch to `[]`:
```elixir
defp extract_ok({:ok, data}, _default), do: data
defp extract_ok({:error, _}, default), do: default   # same shape as "confirmed 0 records"
```
The report's **Data Sources** table correctly shows `❌ Failed (<reason>)` per source
(`ReportGenerator.source_status/1`), but the narrative Legal & Compliance section reads the
collapsed `[]` list for insolvencies/cases/enforcement — indistinguishable there from a genuine
zero-hit registry query. **Rule**: before treating any DD finding as "no insolvencies / no court
cases / no enforcement", check the Data Sources table. If that source shows `❌ Failed`, the correct
status is UNKNOWN, not clean — re-run or flag for manual registry lookup before signing off.

---

## INVESTIGATE — 13-wave pre-LOI case

Bootstrap a complete pre-LOI Czech M&A case: ARES + Sbírka listin + 13-wave OSINT + decision memo +
distribution bundle, in minutes instead of hours. Canonical reference run:
`.claude/dd-cases/2026-04-29-REDACTED/` (94 files, walk-away cap evolution 50→32→30→20→17 M Kč).

`$ARGS`: `"<target name>" [ico=] [thesis=] [investor=] [audience=board,lawyer,tech,partner]`

### Wave structure (13 waves, 4 parallel streams each via the Agent tool)

Waves run sequentially — each wave's synthesis feeds the next. Parallelism is *within* a wave
(streams), never *across* waves.

| Wave | Streams | Focus | Key output |
|------|---------|-------|------------|
| 1 | A-D | Web recon, ARES/OR registry, market context, founder OSINT | `WAVE-1-OSINT.md` |
| 2 | E-H | Sbírka listin scrape+OCR → `financials.json`, IP audit, valuation scenarios | `WAVE-2-DEEP.md` |
| 3 | I-L | UBO mapping, founder triangulation, related-party probe | `WAVE-3-DEEP.md` + `STREAM-K.md` |
| 4 | M-Q | Tech-core assessment, smoking-gun partner cross-checks | `WAVE-4-DEEP.md` |
| 5 | R-X | Shareholder profiles, one-pager, reference-call scripts | `WAVE-5-DEEP.md` |
| 6 | Y-AB | Thesis falsification, formal risk register, project plan | `WAVE-6-DEEP.md` + `RISK-REGISTER.md` |
| 7 | AG-AJ | Decision memo, slide deck, backup targets, synthesis | `DECISION-MEMO.md` |
| 8 | — | Red-team / adversarial scenario analysis | `RED-TEAM.md` |
| 9 | — | DCF/NPV worksheet, risk-register finalization | `FINANCIAL-MODEL.md` |
| 10 | — | Runbook, timeline, Q&A matrix, pre-LOI scoring rubric | `RUNBOOK.md`, `PRE-LOI-SCORING.md` |
| 11 | — | Mix-task persistence + monthly Sbírka-listin watch cron | `WATCH-SETUP.md` |
| 12 | — | Offline markdown viewer + static export | `viewer.html`, `data.js` |
| 13 | — | PDF/PPTX/iCal + 5 audience-filtered distribution ZIPs | `MANIFEST.md` |

Standalone stream K (legal/regulatory: NIS2/CER, GDPR, Registr smluv, insolvence) runs alongside
Wave 3+. Optional stream Z (zoning/cadastre) for targets with physical assets.

### Decision gates

| Gate | Entry | PASS | FAIL |
|------|-------|------|------|
| G0 | Target name | IČO valid, not in insolvency | WALK (10 min sunk cost) |
| G1 | Waves 1-7 done, `PRE-LOI-SCORING.md` filled | Score ≥18/30 (60%) | <12/30 WALK; 12-17 WAIT 6-12mo |
| G2 | 5 reference calls done | ≥3/5 confirm, 0 strong negatives | ≥1 strong negative → re-evaluate |
| G3 | CEO probe answered ≤7 days | Consistent with filings/references | Evasive → downgrade |
| G4 | G0-G3 PASS, lawyer review | Term sheet signed with covenants | No covenants → STOP |
| G5 | Formal DD complete | SPA signed | Undisclosed liability ≥10% EV → walk |

G1 has hard walk-away triggers that override the aggregate score (refused shareholder meeting,
refused change-of-control waiver, undisclosed insolvency history) — a hard trigger is WALK regardless
of score.

**Walk-away cap** evolves per wave, never reverts upward without documented rationale in
`SYNTHESIS.md`; a smoking gun or bombshell finding forces a 20-50% downward revision; the cap freezes
at Wave 6/9 (NWB doctrine — no silent rewrite after that).

### Doctrine enforced

CZE (CZ headlines/comms, EN identifiers/paths/commit prefixes) · evidence-and-completion (no
placeholders, no TODO/FIXME in `apps/prismatic_dd/lib/`) · NWB (case extends, never overwrites —
cap history stays chronological) · NCLB (every claim traces to a source: ARES URL, spis. zn., stream
reference — check via `mix nclb.validate`) · TACH (persistence mix task needs a regression test) ·
GDPR (personal data only from public registries; PII redacted or isolated to the internal-only ZIP).

### Anti-patterns

Never: parallelize across waves (only within) · skip Sbírka listin even when ARES looks clean · issue
an LOI before ≥3 reference calls · state a thesis claim without a traceable source · ship a
distribution ZIP without the per-audience filter · amend `MANIFEST.md` after Wave 13 closure (add
`MANIFEST-v2.md` instead) · bypass the 8 blocking pillars with `--no-verify`.

### Output location

`.claude/dd-cases/YYYY-MM-DD-<target-slug>/` — committed as a permanent record (not gitignored).
Full document manifest, tooling stack (Playwright/Tesseract/pandoc/marp-cli), and skeleton tree: see
`.claude/dd-cases/2026-04-29-REDACTED/DD-PLAN.md` and `MANIFEST.md` for the canonical worked
example before first invocation.

---

## CASE — case management (prismatic_dd)

```bash
/dd-run "Acme Corp s.r.o." --type=company     # new company DD
/dd-run "Jan Novak" --type=person             # new person DD
/dd-run --list                                # active cases
/dd-run --case=DD-2026-001                    # resume
/dd-run --case=DD-2026-001 --report           # generate report
```

| Entity type | Sources | Key checks |
|---|---|---|
| Company | Business registry, financial statements, sanctions | Ownership, UBO, financial health |
| Person | Public records, professional profiles, media | Background, associations, sanctions |

| Depth | Duration | Sources |
|---|---|---|
| Quick | 5 min | Registry + sanctions |
| Standard | 30 min | + financial + media |
| Deep | 2+ hrs | + network + historical |

**Risk categories** scored: financial (credit/bankruptcy/sanctions), legal (litigation/regulatory),
reputation (media/public records), operational (continuity/key-person), compliance (AML/KYC).

**Key paths**: `apps/prismatic_dd/` · cases `apps/prismatic_dd/priv/data/cases/` · entities
`apps/prismatic_dd/priv/data/entities/` · graph `apps/prismatic_dd/priv/data/graph.json` · schemas
`apps/prismatic_dd/lib/prismatic_dd/schemas/` · web UI `/dd/cases` (LiveView).

---

## Rules

- Absence of a record is not a clean record. Any adapter/query failure MUST surface as
  UNKNOWN/N-D in the report, never silently merged with a confirmed-empty result — see the GENERATE
  known-gap note above; apply the same discipline in CASE and INVESTIGATE findings.
- GENERATE and CASE are for screening/tracking. INVESTIGATE is for pre-LOI decision packages —
  do not shortcut its reference-call and gate requirements to save time.
- This skill delegates to `apps/prismatic_dd` and `apps/prismatic` mix tasks; do not reimplement
  registry-fetch logic here.
