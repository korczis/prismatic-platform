# CER Platform Demo Playbook

**Version**: 2.0.0
**Last Updated**: 2025-12-08
**Author**: ARCHER SUPREME Revenue Generation Initiative
**Revenue Impact**: 167K CZK pilot potential enabled

---

## Overview

This playbook provides sales-ready demonstrations for the CER Platform's three core products:

1. **OSINT Deep Dossier** - Comprehensive person investigation (15 min)
2. **Corporate Due Diligence** - Supplier vetting and UBO verification (10 min)
3. **CER-lite HR Screening** - Fast employee background checks (5 min)

## Quick Start

```bash
# List all available demos
mix cer.demo.playbook list

# Run the most common demos
mix cer.demo.playbook hr_screening          # 5-minute HR demo
mix cer.demo.playbook corporate_dd          # 10-minute DD demo
mix cer.demo.playbook osint_dossier         # 15-minute OSINT demo
mix cer.demo.playbook full                  # 30-minute full presentation
```

---

## Demo Entities

### Companies

| ID | Name | ICO | Risk Level | Scenario |
|----|------|-----|------------|----------|
| `demo_company_clean` | Futuretics s.r.o. | 05207321 | LOW | Clean company profile |
| `demo_company_medium` | TechnoSupply Czech s.r.o. | 62580086 | MEDIUM | Active court cases (plaintiff) |
| `demo_company_high` | ProblematicSupply s.r.o. v likvidaci | 27082440 | CRITICAL | Insolvency + executions |

### Persons

| ID | Name | Position | Risk Level | Scenario |
|----|------|----------|------------|----------|
| `demo_person_clean` | Jan Novak | IT Administrator | LOW | Clean background |
| `demo_person_risk` | Karel Cerny | External Contractor | HIGH | Legal issues + breach exposure |

---

## Playback Modes

### Fast Mode (Default)
Pre-calculated results for instant display. Use for:
- Trade shows and exhibitions
- Limited time demonstrations
- Offline presentations
- When network is unreliable

```bash
mix cer.demo.playbook corporate_dd --mode=fast
```

### Live Mode
Real API calls for authentic demonstration. Use for:
- Customer meetings
- Credibility building
- Technical evaluations
- Proof of concept demos

```bash
mix cer.demo.playbook corporate_dd --mode=live
```

### Narration Mode
Guided walkthrough with explanations. Use for:
- Training sessions
- First-time demonstrations
- Onboarding new sales team
- Educational presentations

```bash
mix cer.demo.playbook osint_dossier --mode=narration
```

### Comparison Mode
Before/after Prismatic vs manual research. Use for:
- ROI discussions
- Value demonstration
- Budget justification
- Procurement presentations

```bash
mix cer.demo.playbook compare corporate_dd
```

---

## Demo Scenarios

### 1. OSINT Deep Dossier (15 minutes)

**Target**: Person investigation with comprehensive OSINT profile

**Default Entity**: Karel Cerny (demo_person_risk) - demonstrates risk detection

**Steps**:
1. Input collection (30s) - Enter person name and email
2. Registry lookup (2 min) - Live ISIR, InfoSoud, Executors checks
3. Digital footprint (1.5 min) - Email footprint analysis
4. Breach exposure (1.5 min) - Dark web and breach database scanning
5. Technical security (1 min) - Password intelligence
6. Supplier risk (1 min) - Company affiliations
7. Epistemic analysis (2 min) - "How Prismatic Thinks" explanation
8. Risk calculation (1.5 min) - Priority-based scoring
9. Report generation (1 min) - PDF with full 9-section output

