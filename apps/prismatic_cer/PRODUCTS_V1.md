# PRODUCTS_V1.md - Prismatic CER Product Definitions

**Version**: 1.0.0
**Created**: 2025-12-08
**Author**: ARCHER SUPREME - Product Strategy
**Classification**: STRATEGIC - REVENUE GENERATION

---

## Executive Summary

This document defines three monetizable products built on existing Prismatic Platform capabilities. Each product leverages the production-ready infrastructure (6,542 Elixir files, 251 agents, 94 commands) and specifically the `prismatic_cer` module which provides comprehensive screening, vetting, and risk assessment capabilities.

**Total Addressable Market (Czech Republic)**:
- 500-6,000 companies requiring mandatory CER/NIS2 compliance
- ~50,000 companies requiring due diligence capabilities
- ~200,000 companies with HR screening needs

**Revenue Targets**:
- **Year 1 (Pilots)**: 3-5 pilot customers = 500K-1M CZK
- **Year 2 (Growth)**: 20-50 customers = 5-15M CZK ARR
- **Year 3 (Scale)**: 100-200 customers = 25-50M CZK ARR

---

## Product 1: OSINT Deep Dossier

### Purpose

Comprehensive person/company investigation reports combining multiple OSINT sources into professional, court-admissible documentation.

### Value Proposition

**Problem Solved**: Security firms, private investigators, and HR departments need comprehensive background reports but lack access to integrated Czech registry data and the expertise to correlate findings.

**Solution**: One-click deep dossier generation combining 15+ Czech and EU data sources with professional risk scoring and PDF export.

### Target Customers

| Segment | Size (CZ) | Decision Maker | Pain Point |
|---------|-----------|----------------|------------|
| **Private Investigators** | ~500 firms | Owner/Senior Investigator | Manual research across multiple registries takes 4-8 hours per subject |
| **Security Firms** | ~200 firms | Security Director | Need comprehensive reports for client due diligence |
| **HR Departments (Enterprise)** | ~2,000 companies | HR Director/CHRO | Executive background checks for C-level hires |
| **Law Firms** | ~3,000 firms | Partner | Pre-litigation subject research and asset discovery |

### Product Specifications

#### Input Parameters

```typescript
interface DossierRequest {
  // Required - at least one identifier
  name?: string;                    // Full name (required for persons)
  email?: string;                   // Email address for digital footprint
  ico?: string;                     // Company ICO (8 digits)

  // Optional - improves accuracy
  birthDate?: Date;                 // Date of birth for disambiguation
  address?: string;                 // Known address
  phoneNumber?: string;             // Contact number

  // Configuration
  depth: 'standard' | 'comprehensive' | 'deep';
  includeDigitalFootprint: boolean; // OSINT email/social analysis
  includeAssociates: boolean;       // Connected persons/companies
  language: 'cs' | 'en';
}
```

#### Output Structure (PDF Dossier)

```
OSINT Deep Dossier Report
========================

1. EXECUTIVE SUMMARY
   - Subject Identification
   - Risk Score (0-100 scale)
   - Key Findings Summary
   - Recommendation (Clear/Review/Concern/Critical)

2. IDENTITY VERIFICATION
   - Official Registry Matches (ARES, Commercial Register)
   - Cross-reference Confidence Score
   - Known Aliases/Variations

3. LEGAL STATUS
   3.1 Insolvency (ISIR)
       - Active Proceedings
       - Historical Proceedings
       - Creditor Claims
   3.2 Court Cases (InfoSoud)
       - Civil Cases
       - Criminal Cases
       - Administrative Cases
   3.3 Executions (Exekuce)
       - Active Enforcement
       - Historical Enforcement
       - Amount Owed

4. CORPORATE CONNECTIONS
   - Companies Owned/Controlled
   - Statutory Positions
   - Beneficial Ownership
   - Nominee Risk Assessment

5. FINANCIAL INTELLIGENCE
   - Known Assets (registered)
   - Property Records
   - Vehicle Registration
   - Financial Statements (companies)

6. DIGITAL FOOTPRINT (Optional)
   6.1 Email Analysis
       - Breach Exposure
       - Account Registrations
       - Dark Web Mentions
   6.2 Social Profiles
       - LinkedIn, Facebook, Instagram
       - Professional History
   6.3 Technical Security
       - Password Intelligence
       - Account Correlation

7. MEDIA MONITORING
   - News Mentions
   - Press Releases
   - Negative Coverage

8. RISK ASSESSMENT
   - Detailed Risk Factor Breakdown
   - Evidence-Based Scoring
   - "How Prismatic Thinks" Explanation

9. APPENDICES
   - Source Documents
   - Evidence Chain
   - Query Timestamps
```

