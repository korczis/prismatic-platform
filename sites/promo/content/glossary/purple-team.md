+++
title = "Purple Team"
weight = 21
[extra]
description = "Central synthesis hub with sole authority for Red-Blue loop closure"
category = "security"
related_terms = ["color-teams", "red-team", "blue-team", "trinity-gate", "regression-test", "white-team"]
+++

## Definition and Overview

The Purple Team is a specialized security operations unit that serves as the central synthesis hub between adversarial (Red) and defensive (Blue) security teams. Unlike traditional security models where Red and Blue teams operate independently, the Purple Team ensures continuous feedback loops, maps offensive findings to defensive capabilities, and holds sole authority for closure state transitions. This prevents premature dismissal of security findings and ensures that every identified vulnerability has been genuinely addressed rather than merely acknowledged.

In the broader cybersecurity industry, Purple Teaming emerged as a recognition that Red and Blue teams operating in isolation often fail to transfer knowledge effectively. Findings get lost, defenses remain untested against known attacks, and organizations develop blind spots. The Purple Team model solves this by creating a dedicated synthesis function that bridges offensive and defensive perspectives, ensuring that every attack scenario maps to a verified defense and every defense is validated against realistic threats.

The Prismatic Platform elevates the Purple Team concept beyond human-mediated workshops into a permanent, autonomous agent-driven synthesis layer. Within Prismatic, the Purple Team consists of four specialized agents operating at L3-L4 classification levels, continuously monitoring the Red-Blue loop and enforcing rigorous closure conditions that prevent false resolution of security findings.

## Technical Deep Dive

### Purple Team Agent Composition

The Purple Team operates with four agents, each fulfilling a distinct synthesis function:

| Agent | Classification | Role | Primary Function |
|-------|---------------|------|-----------------|
| `purple-coordinator` | L3 Strategic Commander | Synthesis Hub | Orchestrates all Purple operations, manages closure authority |
| `purple-mapper` | L4 Operational Specialist | Bidirectional Mapping | Maps Red findings to Blue defenses and vice versa |
| `purple-closure-analyst` | L4 Operational Specialist | Closure Evaluation | Evaluates 4-condition closure requirements |
| `purple-regression-guard` | L4 Safety-Critical | Regression Prevention | Guards against regression traps across deployments |

### The 4-Condition Closure Model

No security finding can be closed without meeting all four conditions simultaneously. This model prevents the common industry problem of premature closure where organizations mark vulnerabilities as "resolved" without adequate verification:

1. **Red Confirmation**: The Red Team confirms that their original attack vector has been neutralized by the proposed defense. This is not a theoretical assessment but a re-execution of the attack scenario against the patched system.

2. **Blue Verification**: The Blue Team verifies that the defensive measure is operational, monitored, and producing the expected telemetry signals. A defense that exists but is not actively monitored provides false confidence.

3. **White Proof**: The White Team provides formal or semi-formal verification that the fix addresses the root cause rather than merely the symptom. This prevents surface-level patches that leave underlying vulnerabilities exploitable through variant techniques.

4. **Regression Lock**: The Purple Regression Guard confirms that automated regression tests exist to detect any future recurrence. Without this condition, previously-fixed vulnerabilities can silently reappear during refactoring or dependency updates.

### Signal Flow Architecture

The Purple Team sits at the intersection of all color team signal flows:

```
Gray (boundary seeds) --> Red (adversarial scenarios) --> Purple (synthesis) --> Blue (defense)
                                    ^                          |       ^           |
                                    |                          v       |           v
                               Black (threat models)     White (proofs)    Platform Defense
```

Purple receives inputs from Red Team findings, Blue Team defensive posture assessments, White Team verification proofs, and Gray Team boundary exploration reports. It produces closure decisions, regression requirements, and deployment gate enforcement actions.

## Architecture and Implementation

### Closure State Machine

The Purple Team manages a formal state machine for each security finding:

