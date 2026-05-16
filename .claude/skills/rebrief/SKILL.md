---
name: rebrief
description: Retrospective briefing over time ranges with aggregated session analysis
argument-hint: [optional: TIME-RANGE or DATE-FROM]
allowed-tools: Read, Bash, Grep, Glob
"model": "claude-sonnet-4-20250514"
---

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

**MANDATORY FIRST ACTION** (binding for `/rebrief`):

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


# 📈 /rebrief - Retrospective Session Intelligence

| Attribute | Value |
|-----------|-------|
| **Classification** | RETROSPECTIVE INTELLIGENCE |
| **Operational Authority** | Historical Analysis + Trend Intelligence |
| **Mission Type** | Multi-Session Aggregation & Analysis |
| **Time Range Support** | FLEXIBLE (days, weeks, months, custom) |
| **Priority** | P1 - Strategic Planning Tool |

Command for retrospective analysis of development activity across multiple sessions with trend analysis and aggregated metrics.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Time Range** | $1 (optional: "7d", "30d", "this-week", "this-month", "2025-11-01", or blank for last 7 days) |
| **Context Source** | `.claude/session-context/` directory |
| **Analysis Type** | AGGREGATED (multiple sessions) |
| **Report Format** | EXECUTIVE RETROSPECTIVE (300-500 words) |

## Time Range Formats

### Relative Time Ranges
```
7d, 7days          → Last 7 days
14d, 2w, 2weeks    → Last 14 days
30d, 1m, 1month    → Last 30 days
90d, 3m, 3months   → Last 90 days
this-week          → Monday to today
last-week          → Previous Monday to Sunday
this-month         → First of month to today
last-month         → Previous month
this-year          → January 1 to today
```

### Absolute Date Ranges
```
2025-11-01         → From Nov 1, 2025 to today
2025-11-01..2025-11-07  → Nov 1-7, 2025 (inclusive)
2025-11           → All sessions in November 2025
2025-Q4           → Q4 2025 (Oct-Dec)
```

### Default Behavior
```
/rebrief           → Last 7 days (default)
/rebrief latest    → Same as /debrief (single latest session)
```

## Retrospective Workflow

```
USER REQUEST
    ↓
PHASE 1: TIME RANGE PARSING
    ├── Parse time range argument
    ├── Calculate start/end dates
    ├── Validate date range (not future)
    └── Set default if no argument (7 days)
    ↓
PHASE 2: SESSION DISCOVERY
    ├── Scan .claude/session-context/ for all sessions
    ├── Filter sessions within time range
    ├── Sort by date (oldest to newest)
    ├── Load all matching session files
    └── Extract metadata from each session
    ↓
PHASE 3: AGGREGATED ANALYSIS
    ├── Count total sessions in range
    ├── Calculate total TODOs eliminated
    ├── Identify all agents used
    ├── Track files modified across sessions
    ├── Aggregate all deliverables
    ├── Calculate quality trend
    ├── Identify recurring themes
    └── Assess velocity metrics
    ↓
PHASE 4: TREND ANALYSIS
    ├── Quality score trend (improving/declining)
    ├── TODO elimination velocity
    ├── Session frequency pattern
    ├── Agent usage distribution
    ├── Domain focus areas
    └── Productivity indicators
    ↓
PHASE 5: RETROSPECTIVE REPORT
    ├── Executive summary (2-3 paragraphs)
    ├── Key metrics (sessions, TODOs, files, deliverables)
    ├── Trend analysis (quality, velocity, focus)
    ├── Top accomplishments (highlights)
    ├── Session timeline (chronological)
    ├── Agent utilization breakdown
    ├── Strategic insights
    └── Forward-looking recommendations
    ↓
PHASE 6: VISUALIZATION
    └── ASCII charts for trends (optional)
```

## Session Discovery Engine

### Multi-Session Loading

