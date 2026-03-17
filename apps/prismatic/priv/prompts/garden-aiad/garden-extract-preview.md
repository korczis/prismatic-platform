+++
title = "Garden Extract Preview Prompt"
description = "**Prompt ID**: garden-extract-preview **Version**: 1.0.0 **Category**: Extraction Planning"
weight = 100

[extra]
category = "garden-aiad"
prompt_type = "template"
tags = ["garden", "aiad", "prompt", "garden-extract-preview"]
source = "aiad/prompts"
source_file = ".aiad/prompts/garden-extract-preview.prompt.md"
provider = "any"
variables = ["to", "component", "from"]
complexity = "intermediate"
stability = "stable"
token_estimate = 417
use_cases = ["Garden project analysis", "Pattern extraction", "Ecosystem improvement"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden Extract Preview Prompt

**Prompt ID**: garden-extract-preview **Version**: 1.0.0 **Category**: Extraction Planning
**Agent**: garden-extractor

## Prompt Specification

`prompt-spec yaml id: "garden-extract-preview" version: "1.0.0" variables: - name: "component" type: "string" required: true - name: "from" type: "string" required: true - name: "to" type: "string" required: true output_format: "extraction_plan"`

## Template

```markdown
# Extraction Preview: {{component}}

## Source Analysis

**Repository**: {{from}}
**Target**: {{to}}

### Step 1: Locate Source Files

Search for component files:
```

find garden/{{from}}/lib -name "*{{component}}*" -type f

```

### Step 2: Analyze Dependencies

For each file, identify:
- [ ] Internal dependencies (same repo)
- [ ] External dependencies (mix.exs)
- [ ] Runtime dependencies (GenServer, etc.)

### Step 3: Namespace Mapping

| Source Namespace | Target Namespace |
|------------------|------------------|
| {{from}}.{{component}} | {{to}}.{{component}} |

### Step 4: File Transformation Plan

Files to create:
```

{{to}}/lib/ ├── {{component}}/ │ ├── {{component}}.ex │ └── [submodules].ex └──
[supporting_files].ex

```

### Step 5: Test Migration

Tests to migrate:
```

find garden/{{from}}/test -name "*{{component}}*" -type f

```

### Step 6: Dependencies to Add

```

# Add to {{to}}/mix.exs defp deps do [ # Dependencies from extraction ] end

```

### Step 7: Configuration

```

# Add to config/config.exs config :{{to}}, :{{component}}, # configuration options

```

## Quality Checklist

Pre-extraction:
- [ ] All source files identified
- [ ] Dependencies documented
- [ ] No namespace conflicts
- [ ] Target directory exists

Post-extraction:
- [ ] mix compile --warnings-as-errors
- [ ] mix test
- [ ] mix credo --strict
- [ ] Knowledge base updated

## Execution Command

```

# After review, execute: /garden-extract {{component}} --from={{from}} --to={{to}} --execute

```

```

## Usage

```bash
/garden-extract-preview blackboard --from=sig --to=apps/prismatic_agents
/garden-extract-preview kuzu_client --from=kuzu-ex --to=apps/prismatic_storage_kuzudb
```

---

**Classification**: Extraction Planning **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
