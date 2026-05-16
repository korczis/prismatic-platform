---
name: ma-dashboard
description: Launch interactive M&A deal dashboard with real-time progress tracking
argument-hint: [DEAL-ID]
allowed-tools: Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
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

**MANDATORY FIRST ACTION** (binding for `/ma-dashboard`):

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


# /ma-dashboard - M&A Deal Dashboard Command

| Attribute | Value |
|-----------|-------|
| **Classification** | CONFIDENTIAL - STRATEGIC |
| **Operational Authority** | M&A Deal Manager |
| **Mission Type** | Real-Time Deal Monitoring and Visualization |
| **Technology** | Phoenix LiveView + Chart.js |

Launch interactive real-time M&A deal dashboard with comprehensive progress tracking, milestone monitoring, and executive metrics.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Deal ID** | $1 (optional - defaults to all active deals) |
| **Dashboard Type** | Executive Overview / Detailed Workstreams |
| **Real-Time Updates** | ENABLED (15-second refresh) |
| **Access** | Browser-based with authentication |

## M&A Dashboard Command

Launching real-time M&A dashboard for deal: **${1:-all-active-deals}**

### Dashboard Views

#### Executive Overview Dashboard
```
Executive M&A Dashboard:
├── Active Deals Summary
│   ├── Total active deals count
│   ├── Total deal value (aggregate)
│   ├── Deals by phase (pie chart)
│   └── Phase distribution timeline
│
├── Deal Progress Tracking
│   ├── Overall completion percentage
│   ├── Milestone adherence rate
│   ├── Days to target close
│   └── Phase transition timeline
│
├── Key Metrics
│   ├── Average deal cycle time
│   ├── On-time milestone delivery rate
│   ├── Team utilization percentage
│   └── Executive decision pending count
│
├── Risk Dashboard
│   ├── Critical risks across all deals
│   ├── Risk severity distribution
│   ├── Top 5 risks requiring attention
│   └── Risk mitigation status
│
└── Workstream Status
    ├── Financial analysis progress
    ├── Technology assessment progress
    ├── Market intelligence progress
    ├── Risk assessment progress
    └── Integration planning progress
```

#### Deal-Specific Dashboard
```
Individual Deal Dashboard:
├── Deal Header
│   ├── Target company name and logo
│   ├── Deal ID and value
│   ├── Current phase and days in phase
│   └── Target close date and days remaining
│
├── Progress Overview
│   ├── Overall deal progress (0-100%)
│   ├── Milestones completed vs total
│   ├── Workstreams completion status
│   └── Phase progression timeline
│
├── Workstream Detail Cards
│   ├── Financial Analysis
│   │   ├── Completion: {X}%
│   │   ├── Status: {On Track / At Risk / Delayed}
│   │   ├── Owner: {Analyst Name}
│   │   ├── Due: {Date}
│   │   └── Key Findings: {Count}
│   │
│   ├── Technology Assessment
│   │   ├── Completion: {X}%
│   │   ├── Architecture Score: {X}/100
│   │   ├── Security Posture: {Green/Yellow/Red}
│   │   ├── Technical Debt: ${X}M
│   │   └── Integration Complexity: {High/Medium/Low}
│   │
│   ├── Market Intelligence
│   │   ├── Completion: {X}%
│   │   ├── Market Size: ${X}B TAM
│   │   ├── Growth Rate: {X}% CAGR
│   │   ├── Competitive Position: {X}/10
│   │   └── Customer Concentration: {X}%
│   │
│   ├── Risk Assessment
│   │   ├── Completion: {X}%
│   │   ├── Critical Risks: {Count}
│   │   ├── High Risks: {Count}
│   │   ├── Overall Risk Score: {X}/100
│   │   └── Deal-Breaker Risks: {Count}
│   │
│   └── Integration Planning
│       ├── Completion: {X}%
│       ├── Day 1 Readiness: {X}%
│       ├── Synergy NPV: ${X}M
│       ├── Integration Timeline: {X} months
│       └── Integration Cost: ${X}M
│
├── Valuation Dashboard
│   ├── DCF Valuation Range: ${Low}M - ${High}M
│   ├── Multiples Valuation: ${Value}M
│   ├── Precedent Transactions: ${Value}M
│   ├── Weighted Average: ${Value}M
│   ├── Synergy NPV: ${Value}M
│   └── Recommended Deal Value: ${Value}M
│
├── Risk Matrix Heatmap
│   ├── Financial Risks: {Critical/High/Medium/Low counts}
│   ├── Operational Risks: {Critical/High/Medium/Low counts}
│   ├── Technology Risks: {Critical/High/Medium/Low counts}
│   ├── Market Risks: {Critical/High/Medium/Low counts}
│   └── Regulatory Risks: {Critical/High/Medium/Low counts}
│
├── Team & Resource Dashboard
│   ├── Team members assigned
│   ├── Workload distribution (bar chart)
│   ├── Capacity utilization percentage
│   └── Resource bottlenecks
│
└── Timeline & Milestones
    ├── Gantt chart of all milestones
    ├── Critical path identification
    ├── Milestone status (completed/in-progress/pending)
    └── Days ahead/behind schedule
```

