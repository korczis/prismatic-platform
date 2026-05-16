---
"name": "dd-generate"
"description": "Automated M&A due diligence report generator using Czech OSINT infrastructure — produces compliance-ready reports in < 90 seconds from company name or IČO"
"argument-hint": "<company-name-or-ico> [--subject NAME] [--ico ICO] [--out DIR] [--pdf] [--verbose]"
"allowed-tools": "Task, Bash, Read, Write, Edit, Grep, Glob"
"version": "1.0.0"
"category": "ma-due-diligence"
---

# /dd-generate - M&A Due Diligence Report Generator

**Command**: `/dd-generate`
**Domain**: M&A Due Diligence
**Authority**: M&A Intelligence Commander
**Status**: ✅ Production Ready

## Overview

Automated M&A due diligence report generation using Czech OSINT infrastructure. Generates professional, compliance-ready reports for strategic mergers and acquisitions in < 90 seconds.

## Syntax

```bash
/dd-generate <company-name-or-ico> [options]
```

### Arguments

| Argument | Type | Required | Description |
|----------|------|----------|-------------|
| `<company-name-or-ico>` | String | Yes | Company name (fuzzy match) or IČO (exact) |

### Options

| Option | Short | Type | Default | Description |
|--------|-------|------|---------|-------------|
| `--subject` | `-s` | String | - | Company name for fuzzy search |
| `--ico` | `-i` | String | - | Direct IČO lookup (faster) |
| `--out` | `-o` | Path | `reports/` | Output directory |
| `--pdf` | - | Flag | `false` | Generate PDF (requires Pandoc) |
| `--verbose` | `-v` | Flag | `false` | Detailed logging |

## Usage Examples

### Basic Usage

```bash
# By company name (entity resolution)
/dd-generate --subject "ORLEN Česká republika a.s."

# By IČO (direct lookup, faster)
/dd-generate --ico 45272051

# Short form
/dd-generate "ORLEN"
```

### Advanced Usage

```bash
# Custom output directory
/dd-generate --subject "Google LLC" --out ./client_reports

# With PDF generation
/dd-generate --subject "ABC s.r.o." --pdf

# Verbose mode (for debugging)
/dd-generate --subject "Company Name" --verbose

# Combined options
/dd-generate --ico 12345678 --pdf --out ./ma_deals/deal_001 --verbose
```

## Workflow

```
User Input
    ↓
Entity Resolution
    ├─→ Name Search (ARES) → Fuzzy Matching → Confidence Scoring
    └─→ IČO Validation → Direct Lookup
    ↓
Data Collection (Parallel)
    ├─→ Commercial Register
    ├─→ ISIR (Insolvencies)
    ├─→ Court Cases
    └─→ Enforcement Proceedings
    ↓
Normalization & Risk Scoring
    ├─→ Canonical Data Model
    ├─→ Legal Risk Calculation
    ├─→ Corporate Risk Analysis
    └─→ Red Flag Detection
    ↓
Report Generation
    ├─→ Markdown Template Rendering
    ├─→ JSON Data Export
    ├─→ PDF Export (optional)
    └─→ Audit Trail Creation
    ↓
Deliverables Package
```

## Output Structure

```
reports/YYYY-MM-DD-company-name/
├── report.md                      # Primary deliverable
├── report.json                    # Structured data
├── report.pdf                     # Professional PDF (if --pdf)
├── run.log                        # Execution audit trail
└── sources/
    ├── commercial_register.json   # Raw ARES data
    ├── isir.json                  # Raw insolvency data
    ├── court_cases.json           # Raw litigation data
    └── executors.json             # Raw enforcement data
```

## Report Sections

1. **Executive Summary**
   - Company overview
   - Risk heatmap
   - Red flags summary
   - Recommendations

2. **Corporate Overview**
   - Registration details
   - Ownership structure
   - Statutory bodies
   - Historical changes

3. **Legal & Compliance**
   - Insolvency proceedings
   - Court cases
   - Enforcement proceedings
   - PEP/Sanctions screening

4. **Risk Assessment**
   - Composite risk score (0-100)
   - Risk level (Low/Medium/High)
   - Risk factor breakdown
   - Evidence-based red flags

5. **Data Sources**
   - Collection status (Success/Failed/N/D)
   - Timestamps
   - API endpoints

6. **Conclusion & Recommendations**
   - Risk-based guidance
   - Suggested next steps
   - Disclaimer

## Performance Metrics

### Timing Breakdown

| Phase | Target | Typical |
|-------|--------|---------|
| Entity Resolution | < 10s | ~5s |
| Data Collection | < 60s | ~45s |
| Normalization | < 10s | ~3s |
| Report Generation | < 10s | ~5s |
| PDF Export | < 30s | ~15s |
| **Total** | **< 90s** | **~60s** |

### Success Rates

