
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

**MANDATORY FIRST ACTION** (binding for `/aiad-dashboard`):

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


# /aiad-dashboard - Real-Time AIAD Intelligence Command Center

**Command**: `/aiad-dashboard`
**Authority**: SUPREME AIAD INTELLIGENCE
**Classification**: STRATEGIC INTELLIGENCE | REAL-TIME MONITORING
**Version**: 1.0.0 (Revolutionary - Live Intelligence System)

## Command Specification

```yaml
command-spec:
  name: /aiad-dashboard
  version: 1.0.0
  aiad_version: 1.0.0
  description: >
    Revolutionary command providing real-time intelligence dashboard for the
    entire AIAD ecosystem with live metrics, cross-domain coordination tracking,
    agent performance monitoring, and evolutionary progress visualization.

  category: intelligence
  domain: aiad

  parameters:
    - name: domain
      type: enum
      required: false
      values: [agents, commands, workflows, all]
      default: all
      description: Domain to display in dashboard
      flag: --domain
    - name: detailed
      type: boolean
      required: false
      default: false
      description: Show detailed metrics
      flag: --detailed
    - name: realtime
      type: boolean
      required: false
      default: false
      description: Enable real-time refresh
      flag: --realtime
    - name: refresh-interval
      type: integer
      required: false
      default: 5
      description: Refresh interval in seconds (requires --realtime)
      flag: --refresh-interval

  agent: aiad-dashboard-commander.agent.md
  classification: STRATEGIC_COMMAND

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Purpose

Revolutionary command providing real-time intelligence dashboard for the entire AIAD ecosystem with live metrics, cross-domain coordination tracking, agent performance monitoring, and evolutionary progress visualization.

## Command Syntax

```bash
# Full Intelligence Dashboard
/aiad-dashboard [--domain <domain>] [--detailed] [--realtime]

# Domain-Specific Views
/aiad-dashboard --domain agents [--performance] [--coordination]
/aiad-dashboard --domain commands [--usage-stats] [--success-rate]
/aiad-dashboard --domain workflows [--execution] [--bottlenecks]

# Real-Time Monitoring
/aiad-dashboard --realtime [--refresh-interval <seconds>]
/aiad-dashboard --alerts [--severity <level>]

# Performance Analysis
/aiad-dashboard --performance [--trends] [--comparison]
/aiad-dashboard --health [--deep-analysis] [--recommendations]
```

## Dashboard Components

### 1. **Ecosystem Overview** (Live Metrics)
- **Agent Performance**: Success rates, response times, coordination efficiency
- **Command Usage**: Execution frequency, failure rates, optimization opportunities
- **Workflow Health**: Pipeline success, bottleneck identification, throughput metrics
- **Cross-Domain Coordination**: Mycelial propagation success, network health

### 2. **Real-Time Intelligence Feed**
- **Active Operations**: Currently executing agents, workflows, commands
- **Performance Alerts**: Degradation warnings, optimization opportunities
- **Evolution Tracking**: Quality improvements, pattern propagation success
- **Resource Utilization**: Memory, CPU, network usage across AIAD processes

### 3. **Strategic Intelligence**
- **Capability Gaps**: Missing agents, under-optimized workflows
- **Coordination Patterns**: Successful multi-agent patterns, failure modes
- **Evolution Opportunities**: High-impact improvements, low-effort wins
- **Compliance Status**: Quality gates, security requirements, documentation

### 4. **Predictive Analytics**
- **Performance Trends**: 7-day, 30-day performance trajectory
- **Capacity Planning**: Resource requirements, scaling recommendations
- **Failure Prediction**: Early warning system for degradation
- **Optimization Recommendations**: AI-powered improvement suggestions

## Implementation Architecture

```elixir
# Real-time dashboard GenServer
defmodule AIAD.IntelligenceDashboard do
  use GenServer

  # Live metrics collection
  def collect_ecosystem_metrics do
    %{
      agents: %{
        total: 1_090,
        active: 1_090,
        avg_response_time: 23.4,
        success_rate: 98.7,
        coordination_efficiency: 94.2
      },
      commands: %{
        total: 225,
        executed_today: 456,
        success_rate: 99.1,
        avg_execution_time: 342
      },
      workflows: %{
        active_pipelines: 12,
        completion_rate: 96.8,
        bottleneck_count: 3,
        throughput_ops_min: 234
      },
      mycelial_networks: %{
        health_score: 97.3,
        active_propagations: 15,
        cross_domain_success: 92.1,
        emergence_detected: 4
      }
    }
  end
end
```

## Quality Gates & Integration

- **Zero Performance Impact**: Dashboard runs in isolated process pool
- **Real-Time Accuracy**: <100ms metric collection, <500ms dashboard refresh
- **Security Compliance**: No sensitive data exposure, audit trail
- **Cross-Editor Support**: Available in Claude Code, Zed, Aide

## Success Metrics

- ✅ **Visibility**: 100% AIAD ecosystem coverage with real-time metrics
- ✅ **Performance**: <100ms response time for all dashboard operations
- ✅ **Actionability**: 90%+ recommendations lead to measurable improvements
- ✅ **Adoption**: Daily usage by development teams for optimization

---

**Next Level AIAD Intelligence**: Revolutionary real-time visibility into the entire AIAD ecosystem enabling data-driven optimization and strategic decision making.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
