
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/cer-report`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /cer-report - CER Compliance Report Command

**Command**: `/cer-report`
**Version**: 1.0.0
**Created**: 2025-12-01
**Domain**: CER Compliance / Reporting

## Command Specification

```yaml
command-spec:
  name: cer-report
  version: 1.0.0
  aiad_version: 1.0.0
  description: >
    Generate CER/NIS2 compliance reports for Czech critical infrastructure
    operators per Law 266/2025 Sb. and Law 264/2025 Sb.

  category: compliance
  domain: cer

  parameters:
    - name: ico
      type: string
      required: true
      description: Company ICO for report generation
      position: 1
    - name: type
      type: enum
      required: false
      values: [cer_annual, nis2_incident, due_diligence, employee_screening, risk_assessment, monitoring_summary]
      default: cer_annual
      description: Report type
      flag: --type
    - name: format
      type: enum
      required: false
      values: [html, pdf, json]
      default: html
      description: Output format
      flag: --format
    - name: period-start
      type: date
      required: false
      description: Report period start date (YYYY-MM-DD)
      flag: --period-start
    - name: period-end
      type: date
      required: false
      description: Report period end date (YYYY-MM-DD)
      flag: --period-end
    - name: output
      type: path
      required: false
      description: Output file path
      flag: --output

  agent: cer-compliance-commander
  authority: strategic-command

  outputs:
    - compliance_report
    - executive_summary
    - findings_detail
    - recommendations
    - audit_trail

  examples:
    - command: /cer-report 12345678
      description: Generate annual CER report (default)
    - command: /cer-report 12345678 --type cer_annual --format pdf
      description: Annual report in PDF format
    - command: /cer-report 12345678 --type nis2_incident --period-start 2025-01-01
      description: NIS2 incident report for specific period
    - command: /cer-report 12345678 --type due_diligence --output report.pdf
      description: Due diligence report saved to file

  related_commands:
    - /cer-screen
    - /cer-vet
    - /investigate
    - /risk-assess

  source: .aiad/commands/cer-report.cmd.md

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Purpose

Generate compliance reports required by Czech Critical Entity Resilience laws:

- **CER Annual Report** (Law 266/2025 s.22) - Mandatory annual compliance summary
- **NIS2 Incident Report** (Law 264/2025 s.16) - Cybersecurity incident documentation
- **Due Diligence Report** - Comprehensive supplier/employee due diligence
- **Employee Screening Report** - Aggregated screening results
- **Risk Assessment Report** - Enterprise risk posture analysis
- **Monitoring Summary** - Continuous monitoring activity report

## Report Types

### CER Annual Report (`cer_annual`)

Mandatory annual report per Law 266/2025 s.22:
- Compliance status overview
- Employee screening summary
- Supplier vetting summary
- Risk assessment trends
- Incident summary
- Remediation actions
- Regulatory recommendations

### NIS2 Incident Report (`nis2_incident`)

Incident documentation per Law 264/2025 s.16:
- Incident timeline
- Impact assessment
- Response actions
- Root cause analysis
- Prevention measures
- Notification compliance

### Due Diligence Report (`due_diligence`)

Comprehensive due diligence documentation:
- Entity overview
- Beneficial owner analysis
- Legal status verification
- Financial health assessment
- Risk factor analysis
- Recommendations

### Employee Screening Report (`employee_screening`)

Aggregated screening results:
- Screening statistics
- Risk distribution
- Compliance rate
- Findings summary
- Trend analysis

### Risk Assessment Report (`risk_assessment`)

Enterprise risk posture:
- Risk score trends
- Vulnerability analysis
- Threat landscape
- Mitigation recommendations
- Action items

### Monitoring Summary (`monitoring_summary`)

Continuous monitoring activity:
- Monitoring coverage
- Alert statistics
- Detection metrics
- Response times
- Improvement areas

## Usage Examples

### Annual Compliance Report

```bash
# Generate annual CER report (default)
/cer-report 12345678

# Annual report with specific period
/cer-report 12345678 --type cer_annual \
  --period-start 2025-01-01 \
  --period-end 2025-12-31 \
  --format pdf
```

