+++
title = "Self-Healing"
weight = 8
[extra]
category = "architecture"
description = "Autonomous fault recovery system that detects, diagnoses, and corrects system issues without human intervention."
related_terms = ["seadf", "cascade", "quality-floor-guardian", "supervisor", "chaos-engineering", "autoheal", "autoevolve", "fault-tolerance", "let-it-crash", "circuit-breaker", "observability"]
+++

## Definition

Self-Healing in the Prismatic Platform refers to autonomous systems that detect degradation or failure, diagnose root causes, and apply corrective actions without human intervention. This extends far beyond OTP's basic supervisor restart strategy to encompass application-level healing: automatic quality debt elimination, configuration drift correction, dependency update resolution, performance optimization, and ecosystem-wide recovery patterns.

The concept draws from biological systems, where organisms repair wounds, fight infections, and adapt to environmental stressors without conscious direction. The immune system does not wait for external instruction to attack a pathogen -- it detects, classifies, and responds autonomously. Similarly, Prismatic's self-healing infrastructure detects degradation through [observability](@/glossary/observability.md) signals, classifies the issue through diagnostic agents, and applies corrective patterns without human intervention.

Self-healing operates at three distinct levels: **process-level** (OTP restarts via [supervisors](@/glossary/supervisor.md)), **application-level** (auto-evolution through [SEADF](@/glossary/seadf.md)), and **platform-level** (ecosystem healing across all 90+ umbrella applications). Each level handles progressively larger-scope failures, and they compose hierarchically -- a process-level restart that fails escalates to application-level recovery, which in turn can trigger platform-level healing if the application-level intervention is insufficient.

## The 5-Level Healing Model

The SEADF Enhanced Healing subsystem defines five discrete healing levels, each representing an escalating intervention strategy. The levels are ordered by both scope of intervention and risk of side effects -- lower levels are attempted first, with escalation to higher levels only when simpler interventions fail.

| Level | Name | Scope | Intervention | Recovery Time | Risk |
|-------|------|-------|--------------|---------------|------|
| **L1** | Restart | Single process | Supervisor restarts crashed process with clean state | Milliseconds | Minimal |
| **L2** | Reconnect | Connection/session | Re-establish failed connections to external services | Seconds | Low |
| **L3** | Reconfigure | Application config | Adjust configuration parameters to adapt to current conditions | Seconds | Medium |
| **L4** | Rebuild | Application state | Reconstruct application state from persistent storage | Minutes | Medium-High |
| **L5** | Escalate | Cross-application | Coordinate recovery across multiple applications with dependency awareness | Minutes | High |

The healing levels map to progressively deeper system understanding. L1 requires no diagnosis -- a crashed process is simply restarted. L2 requires connection-level diagnosis -- which connection failed and how to re-establish it. L3 requires configuration analysis -- what parameter change would prevent the recurrence. L4 requires state reconstruction -- rebuilding an application's in-memory state from durable storage. L5 requires ecosystem understanding -- which applications depend on the failing component and how to coordinate their recovery.

## OTP Supervision Tree Foundation

All self-healing in the Prismatic Platform builds on the foundation of OTP [supervision trees](@/glossary/supervisor.md). The supervisor hierarchy provides the L1 healing layer automatically: when a GenServer crashes, its supervisor restarts it according to the configured strategy.

```elixir
defmodule PrismaticAgents.AgentPoolSupervisor do
  @moduledoc """
  Supervises a pool of agent processes with self-healing restart strategy.
  Uses rest_for_one to ensure dependent agents restart in correct order.
  """
  use Supervisor

  @max_restarts 5
  @max_seconds 30

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(opts) do
    children = [
      {PrismaticAgents.AgentRegistry, []},
      {PrismaticAgents.AgentScheduler, [registry: PrismaticAgents.AgentRegistry]},
      {PrismaticAgents.AgentExecutor, [scheduler: PrismaticAgents.AgentScheduler]}
    ]

    Supervisor.init(children,
      strategy: :rest_for_one,
      max_restarts: @max_restarts,
      max_seconds: @max_seconds
    )
  end
end
```

The three restart strategies serve different self-healing needs:

- **one_for_one**: Independent processes. A cache process crashing does not affect unrelated worker processes. Each is restarted individually.
- **rest_for_one**: Ordered dependencies. If the AgentRegistry crashes above, both the AgentScheduler and AgentExecutor (which depend on it) are restarted as well.
- **one_for_all**: Tightly coupled processes. If any process in a coordinated group fails, all are restarted to ensure consistent state.

