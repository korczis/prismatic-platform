# Backend-UI Coverage Audit - Quick Reference

**Generated**: 2025-11-04
**Full Report**: [BACKEND_UI_COVERAGE_AUDIT.md](./BACKEND_UI_COVERAGE_AUDIT.md)

## At a Glance

| Metric | Count |
|--------|-------|
| Backend Modules Analyzed | 2,052 files (~667K LOC) |
| LiveView UI Modules | 205 modules |
| Live Routes | 327 routes |
| **Features Missing UI** | **50 total** |
| - Critical (P0) | 18 features |
| - High Priority (P1) | 24 features |
| - Medium Priority (P2) | 8 features |
| Implementation Time | 1,040-1,510 hours |

---

## Top 10 Priority Features (P0 - Implement First)

### 1. 🧬 Mendel Evolution Engine
**Route**: `/mendel/dashboard` | **Estimate**: 40-60h | **Complexity**: HIGH
Ultimate coordination brain with multi-armed bandit learning + genetic evolution. Routes tasks to optimal executors, learns from results, evolves strategies.

**Backend**: `apps/prismatic/lib/prismatic/mendel/` (6 modules)
**Impact**: Platform-wide task orchestration, intelligent routing, compound learning

---

### 2. 🔥 Hot Code Swapping System
**Route**: `/admin/upgrades` | **Estimate**: 24-32h | **Complexity**: MEDIUM
Zero-downtime deployments with live state migrations for OTP processes.

**Backend**: `apps/prismatic/lib/prismatic/upgrades/` (3 modules: Planner, Executor, Safety)
**Impact**: Production deployments without downtime, automatic rollback on failure

---

### 3. 🔌 MCP Auto-Loader Management
**Route**: `/mcp/servers` | **Estimate**: 16-24h | **Complexity**: EASY
Manage 14+ auto-loaded MCP servers (context7, GitHub, GitLab, Postgres, etc.).

**Backend**: `apps/prismatic_claude/lib/prismatic_claude/mcp_auto_loader.ex`
**Impact**: MCP ecosystem management, health monitoring, server configuration

---

### 4. 🧠 LLM Memory Browser
**Route**: `/llm/memory` | **Estimate**: 24-32h | **Complexity**: MEDIUM
Multi-tier memory system (short-term, long-term, vector, episodic) for LLM agents.

**Backend**: `apps/prismatic/lib/prismatic/llm/memory_manager.ex` (510 LOC)
**Impact**: Agent memory persistence, semantic search, memory consolidation

---

### 5. 🏠 Property Intelligence Dashboard
**Route**: `/property-intelligence` | **Estimate**: 20-28h | **Complexity**: MEDIUM
Czech property data crawler with rate limiting and market analysis.

**Backend**: `apps/prismatic/lib/prismatic/property_intelligence/supervisor.ex`
**Impact**: Revenue generation (Czech real estate market), automated data collection

---

### 6. 🚨 Czech Legal Alert System
**Route**: `/osint/czech-legal/alerts` | **Estimate**: 20-28h | **Complexity**: MEDIUM
Real-time monitoring for Czech legal sources (courts, insolvency, executors).

**Backend**: `apps/prismatic/lib/prismatic/osint/czech_legal/alert.ex`
**Impact**: Automated legal change monitoring, webhook notifications, compliance

---

### 7. 💳 Stripe Billing Integration
**Route**: `/billing` or `/enterprise/billing` | **Estimate**: 40-60h | **Complexity**: HIGH
Payment processing, subscription management, invoice handling (PLAT-2035 stub).

**Backend**: Stubbed - needs implementation
**Impact**: Revenue generation, subscription billing, payment flows

---

### 8. 📧 Mailer Management
**Route**: `/admin/mailer` | **Estimate**: 16-24h | **Complexity**: EASY
Email delivery system for notifications, reports, alerts.

**Backend**: `apps/prismatic/lib/prismatic/mailer.ex`
**Impact**: Automated email notifications, investigation reports, delivery logs

---

### 9. 🎙️ Audio Processing Interface
**Route**: `/audio` or `/voice` | **Estimate**: 24-32h | **Complexity**: MEDIUM
Voice-to-text, audio intelligence analysis (partial UI exists).

**Backend**: `apps/prismatic/lib/prismatic/audio.ex`
**Impact**: Voice I/O capabilities, audio transcription, intelligence extraction

---

### 10. 🛡️ Circuit Breaker Dashboard
**Route**: `/system/circuit-breakers` | **Estimate**: 16-24h | **Complexity**: EASY
Fault tolerance monitoring with circuit breaker pattern for external services.

