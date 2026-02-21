+++
title = "HAWKEYE"
weight = 72
[extra]
description = "Visitor Intelligence system with behavioral analysis and threat detection"
category = "security"
related_app = "prismatic-visitor-intelligence"
related_terms = ["easm", "osint", "threat-intelligence", "color-teams", "blue-team", "security-rating"]
+++

## Definition

HAWKEYE is the Prismatic Platform's Visitor Intelligence system, a comprehensive security subsystem that performs real-time behavioral analysis of web visitors, correlates visitor patterns with threat intelligence feeds, and provides continuous security posture awareness. The system combines technical fingerprinting, behavioral profiling, session analysis, and Open Source Intelligence (OSINT) enrichment to classify visitors across a risk spectrum and detect potential threats before they can exploit vulnerabilities in the platform's attack surface.

At its core, HAWKEYE operates on the principle that meaningful security insight comes not from isolated data points but from the fusion of multiple behavioral and technical signals. A single HTTP request reveals little about intent, but when correlated with fingerprint data, navigation patterns, request timing, geolocation intelligence, and known threat indicators, a comprehensive visitor profile emerges. This multi-signal approach aligns with the NABLA Infinity framework's Signal Plurality axiom, which mandates a minimum of two independent signals before establishing any belief about visitor classification.

The name HAWKEYE reflects the system's role as the platform's vigilant observer -- maintaining constant surveillance of visitor activity while operating invisibly to legitimate users. Unlike traditional Web Application Firewalls (WAFs) that operate on static rule sets, HAWKEYE employs adaptive behavioral models that evolve as threat landscapes change, providing defense-in-depth through intelligence rather than mere pattern matching.

## Overview

Visitor Intelligence represents a paradigm shift from reactive security (blocking known bad actors) to proactive security (understanding visitor intent through behavioral analysis). Traditional security tools operate at the network or application layer, inspecting individual requests against signature databases. HAWKEYE operates at the intelligence layer, building composite visitor profiles that enable nuanced risk assessment.

The system processes visitor interactions through a multi-stage pipeline. Raw HTTP traffic is first subjected to technical fingerprinting -- extracting browser characteristics, TLS parameters, HTTP header patterns, and JavaScript-derived device properties. This technical profile is then enriched with geolocation data, ASN information, IP reputation scores, and OSINT-derived threat intelligence. Behavioral analysis tracks navigation patterns, request timing distributions, form interaction sequences, and session anomalies to distinguish between human visitors, automated scrapers, vulnerability scanners, and sophisticated adversaries.

HAWKEYE's classification engine assigns visitors to risk categories (benign, suspicious, malicious, unknown) with associated confidence scores. These classifications feed into the platform's broader security ecosystem, providing visitor-level signals that inform access control decisions, rate limiting policies, and incident response workflows. The system's integration with the Color Team security architecture ensures that HAWKEYE findings are consumed by Blue Team defensive agents, correlated by Purple Team synthesis operations, and tested against Red Team adversarial scenarios.

## Technical Details

### Fingerprinting Architecture

HAWKEYE employs a layered fingerprinting approach that combines passive and active techniques to build robust visitor profiles resistant to spoofing:

| Layer | Technique | Signals Extracted | Spoofing Difficulty |
|-------|-----------|-------------------|---------------------|
| **Network** | TCP/IP analysis | OS fingerprint, MTU, TTL, window size | Medium |
| **TLS** | JA3/JA3S fingerprinting | TLS client hello parameters, cipher suites | High |
| **HTTP** | Header analysis | User-Agent, Accept-Language, encoding preferences | Low |
| **Browser** | JavaScript probing | Canvas fingerprint, WebGL renderer, fonts, plugins | Medium-High |
| **Behavioral** | Interaction analysis | Mouse movement, keystroke dynamics, scroll patterns | Very High |

### Signal Processing Pipeline

```
Raw Traffic --> Technical Fingerprint --> OSINT Enrichment --> Behavioral Analysis
                     |                        |                       |
                     v                        v                       v
              Device Profile          Threat Context           Intent Assessment
                     |                        |                       |
                     +------------------------+-----------------------+
                                              |
                                              v
                                    Composite Risk Score
                                    (confidence-weighted)
                                              |
                                              v
                                    Classification Decision
                                    [benign|suspicious|malicious|unknown]
```

### Behavioral Profiling Models

HAWKEYE uses statistical models to distinguish between visitor categories based on behavioral patterns:

| Behavior | Human Pattern | Bot Pattern | Scanner Pattern |
|----------|---------------|-------------|-----------------|
| **Request timing** | Variable, Poisson-distributed | Fixed intervals, burst patterns | Rapid sequential |
| **Navigation** | Follows link structure, backtracking | Systematic crawl, no backtracking | Targeted endpoint probing |
| **Mouse movement** | Bezier curves, micro-corrections | None or linear | None |
| **Session duration** | Minutes to hours, variable | Seconds to minutes, predictable | Seconds, systematic |
| **Error responses** | Rare, accidental | Moderate, systematic | High, intentional |

## Implementation in Prismatic Platform

HAWKEYE is implemented in the `prismatic_visitor_intelligence` application within the Prismatic Platform's umbrella architecture. The system leverages OTP design patterns for concurrent visitor processing, fault-tolerant data collection, and real-time classification:

```elixir
defmodule PrismaticVisitorIntelligence.Classifier do
  @moduledoc """
  Visitor classification engine combining technical fingerprints,
  behavioral signals, and OSINT enrichment into risk assessments.
  """

  use GenServer

  alias PrismaticVisitorIntelligence.Fingerprint
  alias PrismaticVisitorIntelligence.BehaviorAnalyzer
  alias PrismaticVisitorIntelligence.OSINTEnricher
  alias PrismaticVisitorIntelligence.RiskScorer

  @type risk_category :: :benign | :suspicious | :malicious | :unknown
  @type classification :: %{
    category: risk_category(),
    confidence: float(),
    signals: list(map()),
    fingerprint_id: String.t()
  }

  @spec classify_visitor(map()) :: {:ok, classification()} | {:error, term()}
  def classify_visitor(visitor_data) do
    with {:ok, fingerprint} <- Fingerprint.extract(visitor_data),
         {:ok, enrichment} <- OSINTEnricher.enrich(fingerprint),
         {:ok, behavior} <- BehaviorAnalyzer.analyze(visitor_data.session),
         {:ok, score} <- RiskScorer.compute(fingerprint, enrichment, behavior) do
      classification = %{
        category: categorize(score),
        confidence: score.confidence,
        signals: score.contributing_signals,
        fingerprint_id: fingerprint.id
      }

      emit_telemetry(:classification, classification)
      {:ok, classification}
    end
  end

  defp categorize(%{risk_score: score}) when score < 0.2, do: :benign
  defp categorize(%{risk_score: score}) when score < 0.5, do: :suspicious
  defp categorize(%{risk_score: score}) when score < 0.8, do: :malicious
  defp categorize(_score), do: :unknown

  defp emit_telemetry(event, data) do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, event],
      %{timestamp: System.monotonic_time()},
      data
    )
  end
end
```

### GDPR-Compliant Data Handling

HAWKEYE implements privacy-by-design principles to comply with GDPR requirements while maintaining intelligence effectiveness:

```elixir
defmodule PrismaticVisitorIntelligence.Privacy do
  @moduledoc """
  GDPR-compliant data handling for visitor intelligence.
  Implements data minimization, retention controls, and anonymization.
  """

  @retention_period_days 30
  @anonymization_fields [:ip_address, :user_agent, :cookies]

  @spec anonymize_visitor_data(map()) :: map()
  def anonymize_visitor_data(visitor_data) do
    visitor_data
    |> hash_identifiers()
    |> strip_pii()
    |> apply_retention_metadata()
  end

  @spec purge_expired_records() :: {:ok, non_neg_integer()}
  def purge_expired_records do
    cutoff = DateTime.add(DateTime.utc_now(), -@retention_period_days, :day)

    {count, _} =
      PrismaticVisitorIntelligence.Repo.delete_all(
        from(v in VisitorRecord, where: v.inserted_at < ^cutoff)
      )

    {:ok, count}
  end
end
```

## Comparison with Alternatives

| Feature | HAWKEYE | Traditional WAF | Commercial Bot Detection | SIEM Integration |
|---------|---------|----------------|--------------------------|------------------|
| **Behavioral analysis** | Multi-signal fusion with confidence scoring | Rule-based pattern matching | Machine learning models | Log correlation |
| **OSINT enrichment** | 250+ providers via GARDEN | IP reputation lists only | Limited threat feeds | External feed integration |
| **Privacy compliance** | GDPR-by-design, data minimization | Varies by vendor | Varies, often opaque | Depends on SIEM |
| **Integration depth** | Native OTP, Color Team, NABLA | Plugin/middleware | SDK/JavaScript tag | Log forwarding |
| **Real-time classification** | Sub-second, confidence-weighted | Millisecond, binary allow/deny | Seconds, score-based | Minutes to hours |
| **Epistemic rigor** | NABLA axiom compliance, provenance tracking | None | Proprietary models | Correlation rules |

HAWKEYE's primary differentiator is its integration with the Prismatic Platform's epistemic infrastructure. Unlike commercial alternatives that produce opaque risk scores, HAWKEYE classifications carry full provenance metadata, confidence levels, and contributing signal attribution -- enabling analysts to understand not just what was decided but why, satisfying the NABLA framework's Provenance Mandatory axiom.

