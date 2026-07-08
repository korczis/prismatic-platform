---
name: jtac
description: "Deep semantic codebase analysis with intelligent TODO generation, architectural reconnaissance, and remediation…"
---

# /jtac - Joint Tactical Analysis Commander

**Category**: Analysis & Intelligence
**Agent**: [Marksman/JTAC](../../../sites/promo/content/agents/marksman-jtac.md)
**Authority**: Tactical Autonomy
**MCP Integration**: Required

---

## Synopsis

Deep semantic codebase analysis with intelligent TODO generation, architectural reconnaissance, and remediation roadmaps.

```bash
/jtac [scope] [analysis-mode] [focus-areas]
```

---

## Description

The **JTAC (Joint Tactical Analysis Commander)** performs comprehensive codebase intelligence gathering using multi-layered semantic analysis. Unlike simple pattern matching, JTAC understands code context, business domain, architectural patterns, and generates actionable TODOs with prioritization, effort estimates, and remediation guidance.

**Key Capabilities**:
- 🔍 **Semantic Analysis** - Understands code intent, not just syntax
- 🎯 **Smart TODO Generation** - Context-rich, prioritized, actionable
- 🏗️ **Architectural Intelligence** - Detects patterns, antipatterns, coupling
- 📊 **Impact Assessment** - Business value, technical debt, ROI calculations
- 🛠️ **Remediation Roadmaps** - Step-by-step implementation guidance

---

## Parameters

### Required

**`[scope]`** - Analysis target (required)
- **App-level**: `apps/prismatic_web`, `apps/prismatic`
- **Directory**: `apps/prismatic_web/lib/live`, `apps/prismatic/lib/storage`
- **File**: `apps/prismatic_web/lib/live/dashboard_live.ex`
- **Module**: `PrismaticWeb.Live.DashboardLive`

### Optional

**`[analysis-mode]`** - Depth of analysis (default: `standard`)
- **`quick`** - Reconnaissance only (5-10 min) - Structure scan, hot zones, basic metrics
- **`standard`** - Full analysis (15-30 min) - Semantic analysis, TODO generation, remediation plans
- **`deep`** - Comprehensive deep dive (45-60 min) - Multi-layer intelligence, dependency tracing, predictive analysis

**`[focus-areas]`** - Specific analysis dimensions (comma-separated, default: `all`)
- **`performance`** - Bottlenecks, N+1 queries, inefficient algorithms
- **`security`** - Vulnerabilities, input validation, authentication issues
- **`quality`** - Code smells, complexity, maintainability
- **`architecture`** - Coupling, cohesion, pattern violations
- **`documentation`** - Missing docs, unclear naming, outdated comments
- **`testing`** - Coverage gaps, missing edge cases, flaky tests
- **`all`** - Complete multi-dimensional analysis

---

## Examples

### Basic Analysis

```bash
# Analyze entire app
/jtac apps/prismatic_web

# Analyze specific directory
/jtac apps/prismatic_web/lib/live

# Analyze single file
/jtac apps/prismatic_web/lib/live/dashboard_live.ex
```

### Focused Analysis

```bash
# Performance analysis only
/jtac apps/prismatic_web performance

# Security audit
/jtac apps/prismatic security

# Code quality assessment
/jtac apps/prismatic_web/lib/live quality

# Multi-focus analysis
/jtac apps/prismatic "performance,security,quality"
```

### Analysis Modes

```bash
# Quick reconnaissance (5-10 min)
/jtac apps/prismatic_web quick

# Standard analysis (15-30 min)
/jtac apps/prismatic_web standard

# Deep comprehensive analysis (45-60 min)
/jtac apps/prismatic_web deep security
```

---

## Workflow

### Phase 1: Reconnaissance
```
🎯 JTAC Reconnaissance - apps/prismatic_web
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📊 Scanning codebase structure...
  ✓ Found 34 modules (12,847 LOC)
  ✓ Identified 127 dependencies
  ✓ Detected 8 architectural patterns
  ✓ Mapped 23 hot zones (high complexity/change frequency)

🔍 Quick Metrics
  • Avg Complexity: 6.2/10
  • Test Coverage: 73%
  • Technical Debt Ratio: 18% (Medium)
  • Critical Files: 12 (>400 LOC or complexity >8)
```

