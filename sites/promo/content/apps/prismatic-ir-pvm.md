+++
title = "Prismatic IR PVM"
weight = 74
[extra]
icon = "shield-check"
color = "red"
description = "Incident Response with Patch and Vulnerability Management"
category = "Security"
files = "170"
status = "Development"
+++

## Overview

Prismatic IR [PVM](@/glossary/pvm.md) provides integrated [Incident Response](@/glossary/incident-response.md) with Patch and Vulnerability Management capabilities. It tracks discovered vulnerabilities from initial detection through remediation, manages patching workflows with SLA enforcement, and coordinates incident response activities when vulnerabilities are actively exploited. The module bridges the critical gap between vulnerability discovery and remediation execution that organizations frequently struggle with.

The system implements the full incident response lifecycle -- detect, contain, eradicate, and recover -- with automated playbook execution for common incident types. Each incident maintains a complete evidence chain with custody tracking, enabling post-incident forensic analysis and regulatory compliance reporting. Vulnerability data is enriched with [CVSS](https://www.first.org/cvss/) scoring, asset mapping, and patch availability monitoring to support risk-based prioritization decisions.

By integrating vulnerability management directly with incident response, IR PVM eliminates the organizational silos that typically delay remediation. When [Prismatic Detection Engine](@/apps/prismatic-detection-engine.md) identifies active exploitation of a known vulnerability, IR PVM automatically escalates the vulnerability to incident status and initiates the appropriate response playbook.

## Architecture

```
Vulnerability Sources → Vulnerability Registry → Risk Prioritization
        ↓                       ↓                        ↓
  CVE Feeds              Asset Mapping            CVSS Scoring
  Scanner Results        Patch Availability        SLA Tracking
  OSINT Intelligence     Remediation Plans         Compliance
        ↓                       ↓                        ↓
Detection Engine → Incident Creation → Playbook Execution → Recovery
                         ↓                    ↓
                   Evidence Collection    Post-Incident Review
```

The architecture uses [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md)s to manage long-running incident workflows as stateful processes. Each active incident runs under its own supervised process, ensuring that a crash in one incident workflow cannot affect others.

## Key Features

### Vulnerability Management
- Vulnerability tracking from discovery through verified remediation
- CVSS v3.1 scoring with environmental and temporal adjustments
- Asset-vulnerability mapping with blast radius analysis
- Patch availability monitoring with vendor advisory integration

### Incident Response
- Full incident lifecycle management (detect, contain, eradicate, recover)
- Playbook execution engine for common incident types
- Evidence collection with cryptographic chain of custody
- Post-incident review with lessons-learned tracking and pattern extraction

### Patch Management
- Patch deployment tracking with verification testing
- SLA enforcement for remediation timelines by severity class
- Exception management for deferred patches with risk acceptance documentation
- Compliance reporting on patch status across asset inventory

## Usage

```elixir
# Track a new vulnerability with asset mapping
{:ok, vuln} = PrismaticIrPvm.track_vulnerability(%{
  cve: "CVE-2025-12345",
  assets: ["server-01", "server-02"],
  severity: :critical,
  cvss_score: 9.8
})

# Create incident from detected exploitation
{:ok, incident} = PrismaticIrPvm.create_incident(%{
  type: :exploitation,
  vulnerability: "CVE-2025-12345",
  affected_assets: ["server-01"],
  evidence: [network_capture, log_entries]
})

# Execute containment playbook
{:ok, _} = PrismaticIrPvm.execute_playbook(incident, :containment)

# Generate compliance report
{:ok, report} = PrismaticIrPvm.compliance_report(window: :last_quarter)
```

## Integration Points

- **[Prismatic Detection Engine](@/apps/prismatic-detection-engine.md)** -- Triggers incident creation on active exploitation detection
- **[Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md)** -- Vulnerability data feeds into [security rating](@/glossary/security-rating.md) computation
- **[Prismatic OSINT Network](@/apps/prismatic-osint-network.md)** -- External vulnerability intelligence enrichment
- **[Prismatic Compliance](@/apps/prismatic-compliance.md)** -- [Compliance framework](@/glossary/compliance-framework.md) integration for remediation reporting

## Related Components

- [Prismatic IR PVM Web](@/apps/prismatic-ir-pvm-web.md) -- [LiveView](@/glossary/liveview.md) dashboard for incident and vulnerability management
- [Prismatic Safety](@/apps/prismatic-safety.md) -- Platform safety constraints applied to incident response actions
- [Prismatic Audit](@/apps/prismatic-audit.md) -- Immutable [audit trail](@/glossary/audit-trail.md) for all incident response activities

## Related Agents

- [GitLab Security Specialist Agent](@/agents/gitlab-security-specialist-agent.md) -- Coordinates security vulnerability tracking and remediation workflows across CI/CD pipelines
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages incident alert severity classification, escalation timers, and notification routing
- [Deployment Commander Agent](@/agents/deployment-commander-agent.md) -- Orchestrates patch deployment workflows and rollback procedures during incident recovery

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Enables immediate detection of active exploitation and incident status tracking
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Automated playbook execution and system recovery during incident response cycles
- [Color Teams](@/capabilities/color-teams.md) -- Adversarial-defensive synthesis for vulnerability assessment and incident simulation
