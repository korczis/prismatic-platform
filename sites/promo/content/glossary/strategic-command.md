+++
title = "Strategic Command"
weight = 15
[extra]
description = "L4 Multi-domain coordination agent tier for cross-cutting operations"
category = "agents"
related_terms = ["agent-tier", "tactical-execution", "supreme-commander", "aiad", "archer-supreme"]
+++

## Definition and Overview

Strategic Command is the L4 agent tier responsible for multi-domain coordination and cross-cutting operational management within the Prismatic Platform's agent hierarchy. L4 agents bridge the gap between L2-L3 domain specialists who operate within focused areas and L5 Supreme agents who provide platform-wide authority. They manage complex workflows that span application boundaries, coordinate between specialist teams, and serve as the escalation gateway to Supreme authority when operations exceed their defined scope.

In military and organizational theory, strategic command sits between tactical execution (the hands-on specialists) and supreme command (the ultimate authority). This middle tier is critical because most real-world operations cross domain boundaries: a security improvement involves quality gates, code changes, testing, deployment, and monitoring -- no single specialist domain covers all these aspects. Without strategic coordination, domain specialists optimize locally but fail to deliver integrated outcomes.

The Prismatic Platform's agent hierarchy consists of five tiers, with L4 Strategic Command serving as the coordination hub:

| Tier | Level | Count | Role | Scope |
|------|-------|-------|------|-------|
| L1 | Assistant | ~50 | Basic task execution | Single function |
| L2 | Specialist | ~250 | Domain expertise | Single domain |
| L3 | Commander | ~80 | Team coordination | Single team |
| L4 | Strategic | ~20 | Multi-domain coordination | Cross-domain |
| L5 | Supreme | ~4 | Platform-wide authority | Entire platform |

Strategic Command agents represent approximately 5% of the agent fleet but handle the most operationally complex scenarios because they must understand multiple domains well enough to coordinate between them effectively.

## Technical Deep Dive

### L4 Agent Classification

L4 agents are classified based on their coordination scope and authority boundaries:

```elixir
defmodule PrismaticAgents.Tier.StrategicCommand do
  @moduledoc """
  L4 Strategic Command agent tier.
  Coordinates multi-domain operations and manages escalation.
  """

  @type l4_agent :: %{
    call_sign: String.t(),
    tier: :l4_strategic,
    coordination_domains: [atom()],
    authority_scope: authority_scope(),
    escalation_target: module(),
    subordinate_teams: [atom()]
  }

  @type authority_scope :: %{
    can_coordinate: [atom()],
    can_override: [atom()],
    must_escalate: [atom()],
    max_resource_allocation: non_neg_integer()
  }

  @spec classify_operation(map()) :: {:l4_strategic, map()} | {:escalate, :l5_supreme}
  def classify_operation(operation) do
    domains = identify_domains(operation)

    cond do
      length(domains) <= 1 ->
        {:delegate, :l3_commander, List.first(domains)}

      length(domains) <= 4 and within_authority?(operation) ->
        {:l4_strategic, %{
          domains: domains,
          coordination_plan: plan_coordination(domains),
          estimated_complexity: estimate_complexity(operation)
        }}

      true ->
        {:escalate, :l5_supreme}
    end
  end

  defp within_authority?(operation) do
    not requires_platform_override?(operation) and
      not involves_critical_infrastructure?(operation) and
      estimated_impact(operation) < :high
  end
end
```

### Multi-Domain Coordination Engine

The core capability of L4 agents is orchestrating work across multiple domain-specific teams:

```elixir
defmodule PrismaticAgents.StrategicCommand.Coordinator do
  @moduledoc """
  Orchestrates multi-domain operations by decomposing high-level
  objectives into domain-specific tasks and managing their execution.
  """

  use GenServer

  @type coordination_plan :: %{
    objective: String.t(),
    domains: [atom()],
    phases: [phase()],
    dependencies: [{atom(), atom()}],
    timeout: non_neg_integer()
  }

  @type phase :: %{
    name: atom(),
    domain: atom(),
    tasks: [task()],
    depends_on: [atom()],
    status: :pending | :active | :completed | :failed
  }

  @type task :: %{
    id: String.t(),
    domain: atom(),
    agent: module(),
    action: atom(),
    args: map(),
    status: :pending | :running | :completed | :failed
  }

  @spec execute_plan(coordination_plan()) :: {:ok, map()} | {:error, term()}
  def execute_plan(plan) do
    GenServer.call(__MODULE__, {:execute, plan}, plan.timeout)
  end

  @impl true
  def handle_call({:execute, plan}, _from, state) do
    result =
      plan.phases
      |> topological_sort(plan.dependencies)
      |> Enum.reduce_while({:ok, %{}}, fn phase, {:ok, results} ->
        case execute_phase(phase, results) do
          {:ok, phase_result} ->
            {:cont, {:ok, Map.put(results, phase.name, phase_result)}}

          {:error, reason} ->
            handle_phase_failure(phase, reason, results)
        end
      end)

    {:reply, result, state}
  end

  defp execute_phase(phase, previous_results) do
    phase.tasks
    |> Task.async_stream(fn task ->
      context = build_context(task, previous_results)
      apply(task.agent, task.action, [context | Map.to_list(task.args)])
    end, max_concurrency: 4, timeout: 30_000)
    |> Enum.reduce({:ok, []}, fn
      {:ok, {:ok, result}}, {:ok, acc} -> {:ok, [result | acc]}
      {:ok, {:error, reason}}, _acc -> {:error, reason}
      {:exit, reason}, _acc -> {:error, {:task_exit, reason}}
    end)
  end
end
```

### Escalation Protocol

L4 agents follow a defined escalation protocol for operations exceeding their authority:

```elixir
defmodule PrismaticAgents.StrategicCommand.EscalationProtocol do
  @moduledoc """
  Manages escalation from L4 Strategic Command to L5 Supreme agents.
  Defines clear criteria for when operations must be escalated.
  """

  @type escalation_reason ::
    :authority_exceeded
    | :critical_infrastructure
    | :platform_override_needed
    | :cross_cutting_impact
    | :emergency_situation

  @escalation_criteria [
    {:authority_exceeded, "Operation requires override of more than 4 domain restrictions"},
    {:critical_infrastructure, "Operation modifies supervision trees, release config, or deployment"},
    {:platform_override_needed, "Operation requires bypassing quality gates or safety checks"},
    {:cross_cutting_impact, "Operation impacts more than 50% of umbrella applications"},
    {:emergency_situation, "Operation is triggered by EMERGENCY enforcement level"}
  ]

  @spec should_escalate?(map()) :: {:escalate, escalation_reason()} | :proceed
  def should_escalate?(operation) do
    case Enum.find(@escalation_criteria, fn {_reason, _desc} ->
      matches_criterion?(operation)
    end) do
      {reason, _desc} -> {:escalate, reason}
      nil -> :proceed
    end
  end

  @spec escalate_to_supreme(map(), escalation_reason()) :: {:ok, term()} | {:error, term()}
  def escalate_to_supreme(operation, reason) do
    :telemetry.execute(
      [:prismatic, :agents, :escalation],
      %{},
      %{from: :l4_strategic, to: :l5_supreme, reason: reason}
    )

    PrismaticAgents.SupremeCommander.handle_escalation(operation, reason)
  end
end
```

### Cross-Team Synthesis

L4 agents coordinate between Color Teams when operations require input from multiple security perspectives:

```elixir
defmodule PrismaticAgents.StrategicCommand.CrossTeamSynthesis do
  @moduledoc """
  Coordinates cross-team operations between Color Teams.
  Ensures findings from different teams are synthesized coherently.
  """

  @spec coordinate_security_audit(String.t()) :: {:ok, audit_result()} | {:error, term()}
  def coordinate_security_audit(target) do
    # Phase 1: Red Team adversarial assessment
    red_task = Task.async(fn ->
      PrismaticDark.Red.Commander.assess(target)
    end)

    # Phase 2: Blue Team defensive posture
    blue_task = Task.async(fn ->
      PrismaticDark.Blue.Commander.assess(target)
    end)

    # Phase 3: White Team formal verification
    white_task = Task.async(fn ->
      PrismaticDark.White.Commander.verify(target)
    end)

    # Collect results with timeouts
    red_result = Task.await(red_task, 60_000)
    blue_result = Task.await(blue_task, 60_000)
    white_result = Task.await(white_task, 60_000)

    # Phase 4: Purple Team synthesis
    PrismaticDark.Purple.Coordinator.synthesize(%{
      red: red_result,
      blue: blue_result,
      white: white_result,
      target: target
    })
  end
end
```

## Architecture and Implementation

### L4 Agents in the Platform

The platform includes approximately 20 L4 Strategic Command agents:

| Agent | Domain Coverage | Primary Function |
|-------|----------------|-----------------|
| Security Audit Coordinator | Red + Blue + White + Purple | Multi-team security assessment |
| Quality Campaign Manager | Quality + Safety + CI | Cross-domain quality improvement |
| Deployment Coordinator | CI + Release + Monitoring | Multi-stage deployment orchestration |
| EASM Orchestrator | Perimeter + Intelligence + Rating | External assessment coordination |
| Evolution Strategist | AutoEvolve + SEADF + Quality DNA | Platform evolution planning |

### Command and Control Hierarchy

```
L5 Supreme Commander / Archer Supreme
        |
        +-- L4 Strategic Command (cross-domain coordination)
        |       |
        |       +-- L3 Red Commander (red team coordination)
        |       +-- L3 Blue Commander (blue team coordination)
        |       +-- L3 Purple Coordinator (synthesis coordination)
        |       +-- L3 White Commander (verification coordination)
        |
        +-- L4 Quality Campaign Manager
                |
                +-- L3 Quality Gate Operator
                +-- L3 QDP Elimination Lead
                +-- L2 Domain Specialists (13 quality domains)
```

### Authority Boundaries

| Authority | L4 Can Do | L4 Must Escalate |
|-----------|----------|-----------------|
| Coordination | Coordinate up to 4 domains | 5+ domains require L5 |
| Override | Override L2-L3 decisions within scope | Platform-wide overrides require L5 |
| Resources | Allocate within predefined budgets | Budget exceeding threshold requires L5 |
| Timeline | Manage operations up to 1 week | Multi-week operations require L5 |
| Impact | Changes affecting specific domains | Changes affecting 50%+ of platform |

## Usage in Prismatic Platform

### Invoking Strategic Command

```elixir
# Multi-domain security audit
{:ok, result} = PrismaticAgents.StrategicCommand.coordinate_security_audit("example.com")

# Cross-domain quality campaign
{:ok, result} = PrismaticAgents.StrategicCommand.Coordinator.execute_plan(%{
  objective: "Eliminate remaining QDP in perimeter domain",
  domains: [:quality, :perimeter, :testing],
  phases: [...],
  dependencies: [...],
  timeout: :timer.hours(2)
})
```

### CLI Commands

```bash
# Activate strategic coordination
/orchestrate --scope=security --target=perimeter

# View L4 agent status
/agent-status --tier=l4

# Escalate to Supreme
/escalate --reason=critical_infrastructure
```

## Best Practices

1. **Define clear authority boundaries**. L4 agents should know exactly what they can do and when they must escalate. Ambiguous boundaries lead to either paralysis (always escalating) or overreach (never escalating).

2. **Plan coordination phases before execution**. Multi-domain operations should be planned as a directed acyclic graph of phases with explicit dependencies, not executed as ad-hoc sequences.

3. **Monitor phase dependencies for deadlocks**. When phases depend on each other, circular dependencies can cause deadlocks. Use topological sorting to detect cycles before execution.

4. **Communicate across teams through structured interfaces**. L4 agents should not reach into L2-L3 agent internals. Use the defined command interfaces for all cross-team communication.

5. **Log coordination decisions for audit**. Strategic decisions about domain coordination, resource allocation, and escalation should be logged for post-operation review.

## Common Pitfalls

- **Becoming a bottleneck**: If all cross-domain communication must flow through L4, the coordination layer becomes a throughput bottleneck. Allow direct L3-to-L3 communication for routine operations.

- **Over-coordinating simple operations**: Not every multi-domain operation needs L4 coordination. Two-domain operations with clear boundaries can be handled at L3 level.

- **Escalating too aggressively**: L5 Supreme agents handle platform-wide authority. Escalating routine cross-domain operations wastes Supreme authority on tactical decisions.

- **Ignoring escalation criteria**: Failing to escalate when criteria are met is as dangerous as over-escalating. Critical infrastructure changes must always reach L5 regardless of L4 confidence.

## Related Concepts

- [Agent Tier](@/glossary/agent-tier.md) -- Full L1-L5 classification system
- [Tactical Execution](@/glossary/tactical-execution.md) -- L2 specialists coordinated by L4
- [Supreme Commander](@/glossary/supreme-commander.md) -- L5 authority receiving L4 escalations
- [Archer Supreme](@/glossary/archer-supreme.md) -- Crisis-focused L5 agent
- [AIAD](@/glossary/aiad.md) -- Agent definition standard for all tiers
- [Purple Team](@/glossary/purple-team.md) -- Cross-team synthesis at L3

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Agents](@/agents/_index.md) -- Full agent catalog
- [Commands](@/commands/_index.md) -- Command catalog including strategic operations

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)