---
name: cer
description: Czech Critical Entity Resilience (CER/NIS2, Law 266/2025 Sb.) compliance hub — supplier vetting, employee screening, and regulatory report generation. Load when user asks about CER, NIS2, critical-infrastructure vetting, or a company/employee screening for a Czech regulated operator.
argument-hint: "[vet|screen|report] <ICO-or-name> [options]"
allowed-tools: Agent, WebFetch, Read, Write, Edit, Bash, Grep, Glob
---

# /cer — Critical Entity Resilience Compliance Hub

Jednotný vstupní bod pro CER/NIS2 compliance operace pro provozovatele kritické infrastruktury dle
zákona č. 266/2025 Sb. (CER) a zákona č. 264/2025 Sb. (NIS2). Nahrazuje samostatné příkazy
`cer-vet`, `cer-screen`, `cer-report` — ty jsou archivované, tento hub je jejich jediný vstupní bod.

## Subcommand Routing

Parsuj `$ARGS`. Bez subcommand → zobraz usage a delegace na `mix cer.list`.

| Input | Action |
|-------|--------|
| `/cer vet <ICO>` | Run **VET** below |
| `/cer screen <name>` | Run **SCREEN** below |
| `/cer report <ICO>` | Run **REPORT** below |

---

## VET — Supplier vetting

Prověření dodavatele/protistrany dle zákona 266/2025 Sb. §18.

- Vstup: IČO, volitelně `--depth standard|comprehensive`, `--include-subsidiaries`, `--output md|json`
- Zdroje registrů: ARES, Obchodní rejstřík, ISIR, soudní spisy
- Implementace: `PrismaticCer.vet_supplier/2` (`apps/prismatic_cer/lib/prismatic_cer/vetting.ex`)
  nebo `mix cer.vet`

```bash
mix cer.vet 12345678 --depth comprehensive --output json
```

```bash
# přímý command
/cer vet 12345678 --depth comprehensive --include-subsidiaries
```

Agenti: primární `cer-dd-analyst`, podpora
`osint-investigator` (`.aiad/agents/cer-dd-analyst.agent.md`,
`.aiad/agents/osint-investigator.agent.md`).

---

## SCREEN — Employee screening

Prověření zaměstnance/kandidáta pro CER compliance dle zákona 266/2025 Sb.

- Vstup: jméno, volitelně `--birth-date`, `--position`, `--access-level`, `--email`, `--ico`,
  `--output` (nebo `--file employees.csv` pro batch)
- Zdroje registrů: ISIR, soudní spisy, exekuce, ARES, OSINT
- Implementace: `PrismaticCer.screen_employee/1` (`apps/prismatic_cer/lib/prismatic_cer/screening.ex`)
  nebo `mix cer.screen`

```bash
mix cer.screen "Jan Novak" --birth-date 1985-03-15 --output json
```

```bash
/cer screen Jan Novak --access-level critical --email jan@company.cz
```

Agenti: primární `dd-analyst`, koordinátor `cer-dd-analyst`
(`.aiad/agents/dd-analyst.agent.md`).

---

## REPORT — Compliance report generation

Generování CER/NIS2 reportů z nasbíraných screening/vetting/monitoring dat.

- Vstup: IČO, volitelně `--type`, `--format html|pdf|json`, `--period-start`, `--period-end`, `--output`
- Typy reportu: `cer_annual` (výroční report dle §22), `nis2_incident` (incident report dle §16),
  `due_diligence`, `employee_screening`, `risk_assessment`, `monitoring_summary`
- Implementace: `PrismaticCer.ReportBuilder` (`apps/prismatic_cer/lib/prismatic_cer/report_builder.ex`)
  nebo `mix cer.report`

```bash
mix cer.report 12345678 --type cer_annual --format pdf --output annual_2025.pdf
```

```bash
/cer report 12345678 --type nis2_incident --period-start 2025-11-15
```

Agenti: `dd-analyst` pro regulatorní posouzení a doložení zjištění, `osint-investigator` pro
prověření dodavatele nebo osoby proti rejstříkům. Oba jsou v `.claude/agents/`.

---

## API surface

Všechny tři operace mají REST ekvivalent přes
`apps/prismatic_web/lib/prismatic_web/controllers/api/cer_controller.ex`:

```bash
curl -X POST https://api.prismatic.cz/api/cer/vet -H "X-API-Key: cer_prod_xxx" \
  -H "Content-Type: application/json" -d '{"ico": "12345678", "depth": "comprehensive"}'
```

## Rules

- Tento skill je ROUTER — deleguje na `PrismaticCer` moduly (`apps/prismatic_cer/README.md`),
  `mix cer.*` tasky a compliance agenty. Nepřidávej novou enforcement logiku zde.
- Výstupy vet/screen jsou vstupem do reportu — nespouštěj `report` bez předchozích dat, pokud
  cíl nemá žádnou existující case/screening historii; v takovém případě to report explicitně uveď.
- Nikdy nevymýšlej zdrojová data z registrů (ARES/ISIR/soudy) — pokud dotaz na zdroj selže,
  report to musí označit jako chybějící údaj, ne dopočítat/odhadnout.
