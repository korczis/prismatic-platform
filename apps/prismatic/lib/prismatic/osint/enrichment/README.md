# OSINT Source Enrichment System

Multi-Agent AI system for systematically enriching 27,000+ OSINT source documentation files using Claude API.

## Overview

This system processes OSINT source documentation across:
- **27 EU Countries** + US, CA, etc.
- **10 Categories** (Government, Business, Legal, Financial, etc.)
- **10 Subcategories** per category
- **~4 Applications** per subcategory
- **Total: 27,000+ markdown files**

The enrichment system uses a **6-agent pipeline** powered by Claude AI to transform stub documentation into comprehensive, actionable OSINT source guides.

## Architecture

### Multi-Agent Pipeline

```
┌─────────────────────────────────────────────────────────────┐
│                     ORCHESTRATOR                             │
│          (Batch Processing & Coordination)                   │
└─────────────────┬───────────────────────────────────────────┘
                  │
                  ├──> 1. Coordinator Agent (Planning)
                  │         └─> Analyzes current state
                  │             Plans enrichment strategy
                  │             Defines success criteria
                  │
                  ├──> 2. Researcher Agent (Information Gathering)
                  │         └─> Verifies URLs
                  │             Researches source details
                  │             Identifies data types
                  │
                  ├──> 3. Technical Agent (Code Generation)
                  │         └─> Generates Elixir examples
                  │             Creates API integrations
                  │             Adds error handling
                  │
                  ├──> 4. Legal Agent (Compliance)
                  │         └─> Documents GDPR requirements
                  │             Notes data restrictions
                  │             Lists attribution rules
                  │
                  ├──> 5. UseCase Agent (Practical Applications)
                  │         └─> Generates investigation scenarios
                  │             Creates query examples
                  │             Provides real-world use cases
                  │
                  └──> 6. Validator Agent (Quality Assurance)
                            └─> Validates completeness
                                Checks quality standards
                                Assigns quality score
```

### Module Structure

```
apps/prismatic/lib/prismatic/osint/enrichment/
├── orchestrator.ex              # Main coordinator (batch processing)
├── file_scanner.ex              # Directory scanner & inventory
├── metadata_parser.ex           # File path metadata extraction
├── prompt_builder.ex            # EEx template rendering
├── claude_client.ex             # Claude API wrapper (HTTP + retry)
├── checkpoint.ex                # State persistence & resume
├── document_builder.ex          # Final markdown assembly
├── agents/
│   ├── base_agent.ex            # Shared agent behavior
│   ├── coordinator.ex           # Agent 1: Planning
│   ├── researcher.ex            # Agent 2: Research
│   ├── technical.ex             # Agent 3: Code gen
│   ├── legal.ex                 # Agent 4: Legal docs
│   ├── use_case.ex              # Agent 5: Use cases
│   └── validator.ex             # Agent 6: Validation
└── prompts/
    ├── agents/                  # Agent prompt templates
    │   ├── coordinator.md.eex
    │   ├── researcher.md.eex
    │   ├── technical.md.eex
    │   ├── legal.md.eex
    │   ├── usecase.md.eex
    │   └── validator.md.eex
    ├── templates/               # Document templates
    └── fragments/               # Reusable sections
```

## Installation & Setup

### 1. Prerequisites

- Elixir 1.15+
- Phoenix Framework
- Claude API access (Anthropic account)

### 2. Environment Setup

```bash
# Set your Claude API key
export ANTHROPIC_API_KEY="your_anthropic_api_key_here"

# Install dependencies
mix deps.get

# Compile
mix compile
```

### 3. Configuration

Configuration is in `config/config.exs`:

```elixir
config :prismatic, Prismatic.OSINT.Enrichment,
  base_dir: Path.join([File.cwd!(), ".claude", "knowledge", "06-osint", "27k-sources"]),
  checkpoint_file: "priv/enrichment/checkpoint.json",
  batch_size: 5,
  delay_between_batches: 2_000,
  claude_model: "claude-sonnet-4-20250514",
  enrichment_agent_configs: %{
    coordinator: %{max_tokens: 4000, temperature: 0.3},
    researcher: %{max_tokens: 8000, temperature: 0.5},
    # ... (see config.exs for full configuration)
  }
```

