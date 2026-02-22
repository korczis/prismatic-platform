# Prismatic Web - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Web

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform Agents** | [AGENTS.md](../../AGENTS.md) | Complete agent ecosystem overview |
| **Knowledge Index** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |
| **Agent Registry** | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) | All 393 agents with specifications |
| **Commands** | [COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) | 202 slash commands |
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment (this file) |

---

## Overview

This document specifies agent deployment patterns for **prismatic_web**, the main Phoenix LiveView web interface.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
   Web Architect
       |
  +----+----+----+
  |    |    |    |
LiveView CSS  JS  API
Expert  Expert Expert Expert
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical failures | `/archer-supreme` |
| **Web Architect** | DOMAIN | UI/UX decisions | `/web` |
| **LiveView Expert** | TACTICAL | LiveView implementation | `/code` |
| **QA Testing** | TACTICAL | Frontend testing | `/test` |

---

## Deployment Patterns

### Pattern 1: LiveView Component

```bash
# Step 1: Design
/orchestrate "design new dashboard component"

# Step 2: Implementation
/code "implement dashboard LiveView component"

# Step 3: Styling
/code "add TailwindCSS styling for dashboard"

# Step 4: Testing
/test "test dashboard component"
```

### Pattern 2: Navigation Fix

```bash
# CRITICAL: Never break phx-click dropdowns

# Step 1: Identify
/fix "dropdown navigation broken"

# Step 2: Preserve patterns
/code "fix dropdown preserving phx-click handlers"

# Step 3: Verify
/test "verify all navigation works"
```

### Pattern 3: UI Enhancement

```bash
# Step 1: Design review
/orchestrate "review UI enhancement proposal"

# Step 2: TailwindCSS implementation
/code "implement UI enhancement with Tailwind"

# Step 3: Flowbite integration
/code "add Flowbite components"

# Step 4: Testing
/test "test UI across viewports"
```

---

## Mandatory Constraints

### TailwindCSS-First

- **REQUIRED**: TailwindCSS utilities + Flowbite components only
- **FORBIDDEN**: Inline styles, custom CSS

### Navigation Protection

- Never break `phx-click` dropdown handlers
- Test all navigation after changes

---

## Quality Enforcement

```yaml
constraints:
  - policy: tailwindcss-first
    enforcement: hard
  - policy: navigation-protection
    enforcement: hard
  - policy: quality-gates
    enforcement: hard
```

---

## Success Metrics

| Metric | Target |
|--------|--------|
| Task Success Rate | 98%+ |
| UI Responsiveness | All viewports |
| Navigation Integrity | 100% |

---

## Related Documentation

- **[README.md](./README.md)** - User documentation
- **[CLAUDE.md](./CLAUDE.md)** - Development guide
- **[Platform AGENTS.md](../../AGENTS.md)** - Complete agent ecosystem

---

**Authority**: Web Architect (Domain Supreme)
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