### Phase 2: Deep Analysis
```
🔬 Deep Semantic Analysis...

[████████████████████████████░░] 92% - Analyzing DashboardLive

📌 Antipatterns Detected
  • God Object: PrismaticWeb.Live.DashboardLive (847 LOC, 34 functions)
  • N+1 Query: 3 instances in data loading paths
  • Process.sleep: 1 critical instance (line 423)
  • Duplicate Logic: Validation code repeated across 5 modules

🎯 Business Impact Analysis
  • P0 Critical: 3 issues (security vulnerabilities)
  • P1 High: 8 issues (performance bottlenecks)
  • P2 Medium: 12 issues (code quality)
  • P3/P4 Low: 64 issues (documentation, minor refactoring)
```

### Phase 3: TODO Generation
```
📝 Generating Intelligent TODOs...

✓ Created 87 TODOs across 34 files
✓ Generated 15 ticket stubs (PLAT-2100 → PLAT-2114)
✓ Estimated effort: 128 hours
✓ Calculated ROI: Very High

Sample TODO:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# TODO(PLAT-2103): Remove Process.sleep from retry logic
# [priority:critical, performance, correctness]
#
# Context: Process.sleep blocks GenServer, killing concurrency
# Files: apps/prismatic_web/lib/api/client.ex (line 423)
# Impact: CRITICAL - Throughput drops 95% under load
# Effort: 2 hours | ROI: Extremely High
#
# Current (DANGEROUS):
#   Process.sleep(1000)  # Blocks entire process!
#
# Remediation:
#   1. Replace with Process.send_after/3
#   2. Implement exponential backoff
#   3. Add timeout handling
#   4. Test under load (mix load.test)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### Phase 4: Deliverables
```
📄 Intelligence Report Generated

  ✓ Report: .claude/jtac-analysis/2025-11-09-dashboard-analysis.md
  ✓ TODOs: .claude/todos/2025/11/09/jtac-generated-todos.md
  ✓ Tickets: .claude/tickets/PLAT-2100-to-2114.md
  ✓ Roadmap: .claude/jtac-analysis/2025-11-09-remediation-roadmap.md

📊 MCP Blackboard Updated
  ✓ Frame: code_intelligence
  ✓ Key: jtac_dashboard_analysis_2025_11_09

🎯 Next Steps
  1. Review P0 critical issues (3 security vulnerabilities)
  2. Plan Sprint 1 with top 15 TODOs
  3. Run: /orchestrate Sprint 1 JTAC remediation
  4. Track progress: .claude/jtac-analysis/progress.md
```

---

## Output Files

### Intelligence Report
**Location**: `.claude/jtac-analysis/YYYY-MM-DD-{module}-analysis.md`

**Contents**:
- Executive summary with key metrics
- Detailed findings by module
- Antipattern catalog with examples
- Prioritized TODO list
- Effort estimates and ROI analysis
- Remediation roadmap

### TODO List
**Location**: `.claude/todos/YYYY/MM/DD/jtac-generated-todos.md`

**Format**:
```markdown
## JTAC Generated TODOs - 2025-11-09

### P0 Critical (Immediate Action Required)
1. **PLAT-2100** - Fix authentication vulnerability (4-6h)
2. **PLAT-2103** - Remove Process.sleep from production code (2h)
3. **PLAT-2104** - Fix N+1 queries in dashboard (6-8h)

### P1 High (This Sprint)
4. **PLAT-2105** - Implement rate limiting (4-6h)
5. **PLAT-2106** - Extract DashboardLive god object (16h)
...
```

### Remediation Roadmap
**Location**: `.claude/jtac-analysis/YYYY-MM-DD-remediation-roadmap.md`

**Contents**:
- Sprint-by-sprint plan
- Dependency graph
- Risk assessment
- Success metrics
- Progress tracking

---

## Integration

### Quality Gates
JTAC can run as part of quality gates:
```bash
# Add to CI/CD pipeline
mix quality.gates --include-jtac

# Pre-commit hook integration
.githooks/pre-commit:
  - mix jtac.quick_scan --staged-files
```

### MCP Blackboard
Analysis results automatically sync to MCP Blackboard:
```elixir
# Other agents can query JTAC findings
{:ok, analysis} = Prismatic.MCP.Blackboard.get(
  "code_intelligence",
  "jtac_dashboard_analysis_2025_11_09"
)

