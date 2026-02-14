+++
title = "M&A Intelligence Agents"
weight = 6
[extra]
icon = "briefcase"
color = "emerald"
agent_count = 28
commands = ["/ma-analyze", "/ma-dashboard", "/ma-create", "/presales"]
description = "Mergers & acquisitions due diligence and deal intelligence"
+++

## Overview

M&A Intelligence agents provide comprehensive support for mergers, acquisitions, and investment analysis. From initial screening to deep due diligence, these agents automate the intelligence-gathering process.

## Agent Roster

| Agent | Level | Role | Specialization |
|-------|-------|------|----------------|
| **ma-intelligence-supreme** | L4 | M&A Command | Full deal lifecycle |
| **due-diligence-commander** | L3 | Due Diligence | Deep investigation coordination |
| **presales-analyst** | L3 | Presales Intel | Opportunity qualification |
| **deal-tracker** | L2 | Deal Management | Pipeline tracking |
| **valuation-analyst** | L2 | Valuation | Financial analysis |

## Key Capabilities

### Deal Lifecycle Management

```
Discovery → Screening → Analysis → Due Diligence → Closing
    ↓           ↓          ↓            ↓            ↓
 Target ID   Fit Score  Financials  Deep Dive    Report
 Market Scan Risk Flag  Strategic   Legal/Tax    Recommend
             Go/No-Go   Synergies   Compliance
```

### Due Diligence Domains

| Domain | Coverage | Depth |
|--------|----------|-------|
| **Financial** | Revenue, EBITDA, Cash Flow | 5-year analysis |
| **Legal** | Contracts, IP, Litigation | Full exposure |
| **Tax** | Structure, Obligations | Cross-border |
| **Operational** | Processes, Technology | Efficiency audit |
| **HR** | Key personnel, Culture | Retention risk |
| **Compliance** | Regulatory, Licenses | Gap analysis |
| **Cyber** | Security posture, Breaches | External scan |

### Presales Intelligence

```elixir
# Opportunity qualification
{:ok, assessment} = Prismatic.Presales.assess(%{
  company: "Target Corp",
  deal_size: "5M-10M EUR",
  industry: :technology
})

# Result structure
%{
  fit_score: 0.85,
  risk_factors: [:key_person_dependency, :revenue_concentration],
  recommended_approach: :strategic_acquisition,
  next_steps: ["Request financials", "Schedule management meeting"]
}
```

### Report Generation

Automated report types:

- Investment Memorandum
- Due Diligence Summary
- Risk Assessment Matrix
- Synergy Analysis
- Integration Roadmap

## Integration Points

- **[OSINT](@/glossary/osint.md) Agents**: Background intelligence
- **Security Agents**: Cyber due diligence
- **Czech [Registry](@/glossary/registry-otp.md)**: Corporate data, ownership
- **Dashboard**: [LiveView](@/glossary/liveview.md) deal pipeline

## Commands

| Command | Description | Authority |
|---------|-------------|-----------|
| `/ma-analyze` | Full M&A analysis | L3 |
| `/ma-dashboard` | Interactive deal dashboard | L2+ |
| `/ma-create` | Create new deal record | L2+ |
| `/ma-start-dd` | Initiate due diligence | L3 |
| `/ma-report` | Generate M&A report | L2+ |
| `/presales` | Presales intelligence | L2+ |
