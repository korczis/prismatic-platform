
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/route-align`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# AIAD Command Specification: route-align

```yaml
command-spec:
  id: "route-align"
  name: "Route Alignment Orchestrator"
  version: "1.0.0"
  created: "2026-05-28"
  category: "developer_experience"
  classification: "ROUTE_TOPOLOGY_ALIGNMENT"
  authority_level: "COORDINATOR"
  status: "ACTIVE"
  
  aliases:
    - "route-fix"
    - "route-harmonize"
    - "route-sync"
    - "route-normalize"
  
  agent: "route-alignment-orchestrator"
  domain: "developer_experience"
  scope: "multi_app"
  
  priority: "P1"
  complexity: "MEDIUM"
  estimated_duration: "5-15m"
  
  output_types:
    - "route_topology_map"
    - "inconsistency_matrix"
    - "architecture_options"
    - "generated_execution_prompt"
    - "validation_plan"
    - "test_coverage_report"
  
  dependencies:
    mix_tasks:
      - "phx.routes"
      - "test"
    tools:
      - "grep"
      - "find"
    policies:
      - "TACH"
      - "ZERO"
      - "PERF"
      - "FLLM"
```

## Synopsis

Automated route topology alignment for Phoenix applications with intelligent inconsistency detection, architecture option generation, and comprehensive validation planning.

## Description

The `/route-align` command provides systematic route topology harmonization across Phoenix applications. It analyzes route definitions, identifies inconsistencies, proposes architecture-compliant solutions, and generates validated execution plans with comprehensive test coverage.

**Core Capabilities:**
- Route topology discovery and mapping
- Cross-route inconsistency detection and classification
- Architecture option generation with trade-off analysis
- Automated execution prompt generation with safety guardrails
- Test coverage planning and validation strategy
- AIAD doctrine compliance verification

## Syntax

```bash
/route-align <route> [OPTIONS]