## Usage

### CLI Commands

#### 1. Scan Directory

Analyze the OSINT source directory and generate an inventory:

```bash
# Basic scan
mix osint.scan

# Export inventory to JSON
mix osint.scan --export inventory.json

# Filter by quality
mix osint.scan --quality stub

# Filter by country
mix osint.scan --country CZ

# Detailed report
mix osint.scan --format detailed
```

**Example Output:**
```
╔════════════════════════════════════════════════════════════════╗
║           OSINT Source Directory Inventory Report              ║
╚════════════════════════════════════════════════════════════════╝

Total Files:        27,332
Total Size:         107.5 MB

Quality Distribution:
  • Stubs:          15,420 (56.4%)
  • Incomplete:     8,912 (32.6%)
  • Complete:       2,500 (9.1%)
  • High Quality:   500 (1.8%)

Countries (30):
  AT, BE, BG, CA, CH, CY, CZ, DE, DK, EE, ES, FI, FR, GB, GR, HR, HU, IE, IT, ...

Categories (10):
  01-government, 02-business, 03-legal, 04-financial, 05-property, ...

Scan Duration:      2,345ms
Scanned At:         2025-10-01T15:30:45Z
```

#### 2. Enrich Sources

Systematically enrich OSINT sources using the multi-agent AI system:

```bash
# Enrich all incomplete sources
mix osint.enrich

# Enrich specific country
mix osint.enrich --country CZ

# Enrich only stub files
mix osint.enrich --quality stub

# Resume from last checkpoint
mix osint.enrich --resume

# Dry run (preview without enriching)
mix osint.enrich --dry-run

# Custom batch size
mix osint.enrich --batch-size 10
```

**Example Output:**
```
╔════════════════════════════════════════════════════════════════╗
║           OSINT Source Enrichment Operation                    ║
╚════════════════════════════════════════════════════════════════╝

Configuration:
  Batch Size:       5
  Resume:           false
  Country Filter:   CZ
  Quality Filter:   stub
  Dry Run:          false

Starting enrichment for Czech Republic...
Found 1,281 files to enrich

Processing batch 1, files: 5
  ✓ CZ/01-government/01-registries/01-business-register.md
  ✓ CZ/01-government/01-registries/02-trade-register.md
  ✓ CZ/01-government/01-registries/03-court-register.md
  ✓ CZ/01-government/01-registries/04-insolvency-register.md
  ✓ CZ/01-government/01-registries/05-property-register.md

[Checkpoint saved: 5/1281 files processed]
...

╔════════════════════════════════════════════════════════════════╗
║                  Enrichment Complete!                          ║
╚════════════════════════════════════════════════════════════════╝

Summary:
  Total Files:      1,281
  Processed:        1,281
  ✓ Enriched:       1,245
  ✗ Failed:         36
  ⊘ Skipped:        0

Success Rate:       97.2%
```

#### 3. Validate Quality

Check enriched sources for quality and completeness:

```bash
# Validate all sources
mix osint.validate

# Set custom quality threshold
mix osint.validate --threshold 0.8

# Validate specific country
mix osint.validate --country CZ

# Export validation report
mix osint.validate --export validation_report.json
```

**Example Output:**
```
╔════════════════════════════════════════════════════════════════╗
║           OSINT Source Quality Validation                      ║
╚════════════════════════════════════════════════════════════════╝

Quality Threshold:  0.7
Country Filter:     CZ
Fix Issues:         false

Validating 1,281 files...

═══ VALIDATION RESULTS ═══

Total Files:        1,281
✓ Passed:           1,150 (89.8%)
✗ Failed:           131
Threshold:          0.7

Failed Files (showing first 10):
  • CZ/02-business/05-marketing/03-linkedin-czech.md (score: 0.62)
    Failed: Has Real URLs, Has Code Examples
  • CZ/03-legal/02-court-records/07-administrative-courts.md (score: 0.50)
    Failed: Has Data Structure, Has Use Cases, Has Code Examples
  ...
```

#### 4. Check Progress

Monitor enrichment progress and statistics:

