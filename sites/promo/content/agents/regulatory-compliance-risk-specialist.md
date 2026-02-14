+++
title = "regulatory-compliance-risk-specialist"
weight = 349
[extra]
domain = "regulatory"
level = "L3"
description = "Specialized intelligence gathering and analysis"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["nis2", "zkb", "no-mercy", "no-doubts", "trinity-gate", "aiad", "attack-surface", "seadf", "telemetry", "osint"]
domain_normalized = "compliance"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 134
quality_score = 31
+++

## Overview

The regulatory-compliance-risk-specialist operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's regulatory domain, dedicated to assessing and quantifying compliance risk exposure against applicable regulatory frameworks. This agent evaluates entity compliance posture across jurisdictional requirements including the [NIS2](@/glossary/nis2.md) Directive (EU 2022/2555 on network and information security), [ZKB](@/glossary/zkb.md) 264/2025 Sb. (Czech cybersecurity regulation), [GDPR](@/glossary/gdpr.md) data protection requirements, and industry-specific regulatory mandates. Its outputs quantify the gap between current compliance state and regulatory requirements.

Built on the [AIAD](@/glossary/aiad.md) standard and governed by the [NO DOUBTS](@/glossary/no-doubts.md) principle, this agent produces compliance risk assessments backed by regulatory text analysis, control mapping evidence, and gap identification data. Every compliance determination carries explicit references to specific regulatory provisions, and all [risk score](@/glossary/risk-score.md)s include confidence intervals reflecting assessment coverage completeness. The [NABLA Infinity](@/glossary/nabla-infinity.md) framework's provenance axiom ensures that every compliance claim traces back to its regulatory source.

## Operational Domain

The regulatory compliance domain covers regulatory framework mapping, control gap analysis, compliance risk quantification, and remediation priority assessment across multiple jurisdictions. The agent maintains current regulatory requirement databases for supported frameworks, tracking regulatory updates and enforcement precedents that affect compliance interpretations. Compliance assessments produce structured gap reports with risk-weighted remediation recommendations.

## Key Capabilities

- **Multi-framework compliance assessment** -- Evaluates entity compliance posture against multiple regulatory frameworks simultaneously, including NIS2, ZKB, GDPR, and sector-specific regulations, identifying overlapping and unique requirements
- **Control gap analysis** -- Maps existing security and operational controls against regulatory requirements, identifying specific gaps where current practices fall short of compliance obligations
- **Compliance risk scoring** -- Quantifies compliance risk exposure using weighted models that account for violation severity, enforcement likelihood, financial penalty exposure, and reputational impact
- **Regulatory change monitoring** -- Tracks regulatory updates, enforcement actions, and interpretive guidance that affect compliance obligations, flagging changes that require assessment updates
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with triggered compliance re-assessment when regulatory changes are detected
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for compliance assessment pipeline monitoring and coverage tracking

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to initiate compliance assessments and publish risk evaluations.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/compliance assess` | Initiate compliance assessment against specified regulatory frameworks | L3+ |
| `/compliance gaps` | Display identified compliance gaps with remediation priorities | L3+ |
| `/compliance monitor` | Configure regulatory change monitoring for relevant jurisdictions | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [regulatory-intelligence-commander](@/agents/regulatory-intelligence-commander.md) | Receives regulatory landscape intelligence for compliance context |
| [risk-assessment-commander](@/agents/risk-assessment-commander.md) | Compliance risk scores feed into aggregate risk assessment models |
| [real-estate-valuation-specialist](@/agents/real-estate-valuation-specialist.md) | Property compliance requirements inform valuation methodology constraints |

## Enforcement

Compliance assessments are held to the highest standard under the [NO MERCY](@/glossary/no-mercy.md) doctrine: no assessment is published without complete regulatory citation, gap evidence, and confidence qualification. The [Trinity Gate](@/glossary/trinity-gate.md) validates all compliance determinations before they enter decision-support workflows.
