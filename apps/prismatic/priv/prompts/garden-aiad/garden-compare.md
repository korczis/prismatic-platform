+++
title = "Garden Compare Prompt Template"
description = "**Prompt ID**: garden-compare **Version**: 1.0.0 **Category**: Architecture Research **Agent**:"
weight = 100

[extra]
category = "garden-aiad"
prompt_type = "template"
tags = ["garden", "aiad", "prompt", "garden-compare"]
source = "aiad/prompts"
source_file = ".aiad/prompts/garden-compare.prompt.md"
provider = "any"
variables = ["this", "feature"]
complexity = "intermediate"
stability = "stable"
token_estimate = 635
use_cases = ["Garden project analysis", "Pattern extraction", "Ecosystem improvement"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden Compare Prompt Template

**Prompt ID**: garden-compare **Version**: 1.0.0 **Category**: Architecture Research **Agent**:
garden-explorer

## Prompt Specification

`prompt-spec yaml id: "garden-compare" version: "1.0.0" variables: - name: "feature" type: "string" required: true description: "Feature to compare across repos" - name: "repos" type: "array" default: ["platform", "prismatic", "prismatic-legacy"] description: "Repositories to compare" - name: "aspects" type: "array" default: ["architecture", "dependencies", "complexity", "maintainability"] description: "Comparison aspects" output_format: "comparison_matrix"`

## Template

```markdown
# Garden Architecture Comparison

## Feature to Compare
{{feature}}

## Repositories
{{#each repos}}
- garden/{{this}}
{{/each}}

## Comparison Aspects
{{#each aspects}}
- {{this}}
{{/each}}

## Task

Perform detailed comparison of how "{{feature}}" is implemented across the specified repositories.

### Search Strategy
For each repository, find:
1. Main implementation files
2. Supporting modules
3. Configuration
4. Tests (if any)
5. Dependencies used

### Analysis Criteria

**Architecture**
- Pattern used (MVC, Clean, etc.)
- Module organization
- Separation of concerns
- Extensibility points

**Dependencies**
- External libraries
- Internal dependencies
- Version requirements
- Optional vs required

**Complexity**
- Lines of code
- Cyclomatic complexity (estimated)
- Number of modules
- Learning curve

**Maintainability**
- Documentation quality
- Test coverage
- Code clarity
- Update frequency

### Output Format

Generate comparison matrix:

| Aspect | {{#each repos}}{{this}} | {{/each}}
|--------|{{#each repos}}---------|{{/each}}
| Pattern | | |
| Dependencies | | |
| Complexity | | |
| Pros | | |
| Cons | | |

## Constraints
- Objective analysis only
- No bias toward any repository
- Consider context of each implementation
- Note when implementations are not comparable
```

## Usage Examples

### Compare Authentication

```
/garden-compare "authentication" --repos=platform,prismatic
```

### Compare with Custom Aspects

```
/garden-compare "caching" --aspects=performance,scalability,simplicity
```

### Full Comparison

```
/garden-compare "API design" --repos=platform,prismatic,prismatic-legacy --aspects=architecture,dependencies,complexity,maintainability,testability
```

## Expected Output

```markdown
# Comparison: {{feature}}

## Implementation Matrix

| Aspect | Platform | Prismatic | Legacy |
|--------|----------|-----------|--------|
| Pattern | Guardian JWT | Session-based | Basic auth |
| Library | guardian 2.3 | phoenix_token | plug_basic |
| Complexity | Medium | Low | Low |
| Lines | ~500 | ~200 | ~100 |
| Tests | 95% | 80% | 40% |

## Detailed Analysis

### Platform
**Strengths**:
- Most feature-complete
- Well tested
- Production hardened

**Weaknesses**:
- Complex setup
- Many dependencies

### Prismatic
**Strengths**:
- Simple
- Phoenix-native

**Weaknesses**:
- Limited features
- No OAuth

### Legacy
**Strengths**:
- Minimal
- Easy to understand

**Weaknesses**:
- Outdated
- Security concerns

## Recommendation

For Prismatic Platform, adopt:
- **Primary**: Platform's Guardian approach
- **Fallback**: Prismatic's session handling for simple cases

## Migration Path
1. Extract Guardian config from platform
2. Adapt to current schema
3. Migrate existing sessions
4. Update tests
```

---

**Classification**: Architecture Research **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