#### Technical Implementation

**Existing Modules Used**:
- `PrismaticCer.Screening` - Person screening with OSINT profiles
- `PrismaticCer.Vetting` - Company vetting with beneficial ownership
- `PrismaticCer.OSINT.DigitalProfile` - Email/breach analysis
- `PrismaticCer.OSINT.LegalEconomicRisk` - Legal/economic profiling
- `PrismaticCer.OSINT.TechnicalSecurity` - Password intelligence
- `PrismaticCer.Intelligence.EpistemicEngine` - Evidence-based reasoning
- `PrismaticCer.Reporting` - PDF generation with ChromicPDF

**New Development Required**:
- [ ] Unified dossier orchestration module (~300 LOC)
- [ ] Enhanced PDF template for dossier format (~500 LOC)
- [ ] Customer portal/API endpoint (~200 LOC)
- **Total Estimate**: ~1,000 LOC (2-3 days development)

### Pricing Strategy

#### Pilot Phase (30 Days)

| Package | Price | Includes |
|---------|-------|----------|
| **Pilot Package** | 49,000 CZK | 10 Deep Dossiers + Training + Support |

**Pilot Success Criteria**:
- Turnaround time < 24 hours
- Report accuracy > 95%
- Customer satisfaction > 8/10

#### Production Pricing

| Tier | Monthly Fee | Included Dossiers | Per Additional |
|------|-------------|-------------------|----------------|
| **Starter** | 15,000 CZK | 5 dossiers | 3,500 CZK |
| **Professional** | 35,000 CZK | 15 dossiers | 2,800 CZK |
| **Enterprise** | 75,000 CZK | 40 dossiers | 2,000 CZK |
| **Unlimited** | 150,000 CZK | Unlimited | - |

**Volume Discounts**:
- Annual prepay: 20% discount
- Multi-year: 30% discount (3-year commitment)

### Competitive Analysis

| Competitor | Price/Report | Turnaround | Sources | Advantage |
|------------|--------------|------------|---------|-----------|
| **Manual Research** | 5,000-15,000 CZK | 1-3 days | 3-5 | - |
| **ExpertBase.cz** | ~3,000 CZK | Same day | ARES only | Limited scope |
| **International (Kroll)** | $500-2,000 | 3-7 days | Variable | Not Czech-focused |
| **Prismatic Dossier** | 2,000-3,500 CZK | < 24h | 15+ sources | Full Czech registry integration, Digital OSINT, Risk scoring |

### Competitive Advantages

1. **Comprehensive Czech Coverage**: Only solution with full ISIR, InfoSoud, Exekuce integration
2. **Digital OSINT**: Breach databases, dark web, social profiling included
3. **Epistemic Intelligence**: Unique "How Prismatic Thinks" transparency feature
4. **Speed**: Automated processing delivers in hours, not days
5. **Defensibility**: Evidence chain suitable for court proceedings

---

## Product 2: Corporate DD Engine

### Purpose

Investment due diligence automation for M&A, private equity, and corporate transactions with comprehensive beneficial ownership analysis and regulatory compliance checking.

### Value Proposition

**Problem Solved**: PE firms and M&A advisors spend 40-80 hours on due diligence per target, missing critical risks due to incomplete registry access and time pressure.

**Solution**: Comprehensive corporate due diligence in under 24 hours with multi-source verification, beneficial ownership chains, and regulatory compliance scoring.

