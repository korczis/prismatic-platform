---
name: route-align
description: Route-driven architecture intake, consistency analysis, and execution prompt synthesis
argument-hint: "[ROUTE] [--source PATH] [--against ROUTE] [--goal TEXT]"
allowed-tools: Agent, Read, Grep, Glob, Bash, Write
version: 1.0.0
category: developer-experience
classification: ROUTE_TOPOLOGY_ALIGNMENT
operational-authority: Multi-Agent Route Architecture Coordination
mission-type: Route consistency, modularization, abstraction decision, prompt generation
auto-routing: route_testing_specialist + phoenix_liveview + refactor + architecture + qa
output: ROUTE TOPOLOGY MAP + INCONSISTENCY MATRIX + EXECUTION PROMPT + VALIDATION PLAN
requires-user-input: true
interactive: true
estimated-duration: 5-30 minutes
success-metrics: Prompt generated with file scope, assumptions, test plan, validation commands
quality-gates: topology discovery, evidence-backed architecture decision, regression test plan
---

# Route Alignment Skill

> **Operační mandát**: Multi-agent route architecture coordination s comprehensive topology discovery, consistency analysis, a execution prompt synthesis pro Phoenix/LiveView applications.

## Funkce

Route-driven architecture intake který:
1. **Rozpozná route intent** a resolves source paths z Phoenix router patterns
2. **Mapuje topologii** - controller/LiveView/template/component/test dependencies  
3. **Analyzuje konzistenci** - porovnává s reference routes či best practices
4. **Syntetizuje execution prompt** - detailed implementation guidance s validation commands
5. **Generuje rollback plan** - safe fallback strategy

## Usage Patterns

### Basic Route Analysis
```bash
/route-align /admin/dashboard
/route-align /api/v1/users/:id
/route-align /hub/perimeter/reports
```

### Comparative Analysis  
```bash
/route-align /admin/new-feature --against /admin/existing-feature
/route-align /api/v2/endpoint --against /api/v1/endpoint
```

### Source Path Discovery
```bash
/route-align /custom/route --source "apps/my_app/lib/my_app_web"
/route-align /feature --source "."
```

### Goal-Directed Planning
```bash
/route-align /admin/analytics --goal "Add real-time charts with LiveView"
/route-align /api/webhooks --goal "Implement secure webhook handling"
```

### Implementation Mode
```bash
/route-align /feature/endpoint --execute
```

## Operational Workflow

### Phase 1: Route Intent Resolution
- Parse route pattern (path segments, params, wildcards)
- Discover router configuration (`*_web/router.ex`)
- Identify target scope (controller vs LiveView vs API)
- Resolve source path context

### Phase 2: Topology Discovery  
- Map route → controller/LiveView → view/template → components
- Discover test files (controller_test, live_test, feature tests)
- Identify schema/context dependencies
- Catalog static assets (CSS, JS, images)

### Phase 3: Consistency Analysis
- Compare against reference route (if provided)
- Validate naming conventions (PascalCase controllers, snake_case files)
- Check authentication/authorization patterns
- Verify test coverage patterns

### Phase 4: Execution Prompt Synthesis
- Generate detailed implementation steps
- Include file scope and modification points
- Specify test requirements and validation commands
- Provide rollback strategy

### Phase 5: Validation Planning
- Pre-flight checks (compile, format, credo)
- Test execution strategy (unit → integration → e2e)
- Quality gate verification commands
- Performance impact assessment

## Architecture Integration

### Compositional Design
```bash
# Chains with existing skills
/route-align /feature → /architect "design decisions" → /code "implement"
/route-align /api/endpoint → /fix "security issues" → /test "coverage"
/route-align /admin/page → /refactor "extract components" → /optimize "performance"
```

### Agent Coordination
- **route_testing_specialist**: Test strategy and validation  
- **phoenix_liveview**: LiveView-specific patterns and best practices
- **refactor**: Code organization and extraction decisions
- **architecture**: High-level design decisions and patterns
- **qa**: Quality assurance and regression testing

### Phoenix Pattern Support
- **Controller routes**: RESTful actions, JSON API, file uploads
- **LiveView routes**: Real-time pages, components, form handling  
- **Plugs**: Authentication, authorization, rate limiting
- **APIs**: OpenAPI specs, versioning, documentation
- **Static routes**: Asset serving, CDN integration

## Error Handling & Degradation

### Route Not Found
- Search for similar routes in codebase
- Suggest closest matches with diff analysis
- Provide scaffold generation guidance

### Ambiguous Source Path  
- List multiple app candidates with route counts
- Ask for disambiguation with context
- Default to most likely app based on route pattern

### Missing Reference Route
- Suggest similar routes for comparison
- Use Phoenix conventions as baseline
- Provide generic best practices template

### Complex Topology
- Break down into manageable chunks
- Prioritize critical path dependencies
- Provide incremental implementation strategy

## Output Formats

