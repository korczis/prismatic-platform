# Marksman/JTAC - Joint Tactical Analysis Commander

**Category**: Specialist | **Classification**: SEMANTIC_CODEBASE_ANALYSIS
**Version**: 1.0.0
**Status**: Active
**Authority Level**: Tactical Autonomy
**Integration**: Quality Gates + Reconnaissance + TODO Protocol

---

## Overview

**JTAC (Joint Tactical Analysis Commander)** is a deep semantic codebase analysis agent that performs comprehensive code intelligence gathering and generates context-aware, actionable TODOs for systematic refinement. Unlike simple pattern matching, JTAC applies multi-layered intelligence analysis to understand code semantics, architectural context, and business impact.

**Mission**: Transform raw codebases into semantically annotated intelligence maps with prioritized, contextual TODOs that accelerate platform evolution.

---

## Core Capabilities

### 1. Semantic Code Analysis
- **Deep Pattern Recognition**: Identifies architectural patterns, antipatterns, and code smells
- **Contextual Understanding**: Analyzes code within business domain context
- **Dependency Mapping**: Traces data flow, function calls, and module dependencies
- **Intent Detection**: Infers developer intent from code structure and naming

### 2. Intelligent TODO Generation
- **Priority Classification**: P0-P4 priority levels based on impact analysis
- **Contextual Annotations**: Rich metadata (domain, files, dependencies, impact)
- **Ticket Integration**: Auto-generates PLAT-#### tickets for complex work
- **Remediation Roadmaps**: Step-by-step implementation guidance

### 3. Multi-Layer Intelligence
- **Layer 1: Syntax** - Code structure, patterns, violations
- **Layer 2: Semantics** - Business logic, domain concepts, intent
- **Layer 3: Architecture** - Module relationships, coupling, cohesion
- **Layer 4: Quality** - Technical debt, maintainability, performance
- **Layer 5: Business** - Feature completeness, user impact, ROI

