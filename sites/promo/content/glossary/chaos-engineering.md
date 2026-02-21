+++
title = "Chaos Engineering"
weight = 8
[extra]
category = "architecture"
description = "Controlled failure injection methodology for testing system resilience and validating fault tolerance under adverse conditions."
related_terms = ["circuit-breaker", "supervisor", "fault-tolerance", "let-it-crash", "property-based-testing", "self-healing", "color-teams", "distributed-system", "observability"]
+++

## Definition

Chaos engineering is the discipline of experimenting on a distributed system to build confidence in its ability to withstand turbulent, unexpected conditions in production. Pioneered by Netflix with their Chaos Monkey tool in 2011 and formalized as a discipline through the "Principles of Chaos Engineering" manifesto, the practice applies the scientific method to system resilience: form a hypothesis about steady-state behavior, introduce a controlled perturbation (process crash, network partition, resource exhaustion, clock skew), observe the system's response, and validate or refute the hypothesis. The goal is not to break things randomly but to uncover systemic weaknesses before they manifest as production incidents.

The fundamental insight of chaos engineering is that complex [distributed systems](@/glossary/distributed-system.md) exhibit emergent failure modes that cannot be predicted through code review, unit testing, or architectural analysis alone. A system may handle individual component failures gracefully but collapse when three unrelated failures occur simultaneously. Chaos engineering systematically explores these combinatorial failure spaces, converting unknown unknowns into known quantities with documented mitigations.

Chaos engineering differs from traditional failure testing in scope and philosophy. Failure testing verifies that a specific component handles a specific failure correctly (e.g., "does the [circuit breaker](@/glossary/circuit-breaker.md) trip when the database is unavailable?"). Chaos engineering asks broader questions about system behavior (e.g., "does the system maintain acceptable latency and correctness when 30% of database connections fail intermittently?"). The practice operates in production or production-like environments because staging environments cannot reproduce the full complexity of production traffic patterns, data distributions, and timing relationships.

## Implementation in Prismatic Platform

The Prismatic Platform leverages Erlang/OTP's inherent [fault tolerance](@/glossary/fault-tolerance.md) design as its primary resilience mechanism, but chaos engineering validates that [supervision trees](@/glossary/supervisor.md), circuit breakers, and [self-healing](@/glossary/self-healing.md) mechanisms perform correctly under realistic failure conditions. The [BEAM](@/glossary/beam.md) virtual machine's [let-it-crash](@/glossary/let-it-crash.md) philosophy means that individual process failures are expected and handled through supervision -- chaos engineering validates that the supervision hierarchy restores correct operation within acceptable time bounds.

The [Red Team](@/glossary/red-team.md) (Adversarial Simulation) extends chaos engineering principles into the epistemic domain. Rather than injecting infrastructure failures, the Red Team injects signal noise, drift, contradictions, and confidence manipulation into the [NABLA Infinity](@/glossary/nabla-infinity.md) pipeline to verify that epistemic axioms ([signal plurality](@/glossary/signal-plurality.md), [contradiction preservation](@/glossary/contradiction-preservation.md), [Trinity Gate](@/glossary/trinity-gate.md)) hold under adversarial conditions. This "epistemic chaos engineering" is unique to platforms that make decisions based on uncertain, multi-source intelligence.

## Principles of Chaos Engineering

The five core principles govern how chaos experiments are designed and executed:

| Principle | Description | Prismatic Application |
|-----------|-------------|----------------------|
| **Build Hypothesis** | Define steady-state behavior metrics | Agent response times, quality scores, EASM scan completion |
| **Vary Real-World Events** | Inject realistic failures | Process crashes, network timeouts, ETS table corruption |
| **Run in Production** | Test in real conditions | Production-like staging with realistic data volumes |
| **Automate Continuously** | Run experiments regularly | CI pipeline chaos stages, scheduled resilience tests |
| **Minimize Blast Radius** | Limit failure scope | Per-app chaos, gradual escalation, automatic rollback |

## Failure Injection Categories

Chaos engineering covers multiple failure domains, each targeting different resilience mechanisms:

| Category | Injection Method | Tests | BEAM/OTP Mitigation |
|----------|-----------------|-------|---------------------|
| **Process Failure** | `Process.exit(pid, :kill)` | Supervision restart | [Supervisor](@/glossary/supervisor.md) restart strategies |
| **Network Partition** | Block inter-node traffic | Distributed consensus | `net_kernel` partition handling |
| **Resource Exhaustion** | Spawn millions of processes | Scheduler fairness | BEAM scheduler with reductions |
| **Memory Pressure** | Large ETS table allocation | GC and process isolation | Per-process garbage collection |
| **Clock Skew** | Adjust system clock | Time-dependent logic | Monotonic time APIs |
| **Dependency Failure** | Block external service | Circuit breaker activation | [Circuit Breaker](@/glossary/circuit-breaker.md) pattern |
| **Data Corruption** | Invalid ETS entries | Data validation | Input validation at boundaries |
| **Latency Injection** | Add artificial delays | Timeout handling | GenServer timeout configuration |

## Chaos Experiments for OTP Systems

The BEAM's process model enables fine-grained chaos experiments that would be difficult in thread-based systems:

```elixir
defmodule PrismaticChaos.ProcessKiller do
  @moduledoc "Chaos experiment: randomly kill supervised agent processes."

  @spec run(atom(), non_neg_integer()) :: :ok
  def run(supervisor, kill_count) do
    children = DynamicSupervisor.which_children(supervisor)
    targets = Enum.take_random(children, kill_count)

    for {_, pid, _, _} <- targets do
      Process.exit(pid, :kill)
    end

    # Verify recovery
    Process.sleep(1_000)
    new_children = DynamicSupervisor.which_children(supervisor)

    if length(new_children) >= length(children) - kill_count do
      :ok
    else
      raise "Supervisor failed to restart #{kill_count} processes"
    end
  end
end

defmodule PrismaticChaos.CircuitBreakerTest do
  @moduledoc "Chaos experiment: verify circuit breaker trips under load."

  def run(service_name, failure_rate) do
    # Inject failures at specified rate
    results =
      1..1000
      |> Enum.map(fn _ ->
        if :rand.uniform() < failure_rate do
          inject_failure(service_name)
        else
          normal_request(service_name)
        end
      end)

    # Verify circuit breaker activated
    breaker_state = CircuitBreaker.state(service_name)
    assert breaker_state in [:open, :half_open],
      "Circuit breaker should trip at #{failure_rate * 100}% failure rate"
  end
end
```

## Epistemic Chaos Engineering

The Prismatic Platform extends chaos engineering beyond infrastructure into the epistemic domain -- testing whether the knowledge and decision-making pipeline maintains integrity under adversarial conditions:

| Epistemic Failure | Injection Method | Validates |
|-------------------|-----------------|-----------|
| **Signal Poisoning** | Inject false intelligence signals | [Signal Plurality](@/glossary/signal-plurality.md) axiom |
| **Confidence Manipulation** | Artificially inflate/deflate confidence | [Confidence Threshold](@/glossary/confidence-threshold.md) enforcement |
| **Drift Induction** | Gradually shift baseline values | [Blue Team](@/glossary/blue-team.md) drift detection |
| **Contradiction Injection** | Insert contradictory intelligence | [Contradiction Preservation](@/glossary/contradiction-preservation.md) |
| **Source Compromise** | Simulate compromised OSINT source | [Provenance Mandatory](@/glossary/provenance-mandatory.md) axiom |
| **Salience Hijacking** | Amplify irrelevant signals | [Trinity Gate](@/glossary/trinity-gate.md) filtering |

This is the domain of the [Color Teams](@/glossary/color-teams.md) -- Red Team designs and executes epistemic attacks, Blue Team maintains defensive posture, and Purple Team synthesizes findings into improved resilience.

## Observability During Chaos

Effective chaos experiments require comprehensive [observability](@/glossary/observability.md) to distinguish expected degradation from systemic failure:

| Observable | Tool | Threshold |
|-----------|------|-----------|
| **Process restart rate** | Telemetry + [Metrics](@/glossary/metrics.md) | < 10 restarts/min/supervisor |
| **Response latency** | Phoenix Telemetry | p99 < 500ms during chaos |
| **Error rate** | [Structured Logging](@/glossary/structured-logging.md) | < 5% increase from baseline |
| **Circuit breaker state** | Custom telemetry | Trips within configured threshold |
| **Supervision tree health** | [Observer](@/glossary/observer.md) / LiveDashboard | All supervisors running |
| **ETS table integrity** | Health checks | All tables accessible |
| **Quality score** | Quality Floor Guardian | No drop below 95/100 |

## Chaos Maturity Model

