+++
title = "SOC 2"
weight = 53
[extra]
category = "security"
description = "Service Organization Control Type 2 audit framework for trust services"
related_terms = ["compliance-framework", "iso-27001", "gdpr", "nis2", "rbac", "encryption-at-rest"]
+++

## Definition and Overview

SOC 2 (Service Organization Control Type 2) is an auditing framework developed by the American Institute of Certified Public Accountants (AICPA) that evaluates the design and operational effectiveness of an organization's controls across five trust service criteria: security, availability, processing integrity, confidentiality, and privacy. Unlike SOC 1, which focuses on financial reporting controls, SOC 2 is specifically designed for technology and cloud service providers that process, store, or transmit customer data.

The distinction between Type 1 and Type 2 is critical. A SOC 2 Type 1 report evaluates whether controls are designed appropriately at a specific point in time -- a snapshot assessment. A SOC 2 Type 2 report evaluates whether those controls operated effectively over a sustained period, typically six to twelve months. Type 2 is significantly more rigorous because it requires evidence of consistent control operation rather than merely documenting that controls exist. Enterprises and regulated industries overwhelmingly require Type 2 reports from their service providers because design alone does not guarantee execution.

SOC 2 has become the de facto trust standard for SaaS and cloud service providers in North America. For European markets, SOC 2 complements ISO 27001 certification and GDPR compliance. Organizations subject to NIS2 Directive obligations often find that SOC 2 controls map closely to NIS2 security requirements, creating synergies in compliance programs that address both frameworks simultaneously.

The Prismatic Platform's architecture demonstrates strong alignment with SOC 2 trust service criteria through its quality gates, structured telemetry, RBAC authentication, and comprehensive audit logging across all 90 umbrella applications. The platform's compliance assessment engine within Prismatic Perimeter includes SOC 2 control mapping alongside NIS2 and ZKB frameworks.

## Technical Deep Dive

### Five Trust Service Criteria

SOC 2 evaluates controls across five distinct criteria, each addressing a different dimension of service trustworthiness:

| Criterion | Focus | Key Controls | Prismatic Alignment |
|-----------|-------|-------------|-------------------|
| Security | Protection against unauthorized access | Firewalls, encryption, access controls, MFA | RBAC, JWT auth, structured logging |
| Availability | System uptime and performance | SLAs, disaster recovery, capacity planning | Fly.io deployment, health checks, supervision trees |
| Processing Integrity | Accurate and complete processing | Input validation, error handling, QA | Quality gates, zero-warning compilation, test coverage |
| Confidentiality | Protection of sensitive information | Encryption, access restrictions, data classification | Encryption at rest, role-based access, data isolation |
| Privacy | Personal information handling | Consent management, data retention, access rights | GDPR alignment, data minimization, audit trails |

### Control Categories

SOC 2 controls are organized into categories that map to organizational processes:

```elixir
defmodule PrismaticPerimeter.Compliance.SOC2 do
  @moduledoc """
  SOC 2 compliance assessment engine.
  Maps platform controls to SOC 2 trust service criteria.
  """

  @type control_category :: %{
    id: String.t(),
    criterion: trust_criterion(),
    description: String.t(),
    control_type: :preventive | :detective | :corrective,
    evidence_sources: [atom()],
    assessment: :compliant | :partial | :non_compliant | :not_assessed
  }

  @type trust_criterion :: :security | :availability | :processing_integrity
                        | :confidentiality | :privacy

  @controls [
    # Security Controls
    %{id: "CC6.1", criterion: :security,
      description: "Logical and physical access controls",
      control_type: :preventive,
      evidence_sources: [:rbac_config, :auth_logs, :session_management]},

    %{id: "CC6.2", criterion: :security,
      description: "User authentication and authorization",
      control_type: :preventive,
      evidence_sources: [:jwt_implementation, :api_auth_plugs, :role_definitions]},

    %{id: "CC6.3", criterion: :security,
      description: "Encryption of data in transit and at rest",
      control_type: :preventive,
      evidence_sources: [:tls_config, :database_encryption, :certificate_management]},

    %{id: "CC7.1", criterion: :security,
      description: "Security event monitoring and alerting",
      control_type: :detective,
      evidence_sources: [:telemetry_events, :siem_integration, :alert_configuration]},

    # Availability Controls
    %{id: "A1.1", criterion: :availability,
      description: "System capacity planning and monitoring",
      control_type: :preventive,
      evidence_sources: [:fly_io_config, :resource_limits, :scaling_policies]},

    %{id: "A1.2", criterion: :availability,
      description: "Disaster recovery and backup procedures",
      control_type: :corrective,
      evidence_sources: [:backup_config, :recovery_procedures, :failover_testing]},

    # Processing Integrity Controls
    %{id: "PI1.1", criterion: :processing_integrity,
      description: "Input validation and error handling",
      control_type: :preventive,
      evidence_sources: [:quality_gates, :typespec_coverage, :validation_modules]},

    %{id: "PI1.2", criterion: :processing_integrity,
      description: "Quality assurance and testing",
      control_type: :detective,
      evidence_sources: [:test_coverage, :regression_tests, :quality_dna]}
  ]

  @spec assess_compliance() :: %{
    overall: :compliant | :partial | :non_compliant,
    by_criterion: %{trust_criterion() => float()},
    controls: [control_category()],
    evidence_count: non_neg_integer()
  }
  def assess_compliance do
    assessed_controls = Enum.map(@controls, &assess_control/1)

    %{
      overall: calculate_overall_status(assessed_controls),
      by_criterion: calculate_criterion_scores(assessed_controls),
      controls: assessed_controls,
      evidence_count: count_evidence(assessed_controls)
    }
  end

  defp assess_control(control) do
    evidence = collect_evidence(control.evidence_sources)

    assessment = cond do
      all_evidence_present?(evidence) -> :compliant
      some_evidence_present?(evidence) -> :partial
      true -> :non_compliant
    end

    Map.put(control, :assessment, assessment)
  end
end
```