```bash
# View current progress
mix osint.stats

# Detailed statistics
mix osint.stats --detailed

# Export statistics
mix osint.stats --export stats.json
```

**Example Output:**
```
╔════════════════════════════════════════════════════════════════╗
║           OSINT Enrichment Statistics                          ║
╚════════════════════════════════════════════════════════════════╝

Progress:           45.2%
Files:              12,350/27,332
✓ Enriched:         11,980
✗ Failed:           370
⊘ Skipped:          0

Time:
  Started:          2025-10-01 10:00:00
  Elapsed:          4h 32m
  Est. Remaining:   5h 28m
  Processing Rate:  45.3 files/min

Success Rate:       97.0%

API Usage:
  Total Tokens:     18,525,000
  Estimated Cost:   $125.50
```

### Programmatic API

Use the enrichment system from Elixir code:

```elixir
# Scan directory
inventory = Prismatic.OSINT.Enrichment.Orchestrator.scan()

# Enrich all sources
{:ok, results} = Orchestrator.enrich_all(batch_size: 10, resume: true)

# Enrich specific country
{:ok, results} = Orchestrator.enrich_country("CZ")

# Enrich single file
{:ok, result} = Orchestrator.enrich_file("/path/to/source.md")

# Resume from checkpoint
{:ok, results} = Orchestrator.resume()
```

## Features

### 1. Checkpoint & Resume

The system automatically saves progress every batch (default: 5 files):

```json
{
  "started_at": "2025-10-01T10:00:00Z",
  "last_update": "2025-10-01T14:32:15Z",
  "total_files": 27332,
  "processed": 12350,
  "enriched": 11980,
  "failed": 370,
  "processed_files": ["CZ/01/01/001.md", ...],
  "failed_files": [
    {"file": "US/02/03/045.md", "error": "...", "attempts": 1}
  ],
  "current_batch": 2470
}
```

**Resume after interruption:**
```bash
mix osint.enrich --resume
```

### 2. Rate Limiting

Automatic retry with exponential backoff for API errors:
- **Max retries**: 3 attempts
- **Backoff**: 2^attempt × 1000ms (2s, 4s, 8s)
- **Batch delay**: 2 seconds between batches

### 3. Quality Validation

8-point quality check:
- ✓ Has Overview Section
- ✓ Has Access Information
- ✓ Has Data Structure
- ✓ Has Use Cases
- ✓ Has Code Examples
- ✓ Has Real URLs (not placeholders)
- ✓ Minimum Length (2000+ characters)
- ✓ Has Legal/Compliance Info

**Score calculation**: passed_checks / total_checks
**Passing threshold**: 0.7 (70%)

### 4. Backup & Recovery

- **Original backups**: `.backup.md` files created before enrichment
- **Atomic writes**: Safe file writing with error handling
- **Checkpoint rollback**: Revert to any previous checkpoint

### 5. Error Handling

- HTTP connection errors → Automatic retry
- API rate limiting → Exponential backoff
- Timeout errors → Kill task and continue
- JSON parse errors → Log and skip
- File I/O errors → Track and report

## Enriched Document Structure

The system generates comprehensive markdown documents with:

```markdown
---
title: Business Register
country: CZ
category: 01-government
subcategory: 01-registries
last_updated: 2025-10-01
---

# Business Register - Czech Republic OSINT Source

## Overview
- Official name, operator, website
- Establishment date, status, reliability

## Access Information
### Primary Access
- URL, access level, authentication, cost

### API Information
- Endpoint, documentation, rate limits

### Language Support
- Supported languages

## Data Structure
### Available Data Types
- Fields, formats, update frequency

## Integration Guide
### Direct HTTP Access
```elixir
# Code example
```

### API Integration
```elixir
# API client example
```

## Practical Use Cases
### Corporate Due Diligence
- Scenario, query examples, expected results

### Background Check
- Investigation workflow

## Legal & Compliance
- GDPR compliance, terms of service
- Data usage rights, privacy considerations
- Attribution requirements

## Technical Notes
- Known issues, integration complexity
- Performance considerations

## Examples
### Example 1: Company Lookup
```elixir
# Complete code example with output
```

## References
- Official documentation, community resources
- Related sources
```

