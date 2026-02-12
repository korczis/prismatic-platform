+++
title = "GitOps"
weight = 51
[extra]
category = "quality"
description = "Operational framework using Git as the single source of truth for infrastructure and deployment"
related_terms = ["continuous-deployment", "continuous-integration", "gitlab-ci", "docker", "quality-gates"]
+++

## Definition

GitOps is an operational framework that uses Git repositories as the single source of truth for declarative infrastructure and application configuration. All changes to infrastructure and deployments are made through Git commits, pull requests, and automated reconciliation. GitOps provides audit trails, rollback capabilities, and reproducible environments by treating infrastructure as code versioned in Git.

## Context in Prismatic

The Prismatic Platform follows GitOps principles with all deployment configuration, CI/CD pipelines, and infrastructure definitions stored in Git. The `.gitlab-ci.yml` pipeline configuration, Dockerfile, `fly.toml` deployment specification, and application configuration are all version-controlled. Changes to deployment are made exclusively through Git commits, with the CI/CD pipeline automatically reconciling the deployed state with the desired state in the repository.

## Key Characteristics

- **Git as Source of Truth**: All infrastructure and deployment state is declared in version-controlled files
- **Automated Reconciliation**: CI/CD pipelines automatically apply Git-declared state to target environments
- **Full Audit Trail**: Every infrastructure change is a Git commit with author, timestamp, and review history

## Related Terms

- [Continuous Deployment](@/glossary/continuous-deployment.md) - Deployment automation driven by GitOps workflows
- [Continuous Integration](@/glossary/continuous-integration.md) - Validation pipeline triggered by Git commits
- [GitLab CI](@/glossary/gitlab-ci.md) - CI/CD platform implementing GitOps reconciliation
- [Quality Gates](@/glossary/quality-gates.md) - Automated checks in the GitOps pipeline

## See Also

- [Architecture](@/architecture/_index.md) - GitOps architecture
- [Technologies](@/technologies/_index.md) - Infrastructure as code tooling