```typescript
interface RetrospectiveEngine {
  // Phase 1: Time Range Parsing
  parseTimeRange(input: string): DateRange {
    if (input.match(/^\d+[dmwy]$/)) {
      return parseRelativeRange(input);
    } else if (input.match(/^\d{4}-\d{2}-\d{2}$/)) {
      return parseAbsoluteDate(input);
    } else if (input.match(/^\d{4}-\d{2}-\d{2}\.\.\d{4}-\d{2}-\d{2}$/)) {
      return parseDateSpan(input);
    } else if (input === 'this-week' || input === 'last-week') {
      return parseWeekRange(input);
    } else if (input === 'this-month' || input === 'last-month') {
      return parseMonthRange(input);
    } else {
      return { start: daysAgo(7), end: today() }; // Default: 7 days
    }
  }

  // Phase 2: Session Discovery
  async findSessionsInRange(range: DateRange): Promise<Session[]> {
    const allSessions = await glob('.claude/session-context/*.md');

    const filtered = allSessions.filter(filepath => {
      const date = extractDateFromFilename(filepath);
      return date >= range.start && date <= range.end;
    });

    return await Promise.all(
      filtered
        .sort((a, b) => extractDate(a) - extractDate(b))
        .map(filepath => parseSessionFile(filepath))
    );
  }

  // Phase 3: Session Parsing
  async parseSessionFile(filepath: string): Promise<Session> {
    const content = await fs.readFile(filepath, 'utf8');
    return {
      date: extractDateFromFilename(filepath),
      filepath: filepath,
      agent: extractAgent(content),
      mission: extractMission(content),
      status: extractStatus(content),
      accomplishments: extractAccomplishments(content),
      deliverables: extractDeliverables(content),
      todoEliminations: extractTodoEliminations(content),
      filesModified: extractFilesModified(content),
      qualityScore: extractQualityScore(content),
      nextSteps: extractNextSteps(content)
    };
  }
}
```

### Aggregation Engine

```typescript
interface AggregationEngine {
  // Aggregate metrics across sessions
  aggregateMetrics(sessions: Session[]): AggregatedMetrics {
    return {
      totalSessions: sessions.length,
      totalTodoEliminations: sumTodoEliminations(sessions),
      totalFilesModified: countUniqueFiles(sessions),
      totalDeliverables: countDeliverables(sessions),
      agentsUsed: extractUniqueAgents(sessions),
      domainsFocused: identifyDomains(sessions),
      averageQualityScore: calculateAverageQuality(sessions),
      qualityTrend: calculateQualityTrend(sessions),
      sessionFrequency: calculateFrequency(sessions),
      todoEliminationVelocity: calculateTodoVelocity(sessions),
      productivityScore: calculateProductivity(sessions)
    };
  }

  // Calculate quality trend
  calculateQualityTrend(sessions: Session[]): Trend {
    if (sessions.length < 2) return { direction: 'stable', change: 0 };

    const scores = sessions
      .map(s => s.qualityScore)
      .filter(s => s !== null);

    if (scores.length < 2) return { direction: 'stable', change: 0 };

    const firstHalf = average(scores.slice(0, Math.floor(scores.length / 2)));
    const secondHalf = average(scores.slice(Math.floor(scores.length / 2)));
    const change = secondHalf - firstHalf;

    return {
      direction: change > 2 ? 'improving' : change < -2 ? 'declining' : 'stable',
      change: change,
      firstPeriod: firstHalf,
      secondPeriod: secondHalf
    };
  }

  // Calculate TODO elimination velocity
  calculateTodoVelocity(sessions: Session[]): Velocity {
    const daysInRange = (sessions[sessions.length - 1].date - sessions[0].date) / (24 * 60 * 60 * 1000);
    const totalTodos = sumTodoEliminations(sessions);

    return {
      todosPerDay: totalTodos / daysInRange,
      todosPerSession: totalTodos / sessions.length,
      trend: calculateTodoTrend(sessions)
    };
  }

  // Identify focus domains
  identifyDomains(sessions: Session[]): DomainFocus[] {
    const domains = new Map<string, number>();

    sessions.forEach(session => {
      const domain = inferDomain(session.mission, session.filesModified);
      domains.set(domain, (domains.get(domain) || 0) + 1);
    });

    return Array.from(domains.entries())
      .map(([domain, count]) => ({
        domain,
        sessionCount: count,
        percentage: (count / sessions.length) * 100
      }))
      .sort((a, b) => b.sessionCount - a.sessionCount);
  }
}
```

