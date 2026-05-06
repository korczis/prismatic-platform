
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

**MANDATORY FIRST ACTION** (binding for `/cer-vet`):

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


# /cer-vet - CER Supplier Vetting Command

**Command**: `/cer-vet`
**Version**: 1.0.0
**Created**: 2025-12-01
**Domain**: CER Compliance / Supplier Vetting

## Command Specification

```yaml
command-spec:
  name: cer-vet
  version: 1.0.0
  aiad_version: 1.0.0
  description: >
    Supplier vetting for Czech CER Law 266/2025 Sb. compliance with beneficial
    owner analysis, financial health assessment, and supply chain risk mapping.

  category: compliance
  domain: cer

  parameters:
    - name: ico
      type: string
      required: true
      description: Czech company ICO (8-digit identifier)
      position: 1
    - name: depth
      type: enum
      required: false
      values: [quick, standard, comprehensive]
      default: standard
      description: Vetting depth level
      flag: --depth
    - name: include-subsidiaries
      type: boolean
      required: false
      default: false
      description: Include subsidiary company analysis
      flag: --include-subsidiaries
    - name: include-ubo
      type: boolean
      required: false
      default: true
      description: Include Ultimate Beneficial Owner analysis
      flag: --include-ubo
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
      description: CSV file for batch vetting (one ICO per line)
      flag: --file

  agent: cer-compliance-commander
  authority: strategic-command

  outputs:
    - vetting_result
    - beneficial_owners
    - financial_health
    - legal_status
    - supply_chain_risk
    - compliance_status

  examples:
    - command: /cer-vet 12345678
      description: Standard vetting by ICO
    - command: /cer-vet 12345678 --depth comprehensive
      description: Comprehensive vetting with full analysis
    - command: /cer-vet 12345678 --include-subsidiaries --output json
      description: Vetting with subsidiaries, JSON output
    - command: /cer-vet --file suppliers.csv
      description: Batch vetting from CSV file

  related_commands:
    - /cer-screen
    - /cer-report
    - /investigate
    - /risk-assess

  source: .aiad/commands/cer-vet.cmd.md

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Purpose

Execute comprehensive supplier vetting for Czech Critical Entity Resilience (CER) compliance per Law 266/2025 Sb., Section 18 - Supplier Due Diligence requirements:

- **Beneficial Owner Analysis**: UBO discovery through OR.cz and ARES
- **Financial Health Assessment**: Insolvency status, financial indicators
- **Legal Status Verification**: Court cases, executions, sanctions
- **Supply Chain Risk Mapping**: Dependency analysis, single-source risks
- **Sanctions & PEP Screening**: International sanctions lists, politically exposed persons

## Usage Examples

### Basic Vetting

```bash
# Standard supplier vetting by ICO
/cer-vet 12345678

# Quick vetting for preliminary assessment
/cer-vet 12345678 --depth quick
```

### Comprehensive Vetting

```bash
# Full vetting with all checks
/cer-vet 12345678 --depth comprehensive

# Include subsidiary analysis
/cer-vet 12345678 --depth comprehensive --include-subsidiaries

# Full vetting with JSON output for integration
/cer-vet 12345678 --depth comprehensive --include-subsidiaries --output json
```

### Batch Vetting

```bash
# Vet multiple suppliers from CSV
/cer-vet --file suppliers.csv --output json

# CSV format: one ICO per line
# 12345678
# 87654321
# 11223344
```

## Expected Output

### Successful Vetting

```
CER Supplier Vetting Result
════════════════════════════════════════════════════════════

Company:        ABC Technology s.r.o.
ICO:            12345678
Vetted At:      2025-12-01 14:30:00 UTC
Duration:       12.4s
Depth:          COMPREHENSIVE

Risk Assessment
───────────────────────────────────────────────────────────
Risk Level:     LOW
Risk Score:     0.18 (18/100)
Compliant:      ✅ YES

Company Profile
───────────────────────────────────────────────────────────
Legal Form:     Společnost s ručením omezeným (s.r.o.)
Founded:        2015-03-20
Status:         ACTIVE
Registered:     Městský soud v Praze, oddíl C, vložka 123456
Capital:        1,000,000 CZK (fully paid)

Beneficial Owners (UBO)
───────────────────────────────────────────────────────────
👤 Jan Novák (75.0%)
   → Role: Jednatel (Executive Director)
   → Since: 2015-03-20
   → Status: ✅ No adverse findings

👤 Marie Nováková (25.0%)
   → Role: Společník (Partner)
   → Since: 2018-06-15
   → Status: ✅ No adverse findings

Legal Status
───────────────────────────────────────────────────────────
✅ ISIR (Insolvency):       No insolvency proceedings
✅ Court Cases:             No pending litigation
✅ Executors:               No execution proceedings
✅ Sanctions:               Not on sanctions lists
✅ PEP Check:               No politically exposed persons

Financial Health
───────────────────────────────────────────────────────────
Last Financial Year:    2024
Revenue:                45,000,000 CZK
Assets:                 12,500,000 CZK
Employees:              25
Health Score:           STABLE

Recommendation
───────────────────────────────────────────────────────────
APPROVED - Supplier meets CER compliance requirements for critical
infrastructure supply chain. Low risk with stable financial health.
```

### High Risk Detection

```
CER Supplier Vetting Result
════════════════════════════════════════════════════════════

Company:        XYZ Risky Corp s.r.o.
ICO:            87654321
Vetted At:      2025-12-01 14:45:00 UTC
Duration:       15.2s
Depth:          COMPREHENSIVE

Risk Assessment
───────────────────────────────────────────────────────────
Risk Level:     HIGH
Risk Score:     0.72 (72/100)
Compliant:      ❌ NO

⚠️  CRITICAL FINDINGS DETECTED

Findings
───────────────────────────────────────────────────────────
⚠️  Insolvency: Company in liquidation proceedings
   → Filed: 2024-08-01, Status: In Progress
   → Reason: Unable to pay debts

⚠️  Beneficial Owner: UBO has active insolvency
   → Petr Problémový (60% owner) - personal insolvency

⚠️  Court Cases: 3 pending lawsuits
   → Supplier disputes, unpaid invoices

⚠️  Sanctions: No direct match, but UBO linked to sanctioned entity

Recommendation
───────────────────────────────────────────────────────────
NOT RECOMMENDED - Supplier has critical risk factors including active
liquidation and UBO with personal insolvency. Not suitable for critical
infrastructure supply chain without significant risk mitigation.
```

## CLI Integration

The command maps to the `mix cer.vet` task:

```bash
# Equivalent CLI usage
mix cer.vet 12345678 --depth comprehensive --output json
```

## REST API Integration

For programmatic access, use the REST API:

```bash
# POST /api/cer/vet
curl -X POST https://api.prismatic.cz/api/cer/vet \
  -H "X-API-Key: cer_prod_xxx" \
  -H "Content-Type: application/json" \
  -d '{
    "ico": "12345678",
    "depth": "comprehensive",
    "include_subsidiaries": true
  }'
```

## Related Documentation

- [CER Compliance Commander Agent](.aiad/agents/cer-compliance-commander.agent.md)
- [CER Screening Specialist Agent](.aiad/agents/cer-screening-specialist.agent.md)
- [mix cer.vet CLI Task](apps/prismatic_cer/lib/mix/tasks/cer.vet.ex)
- [CER Controller](apps/prismatic_web/lib/prismatic_web/controllers/api/cer_controller.ex)

---

**Classification**: STRATEGIC_COMMAND | **Authority**: L1 | **Domain**: CER Compliance

*Production-ready supplier vetting command for Czech critical infrastructure compliance.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