# Examples:
/route-align /api/v1/health --source apps/prismatic_api
/route-align /hub/perimeter --against /hub/academy --goal "harmonize layout patterns"
/route-align /admin/dashboard --mode prompt-only --risk medium
/route-align /osint/search --source apps/prismatic_osint --mode execute
```

## Arguments

### Required
- `<route>` — Target route path to align (e.g., `/api/v1/health`, `/hub/perimeter`)

### Optional Flags
- `--source <path>` — Specific app/module context (default: auto-detect from route)
- `--against <route>` — Reference route for comparison (default: infer sibling routes)
- `--goal <text>` — Alignment objective description
- `--mode <mode>` — Execution mode (default: `plan`)
  - `prompt-only` — Generate execution prompt only
  - `plan` — Full analysis + execution plan (no changes)
  - `execute` — Analysis + plan + automated execution
- `--risk <level>` — Risk tolerance (default: `low`)
  - `low` — Conservative changes, extensive validation
  - `medium` — Balanced approach, moderate validation
  - `high` — Aggressive changes, minimal validation
- `--format <format>` — Output format: `markdown` (default), `json`, `yaml`
- `--dry-run` — Show what would be changed without executing
- `--skip-tests` — Skip test generation (not recommended)

## Workflow Phases

### Phase 1: Intent Normalization
1. Parse command arguments and flags
2. Validate route format and existence
3. Resolve source context (app detection)
4. Normalize alignment goals into RouteAlignmentSpec
5. Validate permissions and risk level

### Phase 2: Context Resolution
1. Auto-detect source application from route path
2. Scan for existing route definitions
3. Identify controller, live view, and template associations
4. Map authentication and authorization requirements
5. Document current implementation patterns

### Phase 3: Topology Discovery
1. Extract complete route topology using `mix phx.routes`
2. Analyze route hierarchy and nesting patterns
3. Identify layout assignments and live session boundaries
4. Map plug pipelines and middleware chains
5. Document authentication gates and permission scopes

### Phase 4: Reference Analysis
1. Auto-select reference route if not specified
2. Compare route structures and patterns
3. Identify layout, authentication, and pipeline inconsistencies
4. Analyze parameter patterns and naming conventions
5. Document functional and non-functional differences

### Phase 5: Inconsistency Classification
1. Categorize detected inconsistencies by type:
   - **LAYOUT** — Different layout assignments for similar routes
   - **AUTH** — Inconsistent authentication/authorization patterns
   - **PIPELINE** — Different plug pipeline configurations
   - **NAMING** — Route path or parameter naming inconsistencies
   - **STRUCTURE** — Route hierarchy or nesting misalignments
   - **PERFORMANCE** — Different optimization or caching strategies
2. Assign severity levels (CRITICAL, HIGH, MEDIUM, LOW)
3. Estimate impact and effort for each inconsistency

### Phase 6: Clarification Gate
1. Check for ambiguous requirements or missing context
2. Identify architectural decisions requiring human input
3. Generate clarification questions if needed
4. Proceed only with clear, unambiguous specifications

### Phase 7: Architecture Options
1. Generate 2-4 alignment approaches with trade-offs:
   - **MINIMAL** — Conservative fixes, preserve existing patterns
   - **STANDARD** — Align to established platform conventions
   - **OPTIMAL** — Full architectural alignment with best practices
   - **CUSTOM** — User-specific requirements accommodation
2. Document pros/cons, effort estimates, and risk levels
3. Recommend preferred approach based on risk tolerance

### Phase 8: Execution Planning
1. Generate step-by-step implementation plan
2. Identify files requiring modification
3. Plan test coverage and validation steps
4. Document rollback procedures and safety checks
5. Estimate execution time and resource requirements

### Phase 9: Test Strategy
1. Identify existing tests requiring updates
2. Plan new test coverage for changed functionality
3. Generate integration test scenarios
4. Document validation checkpoints and acceptance criteria
5. Plan performance and regression testing

### Phase 10: Report Generation
1. Create comprehensive alignment report
2. Store in `.aiad/reports/route-align/YYYY-MM-DD-{slug}.md`
3. Include topology maps, inconsistency matrices, and execution plans
4. Generate follow-up monitoring and validation tasks

## Quality Gates

### Pre-Execution Validation
- ✅ Route topology fully resolved or uncertainty explicitly documented
- ✅ Source context identified and validated
- ✅ Reference route selection justified
- ✅ Risk assessment completed and approved
- ✅ Execution permissions verified

### Implementation Standards
- ✅ No implementation without comprehensive test plan
- ✅ No abstraction without concrete reuse evidence
- ✅ Every proposed change includes affected file list
- ✅ Every prompt includes assumptions, constraints, and rollback procedures
- ✅ All validation commands specified and tested

### Output Quality
- ✅ Architecture options include effort estimates and trade-offs
- ✅ Execution plan includes safety checkpoints
- ✅ Test coverage plan addresses regression risks
- ✅ Report includes actionable next steps
- ✅ All assumptions and limitations documented

### AIAD Doctrine Compliance
- ✅ **ZERO** — Error handling patterns aligned
- ✅ **TACH** — Test coverage planned for all changes
- ✅ **PERF** — Performance impact assessed
- ✅ **FLLM** — Flowbite compliance maintained for UI routes
- ✅ **SEAL** — Security implications evaluated
- ✅ **HYGIENE** — Code quality standards enforced

## Output Structure

### Route Topology Map
```yaml
route_analysis:
  target_route: "/hub/perimeter"
  source_app: "prismatic_web"
  controller: "PrismaticWeb.PerimeterController"
  live_view: "PrismaticWeb.PerimeterLive.Index"
  layout: "{PrismaticWeb.Layouts, :hub}"
  live_session: ":hub"
  pipeline: ":browser, :secure_authenticated_browser"
  authentication: "required"