### Target Customers

| Segment | Size (CZ) | Decision Maker | Pain Point |
|---------|-----------|----------------|------------|
| **PE Firms** | ~50 active | Investment Director | Deal flow requires fast, accurate DD |
| **M&A Advisory** | ~100 firms | Partner | Manual DD delays deal closure |
| **Corporate Development** | ~200 companies | VP Corp Dev | Internal acquisition screening |
| **Banks (Corporate Lending)** | ~40 banks | Credit Risk | Loan application assessment |
| **VC Funds** | ~100 active | Partner | Startup founder background checks |

### Product Specifications

#### Input Parameters

```typescript
interface DDRequest {
  // Target Company (Required)
  ico: string;                      // Czech company ICO

  // Optional Enrichment
  foreignRegistrations?: {
    country: string;
    registrationNumber: string;
  }[];

  // Configuration
  depth: 'rapid' | 'standard' | 'comprehensive' | 'forensic';
  includeSubsidiaries: boolean;
  ownershipDepth: number;           // 1-5 levels deep
  includeSanctions: boolean;        // EU/OFAC/UN screening
  includeESG: boolean;              // Environmental, Social, Governance
  language: 'cs' | 'en';
}
```

#### Output Structure (DD Report)

```
Corporate Due Diligence Report
==============================

1. EXECUTIVE SUMMARY
   - Company Overview
   - Investment Readiness Score (0-100)
   - Key Risk Factors
   - Deal Recommendation (Proceed/Caution/Decline)

2. CORPORATE STRUCTURE
   2.1 Legal Entity Information
       - Registration Details (OR)
       - Legal Form & History
       - Share Capital
   2.2 Management & Board
       - Statutory Representatives
       - Supervisory Board
       - Key Personnel Background Checks
   2.3 Ownership Structure
       - Direct Shareholders
       - Beneficial Ownership Chain (5 levels)
       - Cross-Border Ownership (EBR)
       - Nominee Risk Assessment

3. REGULATORY COMPLIANCE
   3.1 Sanctions Screening
       - EU Sanctions Lists
       - OFAC SDN List
       - UN Security Council
       - Match Confidence Scoring
   3.2 Tax Compliance
       - VAT Registration Status
       - Unreliable Payer Check
       - Tax Authority Flags
   3.3 Industry-Specific
       - Sector Licenses
       - Permits & Authorizations

4. LEGAL RISK ASSESSMENT
   4.1 Insolvency Analysis
       - Current Proceedings
       - Historical Proceedings
       - Creditor Exposure
   4.2 Litigation Profile
       - Active Court Cases
       - Historical Cases
       - Case Outcomes Analysis
   4.3 Enforcement Proceedings
       - Active Executions
       - Amount at Risk
       - Asset Encumbrance

5. FINANCIAL ANALYSIS
   5.1 Capital Structure
       - Equity Position
       - Debt Profile
   5.2 Financial Health Indicators
       - Available from Public Filings
       - Profitability Trends
       - Liquidity Position
   5.3 Related Party Transactions
       - Identified Relationships
       - Risk Assessment

6. COUNTERPARTY ANALYSIS
   6.1 Key Customers (if available)
   6.2 Key Suppliers
   6.3 Business Relationships

7. SUBSIDIARIES & AFFILIATES
   - Full Corporate Tree
   - Individual Risk Assessments
   - Consolidated Risk View

8. ESG ASSESSMENT (Optional)
   - Environmental Compliance
   - Social Responsibility Indicators
   - Governance Quality

9. RISK MATRIX
   - Category Breakdown
   - Weighted Scoring
   - Priority Issues
   - Mitigation Recommendations

10. APPENDICES
    - Data Sources
    - Methodology
    - Evidence Documentation
```

#### Technical Implementation

