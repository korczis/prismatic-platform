# Route Alignment Protocol — Examples & Integration

**Version**: 1.0.0  
**Date**: 2026-05-28  
**Purpose**: Practical examples a real-world integration scenarios pro Route Alignment Protocol

---

## 🎯 Real-World Scenarios

### Scenario 1: Dashboard Route Consistency

```markdown
## RouteAlignmentSpec

target_route: /dashboard/security
reference_route: /dashboard/compliance
source_path: apps/prismatic_web
goal: sjednotit dashboard layout patterns, metrics display a navigation
mode: prompt-only

## Initial Classification

Likely issue: dashboard-level component drift, inconsistent metrics layout.
Potential strategy: extract shared DashboardShell component with configurable metric cards.

## Clarification

No blocking clarification needed.

## Generated Execution Prompt

Analyze `/dashboard/security` and `/dashboard/compliance` in `apps/prismatic_web`.

Inspect:
- lib/prismatic_web/live/dashboard/security_live.ex
- lib/prismatic_web/live/dashboard/compliance_live.ex  
- lib/prismatic_web/live/dashboard/security_live.html.heex
- lib/prismatic_web/live/dashboard/compliance_live.html.heex
- shared dashboard components
- metric calculation contexts
- auth requirements (:dashboard scope)
- tests for both dashboards

Compare:
- mount/handle_params patterns
- metric loading strategies
- error/loading states
- card layout structures
- navigation patterns
- telemetry events
- real-time updates

Implement:
1. Extract `DashboardShell` component with slots for metrics
2. Standardize metric card component API
3. Align loading/error state patterns
4. Unify navigation breadcrumbs
5. Add regression tests for dashboard rendering
6. Run validation:
   - mix format --check-formatted
   - mix compile --warnings-as-errors
   - mix test test/prismatic_web/live/dashboard/
   - mix credo --strict

Focus on concrete reuse — extract components only where both dashboards share stable structure.
Return patch summary, component extractions, test results.
```

**Expected Outcome**:
```elixir
# lib/prismatic_web/components/dashboard_shell.ex
defmodule PrismaticWeb.Components.DashboardShell do
  use Phoenix.Component
  
  slot :header, required: true
  slot :metrics, required: true  
  slot :actions, required: false
  
  def dashboard_shell(assigns) do
    ~H"""
    <div class="dashboard-container">
      <header class="dashboard-header">
        <%= render_slot(@header) %>
      </header>
      <section class="metrics-grid">
        <%= render_slot(@metrics) %>
      </section>
      <aside class="dashboard-actions" :if={@actions != []}>
        <%= render_slot(@actions) %>
      </aside>
    </div>
    """
  end
end
```

### Scenario 2: API Route Version Alignment

```markdown
## RouteAlignmentSpec

target_route: /api/v2/companies
reference_route: /api/v1/companies
source_path: apps/prismatic_api
goal: migrate v2 API pro consistency s v1 response format při zachování backwards compatibility
mode: prompt-only

## Initial Classification

Likely issue: API contract drift mezi verzemi.
Potential strategy: align response schemas, extract shared serialization logic.

## Clarification

No blocking clarification needed.

## Generated Execution Prompt

Analyze API version differences mezi `/api/v1/companies` a `/api/v2/companies`.

Inspect:
- lib/prismatic_api/controllers/v1/companies_controller.ex
- lib/prismatic_api/controllers/v2/companies_controller.ex
- lib/prismatic_api/views/v1/company_view.ex  
- lib/prismatic_api/views/v2/company_view.ex
- OpenAPI specs for both versions
- shared context calls
- serialization patterns
- tests for both endpoints

Compare:
- request/response schemas
- error handling patterns
- pagination approaches
- filtering/sorting logic
- authentication requirements
- rate limiting
- telemetry patterns

Implement:
1. Align core response schema struktura
2. Extract shared CompanySerializer module
3. Maintain backwards compatibility pro v1
4. Update OpenAPI specifications
5. Add contract tests pro schema stability
6. Run validation:
   - mix test test/prismatic_api/controllers/
   - mix openapi.validate
   - mix compile --warnings-as-errors

Ensure zero breaking changes pro existing v1 clients.
Return migration guide, schema diffs, compatibility matrix.
```