**Backend**: `apps/prismatic/lib/prismatic/circuit_breaker.ex`
**Impact**: Prevent cascading failures, service degradation controls, health monitoring

---

## Sprint 1 Recommendation (2-3 weeks)

**Priority**: Top 5 P0 Features
**Total Estimate**: 124-196 hours
**Team**: 2 developers
**Duration**: 2-3 weeks

1. Mendel Dashboard (40-60h) - Assign to senior dev (complex real-time dashboard)
2. Hot-Swap Management (24-32h) - Assign to mid-level dev (leverage existing mix tasks)
3. MCP Server Management (16-24h) - Assign to mid-level dev (straightforward CRUD)
4. LLM Memory Browser (24-32h) - Assign to senior dev (semantic search complexity)
5. Property Intelligence (20-28h) - Assign to mid-level dev (crawler monitoring)

---

## Quick Navigation Updates Needed

### Add New Top-Level Categories

**Current** (5 categories):
1. Dashboard
2. Investigations
3. Operations
4. Agents
5. Settings

**Proposed** (8 categories):
1. Dashboard
2. Investigations
3. Operations
4. Agents
5. **Platform** (NEW) - Mendel, Hot-Swap, MCP, PubSub, Observability
6. **Intelligence** (NEW) - OSINT Hub, Czech Legal, Property, Link Analysis
7. **Development** (NEW) - Mirror, Replay, ADRs, Mailer
8. Settings

---

## By Domain Summary

| Domain | Backend Modules | UI Coverage | Missing Features |
|--------|----------------|-------------|------------------|
| Agent Coordination | 15+ modules | 🟢 Good (5 routes) | Mendel Dashboard |
| Storage & Adapters | 20+ modules | 🟢 Good (10+ routes) | Redis Management |
| LLM System | 25+ modules | 🟡 Partial (8 routes) | Memory Browser |
| OSINT Intelligence | 40+ modules | 🟢 Good (15+ routes) | Property Intelligence, Alerts |
| Operations Suite | 30+ modules | 🟢 Excellent (90 ops) | Operation Executor |
| Platform Infrastructure | 30+ modules | 🔴 Poor (2 routes) | Hot-Swap, MCP, PubSub, Circuit Breaker |
| Evidence & Legal | 10+ modules | 🟡 Partial (5 routes) | Chain Validator, Snapshots |
| Billing & Revenue | 2 modules | 🔴 None | Stripe Integration |

---

## Implementation ROI

### By Business Impact

**High ROI** (Revenue/Security):
- Stripe Billing ($$$) - Direct revenue generation
- Property Intelligence ($$) - Czech market revenue
- Czech Legal Alerts ($$) - Compliance automation
- Hot-Swap System ($$) - Reduced downtime costs

**Medium ROI** (Platform Quality):
- Mendel Dashboard ($) - Operational efficiency
- LLM Memory Browser ($) - Agent intelligence quality
- MCP Management ($) - Developer experience

**Low ROI** (DevEx/Internal):
- PubSub Management - Internal debugging
- Replay System - Development productivity
- Mailer Management - Operational visibility

---

## Architecture Domains

### Core Platform (18 features)
- Mendel, Hot-Swap, MCP, PubSub, Circuit Breaker, Telemetry

### Intelligence & OSINT (15 features)
- Property Intelligence, Czech Legal, Embeddings, Link Analysis, Registries

### Agent Ecosystem (12 features)
- Memory Manager, Societies, Consciousness, Traits, Modalities

### Revenue & Business (3 features)
- Stripe Billing, Mailer, Analytics

### Developer Tools (2 features)
- Replay System, Release Management

---

## Action Items

### Week 1
- [ ] Implement Mendel Dashboard (40-60h)
- [ ] Implement MCP Server Management (16-24h)
- [ ] Design Hot-Swap UI wireframes (4-8h)

### Week 2
- [ ] Implement Hot-Swap Management (24-32h)
- [ ] Implement LLM Memory Browser (24-32h)
- [ ] Design Property Intelligence wireframes (4-8h)

### Week 3
- [ ] Implement Property Intelligence Dashboard (20-28h)
- [ ] Update navigation structure (8-12h)
- [ ] Documentation and testing (16-24h)

### Week 4+
- [ ] Implement P1 features (Evidence, Embedding Search, etc.)
- [ ] User testing and feedback iteration
- [ ] Performance optimization

---

**Full Details**: See [BACKEND_UI_COVERAGE_AUDIT.md](./BACKEND_UI_COVERAGE_AUDIT.md) for complete analysis, module locations, and implementation details.