## Best Practices

1. **Signal Plurality Compliance**: Never classify a visitor based on a single signal. HAWKEYE enforces the NABLA Signal Plurality axiom by requiring at least two independent signals before establishing any risk assessment. A suspicious IP address alone is insufficient; it must be correlated with behavioral anomalies, fingerprint inconsistencies, or OSINT threat indicators.

2. **Graduated Response**: Implement proportional responses to risk classifications. Benign visitors receive unrestricted access, suspicious visitors face enhanced monitoring and CAPTCHA challenges, and malicious visitors are rate-limited or blocked. Avoid binary allow/deny decisions that create false positive cascading.

3. **Continuous Model Calibration**: Regularly validate classification accuracy against ground truth data. False positive rates above 1% indicate model drift requiring recalibration. The Quality Floor Guardian monitors classification accuracy as a quality metric.

4. **Privacy-First Architecture**: Collect only the minimum data necessary for classification. Anonymize or hash personal identifiers at the collection point, not as an afterthought. Implement automatic data purging based on configurable retention periods.

5. **OSINT Source Diversity**: Maintain diverse OSINT enrichment sources to avoid single-source dependency. The GARDEN knowledge base provides access to 250+ providers, but active source rotation ensures continued intelligence quality even when individual providers experience outages or data quality degradation.

## Use Cases

- **Attack Surface Protection**: HAWKEYE identifies reconnaissance activity (port scanning, directory enumeration, vulnerability probing) by detecting scanner behavioral patterns. Early detection enables proactive defense before exploitation attempts occur.

- **Bot Management**: Distinguishes between beneficial bots (search engine crawlers, monitoring services) and malicious bots (scrapers, credential stuffers, spam bots) through behavioral fingerprinting that goes beyond User-Agent string analysis.

- **Threat Intelligence Correlation**: Visitor IP addresses, ASNs, and behavioral patterns are correlated with known threat actor infrastructure through OSINT enrichment, enabling attribution of reconnaissance to specific threat groups or campaigns.

- **Compliance Monitoring**: HAWKEYE provides audit trails of visitor activity that satisfy NIS2 and ISO 27001 requirements for access monitoring and incident detection. Classification decisions are logged with full provenance for regulatory review.

- **Blue Team Signal Feed**: HAWKEYE's real-time visitor classifications feed directly into the Blue Team's `blue-signal-aggregator` agent, providing the visitor intelligence dimension of the platform's multi-layered defensive posture. Suspicious visitor patterns trigger Blue Team investigation workflows.

- **Security Rating Input**: Visitor intelligence contributes to the platform's overall security rating calculation, where the volume and sophistication of detected threats against an asset influences its risk score in the Prismatic Perimeter EASM system.

## Related Concepts

- [EASM](@/glossary/easm.md) - External attack surface management complementing HAWKEYE's visitor-facing intelligence
- [OSINT](@/glossary/osint.md) - Intelligence methodology providing visitor data enrichment sources
- [Threat Intelligence](@/glossary/threat-intelligence.md) - Structured threat data providing visitor classification context
- [Blue Team](@/glossary/blue-team.md) - Defensive team consuming HAWKEYE's visitor signal feed
- [Security Rating](@/glossary/security-rating.md) - Overall security posture score incorporating visitor intelligence
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework governing classification confidence requirements
- [Signal Plurality](@/glossary/signal-plurality.md) - NABLA axiom requiring multiple signals for visitor classification
- [Color Teams](@/glossary/color-teams.md) - Security operations framework integrating HAWKEYE intelligence
- [GDPR](@/glossary/gdpr.md) - Privacy regulation governing HAWKEYE's data handling practices

## See Also

- [prismatic_visitor_intelligence](../../../apps/prismatic_visitor_intelligence/README.md) -- HAWKEYE visitor intelligence application
- [prismatic_hawkeye](../../../apps/prismatic_hawkeye/README.md) -- HAWKEYE core engine
- [prismatic_hawkeye_web](../../../apps/prismatic_hawkeye_web/README.md) -- HAWKEYE web dashboard
- [prismatic_perimeter](../../../apps/prismatic_perimeter/README.md) -- Complementary EASM for external posture
- [prismatic_osint_core](../../../apps/prismatic_osint_core/README.md) -- OSINT enrichment for visitor profiles
- [prismatic_tracking](../../../apps/prismatic_tracking/README.md) -- Behavioral tracking infrastructure
- [Architecture](@/architecture/_index.md) -- Platform security architecture
- [Capabilities](@/capabilities/_index.md) -- Security and intelligence capabilities overview

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)