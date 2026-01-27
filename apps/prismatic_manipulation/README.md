# Prismatic Manipulation

> Comprehensive manipulation detection and prevention framework for communications and media analysis.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-alpha-orange.svg)]()
[![Domain](https://img.shields.io/badge/Domain-intelligence-blue.svg)]()

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Complete platform documentation |
| **Repository** | [README.md](../../README.md) | Development setup and quick start |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview (this file) |
| [CLAUDE.md](./CLAUDE.md) | Development and architecture guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

### Related Applications

| App | Relationship | Description |
|-----|--------------|-------------|
| [prismatic_storage_core](../prismatic_storage_core/) | Dependency | Storage traits |
| [prismatic_bifurcation](../prismatic_bifurcation/) | Dependency | DIL integration |
| [prismatic_safety](../prismatic_safety/) | Dependency | Safety infrastructure |
| [prismatic_agents](../prismatic_agents/) | Dependency | Agent runtime |

---

## Overview

`prismatic_manipulation` is a manipulation detection and prevention framework designed for:

- **Detection**: Identifying manipulation patterns in communications and media
- **Prevention**: Protecting users from manipulation attempts
- **Research**: Academic study of manipulation techniques

### Key Features

- **Pattern Detection** - Identify cognitive, emotional, social, informational, and technical manipulation
- **Content Protection** - Shield users from manipulation attempts
- **Alert Generation** - Real-time notification of detected manipulation
- **Research Support** - Sandboxed analysis for academic study

---

## Ethical Variants

| Variant | Purpose | Authorization |
|---------|---------|---------------|
| **WHITE** (Default) | Detection, alerting, protection | No special authorization |
| **GRAY** (Research) | Sandboxed modeling, simulation | IRB approval required |
| **BLACK** (Forensics) | Threat hunting, evidence collection | Security clearance + legal |

---

## Quick Start

### Detect Manipulation (WHITE variant)

```elixir
{:ok, result} = PrismaticManipulation.detect(content)
# => %{detected: true, techniques: [:emotional_appeal, :false_urgency], confidence: 0.85}
```

### Protect Content

```elixir
{:ok, protected} = PrismaticManipulation.protect(content)
# => %{original: content, warnings: [...], recommendations: [...]}
```

### Generate Alert

```elixir
{:ok, alert} = PrismaticManipulation.alert(detection)
# => %{severity: :high, type: :manipulation_detected, ...}
```

---

## Safety Layers

1. **Authorization** - Variant and role verification
2. **Weaponization Check** - Pattern analysis for misuse
3. **Trinity Gate** - Formal verification
4. **Rate Limiting** - Abuse prevention
5. **Audit Trail** - Complete logging
6. **Circuit Breaker** - Emergency shutdown

---

## Forbidden Operations

These operations are **IMPOSSIBLE** regardless of authorization:

- Creating manipulation content
- Deploying against real targets
- Amplifying manipulation effects
- Bypassing safety gates

---

## Testing

```bash
cd apps/prismatic_manipulation
mix test
```

---

## Performance

| Operation | P50 | P95 | P99 |
|-----------|-----|-----|-----|
| Detection | 50ms | 200ms | 500ms |
| Analysis | 500ms | 2000ms | 5000ms |

---

## Dependencies

- `prismatic_storage_core` - Storage traits
- `prismatic_bifurcation` - DIL integration
- `prismatic_safety` - Safety infrastructure
- `prismatic_agents` - Agent runtime

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Architecture Doc](../../docs/architecture/PRISMATIC_MANIPULATION_ARCHITECTURE.md)** - Full architecture
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**NO MERCY, NO DOUBTS** - This system detects and prevents manipulation. It does not create or deploy it.

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.
