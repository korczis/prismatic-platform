# AIAD Prompts Registry

## Overview

This directory contains specialized LLM prompts for the Prismatic Platform AIAD ecosystem. Prompts follow the AIAD standard format with machine-readable metadata.

## Prompt Format

```markdown
# Prompt Title

---
prompt-spec:
  id: "unique-prompt-id"
  name: "Human Readable Name"
  version: "1.0.0"
  category: "development|osint|architecture|quality"
  description: "Brief description"
  target_models: ["claude-opus-4.5", "gpt-4", "gemini-pro"]
  parameters:
    - name: "parameter_name"
      type: "string|integer|boolean|array"
      required: true|false
      description: "Parameter description"
  usage:
    command: "/command-name"
    agent: "agent-name.agent.md"
  tags: ["tag1", "tag2", "tag3"]
---

## Prompt Content

[Actual prompt text with {{parameter}} placeholders]

## Examples

### Example 1
Input: ...
Output: ...
```

## Registered Prompts (14)

### Development Prompts
1. **development-workflow.md** - Development workflow optimization
2. **prismatic-storage-analysis.md** - Storage architecture analysis
3. **storage-adapter-development.md** - Adapter pattern implementation
4. **real-time-dashboard-development.md** - LiveView dashboard creation
5. **flowbite-llm-prompt-library.md** - Flowbite component patterns

### OSINT Prompts
6. **comprehensive-european-osint-prompts-library.md** - European OSINT collection
7. **systematic-global-osint-collection.md** - Global OSINT methodology
8. **osint-intelligence-development.md** - OSINT system development
9. **czech-business-registry-mastery.md** - Czech registry navigation
10. **czech-due-diligence-comprehensive.md** - Czech due diligence

### Quality & Automation Prompts
11. **eliminator-agent.md** - Technical debt elimination
12. **ULTIMATE-CLAUDE-CODE-PROMPT.md** - Claude Code optimization

### Monetization Prompts
13. **monetization/revenue-strategy.md** - Revenue optimization (directory)
14. **README.md** - Prompts documentation (this file)

### Mission Prompt Sets

15. **exdoc-docs-portal/** (directory, 13 prompts + README) - Production-grade ExDoc documentation
    portal integrated into Prismatic UI: discovery → architecture decision → ExDoc config/Mix tasks
    → Phoenix serving/base-path → release/Docker → CI/CD → config/auth → testing/link validation →
    DX/observability/performance → failure behavior/phased sequence → acceptance/validation/deliverables
    → prohibitions. See [exdoc-docs-portal/README.md](exdoc-docs-portal/README.md) for the full index.

## Migration Status

- **Source**: `.claude/prompts/` (14 files)
- **Target**: `.aiad/prompts/` (migration in progress)
- **Format**: Converting to AIAD-standard `.prompt.md` format
- **Registry**: Registered in `.aiad/manifest.toml`

## Usage

```bash
# List all prompts
./.aiad/bin/aiad index --prompts

# Use prompt with command
/code --prompt development-workflow

# Use prompt with agent
/orchestrate "Storage Adapter Specialist: Use storage-adapter-development prompt"
```

## Standards Compliance

- ✅ AIAD v1.0.0 compliant
- ✅ Machine-readable metadata
- ✅ Parameter validation
- ✅ Usage documentation
- ✅ Example-driven documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