```

### Inconsistency Matrix
```yaml
inconsistencies:
  - type: "LAYOUT"
    severity: "HIGH"
    description: "Uses :hub layout while sibling routes use :dashboard"
    affected_files: ["lib/prismatic_web/live/perimeter_live/index.ex"]
    effort_estimate: "15min"
    
  - type: "AUTH"
    severity: "MEDIUM"
    description: "Uses secure_authenticated_browser, siblings use standard_authenticated_browser"
    affected_files: ["lib/prismatic_web/router.ex"]
    effort_estimate: "5min"
```

### Architecture Options
```yaml
options:
  minimal:
    description: "Fix critical layout inconsistency only"
    effort: "15min"
    risk: "LOW"
    changes: 1
    
  standard:
    description: "Align to established hub conventions"
    effort: "30min"
    risk: "LOW"
    changes: 3
    
  optimal:
    description: "Full architectural alignment with performance optimization"
    effort: "2h"
    risk: "MEDIUM"
    changes: 8
```

### Generated Execution Prompt
The command generates a detailed execution prompt including:
- Specific file modifications required
- Test updates and new test scenarios
- Validation commands to run
- Rollback procedures
- Performance verification steps
- Doctrine compliance checks

## Error Handling

### Common Error Scenarios
- **Route not found** — Route path doesn't exist in any application
- **Ambiguous source** — Route exists in multiple applications
- **Missing permissions** — Insufficient access for proposed changes
- **Conflicting requirements** — User goals conflict with platform standards
- **Missing reference** — No suitable reference route found for comparison

### Recovery Procedures
- Detailed error messages with suggested corrections
- Alternative route suggestions for typos
- Guidance for resolving permission issues
- Escalation paths for architectural conflicts

## Integration Points

### Mix Tasks
- `mix phx.routes` — Route topology discovery
- `mix test` — Test validation
- `mix format` — Code formatting
- `mix credo` — Code quality validation

### AIAD Ecosystem
- **Agent coordination** — Routes to specialized agents for complex changes
- **Quality gates** — Integrates with platform quality enforcement
- **Report storage** — Standardized report format in `.aiad/reports/`
- **Follow-up tracking** — Integration with issue generation pipeline

## Security Considerations

- **Route exposure** — Validates that alignment doesn't expose sensitive routes
- **Authentication changes** — Ensures security requirements aren't weakened
- **Permission escalation** — Prevents accidental privilege elevation
- **Data access patterns** — Maintains data isolation boundaries

## Performance Impact

- **Analysis time** — 30s-2min depending on application size
- **Execution time** — Varies by selected architecture option (5min-2h)
- **Runtime impact** — No impact on running applications during analysis
- **Memory usage** — Minimal, uses streaming analysis where possible

## Related Commands

- `/fix` — Bug resolution with regression prevention
- `/optimize` — Performance optimization
- `/architect` — Strategic architecture decisions
- `/review` — Code review and quality validation
- `/test` — Test generation and validation

## Examples

### Basic Route Alignment
```bash
/route-align /hub/academy
# Auto-detects inconsistencies with other /hub/* routes
# Generates plan to align layout, authentication, and naming patterns
```

### Specific Source Context
```bash
/route-align /api/v1/health --source apps/prismatic_api --goal "align with other health endpoints"
# Focuses on prismatic_api app specifically
# Compares against other health check endpoints
```

### Cross-Route Comparison
```bash
/route-align /admin/users --against /admin/dashboard --mode plan
# Compares admin user management with dashboard patterns
# Generates detailed plan without execution
```

### Execution Mode
```bash
/route-align /osint/search --mode execute --risk medium
# Full analysis, planning, and automated execution
# Medium risk tolerance allows more aggressive changes
```

## Best Practices

1. **Start with prompt-only mode** for complex alignments
2. **Use low risk setting** for production-critical routes
3. **Specify clear goals** for better architecture option generation
4. **Review test plans** before executing in medium/high risk modes
5. **Run validation commands** after any route changes
6. **Document architectural decisions** in follow-up commits

---

**Version**: 1.0.0  
**Created**: 2026-05-28  
**Authority**: COORDINATOR  
**Domain**: developer_experience  
**Agent**: route-alignment-orchestrator