The `max_restarts` / `max_seconds` configuration acts as an escalation trigger. If a process crashes more than 5 times in 30 seconds, the supervisor itself crashes, propagating the failure upward to the next supervision level. This escalation is intentional: rapid repeated crashes indicate a systemic issue that simple restart cannot resolve, triggering higher-level healing.

## The Autoheal System

The [autoheal](@/glossary/autoheal.md) system provides the L2-L4 healing capabilities through the `mix autoheal.cycle` command. A healing cycle performs a structured sequence of operations:

1. **Baseline Capture**: Record current platform state including quality metrics, test results, compilation warnings, and [Dialyzer](@/glossary/dialyzer.md) findings. This baseline enables before/after comparison.

2. **Degradation Detection**: Compare current state against the quality floor (maintained by the Quality Floor Guardian). Identify specific regressions: new compilation warnings, new Dialyzer violations, Credo regressions, test failures.

3. **Root Cause Analysis**: For each detected degradation, analyze the most likely cause. Is it a new dependency introducing warnings? A configuration drift? A code change that introduced a regression?

4. **Pattern Application**: Apply [CASCADE](@/glossary/cascade.md) patterns to address identified issues. CASCADE patterns are proven, automated transformations that eliminate specific quality debt categories (Type Mismatch, Dead Code, Empty Check, Timer Replacement, Nuclear Cache).

5. **Validation**: After pattern application, re-run the quality gates to verify that the healing was effective. If the intervention introduced new issues, it is rolled back.

6. **Report**: Generate a healing report documenting what was detected, what was attempted, and what was achieved. This report feeds into the platform's [structured logging](@/glossary/structured-logging.md) for trend analysis.

## Telemetry-Driven Detection

Self-healing requires continuous monitoring to detect issues before they become catastrophic. The platform uses Erlang's built-in telemetry infrastructure combined with custom health metrics to maintain awareness of system state.

| Signal Category | Metrics Monitored | Detection Threshold | Healing Response |
|----------------|-------------------|---------------------|------------------|
| **Process Health** | Restart count, message queue depth, memory usage | >3 restarts/min, >1000 messages, >100MB | L1-L2 intervention |
| **Quality Metrics** | Compilation warnings, Dialyzer violations, Credo issues | Any increase from baseline | L3-L4 CASCADE patterns |
| **Performance** | Response latency, throughput, error rate | >2x baseline latency, >1% error rate | L2-L3 reconfiguration |
| **Resource Usage** | CPU, memory, disk, connection pool | >80% utilization sustained | L3 reconfiguration |
| **Dependencies** | External API response time, database query latency | >5s response, connection failures | L2 reconnect with [circuit breaker](@/glossary/circuit-breaker.md) |

The Quality Floor Guardian continuously monitors quality metrics and triggers healing at specific thresholds:

- **100-99%** quality score: OPTIMAL. Monitor only. No intervention needed.
- **98-99%**: WARNING. Alert generated. Investigation triggered. Preventive healing considered.
- **95-98%**: CRITICAL. Auto-evolution trigger. Healing cycle initiated automatically.
- **Below 95%**: EMERGENCY. Commits blocked. Immediate healing required. Escalation to L5.

## Circuit Breakers and Cascade Prevention

[Circuit breakers](@/glossary/circuit-breaker.md) are the self-healing system's first line of defense against cascade failures. When an external dependency begins failing, the circuit breaker opens to prevent the failure from propagating through the system. This is a form of self-healing through isolation -- the system heals itself by cutting off the source of damage.

The SessionLifecycle GenServer demonstrates this pattern. Its circuit breaker opens after 3 consecutive hook failures and auto-resets after 60 seconds. During the open period, hook execution is skipped entirely rather than repeatedly failing and consuming resources. After 60 seconds, the half-open state allows a single test execution to determine if the dependency has recovered.

Circuit breakers compose with supervision trees to create multi-layered self-healing. A circuit breaker protects against slow external failures (timeouts, degraded responses), while the supervision tree protects against fast internal failures (crashes, exceptions). Together, they cover the full spectrum of failure modes.

## Relationship to Let-It-Crash Philosophy

