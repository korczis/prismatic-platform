# /cer-screen - CER Employee Screening Command

**Command**: `/cer-screen`
**Version**: 1.0.0
**Created**: 2025-12-01
**Domain**: CER Compliance / Employee Screening

## Command Specification

```yaml
command-spec:
  name: /cer-screen
  version: 1.0.0
  aiad_version: 1.0.0
  description: >
    Employee screening for Czech CER Law 266/2025 Sb. compliance with epistemic
    intelligence, supplier risk assessment, and interpretable decision-making.

  category: compliance
  domain: cer

  parameters:
    - name: name
      type: string
      required: true
      description: Employee name to screen
      position: 1
    - name: birth-date
      type: date
      required: false
      description: Birth date in YYYY-MM-DD format
      flag: --birth-date
    - name: position
      type: string
      required: false
      description: Job position/title
      flag: --position
    - name: access-level
      type: enum
      required: false
      values: [basic, elevated, critical]
      default: basic
      description: Access level for risk weighting
      flag: --access-level
    - name: email
      type: string
      required: false
      description: Email for OSINT digital profile checks
      flag: --email
    - name: ico
      type: string
      required: false
      description: Employer ICO for supplier risk analysis
      flag: --ico
    - name: output
      type: enum
      required: false
      values: [table, json, csv]
      default: table
      description: Output format
      flag: --output
    - name: file
      type: path
      required: false
      description: CSV file for batch screening
      flag: --file
    - name: interpretable
      type: boolean
      required: false
      default: false
      description: Include full interpretability report
      flag: --interpretable
    - name: audit-trail
      type: boolean
      required: false
      default: false
      description: Include audit trail in output
      flag: --audit-trail

  agent: cer-screening-specialist
  authority: domain-expertise

  outputs:
    - screening_result
    - risk_assessment
    - compliance_status
    - epistemic_analysis
    - interpretability_report

  examples:
    - command: /cer-screen "Jan Novak"
      description: Basic screening with name only
    - command: /cer-screen "Jan Novak" --birth-date 1985-03-15
      description: Screening with birth date
    - command: /cer-screen "Jan Novak" --access-level critical --ico 12345678
      description: Full screening with employer context
    - command: /cer-screen --file employees.csv --output json
      description: Batch screening from CSV file

  related_commands:
    - /cer-vet
    - /cer-report
    - /investigate
    - /risk-assess

  source: .aiad/commands/cer-screen.cmd.md

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Purpose

Execute comprehensive employee screening for Czech Critical Entity Resilience (CER) compliance per Law 266/2025 Sb., utilizing:

- **Czech Legal Registries**: ISIR, Court Cases, Executors, Commercial Register
- **OSINT Intelligence**: Breach exposure, dark web signals, digital footprint
- **Supplier Risk Analysis**: Company affiliations, outsourcing detection
- **Epistemic Intelligence**: Evidence-based scoring with interpretability

## Usage Examples

### Basic Screening

```bash
# Screen employee by name
/cer-screen "Jan Novák"

# With birth date for more accurate results
/cer-screen "Jan Novák" --birth-date 1985-03-15
```

### Enhanced Screening

```bash
# Critical infrastructure access screening
/cer-screen "Jan Novák" --birth-date 1985-03-15 \
  --position "IT Administrator" \
  --access-level critical \
  --email jan.novak@company.cz

# With employer context for supplier risk
/cer-screen "Jan Novák" --birth-date 1985-03-15 \
  --ico 12345678 \
  --interpretable
```

### Batch Screening

```bash
# Screen multiple employees from CSV
/cer-screen --file employees.csv --output json

# CSV format: name,birth_date,position,access_level,email
```

### Output Formats

```bash
# Table output (default)
/cer-screen "Jan Novák" --output table

# JSON output for API integration
/cer-screen "Jan Novák" --output json

# CSV output for spreadsheet import
/cer-screen "Jan Novák" --output csv
```

## Expected Output

### Successful Screening

```
CER Employee Screening Result
════════════════════════════════════════════════════════════

Name:           Jan Novák
Screened At:    2025-12-01 14:30:00 UTC
Duration:       4.2s

Risk Assessment
───────────────────────────────────────────────────────────
Risk Level:     LOW
Risk Score:     0.25 (25/100)
Epistemic:      25 (High Confidence: 92%)
Compliant:      ✅ YES

Sources Checked
───────────────────────────────────────────────────────────
✅ ISIR (Insolvency Register)      - No records found
✅ Court Cases                      - No records found
✅ Executors                        - No records found
✅ Commercial Register              - 1 company affiliation
✅ OSINT Digital Profile            - No breaches detected
✅ OSINT Legal/Economic             - Clean
✅ Supplier Risk                    - Low risk affiliations

Findings
───────────────────────────────────────────────────────────
ℹ️  Company Affiliation: Director at ABC s.r.o. (ICO: 12345678)
   → Company status: Active, no insolvency proceedings

Recommendation
───────────────────────────────────────────────────────────
APPROVED - Employee meets CER compliance requirements for basic access level.
```

### High Risk Detection

```
CER Employee Screening Result
════════════════════════════════════════════════════════════

Name:           Petr Problémový
Screened At:    2025-12-01 14:35:00 UTC
Duration:       5.1s

Risk Assessment
───────────────────────────────────────────────────────────
Risk Level:     HIGH
Risk Score:     0.65 (65/100)
Epistemic:      65 (Medium Confidence: 78%)
Compliant:      ❌ NO

⚠️  CRITICAL FINDINGS DETECTED

Findings
───────────────────────────────────────────────────────────
⚠️  Insolvency: Active insolvency proceeding (ISIR case #2024-12345)
   → Filed: 2024-06-15, Status: Active
   → Creditor claims: 2,450,000 CZK

⚠️  Court Case: Civil lawsuit pending
   → Case: XY vs Problémový, Court: OS Praha 1
   → Subject: Debt recovery

⚠️  Breach Exposure: Email found in 3 data breaches
   → LinkedIn (2021), Adobe (2019), Collection #1 (2019)

Recommendation
───────────────────────────────────────────────────────────
REVIEW REQUIRED - Employee has active insolvency proceedings and outstanding
legal issues. Not recommended for critical infrastructure access without
management review and mitigation plan.
```

## CLI Integration

The command maps to the `mix cer.screen` task:

```bash
# Equivalent CLI usage
mix cer.screen "Jan Novák" --birth-date 1985-03-15 --output json
```

## REST API Integration

For programmatic access, use the REST API:

```bash
# POST /api/cer/screen
curl -X POST https://api.prismatic.cz/api/cer/screen \
  -H "X-API-Key: cer_prod_xxx" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Jan Novák",
    "birth_date": "1985-03-15",
    "position": "IT Administrator",
    "access_level": "critical"
  }'
```

## Related Documentation

- [CER Screening Specialist Agent](.aiad/agents/cer-screening-specialist.agent.md)
- [CER Compliance Commander Agent](.aiad/agents/cer-compliance-commander.agent.md)
- [mix cer.screen CLI Task](apps/prismatic_cer/lib/mix/tasks/cer.screen.ex)
- [CER Controller](apps/prismatic_web/lib/prismatic_web/controllers/api/cer_controller.ex)

---

**Classification**: DOMAIN_EXPERTISE | **Authority**: L2 | **Domain**: CER Compliance

*Production-ready employee screening command for Czech critical infrastructure compliance.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