## Cost Estimation

### Claude API Pricing (as of 2025-10)
- **Model**: claude-sonnet-4-20250514
- **Input**: $3.00 per million tokens
- **Output**: $15.00 per million tokens

### Estimated Costs for 27,000 Files
- **Average input per file**: ~2,000 tokens (metadata + current content + prompts)
- **Average output per file**: ~1,500 tokens (enriched content)
- **6 agents per file**: 12,000 input + 9,000 output tokens total per file

**Total estimation:**
- Input: 27,000 × 12,000 = 324M tokens × $3/M = **$972**
- Output: 27,000 × 9,000 = 243M tokens × $15/M = **$3,645**
- **Grand Total**: ~**$4,617** for complete enrichment

**Cost per file**: ~$0.17

### Cost Optimization

Reduce costs by:
1. **Filter by quality**: Enrich only stubs (`mix osint.enrich --quality stub`)
2. **Phased approach**: Start with one country, validate, then expand
3. **Batch size tuning**: Larger batches = fewer API calls
4. **Temperature reduction**: Lower temperature = more deterministic = faster
5. **Checkpoint resume**: Avoid re-processing completed files

## Testing

```bash
# Compile and run tests
mix compile
mix test

# Test single file enrichment
mix run -e "Prismatic.OSINT.Enrichment.Orchestrator.enrich_file('.claude/knowledge/06-osint/27k-sources/CZ/01-government/01-registries/01-business-register.md')"

# Dry run to preview
mix osint.enrich --dry-run --country CZ
```

## Troubleshooting

### Issue: API Key Not Set
```bash
export ANTHROPIC_API_KEY="your_key_here"
```

### Issue: Rate Limit Errors
- Reduce `batch_size` in config
- Increase `delay_between_batches`
- Check your API plan limits

### Issue: Out of Memory
- Reduce `max_concurrency` in `process_batch` function
- Process smaller countries first
- Use `filter_quality` to process in phases

### Issue: Corrupted Checkpoint
```bash
# Delete checkpoint and start fresh
rm priv/enrichment/checkpoint.json
mix osint.enrich
```

### Issue: Failed Enrichments
```bash
# View detailed statistics
mix osint.stats --detailed

# Export failed files list
mix osint.stats --export failed_files.json

# Retry failed files manually
# (Edit checkpoint.json to remove from processed_files list)
mix osint.enrich --resume
```

## Advanced Usage

### Custom Prompt Templates

Edit templates in `apps/prismatic/lib/prismatic/osint/enrichment/prompts/agents/`:

```elixir
# Example: coordinator.md.eex
You are the **COORDINATOR AGENT** for OSINT enrichment.

## Context
- **Country**: <%= @country_name %>
- **Category**: <%= @category_name %>
...
```

### Custom Agent Configuration

Override agent settings in `config/config.exs`:

```elixir
config :prismatic, Prismatic.OSINT.Enrichment,
  enrichment_agent_configs: %{
    researcher: %{
      model: "claude-opus-4-20250514",  # Use Opus for research
      max_tokens: 10000,
      temperature: 0.3
    }
  }
```

### Monitoring & Telemetry

Log events are automatically tagged with metadata:

```elixir
Logger.info("Agent processing",
  agent: "researcher",
  enrichment_status: "in_progress",
  file_path: "CZ/01/01/001.md"
)
```

## Roadmap

- [ ] **LiveView Dashboard**: Real-time progress monitoring UI
- [ ] **Parallel Processing**: Multi-node distributed enrichment
- [ ] **Smart Retry**: Intelligent retry logic for failed files
- [ ] **Quality Scoring**: ML-based quality prediction
- [ ] **Incremental Updates**: Re-enrich only outdated sources
- [ ] **Community Validation**: Crowdsourced quality feedback
- [ ] **Export Formats**: Generate PDF, HTML, API docs

## Contributing

See main project [`CLAUDE.md`](../../../../../CLAUDE.md) for development guidelines.

## License

Part of the Prismatic Platform. See project root for license information.

---

**Generated by**: Prismatic OSINT Intelligence Team
**Last Updated**: 2025-10-01
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
