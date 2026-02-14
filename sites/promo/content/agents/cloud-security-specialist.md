+++
title = "cloud-security-specialist"
weight = 82
[extra]
domain = "infrastructure"
level = "L3"
description = "Cloud platform security configuration and best practices"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ets", "dynamic-supervisor", "circuit-breaker", "umbrella-application", "postgresql", "aiad"]
domain_normalized = "infrastructure"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 400
quality_score = 62
+++

## Overview

The Cloud Security Specialist operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Infrastructure domain of the Prismatic Platform. This agent is responsible for hardening the platform's cloud infrastructure across [Fly.io](@/glossary/fly-io.md) deployments, [Docker](@/glossary/docker.md) container configurations, and [PostgreSQL](@/glossary/postgresql.md) database security. Every cloud resource provisioned for the Prismatic Platform must meet security baselines that this agent defines, validates, and continuously monitors.

Cloud security in the Prismatic ecosystem extends beyond basic firewall rules. The platform processes [OSINT](@/glossary/osint.md) intelligence data, manages visitor tracking analytics, and handles compliance assessments for [NIS2](@/glossary/nis2.md) and [ZKB](@/glossary/zkb.md) regulations. Each of these workloads has distinct security requirements: OSINT data requires strict access controls and audit logging, visitor data must comply with [GDPR](@/glossary/gdpr.md) privacy requirements, and compliance assessments demand tamper-proof evidence chains. The Cloud Security Specialist ensures that infrastructure-level security controls support these application-level requirements without gaps.

## Operational Domain

The Infrastructure domain encompasses all operational concerns for the Prismatic Platform. The Cloud Security Specialist focuses specifically on the security posture of cloud infrastructure, ensuring that deployment configurations, network policies, secret management, and access controls meet the platform's security standards. This agent works at the infrastructure layer where misconfiguration can expose the entire platform.

## Key Capabilities

- **Container security hardening** ensuring Docker images run as non-root users, use minimal base images, exclude development dependencies, and pass vulnerability scanning before deployment
- **Secret management enforcement** validating that API keys, database credentials, and encryption keys are stored in secure vaults, never committed to source control, and rotated on schedule
- **Network security configuration** managing firewall rules, [TLS](@/glossary/tls.md) certificate provisioning, ingress policies, and internal service communication encryption across the Fly.io deployment topology
- **Database security auditing** verifying PostgreSQL configurations including connection encryption, role-based access controls, query audit logging, and backup [encryption at rest](@/glossary/encryption-at-rest.md)
- **Compliance-aligned security controls** mapping infrastructure security measures to NIS2 Directive and ZKB regulatory requirements, maintaining evidence for compliance audits

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [compliance-auditing-specialist](@/agents/compliance-auditing-specialist.md) | Compliance Partner | Aligns cloud security controls with regulatory compliance requirements |
| [aiad-deployment-engine](@/agents/aiad-deployment-engine.md) | Deployment Gate | Validates security configuration before deployment proceeds |
| [alert-management-specialist](@/agents/alert-management-specialist.md) | Security Alerting | Routes security-related alerts through appropriate escalation channels |

## Enforcement

All cloud security operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Security configurations are non-negotiable baseline requirements, not optional hardening. Deployments with exposed secrets, unencrypted connections, or missing access controls are blocked without exception. Security audits run on continuous schedules and any deviation from the approved security baseline triggers immediate remediation with full incident documentation.