### Audit Evidence Collection

SOC 2 Type 2 requires continuous evidence collection over the audit window:

```elixir
defmodule PrismaticPerimeter.Compliance.SOC2.EvidenceCollector do
  @moduledoc """
  Collects and stores audit evidence for SOC 2 Type 2 reporting.
  Evidence must span the full audit window (typically 6-12 months).
  """

  @type evidence_record :: %{
    control_id: String.t(),
    evidence_type: :configuration | :log | :policy | :test_result | :metric,
    content: term(),
    collected_at: DateTime.t(),
    retention_until: DateTime.t()
  }

  @spec collect_security_evidence() :: [evidence_record()]
  def collect_security_evidence do
    [
      collect_auth_logs(),
      collect_rbac_configuration(),
      collect_encryption_status(),
      collect_vulnerability_scan_results(),
      collect_incident_response_logs()
    ]
    |> List.flatten()
  end

  @spec collect_processing_integrity_evidence() :: [evidence_record()]
  def collect_processing_integrity_evidence do
    [
      collect_quality_gate_results(),
      collect_test_coverage_reports(),
      collect_deployment_logs(),
      collect_change_management_records()
    ]
    |> List.flatten()
  end

  defp collect_quality_gate_results do
    %{
      control_id: "PI1.2",
      evidence_type: :test_result,
      content: %{
        quality_score: 100,
        domains_passing: 13,
        domains_total: 13,
        qdp_count: 0,
        test_count: 5532
      },
      collected_at: DateTime.utc_now(),
      retention_until: DateTime.add(DateTime.utc_now(), 365 * 2, :day)
    }
  end
end
```

## Architecture and Implementation

### Prismatic Platform SOC 2 Alignment

The platform's existing architecture provides substantial SOC 2 coverage:

| SOC 2 Requirement | Prismatic Implementation | Evidence Source |
|-------------------|------------------------|----------------|
| Access Control (CC6.1) | RBAC with role definitions | `prismatic_web` auth plugs |
| Authentication (CC6.2) | JWT with token refresh | API authentication module |
| Encryption (CC6.3) | TLS 1.3 + PostgreSQL encryption | Fly.io TLS, database config |
| Monitoring (CC7.1) | Telemetry across 90 apps | Telemetry event streams |
| Change Management (CC8.1) | Quality gates + pre-commit hooks | Git hooks, CI pipeline |
| Incident Response (CC7.3) | Color Team security operations | Purple Team closure records |
| System Operations (CC7.2) | Supervision trees + self-healing | OTP supervision, SEADF |
| Risk Assessment (CC3.2) | Security ratings + EASM | Prismatic Perimeter assessments |

### Continuous Compliance Monitoring

Rather than preparing for SOC 2 audits as periodic events, the platform implements continuous compliance monitoring:

