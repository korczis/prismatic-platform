# /presales Command

Full presales analysis pipeline - orchestrates all presales agents for comprehensive opportunity evaluation.

## Usage

```bash
/presales <opportunity-name> [options]
```

## Options

| Option | Description | Default |
|--------|-------------|---------|
| `--depth` | Analysis depth: `full` or `quick` | `full` |
| `--focus` | Focus area: `technical`, `competitive`, `pricing`, `all` | `all` |
| `--output` | Output format: `md`, `pdf`, `html` | `md` |
| `--case-dir` | Custom case directory | Auto-generated |

## Examples

```bash
# Full analysis of new opportunity
/presales "Fintech Portal Enhancement"

# Quick assessment only
/presales "Mobile App Project" --depth quick

# Focus on technical fit
/presales "AI Integration" --focus technical

# Generate PDF proposal
/presales "Enterprise CRM" --output pdf
```

## Workflow

1. **Intake**: Parse opportunity information
2. **Case Creation**: Create structured case directory
3. **Initial Assessment**: Invoke opportunity-analyzer
4. **Technical Assessment**: Invoke technical-assessor (parallel)
5. **Competitive Research**: Invoke competitor-researcher (parallel)
6. **Pricing Strategy**: Invoke pricing-strategist
7. **Proposal Generation**: Invoke proposal-writer
8. **Quality Validation**: Validate all outputs
9. **Summary**: Generate analysis summary

## Output

Creates complete case structure in `cases/YYYY/QX/{case-slug}/`:
- `README.md` - Case overview
- `_metadata.yaml` - Structured metadata
- `02-analysis/` - Assessment files
- `03-research/` - Competitive intelligence
- `04-pricing/` - Pricing strategy
- `05-proposals/` - Client deliverables

```yaml
command-spec:
  id: presales
  version: 1.0.0
  agent: presales-coordinator
  classification: P0-MANDATORY
  parameters:
    - name: opportunity-name
      type: string
      required: true
      description: Name or description of the opportunity
    - name: depth
      type: enum
      values: [full, quick]
      default: full
    - name: focus
      type: enum
      values: [technical, competitive, pricing, all]
      default: all
    - name: output
      type: enum
      values: [md, pdf, html]
      default: md
  outputs:
    - case-directory
    - analysis-summary
    - proposal-draft
```
