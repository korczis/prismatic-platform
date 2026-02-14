+++
title = "Prismatic CER"
weight = 72
[extra]
icon = "document-check"
color = "blue"
description = "Compliance and Evidence Repository for regulatory audit trail management"
category = "Compliance"
files = "105"
status = "Development"
+++

## Overview

Prismatic CER (Compliance and Evidence Repository) provides structured storage and management of compliance evidence, audit artifacts, and regulatory documentation. It supports [NIS2](@/glossary/nis2.md), [GDPR](@/glossary/gdpr.md), and custom [compliance framework](@/glossary/compliance-framework.md)s by maintaining a tamper-proof repository of evidence collected from platform operations. In regulated industries, the ability to demonstrate compliance is as important as being compliant -- CER ensures the platform can produce auditable evidence chains for any compliance claim at any time.

The repository is designed around the concept of evidence chains. Each piece of evidence is linked to specific regulatory requirements, tagged with collection metadata (source, timestamp, collector identity, confidence level), and stored with a cryptographic hash that enables tamper detection. When an auditor requests evidence for a specific NIS2 article or GDPR obligation, CER can produce a complete chain showing what was collected, when, from which source, and how it relates to the requirement.

CER also performs continuous gap analysis. By mapping collected evidence against the complete set of requirements for active compliance frameworks, it identifies areas where evidence is missing, stale, or insufficient. This proactive approach means compliance gaps are discovered and remediated during normal operations rather than during audit preparation, when the pressure to produce evidence often leads to rushed and incomplete documentation.

## Architecture

CER is structured around three core components. The **Evidence Store** is a [PostgreSQL](@/glossary/postgresql.md)-backed repository with content-addressable storage using SHA-256 hashes for tamper detection. Each evidence record includes the raw artifact, structured metadata, framework mapping, and a hash chain linking it to related evidence. The **Framework [Registry](@/glossary/registry-otp.md)** maintains definitions of supported compliance frameworks (NIS2, GDPR, [ZKB](@/glossary/zkb.md)) with their requirement hierarchies, evidence mapping templates, and assessment criteria. The **Assessment Engine** continuously evaluates collected evidence against framework requirements, producing compliance scores and gap reports.

An Auditor Portal implemented as a [Phoenix LiveView](@/glossary/phoenix-liveview.md) dashboard at `/compliance` provides read-only access to evidence chains, compliance reports, and gap analysis for authorized reviewers.

## Key Features

### Evidence Management
- Structured evidence collection with classification by framework, requirement, and evidence type
- Tamper-proof storage using SHA-256 content hashing with hash chain verification
- Evidence lifecycle tracking through collection, review, approval, and archival stages
- Automated evidence collection from platform operations via event hooks on other modules

### Framework Support
- NIS2 Directive (EU 2022/2555) evidence mapping for all Article 21 requirements
- GDPR compliance documentation covering data processing records and impact assessments
- ZKB 264/2025 Sb. Czech cybersecurity requirements with Czech-language report generation
- Custom framework definition allowing organizations to define internal compliance standards

### Audit Support
- Complete [audit trail](@/glossary/audit-trail.md) with evidence chains linking claims to source artifacts
- Compliance report generation in PDF, HTML, and structured JSON formats
- Gap analysis with remediation tracking and responsible party assignment
- Auditor access portal with granular permissions and activity logging

## Usage

```elixir
# Store compliance evidence with full metadata
PrismaticCer.store_evidence(%{
  framework: :nis2,
  requirement: "Article 21.2(a)",
  evidence_type: :policy_document,
  document: document_binary,
  metadata: %{
    collected_at: DateTime.utc_now(),
    collector: "automated:perimeter_scan",
    confidence: 0.95,
    description: "Risk analysis policy document for network security"
  }
})

# Generate a comprehensive compliance report
{:ok, report} = PrismaticCer.compliance_report(:nis2,
  format: :pdf,
  sections: [:executive_summary, :requirement_mapping, :gap_analysis],
  as_of: ~D[2026-01-31])

# Run gap analysis for a specific framework
{:ok, gaps} = PrismaticCer.gap_analysis(:nis2)
# => %{total_requirements: 45, evidenced: 38, gaps: 7,
#      compliance_score: 84.4, critical_gaps: ["Article 21.2(e)", ...]}

# Verify evidence chain integrity
{:ok, :verified} = PrismaticCer.verify_chain(evidence_id)
```

## Integration Points

CER collects evidence from across the platform. [Prismatic Perimeter](@/apps/prismatic-perimeter.md) contributes security assessment artifacts, [Prismatic Override](@/apps/prismatic-override.md) provides audit logs for emergency actions, and [Prismatic Narrative](@/apps/prismatic-narrative.md) generates formatted reports that become evidence documents. The [Prismatic Presales](@/apps/prismatic-presales.md) module uses CER to demonstrate compliance capabilities during customer engagements. [Prismatic Compression](@/apps/prismatic-compression.md) manages retention and archival of older evidence according to CER-defined policies.

## Related Components

- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) -- Security posture assessments stored as compliance evidence
- [Prismatic Override](@/apps/prismatic-override.md) -- Emergency action audit logs for incident compliance
- [Prismatic Narrative](@/apps/prismatic-narrative.md) -- Intelligence reports stored as compliance documentation
- [Prismatic Compression](@/apps/prismatic-compression.md) -- Evidence archival with retention policy enforcement

## Related Agents

- [CER Compliance Commander](@/agents/cer-compliance-commander.md) -- Orchestrates compliance evidence collection and gap remediation campaigns
- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures all compliance claims carry verifiable evidence chains
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews compliance architecture for regulatory alignment

## Related Capabilities

- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Provenance mandatory axiom ensures all evidence is traceable to source
- [Trinity Gate](@/capabilities/trinity-gate.md) -- Formal verification of compliance claim consistency
- [AIAD Compliance](@/capabilities/aiad-compliance.md) -- Platform-wide compliance standard enforcement across all modules
