+++
title = "Garden Pattern Adoption Prompt"
description = "**Prompt ID**: garden-pattern-adopt **Version**: 1.0.0 **Category**: Pattern Integration **Agent**:"
weight = 100

[extra]
category = "garden-aiad"
prompt_type = "template"
tags = ["garden", "aiad", "prompt", "garden-pattern-adopt"]
source = "aiad/prompts"
source_file = ".aiad/prompts/garden-pattern-adopt.prompt.md"
provider = "any"
variables = ["target_context", "pattern"]
complexity = "intermediate"
stability = "stable"
token_estimate = 470
use_cases = ["Garden project analysis", "Pattern extraction", "Ecosystem improvement"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden Pattern Adoption Prompt

**Prompt ID**: garden-pattern-adopt **Version**: 1.0.0 **Category**: Pattern Integration **Agent**:
garden-analyzer

## Prompt Specification

`prompt-spec yaml id: "garden-pattern-adopt" version: "1.0.0" variables: - name: "pattern" type: "string" required: true - name: "target_context" type: "string" required: false output_format: "adoption_guide"`

## Template

```markdown
# Pattern Adoption: {{pattern}}

## Pattern Discovery

Search for pattern implementations:
```

/garden-search "{{pattern}}" --output=detailed

```

## Found Implementations

### Tier 1 Sources (Production Ready)

**sig** (`garden/sig/lib/`):
- Location: [path]
- Implementation: [summary]
- Quality: ★★★★★

**prismatic** (`garden/prismatic/lib/`):
- Location: [path]
- Implementation: [summary]
- Quality: ★★★★★

### Tier 2 Sources (Beta/Active)

[List implementations from tier 2 repos]

### Tier 4 Sources (Archive/Reference)

**prismatic-legacy** (`garden/prismatic-legacy/lib/`):
- Location: [path]
- Notes: Historical, may need modernization

## Pattern Comparison

| Aspect | sig | prismatic | prismatic-legacy |
|--------|-----|-----------|------------------|
| Complexity | | | |
| Dependencies | | | |
| Test Coverage | | | |
| Documentation | | | |
| Last Updated | | | |

## Recommended Source

**Best implementation**: [repo]
**Reason**: [why]

## Adoption Steps

1. **Review Source**
```

 /garden-explore "{{pattern}}" --repo=[best_source] --depth=deep

```

2. **Extract or Reference**
   - If extracting: `/garden-extract [component] --from=[repo] --to=[app]`
   - If referencing: Copy pattern, adapt to context

3. **Adapt to Context**
   {{#if target_context}}
   Target context: {{target_context}}
   {{/if}}
   - Update namespaces
   - Adjust dependencies
   - Configure for platform

4. **Validate**
```

 mix compile --warnings-as-errors mix test mix credo --strict

```

5. **Document**
   - Add to pattern library if new
   - Update knowledge base
   - Create ADR if significant

## Code Template

```

# Based on best implementation from [repo] defmodule MyApp.{{pattern}} do @moduledoc """ {{pattern}}
implementation.

 Adopted from: garden/[repo]/lib/[path] Pattern: {{pattern}} """

 # Implementation follows... end

```

## Watch Out For

- [ ] Dependency version conflicts
- [ ] Namespace collisions
- [ ] Configuration requirements
- [ ] Test dependencies
```

## Usage

```bash
/garden-pattern-adopt "GenServer state machine"
/garden-pattern-adopt "middleware chain" --target_context="LLM requests"
/garden-pattern-adopt "provider behaviour"
```

---

**Classification**: Pattern Integration **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
