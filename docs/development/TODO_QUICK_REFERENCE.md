# TODO Quick Reference Guide

**For**: Developers working on Prismatic Platform
**Purpose**: Quick lookup for TODO ticket assignments and priorities

---

## Quick Stats

- **Total TODOs**: 879
- **Tracked (with tickets)**: 409 (46.5%)
- **Untracked (need tickets)**: 215 (24.5%)
- **HIGH Priority**: 67
- **MEDIUM Priority**: 107
- **LOW Priority**: 33

---

## Top 20 HIGH Priority TODOs (Action Required)

### 🔴 Security (URGENT)

1. **PLAT-2029** - Implement cryptographic signing with private keys
   - File: `apps/prismatic/lib/prismatic/catch.ex:309`
   - Effort: 2-3 days
   - Impact: HIGH - Security vulnerability

2. **PLAT-2001** - Implement token blacklist for auth
   - File: `apps/prismatic_web/lib/prismatic_web/controllers/api/auth_controller.ex:153`
   - Effort: 1 day
   - Impact: MEDIUM - Token revocation

### 🔴 Data Persistence (CRITICAL)

3. **PLAT-305** - Evidence vault: Persist to PrismaticStorage
   - File: `apps/prismatic/lib/prismatic/evidence/vault.ex:460`
   - Effort: 5-7 days
   - Impact: CRITICAL - Data loss risk

4. **PLAT-306** - Evidence vault: Load from PrismaticStorage
   - File: `apps/prismatic/lib/prismatic/evidence/vault.ex:489`
   - Effort: 5-7 days
   - Impact: CRITICAL - Data persistence

5. **PLAT-1104** - Agent memory database persistence
   - File: `apps/prismatic/lib/prismatic/agents/memory.ex:621`
   - Effort: 3-5 days
   - Impact: HIGH - Agent memory ephemeral

6. **PLAT-1117** - Storage health checks implementation
   - File: `apps/prismatic/lib/prismatic/blackboard/persistence.ex:587`
   - Effort: 2-3 days
   - Impact: HIGH - Production monitoring

### 🔴 Core Features

7. **PLAT-001** - Investigation workflow module
   - File: `apps/prismatic_web/lib/prismatic_web/live/investigation_live.ex:794`
   - Effort: 10-15 days
   - Impact: HIGH - Core platform feature

8. **PLAT-2034** - Investigation workflow execution
   - File: `apps/prismatic_web/lib/prismatic_web/live/investigations/dashboard_live.ex:58`
   - Effort: 7-10 days
   - Impact: HIGH - Investigation automation

9. **PLAT-2037** - JusticeCz API client implementation
   - File: `apps/prismatic_web/lib/prismatic_web/czech_legal/clients/justice_cz.ex:11`
   - Effort: 5-7 days
   - Impact: HIGH - Czech legal OSINT

10. **PLAT-319** - PrismaticStorage.aggregate/3 function
    - File: `apps/prismatic_web/lib/prismatic_web/contexts/osint_persistent.ex:433`
    - Effort: 3-5 days
    - Impact: MEDIUM - Analytics features

### 🔴 HTML Parsing & OSINT

11-20. **PLAT-1161 to PLAT-1177** - Czech legal HTML parsing
    - Files: Multiple in `apps/prismatic/lib/prismatic/osint/czech_legal/`
    - Effort: 10-15 days (all)
    - Impact: MEDIUM - OSINT data extraction
    - Requires: Floki library integration

---

## By Application - Top TODOs

### prismatic_web (68 TODOs)

**Highest Priority:**
- PLAT-001: Investigation workflow (10-15 days)
- PLAT-2034: Workflow execution (7-10 days)
- PLAT-2037: JusticeCz client (5-7 days)
- PLAT-319: Storage aggregation (3-5 days)

### prismatic (41 TODOs)

**Highest Priority:**
- PLAT-305/306: Evidence vault persistence (5-7 days)
- PLAT-1104: Agent memory DB (3-5 days)
- PLAT-1117: Storage health checks (2-3 days)
- PLAT-2029: Cryptographic signing (2-3 days)

### prismatic_claude (6 TODOs)