```elixir
defmodule PrismaticDark.Purple.ClosureStateMachine do
  @moduledoc """
  Manages the lifecycle of security finding closure.
  Findings progress through states with strict transition rules.
  """

  @type finding_state ::
    :open
    | :red_confirmed
    | :blue_verified
    | :white_proven
    | :regression_locked
    | :closed

  @type closure_conditions :: %{
    red_confirmation: boolean(),
    blue_verification: boolean(),
    white_proof: boolean(),
    regression_lock: boolean()
  }

  @spec evaluate_closure(closure_conditions()) :: {:ok, :closed} | {:error, [atom()]}
  def evaluate_closure(conditions) do
    missing =
      conditions
      |> Enum.filter(fn {_key, value} -> value == false end)
      |> Enum.map(fn {key, _value} -> key end)

    case missing do
      [] -> {:ok, :closed}
      failed -> {:error, failed}
    end
  end

  @spec transition(finding_state(), atom()) :: {:ok, finding_state()} | {:error, :invalid_transition}
  def transition(:open, :red_confirms), do: {:ok, :red_confirmed}
  def transition(:red_confirmed, :blue_verifies), do: {:ok, :blue_verified}
  def transition(:blue_verified, :white_proves), do: {:ok, :white_proven}
  def transition(:white_proven, :regression_locks), do: {:ok, :regression_locked}
  def transition(:regression_locked, :close), do: {:ok, :closed}
  def transition(_state, _event), do: {:error, :invalid_transition}
end
```

### Bidirectional Mapping Engine

The `purple-mapper` agent maintains a bidirectional graph structure that maps every Red Team finding to its corresponding Blue Team defense and vice versa:

```elixir
defmodule PrismaticDark.Purple.BidirectionalMapper do
  @moduledoc """
  Maps Red Team findings to Blue Team defenses bidirectionally.
  Identifies coverage gaps where findings lack defenses or
  defenses lack threat models.
  """

  use GenServer

  @type mapping :: %{
    finding_id: String.t(),
    defense_ids: [String.t()],
    coverage_score: float(),
    gap_analysis: [String.t()]
  }

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %{
      finding_to_defense: %{},
      defense_to_finding: %{},
      unmapped_findings: MapSet.new(),
      unmapped_defenses: MapSet.new()
    }
    {:ok, state}
  end

  @spec map_finding_to_defense(String.t(), String.t()) :: :ok
  def map_finding_to_defense(finding_id, defense_id) do
    GenServer.call(__MODULE__, {:map, finding_id, defense_id})
  end

  @spec coverage_gaps() :: %{unmapped_findings: [String.t()], unmapped_defenses: [String.t()]}
  def coverage_gaps do
    GenServer.call(__MODULE__, :coverage_gaps)
  end
end
```

### Regression Guard Implementation

The `purple-regression-guard` operates as a safety-critical agent that prevents previously-closed findings from reappearing undetected:

```elixir
defmodule PrismaticDark.Purple.RegressionGuard do
  @moduledoc """
  Monitors deployment gates and regression test suites to prevent
  previously-closed security findings from resurfacing.
  """

  @type regression_check :: %{
    finding_id: String.t(),
    test_file: String.t(),
    test_name: String.t(),
    last_verified: DateTime.t(),
    status: :passing | :failing | :missing
  }

  @spec verify_regression_coverage(String.t()) :: {:ok, regression_check()} | {:error, :no_test}
  def verify_regression_coverage(finding_id) do
    case lookup_regression_test(finding_id) do
      {:ok, test} -> execute_and_report(test)
      :not_found -> {:error, :no_test}
    end
  end

  @spec deployment_gate_check([String.t()]) :: :pass | {:block, [String.t()]}
  def deployment_gate_check(finding_ids) do
    failed =
      finding_ids
      |> Enum.map(&verify_regression_coverage/1)
      |> Enum.filter(fn
        {:error, _} -> true
        {:ok, %{status: :failing}} -> true
        _ -> false
      end)

    case failed do
      [] -> :pass
      blocked -> {:block, blocked}
    end
  end
end
```

## Usage in Prismatic Platform

The Purple Team is integral to the Prismatic Platform's security lifecycle. It is activated through the `/purple-team closure` command and operates continuously as part of the Color Team security operations.