## Trend Analysis Engine

### Quality Trend Analysis

```typescript
interface TrendAnalyzer {
  analyzeQualityTrend(sessions: Session[]): QualityTrendAnalysis {
    const scores = sessions.map(s => ({ date: s.date, score: s.qualityScore }));

    return {
      current: scores[scores.length - 1]?.score,
      average: average(scores.map(s => s.score)),
      min: min(scores.map(s => s.score)),
      max: max(scores.map(s => s.score)),
      trend: linearRegression(scores),
      volatility: standardDeviation(scores.map(s => s.score)),
      assessment: assessQualityTrend(scores)
    };
  }

  assessQualityTrend(scores: Array<{date: Date, score: number}>): Assessment {
    const recent = scores.slice(-3);
    const earlier = scores.slice(0, -3);

    if (recent.length < 2 || earlier.length < 2) {
      return { status: 'insufficient_data', message: 'Need more sessions for trend' };
    }

    const recentAvg = average(recent.map(s => s.score));
    const earlierAvg = average(earlier.map(s => s.score));
    const change = recentAvg - earlierAvg;

    if (change > 5) {
      return {
        status: 'excellent',
        message: `Strong improvement (+${change.toFixed(1)} points)`,
        emoji: '🚀'
      };
    } else if (change > 2) {
      return {
        status: 'good',
        message: `Moderate improvement (+${change.toFixed(1)} points)`,
        emoji: '📈'
      };
    } else if (change < -5) {
      return {
        status: 'concern',
        message: `Significant decline (${change.toFixed(1)} points)`,
        emoji: '⚠️'
      };
    } else if (change < -2) {
      return {
        status: 'warning',
        message: `Slight decline (${change.toFixed(1)} points)`,
        emoji: '📉'
      };
    } else {
      return {
        status: 'stable',
        message: 'Quality stable',
        emoji: '➡️'
      };
    }
  }
}
```

### Velocity Analysis

```typescript
interface VelocityAnalyzer {
  analyzeVelocity(sessions: Session[]): VelocityAnalysis {
    const timeSpan = (sessions[sessions.length - 1].date - sessions[0].date) / (24 * 60 * 60 * 1000);

    return {
      sessionsPerWeek: (sessions.length / timeSpan) * 7,
      todosPerWeek: (sumTodoEliminations(sessions) / timeSpan) * 7,
      deliverablesPerWeek: (countDeliverables(sessions) / timeSpan) * 7,
      filesPerSession: countUniqueFiles(sessions) / sessions.length,
      avgSessionDuration: estimateAvgDuration(sessions),
      productivityTrend: calculateProductivityTrend(sessions)
    };
  }

  calculateProductivityTrend(sessions: Session[]): ProductivityTrend {
    const firstHalf = sessions.slice(0, Math.floor(sessions.length / 2));
    const secondHalf = sessions.slice(Math.floor(sessions.length / 2));

    const firstProductivity = calculateProductivityScore(firstHalf);
    const secondProductivity = calculateProductivityScore(secondHalf);

    return {
      direction: secondProductivity > firstProductivity ? 'increasing' : 'decreasing',
      change: ((secondProductivity - firstProductivity) / firstProductivity) * 100,
      firstPeriod: firstProductivity,
      secondPeriod: secondProductivity
    };
  }

  calculateProductivityScore(sessions: Session[]): number {
    // Weighted productivity calculation
    const todoWeight = 0.3;
    const deliverableWeight = 0.4;
    const qualityWeight = 0.3;

    const todoScore = sumTodoEliminations(sessions) / sessions.length;
    const deliverableScore = countDeliverables(sessions) / sessions.length;
    const qualityScore = average(sessions.map(s => s.qualityScore || 0));

    return (
      (todoScore * todoWeight) +
      (deliverableScore * deliverableWeight) +
      (qualityScore * qualityWeight)
    );
  }
}
```

