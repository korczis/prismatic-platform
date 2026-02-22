---
name: tech-debt
description: Comprehensive technical debt analysis, tracking, and strategic management with AI-assisted
---

# /tech-debt - Technical Debt Analysis & Management

**Category**: Development Quality **Priority**: High **Authority**: Strategic Intelligence

Comprehensive technical debt analysis, tracking, and strategic management with AI-assisted
remediation planning for optimal development velocity.

## Synopsis

```bash
/tech-debt [SUBCOMMAND] [OPTIONS]
```

## Description

The `/tech-debt` command provides comprehensive technical debt analysis and management capabilities,
building on the Code Reconnaissance Specialist's findings to deliver strategic insights for
technical debt reduction and development velocity optimization.

## Subcommands

### `analyze` - Comprehensive Debt Analysis

```bash
/tech-debt analyze [SCOPE] [OPTIONS]
```

Performs deep technical debt analysis with historical trending, impact assessment, and strategic
recommendations.

### `track` - Debt Tracking & Trending

```bash
/tech-debt track [OPTIONS]
```

Tracks technical debt over time, showing accumulation patterns, reduction efforts, and velocity
impact metrics.

### `plan` - Remediation Planning

```bash
/tech-debt plan [OPTIONS]
```

Generates strategic technical debt remediation plans with sprint allocation, resource planning, and
ROI optimization.

### `metrics` - Debt Metrics Dashboard

```bash
/tech-debt metrics [OPTIONS]
```

Displays comprehensive technical debt metrics, KPIs, and business impact analysis.

## Core Options

### Scope Options

- `--scope <path>` - Target scope for analysis (default: entire codebase)
- `--modules <list>` - Specific modules to analyze
- `--exclude <pattern>` - Exclude patterns from analysis

### Analysis Options

- `--depth <level>` - Analysis depth
  - `surface` - Basic pattern detection
  - `deep` - Comprehensive analysis with cross-references
  - `architectural` - System-level architectural debt analysis
- `--timeframe <period>` - Historical analysis timeframe
  - `1w`, `2w`, `1m`, `3m`, `6m`, `1y`

### Priority & Filtering

- `--priority <level>` - Filter by debt priority (`critical`, `high`, `medium`, `low`)
- `--category <type>` - Filter by debt category
  - `architectural` - System design and architecture debt
  - `code_quality` - Code quality and maintainability debt
  - `security` - Security-related technical debt
  - `performance` - Performance optimization debt
  - `testing` - Test coverage and quality debt
  - `documentation` - Documentation and knowledge debt

### Output & Integration

- `--format <format>` - Output format (`console`, `json`, `markdown`, `html`)
- `--output <file>` - Save analysis to file
- `--create-tickets` - Auto-generate PLAT-#### tickets for high-priority debt
- `--inject-todos` - Inject AI-enhanced TODO comments
- `--dashboard` - Open interactive web dashboard

## Examples

### Comprehensive technical debt analysis

```bash
/tech-debt analyze
```

**Output**:

```
📊 TECHNICAL DEBT ANALYSIS REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

🎯 EXECUTIVE SUMMARY:
Technical Debt Index: 67/100 (MODERATE)
Estimated Remediation Effort: 147 hours
Business Impact: $23,400/month in reduced velocity
Recommended Sprint Allocation: 25% for next 3 sprints

📈 DEBT ACCUMULATION TRENDS (Last 3 months):
  Architecture Debt: +15% (12 → 14 issues)
  Code Quality Debt: +8% (45 → 49 issues)
  Security Debt: -20% (10 → 8 issues) ✓
  Performance Debt: +25% (8 → 10 issues) ⚠️

🚨 CRITICAL DEBT ITEMS (Immediate Action Required):
1. God Object in Orchestrator.ex (67 functions)
   Impact: Blocks 8 planned features, affects 12 developers
   Effort: 16-24 hours | ROI: 9.2/10

2. N+1 Query Pattern in UserController
   Impact: 340ms average response time degradation
   Effort: 4-6 hours | ROI: 8.8/10

3. Hardcoded Configuration in 15+ modules
   Impact: Deployment flexibility, environment management
   Effort: 12-16 hours | ROI: 7.5/10

🛠️ STRATEGIC REMEDIATION ROADMAP:
Sprint 1 (Critical): Architecture refactoring, N+1 fixes
Sprint 2 (High): Configuration extraction, security patches
Sprint 3 (Medium): Code quality improvements, test coverage
```

