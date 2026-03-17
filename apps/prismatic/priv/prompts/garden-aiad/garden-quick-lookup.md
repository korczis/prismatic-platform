+++
title = "Garden Quick Lookup Prompt"
description = "**Prompt ID**: garden-quick-lookup **Version**: 1.0.0 **Category**: Quick Reference **Agent**:"
weight = 100

[extra]
category = "garden-aiad"
prompt_type = "template"
tags = ["garden", "aiad", "prompt", "garden-quick-lookup"]
source = "aiad/prompts"
source_file = ".aiad/prompts/garden-quick-lookup.prompt.md"
provider = "any"
variables = ["notes", "need", "source", "path"]
complexity = "intermediate"
stability = "stable"
token_estimate = 393
use_cases = ["Garden project analysis", "Pattern extraction", "Ecosystem improvement"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden Quick Lookup Prompt

**Prompt ID**: garden-quick-lookup **Version**: 1.0.0 **Category**: Quick Reference **Agent**:
garden-explorer

## Prompt Specification

`prompt-spec yaml id: "garden-quick-lookup" version: "1.0.0" variables: - name: "need" type: "string" required: true description: "What you're looking for" output_format: "concise_reference"`

## Template

```markdown
# Quick Lookup: {{need}}

## Search Matrix

| Need | Primary Source | Path | Notes |
|------|----------------|------|-------|
{{#lookup_table}}
| {{need}} | {{source}} | {{path}} | {{notes}} |
{{/lookup_table}}

## Quick Lookup Table

### OSINT / Intelligence
- **250+ Czech Registries** → `garden/sig/lib/sig/providers/`
- **Blackboard Coordination** → `garden/sig/lib/sig/blackboard/`
- **Intelligence Fusion** → `garden/sig/lib/sig/intelligence/`

### AI / LLM
- **LLM Middleware** → `garden/prismatic/lib/prismatic/llm/middleware/`
- **Agent Framework** → `garden/prismatic/lib/prismatic/agents/`
- **HuggingFace Client** → `garden/prismatic-legacy/lib/hugging_face/`

### Data / Storage
- **Graph Database (KuzuDB)** → `garden/kuzu-ex/lib/`
- **Multi-level Cache** → `garden/platform/apps/insighter/lib/insighter/cache/`
- **Broadway Pipelines** → `garden/v6/lib/v6/pipeline.ex`

### Web / Scraping
- **Browser Pool** → `garden/browser-scout/lib/`
- **Playwright Integration** → `garden/crisstal/lib/crisstal/browser/`
- **Web Scraping** → `garden/crisstal/lib/crisstal/spiders/`

### Performance
- **Rust NIFs** → `garden/v6/native/v6_nif/src/`
- **Flow Pipelines** → `garden/v6/lib/v6/flow_processor.ex`

### Code Intelligence
- **LSP Server** → `garden/code-weaver/lib/code_weaver/lsp/`
- **AST Manipulation** → `garden/code-weaver/lib/code_weaver/ast/`

### Infrastructure
- **Task DAG** → `garden/job-processor/lib/`
- **Geocoding** → `garden/simple_geocoder/lib/`
- **Chrome Extension** → `garden/dispatcher/src/`

## Search Commands

```

# Quick pattern search /garden-search "{{need}}"

# Deep exploration /garden-explore "{{need}}" --depth=deep

# Find implementations grep -r "{{need}}" garden/*/lib/ --include="*.ex"

```

## Time-Saving Tips

1. **Check tier 1 first** (sig, prismatic)
2. **Check archives for historical patterns** (prismatic-legacy has 1,302 files)
3. **Rust NIFs in v6** for performance patterns
4. **TypeScript patterns in dispatcher**
```

## Usage

```bash
/garden-quick-lookup "GenServer patterns"
/garden-quick-lookup "caching"
/garden-quick-lookup "authentication"
```

---

**Classification**: Quick Reference **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
