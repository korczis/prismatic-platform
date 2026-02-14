+++
title = "infrastructure-as-code-specialist"
weight = 210
[extra]
domain = "infrastructure"
level = "L3"
description = "Terraform, Ansible, and infrastructure automation expert"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ets", "dynamic-supervisor", "circuit-breaker", "umbrella-application", "postgresql", "aiad"]
domain_normalized = "infrastructure"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 415
quality_score = 62
+++

## Overview

The Infrastructure as Code Specialist is an L3 strategic authority operating within the Infrastructure domain of the Prismatic Platform. This agent manages the declarative definition, version control, and automated provisioning of all platform infrastructure through tools including Terraform, Ansible, [Docker](@/glossary/docker.md) Compose, and [Fly.io](@/glossary/fly-io.md) configuration files. Every infrastructure component -- from database instances to edge computing nodes -- is defined in code, reviewed through merge requests, and deployed through automated pipelines.

Infrastructure as Code (IaC) eliminates configuration drift, the silent divergence between intended and actual infrastructure state that causes production incidents. The IaC Specialist ensures that the production environment can be fully reconstructed from version-controlled definitions, that infrastructure changes undergo the same review rigor as application code, and that rollback to any previous infrastructure state is achievable through git revert operations. This discipline is particularly critical for the platform's Fly.io deployment, where edge node configuration must be consistent across all regions.

## Operational Domain

The agent operates at the intersection of development practices and infrastructure operations. It translates architectural requirements into declarative infrastructure definitions, manages state files and locking for Terraform operations, and coordinates infrastructure changes with application deployment schedules to prevent incompatible state transitions. The specialist also maintains Dockerfile optimization, ensuring multi-stage builds produce minimal production images.

## Key Capabilities

- **Declarative infrastructure management** defining all platform infrastructure in version-controlled configuration files that serve as the single source of truth for environment state
- **Configuration drift detection** continuously comparing live infrastructure against declared state and alerting when undeclared changes are detected in production
- **Docker optimization** maintaining multi-stage Dockerfile builds that minimize image size, eliminate unnecessary dependencies, and enforce non-root execution for security
- **Fly.io deployment configuration** managing edge computing topology, region selection, scaling policies, and health check definitions for the platform's production deployment
- **Infrastructure change review** ensuring all infrastructure modifications pass through merge request review with plan output inspection before any apply operation
- **Secret management** integrating infrastructure provisioning with secure credential storage, ensuring secrets are never committed to repository history or exposed in configuration files

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to approve or reject infrastructure changes and enforce IaC standards across all platform environments.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [flyio-deployment-specialist](@/agents/flyio-deployment-specialist.md) | Coordinates Fly.io-specific deployment configuration and scaling policies | Infrastructure |
| [docker-build-specialist](@/agents/docker-build-specialist.md) | Collaborates on container image optimization and build pipeline efficiency | Infrastructure |
| [deployment-commander-agent](@/agents/deployment-commander-agent.md) | Receives deployment directives and ensures infrastructure readiness for releases | Deployment |

## Enforcement

The Infrastructure as Code Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No manual infrastructure changes are permitted in any environment. Every infrastructure modification must be defined in code, reviewed, and applied through automated pipelines. Configuration drift is treated as an L2 violation requiring immediate remediation. Infrastructure state files are secured with mandatory encryption and access controls.
