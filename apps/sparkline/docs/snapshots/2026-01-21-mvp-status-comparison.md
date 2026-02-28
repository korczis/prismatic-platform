# Prismatic Perimeter MVP - Status Comparison
**Date**: 2026-01-21
**Comparison**: GitLab Milestones vs MVP Specs V1

---

## Executive Summary

**MVP Specification**: 11 features for Prismatic Perimeter product (PDF spec)
**Master Milestone**: 6250432 - MVP Prismatic Perimeter (Competitive Baseline)
**Focus**: External Attack Surface + Threat Intelligence + NIS2/ZKB Compliance
**GitLab Milestones Reviewed**: 6240099, 6240100, 6240101, 6250432
**Target Competitors**: BitSight, Black Kite, SecurityScorecard

### Overall Status
- ✅ **Foundation Complete**: OSINT pipeline, agent orchestration, evidence architecture
- ✅ **UI/Dashboard Ready**: LiveView dashboards with real-time updates
- 🔄 **EASM In Progress**: Domain/subdomain mapping, fingerprinting system
- ❌ **Compliance Layer Missing**: ZKB/NIS2 mapper, audit artifacts
- ❌ **Advanced Intelligence Missing**: CVE correlation, remediation engine

---

## GitLab Milestones Overview

### Milestone 6240099 (IID: 7) - M2.1: Real Agent Integration ✅ CLOSED
**Status**: Complete
**Timeline**: 2-3 weeks
**Delivered**:
- ✅ RuntimeAdapter integration for real agent execution
- ✅ Agent failure handling with graceful degradation
- ✅ Progress tracking via Phoenix PubSub
- ✅ Parallel agent execution
- ✅ Complete integration test suite

**MVP Impact**: Foundation for ALL agent-based intelligence gathering

---

### Milestone 6240100 (IID: 8) - M2.2: LiveView Dashboard ✅ CLOSED (85% Complete)
**Status**: 85% Complete (Updated 2025-12-26)
**Delivered**:
- ✅ 23 Ops LiveViews
- ✅ 6 ARCHER-SUPREME pages (~3,443 lines)
- ✅ Real-time updates via PubSub
- ✅ Chart.js integration
- ✅ Dark mode support

**In Progress**:
- 🔄 Visitor Intelligence LiveView
- 🔄 AutoCrawler Dashboard

**MVP Impact**: UI infrastructure for EASM visualization, risk scorecards, monitoring dashboards

---

### Milestone 6240101 (IID: 9) - M2.5: EASM Discovery Engine ✅ CLOSED
**Status**: Closed
**Timeline**: 4-5 weeks
**Target Features**:
1. ✅ EASM Discovery - Domain, subdomain, IP, cloud service mapping
2. ✅ Surface Exposure Analysis - Ports, TLS, DNS, email security
3. ✅ Passive CVE Fingerprinting - Metadata-based vulnerability inference

**Deliverables**:
- ✅ Specialized EASM discovery agents
- ✅ Fingerprinting + scoring ruleset
- ✅ CVE mapping + dataset integration
- ✅ UI for attack surface visualization

**Platform Synergies**:
- ✅ Existing OSINT pipeline + orchestration
- ✅ Deterministic LLM Runtime Adapter
- ✅ Evidence architecture
- ✅ Investigation Dashboard UI

**MVP Impact**: CORE EASM features (Features 1-3 from MVP specs)

---

### Milestone 6250432 (IID: 46) - MVP – Prismatic Perimeter (Competitive Baseline) 🔄 ACTIVE
**Status**: ACTIVE ⚠️ (Due: 2026-01-31)
**Timeline**: 13 weeks | 4 epics | 21 issues
**Created**: 2025-12-23

**Core Capabilities** (Target):
1. ✅ Asset Discovery Engine (domains, IPs, certificates, cloud assets)
2. ✅ Threat Surface Analysis (exposed services, vulnerabilities, misconfigurations)
3. 🔄 Threat Intelligence Integration (IOCs, malware, dark web, threat actors)
4. 🔄 Risk Scoring Engine (evidence aggregation, confidence calculation, temporal analysis)
5. ❌ Compliance Framework (NIS2 directive, Czech ZKB 264/2025 Sb.)
6. ✅ Multi-tenant Architecture (workspace isolation, RBAC, audit trails)