## Retrospective Report Format

### Executive Retrospective Output

```markdown
**Retrospective Period**: [DATE-FROM] to [DATE-TO] ([N] days)
**Sessions Analyzed**: [N] sessions

## Executive Summary
[2-3 paragraph overview of period activity, major themes, and key outcomes]

## Key Metrics
- **Total Sessions**: [N] ([X.X] per week)
- **TODO Eliminations**: [N] ([X.X] per session, [X.X] per week)
- **Files Modified**: [N] unique files
- **Deliverables**: [N] total ([X.X] per session)
- **Agents Used**: [N] distinct agents
- **Avg Quality Score**: [XX]/100

## Trend Analysis
### Quality Trend: [🚀 Improving / ➡️ Stable / 📉 Declining]
- **Period Start**: [XX]/100
- **Period End**: [XX]/100
- **Change**: [+/-X.X] points
- **Assessment**: [Detailed assessment]

### Velocity Trend: [📈 Increasing / ➡️ Stable / 📉 Decreasing]
- **TODOs/Week**: [X.X] (was [X.X], now [X.X])
- **Sessions/Week**: [X.X]
- **Productivity Change**: [+/-XX%]

### Focus Areas
1. **[Domain 1]** - [XX%] of sessions ([N] sessions)
2. **[Domain 2]** - [XX%] of sessions ([N] sessions)
3. **[Domain 3]** - [XX%] of sessions ([N] sessions)

## Top Accomplishments
1. **[DATE]** - [MISSION]: [Key achievement]
2. **[DATE]** - [MISSION]: [Key achievement]
3. **[DATE]** - [MISSION]: [Key achievement]
4. **[DATE]** - [MISSION]: [Key achievement]
5. **[DATE]** - [MISSION]: [Key achievement]

## Session Timeline
```
[DATE-1] ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
│ [AGENT]: [MISSION]
│ ✅ [N] TODOs eliminated
│ 📦 [N] deliverables
│ 💯 Quality: [XX]/100
│
[DATE-2] ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
│ [AGENT]: [MISSION]
│ ✅ [N] TODOs eliminated
│ 📦 [N] deliverables
│ 💯 Quality: [XX]/100
│
[DATE-3] ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
│ [AGENT]: [MISSION]
│ ✅ [N] TODOs eliminated
│ 📦 [N] deliverables
│ 💯 Quality: [XX]/100
```

## Agent Utilization
| Agent | Sessions | TODOs | Deliverables | Avg Quality |
|-------|----------|-------|--------------|-------------|
| [Agent 1] | [N] | [N] | [N] | [XX]/100 |
| [Agent 2] | [N] | [N] | [N] | [XX]/100 |
| [Agent 3] | [N] | [N] | [N] | [XX]/100 |

## Domain Focus Distribution
```
[Domain 1]  ████████████████████ 45% ([N] sessions)
[Domain 2]  ████████████░░░░░░░░ 30% ([N] sessions)
[Domain 3]  ██████░░░░░░░░░░░░░░ 15% ([N] sessions)
[Domain 4]  ████░░░░░░░░░░░░░░░░ 10% ([N] sessions)
```

## Strategic Insights
- **Strength**: [Identified strength based on data]
- **Opportunity**: [Opportunity for improvement]
- **Pattern**: [Observed pattern in work style]
- **Recommendation**: [Forward-looking suggestion]

## Forward-Looking Recommendations
1. [Recommendation based on trends]
2. [Recommendation based on velocity]
3. [Recommendation based on focus areas]
4. [Recommendation based on quality]
5. [Strategic priority for next period]

**Retrospective complete.**
```

