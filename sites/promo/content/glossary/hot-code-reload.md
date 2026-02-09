+++
title = "Hot Code Reload"
weight = 43
[extra]
category = "otp"
description = "BEAM capability to replace running module code at runtime without stopping the system, enabling zero-downtime deployments and live debugging in production."
related_terms = ["beam", "otp", "genserver"]
+++

## Definition

Hot code reload is a [BEAM](@/glossary/beam.md) capability that allows replacing a module's code at runtime while the system continues operating. The BEAM maintains two versions of each module simultaneously (current and old), ensuring that processes running the old code can finish their current function call before transitioning to the new version. New calls execute the updated code immediately.

This capability was designed for telecommunications switches that could not tolerate downtime, and it extends naturally to any system requiring continuous availability. Combined with OTP's release handling tools, hot code reload enables sophisticated upgrade strategies including state migration between module versions.

## Context in Prismatic

The Prismatic Platform leverages hot code reload during development for rapid iteration (via Phoenix's code reloader) and in production through OTP release upgrades. Agent behavior can be updated without restarting agent processes, quality rules can be adjusted live, and security patches can be applied without service interruption.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Two-Version** | BEAM keeps current and previous module versions loaded |
| **Seamless Transition** | Running processes migrate to new code at next function call |
| **State Migration** | `code_change/3` callback for GenServer state transformation |
| **Release Handling** | OTP releases coordinate multi-module upgrades |
| **Development** | Phoenix code reloader provides instant feedback during development |

## Related Terms

- [BEAM](@/glossary/beam.md) - Virtual machine providing hot code reload
- [OTP](@/glossary/otp.md) - Framework with release handling for coordinated upgrades
- [GenServer](@/glossary/genserver.md) - Process behavior with code_change callback

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