#### Portfolio Dashboard (All Deals)
```
M&A Portfolio Dashboard:
├── Portfolio Summary
│   ├── Total deals in pipeline: {Count}
│   ├── Total deal value: ${Value}B
│   ├── Average deal size: ${Value}M
│   ├── Deals by industry (pie chart)
│   └── Deals by geography (map)
│
├── Deal Funnel
│   ├── Preliminary: {Count} deals
│   ├── Due Diligence: {Count} deals
│   ├── Valuation: {Count} deals
│   ├── Negotiation: {Count} deals
│   └── Closing: {Count} deals
│
├── Performance Metrics
│   ├── Average time to close: {X} days
│   ├── Deal success rate: {X}%
│   ├── On-time delivery rate: {X}%
│   ├── Synergy realization rate: {X}%
│   └── Valuation accuracy: ±{X}%
│
├── Resource Utilization
│   ├── Financial analysts: {X}% utilized
│   ├── Tech assessors: {X}% utilized
│   ├── Market analysts: {X}% utilized
│   ├── Risk assessors: {X}% utilized
│   └── Integration planners: {X}% utilized
│
└── Upcoming Milestones
    ├── This week: {Count} milestones
    ├── Next week: {Count} milestones
    ├── This month: {Count} milestones
    └── At-risk milestones: {Count}
```

### Dashboard Components

#### Real-Time Progress Tracking
```elixir
# Phoenix LiveView real-time updates
defmodule PrismaticWeb.MaDashboardLive do
  use PrismaticWeb, :live_view

  def mount(%{"deal_id" => deal_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to deal updates
      PrismaticPresales.MA.DealManager.subscribe(deal_id)

      # Schedule periodic refresh (every 15 seconds)
      :timer.send_interval(15_000, self(), :refresh)
    end

    {:ok, assign(socket, deal: load_deal_data(deal_id))}
  end

  def handle_info({:deal_updated, deal}, socket) do
    {:noreply, assign(socket, deal: deal)}
  end

  def handle_info(:refresh, socket) do
    {:noreply, assign(socket, deal: load_deal_data(socket.assigns.deal.id))}
  end
end
```

#### Interactive Visualizations
```javascript
// Chart.js integration for real-time charts
const progressChart = new Chart(ctx, {
  type: 'doughnut',
  data: {
    labels: ['Completed', 'In Progress', 'Pending'],
    datasets: [{
      data: [60, 25, 15],
      backgroundColor: ['#10b981', '#f59e0b', '#6b7280']
    }]
  },
  options: {
    responsive: true,
    animation: {
      animateRotate: true,
      animateScale: true
    }
  }
});

// Real-time updates via Phoenix LiveView hooks
window.addEventListener("phx:update-progress", (e) => {
  progressChart.data.datasets[0].data = e.detail.progress;
  progressChart.update();
});
```

#### Milestone Gantt Chart
```html
<div class="gantt-chart" phx-update="ignore">
  <!-- Gantt chart using Chart.js or custom SVG -->
  <div class="timeline">
    <%= for milestone <- @deal.milestones do %>
      <div class="milestone <%= milestone.status %>"
           style="left: <%= milestone.start_percentage %>%;
                  width: <%= milestone.duration_percentage %>%;">
        <span class="milestone-name"><%= milestone.name %></span>
        <span class="milestone-date"><%= milestone.deadline %></span>
      </div>
    <% end %>
  </div>
</div>
```

### Dashboard Features

