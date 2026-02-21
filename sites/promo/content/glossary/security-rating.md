+++
title = "Security Rating"
weight = 26
[extra]
description = "A-F grading system with numeric scores (300-900) for organization security posture"
category = "security"
related_app = "prismatic-perimeter"
related_terms = ["easm", "nis2", "zkb", "risk-score", "greynoise", "shodan"]
+++

## Definition and Overview

A Security Rating is a quantified assessment of an organization's external security posture, expressed as a dual-scale metric combining a letter grade (A through F) with a numeric score ranging from 300 to 900. The rating synthesizes evidence from multiple security dimensions -- asset discovery, vulnerability assessment, configuration analysis, certificate management, DNS hygiene, and compliance posture -- into a single actionable metric that enables rapid comparison across organizations, supply chains, and industry benchmarks.

Security ratings emerged in the cybersecurity industry as a response to the opacity of organizational security posture. Before rating systems, assessing a vendor's or partner's security required expensive audits, lengthy questionnaires, and subjective evaluation. Security ratings provide an objective, continuously updated, evidence-based assessment that can be computed without the target organization's cooperation, using only externally observable data. This external-only approach is both the primary strength and the primary limitation of security ratings.

The Prismatic Platform's Security Rating system, implemented within [Prismatic Perimeter](@/apps/prismatic-perimeter.md), competes with commercial platforms such as BitSight, Black Kite, and SecurityScorecard. It differentiates through integration with EU and Czech compliance frameworks (NIS2 and ZKB), evidence-based scoring with explicit confidence levels, and the epistemic rigor of the NABLA Infinity framework ensuring that ratings are grounded in plural, independent evidence sources rather than single-signal assessments.

## Technical Deep Dive

### Dual-Scale Rating System

The rating system uses two complementary scales:

| Grade | Numeric Range | Interpretation | Typical Posture |
|-------|--------------|----------------|-----------------|
| A | 800-900 | Excellent | Proactive security program, rapid patching, strong controls |
| B | 700-799 | Good | Solid security with minor gaps, reasonable patch cadence |
| C | 600-699 | Adequate | Basic security measures, some gaps in coverage |
| D | 500-599 | Below Average | Significant gaps, slow remediation, compliance issues |
| F | 300-499 | Poor | Critical vulnerabilities, missing basic controls |

### Rating Computation Engine

The rating aggregates scores from multiple security dimensions, each weighted by impact:

```elixir
defmodule PrismaticPerimeter.Rating.Engine do
  @moduledoc """
  Computes security ratings from multi-dimensional evidence.
  Produces both letter grade and numeric score with confidence.
  """

  @type rating :: %{
    grade: :A | :B | :C | :D | :F,
    score: 300..900,
    confidence: float(),
    industry_percentile: non_neg_integer(),
    dimensions: %{atom() => dimension_score()},
    evidence_count: non_neg_integer(),
    last_updated: DateTime.t()
  }

  @type dimension_score :: %{
    dimension: atom(),
    score: float(),
    weight: float(),
    evidence: [evidence_item()],
    confidence: float()
  }

  @type evidence_item :: %{
    source: String.t(),
    finding: String.t(),
    severity: :critical | :high | :medium | :low | :info,
    timestamp: DateTime.t(),
    confidence: float()
  }

  @dimensions [
    %{name: :network_security, weight: 0.20, sources: [:shodan, :censys, :nmap]},
    %{name: :patching_cadence, weight: 0.15, sources: [:cve_scan, :version_detection]},
    %{name: :dns_health, weight: 0.10, sources: [:dns_enumeration, :spf_dkim_dmarc]},
    %{name: :certificate_management, weight: 0.15, sources: [:cert_transparency, :ssl_scan]},
    %{name: :application_security, weight: 0.15, sources: [:header_analysis, :waf_detection]},
    %{name: :email_security, weight: 0.10, sources: [:spf, :dkim, :dmarc, :bimi]},
    %{name: :reputation, weight: 0.05, sources: [:greynoise, :abuseipdb]},
    %{name: :compliance, weight: 0.10, sources: [:nis2_check, :zkb_check]}
  ]

  @spec compute(String.t(), [evidence_item()]) :: {:ok, rating()} | {:error, term()}
  def compute(domain, evidence) do
    dimension_scores =
      @dimensions
      |> Enum.map(fn dim ->
        relevant_evidence = filter_evidence(evidence, dim.sources)
        score = calculate_dimension_score(relevant_evidence)
        confidence = calculate_confidence(relevant_evidence)

        {dim.name, %{
          dimension: dim.name,
          score: score,
          weight: dim.weight,
          evidence: relevant_evidence,
          confidence: confidence
        }}
      end)
      |> Map.new()

    weighted_score = calculate_weighted_score(dimension_scores)
    grade = score_to_grade(weighted_score)
    overall_confidence = calculate_overall_confidence(dimension_scores)

    {:ok, %{
      grade: grade,
      score: round(weighted_score),
      confidence: overall_confidence,
      industry_percentile: calculate_percentile(weighted_score),
      dimensions: dimension_scores,
      evidence_count: length(evidence),
      last_updated: DateTime.utc_now()
    }}
  end

  defp score_to_grade(score) when score >= 800, do: :A
  defp score_to_grade(score) when score >= 700, do: :B
  defp score_to_grade(score) when score >= 600, do: :C
  defp score_to_grade(score) when score >= 500, do: :D
  defp score_to_grade(_score), do: :F

  defp calculate_weighted_score(dimension_scores) do
    dimension_scores
    |> Enum.map(fn {_name, dim} -> dim.score * dim.weight end)
    |> Enum.sum()
    |> max(300)
    |> min(900)
  end
end
```

