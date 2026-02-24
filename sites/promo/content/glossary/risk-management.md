+++
title = "Risk Management"
weight = 50

[extra]
description = "The systematic process of identifying, assessing, prioritizing, and mitigating risks to organizational assets, operations, and compliance posture."
category = "security"
related_terms = ["remediation", "triage", "security-rating", "compliance", "sla", "threat-feed"]
tags = ["risk-management", "security", "compliance", "assessment", "mitigation", "governance"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Risk management in Prismatic Platform quantifies threats through evidence-based scoring, automated compliance assessment, and continuous security rating computation."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Risk Management", "security", "compliance", "assessment", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Risk Management - Prismatic Platform"
word_count = 870
see_also = ["capabilities", "architecture"]
+++

## Definition

**Risk management** is the continuous process of identifying potential threats, assessing their likelihood and impact, implementing controls to reduce risk to acceptable levels, and monitoring the effectiveness of those controls over time. It transforms uncertainty into structured decision-making, enabling organizations to allocate resources where they have the greatest risk-reduction impact.

In the Prismatic Platform context, risk management operates at two levels: internal (platform quality, code security, infrastructure reliability) and external (client-facing attack surface assessment, compliance monitoring, security rating computation through the Perimeter EASM system).

## Technical Deep Dive

Risk assessment quantifies risk using the formula: Risk = Likelihood * Impact. Each variable is scored on a defined scale, producing a risk score that enables prioritized remediation. The Prismatic Perimeter system uses a more sophisticated model that incorporates asset criticality, vulnerability severity, exploit availability, exposure duration, and compensating controls.

Security ratings (A-F grades, 300-900 numeric scores) aggregate individual risk findings into an overall organizational risk posture. The rating algorithm weights findings by severity, recency, and category, producing a score comparable across organizations and over time.

Compliance frameworks (NIS2, ZKB) define specific risk management requirements: regular risk assessments, documented controls, incident response procedures, and supply chain risk evaluation. The platform's compliance assessment module maps these requirements to verifiable evidence and identifies gaps.

## Usage in Prismatic Platform

The Perimeter EASM system performs continuous risk assessment of external attack surfaces. Asset discovery identifies exposed resources, vulnerability scanning evaluates their security posture, and risk scoring produces prioritized findings. The security rating dashboard provides executives with a real-time view of organizational risk posture.

Internally, the Quality Floor Guardian acts as a risk management system for code quality, detecting and preventing quality regressions that could introduce security vulnerabilities or reliability failures.

## Code Examples

```elixir
defmodule PrismaticPerimeter.RiskScoring do
  @moduledoc """
  Computes risk scores for discovered vulnerabilities.
  Combines likelihood and impact with asset criticality.
  """

  @type risk_level :: :critical | :high | :medium | :low | :info
  @type finding :: %{
    severity: float(),
    exploitability: float(),
    asset_criticality: float(),
    exposure_days: non_neg_integer(),
    compensating_controls: list(String.t())
  }

  @spec calculate_risk(finding()) :: {float(), risk_level()}
  def calculate_risk(finding) do
    base_score = finding.severity * finding.exploitability * finding.asset_criticality
    time_factor = min(finding.exposure_days / 30, 3.0)
    control_reduction = length(finding.compensating_controls) * 0.1

    final_score = max(base_score * (1 + time_factor * 0.2) * (1 - control_reduction), 0)
    level = classify_risk(final_score)

    {Float.round(final_score, 2), level}
  end

  defp classify_risk(score) when score >= 9.0, do: :critical
  defp classify_risk(score) when score >= 7.0, do: :high
  defp classify_risk(score) when score >= 4.0, do: :medium
  defp classify_risk(score) when score >= 1.0, do: :low
  defp classify_risk(_), do: :info

  @spec aggregate_rating(list({float(), risk_level()})) :: %{grade: atom(), score: non_neg_integer()}
  def aggregate_rating(risks) do
    weighted_sum = Enum.reduce(risks, 0.0, fn {score, _level}, acc -> acc + score end)
    count = max(length(risks), 1)
    avg_risk = weighted_sum / count

    numeric_score = round(900 - avg_risk * 60)
    grade = score_to_grade(numeric_score)

    %{grade: grade, score: max(numeric_score, 300)}
  end

  defp score_to_grade(s) when s >= 800, do: :A
  defp score_to_grade(s) when s >= 700, do: :B
  defp score_to_grade(s) when s >= 600, do: :C
  defp score_to_grade(s) when s >= 500, do: :D
  defp score_to_grade(_), do: :F
end
```

## Best Practices

1. **Quantify risk with evidence** -- subjective risk assessments are unreliable; use measurable indicators and defined scoring criteria.
2. **Prioritize by risk score, not by discovery order** -- limited remediation resources must address the highest-risk findings first.
3. **Reassess continuously** -- risk is dynamic; new vulnerabilities, changing threat landscapes, and infrastructure changes require ongoing evaluation.
4. **Track risk trends over time** -- improving or degrading risk posture is more informative than a point-in-time snapshot.
5. **Map to compliance requirements** -- risk management activities should directly address framework requirements (NIS2, ZKB, GDPR).

## Related Terms

- [Remediation](@/glossary/remediation.md) -- the corrective actions that reduce identified risks
- **Triage** -- the prioritization process within risk management
- [Security Rating](@/glossary/security-rating.md) -- the aggregate risk score for an organization
- **Threat Feed** -- external intelligence that informs risk assessment

## See Also

- [Perimeter EASM](/capabilities/) -- external attack surface risk assessment
- [Compliance Assessment](/architecture/) -- regulatory risk management

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