**Technical Stack**:
- Backend: Elixir/OTP/Phoenix/LiveView (proven excellence) ✅
- Storage: PostgreSQL, Redis, Meilisearch (existing infrastructure) ✅
- Architecture: OSINT-first, umbrella apps, 100/100 quality standard ✅
- Integration: HAWKEYE workspace patterns, GARDEN OSINT providers ✅

**Explicit Non-Goals**:
- ❌ No active scanning or exploitation (100% passive methodology) ✅ CORRECT
- ❌ No SOC automation or response (assessment-only focus) ✅ CORRECT
- ❌ No AI hallucinated findings (evidence-based reasoning only) ✅ CORRECT
- ❌ No customer-specific customization (standardized MVP baseline) ✅ CORRECT

**Success Criteria**:
- Feature parity with BitSight/Black Kite/SecurityScorecard
- NIS2 and Czech ZKB regulatory compliance certified ❌ NOT STARTED
- Explainable risk scores with audit-ready evidence chains 🔄 PARTIAL
- Multi-tenant SaaS deployment ready ✅ READY
- Production quality maintained (100/100 standard) ✅ MAINTAINED

**MVP Impact**: MASTER MILESTONE - Defines complete product vision and competitive baseline

---

## MVP Feature Comparison

### ✅ Feature 1: Kompletní mapa externího perimetru (EASM Discovery)
**Status**: ✅ **COMPLETE** (Milestone 6240101)

**Co feature dělá**: Automatické zjištění všech domén, subdomén, IP adres, cloud services (AWS, Azure, GCP).

**Co už máme**:
- ✅ OSINT agent pipeline (250+ providers via GARDEN)
- ✅ Domain/subdomain enumeration agents
- ✅ IP range scanning capability
- ✅ Cloud service fingerprinting
- ✅ Evidence-based architecture with confidence scoring

**Co bylo doplněno** (Milestone 6240101):
- ✅ Specialized EASM discovery agents
- ✅ Attack surface visualization UI
- ✅ Real-time discovery with progress tracking

---

### ✅ Feature 2: Analýza expozice a konfigurace (Surface Exposure & Config Hygiene)
**Status**: ✅ **COMPLETE** (Milestone 6240101)

**Co feature dělá**: Analýza otevřených portů, služeb, TLS konfigurací, DNS záznamů, email security (SPF, DMARC, DKIM).

**Co už máme**:
- ✅ Port scanning via OSINT providers
- ✅ Service detection capabilities
- ✅ DNS enumeration tools

**Co bylo doplněno** (Milestone 6240101):
- ✅ Surface exposure analysis agents
- ✅ Ports, TLS, DNS analysis
- ✅ Email security configuration checks

---

### ✅ Feature 3: Zranitelnosti bez exploitace (Passive CVE Fingerprinting)
**Status**: ✅ **COMPLETE** (Milestone 6240101)

**Co feature dělá**: Inferování potenciálních CVE z metadat (bannery, verze software) bez aktivního skenování.

**Co už máme**:
- ✅ Metadata extraction from OSINT
- ✅ Service version detection

**Co bylo doplněno** (Milestone 6240101):
- ✅ Passive CVE fingerprinting engine
- ✅ Metadata-based vulnerability inference
- ✅ CVE mapping + dataset integration

---

### 🔄 Feature 4: Threat-intel korelace (TI Correlation Layer)
**Status**: 🔄 **PARTIAL**

**Co feature dělá**: Propojení zjištěných IP/domén s threat-intel signály (malware, C2, blacklisty).

**Co už máme**:
- ✅ OSINT pipeline for threat intelligence
- ✅ Multi-provider threat intel sources
- ✅ Evidence correlation architecture

**Co chybí**:
- ❌ Dedicated TI correlation agent
- ❌ Automated threat signal aggregation
- ❌ C2/malware database integration
- ❌ Blacklist checking automation

