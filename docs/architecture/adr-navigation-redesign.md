# ADR: Navigation Information Architecture Redesign

**Status**: Accepted
**Date**: 2026-03-27
**Decision**: Replace 10-section technical sidebar with 5-section business-oriented navigation

## Context

The platform sidebar exposed 10 sections with 47+ items and 60+ sublinks, using technical vocabulary (Agents, Blackboard, MCP, Kernel, Mycelial, AutoEvolve) that confused enterprise users. A separate Quick Links bar duplicated 7 items. Navigation had grown organically from feature additions rather than user-centered design.

## Decision

Restructure navigation into 5 top-level sections using business language:

| Section | Purpose | Target User |
|---------|---------|-------------|
| **Investigate** | Find out what you need to know | Both |
| **Monitor** | Know when something changes | Both |
| **Decide** | Score risk, compare, act | Executive |
| **Learn** | Understand the evidence | Both |
| **System** | Configure, build, extend | Power user |

Remove the Quick Links bar entirely (replaced by Cmd+K command palette, future work).

## Key Principles

1. **Business language at surface, technical at depth** - CFO understands top-level; hacker drills into System
2. **No feature duplication** - Cases merged from DD/OSINT/Investigations into one dropdown
3. **Monitoring consolidated** - Health/Observability/Telemetry/Command Center merged under System > Overview
4. **Progressive disclosure** - System section contains all technical internals in collapsible groups
5. **Routes unchanged** - All `/hub/*` routes remain, only sidebar presentation changed

## Route Mapping

### Old Section -> New Section
- Main (Dashboard) -> Investigate
- Intelligence (OSINT, DD) -> Investigate
- Learning (Academy, Glossary, Prompts) -> Learn
- Security (Perimeter EASM) -> Monitor
- Platform (Agents, Kernel, MCP, Blackboard, Analytics, API) -> System
- Tools (LLM, IDE) -> System > LLM
- Developer Tools -> System > Developer
- Monitoring (Health, Observability, Telemetry, Command Center, Quality) -> System > Overview
- Operations (Ops, Mycelial, AutoEvolve, AutoHeal) -> System > Operations
- Admin (System, Database, Adapters, Routes, Settings) -> System > Admin

## Consequences

- Executive users see a clean 4-section interface (Investigate/Monitor/Decide/Learn)
- Power users access everything through System section (collapsed by default)
- Quick Links bar removed - reduces visual noise and duplication
- All existing routes continue to work (zero breaking changes)
- Sidebar is now ~260 lines instead of ~300, but more logically organized
