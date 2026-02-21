+++
title = "NIS2 Directive"
weight = 65
[extra]
description = "EU cybersecurity directive (2022/2555) for network and information security"
category = "security"
abbreviation = "NIS2"
related_terms = ["zkb", "easm", "security-rating", "sanctions-screening", "attack-surface", "compliance-framework"]
+++

## Definition & Overview

The NIS2 Directive (Directive (EU) 2022/2555) is the European Union's comprehensive cybersecurity legislation that establishes a high common level of cybersecurity across all member states. Adopted on December 14, 2022, and requiring transposition into national law by October 17, 2024, NIS2 represents a substantial evolution of the original NIS Directive (2016/1148) by dramatically expanding its scope, strengthening enforcement mechanisms, and introducing harmonized penalty structures across the EU.

NIS2 applies to two categories of entities: **essential entities** (large organizations in critical sectors such as energy, transport, banking, health, and digital infrastructure) and **important entities** (medium-sized organizations in sectors including postal services, waste management, food production, manufacturing, and digital providers). The directive mandates risk-based cybersecurity measures, incident reporting within strict timelines, supply chain security assessments, and executive management accountability for cybersecurity posture.

The directive is significant because it shifts cybersecurity from a voluntary best practice to a mandatory regulatory requirement with teeth. Non-compliance can result in administrative fines of up to 10 million EUR or 2% of global annual turnover for essential entities, and up to 7 million EUR or 1.4% of turnover for important entities. Management bodies can be held personally liable for cybersecurity failures.

## Technical Deep Dive

NIS2 establishes a multi-layered framework for cybersecurity governance across the European Union. Understanding its technical requirements is essential for any platform that performs compliance assessment.

### Scope and Entity Classification

The directive classifies entities using two dimensions: sector criticality and organization size. Essential entities include operators in energy (electricity, oil, gas, hydrogen), transport (air, rail, water, road), banking, financial market infrastructure, health, drinking water, wastewater, digital infrastructure (IXPs, DNS providers, TLD registries, cloud computing, data centers, CDNs), ICT service management, public administration, and space. Important entities cover postal services, waste management, chemicals, food, manufacturing (medical devices, computers, electronics, machinery, motor vehicles), digital providers (online marketplaces, search engines, social networking), and research organizations.

### Risk Management Measures (Article 21)

NIS2 requires a minimum set of cybersecurity risk management measures:

| Measure | Description | Technical Implementation |
|---------|-------------|--------------------------|
| Risk analysis & policies | Information system security policies | Documented risk assessment frameworks |
| Incident handling | Detection, response, and recovery procedures | SIEM integration, response playbooks |
| Business continuity | Backup management, disaster recovery, crisis management | DR testing, RTO/RPO definitions |
| Supply chain security | Security assessment of suppliers and service providers | Third-party risk scoring |
| Security in acquisition | Network and information system lifecycle security | Secure SDLC integration |
| Effectiveness assessment | Policies and procedures to assess measure effectiveness | Continuous monitoring, penetration testing |
| Cyber hygiene & training | Basic cyber hygiene practices and employee training | Security awareness programs |
| Cryptography | Policies on use of cryptography and encryption | TLS enforcement, key management |
| Human resources security | Access control policies, asset management | RBAC, privileged access management |
| Multi-factor authentication | MFA, continuous authentication, secured communications | SSO integration, certificate management |

### Incident Reporting Timeline (Article 23)

NIS2 mandates a structured incident reporting timeline:

1. **Early warning** (within 24 hours): Initial notification to CSIRT/competent authority
2. **Incident notification** (within 72 hours): Updated assessment including severity and impact
3. **Intermediate report** (upon request): Status updates on incident handling
4. **Final report** (within 1 month): Root cause analysis, mitigation measures, cross-border impact

## Architecture & Implementation

The architecture for NIS2 compliance assessment within a security platform requires multiple interconnected components that evaluate an organization's cybersecurity posture against the directive's requirements.

### Compliance Assessment Architecture

```
                    +-------------------+
                    |  Compliance Engine |
                    +--------+----------+
                             |
              +--------------+--------------+
              |              |              |
     +--------v--+    +------v----+   +-----v------+
     | Article 21 |    | Article 23|   | Article 20 |
     | Measures   |    | Reporting |   | Governance |
     +--------+--+    +------+----+   +-----+------+
              |              |              |
              +--------------+--------------+
                             |
                    +--------v----------+
                    | Evidence Collector |
                    +--------+----------+
                             |
              +--------------+--------------+
              |              |              |
     +--------v--+    +------v----+   +-----v------+
     | DNS/TLS    |    | Port Scan |   | Certificate|
     | Assessment |    | Analysis  |   | Audit      |
     +------------+    +-----------+   +------------+
```

### Compliance Scoring Model

The compliance assessment produces a structured score across NIS2 requirement categories:

```elixir
defmodule PrismaticPerimeter.Compliance.NIS2 do
  @moduledoc """
  NIS2 Directive compliance assessment engine.

  Evaluates organizational cybersecurity posture against
  EU Directive 2022/2555 requirements across Article 21
  risk management measures and Article 23 reporting readiness.
  """

  @type assessment_result :: %{
    overall_score: float(),
    grade: :compliant | :partially_compliant | :non_compliant,
    article_21_scores: map(),
    article_23_readiness: boolean(),
    gaps: [gap()],
    recommendations: [recommendation()]
  }

  @type gap :: %{
    article: String.t(),
    requirement: String.t(),
    severity: :critical | :high | :medium | :low,
    evidence: [String.t()]
  }

  @spec assess(String.t(), keyword()) :: {:ok, assessment_result()} | {:error, term()}
  def assess(domain, opts \\ []) do
    with {:ok, evidence} <- collect_evidence(domain, opts),
         {:ok, article_21} <- evaluate_article_21(evidence),
         {:ok, article_23} <- evaluate_article_23(evidence),
         {:ok, governance} <- evaluate_governance(evidence) do
      {:ok, compile_assessment(article_21, article_23, governance)}
    end
  end

  defp collect_evidence(domain, opts) do
    tasks = [
      Task.async(fn -> assess_tls_configuration(domain) end),
      Task.async(fn -> assess_dns_security(domain) end),
      Task.async(fn -> assess_certificate_hygiene(domain) end),
      Task.async(fn -> assess_header_security(domain) end),
      Task.async(fn -> assess_exposure_surface(domain, opts) end)
    ]

    results = Task.await_many(tasks, :timer.seconds(30))
    {:ok, merge_evidence(results)}
  end
end
```

## Usage in Prismatic Platform

Within the Prismatic Platform, NIS2 compliance assessment is a core feature of [Prismatic Perimeter](@/glossary/prismatic-perimeter.md), the External Attack Surface Management application. The compliance module evaluates organizations against NIS2 requirements and incorporates compliance posture into [Security Ratings](@/glossary/security-rating.md).

### Compliance Dashboard

The compliance dashboard at `/perimeter/compliance` provides detailed NIS2 assessment alongside [ZKB](@/glossary/zkb.md) (Czech cybersecurity regulation). The dashboard displays per-article compliance scores, identified gaps with severity ratings, and actionable recommendations for remediation. NIS2 compliance factors directly influence the A-F security grade and 300-900 numeric score.

### Integration Points

NIS2 assessment integrates with multiple platform components:

- **Asset Discovery**: [EASM](@/glossary/easm.md) discovery pipeline feeds domain, IP, and certificate data into the compliance engine
- **Security Ratings**: NIS2 compliance score contributes to the overall security rating calculation
- **OSINT Sources**: [OSINT](@/glossary/osint.md) data enriches compliance evidence through certificate transparency logs and DNS records
- **Incident Detection**: [HAWKEYE](@/glossary/hawkeye.md) visitor intelligence supports NIS2 Article 23 incident detection readiness

### Compliance Assessment Flow

```elixir
# Assess a domain against NIS2 requirements
{:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2])

# Result structure
%{
  framework: :nis2,
  overall_score: 0.78,
  grade: :partially_compliant,
  entity_classification: :important,
  article_scores: %{
    "21.2.a" => %{score: 0.85, status: :compliant},
    "21.2.b" => %{score: 0.60, status: :partially_compliant},
    "21.2.c" => %{score: 0.90, status: :compliant},
    "21.2.d" => %{score: 0.45, status: :non_compliant}
  },
  gaps: [
    %{article: "21.2.d", requirement: "Supply chain security",
      severity: :high, recommendation: "Implement third-party risk scoring"}
  ]
}
```

## Code Examples

### NIS2 Evidence Collection

```elixir
defmodule PrismaticPerimeter.Compliance.NIS2.EvidenceCollector do
  @moduledoc """
  Collects technical evidence for NIS2 compliance assessment.
  Maps observable security controls to NIS2 Article 21 requirements.
  """

  @spec collect_tls_evidence(String.t()) :: {:ok, map()} | {:error, term()}
  def collect_tls_evidence(domain) do
    with {:ok, cert_chain} <- fetch_certificate_chain(domain),
         {:ok, tls_config} <- probe_tls_configuration(domain),
         {:ok, hsts_status} <- check_hsts_header(domain) do
      evidence = %{
        certificate_valid: cert_chain.valid?,
        certificate_expiry_days: cert_chain.days_until_expiry,
        tls_version: tls_config.highest_version,
        weak_ciphers: tls_config.weak_cipher_count,
        hsts_enabled: hsts_status.enabled,
        hsts_max_age: hsts_status.max_age,
        maps_to_article: "21.2.h",
        confidence: calculate_confidence(cert_chain, tls_config, hsts_status)
      }

      {:ok, evidence}
    end
  end

  @spec collect_dns_evidence(String.t()) :: {:ok, map()} | {:error, term()}
  def collect_dns_evidence(domain) do
    with {:ok, dnssec} <- check_dnssec(domain),
         {:ok, spf} <- check_spf_record(domain),
         {:ok, dmarc} <- check_dmarc_record(domain),
         {:ok, dkim} <- check_dkim_record(domain) do
      evidence = %{
        dnssec_enabled: dnssec.enabled,
        spf_configured: spf.present?,
        spf_policy: spf.policy,
        dmarc_configured: dmarc.present?,
        dmarc_policy: dmarc.policy,
        dkim_configured: dkim.present?,
        maps_to_article: "21.2.a",
        confidence: calculate_dns_confidence(dnssec, spf, dmarc, dkim)
      }

      {:ok, evidence}
    end
  end
end
```

