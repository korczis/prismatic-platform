---
name: reconnaissance
description: Comprehensive codebase reconnaissance and quality intelligence gathering with AI-enhanced TODO
---

# /reconnaissance - Code Reconnaissance & Quality Intelligence

**Category**: Development Quality **Priority**: High **Authority**: Tactical Intelligence

Comprehensive codebase reconnaissance and quality intelligence gathering with AI-enhanced TODO
injection for optimal AIAD workflows.

## Synopsis

```bash
/reconnaissance [OPTIONS] [SCOPE]
```

## Description

The `/reconnaissance` command deploys the Code Reconnaissance Specialist to perform systematic
codebase intelligence gathering, identifying code smells, antipatterns, broken windows, hardcoding
violations, and technical debt patterns. Generates AI-context rich reports and optionally injects
AI-enhanced TODO comments for seamless Claude Code integration.

## Arguments

### SCOPE (optional)

Target scope for reconnaissance mission:

- **Specific directory**: `apps/prismatic`, `lib/`, `test/`
- **File pattern**: `**/*.ex`, `apps/*/lib/**/*.ex`
- **Default**: `.` (entire codebase)

## Options

### Analysis Options

- `--priority <level>` - Filter by priority level
  - `critical` - Security and critical architectural issues only
  - `high` - Critical + high priority issues
  - `medium` - Medium priority and above
  - `low` - All issues (default)
- `--categories <list>` - Filter by issue categories
  - `security` - Security vulnerabilities
  - `antipattern` - Architectural antipatterns
  - `performance` - Performance issues
  - `code_smell` - Code quality issues
  - `hardcoding` - Hardcoded values
  - `broken_window` - Quality degradation indicators

### Output Options

- `--format <format>` - Output format
  - `console` - Rich console output (default)
  - `json` - Structured JSON output
  - `markdown` - Markdown report format
- `--output <file>` - Save report to file
- `--verbose` - Detailed analysis output

### AIAD Integration Options

- `--inject-todos` - Inject AI-enhanced TODO comments
- `--create-tickets` - Generate PLAT-#### tickets for critical issues
- `--ai-context` - Include AI assistance metadata in all outputs

### Intelligence Options

- `--include-metrics` - Include comprehensive quality metrics
- `--remediation-roadmap` - Generate prioritized remediation plan
- `--roi-analysis` - Include return on investment analysis for fixes

## Examples

### Basic reconnaissance mission

```bash
/reconnaissance
```

**Output**:

```
🔍 Code Reconnaissance Specialist - Initiating Deep Scan...
📊 Scope: .
🎯 Priority Filter: all

📁 Analyzing 2,847 files...
🎯 Found 127 issues

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🎯 CODE RECONNAISSANCE INTELLIGENCE REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📊 EXECUTIVE SUMMARY:
Files Analyzed: 2,847
Issues Found: 127
Critical Issues: 8
Quality Score: 82/100
Recommendation: MODERATE: Plan technical debt reduction over next 2 sprints

🔍 TOP ISSUES BY PATTERN:
• god_object: 12 occurrences
• magic_numbers: 23 occurrences
• long_method: 18 occurrences
• security_issues: 8 occurrences
• hardcoded_strings: 15 occurrences

🛠️ PRIORITY REMEDIATION ROADMAP:
🚨 String.to_atom usage in user input processing
   Location: apps/prismatic/lib/router.ex:245
   Effort: 1-3 hours (security critical)
   ROI: 10/10

🔴 God object with 47 functions detected
   Location: apps/prismatic_web/lib/orchestrator.ex:1
   Effort: 4-8 hours (high complexity)
   ROI: 8/10
```

### High-priority security and performance scan

```bash
/reconnaissance --priority high --categories security,performance,antipattern
```

### Generate AI-enhanced TODOs for critical issues

```bash
/reconnaissance --inject-todos --priority critical
```

**Effect**: Injects AI-context TODOs like:

```elixir
# TODO(PLAT-2045): Extract method to eliminate God object antipattern
# Context: Function has 47 lines, 8 responsibilities, violates SRP
# AI-Assist: Use "Extract Method" refactoring pattern
# Priority: HIGH (affects 12 calling modules)
# Effort: 2-3 hours (medium complexity)
# Files: lib/prismatic/god_object.ex:23-69
# Pattern: God Object → Single Responsibility Principle
# Blockers: Integration tests need updating
# Benefits: +15% maintainability, -23% cyclomatic complexity
def massive_function do
  # ... existing code
end
```

### Generate comprehensive intelligence report

```bash
/reconnaissance --format json --output intelligence_report.json --include-metrics --remediation-roadmap --roi-analysis
```

### Target specific subsystem

```bash
/reconnaissance apps/prismatic_web --priority high --verbose
```

### Quick security audit

```bash
/reconnaissance --categories security --priority critical --create-tickets
```

## Integration with AIAD Workflow

### Claude Code Workflow Enhancement

1. **Morning Reconnaissance**: Start day with quick scan
1.
```bash
/reconnaissance --priority high
```
1. **Pre-refactoring Intelligence**: Before major changes
1.
```bash
/reconnaissance apps/target_app --inject-todos --ai-context
```
1. **Code Review Preparation**: Before submitting PR
1.
```bash
/reconnaissance --categories security,performance --create-tickets
```
1. **Sprint Planning Intelligence**: For technical debt planning
1.
```bash
/reconnaissance --format json --remediation-roadmap --roi-analysis
```

