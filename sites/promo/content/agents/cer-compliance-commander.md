+++
title = "cer-compliance-commander"
weight = 66
[extra]
domain = "compliance"
level = "L3"
description = "Strategic commander for Czech Critical Entity Resilience (CER) compliance operations, enabling organizations to meet requirements of:"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["nis2", "zkb", "no-mercy", "no-doubts", "trinity-gate", "aiad", "attack-surface", "telemetry", "ecto", "lean4"]
domain_normalized = "compliance"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 420
quality_score = 62
+++

## Overview

The CER Compliance Commander operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Compliance domain of the Prismatic Platform. This agent serves as the strategic authority for Czech Critical Entity Resilience (CER) compliance operations, enabling organizations to meet the requirements of the EU [NIS2](@/glossary/nis2.md) Directive (2022/2555), Czech [ZKB](@/glossary/zkb.md) 264/2025 Sb., [GDPR](@/glossary/gdpr.md), and related regulatory frameworks governing critical infrastructure protection.

Compliance in the Czech regulatory landscape presents unique challenges due to the intersection of EU-wide directives with national implementation specifics. The CER Compliance Commander maintains current knowledge of both layers, translating abstract directive requirements into concrete technical controls that can be verified, audited, and reported. This agent coordinates screening operations, risk assessments, and evidence collection to produce audit-ready compliance documentation that satisfies both Czech and European regulatory authorities.

## Operational Domain

The Compliance domain addresses all regulatory obligations applicable to critical entities operating within Czech and EU jurisdictions. This includes continuous compliance monitoring, gap analysis against evolving regulatory requirements, and coordination of remediation efforts when compliance gaps are identified. The CER Compliance Commander serves as the domain's strategic authority, coordinating specialist agents for screening and assessment tasks.

## Key Capabilities

- **Multi-framework compliance assessment** performing automated gap analysis across NIS2, ZKB, CER, and GDPR requirements simultaneously with unified reporting
- **Automated audit preparation** collecting, organizing, and validating evidence artifacts that satisfy regulatory auditor expectations for completeness and traceability
- **Employee and supplier screening** coordinating background verification through Czech [registry](@/glossary/registry-otp.md) integration with configurable risk scoring thresholds
- **Regulatory change tracking** monitoring legislative updates in both Czech and EU jurisdictions to proactively identify new compliance obligations
- **Risk scoring and prioritization** quantifying compliance gaps by severity and regulatory penalty exposure to focus remediation efforts effectively
- **Evidence chain management** maintaining cryptographically verifiable provenance for all compliance evidence from collection through audit presentation

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [employee-screening-specialist](@/agents/employee-screening-specialist.md) | Screening Operations | Executes employee background verification against Czech registries |
| [supplier-vetting-specialist](@/agents/supplier-vetting-specialist.md) | Supply Chain | Performs supplier due diligence and risk assessment for CER compliance |
| [cer-screening-specialist](@/agents/cer-screening-specialist.md) | Domain Specialist | Handles specialized CER screening workflows and evidence collection |

## Enforcement

Compliance operations operate under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine with enhanced rigor. No compliance assessment is finalized without [Trinity Gate](@/glossary/trinity-gate.md) validation ensuring structural consistency of evidence, logical consistency of conclusions, and [formal verification](@/glossary/formal-verification.md) of critical controls. Incomplete compliance reports are treated as L3 violations subject to mandatory restart. The NABLA [Provenance Mandatory](@/glossary/provenance-mandatory.md) axiom requires every compliance finding to be traceable to its regulatory source.