# Access findings
analysis.value.critical_issues  # => 3
analysis.value.todos            # => 87
analysis.value.remediation_plan # => %{...}
```

### Agent Coordination
JTAC provides intelligence to other agents:
- **QA Review Specialist** - Uses findings for test planning
- **Code Review Automation** - Applies JTAC patterns to PR reviews
- **Performance Profiling Agent** - Focuses on JTAC-identified bottlenecks
- **Security Audit Agent** - Investigates JTAC security findings

---

## Configuration

### Global Settings
**File**: `.claude/jtac-config.exs`

```elixir
config :jtac,
  # Analysis thresholds
  max_complexity: 7.0,
  max_function_length: 50,
  max_module_length: 300,
  min_test_coverage: 0.80,

  # TODO generation
  auto_create_tickets: true,
  ticket_prefix: "PLAT",
  min_priority: :low,

  # Integration
  sync_blackboard: true,
  save_reports: true,
  output_dir: ".claude/jtac-analysis/"
```

---

## Advanced Usage

### Continuous Monitoring
```bash
# Watch mode - re-analyze on file changes
/jtac apps/prismatic_web --watch

# Scheduled analysis (daily)
/jtac apps/prismatic --schedule daily --time 02:00

# Diff mode - analyze only changed files
/jtac apps/prismatic_web --diff main..feature-branch
```

### Custom Focus
```bash
# Performance-only analysis with thresholds
/jtac apps/prismatic performance --threshold "latency:100ms,queries:5"

# Security audit with specific checks
/jtac apps/prismatic security --checks "sql-injection,xss,csrf"

# Architecture review with coupling metrics
/jtac apps/prismatic architecture --metrics "coupling,cohesion,abstraction"
```

### Integration with Other Commands
```bash
# JTAC → Orchestrate workflow
/jtac apps/prismatic_web deep all
# Review P0 issues in report
/orchestrate "Fix all P0 issues from JTAC analysis"

# JTAC → Fix workflow
/jtac apps/prismatic_web/lib/live performance
# Identify bottleneck
/fix "N+1 query in DashboardLive.mount/3 (PLAT-2104)"

# JTAC → Refactor workflow
/jtac apps/prismatic_web quality
# Find god object
/refactor "Extract DashboardLive into 5 sub-modules (PLAT-2106)"
```

---

## Success Metrics

### Analysis Quality
- **Precision**: > 90% (actionable TODOs)
- **Recall**: > 85% (catches issues)
- **False Positive Rate**: < 10%

### Developer Impact
- **Time Saved**: > 50% vs manual analysis
- **TODO Resolution**: > 80% within 2 sprints
- **Technical Debt Reduction**: > 30% per quarter

### Platform Health
- **Code Quality Score**: +25% improvement
- **Test Coverage**: +15% improvement
- **Complexity Reduction**: -30% average

---

## Troubleshooting

### Analysis Takes Too Long
```bash
# Use quick mode for fast feedback
/jtac apps/prismatic_web quick

# Limit scope to specific files
/jtac apps/prismatic_web/lib/live/dashboard_live.ex

# Reduce focus areas
/jtac apps/prismatic performance  # Only performance analysis
```

### Too Many TODOs Generated
```bash
# Filter by priority
/jtac apps/prismatic --min-priority high  # Only P0/P1

# Limit TODO count
/jtac apps/prismatic --max-todos 20

# Focus on critical issues only
/jtac apps/prismatic --critical-only
```

### Integration Issues
```bash
# Verify MCP Blackboard connection
mix mcp.status

# Check JTAC configuration
mix jtac.config --validate

# Clear cached analysis
mix jtac.clear_cache
```

---

## Related Commands

- **[/fix](../../../sites/promo/content/commands/fix.md)** - Fix issues identified by JTAC
- **[/refactor](../../../sites/promo/content/commands/refactor.md)** - Refactor code based on JTAC recommendations
- **[/test](../../../sites/promo/content/commands/test.md)** - Generate tests for JTAC-identified gaps
- **[/review](../../../sites/promo/content/commands/review.md)** - Review code with JTAC intelligence
- **[/orchestrate](../../../sites/promo/content/commands/orchestrate.md)** - Orchestrate JTAC remediation workflows

---

## Agent Specification

See [Marksman/JTAC Agent Specification](../../../sites/promo/content/agents/marksman-jtac.md) for complete details.

---

**JTAC Mission Statement**: "Transform codebase chaos into actionable intelligence. Every analysis must reveal not just problems, but solutions. Every TODO must be clear, prioritized, and achievable. Every report must accelerate platform evolution. Intelligence without action is noise—JTAC delivers signal."

---

**Version**: 1.0.0
**Status**: Specification Complete
**Implementation**: PLAT-2110 (Pending)
**Created**: 2025-11-09

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
