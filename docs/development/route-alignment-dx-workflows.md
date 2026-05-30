# Route Alignment DX Workflows

> **DX Layer Integration**: Comprehensive route architecture analysis with intelligent prompt generation for Phoenix LiveView applications.

> ⚠️ **STATUS (2026-05-30) — CLI not yet available.** The `just route-align` and
> `mix prismatic.routes.align` surfaces described below are **planned**, not yet
> implemented. The backing Elixir engine lives as an experimental spike at
> `experimental/route_alignment_gate/` (see its `SPIKE.md`) and is ~60-70% placeholder.
>
> **What works today** is the prompt/command/skill/workflow layer — use it directly:
> - `/route-align` skill → `.claude/skills/route-align/`
> - Command spec → `.aiad/commands/route-align.md`
> - Prompt template → `.aiad/prompts/route-align.prompt.md`
> - Workflow → `.aiad/workflows/route-alignment.workflow.md`
>
> The `just`/`mix` examples in this document become valid only after the spike is
> promoted back into `apps/` (procedure in `experimental/route_alignment_gate/SPIKE.md`).

## Overview

Route alignment DX workflows provide a multi-layered approach to analyzing and harmonizing Phoenix route architectures. The system integrates Justfile convenience commands, Mix task power, and AI-driven analysis to generate actionable alignment prompts.

## Architecture

```
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────────┐
│   Justfile      │───▶│   Mix Task       │───▶│  Route Analysis     │
│   Commands      │    │   Execution      │    │  Engine            │
│   (6 commands)  │    │                  │    │                     │
└─────────────────┘    └──────────────────┘    └─────────────────────┘
         │                        │                        │
         │                        │                        │
         ▼                        ▼                        ▼
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────────┐
│   Tab           │    │   Phoenix        │    │  Intelligent        │
│   Completion    │    │   Router         │    │  Prompt             │
│                 │    │   Integration    │    │  Generation         │
└─────────────────┘    └──────────────────┘    └─────────────────────┘
```

## Command Interface

### Justfile Commands (Primary DX Interface)

#### 1. Basic Route Alignment

```bash
# Analyze single route for alignment opportunities
just route-align "/users/:id" goal="sjednotit layout pattern s ostatními detail pages"

# Compare two routes for consistency
just route-align "/users/:id" against="/companies/:id" goal="unifikovat detail page patterns"

# Analyze route with specific source
just route-align "/dashboard" source="apps/prismatic_web" goal="standardizovat dashboard layout"
```

#### 2. UX Consistency Analysis

```bash
# Find UX inconsistencies across pattern
just route-align-ux "/admin/*" goal="najít layout nekonzistence v admin sekci"

# Check specific UX elements
just route-align-ux "/dashboard/*" goal="sjednotit navigační patterns"

# Comprehensive UX audit
just route-align-ux "*" goal="globální UX consistency audit"
```

#### 3. Component Extraction

```bash
# Find shared component opportunities
just route-align-components "/users" against="/companies" goal="extrahovat shared list components"

# Multi-route component analysis
just route-align-components "/admin/users" against="/admin/companies" goal="admin component deduplication"

# Extract specific patterns
just route-align-components "/forms/*" against="/modals/*" goal="form component extraction"
```

#### 4. LiveView State Patterns

```bash
# Analyze state management patterns
just route-align-state "/dashboard/*" goal="unifikovat LiveView state patterns"

# Check event handling consistency
just route-align-state "/admin/*" goal="standardizovat event handling"

# Mount/params pattern analysis
just route-align-state "/live/*" goal="align mount and handle_params patterns"
```

#### 5. Route Discovery

```bash
# Quick route discovery
just route-discover "user"          # Find all user-related routes
just route-discover "admin"         # Find all admin routes  
just route-discover "dashboard"     # Find all dashboard routes
just route-discover "api"           # Find all API routes
```

#### 6. Comprehensive Reports

```bash
# Generate full alignment report
just route-align-report goal="kompletní route audit" output="reports/route-alignment"

# Custom output location
just route-align-report goal="admin section analysis" output="/tmp/admin-audit"

# Detailed analysis with specific focus
just route-align-report goal="component extraction opportunities" output="reports/components"
```

