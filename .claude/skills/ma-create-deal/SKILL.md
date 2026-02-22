---
name: ma-create-deal
description: Create new M&A deal with complete initialization and workflow setup.
---

# /ma-create-deal

Create new M&A deal with complete initialization and workflow setup.

## Command Specification

`command-spec yaml command-spec: name: "ma-create-deal" version: "1.0.0" description: "Create new M&A deal with complete initialization" agents: primary: "ma-deal-manager" supporting: - "ma-financial-analyst" - "ma-tech-assessor" - "ma-market-analyst" parameters: target: type: "string" required: true description: "Target company name" example: "TechCorp Inc" value: type: "number" required: false description: "Deal value in USD" example: 150000000 rationale: type: "string" required: true description: "Strategic rationale for the acquisition" example: "Technology acquisition for AI capabilities + market expansion" timeline: type: "number" required: false default: 90 description: "Deal timeline in days" example: 120 workflow: - step: "Validate parameters" agent: "ma-deal-manager" - step: "Create deal record" agent: "ma-deal-manager" - step: "Initialize workflow and milestones" agent: "ma-deal-manager" - step: "Assign initial team members" agent: "ma-deal-manager" - step: "Generate deal ID and return" agent: "ma-deal-manager" returns: type: "object" properties: deal_id: "string" status: "string" created_at: "datetime" examples: - command: "/ma-create-deal --target \"TechCorp Inc\" --value 150000000 --rationale \"Technology acquisition for AI capabilities\" --timeline 120" description: "Create deal for $150M acquisition with 120-day timeline" - command: "/ma-create-deal --target \"StartupCo\" --rationale \"Talent acquisition and technology integration\"" description: "Create deal with minimal parameters (default timeline)" metadata: category: "m&a" classification: "strategic" requires_approval: false audit_log: true`

## Usage

Create new M&A deal with all required parameters:

```bash
/ma-create-deal --target "TechCorp Inc" --value 150000000 --rationale "Technology acquisition for AI capabilities + market expansion into APAC" --timeline 120
```

Create deal with minimal parameters (value TBD):

```bash
/ma-create-deal --target "StartupCo" --rationale "Talent acquisition and technology integration"
```

## Workflow

1. **Parameter Validation** - Validate all required and optional parameters 2. **Deal Creation** -
Create deal record in system with unique ID 3. **Workflow Initialization** - Set up due diligence
workflow and milestones 4. **Team Assignment** - Assign initial team members to workstreams 5.
**Confirmation** - Return deal ID and confirmation

## Returns

```json
{
  "deal_id": "deal_ma_2025_001",
  "status": "preliminary",
  "target_company": "TechCorp Inc",
  "deal_value": 150000000,
  "strategic_rationale": "Technology acquisition for AI capabilities + market expansion into APAC",
  "timeline_days": 120,
  "created_at": "2025-12-13T10:30:00Z",
  "next_steps": [
    "Assign team members to workstreams",
    "Start preliminary analysis",
    "Schedule kickoff meeting"
  ]
}
```

## Integration

Integrates with: - `ma-deal-manager` agent for deal coordination -
`PrismaticPresales.MA.DealManager` GenServer - LiveView dashboard for real-time updates - MCP
blackboard for cross-agent coordination

## See Also

- `/ma-start-dd` - Start due diligence process - `/ma-generate-report` - Generate deal reports -
`/ma-update-status` - Update deal status

---

**AIAD Version**: 1.0.0 **Created**: 2025-12-13 **Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
