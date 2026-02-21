+++
title = "Risk Score"
weight = 9
[extra]
category = "security"
description = "Numeric assessment quantifying the security risk of individual assets or findings with confidence levels and evidence chains."
related_terms = ["easm", "attack-surface", "signal-plurality", "confidence-scoring", "nabla-infinity", "provenance-mandatory", "monte-carlo-verification", "epistemic-robustness", "blue-team", "risk-score", "shodan", "censys", "greynoise"]
+++

## Definition

A Risk Score is a numeric value quantifying the security risk associated with a specific asset, finding, or vulnerability. Unlike an aggregate Security Rating (which scores an entire organization on a letter grade from A to F), risk scores apply to individual items: a specific open port, a misconfigured service, an expired certificate, a DNS zone transfer vulnerability. Each score includes a confidence level indicating how certain the assessment is, and an evidence chain linking the score to specific observable data through [provenance mandatory](@/glossary/provenance-mandatory.md) compliance.

Risk scores serve as the atomic building blocks of the Prismatic Perimeter's security assessment system. They are computed from observable evidence using methodology aligned with CVSS (Common Vulnerability Scoring System) principles, adapted for external-only observation. The scores are then aggregated, weighted by asset criticality and finding severity, to produce the overall A-F Security Rating that organizations, compliance officers, and due diligence analysts consume.

The epistemological position embedded in the risk scoring system is that **risk is not a single number but a distribution with uncertainty**. A risk score of 72 with a confidence of 0.95 means something fundamentally different from a risk score of 72 with a confidence of 0.45. The first is a well-evidenced assessment; the second is an educated guess. The Prismatic Platform treats both the score and its confidence as first-class data, ensuring that downstream consumers can distinguish between high-confidence findings and tentative assessments.

## Scoring Methodology

The risk scoring methodology operates on a 0-100 numeric scale, which maps to letter grades for human consumption. The methodology considers multiple dimensions of risk, each contributing to the composite score through a weighted formula.

### Numeric Scale and Grade Mapping

| Score Range | Grade | Interpretation | Typical Characteristics |
|-------------|-------|---------------|------------------------|
| 90-100 | A | Excellent | Minimal exposure, strong controls, current patches |
| 80-89 | B | Good | Minor issues, generally well-maintained |
| 70-79 | C | Adequate | Notable gaps, some outdated services |
| 60-69 | D | Below Average | Significant exposure, multiple findings |
| 0-59 | F | Critical | Severe vulnerabilities, urgent remediation needed |

The alternative scale used in some contexts maps to 300-900 (similar to credit scores), where A = 800-900, B = 700-799, C = 600-699, D = 500-599, F = 300-499. Both scales are supported by the scoring engine, with the 0-100 scale used internally and the 300-900 scale available for external reporting contexts.

### Multi-Dimensional Risk Factors

Individual risk scores are computed from multiple observable dimensions:

| Dimension | Weight | Evidence Sources | Example Findings |
|-----------|--------|-----------------|-----------------|
| **Network Exposure** | 25% | Port scans, service banners | Open database ports, unencrypted services |
| **Cryptographic Posture** | 20% | TLS analysis, certificate inspection | Expired certs, weak ciphers, missing HSTS |
| **Patch Currency** | 20% | Version detection, CVE correlation | Outdated software, known vulnerabilities |
| **Configuration Hygiene** | 15% | Header analysis, DNS records | Missing security headers, SPF/DKIM gaps |
| **Information Leakage** | 10% | Content analysis, metadata inspection | Exposed admin panels, debug endpoints |
| **Reputation Signals** | 10% | Blocklist correlation, abuse databases | IP on blocklists, domain in threat feeds |

```elixir
defmodule PrismaticPerimeter.RiskScoring do
  @moduledoc """
  Computes risk scores from observable evidence with confidence tracking.
  Every score satisfies NABLA axioms: signal plurality, provenance, time decay.
  """

  @type risk_score :: %{
    score: 0..100,
    grade: :a | :b | :c | :d | :f,
    confidence: float(),
    dimensions: map(),
    evidence_chain: [evidence_ref()],
    computed_at: DateTime.t()
  }

  @dimension_weights %{
    network_exposure: 0.25,
    cryptographic_posture: 0.20,
    patch_currency: 0.20,
    configuration_hygiene: 0.15,
    information_leakage: 0.10,
    reputation_signals: 0.10
  }

  @spec compute(asset_id(), [finding()]) :: {:ok, risk_score()} | {:error, term()}
  def compute(asset_id, findings) do
    with {:ok, dimensions} <- score_dimensions(findings),
         {:ok, confidence} <- compute_confidence(findings),
         {:ok, composite} <- weighted_composite(dimensions) do
      {:ok, %{
        score: composite,
        grade: score_to_grade(composite),
        confidence: confidence,
        dimensions: dimensions,
        evidence_chain: extract_evidence_chain(findings),
        computed_at: DateTime.utc_now()
      }}
    end
  end

  defp score_to_grade(score) when score >= 90, do: :a
  defp score_to_grade(score) when score >= 80, do: :b
  defp score_to_grade(score) when score >= 70, do: :c
  defp score_to_grade(score) when score >= 60, do: :d
  defp score_to_grade(_score), do: :f

  defp weighted_composite(dimensions) do
    composite =
      @dimension_weights
      |> Enum.reduce(0.0, fn {dim, weight}, acc ->
        dim_score = Map.get(dimensions, dim, 100)
        acc + dim_score * weight
      end)
      |> round()

    {:ok, min(100, max(0, composite))}
  end
end
```