## Usage Examples

### Example 1: Last 7 Days (Default)

```bash
> /rebrief

**Retrospective Period**: 2025-11-01 to 2025-11-07 (7 days)
**Sessions Analyzed**: 5 sessions

## Executive Summary
Highly productive week with focus on LLM routing protocol activation and
billing system implementation. Successfully eliminated 18 TODOs across 5
sessions with consistent quality (avg 96/100). Agent utilization balanced
between ARCHER SUPREME and specialist agents. Platform quality maintained
at excellent level with zero compilation errors throughout period.

## Key Metrics
- **Total Sessions**: 5 (5.0 per week)
- **TODO Eliminations**: 18 (3.6 per session, 18.0 per week)
- **Files Modified**: 47 unique files
- **Deliverables**: 23 total (4.6 per session)
- **Agents Used**: 8 distinct agents
- **Avg Quality Score**: 96/100

[... full retrospective continues ...]
```

### Example 2: Last 30 Days

```bash
> /rebrief 30d

**Retrospective Period**: 2025-10-08 to 2025-11-07 (30 days)
**Sessions Analyzed**: 18 sessions

## Executive Summary
Month marked by significant architectural improvements and production readiness
initiatives. LLM routing protocol, billing system, and cache/Redis implementations
completed. TODO elimination velocity strong (78 total). Quality score trending
upward (92→98). Platform transitioned from development to production-ready state.

[... full retrospective continues ...]
```

### Example 3: Specific Date Range

```bash
> /rebrief 2025-11-01..2025-11-07

**Retrospective Period**: 2025-11-01 to 2025-11-07 (7 days)
**Sessions Analyzed**: 5 sessions

[... full retrospective ...]
```

### Example 4: This Month

```bash
> /rebrief this-month

**Retrospective Period**: 2025-11-01 to 2025-11-07 (7 days to date)
**Sessions Analyzed**: 5 sessions

[... full retrospective ...]
```

### Example 5: Last Week

```bash
> /rebrief last-week

**Retrospective Period**: 2025-10-28 to 2025-11-03 (7 days)
**Sessions Analyzed**: 4 sessions

[... full retrospective ...]
```

## ASCII Visualization Support

### Quality Score Trend Chart

```
Quality Score Trend (Last 7 Days)
100 ┤                                    ●
 95 ┤                          ●─────────●
 90 ┤                    ●─────●
 85 ┤              ●─────●
 80 ┤        ●─────●
 75 ┤  ●─────●
 70 ┼───────────────────────────────────────
    11-01  11-02  11-03  11-04  11-05  11-06  11-07

Assessment: 🚀 Strong improvement (+15 points)
```

### TODO Elimination Velocity Chart

```
TODO Eliminations by Session
10 ┤              █
 9 ┤              █
 8 ┤              █
 7 ┤              █
 6 ┤        █     █
 5 ┤        █     █     █
 4 ┤  █     █     █     █
 3 ┤  █     █     █     █     █
 2 ┤  █     █     █     █     █
 1 ┤  █     █     █     █     █
 0 ┼───────────────────────────────
   11-01  11-03  11-04  11-06  11-07

Total: 18 TODOs | Avg: 3.6 per session | Velocity: 18.0 per week
```

## Integration with Context Management

### Session Context Requirements

For retrospective analysis to work optimally, session context files must contain:

1. **Date** in filename: `YYYY-MM-DD-*-session.md`
2. **Mission/Agent** in content
3. **Accomplishments** section
4. **TODO eliminations** section
5. **Deliverables/Files Modified** section
6. **Quality score** (optional but recommended)

### Retrospective Storage

