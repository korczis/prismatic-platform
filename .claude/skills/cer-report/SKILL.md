---
name: cer-report
description: Generate CER/NIS2 compliance reports for Czech critical infrastructure operators per Law 266/2025
---

# CER Compliance Report

Generate CER/NIS2 compliance reports for Czech critical infrastructure operators per Law 266/2025
Sb. and Law 264/2025 Sb.

## Arguments

- `$ARGUMENTS` - Company ICO and optional flags (--type, --format, --period-start, --period-end,
  --output)

## Execution

When executing this command:

1. **Parse Arguments**: Extract ICO and report parameters
1. **Gather Data**: Aggregate screening/vetting/monitoring data
1. **Generate Report**: Use `PrismaticCer.generate_report/3` or `mix cer.report`
1. **Export**: Save to specified format (HTML, PDF, JSON)

## Report Types

- `cer_annual` - Annual CER compliance report (Law 266/2025 s.22)
- `nis2_incident` - NIS2 incident report (Law 264/2025 s.16)
- `due_diligence` - Comprehensive due diligence documentation
- `employee_screening` - Aggregated screening results
- `risk_assessment` - Enterprise risk posture analysis
- `monitoring_summary` - Continuous monitoring activity report

## Usage Examples

```bash
# Annual CER report
/cer-report 12345678

# Annual report in PDF
/cer-report 12345678 --type cer_annual --format pdf

# NIS2 incident report
/cer-report 12345678 --type nis2_incident --period-start 2025-11-15

# Due diligence report
/cer-report 12345678 --type due_diligence --output report.pdf
```

## CLI Equivalent

```bash
mix cer.report 12345678 --type cer_annual --format pdf --output annual_2025.pdf
```

## API Equivalent

```bash
curl -X POST https://api.prismatic.cz/api/cer/reports \
  -H "X-API-Key: cer_prod_xxx" \
  -H "Content-Type: application/json" \
  -d '{
    "ico": "12345678",
    "report_type": "cer_annual",
    "format": "pdf"
  }'
```

## Agent Reference

- **Primary**: `cer-compliance-commander`
- **Support**: `evidence-scribe`

## Documentation

- [CER Compliance Commander](.aiad/agents/cer-compliance-commander.agent.md)
- [mix cer.report](apps/prismatic_cer/lib/mix/tasks/cer.report.ex)
- [CER Controller](apps/prismatic_web/lib/prismatic_web/controllers/api/cer_controller.ex)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