Self-healing and the [let-it-crash](@/glossary/let-it-crash.md) philosophy are complementary rather than contradictory. Let-it-crash says: "Do not defensively guard against every possible error. Let processes crash and let supervisors handle recovery." Self-healing extends this to: "Beyond simple process restarts, apply intelligent recovery strategies based on failure patterns."

The key insight is that let-it-crash handles **individual process failures** (a GenServer crashes due to unexpected input), while self-healing handles **systemic degradation** (quality metrics declining across multiple applications, configuration drift accumulating over time, external dependencies degrading gradually). Let-it-crash is a binary response (crash or not), while self-healing is a graduated response (5 levels of increasing intervention).

In practice, the platform's self-healing system relies on let-it-crash as its foundation. Process-level crashes are the most common failure mode and are handled by OTP supervision without any custom logic. Self-healing logic activates only for failures that supervision alone cannot resolve: quality regressions that are not caused by crashes, configuration drift that accumulates slowly, and performance degradation that does not trigger process crashes.

## SEADF Integration

The [SEADF](@/glossary/seadf.md) (Self-Evolving Autonomous Discovery Framework) provides the coordination layer for self-healing across the platform. SEADF's Enhanced Healing subsystem is one of seven SEADF subsystems, and it interacts with the others to provide holistic platform health management:

- **Scanner Subsystem**: Detects new patterns and anomalies that may require healing
- **Pipeline Subsystem**: Processes healing candidates through validation stages
- **Quality Guardian**: Maintains quality floor and triggers healing when thresholds are breached
- **Knowledge Sync**: Shares healing patterns across sessions for continuous improvement
- **Cross-Domain Innovator**: Applies healing patterns from one domain to similar issues in other domains
- **Autonomous Reporter**: Generates healing reports for trend analysis and human review
- **Enhanced Healing**: Coordinates the 5-level healing model described above

The `mix autoheal.cycle` command invokes the Enhanced Healing subsystem directly, but healing can also be triggered automatically by the Quality Guardian when thresholds are breached, by the Scanner when anomalies are detected, or by the Cross-Domain Innovator when a pattern match suggests preventive healing would be beneficial.

## Autoevolve and Continuous Improvement

Self-healing addresses current failures, while [autoevolve](@/glossary/autoevolve.md) addresses future resilience. The two systems work in tandem: autoheal fixes what is broken, autoevolve improves the platform to prevent similar breakages in the future.

The `mix autoevolve.mega` command performs a comprehensive evolution scan that goes beyond healing:

1. Identifies patterns that could be extracted into reusable abstractions
2. Detects code that could benefit from OTP patterns not currently applied
3. Suggests [typespec](@/glossary/typespec.md) additions for functions lacking type documentation
4. Recommends test coverage improvements for under-tested modules
5. Proposes architectural improvements based on usage patterns

Autoevolve is the platform's immune memory -- where autoheal fights the current infection, autoevolve develops antibodies for future infections.

## Related Terms

- [SEADF](@/glossary/seadf.md) -- Framework containing the Enhanced Healing subsystem
- [CASCADE](@/glossary/cascade.md) -- Automated patterns applied during healing cycles
- [Autoheal](@/glossary/autoheal.md) -- Mix task triggering healing cycles
- [Autoevolve](@/glossary/autoevolve.md) -- Companion system for continuous improvement
- [Supervisor](@/glossary/supervisor.md) -- OTP behavior providing L1 process restart healing
- [Fault Tolerance](@/glossary/fault-tolerance.md) -- System property that self-healing maintains
- [Let It Crash](@/glossary/let-it-crash.md) -- Philosophy that self-healing extends beyond process restarts
- [Circuit Breaker](@/glossary/circuit-breaker.md) -- Pattern preventing cascade failures during healing
- [Observability](@/glossary/observability.md) -- Monitoring infrastructure enabling degradation detection
- [Chaos Engineering](@/glossary/chaos-engineering.md) -- Testing methodology that validates self-healing effectiveness
- [Process Isolation](@/glossary/process-isolation.md) -- Memory isolation enabling safe crash-and-restart
- [Structured Logging](@/glossary/structured-logging.md) -- Logging system recording healing events

## See Also

- [Architecture](@/architecture/_index.md) -- Platform resilience architecture
- [Technologies](@/technologies/_index.md) -- BEAM VM and OTP self-healing capabilities
- [Capabilities](@/capabilities/_index.md) -- Platform autonomous operation capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)