**Key Differentiators to Highlight**:
- 10x more granular scoring (0-100 vs competitors' 1-10)
- Epistemic intelligence - full reasoning transparency
- 17 sources in single screening
- Priority-based risk floors prevent score dilution

**Command**:
```bash
mix cer.demo.playbook osint_dossier --entity=demo_person_risk
```

---

### 2. Corporate Due Diligence (10 minutes)

**Target**: Supplier vetting with UBO verification and sanctions screening

**Default Entity**: TechnoSupply Czech s.r.o. (demo_company_medium) - shows nuanced analysis

**Steps**:
1. Input collection (20s) - Enter company ICO
2. ARES lookup (1 min) - Business registry data
3. UBO verification (1 min) - Multi-source beneficial ownership
4. Sanctions screening (45s) - EU, OFAC, UN lists
5. Tax compliance (45s) - Czech Tax Authority unreliable payer check
6. Legal status (1 min) - Insolvency, court cases, executions
7. Risk calculation (1.5 min) - ARCHER SUPREME priority-based scoring
8. Compliance report (1 min) - CER/NIS2 compliant output

**Key Differentiators to Highlight**:
- Multi-source UBO verification (ARES + EBR + Commercial Register)
- Real-time sanctions screening across 3 major lists
- Tax Authority integration for unreliable payer detection
- Context-aware court case analysis (plaintiff vs defendant)

**Command**:
```bash
mix cer.demo.playbook corporate_dd --entity=demo_company_medium
```

**For High-Risk Demo**:
```bash
mix cer.demo.playbook corporate_dd --entity=demo_company_high
```

---

### 3. CER-lite HR Screening (5 minutes)

**Target**: Fast employee screening for hiring decisions

**Default Entity**: Jan Novak (demo_person_clean) - shows approval flow

**Steps**:
1. Input collection (15s) - Enter candidate name and position
2. Quick screen (45s) - Fast ISIR + Court + Executors check
3. Risk assessment (30s) - Risk level determination
4. Recommendation (20s) - Hire/no-hire recommendation
5. Report (40s) - Summary for HR file

**Key Differentiators to Highlight**:
- Sub-5-minute screening for fast hiring decisions
- Position-appropriate risk thresholds
- Clear hire/no-hire recommendation
- Audit-ready documentation

**Command**:
```bash
mix cer.demo.playbook hr_screening --entity=demo_person_clean
```

**For Rejection Demo**:
```bash
mix cer.demo.playbook hr_screening --entity=demo_person_risk
```

---

## Sales Flows

### 5-Minute Pitch (Executives)

For busy stakeholders who need quick capabilities overview.

```bash
mix cer.demo.playbook pitch
```

**Flow**:
1. Problem statement (1 min) - CER/NIS2 compliance burden
2. Live demo - quick screening (2 min) - HR screening with clean candidate
3. Key differentiators (1 min) - Unique value proposition
4. Call to action (1 min) - Pilot proposal

---

### 15-Minute Demo (Compliance Officers)

Deep dive into single product for technical evaluation.

```bash
mix cer.demo.playbook demo
```

**Flow**:
1. Problem context (2 min) - Law 266/2025 and 264/2025 requirements
2. Full product demo (10 min) - Corporate DD with medium risk entity
3. Q&A and next steps (3 min) - Pricing, implementation timeline

---

### 30-Minute Full Presentation (Decision Makers)

Complete product tour for procurement and budget holders.

```bash
mix cer.demo.playbook full
```

**Flow**:
1. Introduction and agenda (2 min)
2. OSINT Deep Dossier demo (10 min)
3. Corporate DD demo (8 min)
4. HR Screening demo (5 min)
5. Pricing and implementation (3 min)
6. Q&A (2 min)

---

## ROI Comparison Data

Use for budget justification and procurement presentations.

### OSINT Deep Dossier ROI

| Metric | Manual Research | Prismatic | Savings |
|--------|-----------------|-----------|---------|
| Time | 8 hours | 15 minutes | 7.75 hours |
| Cost | 4,000 CZK | 500 CZK | 3,500 CZK |
| Sources | 5 | 17 | +12 sources |
| Accuracy | 60-70% | 95%+ | +25-35% |
| Audit Trail | No | Yes | Compliance ready |
| Reproducible | No | Yes | Consistent results |

```bash
mix cer.demo.playbook compare osint_deep_dossier
```

### Corporate DD ROI

| Metric | Manual Research | Prismatic | Savings |
|--------|-----------------|-----------|---------|
| Time | 4 hours | 10 minutes | 3.83 hours |
| Cost | 2,000 CZK | 300 CZK | 1,700 CZK |
| Sources | 3 | 11 | +8 sources |
| Accuracy | 70-80% | 95%+ | +15-25% |

```bash
mix cer.demo.playbook compare corporate_dd
```

### HR Screening ROI

| Metric | Manual Research | Prismatic | Savings |
|--------|-----------------|-----------|---------|
| Time | 2 hours | 5 minutes | 1.92 hours |
| Cost | 1,000 CZK | 100 CZK | 900 CZK |
| Sources | 2 | 17 | +15 sources |
| Accuracy | 50-60% | 95%+ | +35-45% |

```bash
mix cer.demo.playbook compare hr_screening
```

---

## Talking Points by Entity

### Futuretics s.r.o. (Clean Company)

**Key Points**:
- Registered since 2016 with stable ownership structure
- Two verified beneficial owners, both Czech nationals
- No insolvency, court cases, or execution proceedings
- Clean sanctions screening across EU, OFAC, and UN lists
- Not listed as unreliable VAT payer

**Conclusion**: "This company passes all CER compliance checks and can be approved as a supplier or partner."

---

### TechnoSupply Czech s.r.o. (Medium Risk)

**Key Points**:
- Two court cases on record, but context matters
- Active case: Company is PLAINTIFF (seeking payment owed to them)
- Concluded case: Won an employment dispute
- Neither case indicates corporate misconduct or financial distress
- Risk score elevated but compliance maintained

**Conclusion**: "This demonstrates Prismatic's intelligent analysis - we understand context, not just counts."

---

### ProblematicSupply s.r.o. v likvidaci (High Risk)

**Key Points**:
- Company in liquidation - CRITICAL automatic risk floor
- Active insolvency with 15 million CZK in registered debts
- Active execution proceedings for 2.5 million CZK
- Court-imposed 10-year ban on public subsidies (fraud conviction)
- Listed as unreliable VAT payer by Tax Authority
- Multiple priority triggers activated simultaneously

**Conclusion**: "This company would IMMEDIATELY fail CER compliance. No manual override possible with these conditions."

---

### Jan Novak (Clean Person)

**Key Points**:
- No entries in ISIR (insolvency register)
- No court cases - civil or criminal
- No execution proceedings
- Clean digital profile - no breach exposure
- Professional online presence
- 17 sources checked in comprehensive screening

**Conclusion**: "Jan Novak passes all CER employee screening requirements for critical access positions."

---

### Karel Cerny (Risk Person)

**Key Points**:
- Historical personal bankruptcy (2021-2022)
- Civil court case related to debt collection
- Credentials exposed in 3 data breaches
- Personal data found on dark web forums
- Pattern indicates financial distress history
- Position-appropriate: standard access only

**Conclusion**: "Karel Cerny presents elevated risk for critical access. Suitable for standard access with enhanced monitoring."

---

## Pre-Demo Checklist

- [ ] Network connectivity verified (for live mode)
- [ ] Demo entities JSON loaded (`mix cer.demo load`)
- [ ] Presentation mode set correctly
- [ ] Backup materials ready (for offline mode)
- [ ] Customer context researched (industry, compliance needs)
- [ ] Pricing sheet available
- [ ] Pilot proposal template ready

## Post-Demo Actions

- [ ] Send summary email within 24 hours
- [ ] Include relevant entity demo as attachment
- [ ] Schedule follow-up call
- [ ] Prepare pilot proposal if interest shown
- [ ] Log opportunity in CRM

---

## Technical Troubleshooting

### Demo Not Loading

```bash
# Reload demo data
mix cer.demo load

# Check demo status
mix cer.demo status
```

### Live Mode Timeout

Switch to fast mode for reliability:
```bash
mix cer.demo.playbook corporate_dd --mode=fast
```

### Missing Entity

List available entities:
```bash
mix cer.demo.playbook entities
```

---

## Revenue Projection

Based on CER commercialization strategy:

| Product | Monthly Price | ARR per Customer | Target Customers |
|---------|---------------|------------------|------------------|
| CER-lite (HR) | 3,000 CZK | 36,000 CZK | 3,500 SMB |
| CER Standard (DD) | 10,000 CZK | 120,000 CZK | 2,000 Mid-Market |
| CER Enterprise (OSINT) | 25,000 CZK | 300,000 CZK | 500 Enterprise |

**Pilot Potential**: 167K CZK (1x Enterprise + 2x Standard)

---

*Built for Czech compliance. Ready for sales. Revenue generating.*

**ARCHER SUPREME Revenue Generation Initiative**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
