+++
title = "Prismatic Compliance"
weight = 18
[extra]
icon = "clipboard-check"
color = "blue"
description = "NIS2, GDPR, and ZKB compliance assessment with automated evidence collection"
category = "Compliance"
files = "380"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic Compliance provides automated compliance assessment against major European regulatory frameworks, including the NIS2 Directive (EU 2022/2555), GDPR (EU 2016/679), and the Czech ZKB (264/2025 Sb.). It generates compliance reports, tracks remediation progress, and collects evidence automatically from the platform's security and intelligence data.

Compliance is not a checkbox exercise. The platform continuously monitors compliance posture and integrates assessment results into the [Prismatic Perimeter](/apps/prismatic-perimeter/) security ratings, ensuring that compliance gaps directly influence security scores.

## Key Features

### NIS2 Directive Compliance

The NIS2 Directive (Network and Information Security Directive 2) establishes cybersecurity requirements for essential and important entities across the EU.

```elixir
# Assess NIS2 compliance for an organization
{:ok, assessment} = PrismaticCompliance.assess(:nis2, "example.com",
  entity_type: :essential,
  sector: :digital_infrastructure
)
# => %{
#   framework: :nis2,
#   overall_score: 72,
#   status: :partially_compliant,
#   categories: %{
#     risk_management: %{score: 85, status: :compliant},
#     incident_handling: %{score: 60, status: :partially_compliant},
#     supply_chain: %{score: 45, status: :non_compliant},
#     business_continuity: %{score: 90, status: :compliant},
#     encryption: %{score: 78, status: :partially_compliant},
#     access_control: %{score: 80, status: :compliant},
#     vulnerability_management: %{score: 65, status: :partially_compliant}
#   },
#   remediation_items: [...],
#   evidence: [...]
# }

# Get specific NIS2 control assessment
{:ok, control} = PrismaticCompliance.assess_control(:nis2, "Art.21.2.d",
  target: "example.com"
)
```

### ZKB (Czech Cybersecurity Act)

The Czech ZKB (Zakon o kyberneticke bezpecnosti, 264/2025 Sb.) implements NIS2 into Czech national law with additional Czech-specific requirements.

```elixir
# Assess ZKB compliance
{:ok, zkb} = PrismaticCompliance.assess(:zkb, "example.com",
  operator_type: :essential_service,
  sector: :energy
)
# => %{
#   framework: :zkb,
#   overall_score: 68,
#   czech_specific_controls: %{
#     nukib_registration: %{status: :compliant},
#     incident_reporting: %{status: :partially_compliant, deadline_hours: 24},
#     czech_language_docs: %{status: :compliant},
#     local_contact: %{status: :compliant}
#   }
# }
```

### GDPR Assessment

```elixir
# GDPR compliance assessment
{:ok, gdpr} = PrismaticCompliance.assess(:gdpr, "example.com",
  processing_activities: [:customer_data, :employee_data, :analytics],
  data_subjects: [:eu_residents]
)
# => %{
#   framework: :gdpr,
#   data_protection_score: 75,
#   key_findings: %{
#     lawful_basis: :compliant,
#     data_minimization: :partially_compliant,
#     storage_limitation: :non_compliant,
#     data_subject_rights: :compliant,
#     breach_notification: :compliant,
#     dpia_required: true,
#     dpo_appointed: false
#   }
# }
```

### Evidence Collection

```elixir
# Automated evidence collection from platform data
{:ok, evidence} = PrismaticCompliance.collect_evidence(:nis2, "example.com")
# => %{
#   technical_evidence: [
#     %{control: "Art.21.2.a", source: :perimeter_scan, finding: "TLS 1.3 enforced"},
#     %{control: "Art.21.2.d", source: :shodan, finding: "No exposed admin panels"},
#     %{control: "Art.21.2.e", source: :censys, finding: "Valid certificates on all hosts"}
#   ],
#   organizational_evidence: [...],
#   collection_timestamp: ~U[2024-03-20 10:15:00Z],
#   next_collection: ~U[2024-03-27 10:15:00Z]
# }
```

### Compliance Reporting

```elixir
# Generate compliance report
{:ok, report} = PrismaticCompliance.generate_report("example.com",
  frameworks: [:nis2, :zkb, :gdpr],
  format: :pdf,
  include_evidence: true,
  include_remediation: true
)

# Track remediation progress
{:ok, progress} = PrismaticCompliance.remediation_progress("example.com", :nis2)
# => %{
#   total_items: 12,
#   completed: 7,
#   in_progress: 3,
#   not_started: 2,
#   completion_percentage: 58.3,
#   estimated_completion: ~D[2024-06-30]
# }
```

## Architecture

```
PrismaticCompliance
├── Frameworks
│   ├── NIS2           # NIS2 Directive (EU 2022/2555) controls
│   ├── ZKB            # Czech ZKB (264/2025 Sb.) controls
│   ├── GDPR           # GDPR (EU 2016/679) articles
│   └── Custom         # Custom compliance frameworks
├── Assessment
│   ├── ControlEngine  # Individual control assessment
│   ├── Scorer         # Scoring and aggregation
│   └── GapAnalysis    # Compliance gap identification
├── Evidence
│   ├── Collector      # Automated evidence gathering
│   ├── Validator      # Evidence quality verification
│   └── Storage        # Evidence archive management
├── Reporting
│   ├── Generator      # Report generation (PDF, HTML, JSON)
│   ├── Dashboard      # Real-time compliance dashboard data
│   └── Export         # Regulatory submission format export
└── Remediation
    ├── Tracker        # Remediation item tracking
    ├── Prioritizer    # Risk-based prioritization
    └── Notifier       # Deadline and progress notifications
```

### Data Flow

```
OSINT Sources → Evidence Collection → Control Assessment → Score Calculation
    |                                                           ↓
    ├── Shodan/Censys  → Technical controls              Compliance Report
    ├── HIBP           → Breach exposure                      ↓
    ├── Perimeter scan → Attack surface              Perimeter Security Rating
    └── Czech registries → Entity verification
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Perimeter](/apps/prismatic-perimeter/) | Security ratings integration |
| [Prismatic Auth](/apps/prismatic-auth/) | Audit log compliance data |
| [Prismatic OSINT Core](/apps/prismatic-osint-core/) | Evidence from OSINT sources |
| [Prismatic Storage](/apps/prismatic-storage/) | Evidence and report persistence |
| [Prismatic Telemetry](/apps/prismatic-telemetry/) | Compliance monitoring metrics |

## Supported Frameworks

| Framework | Controls | Status |
|-----------|----------|--------|
| **NIS2** (EU 2022/2555) | 42 controls across Article 21 | Full coverage |
| **ZKB** (264/2025 Sb.) | 38 Czech-specific controls | Full coverage |
| **GDPR** (EU 2016/679) | 24 key articles | Core coverage |
| **Custom** | Configurable | Template available |

## Related Agents

- **compliance-assessor** - Automated compliance gap analysis
- **evidence-collector** - Cross-platform evidence gathering
- **remediation-tracker** - Remediation progress monitoring
- **regulatory-monitor** - New regulation tracking and impact analysis

## Production Status

**Status**: Production Core
**Frameworks**: NIS2, ZKB, GDPR
**Control Coverage**: 100+ regulatory controls assessed
**Evidence Collection**: Automated from 15+ platform sources
**Report Generation**: PDF, HTML, JSON formats
**Remediation Tracking**: Full lifecycle with deadline management
