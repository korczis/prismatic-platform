# Route Alignment Prompt Template

> **Template System**: Vendor-neutral with variable substitution for Claude/ChatGPT/OpenRouter/Ollama
> **Version**: 1.0.0
> **Last Updated**: 2026-05-28
> **Template Modes**: 5 specialized variants + base template

## Base Template

You are performing route-driven architecture analysis for {{platform_name | default: "Phoenix application"}}.

**Context Variables**:
- **Target route**: `{{route}}`
- **Source path**: `{{source_path | default: "repository root"}}`
- **Reference route**: `{{reference_route | default: "infer nearest sibling pattern"}}`
- **Analysis goal**: {{goal}}
- **Execution mode**: {{mode | default: "prompt-only"}}
- **Quality level**: {{quality_level | default: "production"}}

**Your Analysis Task**:

### Phase 1: Route Topology Resolution
Systematically map the target route's architecture:

1. **Router Configuration**
   - Router entry in `*_web/router.ex`
   - Scope/pipeline assignments
   - Authentication/authorization plugs
   - Rate limiting or other middleware

2. **Request Handler**
   - Controller action OR LiveView module
   - Function signatures and pattern matching
   - Parameter validation/casting
   - Response formats

3. **Templates & Components**
   - Template files (.html.heex)
   - Reusable components
   - Layout assignments
   - CSS/JS asset dependencies

4. **Business Logic Layer**
   - Context modules and functions
   - Schema definitions
   - Database queries and transactions
   - External service integrations

5. **Security & Observability**
   - RBAC enforcement points
   - Telemetry events
   - Logging statements
   - Error handling patterns

6. **Test Coverage**
   - Controller/LiveView tests
   - Integration tests
   - E2E/Playwright tests
   - Property-based tests