### Scenario 3: Admin Panel Component Extraction

```markdown
## RouteAlignmentSpec

target_route: /admin/users
reference_route: /admin/organizations  
source_path: apps/prismatic_web
goal: extract shared admin table patterns a action buttons
mode: prompt-only

## Initial Classification

Likely issue: duplicated admin UI patterns.
Potential strategy: extract AdminTable a AdminActions components.

## Clarification

No blocking clarification needed.

## Generated Execution Prompt

Analyze admin interface patterns v `/admin/users` a `/admin/organizations`.

Inspect:
- lib/prismatic_web/live/admin/users_live.ex
- lib/prismatic_web/live/admin/organizations_live.ex
- admin template patterns
- table rendering logic
- pagination implementations  
- action button patterns
- filter/search components
- tests for admin functionality

Compare:
- table column definitions
- action button layouts
- pagination controls
- search/filter UI
- bulk action patterns
- permission checks
- loading states

Implement:
1. Extract AdminTable component s configurable columns
2. Create AdminActions component pro bulk operations
3. Unify pagination patterns
4. Standardize search/filter UI
5. Add admin component tests
6. Run validation:
   - mix test test/prismatic_web/live/admin/
   - mix compile --warnings-as-errors
   - mix format --check-formatted

Extract components only where reuse provides clear value.
Return component API, migration steps, test coverage.
```

---

## 🔧 Integration Examples

### Integration s `/fix` Command

```bash
# Discover route inconsistency during bug fix
/fix "dashboard metrics loading incorrectly"

# Route Alignment Protocol automatically triggered pokud fix reveals pattern drift
# Generates RouteAlignmentSpec pro related routes
# Provides unified solution across affected routes
```

### Integration s `/refactor` Command  

```bash
# Refactor triggers route alignment check
/refactor "extract shared dashboard components"

# Route Alignment Protocol:
# 1. Analyzes ALL dashboard routes
# 2. Identifies common patterns
# 3. Generates extraction plan
# 4. Validates against existing patterns
```

### Workflow s `/route-test` Command

```bash
# Route testing integration
/route-test --align-with /reference/route

# Automated flow:
# 1. Run tests na target route
# 2. Compare patterns s reference route  
# 3. Generate alignment recommendations
# 4. Run tests na aligned implementation
```

### GitLab CI/CD Pipeline Integration

```yaml
# .gitlab-ci.yml
route_alignment_check:
  stage: quality
  script:
    - mix route_alignment.check --strict
    - mix route_alignment.validate_patterns
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
    - changes:
      - "lib/**/*_live.ex"
      - "lib/**/*_controller.ex"
      - "lib/*/router.ex"
```

---

## 🎮 Development Workflow Patterns

### Pattern 1: New Feature Development

```bash
# 1. Create new route
mix phx.gen.live Companies Company companies name:string

# 2. Check against existing patterns
mix route_alignment.suggest --target /companies --domain-match

# 3. Apply alignment recommendations  
mix route_alignment.apply --spec alignment_spec.md

# 4. Validate alignment
mix route_alignment.validate
```

### Pattern 2: Legacy Route Modernization

```bash
# 1. Identify legacy patterns
mix route_alignment.audit --legacy-patterns

# 2. Generate modernization plan
mix route_alignment.modernize --target /legacy/route --reference /modern/route

# 3. Incremental migration
mix route_alignment.migrate --phase 1
mix test
mix route_alignment.migrate --phase 2
```

### Pattern 3: Team Collaboration

```bash
# Team member A creates alignment spec
mix route_alignment.spec --target /new/feature --reference /existing/pattern

# Team member B validates a implements
mix route_alignment.validate --spec team_member_a_spec.md
mix route_alignment.implement --spec team_member_a_spec.md
```

---

## 📊 Quality Assurance Examples

### Example Execution: Security Dashboard Alignment