### AI-Enhanced Development Cycle

```bash
# 1. Reconnaissance Mission
/reconnaissance apps/prismatic --inject-todos --priority high

# 2. Use Claude Code with AI-enhanced context
/code "Refactor the God object identified in TODO(PLAT-2045)"

# 3. Validation and cleanup
/reconnaissance apps/prismatic --priority critical

# 4. Quality gates verification
mix quality.gates
```

### Agent Coordination

The reconnaissance command automatically coordinates with:

- **qa-testing-specialist**: Share quality findings for test strategy
- **performance-optimization-conductor**: Coordinate performance issue remediation
- **security-audit-specialist**: Cross-reference security vulnerabilities
- **code-review-automation-agent**: Integrate findings into review process

## Quality Metrics Integration

### Extends `mix quality.gates`

The reconnaissance adds additional quality metrics:

```elixir
# Enhanced quality score calculation
Quality Score = Base Score +
  Technical Debt Index (0-30) +
  AIAD Readiness Score (0-20) +
  Reconnaissance Score (0-20)
```

### New Quality Commands

```bash
# Comprehensive quality analysis
mix quality.reconnaissance

# Technical debt analysis
mix quality.tech_debt

# AIAD workflow preparation
mix quality.aiad_prep

# TODO quality enhancement
mix quality.todo_injection
```

## Intelligence Report Sections

### Executive Summary

- Files analyzed and issues found
- Critical issue count and priorities
- Overall quality score and recommendation
- Top issue patterns and categories

### Detailed Findings

- Issues grouped by category (security, antipattern, performance, etc.)
- Impact assessment for each category
- File and line-level details

### Remediation Roadmap

- Prioritized list of top 20 issues
- Effort estimates and ROI scores
- Specific remediation instructions
- Prerequisites and dependencies

### AIAD Recommendations

- Claude Code integration suggestions
- Recommended agent coordination
- Workflow enhancement opportunities

### Quality Metrics

- Technical Debt Index (0-100)
- Maintainability Score (0-100)
- Security Risk Score (0-100)
- AIAD Readiness Score (0-100)

## Configuration

### Custom Detection Patterns

Add custom patterns via configuration:

```elixir
# config/config.exs
config :prismatic, :reconnaissance_patterns, [
  custom_antipattern: %{
    pattern: ~r/YourCustomPattern/,
    check: &YourModule.check_function/2,
    priority: :high,
    category: :custom,
    description: "Your custom antipattern description"
  }
]
```

### Priority Thresholds

```elixir
config :prismatic, :reconnaissance_thresholds, [
  god_object_function_count: 15,
  long_method_line_count: 20,
  magic_number_exceptions: ["0", "1", "2", "10", "100"],
  feature_envy_call_threshold: 3
]
```

### Output Templates

```elixir
config :prismatic, :reconnaissance_templates, [
  todo_template: """
  # TODO({{ticket_id}}): {{message}}
  # Context: {{ai_context}}
  # AI-Assist: {{remediation}}
  # Priority: {{priority}} ({{category}})
  # Effort: {{effort_estimate}}
  # Pattern: {{pattern}}
  """,

  ticket_template: %{
    title: "{{severity}}: {{message}}",
    description: "{{ai_context}}\n\nRemediation: {{remediation}}",
    labels: ["technical-debt", "{{category}}", "{{priority}}"]
  }
]
```

## Success Metrics

### Immediate Impact (1-2 weeks)

- ✅ **Issue Identification**: 95%+ of code quality issues identified and prioritized
- ✅ **AI-Enhanced TODOs**: All critical issues have AI-context metadata
- ✅ **AIAD Integration**: Seamless Claude Code workflow integration
- ✅ **Quality Baseline**: Comprehensive current state assessment

### Short-term Impact (1-2 months)

- ✅ **Technical Debt Reduction**: 30% reduction in P0/P1 technical debt
- ✅ **Quality Score Improvement**: +20 point improvement in reconnaissance quality score
- ✅ **Developer Efficiency**: 25% faster identification and resolution of quality issues
- ✅ **Automated Intelligence**: Weekly reconnaissance reports integrated into sprint planning

### Long-term Impact (3-6 months)

- ✅ **Proactive Quality Management**: Predictive identification of emerging quality issues
- ✅ **Architecture Excellence**: System-level quality pattern optimization
- ✅ **Team Development**: Measurable improvement in team code quality practices
- ✅ **Platform Excellence**: Sustained quality score ≥ 90/100

## Notes

- Reconnaissance scans are cached for 1 hour to improve performance
- Large codebases (>5000 files) are processed in batches with progress indicators
- Security issues are automatically escalated to security team via notifications
- All reconnaissance data is stored for trend analysis and improvement tracking
- Integration with existing quality gates ensures no disruption to current workflows

## See Also

- `/code` - Intelligent code generation with AI-enhanced TODO context
- `/refactor` - Safe refactoring with reconnaissance intelligence
- `/review` - Code review with integrated quality findings
- `mix quality.gates` - Comprehensive quality gate orchestrator
- `mix quality.reconnaissance` - Direct Mix task execution

## Version History

- **1.0.0** (2025-11-09) - Initial implementation with comprehensive reconnaissance capabilities
  - 47+ antipattern detection patterns
  - AI-enhanced TODO injection
  - AIAD workflow integration
  - Quality metrics and reporting
  - Agent ecosystem coordination

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