### NIS2 Compliance Report Generation

```elixir
defmodule PrismaticPerimeter.Compliance.NIS2.Reporter do
  @moduledoc """
  Generates structured NIS2 compliance reports with gap analysis
  and remediation recommendations.
  """

  @spec generate_report(map()) :: {:ok, String.t()}
  def generate_report(assessment) do
    report = """
    NIS2 COMPLIANCE ASSESSMENT REPORT
    ==================================
    Domain: #{assessment.domain}
    Assessment Date: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    Entity Classification: #{assessment.entity_classification}
    Overall Compliance: #{format_percentage(assessment.overall_score)}
    Grade: #{assessment.grade}

    ARTICLE 21 - RISK MANAGEMENT MEASURES
    #{format_article_21_scores(assessment.article_scores)}

    IDENTIFIED GAPS
    #{format_gaps(assessment.gaps)}

    REMEDIATION RECOMMENDATIONS
    #{format_recommendations(assessment.recommendations)}
    """

    {:ok, report}
  end
end
```

## Best Practices

When implementing NIS2 compliance assessment and working with the directive's requirements, follow these established practices:

1. **Evidence-Based Scoring**: All compliance scores must be backed by observable technical evidence. Never assign compliance grades based on self-reported questionnaires alone. The [NABLA Infinity](@/glossary/nabla-infinity.md) framework's signal plurality axiom applies directly to compliance evidence.

2. **Continuous Assessment**: NIS2 compliance is not a point-in-time audit. Implement continuous monitoring through the [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) pattern to detect compliance drift as external attack surfaces change.

3. **Dual-Framework Assessment**: When operating in Czech jurisdiction, always assess NIS2 alongside [ZKB](@/glossary/zkb.md) (264/2025 Sb.) since requirements overlap but are not identical. The Prismatic Perimeter compliance module supports simultaneous dual-framework evaluation.

4. **Supply Chain Depth**: NIS2 Article 21.2(d) requires supply chain security assessment. Extend EASM discovery beyond the primary domain to include third-party services, CDN providers, and cloud infrastructure dependencies.

5. **Incident Reporting Readiness**: Ensure the platform can generate Article 23 compliant early warnings within 24 hours. Pre-build reporting templates and automate evidence collection for incident notifications.

## Common Pitfalls

Several mistakes commonly occur when implementing NIS2 compliance assessment:

- **Scope Misclassification**: Incorrectly classifying an entity as "important" when it meets "essential" criteria leads to inadequate security measures. Entity classification must consider sector, size, and criticality thresholds precisely as defined in Articles 3 and 4.

- **Transposition Variance**: NIS2 requires transposition into national law, and member states may add requirements. Czech transposition (ZKB) adds specific requirements not present in the directive itself. Always assess against both the directive and applicable national law.

- **Static Assessment**: Treating compliance as a one-time evaluation rather than a continuous process. Attack surfaces change daily -- new subdomains appear, certificates expire, and configurations drift. Compliance assessment must run continuously.

- **Evidence Gaps**: Relying on infrastructure-level evidence alone without considering governance, training, and process maturity. NIS2 requires both technical controls and organizational measures.

- **Penalty Underestimation**: Failing to communicate the severity of non-compliance penalties. For essential entities, fines can reach 10 million EUR or 2% of global annual turnover, whichever is higher.

## Related Concepts

- [ZKB](@/glossary/zkb.md) - Czech cybersecurity regulation (264/2025 Sb.) complementing NIS2 at national level
- [EASM](@/glossary/easm.md) - External Attack Surface Management system performing NIS2 compliance assessment
- [Security Rating](@/glossary/security-rating.md) - A-F grade incorporating NIS2 compliance posture
- [Prismatic Perimeter](@/glossary/prismatic-perimeter.md) - Application implementing NIS2 compliance assessment
- [Sanctions Screening](@/glossary/sanctions-screening.md) - Related regulatory compliance capability
- [HAWKEYE](@/glossary/hawkeye.md) - Visitor intelligence supporting NIS2 incident detection
- [OWASP](@/glossary/owasp.md) - Security standards referenced in NIS2 implementation guidance
- [Compliance Framework](@/glossary/compliance-framework.md) - General framework category that NIS2 belongs to

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
- [Prismatic Perimeter App](@/apps/prismatic-perimeter.md) - EASM application documentation
- [OSINT Capabilities](@/capabilities/_index.md) - Intelligence capabilities powering compliance evidence

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)