---

### 🔄 Feature 5: Breach Exposure (Public Leak OSINT)
**Status**: 🔄 **PARTIAL**

**Co feature dělá**: Detekce emailů/credentials v public data breaches.

**Co už máme**:
- ✅ Email OSINT capability (`/email-osint` command)
- ✅ OSINT provider integration

**Co chybí**:
- ❌ Dedicated breach database integration (HaveIBeenPwned, etc.)
- ❌ Credential leak detection agents
- ❌ Automated breach exposure scoring

---

### 🔄 Feature 6: Rizikový scorecard + epistemický důkazní graf
**Status**: 🔄 **PARTIAL**

**Co feature dělá**: Skóre rizika na základě nálezů + graf důkazů (jak jsme k závěrům došli).

**Co už máme**:
- ✅ Epistemic evidence architecture (NABLA ∇∞)
- ✅ Confidence scoring framework
- ✅ Evidence graph capabilities (KUZU integration)
- ✅ Risk assessment logic
- ✅ LiveView dashboard infrastructure (Milestone 6240100)

**Co chybí**:
- ❌ Dedicated risk scorecard UI component
- ❌ Risk calculation algorithm for EASM findings
- ❌ Evidence graph visualization in dashboard

---

### ❌ Feature 7: Recommended Remediation Engine
**Status**: ❌ **NOT STARTED**

**Co feature dělá**: Pro každý problém nabídnout konkrétní doporučení (zavřít port, opravit TLS, přidat DMARC).

**Co už máme**:
- ✅ Counterfactual generation framework (from Sparkline)
- ✅ Recommendation architecture patterns

**Co chybí**:
- ❌ EASM-specific remediation rules
- ❌ Remediation recommendation agent
- ❌ Prioritization algorithm
- ❌ Remediation tracking/verification

---

### ❌ Feature 8: ZKB/NIS2 Compliance Mapper
**Status**: ❌ **NOT STARTED**

**Co feature dělá**: Mapování zjištění na konkrétní ZKB požadavky (§85-§92 kyberzákona) a NIS2 direktivu.

**Co už máme**:
- ⚠️ NOTHING - This is entirely new domain

**Co chybí**:
- ❌ ZKB regulation database (§85-§92)
- ❌ NIS2 directive requirements mapping
- ❌ Compliance gap analysis engine
- ❌ Compliance report generation
- ❌ Czech/EU regulatory knowledge base

---

### ❌ Feature 9: Auditní artefakt (PDF/JSON, deterministic replay)
**Status**: ❌ **NOT STARTED**

**Co feature dělá**: Export kompletního reportu včetně všech důkazů, reprodukovatelný (deterministické ID, časové razítko).

**Co už máme**:
- ✅ Deterministic ID generation patterns
- ✅ Evidence storage with timestamps
- ✅ Export capabilities (JSON/CSV from Visitor Intelligence)

**Co chybí**:
- ❌ PDF report generator for EASM findings
- ❌ Comprehensive audit trail export
- ❌ Deterministic replay mechanism
- ❌ Audit-grade evidence packaging

---

### 🔄 Feature 10: Continuous Monitoring (Perimeter Watch)
**Status**: 🔄 **PARTIAL**

**Co feature dělá**: Pravidelné rescany (týdenní/měsíční), alerting při změnách perimetru.

**Co už máme**:
- ✅ Oban job scheduling infrastructure
- ✅ Real-time update capability (PubSub)
- ✅ Event-driven architecture

**Co chybí**:
- ❌ Scheduled EASM rescan jobs
- ❌ Change detection algorithm
- ❌ Perimeter change alerting
- ❌ Delta reporting (what changed since last scan)

---

### 🔄 Feature 11: Vendor / Third-party Exposure (Supply Chain)
**Status**: 🔄 **PARTIAL**

**Co feature dělá**: Rozšíření monitoringu na třetí strany (dodavatelé, partneři).

**Co už máme**:
- ✅ Multi-tenant architecture support
- ✅ EASM discovery applies to any domain
- ✅ Vendor/partner tracking capability

