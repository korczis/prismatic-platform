+++
title = "Penetration Testing"
weight = 58
[extra]
category = "security"
description = "Authorized simulated attack testing system defenses by actively exploiting vulnerabilities"
related_terms = ["vulnerability-assessment", "red-team", "cyber-threat-intelligence", "easm", "color-teams"]
+++

## Definition

Penetration testing (pen testing) is an authorized, simulated cyberattack against a system, network, or application to evaluate its security defenses by actively attempting to exploit vulnerabilities. Unlike vulnerability assessment, which identifies and catalogs weaknesses without exploitation, penetration testing validates whether identified vulnerabilities are actually exploitable and measures the real-world impact of a successful breach. Pen tests follow structured methodologies encompassing reconnaissance, scanning, exploitation, post-exploitation, and reporting, and require explicit written authorization from the system owner before execution.

The discipline originated in military and government contexts during the 1960s and 1970s when "tiger teams" were formed to test the physical and electronic security of defense installations. Today, penetration testing is a cornerstone of enterprise security programs, required by compliance frameworks including PCI DSS, SOC 2, and ISO 27001, and recommended by NIST, OWASP, and national cybersecurity agencies worldwide.

## Overview

Penetration testing exists on a spectrum between automated vulnerability scanning and full adversarial simulation (red teaming). Vulnerability scanners identify known weaknesses through signature matching and configuration checks. Red teams simulate persistent advanced threats over extended periods with broader scope. Penetration testing occupies the middle ground: it actively exploits vulnerabilities within a defined scope and timeframe, providing evidence of exploitability without the extended duration and operational complexity of full red team engagements.

The value of penetration testing lies in its empirical nature. Theoretical vulnerability assessments can produce false positives (flagging vulnerabilities that are not exploitable in context) and miss chained exploits (where individually low-risk vulnerabilities combine into critical attack paths). Penetration testing resolves both issues by demonstrating actual exploitation, providing unambiguous evidence of risk that drives remediation prioritization.

Modern penetration testing extends beyond traditional network and application boundaries to encompass cloud infrastructure, API security, mobile applications, IoT devices, and -- critically for the Prismatic Platform -- epistemic systems where the "attack surface" includes belief formation, evidence evaluation, and confidence calibration.

## Technical Details

### Testing Methodology Phases

```
Phase 1: Pre-Engagement
  |-- Scope definition and authorization
  |-- Rules of engagement (ROE) agreement
  |-- Communication plan and escalation contacts
  |-- Legal and compliance documentation

Phase 2: Reconnaissance
  |-- Passive: OSINT, DNS enumeration, certificate transparency
  |-- Active: Port scanning, service fingerprinting, technology detection
  |-- Output: Target inventory, technology stack, potential entry points

Phase 3: Vulnerability Analysis
  |-- Automated scanning (Nessus, OpenVAS, Sobelow)
  |-- Manual analysis of application logic
  |-- Vulnerability correlation and prioritization
  |-- Output: Vulnerability catalog with exploitability assessment

Phase 4: Exploitation
  |-- Attempt exploitation of identified vulnerabilities
  |-- Chain multiple low-severity findings into high-impact attacks
  |-- Document each successful exploitation with evidence
  |-- Maintain stealth where scope permits (test detection capabilities)

Phase 5: Post-Exploitation
  |-- Assess access gained (lateral movement potential)
  |-- Identify sensitive data accessible from compromised position
  |-- Evaluate persistence mechanisms available
  |-- Document business impact of successful compromise

Phase 6: Reporting
  |-- Executive summary with business risk context
  |-- Technical findings with reproduction steps
  |-- Remediation recommendations prioritized by risk
  |-- Evidence (screenshots, logs, network captures)
```

### Testing Types

