+++
title = "Certification"
weight = 50
[extra]
description = "Professional credential validation process that verifies an individual's or system's compliance with established standards and competency requirements"
category = "governance"
related_terms = ["competency", "compliance", "assessment", "credential", "completion"]
complexity_level = "beginner"
platform_integration = "supporting"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["certification", "credential", "professional development", "compliance", "validation", "glossary", "Prismatic Platform"]
tags = ["glossary", "governance", "compliance"]
quality_score = 75
see_also = ["capabilities", "academy"]
image = "/images/sections/glossary.png"
image_alt = "Certification - Prismatic Platform"
+++

## Definition & Overview

Certification is a formal process through which an individual, system, or organization demonstrates compliance with a defined set of standards, competencies, or requirements. Unlike informal assessments, certification carries institutional weight -- it represents a verified, auditable claim that specific criteria have been met. In information security and software engineering, certifications range from personal credentials (CISSP, OSCP, AWS Solutions Architect) to system-level attestations (ISO 27001, SOC 2 Type II, Common Criteria).

The certification process typically involves three phases: preparation (acquiring the necessary knowledge and skills), assessment (formal evaluation against defined criteria), and maintenance (ongoing compliance through continuing education or periodic re-evaluation). Each phase has distinct requirements that must be tracked and verified independently.

In the Prismatic Platform context, certification intersects with both the Academy learning system (tracking learner progress toward certifiable competencies) and the Perimeter compliance engine (verifying system-level security certifications). The platform treats certification as a first-class data entity rather than a simple boolean flag, preserving the full provenance chain from skill acquisition through assessment to credential issuance.

## Technical Deep Dive

### Certification Lifecycle Model

| Phase | Description | Data Captured | Prismatic Module |
|-------|-------------|---------------|------------------|
| **Eligibility** | Prerequisites verified | Skill graph traversal | `PrismaticAcademy.TopicRegistry` |
| **Preparation** | Learning path execution | Topic completion, lab results | `PrismaticAcademy.ProgressTracker` |
| **Assessment** | Formal evaluation | Score, duration, attempt count | `PrismaticAcademy.SessionManager` |
| **Issuance** | Credential creation | Certificate ID, expiry, issuer | Credential store |
| **Maintenance** | Ongoing compliance | CE credits, re-assessment dates | Scheduler |
| **Revocation** | Credential invalidation | Reason, timestamp, authority | Audit trail |

### Industry Certification Categories

| Category | Examples | Relevance to OSINT |
|----------|---------|-------------------|
| **Security** | CISSP, CEH, OSCP, GIAC | Direct -- threat intelligence, penetration testing |
| **Cloud** | AWS SA, Azure, GCP | Infrastructure security assessment |
| **Compliance** | CISA, CRISC, CDPSE | Regulatory framework knowledge |
| **Data** | CDMP, Google Data Analytics | Data quality and analysis |
| **Privacy** | CIPP/E, CIPM, DPO | GDPR, NIS2 compliance |

### Certification Verification Pattern

```elixir
defmodule PrismaticAcademy.CertificationEngine do
  @moduledoc """
  Manages certification lifecycle from eligibility check through
  issuance and maintenance. All state transitions are audited.
  """

  @type cert_status :: :eligible | :in_progress | :assessed | :certified | :expired | :revoked

  @spec check_eligibility(String.t(), String.t()) :: {:ok, map()} | {:error, atom()}
  def check_eligibility(learner_id, certification_id) do
    with {:ok, cert_def} <- get_certification_definition(certification_id),
         {:ok, progress} <- PrismaticAcademy.ProgressTracker.get_progress(learner_id),
         {:ok, _} <- verify_prerequisites(progress, cert_def.prerequisites) do
      {:ok, %{
        learner_id: learner_id,
        certification_id: certification_id,
        status: :eligible,
        prerequisites_met: true,
        eligible_since: DateTime.utc_now()
      }}
    end
  end

  @spec assess(String.t(), String.t(), map()) :: {:ok, map()} | {:error, atom()}
  def assess(learner_id, certification_id, assessment_results) do
    passing_score = get_passing_threshold(certification_id)

    if assessment_results.score >= passing_score do
      issue_certification(learner_id, certification_id, assessment_results)
    else
      {:error, :below_threshold}
    end
  end

  defp verify_prerequisites(progress, prerequisites) do
    missing = Enum.reject(prerequisites, fn prereq ->
      Map.get(progress.completed_topics, prereq, false)
    end)

    case missing do
      [] -> {:ok, :all_met}
      gaps -> {:error, {:missing_prerequisites, gaps}}
    end
  end

  defp issue_certification(learner_id, certification_id, results) do
    {:ok, %{
      learner_id: learner_id,
      certification_id: certification_id,
      status: :certified,
      issued_at: DateTime.utc_now(),
      expires_at: DateTime.add(DateTime.utc_now(), 365 * 2, :day),
      score: results.score,
      attempt: results.attempt_number
    }}
  end

  defp get_certification_definition(id), do: {:ok, %{id: id, prerequisites: []}}
  defp get_passing_threshold(_id), do: 80
end
```

## Architecture & Implementation

Certification in the Prismatic Platform is modeled as a state machine with auditable transitions. Every state change (from eligibility check to potential revocation) produces a telemetry event and an immutable audit record. This design satisfies both NIS2 Article 21 requirements for competency verification and ZKB 264/2025 requirements for security personnel certification tracking.

The architecture separates certification definition (what is required) from certification state (where a specific learner stands). Definitions live in the Academy's TopicRegistry as metadata on learning paths, while state is tracked per-learner in the ProgressTracker. This separation allows certification requirements to evolve without invalidating existing credentials -- a critical requirement for long-lived compliance programs.

For system-level certifications (ISO 27001, SOC 2), the Perimeter module tracks organizational compliance posture. The SecurityRating engine factors certification status into its A-F grading algorithm, weighting active certifications positively and expired certifications as risk indicators.

## Usage in Prismatic Platform

The Academy subsystem uses certification as the terminal node in learning paths. When a learner completes all required topics (verified via the TopicRegistry's interconnection graph), they become eligible for assessment. The InterconnectionEngine's directed graph ensures prerequisite ordering is respected -- no learner can attempt certification without completing the full dependency chain.

The OSINT toolbox leverages certification data when assessing target organizations. Tools like the European Business Register adapter and Companies House adapter extract certification claims from public filings, which the platform cross-references against known certification body databases for verification. This provides a trust signal for due diligence operations.

The Color Team security operations validate that personnel certifications are current before granting elevated access levels. The Blue Team's auth-sentinel agent checks credential expiry as part of its authentication boundary monitoring, ensuring that only currently-certified operators can execute sensitive operations.

## Cross-References

- **Competency** - skill proficiency that certification validates
- **Compliance** - regulatory framework requiring certifications
- **Credential** - authentication artifact issued upon certification
- [Assessment](@/glossary/assessment.md) - evaluation process within certification
- **Completion** - learning progress prerequisite to certification
- **Academy**: Topic completion tracking feeds certification eligibility
- **Perimeter**: Organization-level certification tracking in security ratings

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