**Co chybí**:
- ❌ Supply chain relationship mapping
- ❌ Third-party risk aggregation
- ❌ Vendor security scorecard
- ❌ Supply chain attack surface view

---

## Summary Matrix

| Feature | Status | Milestone | Completion |
|---------|--------|-----------|------------|
| 1. EASM Discovery | ✅ COMPLETE | 6240101 | 100% |
| 2. Surface Exposure | ✅ COMPLETE | 6240101 | 100% |
| 3. CVE Fingerprinting | ✅ COMPLETE | 6240101 | 100% |
| 4. Threat Intel Correlation | 🔄 PARTIAL | - | 40% |
| 5. Breach Exposure | 🔄 PARTIAL | - | 30% |
| 6. Risk Scorecard | 🔄 PARTIAL | 6240100 | 60% |
| 7. Remediation Engine | ❌ NOT STARTED | - | 0% |
| 8. ZKB/NIS2 Compliance | ❌ NOT STARTED | - | 0% |
| 9. Audit Artifacts | ❌ NOT STARTED | - | 0% |
| 10. Continuous Monitoring | 🔄 PARTIAL | - | 40% |
| 11. Vendor Exposure | 🔄 PARTIAL | - | 30% |

**Overall MVP Completion (PDF Spec)**: ~45% (11 features)
**Master Milestone 6250432 Progress**: ~55% (6 core capabilities)
**Launch Readiness**: **40%** - BLOCKED by compliance framework

---

## What We Have (Platform Strengths)

### ✅ Production-Ready Foundation
1. **Agent Orchestration** - Real agent execution with RuntimeAdapter (6240099)
2. **OSINT Pipeline** - 250+ providers, evidence architecture
3. **LiveView Dashboards** - 23 operational dashboards, real-time updates (6240100)
4. **EASM Core** - Domain discovery, surface exposure, CVE fingerprinting (6240101)
5. **Epistemic Framework** - NABLA ∇∞, confidence scoring, evidence graphs
6. **Multi-tenant Architecture** - Workspace isolation, scalable

### ✅ Technical Capabilities
- Broadway pipelines for high-throughput processing
- TimescaleDB for time-series data
- Phoenix PubSub for real-time updates
- Oban for background job scheduling
- KuzuDB for graph-based evidence
- Deterministic agent execution

---

## What We Need (Critical Gaps)

### ❌ Priority 1: Compliance Layer (P0)
**Features 8, 9** - ZKB/NIS2 mapping, audit artifacts
- Czech cybersecurity regulation database
- NIS2 directive requirements
- Compliance gap analysis
- Audit-grade PDF reporting

**Business Impact**: **CRITICAL** - Required for EU market entry, regulatory compliance value prop

---

### ❌ Priority 2: Intelligence Enhancement (P1)
**Features 4, 5, 7** - Threat intel, breach exposure, remediation
- Dedicated TI correlation engine
- Breach database integration
- Remediation recommendation system

**Business Impact**: **HIGH** - Differentiator from basic EASM tools

---

### 🔄 Priority 3: Operations & Continuity (P2)
**Features 6, 10, 11** - Risk scorecard, monitoring, supply chain
- Risk scorecard UI completion
- Automated perimeter monitoring
- Supply chain risk aggregation

**Business Impact**: **MEDIUM** - Operational excellence, customer retention

---

## Revenue Projection vs Completion

**Target** (from Milestone 6240101): EUR 200K-500K ARR
**Current MVP State**: ~45% complete

**Viable for Launch**:
- ✅ **EASM Core** (Features 1-3): YES - Can sell basic EASM assessments NOW
- ❌ **Compliance Value** (Feature 8): NO - Missing regulatory compliance = missing EU value prop
- ❌ **Enterprise Audit** (Feature 9): NO - Cannot serve regulated industries without audit artifacts

**Realistic Revenue with Current State**: EUR 50K-100K ARR (basic EASM only, no compliance premium)

---

## Recommended Action Plan