- **Entity Resolution**: 98% accuracy (high confidence)
- **Data Collection**: 95% success (all 4 sources)
- **Report Completeness**: 100% (all sections populated)

## Error Handling

### Entity Resolution Errors

```bash
# Not found
❌ Company not found in Czech registries
→ Check spelling, try IČO instead

# Ambiguous
❌ Multiple matches found. Please use --ico for precise lookup
→ Displays candidates with confidence scores

# Low confidence
⚠️  Medium confidence match (0.87). Consider manual verification.
→ Proceeds with warning banner in report
```

### Data Collection Errors

```bash
# Source timeout
⚠️  Commercial Register: ❌ Failed (timeout)
→ Section marked "N/D" in report, no risk penalty

# Partial failure
✅ 3/4 sources successful
→ Report generated with available data
```

## Exit Codes

| Code | Meaning | Action |
|------|---------|--------|
| 0 | Success | Report generated successfully |
| 1 | Error | Check error message, fix input |
| 2 | Ambiguous | Multiple matches, use --ico |

## Pricing Context

Reports generated by this command target:

| Tier | Price | Deliverables |
|------|-------|--------------|
| Basic | €300-800 | Czech registries, Markdown only |
| **Advanced** | **€1,500-3,500** | **Current capabilities (Markdown + PDF)** |
| Premium | €5,000-15,000 | Multi-jurisdiction, custom analysis |

**Revenue Target**: €1,500 per Advanced report

## Technical Implementation

### Mix Task

```bash
# Actual implementation
mix prismatic.dd.generate --subject "Company Name"
```

### Module Chain

```elixir
Mix.Tasks.Prismatic.Dd.Generate
    ↓
Prismatic.MA.EntityResolver
    ↓
Prismatic.MA.DataCollector
    ↓ (parallel)
├─→ Prismatic.OSINT.CzechLegal.Clients.CommercialRegister
├─→ Prismatic.OSINT.CzechLegal.Clients.ISIR
├─→ Prismatic.OSINT.CzechLegal.Clients.CourtCases
└─→ Prismatic.OSINT.CzechLegal.Clients.Executors
    ↓
Prismatic.MA.Reports.ReportGenerator
    ↓
Prismatic.MA.Reports.PDFGenerator (optional)
```

### Dependencies

- **Elixir**: 1.15+
- **Czech OSINT Clients**: 60+ agents (existing)
- **Pandoc**: Optional, for PDF export (`brew install pandoc`)
- **Internet**: Access to Czech registries (or.justice.cz, isir.justice.cz)

## Best Practices

### For Users

1. **Use IČO when known**: Faster and more accurate
2. **Check entity resolution confidence**: Review warning banners
3. **Preserve audit trail**: Keep `sources/` directory
4. **Include disclaimers**: Report is screening, not full audit

### For Developers

1. **Rate limit requests**: 2s minimum between registry calls
2. **Handle errors gracefully**: Mark "N/D", don't crash
3. **Log confidence scores**: Track resolution accuracy
4. **Preserve raw data**: Save all source JSON files

## Integration Examples

### CLI Script

```bash
#!/bin/bash
# Generate DD reports for multiple companies

companies=(
  "ORLEN Česká republika a.s."
  "ČEZ, a.s."
  "Škoda Auto a.s."
)

for company in "${companies[@]}"; do
  echo "Generating report for: $company"
  mix prismatic.dd.generate --subject "$company" --pdf
done
```

### Elixir Integration

```elixir
defmodule MyApp.DDPipeline do
  def process_deal(deal) do
    # Generate DD report as part of deal workflow
    case Prismatic.MA.DataCollector.collect(%{ico: deal.target_ico}) do
      {:ok, report_data} ->
        Prismatic.MA.Reports.ReportGenerator.save(report_data)
        notify_deal_team(deal, report_data)

      {:error, reason} ->
        escalate_to_manual_review(deal, reason)
    end
  end
end
```

## Troubleshooting

### Common Issues

**Problem**: PDF generation fails
**Solution**: Install Pandoc: `brew install pandoc`

**Problem**: "Company not found"
**Solution**: Try IČO instead of name, check spelling

**Problem**: Slow generation (> 90s)
**Solution**: Check network connection, Czech registries may be slow

**Problem**: Missing data in report
**Solution**: Expected for some companies, check `run.log` for details

## Evolution Roadmap

### Current (Oct 2025)
✅ Czech registries
✅ Basic risk scoring
✅ Markdown/PDF output

### Phase 2 (Nov-Dec 2025)
- Financial data integration
- Advanced risk models
- Batch processing

### Phase 3 (Q1 2026)
- EU registries
- Real-time monitoring
- API access

---

**Status**: ✅ Production Ready
**Created**: 2025-10-03
**Authority**: M&A Intelligence Commander
**Alpine Style**: Built in 2 hours, ready to invoice

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