#### 1. Real-Time Updates
```yaml
real_time_features:
  push_notifications:
    - Milestone completed
    - Phase transition
    - Risk escalation
    - Report generated

  auto_refresh:
    interval: "15 seconds"
    components:
      - Progress percentages
      - Workstream status
      - Team workload
      - Risk matrix

  live_collaboration:
    - Multi-user viewing
    - Synchronized updates
    - Activity feed
    - Comment threads
```

#### 2. Interactive Drill-Down
```yaml
drill_down_capabilities:
  workstream_detail:
    click: "Workstream card"
    shows: "Detailed workstream progress and findings"

  risk_detail:
    click: "Risk item in matrix"
    shows: "Risk description, impact, mitigation plan"

  milestone_detail:
    click: "Milestone in timeline"
    shows: "Milestone status, blockers, dependencies"

  team_member_detail:
    click: "Team member name"
    shows: "Workload, assignments, availability"
```

#### 3. Customizable Views
```yaml
customization_options:
  filters:
    - By phase (preliminary, due diligence, valuation, etc.)
    - By workstream (financial, technical, market, etc.)
    - By risk severity (critical, high, medium, low)
    - By timeline (this week, this month, this quarter)

  sorting:
    - By deal value (ascending/descending)
    - By target close date (ascending/descending)
    - By progress percentage (ascending/descending)
    - By risk score (ascending/descending)

  export:
    - PDF snapshot
    - Excel data export
    - CSV data export
    - Email scheduled reports
```

### Dashboard URLs

```yaml
dashboard_routes:
  portfolio_overview: "/ma/dashboard"
  deal_specific: "/ma/dashboard/:deal_id"
  executive_summary: "/ma/dashboard/:deal_id/executive"
  workstreams: "/ma/dashboard/:deal_id/workstreams"
  risks: "/ma/dashboard/:deal_id/risks"
  timeline: "/ma/dashboard/:deal_id/timeline"
  team: "/ma/dashboard/:deal_id/team"
  valuation: "/ma/dashboard/:deal_id/valuation"
```

### Elixir Integration

```elixir
# Launch dashboard for specific deal
PrismaticPresales.MA.DealManager.launch_dashboard(deal_id)

# Get dashboard data
{:ok, dashboard_data} = PrismaticPresales.MA.DealManager.get_dashboard_data(deal_id)

# Subscribe to real-time updates
PrismaticPresales.MA.DealManager.subscribe(deal_id)

# Generate dashboard snapshot
{:ok, snapshot_path} = PrismaticPresales.MA.DealManager.generate_dashboard_snapshot(
  deal_id,
  format: :pdf
)
```

### Usage Examples

```bash
# Launch dashboard for specific deal
/ma-dashboard deal_ma_2025_001

# Launch portfolio dashboard (all deals)
/ma-dashboard

# Launch with specific view
/ma-dashboard deal_ma_2025_001 --view executive

# Launch with filters
/ma-dashboard --phase due_diligence --industry technology

# Generate PDF snapshot
/ma-dashboard deal_ma_2025_001 --snapshot --format pdf
```

### Access Control

```yaml
role_based_access:
  executive:
    access:
      - Portfolio overview
      - Executive summaries
      - High-level metrics
      - Risk dashboards
    restrictions: []

  deal_manager:
    access:
      - All deal dashboards
      - Detailed workstream data
      - Team management
      - Timeline editing
    restrictions: []

  analyst:
    access:
      - Assigned deal dashboards
      - Own workstream details
      - Task management
    restrictions:
      - Cannot view other analysts' work
      - Cannot edit milestones

  stakeholder:
    access:
      - Read-only deal dashboards
      - Executive summaries
      - Progress tracking
    restrictions:
      - No editing capabilities
      - No access to detailed financials
```

### Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Dashboard Uptime** | 99%+ | Availability monitoring |
| **Real-Time Update Latency** | <5 seconds | Update propagation time |
| **User Engagement** | 80%+ | Daily active users |
| **Data Accuracy** | 100% | Data validation checks |

### Integration with Other Commands

- **/ma-create**: Dashboard auto-launches on deal creation
- **/ma-analyze**: Dashboard updates with analysis progress
- **/ma-report**: Reports accessible from dashboard
- **/ma-status**: CLI view of dashboard metrics

---

## Command Execution

Launching real-time M&A dashboard with Phoenix LiveView...

**Deal ID**: ${1:-all-active-deals}
**Dashboard URL**: http://localhost:4000/ma/dashboard/${1:-}
**Real-Time Updates**: ENABLED (15-second refresh)
**Access**: Browser-based with authentication

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