### Route Topology Map
```
Route: /admin/dashboard
├── Router: PrismaticWeb.AdminRouter (line 45)
├── Controller: PrismaticWeb.Admin.DashboardController
│   ├── Actions: index, show, create, update, delete
│   └── Tests: test/prismatic_web/controllers/admin/dashboard_controller_test.exs
├── Views: PrismaticWeb.Admin.DashboardView
├── Templates: lib/prismatic_web/templates/admin/dashboard/
│   ├── index.html.heex
│   ├── show.html.heex
│   └── form.html.heex  
├── Components: 
│   ├── DashboardCard (lib/prismatic_web/components/dashboard_card.ex)
│   └── MetricWidget (lib/prismatic_web/components/metric_widget.ex)
└── Assets:
    ├── CSS: assets/css/admin_dashboard.css
    └── JS: assets/js/dashboard_charts.js
```

### Inconsistency Matrix
```
Aspect                  | Current State | Reference State | Action Required
------------------------|---------------|------------------|----------------
Naming Convention      | ✅ Correct    | snake_case      | None
Authentication         | ❌ Missing    | :authenticate   | Add plug
Test Coverage          | ⚠️ Partial    | 100% actions    | Add show/delete tests
Error Handling         | ❌ Missing    | with_case       | Add error templates
Documentation          | ❌ Missing    | @moduledoc      | Add module docs
```

### Execution Prompt
```markdown
## Implementation Plan for /admin/dashboard

### Prerequisites
- [ ] Router entry exists: `get "/admin/dashboard", DashboardController, :index`
- [ ] Authentication plug configured
- [ ] Database schema ready (Dashboard context)

### File Modifications Required
1. **lib/prismatic_web/controllers/admin/dashboard_controller.ex**
   - Add index/2 action with dashboard metrics
   - Add authentication plug
   - Add error handling with proper status codes

2. **lib/prismatic_web/templates/admin/dashboard/index.html.heex**  
   - Create responsive grid layout
   - Integrate DashboardCard components
   - Add LiveView mount for real-time updates

3. **test/prismatic_web/controllers/admin/dashboard_controller_test.exs**
   - Test authenticated access
   - Test authorization (admin role required)
   - Test metrics data formatting

### Validation Commands
```bash
# Pre-flight checks
mix compile --warnings-as-errors
mix format --check-formatted  
mix credo --strict

# Test execution
mix test test/prismatic_web/controllers/admin/dashboard_controller_test.exs
mix test --cover

# Integration verification
just playwright-test admin-dashboard
curl -H "Authorization: Bearer $TOKEN" localhost:4000/admin/dashboard

# Performance check
mix profile.fprof -e "MyApp.load_dashboard_metrics()"
```

### Rollback Plan
```bash
# Safe rollback strategy
git stash push -m "route-align-/admin/dashboard-$(date +%s)"
git checkout HEAD~1 -- lib/prismatic_web/controllers/admin/
mix test # verify stability
git stash pop # when ready to retry
```
```

## Quality Gates

### Topology Discovery (Phase 2)
- ✅ Complete file mapping with 95%+ coverage
- ✅ Dependency graph resolution
- ✅ Test file association verified

### Evidence-Backed Architecture (Phase 3)  
- ✅ Reference pattern analysis documented
- ✅ Deviation rationale provided
- ✅ Best practice compliance verified

### Regression Test Plan (Phase 4)
- ✅ Pre-flight validation commands specified
- ✅ Test strategy covers unit + integration + e2e
- ✅ Rollback procedure documented and tested

## Integration Examples

### With /fix skill
```bash
/route-align /api/webhooks --goal "Security hardening"
# Generates prompt for /fix skill with specific security requirements
```

### With /architect skill  
```bash
/route-align /admin/reports --against /admin/dashboard
# Provides architecture analysis for /architect skill decision making
```

### With /test skill
```bash  
/route-align /feature/upload --goal "Comprehensive test coverage"
# Generates test requirements for /test skill implementation
```

## Performance Characteristics

- **Route topology discovery**: ~2-5 seconds for typical Phoenix app
- **File pattern matching**: Utilizes ripgrep for fast text search
- **Dependency resolution**: Cached AST parsing where possible
- **Memory usage**: Minimal - streams file processing

## Limitations & Considerations

### Current Limitations
- Requires Phoenix/LiveView codebase (no generic web framework support)
- AST analysis limited to Elixir syntax (no JavaScript dependency tracking)
- Template analysis basic (no complex component prop tracking)

### Future Enhancements  
- JavaScript/TypeScript dependency tracking
- Component prop flow analysis
- Database migration recommendations
- Asset optimization suggestions

## Success Metrics

### Objective Measures
- **Prompt Quality**: Generated prompts lead to successful implementation in >90% cases
- **Topology Accuracy**: Route mapping completeness >95% for typical Phoenix apps
- **Time to Implementation**: Reduces route implementation planning from 30min → 5min
- **Regression Prevention**: Validation commands catch >95% of breaking changes

### Qualitative Measures  
- Developer satisfaction with generated implementation guidance
- Reduction in implementation iterations required
- Consistency improvement across similar routes
- Knowledge transfer effectiveness for new team members

---

**Classification**: ROUTE_TOPOLOGY_ALIGNMENT  
**Authority Level**: Multi-Agent Coordination  
**Integration**: Compositional with /fix, /architect, /refactor, /analyze, /test skills
**Pattern Support**: Phoenix Controllers, LiveView, Plugs, APIs, Static Routes
**Quality Assurance**: Evidence-backed decisions, comprehensive validation, safe rollbacks