# Prismatic M&A Due Diligence Generator

**Status**: ✅ MVP Ready (Kompilováno, připraveno k testování)

## 🎯 Účel

Automatický generátor due diligence reportů pro strategic mergers využívající:
- **Existující Czech OSINT infrastrukturu** (60+ agents)
- **Real-time data z CZ registrů** (ARES, Justice, ISIR, Executors)
- **Risk scoring algoritmus**
- **Professional Markdown/PDF reporty**

## 📦 Co je implementováno (DNES!)

### Moduly

| Modul | Soubor | Funkce |
|-------|--------|--------|
| **Types** | `types.ex` | Type definitions pro reports |
| **EntityResolver** | `entity_resolver.ex` | Name → IČO fuzzy matching |
| **DataCollector** | `data_collector.ex` | Parallel OSINT data collection |
| **ReportGenerator** | `reports/report_generator.ex` | Markdown report generation |
| **PDFGenerator** | `reports/pdf_generator.ex` | PDF export (via Pandoc) |
| **Mix Task** | `../../mix/tasks/prismatic.dd.generate.ex` | CLI interface |

### Funkce

✅ **Entity Resolution**: `"ORLEN Česká republika a.s."` → IČO (fuzzy matching)
✅ **Data Collection**: Paralelní fetch z 4 Czech OSINT sources
✅ **Risk Scoring**: Legal + Corporate risk calculation
✅ **Markdown Report**: Professional EEx template
✅ **PDF Export**: Pandoc integration (optional)
✅ **Mix Task**: Command-line interface

## 🚀 Použití

### Basic Usage

```bash
# By company name (entity resolution)
mix prismatic.dd.generate --subject "ORLEN Česká republika a.s."

# By IČO (direct lookup)
mix prismatic.dd.generate --ico 12345678

# Custom output directory
mix prismatic.dd.generate --subject "Google LLC" --out ./my_reports

# With PDF generation (requires pandoc)
mix prismatic.dd.generate --subject "ORLEN" --pdf
```

### Output Structure

```
reports/YYYY-MM-DD-company-name/
├── report.md           # Markdown report
├── report.json         # Structured data
├── report.pdf          # PDF (if --pdf flag)
├── run.log             # Execution log
└── sources/
    ├── commercial_register.json
    ├── isir.json
    ├── court_cases.json
    └── executors.json
```

## 📊 Data Sources (Automated)

| Source | Client | Data Collected |
|--------|--------|----------------|
| **Commercial Register** | `Prismatic.OSINT.CzechLegal.Clients.CommercialRegister` | Company info, ownership, officers |
| **ISIR (Insolvence)** | `Prismatic.OSINT.CzechLegal.Clients.ISIR` | Insolvency proceedings |
| **Court Cases** | `Prismatic.OSINT.CzechLegal.Clients.CourtCases` | Litigation history |
| **Executors** | `Prismatic.OSINT.CzechLegal.Clients.Executors` | Enforcement proceedings |

## 🧪 Testing

```bash
# Compile check
mix compile

# Test with demo company
mix prismatic.dd.generate --subject "ABC s.r.o." --ico 12345678

# With real company (ORLEN)
mix prismatic.dd.generate --subject "ORLEN Česká republika a.s."
```

## 📋 Report Sections

1. **Executive Summary** - Risk score, red flags
2. **Corporate Overview** - Registration, ownership, officers
3. **Legal & Compliance** - Insolvencies, court cases, enforcement
4. **Risk Assessment** - Multi-factor risk scoring
5. **Data Sources** - Source status (success/failed)
6. **Conclusion & Recommendations** - Based on risk level

## ⚙️ Configuration

### PDF Generation Setup

```bash
# Install Pandoc (optional, for PDF export)
brew install pandoc  # macOS
apt install pandoc   # Ubuntu

# Test PDF generation
mix prismatic.dd.generate --subject "Test Company" --pdf
```

### Environment Variables

```bash
# Rate limiting (milliseconds between requests)
export OSINT_RATE_LIMIT=2000

# Timeout for data collection (milliseconds)
export OSINT_TIMEOUT=60000
```

## 🎯 Alpine Style Development (TODAY)

**What we built in ~2 hours:**

1. ✅ Module structure (`lib/prismatic/ma/`)
2. ✅ EntityResolver with fuzzy matching
3. ✅ DataCollector with parallel Task.async
4. ✅ Risk scoring (basic legal + corporate)
5. ✅ Markdown template (comprehensive)
6. ✅ PDF generator (Pandoc integration)
7. ✅ Mix task CLI
8. ✅ Compilation successful

**ZERO database migrations needed** - uses existing Czech OSINT infrastructure!

## 💰 Pricing Model (Reference)

| Tier | Price | Features |
|------|-------|----------|
| Basic | €300-800 | Czech registries, basic risk |
| Advanced | €1,500-3,500 | + Media, network viz, timeline |
| Premium | €5,000-15,000 | + Multi-jurisdiction, custom analysis |

## 🔜 Next Steps (Phase 2)

- [ ] Playwright PDF generation (better styling)
- [ ] LiveView UI for report preview
- [ ] Financial data upload (CSV)
- [ ] Advanced risk algorithms
- [ ] Multi-company batch processing
- [ ] API endpoints for programmatic access

## 📞 Support

Pro dotazy k implementaci:
- Dokumentace: Tento soubor
- Type specs: `types.ex`
- Template: `reports/markdown_template.eex`

---

**Built with Alpine Style** - Fast, light, iterative. Ship every day.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