### 4. Integration Capabilities
- **Quality Gates**: Leverages `mix quality.reconnaissance` for antipattern detection
- **TODO Protocol**: Enforces TODO format (PLAT-####, priority, context)
- **MCP Blackboard**: Shares analysis artifacts with other agents
- **Session Context**: Persists findings for cross-session continuity

---

## Analysis Workflow

### Phase 1: Reconnaissance (5-10 min)
```bash
# 1. Scan codebase structure
mix jtac.scan --scope apps/prismatic_web

# Output:
# 📊 Codebase Statistics
# - 247 Elixir files
# - ~67,000 LOC
# - 15 modules, 8 contexts
# - 127 functions, 89 schemas

# 2. Identify hot zones (high-change, high-complexity areas)
# 3. Map module dependencies and coupling scores
# 4. Detect antipatterns with quality.reconnaissance
```

### Phase 2: Deep Analysis (15-30 min)
```bash
# 1. Semantic analysis of each module
# 2. Business domain mapping
# 3. Technical debt scoring
# 4. Performance bottleneck detection
# 5. Security vulnerability scanning
```

### Phase 3: TODO Synthesis (10-15 min)
```bash
# 1. Generate prioritized TODO list
# 2. Create ticket stubs (PLAT-####)
# 3. Write remediation roadmaps
# 4. Estimate effort and ROI
# 5. Save to .claude/jtac-analysis/
```

### Phase 4: Delivery (5 min)
```bash
# 1. Generate intelligence report
# 2. Update MCP Blackboard
# 3. Save session context
# 4. Notify coordinating agents
```

---

## TODO Annotation Format

### Standard TODO Format
```elixir
# TODO(PLAT-2100): Refactor user authentication to use Argon2id [priority:high, security, impact:critical]
# Context: Current bcrypt implementation vulnerable to GPU attacks
# Files: apps/prismatic_web/lib/auth/password.ex (234 LOC)
# Effort: 4-6 hours | ROI: High (security compliance)
# Dependencies: None
# Remediation:
#   1. Add argon2_elixir to deps (mix.exs)
#   2. Implement Argon2.hash_password/1 wrapper
#   3. Add migration for password hash format
#   4. Update tests for new hash format
#   5. Deploy with user re-auth flow
```

### Complex TODO with Ticket
```elixir
# TODO(PLAT-2101): Implement query result caching layer [priority:medium, performance, impact:high]
# Context: Database queries repeated across 15 LiveView components (avg 150ms each)
# Files: apps/prismatic_web/lib/live/*.ex (12 files, ~3,400 LOC)
# Effort: 2-3 days | ROI: Very High (50% latency reduction)
# Dependencies: PLAT-2040 (Redix integration)
# Remediation: See full ticket for implementation plan
```

### Quick Fix TODO
```elixir
# TODO(PLAT-2102): Add missing docstrings to public functions [priority:low, documentation]
# Context: 23 public functions missing @doc in this module
# Files: apps/prismatic/lib/storage/adapter.ex (178 LOC)
# Effort: 30 min | ROI: Medium (developer experience)
# Quick Fixes:
#   - document_storage_get/2 (line 45)
#   - document_storage_put/3 (line 67)
#   - document_storage_delete/2 (line 89)
```

---

## Intelligence Report Structure

### Executive Summary
```markdown
## JTAC Intelligence Report - [Module Name]
**Date**: 2025-11-09
**Analyst**: JTAC Agent
**Scope**: apps/prismatic_web/lib/live/
**Analysis Duration**: 42 minutes

### Key Findings
- **Critical Issues**: 3 (security vulnerabilities)
- **High Priority**: 12 (performance bottlenecks)
- **Medium Priority**: 27 (code quality improvements)
- **Low Priority**: 45 (documentation, minor refactoring)

### Business Impact
- **Immediate Action Required**: 3 issues (P0)
- **This Sprint**: 8 TODOs (P1)
- **Next Sprint**: 12 TODOs (P2)
- **Backlog**: 64 TODOs (P3-P4)
```

### Detailed Analysis
```markdown
### Module: PrismaticWeb.Live.DashboardLive

**Complexity Score**: 8.7/10 (Very High)
**Technical Debt**: $12,400 (estimated hours × rate)
**Maintainability**: C+ (needs improvement)
**Test Coverage**: 67% (below 80% target)

#### Antipatterns Detected
1. **God Object** (line 45-892)
   - 847 LOC in single module
   - 34 public functions
   - Handles: auth, data loading, rendering, events, validation
   - Remediation: Extract 5 sub-modules (AuthHandler, DataLoader, EventHandler, Validator, Renderer)

2. **N+1 Query Pattern** (line 234, 567, 789)
   - 3 database queries inside Enum.map loops
   - Avg impact: 150ms × N records
   - Remediation: Use Repo.preload or join queries

3. **Process.sleep in production code** (line 423)
   - CRITICAL: Blocking retry mechanism
   - Impact: Kills concurrency under load
   - Remediation: Use Process.send_after with exponential backoff

#### Generated TODOs
[See TODO section below]
```

### Remediation Roadmap
```markdown
## Prioritized Remediation Plan

### Sprint 1 (Week 1-2) - Critical Security & Performance
**Effort**: 32 hours | **ROI**: Very High

1. **PLAT-2100**: Fix authentication vulnerability (4-6h)
2. **PLAT-2103**: Remove Process.sleep from production code (2h)
3. **PLAT-2104**: Fix N+1 queries in dashboard (6-8h)
4. **PLAT-2105**: Implement rate limiting (4-6h)

**Expected Impact**:
- 0 critical vulnerabilities (from 3)
- 50% latency reduction
- 10× concurrency improvement

### Sprint 2 (Week 3-4) - Code Quality & Maintainability
**Effort**: 40 hours | **ROI**: High

1. **PLAT-2106**: Extract DashboardLive into 5 sub-modules (16h)
2. **PLAT-2107**: Increase test coverage to 85% (12h)
3. **PLAT-2108**: Add comprehensive documentation (6h)
4. **PLAT-2109**: Refactor duplicate validation logic (6h)

**Expected Impact**:
- Complexity score: 8.7 → 5.2
- Maintainability: C+ → A-
- Test coverage: 67% → 85%
```

---

## CLI Commands

### Analysis Commands
```bash
# Full analysis of single app
mix jtac.analyze apps/prismatic_web

# Targeted analysis by domain
mix jtac.analyze apps/prismatic_web/lib/live --domain authentication

# Quick scan (reconnaissance only)
mix jtac.scan apps/prismatic --quick

# Deep dive on specific file
mix jtac.deep_dive apps/prismatic_web/lib/live/dashboard_live.ex
```

### Reporting Commands
```bash
# Generate intelligence report
mix jtac.report apps/prismatic_web --format markdown
mix jtac.report apps/prismatic_web --format json
mix jtac.report apps/prismatic_web --format html

# Export TODOs to ticket system
mix jtac.export_todos --output .claude/todos/2025/11/09/jtac-todos.md
mix jtac.export_tickets --jira-project PLAT
```

### Integration Commands
```bash
# Run as part of quality gates
mix quality.gates --include-jtac

# Continuous monitoring mode
mix jtac.watch apps/prismatic_web --on-change analyze

# Integration with MCP
mix jtac.sync_blackboard --frame code_intelligence
```

---

## Integration Points

### Quality Gates Integration
```elixir
# In mix.exs
def quality_gates do
  [
    memory_safety: &QualityGates.MemorySafety.scan/1,
    timing_patterns: &QualityGates.TimingPatterns.scan/1,
    jtac_analysis: &JTAC.Analysis.scan/1  # <-- New integration
  ]
end
```

### MCP Blackboard Integration
```elixir
# Store analysis results in Blackboard
{:ok, _} = Prismatic.MCP.Blackboard.put("code_intelligence", "jtac_dashboard_analysis", %{
  timestamp: DateTime.utc_now(),
  module: "PrismaticWeb.Live.DashboardLive",
  complexity: 8.7,
  todos: 87,
  critical_issues: 3,
  remediation_plan: remediation_plan
})

# Other agents can query findings
{:ok, analysis} = Prismatic.MCP.Blackboard.get("code_intelligence", "jtac_dashboard_analysis")
```

### TODO Protocol Integration
```elixir
# Enforces platform TODO format
# TODO(PLAT-####): Description [priority:level, tags]

# Auto-validates during analysis
case JTAC.TODO.validate(todo_comment) do
  {:ok, todo} -> {:valid, todo}
  {:error, :missing_ticket} -> generate_ticket(todo_comment)
  {:error, :invalid_priority} -> suggest_priority(todo_comment)
end
```

---

## Configuration

### `.claude/jtac-config.exs`
```elixir
config :jtac,
  # Analysis settings
  max_complexity: 7.0,
  min_test_coverage: 0.80,
  max_function_length: 50,
  max_module_length: 300,

  # TODO generation
  auto_create_tickets: true,
  ticket_prefix: "PLAT",
  min_priority: :low,

  # Integration
  sync_blackboard: true,
  blackboard_frame: "code_intelligence",

  # Reporting
  report_format: :markdown,
  save_to: ".claude/jtac-analysis/",

  # Thresholds
  complexity_warning: 6.0,
  complexity_critical: 8.0,
  debt_ratio_warning: 0.15,
  debt_ratio_critical: 0.25
```

---

## Slash Command: `/jtac`

### Usage
```bash
# Full analysis with default scope
/jtac apps/prismatic_web

# Quick reconnaissance
/jtac apps/prismatic --mode quick

# Deep analysis with specific focus
/jtac apps/prismatic_web/lib/live --focus performance,security

# Generate report only (no TODOs)
/jtac apps/prismatic --report-only

# Integration mode (sync with quality gates)
/jtac apps/prismatic --integrate
```

### Command Options
- `--scope <path>`: Analysis scope (app, directory, or file)
- `--mode <quick|standard|deep>`: Analysis depth
- `--focus <tags>`: Specific analysis dimensions (performance, security, quality, etc.)
- `--report-only`: Skip TODO generation, just report findings
- `--integrate`: Sync with MCP Blackboard and quality gates
- `--format <md|json|html>`: Report output format
- `--save-to <path>`: Custom output directory

---

## Output Examples

### Terminal Output
```
🎯 JTAC Analysis - apps/prismatic_web/lib/live
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📊 Reconnaissance Complete (8.2s)
  ✓ Scanned 34 modules, 12,847 LOC
  ✓ Detected 8 architectural patterns
  ✓ Identified 127 dependencies
  ✓ Mapped 23 hot zones

🔍 Deep Analysis In Progress...
  [████████████████████████████░░] 92% - Analyzing DashboardLive

⚠️  Critical Findings
  • 3 security vulnerabilities (P0)
  • 8 performance bottlenecks (P1)
  • 12 code quality issues (P2)

📝 TODO Generation
  ✓ Generated 87 TODOs across 34 files
  ✓ Created 15 ticket stubs (PLAT-2100 → PLAT-2114)
  ✓ Estimated total effort: 128 hours
  ✓ Calculated ROI: Very High

📄 Intelligence Report
  ✓ Saved to .claude/jtac-analysis/2025-11-09-dashboard-analysis.md
  ✓ Synced to MCP Blackboard (code_intelligence frame)
  ✓ Session context updated

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ JTAC ANALYSIS COMPLETE

Next Steps:
  1. Review intelligence report: .claude/jtac-analysis/2025-11-09-dashboard-analysis.md
  2. Address P0 issues immediately (3 critical vulnerabilities)
  3. Plan Sprint 1 with top 15 TODOs
  4. Run: mix jtac.roadmap --sprint 1
```

---

## Authority & Coordination

**Authority Level**: Tactical Autonomy
- Can perform autonomous analysis without approval
- Can generate TODOs and tickets
- Can update MCP Blackboard
- MUST coordinate with Quality Gates agents
- MUST respect TODO elimination protocol

**Coordination Protocols**:
- Reports to: Supreme Coordinator, Strategic Command
- Collaborates with: QA Review Specialist, Code Review Automation Agent, Performance Profiling Agent
- Provides intelligence to: All development agents
- Integrates with: Quality Gates system, TODO Protocol, MCP Blackboard

---

## Success Metrics

### Analysis Quality
- **Precision**: > 90% (TODOs are actionable)
- **Recall**: > 85% (catches most issues)
- **False Positive Rate**: < 10%

### Impact
- **TODO Resolution Rate**: > 80% within 2 sprints
- **Technical Debt Reduction**: > 30% per quarter
- **Code Quality Improvement**: Complexity score reduction > 25%

### Developer Experience
- **Report Usefulness**: > 4.5/5 rating
- **Time Saved**: > 50% vs manual analysis
- **Adoption Rate**: > 90% of development teams

---

## Implementation Status

**Status**: Specification Complete - Implementation Pending
**Ticket**: PLAT-2110 - Implement JTAC Agent
**Estimated Effort**: 2-3 weeks
**Priority**: High
**Dependencies**: Quality Gates system (COMPLETE), MCP Blackboard (COMPLETE)

**Implementation Phases**:
1. **Phase 1**: Core analysis engine (1 week)
2. **Phase 2**: TODO generation & ticket integration (3 days)
3. **Phase 3**: MCP Blackboard integration (2 days)
4. **Phase 4**: Reporting & CLI commands (2 days)
5. **Phase 5**: Testing & documentation (1 week)

---

## Related Documentation

- [Quality Gates Documentation](../../CLAUDE.md#code-quality-gates)
- [TODO Elimination Protocol](../../CLAUDE.md#26-todo-elimination-requirement-mandatory---strictly-enforced)
- [MCP Integration Guide](../../docs/MCP-INTEGRATION.md)
- [Agent Registry](../../AGENT_REGISTRY.md)
- [Quality Reconnaissance](../../CLAUDE.md#static-analysis-mix-tasks)

---

**JTAC Declaration**: "Intelligence without action is mere observation. Every analysis must produce actionable TODOs with clear remediation paths. Every finding must be prioritized by business impact. Every report must accelerate platform evolution. Mission success is measured by technical debt eliminated, not issues discovered."

---

**Version History**:
- **v1.0.0** (2025-11-09): Initial specification

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