### Incident Reporting

```bash
# NIS2 incident report
/cer-report 12345678 --type nis2_incident \
  --period-start 2025-11-15 \
  --format pdf \
  --output incident_report_2025-11-15.pdf
```

### Due Diligence Documentation

```bash
# Due diligence report for supplier assessment
/cer-report 12345678 --type due_diligence --format pdf

# With JSON output for integration
/cer-report 12345678 --type due_diligence --format json
```

## Expected Output

### CER Annual Report Preview

```
CER Annual Compliance Report
════════════════════════════════════════════════════════════
Company:        ABC Critical Infrastructure a.s.
ICO:            12345678
Report Period:  2025-01-01 to 2025-12-31
Generated:      2025-12-01 14:30:00 UTC

Executive Summary
───────────────────────────────────────────────────────────
Overall Compliance Status: ✅ COMPLIANT

The organization maintains full compliance with CER Law 266/2025 Sb.
and NIS2 Law 264/2025 Sb. requirements throughout the reporting period.

Key Metrics
───────────────────────────────────────────────────────────
Employees Screened:     1,247
  └ Compliant:          1,235 (99.0%)
  └ Non-compliant:      12 (1.0%)
  └ Remediated:         10

Suppliers Vetted:       89
  └ Compliant:          85 (95.5%)
  └ Non-compliant:      4 (4.5%)
  └ Terminated:         2

Risk Assessment:
  └ Average Score:      0.22 (LOW)
  └ Critical Findings:  3
  └ Resolved:           3 (100%)

Monitoring Coverage:    98.7%
  └ Active Monitors:    156
  └ Alerts Generated:   47
  └ Response Time:      <4 hours average

Compliance Requirements
───────────────────────────────────────────────────────────
✅ Employee Vetting (s.15)         - 100% compliance
✅ Supplier Due Diligence (s.18)   - 95.5% compliance
✅ Risk Assessment (s.12)          - 100% compliance
✅ Continuous Monitoring (s.14)    - 98.7% coverage
✅ Incident Reporting (s.16)       - All incidents reported
✅ Documentation (s.22)            - Complete

Recommendations
───────────────────────────────────────────────────────────
1. Complete remediation for 2 remaining non-compliant suppliers
2. Increase monitoring coverage to 100%
3. Implement automated screening for new hires
4. Review high-risk employee positions quarterly

Certification
───────────────────────────────────────────────────────────
This report is generated by Prismatic CER Compliance Platform
and represents the compliance status as of the report date.

Report ID:      RPT-2025-12345678-ANNUAL
Hash:           sha256:abc123...
Generated By:   Prismatic CER v2.1.0
```

## CLI Integration

The command maps to the `mix cer.report` task:

```bash
# Equivalent CLI usage
mix cer.report 12345678 --type cer_annual --format pdf --output annual_2025.pdf
```

## REST API Integration

For programmatic access, use the REST API:

```bash
# POST /api/cer/reports
curl -X POST https://api.prismatic.cz/api/cer/reports \
  -H "X-API-Key: cer_prod_xxx" \
  -H "Content-Type: application/json" \
  -d '{
    "ico": "12345678",
    "report_type": "cer_annual",
    "format": "pdf",
    "period": {
      "start": "2025-01-01",
      "end": "2025-12-31"
    }
  }'
```

## Related Documentation

- [CER Compliance Commander Agent](.aiad/agents/cer-compliance-commander.agent.md)
- [CER Screening Specialist Agent](.aiad/agents/cer-screening-specialist.agent.md)
- [mix cer.report CLI Task](apps/prismatic_cer/lib/mix/tasks/cer.report.ex)
- [CER Controller](apps/prismatic_web/lib/prismatic_web/controllers/api/cer_controller.ex)

---

**Classification**: STRATEGIC_COMMAND | **Authority**: L1 | **Domain**: CER Compliance

*Production-ready compliance reporting for Czech critical infrastructure operators.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
