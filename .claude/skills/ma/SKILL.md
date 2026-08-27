---
name: ma
description: M&A deal workflow hub — create and track deals, run due-diligence analysis, generate reports, check status. Use for /ma subcommands (create, analyze, start-dd, report, dashboard, status, enforce).
argument-hint: [create|analyze|start-dd|report|dashboard|status|enforce] [deal-id] [args]
allowed-tools: Agent, Read, Write, Edit, Bash, Grep, Glob, WebFetch
---

# /ma — M&A Deal Workflow Hub

Jeden vstupní bod pro celý životní cyklus M&A dealu — od vytvoření přes due diligence a reporting
až po enforcement. Deleguje na existující infrastrukturu (`PrismaticPresales.MA.*` moduly), nepřidává
novou vrstvu. Revenue-bearing doména: reálná M&A intelligence nad českým/EU trhem.

## Subcommand Routing

Parsuj `$ARGS`. Bez subcommandu default na `status`.

| Input | Action |
|-------|--------|
| `/ma create <target> [value] [rationale]` | Run **CREATE** |
| `/ma analyze <deal-id> [scope]` | Run **ANALYZE** |
| `/ma start-dd <deal-id> [--workstreams ...]` | Run **START-DD** |
| `/ma report <deal-id> [type] [--format]` | Run **REPORT** |
| `/ma dashboard [deal-id]` | Run **DASHBOARD** |
| `/ma status [deal-id]` (default) | Run **STATUS** |
| `/ma enforce <action>` | Run **ENFORCE** |

---

## CREATE

Vytvoř deal přes `PrismaticPresales.MA.Deal.new/1` (`apps/prismatic_presales/lib/prismatic_presales/ma/deal.ex`).
Required: `deal_id`, `code_name`, `target_company`, `status`. Optional: `acquirer`, `deal_value`,
`deal_type`, `strategic_rationale`, `expected_synergies`, `closing_date`, `industry`, `geography`,
`lead_advisor`, `confidentiality_level`, `risk_level`, `team_members`.

**Deal lifecycle states** (`@deal_statuses`, canonical — the only states the schema accepts):
`:screening → :preliminary → :comprehensive → :closing → :integration → :completed`

**Deal types**: `:acquisition | :merger | :joint_venture | :divestiture | :strategic_partnership`
**Confidentiality**: `:public | :confidential | :highly_confidential | :top_secret`

Deal ID auto-generates (`deal_ma_YYYY_###` convention). `progress_percentage` (0-100) and `risk_level`
(`:low|:medium|:high|:very_high`) track independently of status.

---

## ANALYZE

Comprehensive due-diligence analysis across financial/technical/market/risk/integration domains.
Choose engagement depth by scope:

| Scope | Depth | Deliverable |
|-------|-------|-------------|
| `quick` | High-level screening across all domains | Executive briefing (5-10 pages) |
| `standard` | 3-year financial history + valuation range, stack/security posture, market sizing | Report (30-50 pages) |
| `full` (default) | + QoE, DCF/multiples/precedent, technical debt, TAM/SAM/SOM, legal review | Full DD package (100+ pages) |
| `strategic` | + 100-day integration plan, scenario modeling (best/base/downside) | Strategic package (150+ pages) |

**Risk scoring** — `PrismaticPresales.MA.RiskEngine.calculate_deal_risk/1` scores six categories
(`:financial | :operational | :market | :technology | :regulatory | :integration`), each rated
`:low | :medium | :high | :critical`, and returns `top_risks` + `mitigation_recommendations`.

**Valuation** — `PrismaticPresales.MA.ValuationEngine.perform_valuation/2` runs three methodologies
in parallel and consolidates them: DCF (5-year projection, terminal growth, risk-free rate + market
risk premium), comparable-multiples, and precedent-transaction analysis.

---

## START-DD

Kick off parallel due-diligence workstreams for a deal already in `:preliminary` or later:

| Workstream | Focus | Deliverable |
|------------|-------|-------------|
| Financial | SEC/OR filings, DCF, comparable-company valuation, QoE | Valuation range |
| Technical | Stack, architecture, security posture (Shodan), IP, integration complexity | Integration roadmap |
| Market | TAM/SAM/SOM, Porter's Five Forces, customer segmentation, pricing power | Growth opportunities |
| Risk | Cross-domain risk identification, probability × impact, mitigation | Risk register |
| Legal | Corporate structure, material contracts, litigation, compliance | Legal review |

Default: all 5 workstreams in parallel with weekly sync points; sequential mode available for
resource-constrained deals.

---

## REPORT

Generate deal reports from consolidated workstream findings. Storage:
`data/presales/ma/deals/{deal-id}/06-reporting/`. Formats: Markdown (default, git-diffable),
PDF (board distribution), HTML (interactive LiveView).

| Type | Audience | Length |
|------|----------|--------|
| `executive` | Board / CEO / Investment Committee | 5-10 pages |
| `financial` | CFO / investment team | 30-40 pages |
| `technical` | CTO / engineering / security | 20-30 pages |
| `market` | CMO / product / business development | 20-25 pages |
| `risk` | CEO / CFO / board risk committee | 15-20 pages |
| `integration` | Integration team / HR / IT / operations | 25-35 pages |
| `comprehensive` | Full deal package, all sections + appendices | 100+ pages |

Executive report structure: deal overview → key findings (top 10) → valuation summary (DCF /
multiples / precedent / weighted average) → risk matrix by category × severity → go/no-go
recommendation with explicit conditions.

---

## DASHBOARD

Real-time deal monitoring: portfolio view (all deals, funnel by phase, resource utilization) and
deal-specific view (workstream completion %, valuation range, risk heatmap, Gantt-style milestone
timeline). Designed as a Phoenix LiveView surface backed by `PubSub` deal-update subscriptions; not
currently registered in `apps/prismatic_web/lib/prismatic_web/router.ex` — treat dashboard routes
as a planned surface, not a live URL, until confirmed in the router.

---

## STATUS

Quick per-deal status: phase, overall progress bar, per-workstream completion + on-track/at-risk/
blocked flag, milestone timeline, critical-path blockers, risk-count summary
(`Critical N / High N / Medium N / Low N`). Detail levels: summary (default) / `--detailed` /
`--full --export` (writes Markdown snapshot into the deal directory).

---

## ENFORCE

Platform-level M&A governance, not per-deal analysis:

- **detect** — score free-text context for M&A intent (acquisition/merger/target keywords); above
  threshold, recommend `/ma create` + routing.
- **route** — assign the deal to specialist agents (see below) by workstream.
- **activate** — turn on the deal-lifecycle and due-diligence workflows for a deal.
- **validate** — score deliverable completeness per domain against a weighted rubric: Financial 30%,
  Technology 25%, Market 20%, Risk 15%, Integration 10%; flag missing required elements per domain.
- **setup** — one-time platform bootstrap (directories, external registry integrations, templates).

---

## Related Agents & Docs

- `.aiad/agents/ma-deal-manager.agent.md`, `ma-financial-analyst.agent.md`, `ma-tech-assessor.agent.md`,
  `ma-market-analyst.agent.md`, `ma-risk-assessor.agent.md`, `ma-integration-planner.agent.md`,
  `ma-dd-analyst.agent.md`
- `.claude/workflows/ma-deal-lifecycle-workflow.md`, `.claude/workflows/ma-due-diligence-workflow.md`
- `.aiad/policies/ma-enforcement.md`
- `apps/prismatic_presales/lib/prismatic_presales/ma/` — `Deal`, `RiskEngine`, `ValuationEngine`
- `/dd-run` — for entity-level Czech-registry due diligence feeding into a deal's financial/legal
  workstreams (ARES, ISIR, obchodní rejstřík, court records)

## Rules

- This skill is a ROUTER over `PrismaticPresales.MA.*`. Do not reimplement engine logic here.
- Deal status must be one of the six canonical `@deal_statuses` values — do not invent phases.
- For entity/company OSINT (as opposed to internal deal tracking), delegate to `/dd-run`.
- Keep output concise: users want a deal summary, not the full report inline.
