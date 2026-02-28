---
name: dd-run
description: Due diligence investigation runner - case management, entity analysis, risk scoring, report generation
argument-hint: <entity> [--type=company|person] [--case=ID] [--report] [--risk-score]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: intelligence
---

## Due Diligence Investigation Runner

Manages DD cases, entity analysis, and risk-scored reports via prismatic_dd.

## Core Operations

### Create Investigation
```bash
# New company DD
/dd-run "Acme Corp s.r.o." --type=company

# New person DD
/dd-run "Jan Novak" --type=person

# Create case with tracking
/dd-run "Target Entity" --type=company --case=new
```

### Case Management
```bash
# List active cases
/dd-run --list

# Resume case
/dd-run --case=DD-2026-001

# Generate report
/dd-run --case=DD-2026-001 --report
```

### Risk Scoring
```bash
/dd-run "Entity Name" --risk-score
```

**Risk Categories**:
- **Financial risk**: Credit history, bankruptcy records, sanctions
- **Legal risk**: Litigation history, regulatory actions
- **Reputation risk**: Media coverage, public records
- **Operational risk**: Business continuity, key person dependency
- **Compliance risk**: AML/KYC, sanctions screening

### Entity Types

| Type | Data Sources | Key Checks |
|------|-------------|------------|
| **Company** | Business registry, financial statements, sanctions | Ownership structure, UBO, financial health |
| **Person** | Public records, professional profiles, media | Background, associations, sanctions |

### Investigation Depth Levels

| Level | Duration | Sources | Use Case |
|-------|----------|---------|----------|
| **Quick** | 5 min | Registry + sanctions | Initial screening |
| **Standard** | 30 min | + financial + media | Normal DD |
| **Deep** | 2+ hrs | + network + historical | High-risk entities |

## Key Paths

- **DD app**: `apps/prismatic_dd/`
- **Case data**: `apps/prismatic_dd/priv/data/cases/`
- **Entity data**: `apps/prismatic_dd/priv/data/entities/`
- **Graph data**: `apps/prismatic_dd/priv/data/graph.json`
- **Web UI**: `/dd/cases` (LiveView)
- **Schemas**: `apps/prismatic_dd/lib/prismatic_dd/schemas/`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
