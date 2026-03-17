+++
title = "Garden Inspire Prompt Template"
description = "**Prompt ID**: garden-inspire **Version**: 1.0.0 **Category**: Development Research **Agent**:"
weight = 100

[extra]
category = "garden-aiad"
prompt_type = "template"
tags = ["garden", "aiad", "prompt", "garden-inspire"]
source = "aiad/prompts"
source_file = ".aiad/prompts/garden-inspire.prompt.md"
provider = "any"
variables = ["depth", "topic", "format"]
complexity = "intermediate"
stability = "stable"
token_estimate = 630
use_cases = ["Garden project analysis", "Pattern extraction", "Ecosystem improvement"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden Inspire Prompt Template

**Prompt ID**: garden-inspire **Version**: 1.0.0 **Category**: Development Research **Agent**:
garden-explorer

## Prompt Specification

`prompt-spec yaml id: "garden-inspire" version: "1.0.0" variables: - name: "topic" type: "string" required: true description: "Feature or pattern to explore" - name: "depth" type: "enum" values: ["shallow", "medium", "deep"] default: "medium" - name: "format" type: "enum" values: ["summary", "detailed", "actionable"] default: "actionable" output_format: "markdown"`

## Template

```markdown
# Garden Inspiration Request

## Topic
{{topic}}

## Exploration Parameters
- Depth: {{depth}}
- Output Format: {{format}}

## Task

Search across all garden repositories to find implementations, patterns, and approaches related to "{{topic}}".

### Phase 1: Search
Execute comprehensive search across:
- garden/platform
- garden/prismatic
- garden/prismatic-legacy
- garden/crisstal
- garden/prismatic-scrapper
- garden/hydra
- garden/simple_geocoder
- garden/code-weaver
- garden/comtesse
- garden/GHT
- garden/sig

Search patterns to use:
1. Direct keyword search: "{{topic}}"
2. Related terms based on context
3. File type filtering (.ex, .exs for Elixir)

### Phase 2: Analysis
For each found implementation:
1. Read the full file context
2. Identify the pattern used
3. Note dependencies required
4. Document pros and cons

### Phase 3: Comparison
Compare implementations across repositories:
- Which approach is most modern?
- Which is most battle-tested?
- Which fits best with current architecture?

### Phase 4: Synthesis
Generate output in {{format}} format:

**If summary:**
- Brief overview of findings
- Top 3 patterns identified
- Quick recommendation

**If detailed:**
- Full analysis per repository
- Code snippets with context
- Dependency requirements
- Implementation complexity

**If actionable:**
- Recommended approach
- Step-by-step implementation plan
- Code templates to start with
- Potential pitfalls to avoid

## Constraints
- READ-ONLY: Never modify garden repositories
- REFERENCE ONLY: Use for inspiration, not copying
- CONTEXT AWARE: Consider current project architecture
```

## Usage Examples

### Basic Usage

```
/garden-inspire "authentication"
```

Expands to search for authentication patterns across all garden repos.

### With Parameters

```
/garden-inspire "file uploads" --depth=deep --format=actionable
```

Comprehensive search with step-by-step implementation guidance.

### Feature Planning

```
/garden-inspire "background job processing"
```

Compare Oban, Quantum, and other job processing approaches.

## Expected Output Structure

```markdown
# Inspiration: {{topic}}

## Executive Summary
[2-3 sentence overview]

## Findings

### Repository: platform
**Location**: garden/platform/apps/*/lib/
**Pattern**: [Pattern name]
**Implementation**:
[Code snippet]
**Pros**: [List]
**Cons**: [List]

### Repository: prismatic
...

## Comparison Matrix
| Aspect | Platform | Prismatic | Legacy |
|--------|----------|-----------|--------|
| ...    | ...      | ...       | ...    |

## Recommendation
[Which approach to use and why]

## Implementation Plan
1. [ ] Step one
2. [ ] Step two
3. [ ] Step three

## Code Template
[Starting point code]

## Watch Out For
- [Potential pitfall 1]
- [Potential pitfall 2]
```

---

**Classification**: Development Research **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