| Type | Knowledge | Scope | Simulates |
|------|-----------|-------|-----------|
| **Black Box** | No prior knowledge | External attacker perspective | Unknown external threat |
| **White Box** | Full source code and architecture | Comprehensive security review | Insider threat, code audit |
| **Gray Box** | Partial knowledge (credentials, docs) | Authenticated user perspective | Compromised credential scenario |
| **Network** | Infrastructure focus | Hosts, services, protocols | Network-level attacks |
| **Web Application** | Application focus | OWASP Top 10 categories | Application-layer attacks |
| **API** | Interface focus | Endpoints, authentication, data | API abuse, injection |
| **Social Engineering** | Human focus | Phishing, pretexting | Human-targeted attacks |
| **Physical** | Facility focus | Access controls, hardware | Physical breach scenarios |

### Epistemic Penetration Testing

The Prismatic Platform extends traditional penetration testing into the epistemic domain -- testing the integrity of knowledge systems, reasoning pipelines, and decision-making processes:

```elixir
defmodule PrismaticDark.EpistemicPenTest do
  @moduledoc """
  Epistemic penetration testing framework for testing the
  integrity of knowledge systems and reasoning pipelines.
  All operations execute in sandboxed environments only.
  """

  @type test_vector :: %{
    target: :belief_formation | :evidence_evaluation | :confidence_calibration,
    technique: :truth_distortion | :signal_poisoning | :drift_induction,
    severity: :low | :medium | :high | :critical,
    preconditions: [String.t()],
    expected_defense: String.t()
  }

  @spec execute_test(test_vector(), sandbox :: map()) ::
          {:ok, :defended | :partial_bypass | :full_bypass, map()}
  def execute_test(vector, sandbox) do
    with :ok <- verify_sandbox_isolation(sandbox),
         :ok <- verify_synthetic_data(sandbox),
         {:ok, result} <- run_attack_vector(vector, sandbox) do
      {:ok, classify_result(result), result.evidence}
    end
  end

  defp verify_sandbox_isolation(%{network_access: false, data_source: :synthetic_only}), do: :ok
  defp verify_sandbox_isolation(_), do: {:error, :safety_violation}

  defp verify_synthetic_data(%{data_source: :synthetic_only}), do: :ok
  defp verify_synthetic_data(_), do: {:error, :non_synthetic_data}
end
```

## Implementation in Prismatic Platform

The Prismatic Platform's penetration testing capability operates through the Color-Team security architecture, with the Red Team serving as the primary offensive testing unit:

**Red Team Agents**: The four Red Team agents (`red-commander`, `red-epistemic-attacker`, `red-drift-inducer`, `red-scenario-generator`) simulate penetration testing scenarios within sandboxed environments using synthetic data exclusively. The `red-epistemic-attacker` specializes in truth distortion and source poisoning, while the `red-drift-inducer` tests sub-threshold drift attacks that would evade conventional detection.

**Sandbox Isolation**: All penetration testing operations execute in `PrismaticDark.Sandbox` with strict safety constraints: no network access, synthetic data only, mandatory ethics checks every 10-15 seconds, and immutable audit logging for every operation.

**Purple Team Integration**: Penetration test findings flow from Red Team to Purple Team for synthesis with Blue Team defensive intelligence. Purple Team evaluates findings against a 4-condition closure protocol, ensuring that identified vulnerabilities are not prematurely dismissed.

**Perimeter EASM Testing**: Prismatic Perimeter performs automated external security assessments that incorporate penetration testing principles -- actively probing discovered assets for exploitable conditions rather than merely cataloging open ports and services.

```elixir
defmodule PrismaticPerimeter.SecurityProbe do
  @moduledoc """
  Active security probing for discovered external assets.
  Tests for common exploitable conditions without destructive actions.
  """

  @spec probe_asset(String.t(), keyword()) :: {:ok, [finding()]} | {:error, term()}
  def probe_asset(domain, opts \\ []) do
    probes = [
      {:tls_weakness, probe_tls_configuration(domain)},
      {:header_missing, probe_security_headers(domain)},
      {:open_redirect, probe_redirect_behavior(domain)},
      {:information_disclosure, probe_error_responses(domain)},
      {:cors_misconfiguration, probe_cors_policy(domain)}
    ]

    findings =
      probes
      |> Enum.filter(fn {_type, result} -> result != :secure end)
      |> Enum.map(fn {type, details} ->
        %{type: type, severity: classify_severity(type), details: details}
      end)

    {:ok, findings}
  end
end
```

