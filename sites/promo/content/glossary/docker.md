+++
title = "Docker"
weight = 12
[extra]
category = "infrastructure"
description = "Container runtime platform used for packaging, distributing, and running Prismatic Platform releases in isolated environments."
related_terms = ["release", "fly-io", "gitlab-ci", "cluster"]
+++

## Definition

Docker is a container platform that packages applications and their dependencies into standardized units (containers) for consistent deployment across environments. Containers share the host OS kernel but provide process isolation, filesystem isolation, and network isolation. Docker images are built from Dockerfiles using a layered filesystem, and multi-stage builds produce minimal production images by separating build-time and runtime dependencies.

Docker ensures development-production parity -- "works on my machine" becomes "works everywhere."

## Context in Prismatic

The Prismatic Platform uses Docker for both local development and production deployment to Fly.io. Multi-stage Dockerfiles compile the Elixir release in a build stage (with Erlang, Elixir, Node.js for asset compilation) and copy only the compiled release into a minimal Alpine-based runtime image. The CI/CD pipeline builds Docker images, runs the test suite inside containers, and pushes production images to the container registry for deployment.

## Key Characteristics

- **Multi-Stage Builds**: Separate build and runtime stages for minimal image size
- **Alpine Base**: Minimal Linux distribution reducing attack surface and image size
- **Non-Root Execution**: Platform containers run as unprivileged users
- **Layer Caching**: Build layers cached for fast incremental rebuilds in CI

## Related Terms

- [Release](@/glossary/release.md) - OTP release packaged inside Docker containers
- [Fly.io](@/glossary/fly-io.md) - Deployment platform running Docker containers
- [GitLab CI](@/glossary/gitlab-ci.md) - Pipeline building and testing Docker images
- [Cluster](@/glossary/cluster.md) - Multiple Docker containers forming Erlang cluster

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