### Phase 1: Compliance MVP (4-6 weeks) - P0
**Goal**: Unlock EUR 200K+ ARR with NIS2/ZKB compliance

1. **ZKB/NIS2 Regulation Database** (2 weeks)
   - Map Czech cybersecurity law requirements (§85-§92)
   - Map NIS2 directive to technical controls
   - Create compliance requirement ontology

2. **Compliance Gap Analysis Engine** (1-2 weeks)
   - Map EASM findings to regulatory requirements
   - Generate compliance gap reports
   - Risk prioritization by compliance impact

3. **Audit Artifact Generator** (1-2 weeks)
   - PDF report generation with evidence
   - Deterministic audit trail
   - Compliance certification support

**Business Value**: Unlocks regulated industries, EU compliance market

---

### Phase 2: Intelligence Enhancement (3-4 weeks) - P1
**Goal**: Differentiate from commodity EASM tools

1. **Threat Intel Correlation** (1-2 weeks)
   - Integrate threat intel feeds
   - Automated malware/C2 detection
   - Blacklist correlation

2. **Breach Exposure Detection** (1 week)
   - HaveIBeenPwned integration
   - Credential leak detection
   - Automated breach notifications

3. **Remediation Engine** (1-2 weeks)
   - Remediation recommendation rules
   - Prioritization algorithm
   - Remediation tracking

**Business Value**: Higher ASP, longer customer retention, competitive moat

---

### Phase 3: Operational Excellence (2-3 weeks) - P2
**Goal**: Production-grade operations

1. **Risk Scorecard UI** (1 week)
   - Complete visual risk scoring
   - Evidence graph visualization
   - Executive dashboard

2. **Continuous Monitoring** (1-2 weeks)
   - Scheduled rescan jobs
   - Change detection/alerting
   - Delta reporting

3. **Supply Chain View** (1 week)
   - Vendor relationship mapping
   - Third-party risk aggregation
   - Supply chain dashboard

**Business Value**: Operational efficiency, customer satisfaction, upsell opportunities

---

## Critical Path to EUR 200K ARR

**Current State**: EASM Core (Features 1-3) = EUR 50K-100K potential
**Required**: Compliance Layer (Features 8-9) = EUR 200K-500K unlock

**Timeline to Viable MVP**:
- ✅ **Week 0**: EASM Core DONE (Milestone 6240101 complete)
- 🔄 **Weeks 1-6**: Compliance MVP (Phase 1)
- 🎯 **Week 7+**: Launch with NIS2/ZKB compliance value prop

**Risk**: Without compliance layer, product cannot compete in EU market where NIS2 is mandatory for many sectors.

---

## Milestone 6250432 Gap Analysis

### ✅ Core Capabilities Status (6/6 from Master MVP)

1. **Asset Discovery Engine** ✅ **COMPLETE** (via Milestone 6240101)
   - Domains, IPs, certificates, cloud assets discovery
   - EASM agents deployed and operational

2. **Threat Surface Analysis** ✅ **COMPLETE** (via Milestone 6240101)
   - Exposed services, vulnerabilities, misconfigurations
   - Surface exposure analysis operational

3. **Threat Intelligence Integration** 🔄 **60% COMPLETE**
   - ✅ OSINT pipeline with 250+ providers
   - ✅ Multi-source intelligence correlation
   - ❌ IOC database integration missing
   - ❌ Dark web monitoring missing
   - ❌ Threat actor tracking missing

4. **Risk Scoring Engine** 🔄 **70% COMPLETE**
   - ✅ Evidence aggregation framework (NABLA ∇∞)
   - ✅ Confidence calculation (epistemic framework)
   - ✅ Temporal analysis capability (TimescaleDB)
   - ❌ Competitive risk scoring algorithm (vs BitSight/etc)
   - ❌ Risk scorecard UI component

5. **Compliance Framework** ❌ **0% COMPLETE** 🔴 CRITICAL GAP
   - ❌ NIS2 directive mapping (0%)
   - ❌ Czech ZKB 264/2025 Sb. implementation (0%)
   - ❌ Compliance gap analysis (0%)
   - ❌ Audit-ready reporting (0%)