### Evidence Collection Pipeline

Security ratings require evidence from multiple independent sources, enforcing the NABLA Infinity signal plurality axiom:

```elixir
defmodule PrismaticPerimeter.Rating.EvidenceCollector do
  @moduledoc """
  Collects evidence from multiple sources for rating computation.
  Enforces signal plurality - minimum 2 independent sources per dimension.
  """

  @spec collect(String.t()) :: {:ok, [evidence_item()]} | {:error, term()}
  def collect(domain) do
    collectors = [
      {&collect_dns_evidence/1, :dns},
      {&collect_certificate_evidence/1, :certificates},
      {&collect_network_evidence/1, :network},
      {&collect_application_evidence/1, :application},
      {&collect_email_evidence/1, :email},
      {&collect_reputation_evidence/1, :reputation},
      {&collect_compliance_evidence/1, :compliance}
    ]

    results =
      collectors
      |> Task.async_stream(fn {collector, _type} -> collector.(domain) end,
           max_concurrency: 4,
           timeout: 30_000)
      |> Enum.flat_map(fn
        {:ok, {:ok, evidence}} -> evidence
        {:ok, {:error, _reason}} -> []
        {:exit, _reason} -> []
      end)

    # Enforce signal plurality
    if adequate_signal_plurality?(results) do
      {:ok, results}
    else
      {:error, :insufficient_signal_plurality}
    end
  end

  defp adequate_signal_plurality?(evidence) do
    sources = evidence |> Enum.map(& &1.source) |> Enum.uniq()
    length(sources) >= 2
  end
end
```

### Confidence Scoring

Every rating includes a confidence level indicating how reliable the assessment is, based on evidence quantity, quality, and freshness:

```elixir
defmodule PrismaticPerimeter.Rating.ConfidenceCalculator do
  @moduledoc """
  Calculates confidence levels for security ratings based on
  evidence quality, quantity, freshness, and source independence.
  """

  @spec calculate(list()) :: float()
  def calculate(evidence) do
    quantity_factor = quantity_confidence(length(evidence))
    freshness_factor = freshness_confidence(evidence)
    independence_factor = source_independence(evidence)

    (quantity_factor * 0.3 + freshness_factor * 0.3 + independence_factor * 0.4)
    |> Float.round(3)
    |> max(0.0)
    |> min(1.0)
  end

  defp quantity_confidence(count) when count >= 50, do: 1.0
  defp quantity_confidence(count) when count >= 20, do: 0.8
  defp quantity_confidence(count) when count >= 10, do: 0.6
  defp quantity_confidence(count) when count >= 5, do: 0.4
  defp quantity_confidence(_count), do: 0.2

  defp freshness_confidence(evidence) do
    now = DateTime.utc_now()

    evidence
    |> Enum.map(fn e ->
      age_hours = DateTime.diff(now, e.timestamp, :hour)
      cond do
        age_hours < 24 -> 1.0
        age_hours < 168 -> 0.8
        age_hours < 720 -> 0.5
        true -> 0.2
      end
    end)
    |> then(fn scores -> Enum.sum(scores) / max(length(scores), 1) end)
  end
end
```

## Architecture and Implementation

### Rating Dimensions

Each dimension evaluates a specific aspect of the external security posture:

| Dimension | Weight | Evidence Sources | Key Indicators |
|-----------|--------|-----------------|----------------|
| Network Security | 20% | Shodan, Censys, Nmap | Open ports, exposed services, firewall posture |
| Patching Cadence | 15% | CVE scan, version detection | Time-to-patch, known vulnerabilities, EOL software |
| DNS Health | 10% | DNS enumeration, SPF/DKIM/DMARC | Zone security, DNSSEC, mail authentication |
| Certificate Mgmt | 15% | CT logs, SSL scan | Expiry, chain validity, key strength, HSTS |
| Application Security | 15% | Header analysis, WAF detection | Security headers, CSP, WAF presence |
| Email Security | 10% | SPF, DKIM, DMARC, BIMI | Mail authentication, spoofing protection |
| Reputation | 5% | GreyNoise, AbuseIPDB | IP reputation, abuse reports, blocklisting |
| Compliance | 10% | NIS2, ZKB checks | Regulatory compliance posture |

