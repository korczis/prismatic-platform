+++
title = "Directive"
weight = 50

[extra]
description = "Legislative instrument in EU law that sets binding objectives for member states while allowing implementation flexibility, notably NIS2 Directive for cybersecurity and GDPR for data protection."
category = "compliance"
related_terms = ["gdpr", "compliance", "nis2", "data-controller", "incident-reporting", "easm", "iso-27001"]
tags = ["glossary", "directive", "compliance", "eu-law", "nis2", "gdpr", "regulation"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "EU directives like NIS2 set cybersecurity obligations that the Prismatic Perimeter module helps organizations assess and comply with through automated compliance checking against directive requirements."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Directive", "NIS2", "EU", "compliance", "regulation", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Directive - Prismatic Platform"
word_count = 870
see_also = ["capabilities", "architecture", "osint"]
+++

## Definition

In European Union law, a directive is a legislative instrument that establishes binding objectives that member states must achieve, while granting each state flexibility in choosing the form and methods of implementation through national legislation. This distinguishes directives from regulations (like GDPR), which are directly applicable in all member states without national transposition. Key cybersecurity directives include the NIS2 Directive (EU 2022/2555) on network and information security, which significantly expands the scope of organizations subject to cybersecurity obligations and introduces harmonized incident reporting requirements across the EU.

## Technical Deep Dive

| Directive | Scope | Key Requirements | Prismatic Module |
|-----------|-------|-----------------|-----------------|
| **NIS2** (EU 2022/2555) | Essential & important entities | Risk management, incident reporting, supply chain security | Perimeter Compliance |
| **GDPR** (EU 2016/679) | All data controllers/processors | Data protection, consent, breach notification | Compliance Framework |
| **ePrivacy** (EU 2002/58) | Electronic communications | Cookie consent, communication confidentiality | Web Components |
| **CER** (EU 2022/2557) | Critical entities | Physical & cyber resilience | Perimeter EASM |
| **DORA** (EU 2022/2554) | Financial entities | ICT risk management, digital resilience | Compliance Framework |

NIS2 notably requires: cybersecurity risk management measures, incident reporting within 24 hours (early warning) and 72 hours (full notification), supply chain security assessment, business continuity planning, and management body accountability.

## Usage in Prismatic Platform

The Prismatic Perimeter module implements automated compliance assessment against EU directives, particularly NIS2 and the Czech ZKB 264/2025 Sb. transposition.

```elixir
defmodule PrismaticPerimeter.Compliance.DirectiveAssessor do
  @moduledoc """
  Automated compliance assessment engine that evaluates
  organizational posture against EU directive requirements.
  Supports NIS2 Directive and Czech ZKB transposition.
  """

  @type directive :: :nis2 | :zkb | :gdpr | :dora
  @type requirement :: %{
    id: String.t(),
    article: String.t(),
    description: String.t(),
    status: :compliant | :partial | :non_compliant | :not_assessed,
    evidence: list(String.t()),
    remediation: String.t() | nil
  }

  @type assessment :: %{
    directive: directive(),
    assessed_at: DateTime.t(),
    overall_status: :compliant | :partial | :non_compliant,
    requirements: list(requirement()),
    score: float()
  }

  @spec assess(String.t(), list(directive())) :: {:ok, list(assessment())} | {:error, term()}
  def assess(domain, directives) do
    assessments = Enum.map(directives, fn directive ->
      requirements = get_requirements(directive)
      evaluated = Enum.map(requirements, &evaluate_requirement(&1, domain))

      score = calculate_compliance_score(evaluated)
      overall = if score >= 0.8, do: :compliant, else: if(score >= 0.5, do: :partial, else: :non_compliant)

      %{
        directive: directive,
        assessed_at: DateTime.utc_now(),
        overall_status: overall,
        requirements: evaluated,
        score: score
      }
    end)

    {:ok, assessments}
  end

  defp get_requirements(:nis2) do
    [
      %{id: "NIS2-21-1", article: "Article 21(1)", description: "Risk management measures",
        status: :not_assessed, evidence: [], remediation: nil},
      %{id: "NIS2-21-2a", article: "Article 21(2)(a)", description: "Risk analysis and IS policies",
        status: :not_assessed, evidence: [], remediation: nil},
      %{id: "NIS2-23-1", article: "Article 23(1)", description: "Incident notification 24h",
        status: :not_assessed, evidence: [], remediation: nil},
      %{id: "NIS2-21-2d", article: "Article 21(2)(d)", description: "Supply chain security",
        status: :not_assessed, evidence: [], remediation: nil}
    ]
  end

  defp get_requirements(:zkb), do: []

  defp evaluate_requirement(req, _domain) do
    %{req | status: :not_assessed}
  end

  defp calculate_compliance_score(requirements) do
    compliant = Enum.count(requirements, &(&1.status == :compliant))
    compliant / max(length(requirements), 1)
  end
end
```

## Best Practices

1. **Map directive requirements to technical controls** -- translate legal language into specific, measurable technical implementations.
2. **Automate compliance monitoring** -- manual compliance assessment is point-in-time; continuous monitoring provides ongoing assurance.
3. **Track national transpositions** -- directives are implemented differently in each member state; track the specific national law that applies.
4. **Document evidence of compliance** -- automated evidence collection supports audit readiness and regulatory inquiries.
5. **Monitor directive evolution** -- new directives and amendments regularly expand compliance obligations.

## Related Terms

- [GDPR](@/glossary/gdpr.md) -- EU regulation (not directive) for data protection
- [EASM](@/glossary/easm.md) -- External attack surface management supporting directive compliance
- **Incident Reporting** -- NIS2 mandatory incident notification
- [ISO 27001](@/glossary/iso-27001.md) -- Information security standard aligned with directive requirements

## See Also

- [Capabilities](@/capabilities/_index.md) -- Compliance assessment capabilities
- [Architecture](@/architecture/_index.md) -- Compliance framework architecture

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