### Track debt trends over time

```bash
/tech-debt track --timeframe 6m --format json
```

### Generate remediation plan for next sprint

```bash
/tech-debt plan --priority critical,high --create-tickets
```

**Output**:

```
🎯 TECHNICAL DEBT REMEDIATION PLAN - SPRINT 47
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📋 SPRINT GOALS:
- Reduce Critical Debt: 8 → 3 items (-62%)
- Improve TD Index: 67 → 75 (+8 points)
- Velocity Impact: -15% → -8% (+7% improvement)

🎫 AUTO-GENERATED TICKETS:
✓ PLAT-2046: Refactor Orchestrator God Object (16h) - @backend-team
✓ PLAT-2047: Fix N+1 Query in UserController (6h) - @api-team
✓ PLAT-2048: Extract hardcoded configs (12h) - @platform-team

📊 SPRINT ALLOCATION RECOMMENDATION:
Story Points: 40 total
- New Features: 24 points (60%)
- Technical Debt: 16 points (40%)
- Bug Fixes: 0 points (covered by debt reduction)

🎯 SUCCESS METRICS:
- Deploy time: 12min → 8min target
- Code review time: 45min → 30min target
- Developer satisfaction: +15% improvement target
```

### Architecture-specific debt analysis

```bash
/tech-debt analyze --category architectural --depth architectural
```

### Performance debt analysis with business impact

```bash
/tech-debt analyze --category performance --format html --dashboard
```

**Opens web dashboard with**:

- Interactive debt visualization
- Performance impact correlation
- Cost/benefit analysis charts
- Remediation timeline planning

## Advanced Features

### Debt Accumulation Prediction

```bash
/tech-debt analyze --predict 6m
```

Uses machine learning to predict technical debt accumulation based on:

- Current development velocity
- Historical debt patterns
- Team size and skill metrics
- Feature development pipeline

### Cross-Module Impact Analysis

```bash
/tech-debt analyze --impact-analysis --scope apps/prismatic_web
```

Analyzes how debt in one module affects:

- Dependent modules and services
- Development team productivity
- Feature delivery timelines
- System reliability and performance

### Debt-Feature Correlation

```bash
/tech-debt metrics --correlate-features
```

Correlates technical debt with:

- Feature delivery velocity
- Bug occurrence rates
- Developer satisfaction scores
- Customer satisfaction metrics

## Integration with AIAD Workflow

### Daily Development Workflow

```bash
# Morning debt assessment
/tech-debt metrics --priority critical

# Pre-feature development
/tech-debt analyze --scope target_module --inject-todos

# Sprint planning preparation
/tech-debt plan --timeframe 2w --create-tickets

# Retrospective analysis
/tech-debt track --timeframe 2w --format markdown
```

### Claude Code Integration

The tech-debt command integrates seamlessly with Claude Code workflows:

```bash
# 1. Identify debt hotspots
/tech-debt analyze --priority critical --inject-todos

# 2. Use AI-enhanced context for refactoring
/code "Refactor the God object identified in PLAT-2046 with single responsibility principle"

# 3. Validate debt reduction
/tech-debt analyze --scope refactored_module

# 4. Track improvement
/tech-debt metrics --before-after
```

## Technical Debt Metrics

### Primary Metrics

**Technical Debt Index (TDI)**: 0-100 score combining:

- Code complexity and maintainability (40%)
- Architecture pattern violations (30%)
- Security and performance issues (20%)
- Testing and documentation gaps (10%)

**Business Impact Score**: Monetary impact calculation:

- Developer velocity reduction cost
- Increased bug fix time cost
- Delayed feature delivery cost
- Customer satisfaction impact cost

**Debt Velocity**: Rate of debt accumulation vs. reduction:

- New debt introduced per sprint
- Debt resolved per sprint
- Net debt change trend
- Debt resolution efficiency

### Quality Integration

Extends existing quality gates with debt-specific metrics:

```elixir
# Enhanced quality score calculation
Total Quality Score =
  Base Quality Score (40%) +
  Technical Debt Index (30%) +
  Business Impact Score (20%) +
  Debt Velocity Score (10%)
```

### Actionable Insights

**Debt Prioritization Matrix**:

- Business impact vs. remediation effort
- Risk level vs. implementation complexity
- Team skill vs. required expertise
- Timeline urgency vs. resource availability

## Configuration

### Debt Thresholds

```elixir
# config/config.exs
config :prismatic, :tech_debt_thresholds, [
  critical_debt_index: 30,
  high_priority_effort_hours: 40,
  god_object_function_threshold: 25,
  duplicate_code_percentage: 15,
  test_coverage_minimum: 80,
  documentation_coverage_minimum: 70
]
```

### Business Impact Calculation

```elixir
config :prismatic, :business_impact_metrics, [
  developer_hourly_cost: 150,
  velocity_reduction_multiplier: 1.5,
  bug_fix_cost_multiplier: 2.0,
  feature_delay_cost_per_day: 500
]
```

### Custom Debt Categories

```elixir
config :prismatic, :custom_debt_categories, [
  deployment_debt: %{
    patterns: ["hardcoded", "manual_process", "config_drift"],
    priority_weight: 0.8,
    business_impact_multiplier: 1.2
  },
  integration_debt: %{
    patterns: ["tight_coupling", "api_versioning", "breaking_changes"],
    priority_weight: 0.9,
    business_impact_multiplier: 1.5
  }
]
```

## Reports & Dashboards

### Executive Summary Report

**Audience**: Engineering management, product leadership **Frequency**: Weekly **Content**:

- Technical Debt Index trends
- Business impact analysis
- Resource allocation recommendations
- Risk assessment and mitigation strategies

### Development Team Dashboard

**Audience**: Engineering teams **Frequency**: Daily/Sprint **Content**:

- Active debt items by priority
- Sprint debt reduction targets
- Individual/team debt contribution metrics
- Remediation progress tracking

### Architectural Debt Report

**Audience**: Senior engineers, architects **Frequency**: Monthly **Content**:

- System-level debt analysis
- Architecture evolution recommendations
- Cross-module dependency debt assessment
- Long-term architectural roadmap alignment

## Success Metrics

### Immediate Impact (1-2 weeks)

- ✅ **Debt Visibility**: 100% of technical debt identified and quantified
- ✅ **Priority Clarity**: Clear P0/P1/P2 debt classification with business impact
- ✅ **Sprint Integration**: Technical debt allocation in sprint planning
- ✅ **Team Awareness**: All developers understand current debt state

### Short-term Impact (1-2 months)

- ✅ **Debt Reduction**: 40% reduction in critical/high-priority debt
- ✅ **Velocity Improvement**: 20% improvement in development velocity
- ✅ **Quality Score**: +25 point improvement in technical debt index
- ✅ **Business Impact**: $10,000/month reduction in debt-related costs

### Long-term Impact (3-6 months)

- ✅ **Sustainable Practices**: Debt accumulation rate < debt resolution rate
- ✅ **Predictive Management**: Proactive debt identification and prevention
- ✅ **Cultural Shift**: Technical debt consideration in all development decisions
- ✅ **Business Alignment**: Technical debt roadmap aligned with business priorities

## See Also

- `/reconnaissance` - Code reconnaissance and quality intelligence
- `/refactor` - AI-assisted refactoring with debt context
- `/code` - Intelligent code generation with debt awareness
- `mix quality.gates` - Quality gates integration
- `mix quality.tech_debt` - Direct Mix task execution

## Version History

- **1.0.0** (2025-11-09) - Initial implementation
  - Comprehensive debt analysis and tracking
  - Business impact correlation
  - Strategic remediation planning
  - AIAD workflow integration
  - Executive and team reporting dashboards

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