**Existing Modules Used**:
- `PrismaticCer.Vetting` - Comprehensive supplier vetting
- `PrismaticCer.BeneficialOwnership` - Multi-source ownership verification
- `PrismaticCer.Sanctions` - EU/OFAC/UN sanctions screening
- `PrismaticCer.TaxAuthority` - Tax compliance checking
- `PrismaticCer.NomineeRisk` - Nominee structure detection
- `PrismaticOsintSources.Adapters.EU.EBR` - Cross-border ownership
- `PrismaticCer.Risk.Calculator` - Risk scoring engine

**New Development Required**:
- [ ] DD orchestration module with subsidiary traversal (~500 LOC)
- [ ] Enhanced ownership chain visualization (~300 LOC)
- [ ] ESG assessment module (~400 LOC)
- [ ] Investment-focused PDF template (~600 LOC)
- **Total Estimate**: ~1,800 LOC (4-5 days development)

### Pricing Strategy

#### Pilot Phase (30 Days)

| Package | Price | Includes |
|---------|-------|----------|
| **Pilot Package** | 89,000 CZK | 5 Full DD Reports + Training + Analyst Support |

**Pilot Success Criteria**:
- Report delivery < 24 hours
- Beneficial ownership accuracy > 90%
- Identified 100% of public legal issues
- Customer would recommend to peers

#### Production Pricing

| Tier | Monthly Fee | Included Reports | Per Additional |
|------|-------------|------------------|----------------|
| **Deal Flow** | 35,000 CZK | 3 reports | 12,000 CZK |
| **Active** | 75,000 CZK | 8 reports | 9,000 CZK |
| **High Volume** | 150,000 CZK | 20 reports | 6,000 CZK |
| **Enterprise** | Custom | Unlimited | - |

**Add-ons**:
- Cross-border verification (EU): +5,000 CZK per target
- Forensic depth: +15,000 CZK per target
- Management team screening: +8,000 CZK per report

### Competitive Advantages

1. **Ownership Chain Depth**: 5-level beneficial ownership with EBR cross-border integration
2. **Sanctions Integration**: Real-time EU/OFAC/UN screening with confidence scoring
3. **Speed**: 24-hour turnaround vs 3-7 days industry standard
4. **Czech Expertise**: Deep understanding of Czech corporate structures
5. **Nominee Detection**: Proprietary algorithm for identifying hidden ownership

---

## Product 3: CER-lite HR Screening

### Purpose

Employee and contractor background verification for HR departments requiring streamlined compliance with Czech labor law and CER requirements.

### Value Proposition

**Problem Solved**: HR departments need background checks for new hires but current solutions are slow, expensive, and provide limited Czech registry access.

**Solution**: Fast, affordable background screening with comprehensive Czech registry integration, OSINT enhancement, and CER compliance scoring for regulated industries.

### Target Customers

| Segment | Size (CZ) | Decision Maker | Pain Point |
|---------|-----------|----------------|------------|
| **Critical Infrastructure** | 500-6,000 | CISO/Security Director | Mandatory CER compliance screening |
| **Enterprise HR** | ~5,000 | CHRO/HR Director | Executive and sensitive position screening |
| **Staffing Agencies** | ~1,000 | Owner/Director | Volume contractor screening |
| **SMB HR** | ~50,000 | Owner/HR Manager | Affordable background checks |
| **Security Clearance** | ~200 | Security Officer | Government contractor screening |

### Product Specifications

#### Input Parameters

```typescript
interface ScreeningRequest {
  // Required
  name: string;                     // Full name

  // Recommended
  birthDate?: Date;                 // Date of birth
  email?: string;                   // Email for digital check

  // Employment Context
  position?: string;                // Job title
  accessLevel?: 'standard' | 'sensitive' | 'critical';
  employerIco?: string;             // Employer company ICO

  // Configuration
  screeningType: 'basic' | 'standard' | 'enhanced' | 'cer_compliant';
  includeDigitalProfile: boolean;
  includeCreditCheck: boolean;      // Requires consent
  language: 'cs' | 'en';
}
```

#### Screening Levels