```elixir
defmodule PrismaticPerimeter.Compliance.ContinuousMonitor do
  @moduledoc """
  Continuously monitors SOC 2 control effectiveness.
  Detects control degradation before audit periods.
  """

  use GenServer

  @check_interval :timer.hours(24)

  @impl true
  def init(_opts) do
    schedule_check()
    {:ok, %{last_assessment: nil, trend: :stable}}
  end

  @impl true
  def handle_info(:daily_check, state) do
    assessment = PrismaticPerimeter.Compliance.SOC2.assess_compliance()

    if degraded?(state.last_assessment, assessment) do
      :telemetry.execute(
        [:prismatic, :compliance, :soc2, :degradation],
        %{},
        %{from: state.last_assessment, to: assessment}
      )
    end

    schedule_check()
    {:noreply, %{last_assessment: assessment, trend: assess_trend(state, assessment)}}
  end

  defp schedule_check, do: Process.send_after(self(), :daily_check, @check_interval)
end
```

### SOC 2 Report Generation

```elixir
defmodule PrismaticPerimeter.Compliance.SOC2.ReportGenerator do
  @moduledoc """
  Generates SOC 2 assessment reports in formats suitable for
  auditor review and customer distribution.
  """

  @spec generate_report(keyword()) :: {:ok, String.t()} | {:error, term()}
  def generate_report(opts \\ []) do
    assessment = PrismaticPerimeter.Compliance.SOC2.assess_compliance()
    period = Keyword.get(opts, :period, last_12_months())
    evidence = collect_period_evidence(period)

    report = %{
      organization: "Prismatic Platform",
      report_type: "SOC 2 Type 2",
      period: period,
      criteria_assessed: [:security, :availability, :processing_integrity],
      overall_opinion: assessment.overall,
      control_results: assessment.controls,
      evidence_summary: summarize_evidence(evidence),
      exceptions: find_exceptions(assessment),
      management_response: generate_management_response(assessment)
    }

    {:ok, format_report(report, Keyword.get(opts, :format, :html))}
  end
end
```

## Usage in Prismatic Platform

### Compliance Assessment Commands

```elixir
# Run SOC 2 assessment
{:ok, assessment} = PrismaticPerimeter.Compliance.SOC2.assess_compliance()

# Check specific criterion
security_score = assessment.by_criterion[:security]

# Generate report
{:ok, report} = PrismaticPerimeter.Compliance.SOC2.ReportGenerator.generate_report(
  period: {~D[2025-07-01], ~D[2026-01-01]},
  format: :pdf
)
```

### Dashboard Access

The compliance dashboard at `/perimeter/compliance` provides real-time SOC 2 posture visualization alongside NIS2 and ZKB assessments.

## Best Practices

1. **Implement controls before the audit window begins**. SOC 2 Type 2 requires controls to operate effectively throughout the entire audit period. Last-minute implementations are visible to auditors as gaps.

2. **Automate evidence collection continuously**. Manual evidence gathering is error-prone and time-consuming. The Prismatic Platform's telemetry system provides automated evidence collection.

3. **Map controls to multiple criteria**. A single control like RBAC addresses security, confidentiality, and privacy criteria simultaneously. Document these mappings to demonstrate comprehensive coverage.

4. **Monitor control effectiveness, not just existence**. A firewall rule that exists but is not enforced provides no security. Continuous monitoring verifies that controls are operating as designed.

5. **Align SOC 2 with other compliance frameworks**. NIS2, ISO 27001, and SOC 2 share many requirements. Unified compliance programs reduce duplication and cost.

## Common Pitfalls

- **Treating SOC 2 as a checkbox exercise**: SOC 2 evaluates whether controls actually work, not whether documentation exists. Paper compliance without operational effectiveness fails Type 2 audits.

- **Ignoring the audit window**: Evidence gaps during the audit period create exceptions in the final report. Continuous monitoring prevents gaps.

- **Selecting only the security criterion**: While security is the only mandatory criterion, customers increasingly expect availability and processing integrity coverage.

- **Not involving engineering in compliance**: SOC 2 controls map to technical implementations. Compliance teams without engineering involvement produce controls that do not reflect actual system behavior.

## Related Concepts

- [NIS2 Directive](@/glossary/nis2.md) -- EU cybersecurity directive with overlapping requirements
- [ISO 27001](@/glossary/iso-27001.md) -- International security management standard
- [GDPR](@/glossary/gdpr.md) -- Privacy regulation addressing the privacy trust criterion
- [RBAC](@/glossary/rbac.md) -- Access control implementing security criteria
- [Compliance Framework](@/glossary/compliance-framework.md) -- Broader category of audit frameworks
- [ZKB](@/glossary/zkb.md) -- Czech cybersecurity regulation complementing SOC 2
- [Security Rating](@/glossary/security-rating.md) -- Quantified assessment incorporating compliance posture

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Application directory including Prismatic Perimeter

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)