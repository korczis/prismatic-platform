# UI Design Guidelines - Prismatic Storage

## MANDATORY: Flowbite LLM Consultation Workflow

**⚠️ CRITICAL: All UI changes MUST follow this workflow. No exceptions.**

### Required Process for All UI Modifications

#### 1. **ANALYZE Current State**

Before making ANY UI changes, use the Flowbite LLM to analyze the current state:

```elixir
# Required analysis steps:
{:ok, current_analysis} = PrismaticWeb.Flowbite.LLM.analyze_and_improve(current_html_content, [
  provider: :anthropic,
  focus: "current_state_analysis"
])
```

**Document the current state:**

- What UI patterns are currently in use?
- What Flowbite components are already implemented?
- What inconsistencies exist?
- What accessibility issues are present?

#### 2. **DEFINE Goal State**

Clearly articulate the desired outcome and consult Flowbite LLM for recommendations:

```elixir
# Required goal definition:
{:ok, goal_recommendations} = PrismaticWeb.Flowbite.LLM.generate_component(
  "specific description of desired UI component/change",
  :anthropic,
  temperature: 0.3
)
```

**Document the goal:**

- What specific user experience are we trying to achieve?
- What Flowbite patterns should be used?
- What accessibility requirements must be met?
- How does this fit into the overall design system?

#### 3. **CREATE Implementation Plan**

Use Flowbite LLM to validate the implementation approach:

```elixir
# Required implementation validation:
{:ok, component_data} = PrismaticWeb.Flowbite.LLM.get_component_data()
{:ok, categories} = PrismaticWeb.Flowbite.LLM.list_component_categories()
```

**Plan must include:**

- Specific Flowbite components to be used
- Color scheme following design system
- Responsive breakpoints
- Accessibility considerations
- Integration with existing components

#### 4. **IMPLEMENT with Validation**

All implementations must use official Flowbite patterns and classes.

#### 5. **VALIDATE Result**

Post-implementation analysis is required:

```elixir
# Required post-implementation validation:
{:ok, final_analysis} = PrismaticWeb.Flowbite.LLM.analyze_and_improve(final_html_content, [
  provider: :anthropic,
  focus: "implementation_validation"
])
```

## Flowbite LLM Integration Reference

### Available LLM Functions

```elixir
# Get latest Flowbite component data
{:ok, data} = PrismaticWeb.Flowbite.LLM.get_component_data()

# Get comprehensive documentation
{:ok, full_docs} = PrismaticWeb.Flowbite.LLM.get_full_component_data()

# Generate component recommendations
{:ok, component} = PrismaticWeb.Flowbite.LLM.generate_component(description, :anthropic)

# Analyze existing UI for improvements
{:ok, analysis} = PrismaticWeb.Flowbite.LLM.analyze_and_improve(html_content)

# List available component categories
{:ok, categories} = PrismaticWeb.Flowbite.LLM.list_component_categories()
```

### Mandatory Documentation for UI Changes

Every UI change must include:

1. **Flowbite LLM Consultation Log**
1.
```markdown
## Flowbite LLM Consultation

### Current State Analysis
- LLM Analysis Result: [paste analysis]
- Issues Identified: [list]
- Existing Patterns: [list]

### Goal Definition
- LLM Recommendations: [paste recommendations]
- Chosen Approach: [explain]
- Justification: [explain why this approach]

### Implementation Validation
- Components Used: [list Flowbite components]
- Classes Applied: [list specific Flowbite classes]
- Accessibility Features: [list]
- Responsive Behavior: [describe]

### Post-Implementation Analysis
- LLM Validation Result: [paste validation]
- Issues Resolved: [list]
- Remaining Improvements: [list]
```
1. **Design System Compliance Checklist**
  - [ ] Uses official Flowbite components
  - [ ] Follows established color palette
  - [ ] Implements proper spacing (p-6, mb-8, etc.)
  - [ ] Uses consistent border radius (rounded-lg)
  - [ ] Applies appropriate shadows (shadow-md, shadow-lg)
  - [ ] Maintains responsive design patterns
  - [ ] Includes hover and focus states
  - [ ] Meets accessibility standards
  - [ ] Integrates with existing design system

## Approved Design Patterns

### Layout Structure

```html
<!-- APPROVED: Card-based layout -->
<div class="bg-white shadow-lg rounded-lg border border-gray-200">
  <div class="px-6 py-4 border-b border-gray-200">
    <h3 class="text-lg font-semibold text-gray-900">Title</h3>
    <p class="text-sm text-gray-600">Description</p>
  </div>
  <div class="p-6">
    <!-- Content -->
  </div>
</div>
```

### Color Palette (MANDATORY)

