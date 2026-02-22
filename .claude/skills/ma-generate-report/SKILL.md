---
name: ma-generate-report
description: Generate comprehensive M&A due diligence report consolidating all workstream findings.
---

# /ma-generate-report

Generate comprehensive M&A due diligence report consolidating all workstream findings.

## Command Specification

`command-spec yaml command-spec: name: "ma-generate-report" version: "1.0.0" description: "Generate comprehensive M&A due diligence report" agents: primary: "ma-deal-manager" supporting: - "ma-financial-analyst" - "ma-tech-assessor" - "ma-market-analyst" - "ma-risk-assessor" - "ma-integration-planner" parameters: deal-id: type: "string" required: true description: "Deal ID to generate report for" example: "deal_ma_2025_001" type: type: "enum" required: true options: ["executive", "detailed", "financial", "technical", "market", "risk", "integration"] description: "Type of report to generate" format: type: "enum" required: false default: "markdown" options: ["markdown", "pdf", "pptx", "html"] description: "Output format for report" sections: type: "array" required: false description: "Specific sections to include (for detailed reports)" example: ["valuation", "synergies", "risks", "integration"] workflow: - step: "Validate deal and due diligence completion" agent: "ma-deal-manager" - step: "Gather findings from all workstreams" agent: "ma-deal-manager" - step: "Consolidate financial analysis" agent: "ma-financial-analyst" - step: "Consolidate technical assessment" agent: "ma-tech-assessor" - step: "Consolidate market analysis" agent: "ma-market-analyst" - step: "Consolidate risk assessment" agent: "ma-risk-assessor" - step: "Add integration planning (if requested)" agent: "ma-integration-planner" - step: "Generate report in requested format" agent: "ma-deal-manager" - step: "Return report path and summary" agent: "ma-deal-manager" returns: type: "object" properties: report_path: "string" report_type: "string" format: "string" generated_at: "datetime" examples: - command: "/ma-generate-report --deal-id deal_ma_2025_001 --type executive --format pdf" description: "Generate executive summary PDF for board presentation" - command: "/ma-generate-report --deal-id deal_ma_2025_001 --type detailed --sections valuation,synergies,risks" description: "Generate detailed report with specific sections" - command: "/ma-generate-report --deal-id deal_ma_2025_001 --type financial --format excel" description: "Generate financial analysis report in Excel format" metadata: category: "m&a" classification: "strategic" requires_approval: false audit_log: true`

## Usage

Generate executive summary for board presentation:

```bash
/ma-generate-report --deal-id deal_ma_2025_001 --type executive --format pdf
```

Generate detailed report with specific sections:

```bash
/ma-generate-report --deal-id deal_ma_2025_001 --type detailed --sections valuation,synergies,risks,integration
```

Generate technical assessment report:

```bash
/ma-generate-report --deal-id deal_ma_2025_001 --type technical --format markdown
```

## Report Types

### Executive Summary **Purpose**: Board-level decision making **Sections**: - Deal overview and
strategic rationale - Valuation range and recommendation - Key opportunities and synergies - Top 5
risks and mitigation strategies - Go/No-Go recommendation with justification **Length**: 5-10 pages
**Audience**: Board of Directors, CEO, Investment Committee

### Detailed Report **Purpose**: Comprehensive due diligence documentation **Sections**: - All
workstream findings (financial, technical, market, risk) - Complete valuation analysis with 3
methodologies - Detailed synergy quantification and realization plan - Comprehensive risk register
with mitigation strategies - Integration planning and timeline **Length**: 50-100 pages
**Audience**: M&A team, legal counsel, integration team

### Financial Analysis **Purpose**: Financial deep-dive and valuation **Sections**: - Historical
financial analysis (3 years) - Quality of earnings assessment - DCF, multiples, and precedent
transaction valuation - Revenue and cost synergy modeling - Financial risk assessment **Length**:
20-30 pages **Audience**: CFO, investment team, financial advisors

### Technical Assessment **Purpose**: Technology evaluation and integration planning **Sections**: -
Technology stack analysis - Architecture assessment and scoring - Security posture and
vulnerabilities - IP portfolio review - Integration complexity and effort estimation **Length**:
15-25 pages **Audience**: CTO, engineering leadership, security team

### Market Analysis **Purpose**: Market opportunity and competitive landscape **Sections**: - Market
sizing (TAM/SAM/SOM) - Competitive landscape and Porter's Five Forces - Customer segmentation and
personas - Market trends and growth opportunities - Pricing power evaluation **Length**: 15-20 pages
**Audience**: CMO, product leadership, business development

### Risk Assessment **Purpose**: Risk identification and mitigation **Sections**: - Comprehensive
risk inventory (financial, operational, market, tech, legal) - Risk scoring matrix (probability ×
impact) - Risk correlation analysis - Mitigation strategies and contingency plans - Risk monitoring
framework **Length**: 20-30 pages **Audience**: CEO, CFO, board risk committee

### Integration Planning **Purpose**: Post-merger integration roadmap **Sections**: - Integration
strategy and approach - Synergy realization plan with timeline - Organizational design and cultural
integration - System integration roadmap - Change management and communication strategy **Length**:
30-40 pages **Audience**: Integration team, HR, IT, operations

## Returns

```json
{
  "report_path": ".claude/reports/ma/deal_ma_2025_001_executive_summary.pdf",
  "report_type": "executive",
  "format": "pdf",
  "deal_id": "deal_ma_2025_001",
  "target_company": "TechCorp Inc",
  "pages": 8,
  "sections": [
    "Executive Summary",
    "Strategic Rationale",
    "Valuation Analysis",
    "Key Opportunities",
    "Top Risks",
    "Recommendation"
  ],
  "generated_at": "2025-12-13T14:30:00Z",
  "generated_by": "ma-deal-manager"
}
```

## Integration

Integrates with: - `ma-deal-manager` for report coordination - All specialist agents for findings
consolidation - Report generation engine (Markdown → PDF/PPTX conversion) - Document storage and
version control

## See Also

- `/ma-create-deal` - Create new M&A deal - `/ma-start-dd` - Start due diligence process -
`/ma-update-status` - Update deal status

---

**AIAD Version**: 1.0.0 **Created**: 2025-12-13 **Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