### Mix Task Interface (Advanced Usage)

#### Basic Usage

```bash
# Simple alignment analysis
mix prismatic.routes.align --route "/users/:id" --goal "standardize layout"

# Comparison analysis
mix prismatic.routes.align \
  --route "/users/:id" \
  --against "/companies/:id" \
  --goal "unify detail page patterns"

# Verbose output
mix prismatic.routes.align \
  --route "/dashboard/*" \
  --goal "dashboard consistency" \
  --verbose
```

#### Advanced Analysis Modes

```bash
# Prompt-only mode (default)
mix prismatic.routes.align \
  --route "/admin/*" \
  --mode prompt-only \
  --goal "admin section harmonization"

# Diff analysis mode
mix prismatic.routes.align \
  --route "/users" \
  --against "/companies" \
  --mode diff-only \
  --goal "identify concrete differences"

# Comprehensive report mode
mix prismatic.routes.align \
  --route "*" \
  --mode comprehensive-report \
  --output reports/platform-alignment \
  --goal "complete platform route audit"
```

#### Focus-Specific Analysis

```bash
# UX consistency focus
mix prismatic.routes.align \
  --route "/admin/*" \
  --focus ux-consistency \
  --goal "admin UX standardization"

# Component extraction focus
mix prismatic.routes.align \
  --route "/users" \
  --against "/companies" \
  --focus component-extraction \
  --goal "shared component identification"

# LiveView state focus
mix prismatic.routes.align \
  --route "/live/*" \
  --focus liveview-state \
  --goal "LiveView pattern alignment"
```

## Analysis Output Formats

### 1. Prompt-Only Mode (Default)

Generates Claude-optimized prompts for direct execution:

```markdown
# Route Alignment Analysis

**Goal**: sjednotit layout patterns across admin routes

**Target routes**: /admin/users, /admin/companies, /admin/settings

## Alignment Actions

### UX Consistency Alignment

1. **Layout Harmonization**
   - Review layout variations across routes
   - Standardize header/footer/navigation patterns
   - Ensure consistent spacing and typography

2. **Component Standardization**
   - Identify divergent component usage
   - Create shared component variants
   - Update templates to use standardized components

**Implementation Priority**: Start with most-used routes, then propagate patterns.
```

### 2. Diff-Only Mode

Shows concrete differences and opportunities:

```markdown
# Route Differences Analysis

## Layout Variations
- `/admin/users`: Uses `admin_layout` with sidebar
- `/admin/companies`: Uses `app_layout` with topnav  
- `/admin/settings`: Uses custom layout

## Component Differences
- User forms: `UserFormComponent` with validation
- Company forms: Inline form with basic validation
- Settings forms: Custom form implementation

## Recommendations
- Standardize on single admin layout
- Create shared form component
- Unify validation patterns
```

### 3. Comprehensive Report Mode

Full analysis with actionable recommendations:

```markdown
# Route Alignment Analysis Report

**Generated**: 2026-05-28T10:30:00Z
**Route Pattern**: `/admin/*`
**Goal**: admin section harmonization

## Executive Summary

Analysis of 12 admin routes with focus on ux-consistency.

## Findings

- **Layout inconsistencies**: 3 different layout approaches identified
- **Component duplication**: 5 components with similar functionality
- **Navigation patterns**: 2 conflicting navigation approaches

## Generated Prompts

### UX CONSISTENCY ALIGNMENT

**Effort**: Medium (2-4 hours)

1. **Layout Harmonization**
   - Standardize admin layout component
   - Unify header/sidebar patterns
   - Align spacing and typography

2. **Component Standardization**
   - Create AdminFormComponent
   - Implement shared validation
   - Update all admin templates

## Next Steps

1. Review generated prompts for implementation priority
2. Execute alignment work in recommended order  
3. Test changes for regressions
4. Document new patterns for team adoption
```

## Integration Patterns

### 1. Workflow Orchestration Integration

```bash
# Direct skill invocation
/route-align "/users/:id" goal="standardize detail layout"

# Via orchestration
/orchestrate "align route patterns for admin section"
```

### 2. Report Integration

All generated reports are automatically saved to `.aiad/reports/` with timestamped filenames:

- `route-alignment-2026-05-28T103000Z.md` - Prompt outputs
- `route-alignment-report-2026-05-28T103000Z.md` - Comprehensive reports

### 3. DX Command Chaining

```bash
# Discovery → Analysis → Implementation chain
just route-discover "admin"
just route-align-ux "/admin/*" goal="find inconsistencies"
just route-align-components "/admin/users" against="/admin/companies" goal="extract components"
```

## Advanced Usage Patterns

### 1. Incremental Alignment

```bash
# Step 1: Discover problematic routes
just route-discover "problem-pattern"

# Step 2: Analyze specific issues
just route-align "/problematic-route" goal="identify alignment issues"

# Step 3: Component analysis if needed
just route-align-components "/route1" against="/route2" goal="component opportunities"

# Step 4: Generate comprehensive fix plan
just route-align-report goal="complete fix strategy"
```

### 2. Platform-Wide Auditing

```bash
# Complete platform route audit
just route-align-report goal="platform-wide route consistency audit" output="reports/platform-audit"

# Domain-specific audits
just route-align-ux "/admin/*" goal="admin domain audit"
just route-align-ux "/api/*" goal="API consistency audit"
just route-align-state "/live/*" goal="LiveView state audit"
```

### 3. Targeted Refactoring

```bash
# Focus on specific architectural concerns
mix prismatic.routes.align \
  --route "/legacy/*" \
  --focus component-extraction \
  --mode comprehensive-report \
  --goal "legacy route modernization strategy"

# Performance-focused alignment
mix prismatic.routes.align \
  --route "/dashboard/*" \
  --focus liveview-state \
  --goal "optimize LiveView performance patterns"
```

## Best Practices

### 1. Start Small
- Begin with single route analysis
- Use discovery commands to understand scope
- Focus on high-impact, low-effort improvements

### 2. Use Appropriate Analysis Mode
- **prompt-only**: Quick actionable recommendations
- **diff-only**: Understanding specific differences
- **comprehensive-report**: Planning large refactoring efforts

### 3. Leverage Focus Areas
- **ux-consistency**: User experience improvements
- **component-extraction**: Code reuse and maintenance
- **liveview-state**: Performance and reliability
- **general**: Broad architectural concerns

### 4. Document Decisions
- Save comprehensive reports for historical reference
- Use timestamped outputs for tracking progress
- Integrate findings into ADR process

## Integration with Existing Workflows

### Pre-commit Hooks
```bash
# Optional: Check route alignment before commits
just route-align "$(git diff --name-only | grep -E 'router.ex|live.*ex' | head -1)" goal="verify alignment"
```

### CI/CD Integration
```bash
# Generate alignment reports in CI
mix prismatic.routes.align --route "*" --mode comprehensive-report --output ci-reports/
```

### Documentation Generation
```bash
# Include route analysis in documentation builds
just route-align-report goal="documentation route patterns" output="docs/generated/"
```

## Performance Considerations

- Route discovery is cached for session duration
- Analysis engine uses lazy loading for large codebases  
- Report generation is optimized for incremental updates
- Mix task supports timeout configuration for large projects

## Troubleshooting

### Common Issues

1. **No routes found**: Check route pattern syntax and Phoenix router configuration
2. **Analysis timeout**: Use `--verbose` to identify slow operations
3. **Empty reports**: Verify source directory and route accessibility

### Debug Mode

```bash
# Enable verbose output for debugging
mix prismatic.routes.align --route "/debug" --verbose --goal "troubleshoot analysis"

# Check route matching
just route-discover "pattern" | head -20
```

## Future Enhancements

- **AI-powered pattern detection**: Automatic identification of alignment opportunities
- **Visual route mapping**: Graphical representation of route relationships
- **Performance impact analysis**: Alignment recommendations with performance implications
- **Automated fix application**: Direct code generation for simple alignment tasks

---

**See Also**:
- [Route Alignment Mix Task](../../lib/mix/tasks/prismatic/routes/align.ex)
- [Justfile Route Commands](../../justfile#route-alignment)
- [DX Command Registry](../.claude/COMMAND_REGISTRY.md#route-align)