```
.claude/
├── retrospectives/
│   ├── 2025-11-W1-retrospective.md    # Weekly retrospectives
│   ├── 2025-11-retrospective.md       # Monthly retrospectives
│   └── 2025-Q4-retrospective.md       # Quarterly retrospectives
└── session-context/
    └── YYYY-MM-DD-*-session.md        # Source sessions
```

### Auto-Generation Option

```bash
# Generate and save retrospective report
/rebrief 30d --save

# Output:
Retrospective generated and saved to:
.claude/retrospectives/2025-11-retrospective.md
```

## Performance Optimization

### Fast Multi-Session Loading

- **Parallel Loading**: Load multiple session files concurrently
- **Lazy Parsing**: Parse only required sections for metrics
- **Cached Aggregation**: Cache intermediate calculations
- **Incremental Updates**: Update only changed metrics

### Execution Time Targets

- 1-5 sessions: < 1 second
- 6-20 sessions: < 3 seconds
- 21-50 sessions: < 5 seconds
- 50+ sessions: < 10 seconds

## Alert Conditions

### Trend Alerts

```typescript
interface RetrospectiveTrendAlerts {
  checkAlerts(analysis: RetrospectiveAnalysis): Alert[] {
    const alerts = [];

    // Quality declining
    if (analysis.qualityTrend.direction === 'declining' &&
        analysis.qualityTrend.change < -5) {
      alerts.push({
        severity: 'MEDIUM',
        message: `Quality declining (-${Math.abs(analysis.qualityTrend.change)} points)`,
        recommendation: 'Review recent changes and increase testing focus'
      });
    }

    // Velocity declining
    if (analysis.velocityTrend.direction === 'decreasing' &&
        analysis.velocityTrend.change < -20) {
      alerts.push({
        severity: 'LOW',
        message: `Productivity declining (-${Math.abs(analysis.velocityTrend.change)}%)`,
        recommendation: 'Consider smaller tasks or more focused sessions'
      });
    }

    // No sessions in period
    if (analysis.totalSessions === 0) {
      alerts.push({
        severity: 'INFO',
        message: 'No sessions found in specified time range',
        recommendation: 'Adjust time range or check session context files'
      });
    }

    // Low session frequency
    if (analysis.sessionsPerWeek < 2) {
      alerts.push({
        severity: 'LOW',
        message: `Low session frequency (${analysis.sessionsPerWeek.toFixed(1)}/week)`,
        recommendation: 'Consider increasing development cadence'
      });
    }

    return alerts;
  }
}
```

## Comparison with /debrief

| Feature | /debrief | /rebrief |
|---------|----------|----------|
| **Scope** | Single session (latest) | Multiple sessions (range) |
| **Time Range** | Latest only | Flexible (days/weeks/months) |
| **Analysis** | Single session detail | Aggregated trends |
| **Metrics** | Current state | Historical trends |
| **Auto-Execute** | Yes (session start) | No (manual only) |
| **Use Case** | Session restoration | Retrospective analysis |
| **Output Length** | 200-300 words | 300-500 words |
| **Visualizations** | None | ASCII charts |

## Command Registry Entry

```json
{
  "command": "/rebrief",
  "category": "Retrospective Intelligence",
  "priority": "P1",
  "auto_execute": false,
  "description": "Retrospective briefing over time ranges",
  "arguments": [
    {
      "name": "time_range",
      "optional": true,
      "default": "7d",
      "examples": ["7d", "30d", "this-week", "2025-11-01", "2025-11-01..2025-11-07"]
    }
  ],
  "outputs": [
    "executive_retrospective",
    "aggregated_metrics",
    "trend_analysis",
    "recommendations"
  ],
  "integration": {
    "context_management": true,
    "session_analysis": true,
    "trend_intelligence": true
  }
}
```

---

**SUPREME COMMAND NOTE**: This command provides strategic retrospective intelligence for planning, velocity tracking, and continuous improvement. Use `/debrief` for session restoration, `/rebrief` for historical analysis and trend identification across multiple sessions.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