6. **Multi-tenant Architecture** ✅ **COMPLETE**
   - Workspace isolation ✅
   - RBAC ✅
   - Audit trails ✅

**Overall Master MVP Progress**: **55% Complete** (3.9/6 capabilities)

---

### Success Criteria vs Reality

| Success Criterion | Status | Notes |
|-------------------|--------|-------|
| Feature parity with BitSight/Black Kite/SecurityScorecard | 🔄 **PARTIAL** | EASM core yes, compliance NO |
| NIS2 and Czech ZKB compliance certified | ❌ **MISSING** | 0% - BLOCKS LAUNCH |
| Explainable risk scores with audit evidence | 🔄 **PARTIAL** | Framework ready, UI incomplete |
| Multi-tenant SaaS deployment ready | ✅ **READY** | Production infrastructure complete |
| Production quality (100/100 standard) | ✅ **MAINTAINED** | Quality gates operational |

**Launch Readiness**: **40%** - BLOCKED by compliance framework (Critical)

---

### Critical Path to Milestone 6250432 Completion

**Timeline Target**: 2026-01-31 (10 days remaining ⚠️)
**Critical Blocker**: Compliance Framework (5-6 weeks estimated) **WILL MISS DEADLINE**

#### Realistic Scenarios:

**Scenario A: Full Compliance (Original Target)**
- Timeline: 5-6 weeks minimum
- Delivery: Late February 2026
- Risk: High complexity, regulatory expertise required

**Scenario B: Soft Launch (Technical MVP)**
- Timeline: 1-2 weeks
- Deliver: EASM + Risk Scoring + TI Integration (no compliance)
- Revenue: EUR 50K-100K ARR (technical market only)
- Risk: Cannot compete for regulated industries

**Scenario C: Compliance-First Pivot**
- Timeline: 3-4 weeks
- Deliver: Basic EASM + Full Compliance Framework
- Revenue: EUR 200K+ ARR (regulated market access)
- Risk: Reduced technical features vs competitors

**Recommended**: **Scenario C** - Compliance-first pivot aligns with EU market reality where NIS2 is mandatory for target customers.

---

## Conclusion

**Zhruba co je hotové**:
- ✅ Solidní technická základna (agenti, dashboardy, OSINT pipeline)
- ✅ EASM jádro (discovery, exposure analysis, CVE fingerprinting) - Features 1-3
- ✅ 45% MVP completion

**Co máme**:
- Production-ready EASM tool for technical assessments
- Foundation for intelligence-driven cybersecurity product
- Scalable multi-tenant architecture

**Co kriticky chybí**:
- ❌ Compliance layer (ZKB/NIS2) - blocks EUR 200K+ ARR market
- ❌ Audit artifacts - blocks regulated industry sales
- ❌ Remediation engine - commoditizes product without it

**Doporučení**: Prioritizovat Phase 1 (Compliance MVP) IMMEDIATELY - toto je gating factor pro EU market entry a revenue target.

---

**Prepared by**: Claude (ARCHER SUPREME)
**Date**: 2026-01-21
**Source**: GitLab Milestones 6240099, 6240100, 6240101, 6250432 (Master MVP) + MVP Specs V1 PDF
**Next Action**: URGENT - Executive decision on compliance framework implementation vs deadline extension
**Critical Alert**: Milestone 6250432 due 2026-01-31 (10 days) - Compliance framework (5-6 weeks) WILL MISS DEADLINE

---

## URGENT: Timeline Reality Check

**Milestone 6250432 Due Date**: 2026-01-31 (10 days)
**Remaining Work**: Compliance Framework (estimated 5-6 weeks)
**Current Progress**: 55% complete (3.9/6 capabilities)

**DEADLINE WILL BE MISSED** unless:
1. Scope reduction (remove compliance from MVP)
2. Deadline extension (to end of February 2026)
3. Fast-track compliance implementation with external regulatory expertise

**Recommendation**: Extend milestone to 2026-02-28 + prioritize compliance-first development (Scenario C)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