## Comparison with Alternatives

| Approach | Active Exploitation | Duration | Scope | Output |
|----------|-------------------|----------|-------|--------|
| **Penetration Testing** | Yes | Days to weeks | Defined scope | Exploitation evidence + remediation |
| **Vulnerability Assessment** | No | Hours to days | Broad scan | Vulnerability catalog |
| **Red Team Exercise** | Yes | Weeks to months | Organization-wide | Comprehensive attack narrative |
| **Bug Bounty** | Yes (external) | Ongoing | Public scope | Individual vulnerability reports |
| **DAST Scanning** | Partial (automated) | Minutes to hours | Application endpoints | Automated findings |
| **SAST Analysis** | No | Minutes | Source code | Code-level weakness catalog |

## Best Practices

**Authorization First**: Never conduct penetration testing without explicit written authorization. Document scope, rules of engagement, testing windows, and emergency contacts before beginning any testing activity.

**Scope Discipline**: Define clear boundaries for what systems, techniques, and data are in scope. Out-of-scope testing creates legal liability and can cause unintended service disruption.

**Evidence Preservation**: Document every step of exploitation with screenshots, command outputs, network captures, and timestamps. Findings without reproducible evidence are disputed during remediation discussions.

**Risk-Based Prioritization**: Focus testing effort on high-value targets and likely attack paths rather than attempting exhaustive coverage. A skilled tester exploiting the most likely attack chain provides more value than scanning every endpoint superficially.

**Safe Exploitation**: Prefer non-destructive exploitation techniques that demonstrate vulnerability without causing data loss or service disruption. Denial-of-service testing requires explicit scope inclusion and production safeguards.

**Remediation Verification**: After vulnerabilities are remediated, retest to confirm fixes are effective. A finding is not closed until exploitation no longer succeeds under the same conditions.

## Use Cases

**Compliance Validation**: Meeting PCI DSS, SOC 2, or ISO 27001 requirements for periodic penetration testing of internet-facing systems and internal network segments.

**Pre-Release Security**: Testing new application features, API endpoints, or infrastructure changes before production deployment to identify exploitable vulnerabilities.

**Incident Response Preparedness**: Simulating realistic attack scenarios to test detection capabilities, response procedures, and recovery processes.

**Epistemic System Validation**: Testing the Prismatic Platform's NABLA Infinity axioms under adversarial conditions to verify that signal plurality, contradiction preservation, and confidence thresholds resist manipulation.

**Supply Chain Assessment**: Evaluating the security posture of third-party components, APIs, and services that the platform depends on.

**Merger and Acquisition Due Diligence**: Assessing the security posture of target organizations before integration, identifying risks that could affect the combined entity.

## Related Concepts

- [Vulnerability Assessment](@/glossary/vulnerability-assessment.md) - Discovery phase preceding exploitation testing
- [Red Team](@/glossary/red-team.md) - Adversarial simulation agents conducting pen test scenarios
- [Purple Team](@/glossary/purple-team.md) - Synthesis hub integrating pen test findings with defenses
- [Blue Team](@/glossary/blue-team.md) - Defensive team whose controls are validated by pen testing
- [Cyber Threat Intelligence](@/glossary/cyber-threat-intelligence.md) - Intelligence informing test scenarios
- [Color Teams](@/glossary/color-teams.md) - Six-team security operations framework
- [OWASP](@/glossary/owasp.md) - Testing methodology standards for web application pen testing
- [EASM](@/glossary/easm.md) - External attack surface discovery informing pen test scope

## See Also

- [Architecture](@/architecture/_index.md) - Security testing architecture
- [Technologies](@/technologies/_index.md) - Security tooling stack

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)