**Highest Priority:**
- PLAT-1147 to PLAT-1153: Blackboard messaging (7-10 days)
- PLAT-3001 to PLAT-3006: Bridge improvements (3-5 days)

### prismatic_agents (3 TODOs)

**Highest Priority:**
- PLAT-005: Agent registry integration (2-3 days)
- PLAT-2007: Intelligent estimation (1-2 days)

---

## By Category - Implementation Order

### 1. Security & Authentication (5 TODOs)

```
Sprint 1 (Week 1):
  ☐ PLAT-2029: Cryptographic signing (3 days)
  ☐ PLAT-2001: Token blacklist (1 day)
```

### 2. Data Persistence (29 TODOs)

```
Sprint 2-3 (Week 2-3):
  ☐ PLAT-305: Evidence vault persist (3 days)
  ☐ PLAT-306: Evidence vault load (2 days)
  ☐ PLAT-1104: Agent memory DB (3 days)
  ☐ PLAT-1117: Storage health (2 days)
```

### 3. Core Features (22 TODOs)

```
Sprint 4-6 (Week 4-6):
  ☐ PLAT-001: Investigation workflow (10 days)
  ☐ PLAT-2034: Workflow execution (7 days)
  ☐ PLAT-2031: OCR integration (3 days)
  ☐ PLAT-2032: Text extraction (3 days)
```

### 4. Infrastructure (7 TODOs)

```
Sprint 7 (Week 7):
  ☐ PLAT-1222: Oban supervisor (1 day)
  ☐ PLAT-1223: Telemetry supervisor (1 day)
  ☐ PLAT-311: Credo integration (2 days)
  ☐ PLAT-312: Coverage reporting (2 days)
```

### 5. Testing (12 TODOs)

```
Sprint 8 (Week 8):
  ☐ PLAT-1229: Ecto integration tests (2 days)
  ☐ PLAT-1230: KuzuDB integration tests (2 days)
  ☐ PLAT-1232: Meilisearch integration tests (2 days)
  ☐ PLAT-310: Route scaffold tests (1 day)
```

---

## Untracked TODOs - Need Ticket Assignment

### societies_live.ex (3 TODOs)

```elixir
# TODO: Open diff preview modal          → SUGGEST: PLAT-3010
# TODO: Open conflict resolver             → SUGGEST: PLAT-3011
# TODO: Generate audit bundle              → SUGGEST: PLAT-3012
```

### llm_comparison_live.ex (1 TODO)

```elixir
# TODO: Implement export functionality    → SUGGEST: PLAT-3013
```

### mendel.ex (7 TODOs)

```elixir
# TODO: Implement plan complexity         → SUGGEST: PLAT-3014
# TODO: Implement task execution           → SUGGEST: PLAT-3015
# TODO: Integration with Blackboard        → SUGGEST: PLAT-3016
# TODO: Implement learning update          → SUGGEST: PLAT-3017
# TODO: Implement plan summary             → SUGGEST: PLAT-3018
# TODO: Implement genetic generation       → SUGGEST: PLAT-3019
# TODO: (Additional placeholder)           → SUGGEST: PLAT-3020
```

### prismatic.gen.feature.ex (1 TODO)

```elixir
# TODO: Replace with actual backend        → SUGGEST: PLAT-3021
```

---

## Quick Search Commands

### Find all HIGH priority TODOs
```bash
grep -r "priority:high" apps/ lib/ config/ --include="*.ex" --include="*.exs"
```

### Find TODOs in specific app
```bash
grep -r "TODO(PLAT-" apps/prismatic_web --include="*.ex" --include="*.exs"
```

### Find untracked TODOs
```bash
grep -r "# TODO[^(]" apps/ lib/ config/ --include="*.ex" --include="*.exs" | grep -v "TODO format\|TODO limits"
```

### Count TODOs by priority
```bash
grep -r "priority:high" apps/ lib/ config/ --include="*.ex" --include="*.exs" | wc -l
grep -r "priority:medium" apps/ lib/ config/ --include="*.ex" --include="*.exs" | wc -l
grep -r "priority:low" apps/ lib/ config/ --include="*.ex" --include="*.exs" | wc -l
```