Organizations adopt chaos engineering through progressive maturity levels:

| Level | Description | Prismatic Status |
|-------|-------------|-----------------|
| **Level 0** | No chaos testing | Surpassed |
| **Level 1** | Manual failure injection in dev | Surpassed |
| **Level 2** | Automated chaos in staging | Active |
| **Level 3** | Automated chaos in production | Planned |
| **Level 4** | Continuous chaos with auto-remediation | Target |

The platform's current position at Level 2 means chaos experiments run automatically in staging environments with realistic data, validating that OTP supervision, circuit breakers, and self-healing mechanisms work as designed. The path to Level 3 requires confidence in automatic rollback mechanisms and blast radius containment.

## Integration with Property-Based Testing

[Property-based testing](@/glossary/property-based-testing.md) and chaos engineering are complementary approaches to resilience validation:

| Aspect | Property-Based Testing | Chaos Engineering |
|--------|----------------------|-------------------|
| **Scope** | Function/module level | System/infrastructure level |
| **Input** | Generated data | Injected failures |
| **Validates** | Logical correctness invariants | Operational resilience invariants |
| **Environment** | Test suite | Staging/production |
| **Automation** | Fully automated (StreamData) | Automated with human analysis |
| **BEAM Specific** | Process mailbox properties | Supervision tree recovery |

Together, property-based tests verify that individual components maintain their contracts under arbitrary inputs, while chaos experiments verify that the assembled system maintains its service levels under arbitrary failures.

## Best Practices

**Start with Steady State**: Before running chaos experiments, establish clear metrics defining normal system behavior (response latency percentiles, error rates, throughput). Without a baseline, experiment results are uninterpretable.

**Minimize Blast Radius**: Begin experiments with the smallest possible scope -- a single process, a single node, a single service. Only expand scope after building confidence in the system's recovery capabilities at smaller scales.

**Automate Continuously**: Chaos experiments should run regularly in CI/CD pipelines and scheduled jobs, not just during dedicated testing sessions. Intermittent manual testing misses regressions introduced between sessions.

**Combine with Property-Based Testing**: Use property-based testing for function-level invariant verification and chaos engineering for system-level resilience validation. Together they cover the full spectrum from logical correctness to operational resilience.

**Document Findings**: Every chaos experiment should produce a documented finding -- either confirming the hypothesis (the system handled the failure correctly) or identifying a gap (the system did not recover within acceptable bounds). These findings feed into the platform's resilience backlog.

## Use Cases

- **Supervision Tree Validation**: Verifying that OTP supervisors restart crashed processes within acceptable time bounds across all 90 umbrella applications
- **Circuit Breaker Testing**: Confirming that circuit breakers trip at configured failure thresholds and recover correctly during half-open states
- **Network Partition Simulation**: Testing cluster behavior when nodes lose connectivity, verifying PubSub message delivery and Horde process redistribution
- **Epistemic Chaos**: Red Team injection of false intelligence signals, confidence manipulation, and drift induction to validate NABLA axiom enforcement
- **Deployment Resilience**: Validating that rolling deployments on Fly.io maintain service availability during node restarts
- **Resource Exhaustion**: Testing system behavior under memory pressure and high process counts to verify BEAM scheduler fairness

## Related Concepts

- [Circuit Breaker](@/glossary/circuit-breaker.md) - Fault tolerance pattern validated by chaos testing
- [Supervisor](@/glossary/supervisor.md) - OTP process hierarchy tested under chaos conditions
- [Fault Tolerance](@/glossary/fault-tolerance.md) - System property that chaos engineering validates
- [Let-It-Crash](@/glossary/let-it-crash.md) - OTP philosophy enabling controlled process failure
- [Self-Healing](@/glossary/self-healing.md) - Autonomous recovery validated by chaos experiments
- [Property-Based Testing](@/glossary/property-based-testing.md) - Complementary testing at function level
- [Color Teams](@/glossary/color-teams.md) - Red Team applies adversarial chaos to epistemic systems
- [Distributed System](@/glossary/distributed-system.md) - Primary target of chaos engineering
- [Observability](@/glossary/observability.md) - Monitoring essential during chaos experiments
- [BEAM](@/glossary/beam.md) - VM whose process model enables fine-grained chaos injection

## See Also

- [Architecture](@/architecture/_index.md) - Platform resilience architecture
- [Technologies](@/technologies/_index.md) - Fault tolerance technology stack

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)