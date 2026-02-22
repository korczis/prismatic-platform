# CLAUDE.md - Prismatic Manipulation

**Version**: 1.0.0
**Status**: Planning Phase
**Classification**: Research/Educational Framework

---

## Overview

`prismatic_manipulation` is a comprehensive manipulation detection and prevention framework designed for:
- **Detection**: Identifying manipulation patterns in communications and media
- **Prevention**: Protecting users from manipulation attempts
- **Research**: Academic study of manipulation techniques

## Ethical Variants

### WHITE (Defensive) - Default
- Detection and alerting
- User protection
- Educational content
- No special authorization required

### GRAY (Research) - Restricted
- Sandboxed technique modeling
- Controlled simulation
- Requires IRB approval
- Full audit trail

### BLACK (Detection/Forensics) - Highly Restricted
- Threat hunting
- Forensic analysis
- Evidence collection
- Requires security clearance + legal authorization

## Quick Start

```elixir
# Detect manipulation (WHITE variant)
{:ok, result} = PrismaticManipulation.detect(content)

# Protect content
{:ok, protected} = PrismaticManipulation.protect(content)

# Generate alert
{:ok, alert} = PrismaticManipulation.alert(detection)
```

## Architecture

```
prismatic_manipulation/
├── core/           # Technique, Pattern, Taxonomy
├── variants/       # White, Gray, Black implementations
├── techniques/     # Cognitive, Emotional, Social, Informational, Technical
├── detection/      # Detection engines
├── analysis/       # Analysis modules
├── dil/            # DIL integration
├── storage/        # Storage adapters
└── safety/         # Safety infrastructure
```

## Safety Layers

1. **Authorization** - Variant and role verification
2. **Weaponization Check** - Pattern analysis for misuse
3. **Trinity Gate** - Formal verification
4. **Rate Limiting** - Abuse prevention
5. **Audit Trail** - Complete logging
6. **Circuit Breaker** - Emergency shutdown

## DIL Integration

All operations produce DIL envelopes with:
- Manipulation-specific decision types
- Evidence chains
- Variant authorization proof
- Safety gate passage records

## Forbidden Operations

These operations are **IMPOSSIBLE** regardless of authorization:
- Creating manipulation content
- Deploying against real targets
- Amplifying manipulation effects
- Bypassing safety gates

## Key Commands

```bash
# Detect manipulation
mix manipulation.detect --input content.txt

# Analyze patterns
mix manipulation.analyze --input content.txt --depth deep

# Generate report
mix manipulation.report --incident-id INC-123
```

## Testing

```bash
# Run all tests
mix test apps/prismatic_manipulation

# Run specific variant tests
mix test apps/prismatic_manipulation/test/variants/white_test.exs
```

## Performance Targets

| Operation | P50 | P95 | P99 |
|-----------|-----|-----|-----|
| Detection | 50ms | 200ms | 500ms |
| Analysis | 500ms | 2000ms | 5000ms |

## Related Documentation

- [Full Architecture](../../docs/architecture/PRISMATIC_MANIPULATION_ARCHITECTURE.md)
- [Safety Systems](../prismatic_safety/CLAUDE.md)
- [DIL Specification](../prismatic_bifurcation/CLAUDE.md)
- [Agent Integration](../prismatic_agents/CLAUDE.md)

---

**NO MERCY, NO DOUBTS** - This system detects and prevents manipulation. It does not create or deploy it.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