| Level | Price | Turnaround | Checks Included |
|-------|-------|------------|-----------------|
| **Basic** | 500 CZK | 15 min | ISIR, Basic Court, Executors |
| **Standard** | 1,200 CZK | 2 hours | + Detailed Court, Company Connections |
| **Enhanced** | 2,500 CZK | 4 hours | + Digital Profile, Technical Security |
| **CER Compliant** | 4,500 CZK | 8 hours | + Full OSINT, Epistemic Scoring |

#### Output Structure (Screening Report)

```
Employee Screening Report
=========================

1. SUMMARY
   - Candidate: [Name]
   - Position: [Title]
   - Screening Level: [Type]
   - Overall Assessment: CLEAR / REVIEW / CONCERN
   - Risk Score: [0-100]

2. IDENTITY VERIFICATION
   - Name Match Confidence
   - Registry Cross-Reference

3. LEGAL HISTORY
   - Insolvency Check: [Status]
   - Court Cases: [Count] found
   - Execution Proceedings: [Count] found

4. FINDINGS DETAIL
   [For each finding]
   - Source
   - Type
   - Severity
   - Description
   - Relevance to Position

5. DIGITAL PROFILE (if included)
   - Email Verification
   - Breach Exposure
   - Social Presence
   - Technical Security Posture

6. RISK ASSESSMENT
   - Score Breakdown
   - Position Suitability
   - "How Prismatic Thinks" Explanation

7. RECOMMENDATION
   - Hire / Conditional Hire / Do Not Recommend
   - Conditions (if any)
   - Follow-up Actions

8. COMPLIANCE ATTESTATION
   - CER Compliance Status
   - Regulatory Requirements Met
```

#### Technical Implementation

**Existing Modules Used**:
- `PrismaticCer.Screening` - Complete v2.0 screening with OSINT
- `PrismaticCer.OSINT.DigitalProfile` - Email/breach analysis
- `PrismaticCer.OSINT.TechnicalSecurity` - Security posture
- `PrismaticCer.OSINT.SupplierRisk` - Employment history
- `PrismaticCer.Intelligence.EpistemicEngine` - Evidence reasoning
- `PrismaticCer.Reporting` - PDF generation

**New Development Required**:
- [ ] HR-focused screening orchestration (~200 LOC)
- [ ] Simplified PDF template for HR use (~300 LOC)
- [ ] Bulk screening API endpoint (~200 LOC)
- [ ] Consent management integration (~200 LOC)
- **Total Estimate**: ~900 LOC (2 days development)

### Pricing Strategy

#### Pilot Phase (30 Days)

| Package | Price | Includes |
|---------|-------|----------|
| **Pilot Package** | 29,000 CZK | 30 Screenings (any level) + Training + Support |

**Pilot Success Criteria**:
- Turnaround time meets SLA (15 min - 8 hours by level)
- False positive rate < 5%
- Integration with HR workflow successful
- Volume projection validated

#### Production Pricing

| Tier | Monthly Fee | Included Screenings | Per Additional |
|------|-------------|---------------------|----------------|
| **Starter** | 12,000 CZK | 15 standard | 800 CZK |
| **Growth** | 25,000 CZK | 40 standard | 625 CZK |
| **Enterprise** | 50,000 CZK | 100 standard | 500 CZK |
| **High Volume** | 100,000 CZK | 250 standard | 400 CZK |

**Level Multipliers**:
- Basic: 0.5x
- Standard: 1.0x
- Enhanced: 2.0x
- CER Compliant: 3.5x

**Volume Discounts**:
- 500+ screenings/month: 30% discount
- 1,000+ screenings/month: 40% discount
- Annual commitment: Additional 15% discount

### Competitive Analysis

| Competitor | Price | Turnaround | Czech Coverage |
|------------|-------|------------|----------------|
| **Manual HR** | 1,000-3,000 CZK | 2-5 days | Limited |
| **Background.cz** | ~800 CZK | 24h | ISIR only |
| **HireRight** | $50-150 | 3-5 days | Minimal CZ |
| **Prismatic CER-lite** | 500-4,500 CZK | 15 min - 8h | Comprehensive |

### Competitive Advantages

