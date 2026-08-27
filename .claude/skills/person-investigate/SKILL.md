---
name: person-investigate
description: Due-diligence investigation of a named individual against Czech public registries (ARES, Justice.cz, ISIR, ČÚZK) - identity confidence, business network, legal history, CER risk scoring. Use for KYC/AML checks on people; use investigate for companies/domains/emails.
argument-hint: '"<Full Name>" <birth_year> [--depth=basic|standard|comprehensive] [--format=text|json|pdf]'
allowed-tools: Agent, Bash, Read, Write, Edit, Grep
version: 2.0.0
category: intelligence
---

## Person Investigation (Czech Registries)

Runs a due-diligence investigation for a named individual against Czech public registries and
produces a compliance-ready report with identity confidence, business network, legal history,
and a CER-compliant risk classification.

This wraps the real `mix investigate.person` task
(`apps/prismatic/lib/mix/tasks/investigate/person.ex`), which calls
`Prismatic.Investigations.PersonInvestigation.investigate/3`
(`apps/prismatic/lib/prismatic/investigations/person_investigation.ex`).

## Usage

```bash
mix investigate.person "Jan Novák" 1985
mix investigate.person "Jan Novák" 1985 --depth comprehensive --legal-history --business-network
mix investigate.person "Jan Novák" 1985 --format pdf --output client_report.pdf
mix investigate.person "Jan Novák" 1985 --format json --output investigation.json
```

| Option | Default | Description |
|--------|---------|--------------|
| `--depth` | `standard` | `basic` \| `standard` \| `comprehensive` |
| `--legal-history` | `true` | Include court, insolvency, enforcement records |
| `--business-network` | `true` | Include associated companies and roles |
| `--property-records` | `false` | Include ČÚZK cadastral ownership |
| `--max-companies` | `50` | Cap on companies analyzed |
| `--timeout` | `30000` | Timeout in ms |
| `--format` | `text` | `text` \| `json` \| `pdf` |

Birth year must be in `1900..2020` - it is used for identity disambiguation, not just display.

## Data Sources

| Source | Provides |
|--------|----------|
| **ARES** | Administrative Register of Economic Subjects - roles, addresses, registration dates |
| **Justice.cz / Commercial Register** | Company filings, court-registered ownership |
| **ISIR** | Insolvency proceedings |
| **ČÚZK** | Cadastral / property ownership (opt-in via `--property-records`) |
| **Enforcement Registry** | Executive/enforcement proceedings |

Typical duration: 5-15s standard, 15-30s comprehensive. Registry API rate limits are handled
with automatic retry inside `PersonInvestigation` - do not add an outer retry loop around the
mix task.

## The Two Rules That Matter

1. **A registry that fails to respond is `unreachable`, not `0 records`.** If ARES times out
   while Justice.cz succeeds, the report must say "ARES: unreachable, Justice.cz: 0 records" -
   collapsing both into "clean" is the single most dangerous failure mode here, because a
   compliance reviewer reading "0 legal records" has no way to tell a real clean screen from a
   registry outage.
2. **Every fact in the output report carries its source registry, retrieval timestamp, and the
   investigation's confidence score.** Two entries in `report.companies` sourced from the same
   ARES record are one data point, not two - do not let a report imply corroboration that
   provenance doesn't support.

## Output

`report` (from `PersonInvestigation.investigate/3`) contains `person` (identity + confidence),
`companies`, `legal_history`, `risk_assessment` (level + compliance_status), and
`investigation_metadata` (investigation_id, data_points_found, queries_executed). Text rendering
goes through `Prismatic.Investigations.PersonReportTemplate.generate_report/1`.

Risk levels map to recommendations: `minimal`/`low` -> approve, `medium` -> manual review,
`high`/`critical` -> restrict or reject with escalation. These thresholds are compliance
decisions, not tuning knobs - do not loosen them to make a report look cleaner.

## Related Skills

- `/investigate` - Companies, domains, emails, IPs (this skill is people-only)
- `/perimeter-ops` - External attack surface, not personal due diligence

## Key Paths

- **Mix task**: `apps/prismatic/lib/mix/tasks/investigate/person.ex`
- **Investigation module**: `apps/prismatic/lib/prismatic/investigations/person_investigation.ex`
- **Report template**: `apps/prismatic/lib/prismatic/investigations/`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
