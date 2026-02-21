+++
title = "Incident Response"
weight = 10
[extra]
category = "security"
description = "Structured approach to detecting, containing, and recovering from security incidents"
related_terms = ["disaster-recovery", "circuit-breaker", "self-healing", "observability", "blue-team"]
+++

## Definition

Incident Response (IR) is a structured, systematic methodology for detecting, analyzing, containing, eradicating, and recovering from security incidents across information systems. It defines organizational roles, communication protocols, escalation paths, evidence preservation procedures, and post-incident review processes designed to minimize damage, reduce recovery time and cost, and capture lessons learned to prevent recurrence. A mature incident response capability transforms security events from unpredictable crises into manageable operational procedures with documented playbooks, rehearsed workflows, and measurable response metrics.

The discipline is governed by established frameworks -- NIST SP 800-61 (Computer Security Incident Handling Guide), SANS Incident Handling Process, ISO 27035 (Information Security Incident Management), and ENISA guidance for EU member states. These frameworks share a common lifecycle model: preparation, detection and analysis, containment-eradication-recovery, and post-incident activity. The distinction between a security event (any observable occurrence) and a security incident (an event that violates security policy or threatens information assets) is fundamental to effective triage, preventing both under-reaction to genuine threats and over-reaction to benign anomalies.

Modern incident response has evolved from a purely human-driven process to a hybrid approach combining automated detection and initial response with human analysis for complex incidents. Security Orchestration, Automation, and Response (SOAR) platforms execute predefined playbooks for common incident types, while human analysts focus on novel threats and strategic decisions. This automation-first approach is essential for platforms operating at scale, where the volume of security events exceeds human processing capacity.

## Overview

The incident response lifecycle consists of four primary phases, each with distinct objectives, activities, and deliverables:

### Phase 1: Preparation

Preparation establishes the organizational foundation for effective incident response before any incident occurs. This includes defining roles and responsibilities, creating and maintaining playbooks, deploying detection infrastructure, conducting training exercises, and establishing communication channels. Preparation quality directly correlates with response effectiveness -- organizations that invest in preparation consistently demonstrate faster mean time to detect (MTTD) and mean time to respond (MTTR).

### Phase 2: Detection and Analysis

Detection involves identifying potential security incidents through monitoring, alerting, and threat intelligence correlation. Analysis determines whether a detected event constitutes an actual incident, assesses its severity and scope, and establishes initial containment priorities. This phase demands the highest analytical rigor, as misclassification wastes resources (false positives) or allows threats to escalate (false negatives).

### Phase 3: Containment, Eradication, and Recovery

Containment prevents the incident from spreading, eradication removes the threat from affected systems, and recovery restores normal operations. Containment strategies range from network isolation (short-term) to system rebuilding (long-term). Evidence preservation during containment is critical for both forensic analysis and potential legal proceedings.

### Phase 4: Post-Incident Activity

Post-incident reviews analyze what happened, why it happened, what worked in the response, and what must improve. Root cause analysis identifies systemic vulnerabilities, and lessons learned feed back into the preparation phase, closing the improvement cycle. Post-incident reports serve as institutional memory, preventing the same incident type from requiring the same response effort twice.

## Technical Details

### Incident Severity Classification

Effective triage requires a consistent severity classification system that drives response urgency and resource allocation:

| Severity | Description | Response Time | Escalation | Example |
|----------|-------------|---------------|------------|---------|
| **Critical (P0)** | Active exploitation, data breach, system compromise | Immediate (minutes) | Executive notification | Active data exfiltration, ransomware deployment |
| **High (P1)** | Confirmed threat, potential for significant damage | < 1 hour | Security lead notification | Successful credential theft, persistent backdoor |
| **Medium (P2)** | Suspicious activity requiring investigation | < 4 hours | Team notification | Unusual access patterns, policy violations |
| **Low (P3)** | Minor policy violation, informational finding | < 24 hours | Ticket creation | Failed brute-force attempt, misconfiguration |

### Detection Methods