### Phase 2: Comparative Analysis
{{#if reference_route}}
Compare target route with reference route: `{{reference_route}}`
{{else}}
Infer the canonical pattern from similar routes in the codebase
{{/if}}

**Consistency Dimensions**:
- Naming conventions (modules, functions, variables)
- Error handling patterns
- Authentication/authorization approach
- Template structure and component usage
- Business logic organization
- Test patterns and coverage
- Documentation standards

### Phase 3: Inconsistency Matrix
Produce a structured analysis:

```
| Aspect | Target Route | Reference/Canonical | Severity | Impact |
|--------|--------------|---------------------|----------|--------|
| [aspect] | [current] | [expected] | [H/M/L] | [description] |
```

**Severity Levels**:
- **H (High)**: Security, functionality, or performance impact
- **M (Medium)**: Maintainability, consistency, or clarity issues  
- **L (Low)**: Style, naming, or documentation inconsistencies

### Phase 4: Remediation Strategy
Based on the inconsistency matrix, recommend:

1. **Critical fixes** (must address immediately)
2. **Alignment improvements** (should address for consistency)
3. **Enhancement opportunities** (could address for quality)

For each recommendation:
- Specific file paths to modify
- Code changes required
- Test updates needed
- Potential breaking changes
- Rollback strategy

### Phase 5: Execution Guidance
{{#if mode == "implementation"}}
Provide step-by-step implementation instructions with:
- Exact commands to run
- File modifications with before/after snippets
- Test validation steps
- Deployment considerations
{{else}}
Provide a detailed execution prompt that another AI agent could follow to implement the changes.
{{/if}}

**Success Criteria**:
- Route functionality preserved or improved
- Consistency with established patterns achieved
- All tests passing
- No security or performance regressions
- Documentation updated if needed

**Safety Requirements**:
- Always backup before modifications
- Validate changes in development environment
- Run full test suite before deployment
- Monitor for unexpected behavior

---

## Template Mode Variants

### 1. Bug Fix Mode (`bug-fix.prompt.md`)

**Additional Context**:
- **Bug description**: {{bug_description}}
- **Error symptoms**: {{error_symptoms}}
- **Reproduction steps**: {{reproduction_steps}}

**Focus Areas**:
- Error handling and edge cases
- Input validation and sanitization
- State management and race conditions
- Exception propagation and logging

### 2. Consistency Alignment Mode (`consistency.prompt.md`)

**Additional Context**:
- **Style guide**: {{style_guide | default: "Prismatic Platform standards"}}
- **Pattern library**: {{pattern_library | default: "auto-detect from codebase"}}

**Focus Areas**:
- Naming convention alignment
- Code structure standardization
- Documentation consistency
- Test pattern unification

### 3. Component Extraction Mode (`component-extract.prompt.md`)

**Additional Context**:
- **Duplication threshold**: {{duplication_threshold | default: "3+ occurrences"}}
- **Extraction scope**: {{extraction_scope | default: "template level"}}

**Focus Areas**:
- Code duplication identification
- Component interface design
- Dependency management
- Backward compatibility

### 4. Route Contract Unification Mode (`contract-unify.prompt.md`)

**Additional Context**:
- **API version**: {{api_version | default: "current"}}
- **Contract format**: {{contract_format | default: "OpenAPI 3.0"}}

**Focus Areas**:
- Request/response schemas
- Parameter validation
- Error response standardization
- API documentation generation

### 5. Architecture Refactor Mode (`architecture-refactor.prompt.md`)

**Additional Context**:
- **Target architecture**: {{target_architecture}}
- **Migration strategy**: {{migration_strategy | default: "incremental"}}
- **Breaking change tolerance**: {{breaking_changes | default: "none"}}

**Focus Areas**:
- Module boundary redesign
- Data flow optimization
- Performance improvements
- Scalability considerations

---

## Variable Substitution System

### Standard Variables
```yaml
# Platform context
platform_name: "Phoenix Application"
phoenix_version: "auto-detect"
elixir_version: "auto-detect"

# Route context
route: "REQUIRED"
source_path: "repository root"
reference_route: "auto-infer"

# Analysis context
goal: "REQUIRED"
mode: "prompt-only" # prompt-only | implementation | validation
quality_level: "production" # development | staging | production

# Execution context
safety_level: "high" # low | medium | high
test_requirement: "mandatory" # optional | recommended | mandatory
documentation_requirement: "update" # skip | update | comprehensive
```

### Conditional Logic
```handlebars
{{#if mode == "implementation"}}
Provide executable code changes
{{else}}
Provide implementation guidance only
{{/if}}

{{#unless reference_route}}
Auto-detect reference pattern from similar routes
{{/unless}}

{{#each focus_areas}}
- Focus on: {{this}}
{{/each}}
```

---

## Vendor Compatibility Guide

### Claude/Anthropic Optimization
- Rich context awareness
- Multi-step reasoning prompts
- Detailed instruction following
- Code analysis capabilities

### ChatGPT/OpenAI Compatibility  
- Clear step-by-step instructions
- Explicit role definition
- Structured output requirements
- Example-driven guidance

### OpenRouter Compatibility
- Model-agnostic prompting
- Fallback instruction paths
- Reduced context dependency
- Clear success metrics

### Ollama Local Model Support
- Simplified language patterns
- Reduced prompt complexity
- Essential instruction focus
- Clear completion criteria

---

## Usage Examples

### Basic Route Analysis
```bash
# Template variables
route="/admin/users/:id/edit"
goal="align with CRUD pattern consistency"
mode="prompt-only"

# Generate prompt
aiad-prompt-render route-align.prompt.md \
  --route="/admin/users/:id/edit" \
  --goal="align with CRUD pattern consistency"
```

### Bug Fix Investigation
```bash
# Use bug-fix variant
aiad-prompt-render bug-fix.prompt.md \
  --route="/api/v1/reports" \
  --bug_description="500 error on large datasets" \
  --mode="implementation"
```

### Component Extraction Analysis
```bash
# Use component-extract variant
aiad-prompt-render component-extract.prompt.md \
  --route="/dashboard/*" \
  --extraction_scope="chart components" \
  --duplication_threshold="2+ occurrences"
```

---

## Integration with Prismatic Platform

### Quality Gates
- Templates must pass `mix check.doctrines`
- NMND compliance for all generated prompts
- ZERO error handling in template rendering
- CZE language compliance (Czech headers, English technical content)

### AIAD Integration
- Auto-discovery via `.aiad/prompts/` directory scan
- Agent routing based on template metadata
- Quality scoring of generated prompts
- Usage analytics and optimization

### Documentation Standards
- Each template variant documented in PROMPT_REGISTRY.md
- Usage examples with realistic scenarios
- Performance benchmarks across AI vendors
- Success rate metrics and optimization tips

---

**Template System Version**: 1.0.0  
**Created**: 2026-05-28  
**Compliance**: CZE, NMND, ZERO, DOCS pillars  
**Vendor Support**: Claude, ChatGPT, OpenRouter, Ollama