### Find TODOs by category
```bash
grep -r "\[.*security" apps/ lib/ config/ --include="*.ex" --include="*.exs"
grep -r "\[.*data" apps/ lib/ config/ --include="*.ex" --include="*.exs"
grep -r "\[.*feature" apps/ lib/ config/ --include="*.ex" --include="*.exs"
```

---

## TODO Format Standard

### Correct Format

```elixir
# TODO(PLAT-1234): Description of work needed [priority:high, category]
# TODO(PLAT-5678): Another task description [priority:medium, feature, data]
# FIXME(PLAT-9999): Critical bug fix needed [priority:critical, correctness]
```

### Priority Levels

- `priority:critical` - Immediate action required (blocking)
- `priority:high` - Next 1-2 sprints
- `priority:medium` - Next 2-4 sprints
- `priority:low` - Backlog

### Common Categories

- `security` - Security, authentication, authorization
- `data` - Database, persistence, storage
- `feature` - New functionality
- `infrastructure` - Deployment, monitoring, ops
- `testing` - Test coverage, integration tests
- `telemetry` - Metrics, observability, logging
- `ui` - Frontend, components, UX
- `performance` - Optimization, caching
- `refactoring` - Code cleanup, tech debt
- `documentation` - Docs, guides, comments

---

## Sprint Planning Template

### Sprint 1: Security & Critical Data (Week 1)

**Goal**: Eliminate security vulnerabilities, ensure data persistence

```
☐ PLAT-2029: Cryptographic signing (3 days) - @security-lead
☐ PLAT-2001: Token blacklist (1 day) - @backend-dev
☐ PLAT-305: Evidence vault persist (3 days) - @storage-team

Total: 7 days
Team: 3 developers
Risk: LOW (well-defined tasks)
```

### Sprint 2: Investigation Platform Foundation (Week 2-3)

**Goal**: Core investigation workflow implementation

```
☐ PLAT-001: Investigation workflow (10 days) - @feature-lead
☐ PLAT-2034: Workflow execution (7 days) - @backend-team

Total: 17 days (parallel work)
Team: 2 developers
Risk: MEDIUM (complex orchestration)
```

### Sprint 3: OSINT & HTML Parsing (Week 4-5)

**Goal**: Czech legal data source integration

```
☐ PLAT-1161 to PLAT-1177: HTML parsing (10 days) - @osint-team
☐ PLAT-2037: JusticeCz client (5 days) - @integration-dev

Total: 15 days (parallel work)
Team: 2 developers
Risk: MEDIUM (external API dependencies)
```

---

## Completion Tracking

### HIGH Priority (67 items)

- **Completed**: 0
- **In Progress**: 0
- **Planned**: 67
- **Progress**: 0%

### MEDIUM Priority (107 items)

- **Completed**: 0
- **In Progress**: 0
- **Planned**: 107
- **Progress**: 0%

### LOW Priority (33 items)

- **Completed**: 0
- **In Progress**: 0
- **Planned**: 33
- **Progress**: 0%

---

## Related Documents

- **[TODO_COMPREHENSIVE_AUDIT.md](../reports/TODO_COMPREHENSIVE_AUDIT.md)** - Complete audit report with detailed analysis
- **[TODO_DETAILED_LISTING.md](TODO_DETAILED_LISTING.md)** - Full listing of all TODOs by ticket
- **[CLAUDE.md](../../CLAUDE.md)** - Project architecture and guidelines
- **[.claude/AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md)** - Agent specifications

---

## Quick Actions

### Today

1. Review HIGH priority security TODOs (PLAT-2029, PLAT-2001)
2. Assign tickets to untracked TODOs in your app
3. Update sprint backlog with TODO estimates

### This Week

1. Implement 2-3 HIGH priority TODOs
2. Complete ticket assignment for all untracked TODOs
3. Create detailed implementation plans for PLAT-001, PLAT-2034

### This Month

1. Complete all HIGH priority security TODOs
2. Implement evidence vault persistence (PLAT-305, PLAT-306)
3. Begin investigation workflow foundation (PLAT-001)

---

**Last Updated**: 2025-11-04
**Next Review**: Weekly
**Owner**: Development Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
