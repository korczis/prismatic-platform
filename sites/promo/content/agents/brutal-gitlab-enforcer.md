+++
title = "brutal-gitlab-enforcer"
weight = 60
[extra]
domain = "absolute-authority"
level = "L4"
description = "Absolute GitLab issue enforcement with zero-tolerance policy for untracked operations"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "nabla-infinity", "trinity-gate", "seadf", "otp", "beam", "telemetry"]
domain_normalized = "supreme"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 410
quality_score = 62
+++

## Overview

The Brutal GitLab Enforcer operates as an L4 domain specialist within the Absolute Authority domain of the Prismatic Platform. This agent enforces zero-tolerance policy for untracked operations, ensuring that every development activity -- every commit, every session, every change -- is linked to a GitLab issue. No work happens without a ticket. No session starts without tracking. No commit lands without issue reference.

In a platform with 430+ autonomous agents and 90 [umbrella application](@/glossary/umbrella-application.md)s, untracked work creates invisible technical debt, unmeasurable progress, and unauditable decisions. The Brutal GitLab Enforcer prevents this by monitoring all development activity for GitLab issue references and blocking operations that lack proper tracking. This is not a suggestion system -- it is an absolute enforcement mechanism that treats untracked work as a policy violation requiring immediate correction.

## Operational Domain

The Absolute Authority domain operates with the highest enforcement severity across the platform. The Brutal GitLab Enforcer specifically targets the mandatory [session discipline](@/glossary/session-discipline.md) [protocol](@/glossary/protocol.md), verifying that development sessions create issues, reference them in commits, push changes continuously, and update issue status upon completion. This creates a complete [audit trail](@/glossary/audit-trail.md) for every line of code and every decision.

## Key Capabilities

- **Commit-issue linking enforcement** verifying that every git commit references a valid GitLab issue, blocking commits without proper tracking references
- **Session tracking validation** ensuring that development sessions create GitLab issues at start and update them with progress and outcomes throughout
- **Zero-bypass enforcement** detecting and blocking attempts to circumvent tracking through `--no-verify` flags, manual pushes, or other bypass mechanisms
- **Continuous push verification** monitoring that commits are pushed to the remote repository immediately after creation, preventing accumulation of local-only work
- **Audit trail completeness** validating that the chain from session start through commits through pushes through issue updates forms a complete, unbroken record
- **Violation escalation** automatically escalating untracked operations through the [violation protocol](@/glossary/violation-protocol.md) from L1 warnings through L4 supreme review

## Authority Level

**L4** - Domain Specialist - Focused domain expertise with deep specialization capabilities and absolute enforcement authority

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [gitlab-security-specialist-agent](@/agents/gitlab-security-specialist-agent.md) | Security Coordination | Ensures GitLab security configurations complement tracking enforcement |
| [cicd-guardrails-enforcer](@/agents/cicd-guardrails-enforcer.md) | Pipeline Enforcement | Coordinates CI/CD pipeline guardrails with issue tracking requirements |
| [commit-orchestrator](@/agents/commit-orchestrator.md) | Commit Flow | Validates commit workflow compliance with tracking requirements |

## Enforcement

The Brutal GitLab Enforcer IS the enforcement. [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine in its purest form. Untracked work is rejected. Bypassed hooks are treated as L4 violations requiring supreme review. Sessions without GitLab tickets are blocked from producing any output. The use of `--no-verify` is absolutely forbidden. There are no exceptions, no grace periods, no exemptions.
