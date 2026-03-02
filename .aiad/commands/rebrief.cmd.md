# /rebrief - Retrospective Session Intelligence Command

**Command**: `/rebrief` **Agent**: `session-context-synthesizer` **Category**: context_management
**Priority**: high

## Description

Retrospective analysis of development activity across multiple sessions with trend analysis,
aggregated metrics, and strategic insights.

## Command Specification

`command-spec yaml command-spec: id: "rebrief" name: "/rebrief" version: "1.0.0" agent: "session-context-synthesizer" invocation: prefix: "/" argument_hint: "[TIME-RANGE or DATE-FROM]" model: "claude-sonnet-4-20250514" tools: [Read, Bash, Grep, Glob] parameters: - name: "time_range" position: 1 required: false type: "string" default: "7d" description: "Time range for retrospective analysis" options: - name: "--format" type: "string" values: ["console", "markdown", "json"] default: "markdown" description: "Output format" - name: "--save" type: "boolean" default: false description: "Save retrospective report to file" metadata: category: "context_management" priority: "high" source: ".claude/commands/rebrief.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **session-context-synthesizer** agent, which provides: - Multi-session
aggregation - Trend analysis (quality, velocity) - Domain focus identification - Strategic insights
- Forward-looking recommendations

## Parameters

- **$1** (time_range): Time range for analysis (default: 7d)

## Options

- `--format=FORMAT`: console, markdown, json (default: markdown) - `--save`: Save retrospective
report to file

## Time Range Formats

### Relative


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```
7d, 7days     -> Last 7 days
14d, 2w       -> Last 14 days
30d, 1m       -> Last 30 days
this-week     -> Monday to today
last-week     -> Previous week
this-month    -> First of month to today
```

### Absolute

```
2025-11-01    -> From Nov 1 to today
2025-11-01..2025-11-07 -> Nov 1-7
2025-11       -> All of November 2025
```

## Usage Examples

```bash
# Last 7 days (default)
/rebrief

# Last 30 days
/rebrief 30d

# This month
/rebrief this-month

# Specific range
/rebrief 2025-11-01..2025-11-07

# Save to file
/rebrief 30d --save
```

## Output Format

```markdown
**Retrospective Period**: [DATE-FROM] to [DATE-TO] ([N] days)
**Sessions Analyzed**: [N] sessions

## Executive Summary
[Overview of period activity]

## Key Metrics
- Total Sessions: [N]
- TODO Eliminations: [N]
- Files Modified: [N]
- Deliverables: [N]
- Avg Quality Score: [XX]/100

## Trend Analysis
### Quality Trend: [Improving/Stable/Declining]
### Velocity Trend: [Increasing/Stable/Decreasing]

## Focus Areas
1. [Domain 1] - [XX%]
2. [Domain 2] - [XX%]

## Top Accomplishments
1. [Achievement 1]
2. [Achievement 2]

## Recommendations
1. [Recommendation 1]
2. [Recommendation 2]
```

## Comparison with /debrief

| Feature | /debrief | /rebrief | |---------|----------|----------| | Scope | Single session |
Multiple sessions | | Time Range | Latest only | Flexible | | Analysis | Current state | Historical
trends | | Auto-Execute | Yes | No | | Visualizations | None | ASCII charts |

---

**Migration Information**: - **Source**: .claude/commands/rebrief.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