```css
/* Primary Colors */
bg-indigo-600, hover:bg-indigo-700
text-indigo-600, hover:text-indigo-700

/* Success */
bg-emerald-100, text-emerald-800
bg-emerald-500

/* Warning */
bg-amber-100, text-amber-800
bg-amber-500

/* Error */
bg-red-100, text-red-800
bg-red-500

/* Neutral */
bg-gray-50 (page background)
bg-white (card background)
text-gray-900 (primary text)
text-gray-600 (secondary text)
text-gray-500 (muted text)
border-gray-200 (borders)
```

### Spacing Standards (MANDATORY)

```css
/* Card padding */
p-6 (primary content)
px-6 py-4 (headers)

/* Section margins */
mb-8 (between sections)
gap-6 (grid gaps)

/* Element spacing */
space-y-4 (vertical stacking)
space-x-4 (horizontal spacing)
```

### Typography Hierarchy (MANDATORY)

```css
/* Headings */
text-3xl font-bold (page titles)
text-lg font-semibold (section titles)
text-sm font-medium (labels)

/* Body Text */
text-gray-900 (primary)
text-gray-600 (secondary)
text-gray-500 (muted)
```

## Error Prevention

### Common Violations to Avoid

1. **Using non-Flowbite classes** - Always use official Flowbite patterns
1. **Inconsistent spacing** - Stick to approved spacing standards
1. **Custom colors** - Only use approved color palette
1. **Missing accessibility** - Always include ARIA labels and focus states
1. **Skipping LLM consultation** - Every UI change must consult Flowbite LLM

### Validation Tools

```bash
# Check for non-standard classes (implement in CI)
grep -r "class=" --include="*.heex" lib/ | grep -v "bg-white\|bg-gray-\|text-gray-\|border-gray-\|shadow\|rounded-lg\|p-6\|mb-8"

# Verify Flowbite component usage
grep -r "data-" --include="*.heex" lib/ # Should show Flowbite data attributes
```

## Integration with CLAUDE.md and AGENTS.md

### CLAUDE.md Integration

This document must be referenced in all CLAUDE.md files:

```markdown
## UI Development Guidelines

⚠️ **MANDATORY**: Before making ANY UI changes, consult the [UI Design Guidelines](../UI_DESIGN_GUIDELINES.md).

All UI modifications must:
1. Analyze current state with Flowbite LLM
2. Define goals with LLM consultation
3. Create implementation plan with LLM validation
4. Implement using approved Flowbite patterns
5. Validate results with LLM analysis

No exceptions to this workflow are permitted.
```

### AGENTS.md Integration

All agents working on UI must be configured with this constraint:

```markdown
## UI Development Constraints

All agents must:
1. Use PrismaticWeb.Flowbite.LLM for ALL UI decisions
2. Follow the mandatory consultation workflow
3. Document all LLM interactions
4. Use only approved Flowbite components and patterns
5. Never implement custom CSS without LLM approval
```

## Enforcement Mechanisms

### Pre-commit Hooks

```bash
#!/bin/bash
# .git/hooks/pre-commit
# Validate UI changes follow guidelines

echo "Validating UI changes..."

# Check for Flowbite LLM consultation documentation
if git diff --cached --name-only | grep -E "\.(heex|ex)$" > /dev/null; then
  if ! git diff --cached | grep -q "Flowbite LLM Consultation"; then
    echo "ERROR: UI changes detected but no Flowbite LLM consultation documented"
    echo "Please follow UI_DESIGN_GUIDELINES.md"
    exit 1
  fi
fi

# Validate Flowbite class usage
if git diff --cached | grep -E "class=" | grep -v -E "(bg-white|bg-gray-|text-gray-|border-gray-|shadow|rounded-lg|p-6|mb-8|bg-indigo-|text-indigo-|bg-emerald-|bg-amber-|bg-red-)"; then
  echo "ERROR: Non-standard CSS classes detected"
  echo "Please use only approved Flowbite classes"
  exit 1
fi

echo "UI validation passed"
```

### CI/CD Validation

```yaml
# .github/workflows/ui-validation.yml
name: UI Design Validation
on: [push, pull_request]

jobs:
  validate-ui:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      - name: Validate Flowbite compliance
        run: |
          ./scripts/validate-ui-guidelines.sh
```

## Official Flowbite Resources

### Primary References

- **Flowbite Documentation**: https://flowbite.com/docs/
- **Flowbite LLM Guide**: https://flowbite.com/docs/getting-started/llm/
- **Component Library**: https://flowbite.com/docs/components/
- **Design Tokens**: https://flowbite.com/docs/customize/configuration/

### LLM Integration Examples

- **Analysis Example**: Use LLM to analyze current dashboard state
- **Generation Example**: Use LLM to create new chart components
- **Validation Example**: Use LLM to verify implementation quality

## Conclusion

This workflow ensures:

- **Consistency**: All UI follows Flowbite standards
- **Quality**: LLM validation catches issues early
- **Maintainability**: Standardized patterns reduce technical debt
- **Accessibility**: Built-in Flowbite accessibility features
- **Performance**: Optimized Flowbite components

**Remember: This is not optional. Every UI change must follow this process.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