**Input Routes**:
- Target: `/dashboard/security` (new)  
- Reference: `/dashboard/compliance` (established pattern)

**Analysis Results**:
```elixir
# Component drift detected:
%{
  mount_patterns: :aligned,
  loading_states: :drift_detected,  # Different loading indicators
  metrics_layout: :drift_detected,  # Different card structures  
  navigation: :aligned,
  error_handling: :drift_detected   # Different error displays
}
```

**Generated Solution**:
```elixir
# Extracted shared components:
# - DashboardMetricsGrid
# - DashboardLoadingState  
# - DashboardErrorBoundary

# Alignment changes:
# - 3 files modified
# - 2 components extracted
# - 15 tests added
# - 0 breaking changes
```

**Validation Results**:
```
✅ mix format --check-formatted
✅ mix compile --warnings-as-errors  
✅ mix test test/prismatic_web/live/dashboard/ (23/23 passed)
✅ mix credo --strict (0 issues)
⚡ Performance: render time 45ms → 32ms (component reuse)
```

### Error Handling Scenarios

#### Scenario: Incompatible Route Patterns

```markdown
## RouteAlignmentSpec

target_route: /api/rest/companies
reference_route: /api/graphql/companies
source_path: apps/prismatic_api  
goal: align error responses
mode: prompt-only

## Initial Classification

❌ INCOMPATIBLE: REST vs GraphQL fundamental paradigm difference.
Recommendation: Extract shared error schemas only, maintain separate controllers.

## Clarification

BLOCKING: REST a GraphQL require different alignment strategies.
Suggest: Create shared ErrorResponse module instead of route alignment.

## Generated Execution Prompt

⚠️  ROUTE PARADIGM MISMATCH DETECTED

Instead of route alignment, consider:
1. Extract shared error schema module
2. Unify error codes a messages  
3. Maintain separate controller patterns
4. Create cross-paradigm error mapping

Proceed with shared error infrastructure instead of route alignment? [y/N]
```

#### Edge Case: Circular Dependencies

```markdown
## RouteAlignmentSpec  

target_route: /companies/:id/users
reference_route: /users/:id/companies
source_path: apps/prismatic_web
goal: align nested resource patterns

## Initial Classification

⚠️  CIRCULAR DEPENDENCY DETECTED

Routes reference each other. Alignment requires careful dependency management.

## Clarification

BLOCKING: Circular pattern may create infinite alignment loops.
Strategy: Extract shared nested resource component, align independently.

## Resolution

1. Extract NestedResourceView component
2. Align both routes to use shared component  
3. Break dependency cycle through shared abstraction
```

---

## 📈 Performance Expectations

### Alignment Analysis Performance

```
Route Analysis Benchmarks (Prismatic Platform):
┌─────────────────────┬──────────────┬──────────────┐
│ Route Complexity    │ Analysis Time│ Memory Usage │
├─────────────────────┼──────────────┼──────────────┤
│ Simple (1-2 files)  │ 150ms       │ 12MB         │
│ Medium (3-8 files)  │ 450ms       │ 28MB         │  
│ Complex (9+ files)  │ 1.2s        │ 45MB         │
│ Admin suite (25)    │ 3.1s        │ 78MB         │
└─────────────────────┴──────────────┴──────────────┘

Performance targets:
✅ Analysis: <5s per route pair
✅ Memory: <100MB per analysis
✅ Validation: <2s per alignment spec
```

### Implementation Performance Impact

```elixir
# Before alignment (duplicated patterns):
Dashboard.Security.render() -> 67ms avg
Dashboard.Compliance.render() -> 71ms avg  
Memory: 2.3MB per mount

# After alignment (shared components):
Dashboard.Security.render() -> 43ms avg (-36%)
Dashboard.Compliance.render() -> 41ms avg (-42%)
Memory: 1.7MB per mount (-26% reduction)

# Component reuse performance gain:
Initial render: +15ms (component compilation)
Subsequent renders: -20ms avg (optimized path)
```

---

## 📚 Documentation Patterns

### Usage Patterns Documentation