1. **Speed**: 15 minutes for basic check vs 24+ hours industry standard
2. **CER Compliance**: Only solution with built-in CER/NIS2 compliance scoring
3. **Digital OSINT**: Breach and dark web checks included at enhanced level
4. **Transparency**: "How Prismatic Thinks" explainability for GDPR compliance
5. **Scalability**: Built for volume with API integration

---

## Implementation Roadmap

### Phase 1: MVP Development (Week 1-2)

**OSINT Deep Dossier**:
- [ ] Create unified dossier orchestration module
- [ ] Develop dossier PDF template
- [ ] Build customer intake form/API
- [ ] Integration testing

**Corporate DD Engine**:
- [ ] Create DD orchestration with subsidiary traversal
- [ ] Ownership chain visualization
- [ ] DD-focused PDF template
- [ ] Integration testing

**CER-lite HR Screening**:
- [ ] HR-focused screening wrapper
- [ ] Simplified PDF template
- [ ] Bulk screening endpoint
- [ ] Integration testing

### Phase 2: Pilot Launch (Week 3-4)

- [ ] Recruit 1-2 pilot customers per product
- [ ] Conduct onboarding and training
- [ ] Process pilot requests with hands-on support
- [ ] Collect feedback and iterate

### Phase 3: Production Launch (Week 5-8)

- [ ] Implement pilot feedback
- [ ] Build customer portal
- [ ] Set up billing integration
- [ ] Launch marketing materials
- [ ] Scale pilot to paid customers

---

## Success Metrics

### Product-Level KPIs

| Product | KPI | Target |
|---------|-----|--------|
| **OSINT Deep Dossier** | Avg Turnaround | < 24 hours |
| | Accuracy Rate | > 95% |
| | Customer NPS | > 50 |
| **Corporate DD Engine** | Turnaround | < 24 hours |
| | Ownership Accuracy | > 90% |
| | Issues Identified | 100% of public records |
| **CER-lite HR Screening** | Basic Turnaround | < 15 minutes |
| | False Positive Rate | < 5% |
| | Volume per Customer | > 10/month avg |

### Business KPIs

| Metric | Year 1 Target | Year 2 Target |
|--------|---------------|---------------|
| Pilot Conversions | 3-5 | N/A |
| Paying Customers | 5-10 | 50-100 |
| ARR (CZK) | 1-2M | 10-25M |
| Customer Retention | > 80% | > 90% |
| NPS | > 40 | > 60 |

---

## Risk Assessment

### Technical Risks

| Risk | Impact | Mitigation |
|------|--------|------------|
| Registry API changes | High | Version monitoring, fallback sources |
| Performance at scale | Medium | Load testing, caching, async processing |
| PDF generation issues | Low | Fallback to HTML, ChromicPDF proven |

### Business Risks

| Risk | Impact | Mitigation |
|------|--------|------------|
| Price sensitivity | Medium | Tiered pricing, value demonstration |
| Long sales cycles | High | Pilot program, quick wins |
| Competition response | Medium | First-mover advantage, feature depth |

### Regulatory Risks

| Risk | Impact | Mitigation |
|------|--------|------------|
| GDPR compliance | High | Consent management, data minimization |
| Data retention | Medium | Automated purging, clear policies |
| Cross-border data | Low | Czech-focused, EU-compliant |

---

## Appendix: Technical Debt Considerations

### Current Platform State

- **Quality Score**: 68/100 (11/13 perfect domains)
- **Compilation Warnings**: 0 in critical modules
- **Test Coverage**: Production-ready for core CER functionality

### Pre-Launch Requirements

1. **PrismaticCer module stability**: Verified
2. **PDF generation reliability**: ChromicPDF proven
3. **API rate limiting**: To be implemented for production
4. **Customer portal authentication**: To be implemented

---

**Document Classification**: STRATEGIC - REVENUE GENERATION

**Next Steps**:
1. Review with stakeholders
2. Prioritize development order
3. Identify pilot customer candidates
4. Begin Phase 1 development

---

*ARCHER SUPREME - Product Strategy Division*
*"Converting impossible objectives into routine tactical victories."*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