### Compliance Integration

Security ratings integrate NIS2 and ZKB compliance posture directly into the scoring model:

```elixir
defmodule PrismaticPerimeter.Rating.ComplianceIntegration do
  @moduledoc """
  Integrates NIS2 and ZKB compliance assessment into security ratings.
  Compliance posture affects the overall rating score.
  """

  @spec assess_compliance(String.t(), [atom()]) :: {:ok, compliance_result()} | {:error, term()}
  def assess_compliance(domain, frameworks) do
    results =
      Enum.map(frameworks, fn
        :nis2 -> {assess_nis2(domain), :nis2}
        :zkb -> {assess_zkb(domain), :zkb}
      end)

    compliance_score =
      results
      |> Enum.map(fn {{:ok, result}, _framework} -> result.score end)
      |> then(fn scores -> Enum.sum(scores) / max(length(scores), 1) end)

    {:ok, %{
      frameworks: Map.new(results, fn {{:ok, r}, f} -> {f, r} end),
      overall_compliance_score: compliance_score,
      gaps: extract_gaps(results),
      recommendations: generate_recommendations(results)
    }}
  end
end
```

## Usage in Prismatic Platform

### API Usage

```elixir
# Discover attack surface and compute rating
{:ok, surface} = PrismaticPerimeter.discover("example.com")

# Get security rating
{:ok, rating} = PrismaticPerimeter.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72, confidence: 0.85}

# Assess compliance alongside rating
{:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb])
```

### Dashboard Routes

| Route | Purpose |
|-------|---------|
| `/perimeter` | Main dashboard with rating overview |
| `/perimeter/assets` | Asset inventory with security scores |
| `/perimeter/compliance` | Detailed compliance assessment |
| `/perimeter/easm` | Advanced EASM dashboard |

## Best Practices

1. **Treat ratings as indicators, not absolutes**. A security rating summarizes externally observable posture. Internal security controls, incident response capability, and security culture are not visible externally.

2. **Monitor rating trends, not snapshots**. A B-rated organization improving toward A is in better shape than an A-rated organization trending toward B.

3. **Always check confidence levels**. A rating with low confidence (< 0.6) has insufficient evidence for reliable assessment. Collect more evidence before making decisions based on the rating.

4. **Cross-reference multiple rating providers**. Different providers weight dimensions differently. Using Prismatic alongside BitSight or SecurityScorecard provides a more complete picture.

5. **Address critical findings first**. Focus on findings in the Network Security and Patching Cadence dimensions, which have the highest weight and represent the greatest risk.

## Common Pitfalls

- **Optimizing for the rating rather than security**: Organizations sometimes fix only the issues that affect their rating while ignoring internal security gaps. The rating is a proxy for security, not security itself.

- **Ignoring the compliance dimension**: For organizations subject to NIS2 or ZKB, the compliance dimension can significantly affect the overall rating. Address compliance gaps systematically.

- **Treating all dimensions equally**: Dimensions have different weights for a reason. A critical finding in Network Security (20% weight) has four times the impact of a reputation issue (5% weight).

- **Not considering evidence freshness**: Stale evidence produces unreliable ratings. Ensure evidence collection runs regularly to maintain rating accuracy.

## Related Concepts

- [EASM](@/glossary/easm.md) -- The system producing security ratings through external scanning
- [NIS2 Directive](@/glossary/nis2.md) -- EU compliance factor influencing ratings
- [ZKB](@/glossary/zkb.md) -- Czech compliance factor influencing ratings
- [Signal Plurality](@/glossary/signal-plurality.md) -- NABLA axiom enforcing multi-source evidence
- [Confidence Threshold](@/glossary/confidence-threshold.md) -- Rating confidence methodology
- [HAWKEYE](@/glossary/hawkeye.md) -- Visitor intelligence contributing to security posture
- [Risk Score](@/glossary/risk-score.md) -- Per-finding risk quantification within rating dimensions

## See Also

- [prismatic_perimeter](../../../apps/prismatic_perimeter/README.md) -- EASM application producing A-F security ratings
- [prismatic_perimeter_core](../../../apps/prismatic_perimeter_core/README.md) -- Rating engine core logic
- [prismatic_compliance](../../../apps/prismatic_compliance/README.md) -- Compliance assessment linked to security ratings
- [prismatic_osint_core](../../../apps/prismatic_osint_core/README.md) -- OSINT data feeding rating calculations
- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Apps](@/apps/_index.md) -- Application directory including Prismatic Perimeter

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)