## EASM Security Ratings

In the context of [External Attack Surface Management](@/glossary/easm.md), risk scores aggregate into Security Ratings that provide a holistic view of an organization's external security posture. The aggregation follows a hierarchical structure:

```
Organization Security Rating (A-F)
|
+-- Domain Risk Scores
|   +-- example.com: 82 (B)
|   +-- api.example.com: 67 (D)
|   +-- mail.example.com: 91 (A)
|
+-- IP Range Risk Scores
|   +-- 203.0.113.0/24: 75 (C)
|   +-- 198.51.100.0/24: 88 (B)
|
+-- Certificate Risk Scores
|   +-- *.example.com: 95 (A)
|   +-- legacy.example.com: 42 (F)
|
+-- Service Risk Scores
    +-- HTTPS (443): 90 (A)
    +-- SMTP (25): 71 (C)
    +-- MySQL (3306): 23 (F) -- exposed database!
```

The aggregation applies asset criticality weighting: a finding on a primary domain weighs more than the same finding on a development subdomain. A critical production database scores higher impact than a staging environment. This weighting ensures that the aggregate Security Rating reflects the actual risk profile rather than being skewed by numerous but inconsequential findings on non-critical assets.

## NABLA-Backed Confidence

Every risk score in the Prismatic Platform satisfies [NABLA Infinity](@/glossary/nabla-infinity.md) axiom requirements, which fundamentally distinguishes Prismatic's risk scoring from conventional security rating services:

| NABLA Axiom | Application to Risk Scoring | Enforcement |
|-------------|---------------------------|-------------|
| **[Signal Plurality](@/glossary/signal-plurality.md)** | Minimum 2 independent sources must confirm a finding before it affects the score | HARD -- single-source findings quarantined |
| **[Contradiction Preservation](@/glossary/contradiction-preservation.md)** | If one scanner finds a vulnerability and another does not, both results are preserved | HARD -- contradiction reduces confidence |
| **[Time Decay](@/glossary/time-decay.md)** | Scan results older than 30 days receive progressively reduced weight | HARD -- stale findings decay toward neutral |
| **[Provenance Mandatory](@/glossary/provenance-mandatory.md)** | Every score traces back to specific scan data through documented evidence chain | HARD -- unprovenanced scores rejected |
| **Source Independence** | Scores from [Shodan](@/glossary/shodan.md), [Censys](@/glossary/censys.md), and [GreyNoise](@/glossary/greynoise.md) are weighted by source independence | SOFT -- correlated sources discounted |

The confidence calculation incorporates all axiom compliance factors:

```
confidence = base_confidence
  * signal_plurality_factor      (1.0 if 2+ sources, 0.5 if 1 source)
  * contradiction_factor         (1.0 if no contradictions, 0.7-0.9 if contradictions exist)
  * time_decay_factor            (1.0 if fresh, decays by ~2% per week)
  * source_independence_factor   (1.0 if fully independent, reduced for correlated sources)
```

This approach means that a risk score's confidence naturally degrades over time, with contradictory evidence, or with insufficient source diversity. Consumers of the score can filter by confidence threshold: a compliance report might require confidence >= 0.80, while an alert dashboard might display findings at confidence >= 0.50.

## Monte Carlo Validation

For critical risk assessments (organizations being evaluated for acquisition, regulatory compliance, or strategic partnership), the platform applies [Monte Carlo verification](@/glossary/monte-carlo-verification.md) to validate risk score distributions. Rather than producing a single point estimate, Monte Carlo simulation produces a probability distribution of likely risk scores.

The simulation process:

1. **Evidence Sampling**: For each finding, sample from the confidence distribution (accounting for measurement uncertainty, source reliability, and temporal decay)
2. **Weight Perturbation**: Apply random perturbation to dimension weights within validated ranges (reflecting uncertainty in the weighting model itself)
3. **Aggregation**: Compute the composite score for each Monte Carlo trial
4. **Distribution Analysis**: After 10,000+ trials, analyze the resulting score distribution

The output includes:

| Metric | Description | Example |
|--------|-------------|---------|
| **Mean Score** | Average across all trials | 73.2 |
| **Median Score** | 50th percentile | 74 |
| **95% CI Lower** | 2.5th percentile | 68 |
| **95% CI Upper** | 97.5th percentile | 79 |
| **Grade Probability** | Probability of each grade | C: 72%, B: 18%, D: 10% |

This probabilistic approach is particularly valuable for due diligence, where a point estimate of "C grade" is less useful than knowing "72% probability of C, 18% probability of B, 10% probability of D." The Monte Carlo distribution captures the uncertainty inherent in external-only observation.

## Due Diligence Application

Risk scores in the due diligence context serve a specific purpose: enabling informed decisions about business relationships (acquisitions, partnerships, vendor selection) by quantifying the target's external security posture. The due diligence use case imposes additional requirements beyond standard security monitoring:

| Requirement | Implementation | Rationale |
|-------------|---------------|-----------|
| **Point-in-time snapshot** | Scores computed from evidence gathered within a defined assessment window | Due diligence conclusions must reference a specific date |
| **Comparative benchmarking** | Scores include industry percentile ranking | "Grade C" means different things in different industries |
| **Trend analysis** | Historical score trajectory over available data points | Improving or degrading posture matters for risk assessment |
| **Finding materiality** | Risk findings classified by materiality (critical/major/minor) | Not all findings are material to a business decision |
| **Remediation cost estimation** | Findings include estimated effort to remediate | Informs negotiation and due diligence valuation adjustments |

## Relationship to Confidence Scoring

[Confidence scoring](@/glossary/confidence-scoring.md) and risk scoring are related but distinct concepts in the Prismatic Platform:

| Dimension | Risk Score | Confidence Score |
|-----------|-----------|-----------------|
| **What it measures** | How risky is this asset/finding? | How certain are we about this claim? |
| **Scale** | 0-100 (higher = more secure) | 0.0-1.0 (higher = more certain) |
| **Subject** | An asset, finding, or organization | A belief, claim, or assessment |
| **Governed by** | Security rating methodology | [NABLA Infinity](@/glossary/nabla-infinity.md) axioms |
| **Can be uncertain?** | Yes -- that is what the confidence score indicates | No -- confidence is itself the measure of uncertainty |

Every risk score carries a confidence score. The risk score says "this port is dangerous" (how risky). The confidence score says "we are 87% certain of this assessment" (how sure). Together, they provide both the assessment and the meta-assessment of that assessment's reliability.

## Relationship to Epistemic Robustness

[Epistemic robustness](@/glossary/epistemic-robustness.md) measures how well a risk score withstands adversarial challenge. A risk score is epistemically robust if it would survive [Red Team](@/glossary/red-team.md) epistemic attacks: truth distortion, confidence manipulation, signal poisoning, drift induction, and salience hijacking.

The [Blue Team](@/glossary/blue-team.md) continuously validates risk score robustness through:

- **Signal aggregation**: Verifying that multiple independent sources support each finding
- **Drift detection**: Monitoring for gradual, sub-threshold changes that could manipulate scores
- **Authentication boundary monitoring**: Ensuring that data sources have not been compromised
- **Evidence synthesis**: Producing structured evidence artifacts rather than simple alert-based assessments

Risk scores that fail epistemic robustness checks are flagged with reduced confidence and routed to [Purple Team](@/glossary/purple-team.md) for synthesis and verification before being published.

## Related Terms

- [EASM](@/glossary/easm.md) -- External Attack Surface Management producing items to score
- [Attack Surface](@/glossary/attack-surface.md) -- The total collection of assets being scored
- [Confidence Scoring](@/glossary/confidence-scoring.md) -- Meta-assessment of risk score reliability
- [Signal Plurality](@/glossary/signal-plurality.md) -- NABLA axiom requiring multiple evidence sources
- [Provenance Mandatory](@/glossary/provenance-mandatory.md) -- NABLA axiom requiring traceable evidence chains
- [NABLA Infinity](@/glossary/nabla-infinity.md) -- Epistemic framework governing risk score evidence quality
- [Monte Carlo Verification](@/glossary/monte-carlo-verification.md) -- Statistical validation of score distributions
- [Epistemic Robustness](@/glossary/epistemic-robustness.md) -- Measure of score resilience to epistemic attack
- [Blue Team](@/glossary/blue-team.md) -- Defensive team validating risk score integrity
- [Shodan](@/glossary/shodan.md) -- External scanner providing network exposure evidence
- [Censys](@/glossary/censys.md) -- External scanner providing certificate and service evidence
- [GreyNoise](@/glossary/greynoise.md) -- External scanner providing internet noise context
- [Contradiction Preservation](@/glossary/contradiction-preservation.md) -- NABLA axiom handling conflicting scan results

## See Also

- [Architecture](@/architecture/_index.md) -- Platform security architecture
- [Technologies](@/technologies/_index.md) -- Scanning and assessment technology details
- [Capabilities](@/capabilities/_index.md) -- Platform risk assessment capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)