| Method | Latency | Coverage | False Positive Rate | Example |
|--------|---------|----------|---------------------|---------|
| **Signature-based** | Real-time | Known threats | Low | IDS/IPS signature match |
| **Anomaly-based** | Near real-time | Unknown threats | Medium-High | Behavioral baseline deviation |
| **Heuristic** | Real-time | Variant threats | Medium | Rule-based pattern matching |
| **Threat intelligence** | Minutes-hours | Known indicators | Low | IoC feed correlation |
| **Human reporting** | Hours-days | Social engineering | Variable | Phishing report, insider report |
| **Quality monitoring** | Continuous | Code/config drift | Low | Quality Floor Guardian alerts |

### Evidence Chain of Custody

Forensic integrity requires maintaining an unbroken chain of custody for all evidence collected during incident response:

| Step | Action | Documentation | Tool |
|------|--------|---------------|------|
| 1 | Identify evidence source | System ID, location, time | Inventory log |
| 2 | Collect and preserve | Forensic image, hash verification | dd, sha256sum |
| 3 | Transport securely | Encrypted transfer, access log | GPG, audit trail |
| 4 | Store securely | Tamper-evident storage, access controls | Evidence locker |
| 5 | Analyze without modification | Work on copies only | Analysis workstation |
| 6 | Report findings | Detailed timeline, methodology | IR report template |

## Implementation in Prismatic Platform

The Prismatic Platform implements automated incident response through the Blue Team defensive agents, the Quality Floor Guardian, and the SEADF self-healing framework:

```elixir
defmodule PrismaticSafety.IncidentResponse do
  @moduledoc """
  Automated incident response engine implementing graduated
  response levels aligned with the NM/ND doctrine.
  """

  use GenServer

  alias PrismaticSafety.QualityFloorGuardian
  alias PrismaticSafety.ViolationProtocol

  @type severity :: :critical | :high | :medium | :low
  @type incident :: %{
    id: String.t(),
    severity: severity(),
    source: atom(),
    description: String.t(),
    detected_at: DateTime.t(),
    evidence: list(map())
  }

  @spec detect_and_respond(map()) :: {:ok, incident()} | {:error, term()}
  def detect_and_respond(event) do
    with {:ok, classified} <- classify_event(event),
         {:ok, incident} <- create_incident(classified),
         :ok <- execute_containment(incident),
         :ok <- notify_stakeholders(incident) do
      {:ok, incident}
    end
  end

  @spec classify_event(map()) :: {:ok, map()} | {:error, :not_incident}
  defp classify_event(event) do
    severity = compute_severity(event)

    if severity != :informational do
      {:ok, Map.put(event, :severity, severity)}
    else
      {:error, :not_incident}
    end
  end

  defp compute_severity(%{quality_score_drop: drop}) when drop > 5 do
    :critical
  end

  defp compute_severity(%{quality_score_drop: drop}) when drop > 2 do
    :high
  end

  defp compute_severity(%{violation_level: level}) when level in [:l3, :l4] do
    :critical
  end

  defp compute_severity(%{violation_level: level}) when level in [:l1, :l2] do
    :medium
  end

  defp compute_severity(_event), do: :low

  defp execute_containment(%{severity: :critical} = incident) do
    QualityFloorGuardian.enter_emergency_mode()
    ViolationProtocol.block_commits()
    broadcast_alert(incident, :all_channels)
    :ok
  end

  defp execute_containment(%{severity: :high} = incident) do
    QualityFloorGuardian.trigger_auto_evolution()
    broadcast_alert(incident, :security_team)
    :ok
  end

  defp execute_containment(incident) do
    log_incident(incident)
    :ok
  end
end
```

### Quality Floor Guardian Integration

The Quality Floor Guardian implements continuous monitoring with automatic escalation, functioning as the platform's primary automated incident detection system:

```elixir
defmodule PrismaticSafety.QualityFloorGuardian do
  @moduledoc """
  Autonomous quality monitoring with incident response triggers.
  Implements graduated response levels per NM/ND doctrine.
  """

  @quality_thresholds %{
    optimal: {99, 100},
    warning: {98, 99},
    critical: {95, 98},
    emergency: {0, 95}
  }

  @spec assess_quality_state(integer()) :: atom()
  def assess_quality_state(score) when score >= 99, do: :optimal
  def assess_quality_state(score) when score >= 98, do: :warning
  def assess_quality_state(score) when score >= 95, do: :critical
  def assess_quality_state(_score), do: :emergency
end
```

## Comparison with Alternatives

