+++
title = "Prismatic Evil"
weight = 42
[extra]
category = "Security"
files = 30
description = "Adversarial red-team simulation and malicious pattern analysis"
status = "Active"
+++

## Overview

Prismatic Evil is a security component of the Prismatic Platform's umbrella architecture. It implements adversarial red-team simulation capabilities, modeling malicious actor behaviors and attack patterns in a sandboxed environment to identify system vulnerabilities before they can be exploited. It operates within the platform's security architecture, implementing defense-in-depth strategies with comprehensive audit logging and evidence-based threat assessment.

The application contains 30 source files and integrates with the broader Prismatic ecosystem through [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md)s and well-defined public APIs.

## Key Features

- **Attack Pattern Library**: Comprehensive catalog of adversarial patterns including social engineering, privilege escalation, and data exfiltration simulations
- **Red-Team Scenarios**: Multi-step attack scenario execution with configurable complexity and persistence levels
- **Vulnerability Mapping**: Automated mapping of discovered vulnerabilities to MITRE ATT&CK framework categories
- **Sandbox Enforcement**: Strict sandbox isolation ensuring all adversarial simulations operate within controlled boundaries

## Architecture

Prismatic Evil follows the standard Prismatic umbrella app pattern:

| Component | Description |
|-----------|-------------|
| **Supervision Tree** | OTP [supervisor](@/glossary/supervisor.md) managing scenario runners, attack simulators, and sandbox enforcers |
| **Public API** | Facade module exposing core functionality |
| **Configuration** | Runtime configuration via `config/runtime.exs` |
| **Tests** | Comprehensive test suite with [property-based testing](@/glossary/property-based-testing.md) |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **Prismatic Dark** | Adversarial testing sandbox providing isolated execution environment |
| **Prismatic Annihilation** | Destructive testing patterns for system hardening validation |
| **Prismatic Auth** | Authentication boundary testing and privilege escalation simulation |

## Related Components

- [Prismatic Web](@/apps/prismatic-web.md) - [LiveView](@/glossary/liveview.md) dashboards
- [Prismatic API](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md)
- [Prismatic Storage](@/apps/prismatic-storage.md) - Data persistence layer
