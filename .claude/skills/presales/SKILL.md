---
name: presales
description: Presales workflow hub — routes to research/analyze/assess/price/propose/case-management for a sales opportunity. Load when user types /presales or asks to score, research, price, or propose for a prospect/opportunity.
argument-hint: "[research|analyze|assess|price|propose|case] <target> [options]"
allowed-tools: Agent, WebFetch, Read, Write, Edit, Bash, Grep, Glob
---

# /presales — Presales Workflow Hub

Jednotný vstupní bod pro presales pipeline: od počátečního researche přes technické posouzení,
cenotvorbu až po finální nabídku. Nahrazuje samostatné příkazy `presales-analyze`,
`presales-assess`, `presales-case`, `presales-price`, `presales-propose`, `presales-research` —
ty jsou archivované, tento hub je jejich jediný vstupní bod.

## Subcommand Routing

Parsuj `$ARGS`. Bez subcommand → default `case list`.

| Input | Action |
|-------|--------|
| `/presales` | Run **CASE list** below |
| `/presales research <target>` | Run **RESEARCH** below |
| `/presales analyze <input-source>` | Run **ANALYZE** below |
| `/presales assess <opportunity>` | Run **ASSESS** below |
| `/presales price <opportunity>` | Run **PRICE** below |
| `/presales propose <opportunity>` | Run **PROPOSE** below |
| `/presales case <action>` | Run **CASE** below |

Všechna data se ukládají do `data/presales/cases/YYYY/QX/{case-slug}/` (viz `apps/prismatic_presales/README.md` pro adresářovou strukturu) přes `PrismaticPresales.CaseManager`.

---

## RESEARCH

Konkurenční a tržní rešerše pro daný target/opportunity.

- Vstup: název firmy nebo opportunity, volitelně `--competitors "A,B,C"`, `--depth full|quick`
- Implementace: `PrismaticPresales.research_competitors/2` (deleguje na
  `PrismaticPresales.Engines.CompetitiveIntelligence`)
- Výstup: seznam konkurentů, SWOT per konkurent, positioning matrix, differentiation strategy

```bash
/presales research "Fintech Portal Project"
/presales research "CRM Project" --competitors "Accenture,Deloitte"
```

---

## ANALYZE

Počáteční analýza příležitosti — extrakce požadavků a opportunity score.

- Vstup: text, cesta k souboru (PDF/DOCX/TXT/MD) nebo URL; volitelně `--depth full|quick`, `--case <id>`
- Implementace: `PrismaticPresales.score_opportunity/1` + `PrismaticPresales.analyze/2`
- Výstup: opportunity score 0-100, extrahované požadavky, technical fit, red flags, next steps

```bash
/presales analyze "Client wants a modern web portal with real-time features..."
/presales analyze ./inputs/rfp-document.pdf --depth quick
```

### Scoring methodology

| Feature | Weight |
|---------|--------|
| Tech Fit | 30% |
| Domain Experience | 25% |
| Revenue Potential | 20% |
| Strategic Value | 15% |
| Win Probability | 10% |

| Score | Recommendation |
|-------|-----------------|
| 80-100 | STRONG PURSUE |
| 65-79 | PURSUE |
| 50-64 | CONDITIONAL |
| 0-49 | PASS |

**Nikdy nevymýšlej konkrétní hodnoty technology-fit scoring, ARR, nebo tržní čísla u konkrétního
zákazníka — pokud je nemáš potvrzené z reálného zdroje (case dokument, RFP, veřejný rejstřík),
report to musí explicitně označit jako nedostupné, ne dopočítat.**

---

## ASSESS

Technické posouzení příležitosti — fit, komplexita, zdroje.

- Vstup: opportunity/case ID, volitelně `--focus architecture,technology,complexity,resources,risks`
- Výstup: technical fit score, complexity score, architecture recommendation, resource estimate, risk matrix

```bash
/presales assess "Enterprise Integration Project"
/presales assess "Legacy Migration" --focus architecture,risks
```

---

## PRICE

Cenová strategie a ROI modelování.

- Vstup: opportunity/case ID, volitelně `--model t&m|fixed|value|hybrid`, `--margin standard|premium|competitive`
- Implementace: `PrismaticPresales.generate_pricing/2` (deleguje na `PrismaticPresales.PricingEngine`)
- Výstup: cost breakdown, pricing options, margin analysis, competitive comparison, client ROI, negotiation guidelines

```bash
/presales price "Enterprise CRM" --model fixed --margin premium
```

---

## PROPOSE

Generování klientsky připravených dokumentů.

- Vstup: opportunity/case ID, volitelně `--type proposal|summary|technical|deck|email`, `--tone formal|conversational`
- Výstup: kompletní proposal, executive summary, technical approach, timeline, investment, next steps

```bash
/presales propose "Enterprise CRM"
/presales propose "Web Portal" --type summary
```

---

## CASE

Správa case struktury: create/list/status/update/close/archive.

- Implementace: `PrismaticPresales.create_case/2`, `list_cases/1`, `case_status/1`
- Struktura case adresáře: `01-inputs/ 02-analysis/ 03-research/ 04-pricing/ 05-proposals/ 06-communications/ 07-contracts/ 08-outcome/`

```bash
/presales case create "Fintech Portal" --client "Tech Corp" --industry fintech
/presales case list --status active
/presales case status fintech-portal
/presales case close fintech-portal --outcome won --value 150000
```

---

## Rules

- Tento skill je ROUTER — deleguje na `PrismaticPresales` moduly a agenty
  (`.aiad/agents/dd-analyst.agent.md`, `.aiad/agents/presales-osint-investigator.agent.md`).
- Nevymýšlej konkrétní čísla (ARR, valuace, reference zákazníků) — pokud zdroj neexistuje, report to
  musí uvést jako chybějící evidenci, nikoli odhad prezentovaný jako fakt.
- Každý case žije pod `data/presales/cases/`; investigation reporty pod `data/presales/investigations/`.