### Integration Points

| System | Integration | Purpose |
|--------|------------|---------|
| Red Team | Finding ingestion | Receives adversarial scenarios for defense mapping |
| Blue Team | Defense posture data | Receives defensive capability assessments |
| White Team | Verification proofs | Receives formal proofs for closure conditions |
| Quality Gates | Deployment blocking | Blocks deployments with unclosed critical findings |
| AIAD Registry | Agent coordination | Manages Purple agent lifecycle and communication |
| Telemetry | Event emission | Emits closure events for platform-wide monitoring |

### Anti-Metric Enforcement

A distinctive feature of the Purple Team is its anti-metric enforcement philosophy. The `purple-coordinator` actively resists metric-driven closure incentives. Common anti-patterns in security operations include closing findings to meet closure rate KPIs, downgrading severity to avoid blocking deployments, or accepting partial fixes to improve statistics. The Purple Team's sole authority over closure transitions prevents these organizational pressures from compromising security integrity.

### False Closure Detection

The `purple-closure-analyst` specifically looks for patterns indicating false closure:

- **Symptom-Level Fixes**: Patches that address the specific exploit but not the underlying vulnerability class
- **Environment-Specific Fixes**: Defenses that work in testing but not in production configurations
- **Partial Coverage**: Fixes that close one attack vector while leaving related vectors exploitable
- **Time-Decayed Defenses**: Defenses that were effective at closure time but have degraded due to infrastructure changes

## Best Practices

1. **Never bypass the 4-condition model**. Each condition exists because historical experience showed that skipping any single condition leads to false closure. The conditions are the minimum viable verification set.

2. **Maintain bidirectional mapping continuously**. Do not treat mapping as a periodic activity. Every new Red Team finding should be mapped to defenses within hours, and every new Blue Team defense should be validated against known findings.

3. **Treat regression guard failures as P0 incidents**. A failing regression test means a previously-closed finding may have resurfaced. This warrants immediate investigation regardless of current sprint priorities.

4. **Resist closure pressure from stakeholders**. The Purple Team's value lies precisely in its independence from delivery timelines. Compromising closure standards to meet deadlines undermines the entire security operations model.

5. **Document closure reasoning extensively**. Each closure decision should include the evidence chain from all four conditions, making future audits and regression investigations traceable.

## Common Pitfalls

- **Confusing Purple Team with joint Red-Blue exercises**: Traditional "purple team exercises" are time-bounded workshops. The Prismatic Purple Team is a permanent, autonomous synthesis layer that operates continuously.

- **Treating closure as binary**: Findings exist on a spectrum of resolution. Partial fixes may reduce risk without achieving full closure. The Purple Team tracks partial remediation as risk reduction while keeping the finding open.

- **Neglecting the regression guard**: The most common failure mode is closing findings correctly but failing to maintain regression coverage as the codebase evolves. The regression guard prevents this drift.

- **Over-relying on automated closure**: While the 4-condition model is evaluated programmatically, the conditions themselves require human-level judgment. Automated test passage does not automatically mean a finding is truly resolved.

## Related Concepts

- [Red Team](@/glossary/red-team.md) -- Adversarial simulation team producing findings for Purple synthesis
- [Blue Team](@/glossary/blue-team.md) -- Defensive evidence team providing defense posture data
- [White Team](@/glossary/white-team.md) -- Verification team whose proofs feed into closure decisions
- [Color Teams](@/glossary/color-teams.md) -- Full overview of all six color team operations
- [Trinity Gate](@/glossary/trinity-gate.md) -- Verification gate complementing Purple closure requirements
- [Regression Test](@/glossary/regression-test.md) -- Code-level pattern for preventing recurrence
- [NABLA Infinity](@/glossary/nabla-infinity.md) -- Epistemic framework governing Purple Team evidence standards
- [NM/ND Doctrine](@/glossary/nm-nd.md) -- No Mercy, No Doubts enforcement applied to closure decisions

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Agents](@/agents/_index.md) -- Full agent catalog
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Application directory

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)