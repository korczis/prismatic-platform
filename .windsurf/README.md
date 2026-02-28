# Windsurf Configuration for Prismatic Platform

## Overview

This directory contains Windsurf AI configuration for the Prismatic Platform, adapted from the AIAD (AI-Assisted Development) ecosystem.

## Structure

```
.windsurf/
├── rules/                    # Specialized AI rules
│   ├── elixir-development.md    # Elixir/OTP patterns (Always On)
│   ├── liveview-development.md  # Phoenix LiveView (Always On)
│   ├── quality-enforcement.md   # Quality gates (Manual)
│   ├── archer-supreme.md        # Critical missions (Manual)
│   ├── deployment-operations.md # Fly.io ops (Model Decision)
│   ├── testing-specialist.md    # Test patterns (Always On)
│   └── investigation-osint.md   # OSINT research (Manual)
├── memories/                 # Context persistence
│   ├── platform-context.md     # Platform state
│   └── session-template.md     # Session logging
└── README.md                 # This file
```

## Rules

### Always On (Auto-Applied)
| Rule | Trigger | Purpose |
|------|---------|---------|
| Elixir Development | `apps/**/*.ex` | OTP patterns, best practices |
| LiveView Development | `*_live.ex` | Phoenix LiveView patterns |
| Testing Specialist | `*_test.exs` | Test structure, assertions |

### Manual Activation
| Rule | Command | Purpose |
|------|---------|---------|
| Quality Enforcement | `@quality-gates` | QDP scoring, verification |
| ARCHER SUPREME | `@archer-supreme` | Zero-error critical missions |
| Investigation | `@investigate` | OSINT methodology |

### Model Decision
| Rule | Trigger | Purpose |
|------|---------|---------|
| Deployment | `fly.*.toml` | Fly.io operations |

## Quick Start

1. Open project in Windsurf
2. Rules auto-apply based on file type
3. Use `@rule-name` in chat for manual rules
4. Check Settings > Workspace AI Rules to verify

## Quality Gates

All code must pass:
```bash
mix compile --warnings-as-errors --force
mix credo --strict
mix test
mix quality.gates
```

## Integration with AIAD

This configuration is derived from:
- `.aiad/agents/` - 203 AIAD agents
- `.claude/agents/` - 30 Claude-native agents
- `.rules` - Zed/Cursor compatible rules

## Resources

- [Windsurf Rules Directory](https://windsurf.com/editor/directory)
- [AIAD Standard](.aiad/README.md)
- [Platform Docs](CLAUDE.md)

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
