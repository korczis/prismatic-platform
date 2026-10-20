# Prismatic M&A Due Diligence Generator

**Status**: partial. A report reads two of its four sources: the public register
(Commercial Register) and the insolvency register (ISIR). Court cases and enforcement
proceedings are not checked, and every report says so. A report with an unchecked
source is rated `incomplete` (or `high` when what was read already justifies it),
never `low`.

## Navigation

- **Parent**: [prismatic/](../README.md)
- **Children**:
  - [reports/](./reports/README.md)

## Purpose

Generates a due-diligence report for a Czech company: it resolves the subject in the
public register, collects what the Czech registry clients can read, scores the legal
findings and writes Markdown, JSON and (optionally) PDF output.

## Modules

| Module | File | What it does |
|--------|------|--------------|
| **Types** | `types.ex` | Report, subject and source-result types |
| **EntityResolver** | `entity_resolver.ex` | Name or IČO to one register subject; "not registered" and "register unreadable" stay distinct |
| **DataCollector** | `data_collector.ex` | Reads every source in its own supervised task; a failed, crashed or timed-out source is `unavailable`, never empty |
| **ReportGenerator** | `reports/report_generator.ex` | Markdown report, JSON and per-source files |
| **PDFGenerator** | `reports/pdf_generator.ex` | PDF export through Pandoc (optional) |
| **Mix task** | `../../mix/tasks/prismatic.dd.generate.ex` | Command-line interface |

## Data sources

| Source | Client | Status | What is read |
|--------|--------|--------|--------------|
| **Commercial Register** (or.justice.cz) | `Prismatic.OSINT.CzechLegal.Clients.CommercialRegister` | Read. Parser built against captured register pages | Search hit and current extract: name, IČO, legal form, address, statutory bodies, share capital |
| **ISIR** (insolvency register) | `Prismatic.Registries.JusticeClient.search_insolvency_page/1`, by IČO | Read. ISIR returns at most 50 debtors per request; a list it cut off is recorded as `partial` | Insolvency proceedings of the subject |
| **Court cases** (InfoSoud) | `Prismatic.OSINT.CzechLegal.Clients.CourtCases` | **Not implemented**: `{:error, :not_implemented}`, no request. InfoSoud has no party-name search | Nothing; the report lists the source as not checked |
| **Enforcement proceedings** | `Prismatic.OSINT.CzechLegal.Clients.Executors` | **Not implemented**: `{:error, :not_implemented}`, no request. No public debtor search is wired | Nothing; the report lists the source as not checked |

The register client spaces its requests at least 2 s apart across the whole VM
(`Prismatic.OSINT.CzechLegal.Clients.RateLimiter`, started by the application).
Concurrent reports therefore queue for the register instead of sending bursts. The
spacing is set in config (`rate_limit_ms`); there are no environment variables for it.

ISIR requests are spaced the same way. The pipeline reads ISIR through
`JusticeClient.search_insolvency_page/1`, and every ISIR request of
`JusticeClient`, retries included, waits for a slot of one shared ISIR source in
that limiter, the same one `Prismatic.OSINT.CzechLegal.Clients.ISIR` (the ISIR
agent's client) uses (GitLab #2115). The interval is `JusticeClient`'s
`isir_rate_limit_ms` (default 2 s). Before that, concurrent reports sent their
ISIR requests together.

## Usage

```bash
# By company name (entity resolution)
mix prismatic.dd.generate --subject "ORLEN Česká republika a.s."

# By IČO (direct lookup)
mix prismatic.dd.generate --ico 25725882

# Custom output directory
mix prismatic.dd.generate --subject "REDACTED a.s." --out ./my_reports

# With PDF generation (requires pandoc)
mix prismatic.dd.generate --ico 25725882 --pdf
```

The task exits non-zero when the register lists no such subject ("not registered")
and, separately, when the register could not be read. Sources that fail during
collection are printed as NOT CHECKED and named in the report.

### Output structure

```text
reports/YYYY-MM-DD-company-name/
├── report.md           # Markdown report
├── report.json         # Structured data
├── report.pdf          # PDF (with --pdf and pandoc installed)
├── run.log             # Execution log
└── sources/
    ├── commercial_register.json
    ├── isir.json
    ├── court_cases.json   # status unavailable: not implemented
    └── executors.json     # status unavailable: not implemented
```

## Report sections

1. **Executive summary**: risk level, red flags (including every source not checked)
2. **Corporate overview**: registration, statutory bodies, from the register extract
3. **Legal and compliance**: insolvencies; court cases and enforcement shown as not checked
4. **Risk assessment**: legal score only (no corporate score is computed); a lower bound
   when a legal source was not read
5. **Data sources**: the status of every source (read, partial, unavailable)
6. **Conclusion and recommendations**: based on the risk level

## Testing

```bash
# From apps/prismatic
mix test test/prismatic/ma
```

The register-reading tests (`*_offline_test.exs`, `entity_resolver_test.exs`) serve
captured register pages through `Req.Test` stubs instead of the network.

## PDF generation

```bash
# Install Pandoc (optional, for PDF export)
brew install pandoc  # macOS
apt install pandoc   # Ubuntu
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