```markdown
# Route Alignment — Common Usage Patterns

## Pattern: Dashboard Suite Alignment
**When**: Multiple dashboards with similar layouts
**Target**: Extract shared DashboardShell + MetricCards
**Validation**: Ensure consistent navigation a loading states

## Pattern: CRUD Resource Alignment  
**When**: Similar resource management pages
**Target**: Extract ResourceTable + ResourceActions
**Validation**: Consistent pagination, filtering, sorting

## Pattern: API Version Migration
**When**: Maintaining backwards compatibility across API versions
**Target**: Shared serialization logic, aligned schemas
**Validation**: Contract tests, OpenAPI validation

## Pattern: Admin Interface Unification
**When**: Admin pages share table/form patterns
**Target**: AdminTable, AdminForm, AdminActions components  
**Validation**: Permission checks, bulk operations
```

### Troubleshooting Guide

```markdown
# Route Alignment — Troubleshooting

## Issue: "Incompatible route patterns"
**Cause**: Routes use fundamentally different paradigms
**Solution**: Extract shared utilities instead of alignment
**Example**: REST vs GraphQL, LiveView vs Controller

## Issue: "Circular dependency detected"  
**Cause**: Routes reference each other creating alignment loops
**Solution**: Extract shared component, break dependency cycle
**Example**: /companies/:id/users ↔ /users/:id/companies

## Issue: "Performance degradation after alignment"
**Cause**: Over-abstraction, unnecessary component layers
**Solution**: Profile render pipeline, simplify extractions
**Tools**: mix profile.fprof, :observer.start()

## Issue: "Test failures in aligned routes"
**Cause**: Shared components change test setup requirements  
**Solution**: Update test fixtures, add component tests
**Pattern**: Test shared components independently
```

### Best Practices Recommendations

```markdown
# Route Alignment — Best Practices

## 🎯 Strategic Alignment
✅ Align routes that serve similar user flows
✅ Extract components when 3+ routes share patterns
✅ Prioritize user-facing consistency over code deduplication
❌ Don't align fundamentally different paradigms
❌ Avoid alignment that increases cognitive load

## 🔧 Technical Implementation  
✅ Start with smallest viable alignment
✅ Validate alignment with real user scenarios
✅ Maintain backwards compatibility během migration
❌ Don't create generic components without concrete reuse
❌ Avoid deep component hierarchies pro alignment

## 🧪 Testing Strategy
✅ Test shared components independently  
✅ Add integration tests pro aligned routes
✅ Validate performance before/after alignment
✅ Test error scenarios in aligned patterns
❌ Don't rely solely na existing route tests
```

### Team Training Materials

```markdown  
# Route Alignment — Team Training

## Workshop 1: Pattern Recognition (2 hours)
- Identify alignable patterns v existing codebase
- Practice writing RouteAlignmentSpecs  
- Hands-on alignment exercise

## Workshop 2: Implementation Techniques (3 hours)  
- Component extraction strategies
- Performance optimization patterns
- Testing aligned routes

## Workshop 3: Troubleshooting (1 hour)
- Common alignment pitfalls
- Debugging misaligned patterns
- Recovery strategies

## Certification: Route Alignment Practitioner
- Complete 3 supervised alignments
- Demonstrate troubleshooting skills
- Pass pattern recognition assessment
```

---

## 🎯 Success Metrics

### Measurable Outcomes

```
Route Alignment Success Metrics:

📊 Code Quality:
- Duplication reduction: target 40%+
- Component reuse: target 60%+ 
- Test coverage maintenance: 90%+

⚡ Performance:  
- Render time improvement: target 20%+
- Bundle size reduction: target 15%+
- Memory usage optimization: target 25%+

👥 Developer Experience:
- Feature development speed: +30%
- Bug reproduction across similar routes: +50%  
- New team member onboarding: +40%

🔧 Platform Health:
- Route consistency score: target 85%+
- Pattern compliance: 95%+
- Regression test coverage: 100%
```

---

**This document provides comprehensive examples a integration scenarios pro Route Alignment Protocol, enabling effective adoption across development teams a ensuring consistent platform evolution.**