| Approach | Prismatic IR | NIST SP 800-61 | SANS Process | SOAR Platform |
|----------|-------------|----------------|--------------|---------------|
| **Automation level** | OTP-native GenServer automation | Framework guidance, implementation varies | Process-focused, tools optional | High automation, playbook-driven |
| **Detection source** | Quality Guardian + Blue Team + NABLA | External tools (IDS, SIEM) | External tools | Integrated detection layer |
| **Response speed** | Sub-second automated, human for complex | Depends on implementation | Depends on training | Seconds for playbook incidents |
| **Quality integration** | Native (13 quality domains monitored) | Separate quality management | Not integrated | Plugin-based |
| **Epistemic rigor** | NABLA confidence scoring, Trinity Gate | Not applicable | Not applicable | Not applicable |
| **Self-healing** | SEADF auto-evolution triggers | Manual remediation | Manual with guides | Automated remediation playbooks |

## Best Practices

1. **Automate Detection, Analyze Manually**: Automated systems excel at detecting known patterns and quality regressions at machine speed. Reserve human analysis for novel incidents, strategic decisions, and post-incident reviews where contextual judgment is essential.

2. **Maintain Runbooks**: Document step-by-step procedures for every known incident type. Runbooks reduce response time by eliminating decision-making overhead during high-pressure situations. Update runbooks after every post-incident review.

3. **Practice Response Workflows**: Conduct regular tabletop exercises and simulated incidents. The Red Team's adversarial scenarios provide realistic practice material for Blue Team responders. Response muscle memory built through practice reduces MTTR.

4. **Preserve Evidence First**: Before attempting remediation, capture forensic evidence. Memory dumps, log snapshots, network captures, and system state should be preserved in their pre-remediation state. Evidence lost during hasty remediation cannot be recovered.

5. **Implement Graduated Response**: Match response intensity to incident severity. Over-response wastes resources and creates operational disruption. Under-response allows threats to escalate. The L1-L4 violation protocol provides a calibrated escalation framework.

6. **Close the Loop**: Every incident must produce a post-incident report with root cause analysis, timeline reconstruction, and concrete improvement actions. The Purple Team's closure analysis ensures that findings from incidents feed back into defensive improvements.

## Use Cases

- **Quality Regression Detection**: The Quality Floor Guardian detects quality score drops across 13 domains and triggers graduated response from monitoring (OPTIMAL) through commit blocking (EMERGENCY), implementing automated incident response for code quality incidents.

- **Security Posture Degradation**: When Prismatic Perimeter detects security rating changes in monitored assets, the incident response system classifies the degradation, assesses impact, and initiates investigation workflows through Blue Team agents.

- **Doctrine Violation Escalation**: L3 and L4 violation protocol events trigger incident response workflows that investigate bypass attempts, incomplete deliveries, and doubt-compromised decisions, escalating to Supreme Review when necessary.

- **Infrastructure Anomaly Response**: BEAM cluster events (node disconnection, process crashes exceeding supervision thresholds, memory pressure) trigger infrastructure incident response with automatic containment through circuit breakers and graceful degradation.

- **OSINT Source Compromise**: When OSINT data sources provide conflicting or degraded intelligence, the incident response system isolates the compromised source, switches to alternative providers, and initiates investigation into the data quality incident.

## Related Concepts

- [Disaster Recovery](@/glossary/disaster-recovery.md) - Extended recovery from catastrophic incidents beyond IR scope
- [Self-Healing](@/glossary/self-healing.md) - Automated recovery reducing incident response burden
- [Blue Team](@/glossary/blue-team.md) - Defensive agents detecting and responding to incidents
- [Observability](@/glossary/observability.md) - Detection capabilities enabling rapid incident identification
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Containment pattern preventing cascade failures
- [Violation Protocol](@/glossary/violation-protocol.md) - L1-L4 escalation levels for doctrine violations
- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) - Autonomous monitoring triggering incident response
- [SEADF](@/glossary/seadf.md) - Self-healing framework providing automated remediation

## See Also

- [Architecture](@/architecture/_index.md) - Incident response architecture and integration patterns
- [Technologies](@/technologies/_index.md) - Detection and response technology stack
- [Capabilities](@/capabilities/_index.md) - Security operations capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)