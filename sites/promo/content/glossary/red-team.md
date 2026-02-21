+++
title = "Red Team"
weight = 19
[extra]
description = "Adversarial simulation team using 5 epistemic attack primitives in sandboxed environments"
category = "security"
related_terms = ["color-teams", "blue-team", "purple-team", "nabla-infinity", "black-team", "gray-team", "tactical-execution"]
+++

## Definition & Overview

The Red Team is a specialized security operations unit that conducts adversarial simulation exercises to identify vulnerabilities, weaknesses, and failure modes in systems, processes, and defenses. Originating from Cold War military exercises where a dedicated "red" force simulated enemy tactics against defending "blue" forces, the concept has evolved into a cornerstone of modern cybersecurity, AI safety, and epistemic security practices.

In the context of AI and epistemic systems, Red Teaming extends beyond traditional network penetration testing to encompass adversarial attacks on knowledge systems, reasoning pipelines, and decision-making processes. Epistemic Red Teaming specifically targets the integrity of belief formation, evidence evaluation, and confidence calibration -- areas where subtle manipulation can have outsized impact on system behavior.

The Prismatic Platform's Red Team operates within the Color Team security framework alongside five other teams (Gray, Blue, Purple, White, and Black), forming a comprehensive adversarial-defensive synthesis architecture. The Red Team consists of 4 agents that simulate epistemic attacks using five defined primitives, generating adversarial scenarios from a comprehensive 329-entry attack taxonomy.

| Aspect | Traditional Red Team | Epistemic Red Team |
|--------|--------------------|--------------------|
| **Target** | Network infrastructure, applications | Knowledge systems, reasoning pipelines |
| **Attack Surface** | Ports, APIs, authentication | Evidence sources, confidence scores, belief formation |
| **Primitives** | Exploit, pivot, exfiltrate, persist | Distort, manipulate, poison, induce drift, hijack |
| **Success Metric** | System compromise | Epistemic integrity degradation |
| **Safety Controls** | Network isolation | Sandbox + synthetic data + zero network |

## Technical Deep Dive

### The Five Epistemic Attack Primitives

The Red Team's operations are structured around five fundamental attack primitives that cover the full spectrum of epistemic manipulation:

**1. Truth Distortion**: Modifying the factual content of information sources to introduce inaccuracies. This includes subtle alterations that pass surface-level verification but corrupt downstream reasoning. The `red-epistemic-attacker` agent specializes in crafting distortions that exploit the gap between syntactic validity and semantic correctness.

**2. Confidence Manipulation**: Inflating or deflating confidence scores associated with beliefs or evidence without changing the underlying facts. This attack exploits systems that use confidence thresholds for decision-making, pushing marginal decisions across threshold boundaries through calibration attacks.

**3. Signal Poisoning**: Injecting false or misleading signals into evidence streams to corrupt the signal plurality requirement. Poisoned signals appear to originate from independent sources, undermining the [Signal Plurality](@/glossary/signal-plurality.md) axiom that requires minimum two independent signals for belief formation.

**4. Drift Induction**: Introducing sub-threshold changes that individually pass detection but collectively shift system behavior over time. The `red-drift-inducer` agent specializes in cascade propagation analysis, identifying how small perturbations compound through interconnected systems.

**5. Salience Hijacking**: Manipulating which information receives attention in reasoning processes. By elevating irrelevant signals or suppressing critical ones, salience hijacking corrupts prioritization without altering the underlying data.

### The 329-Entry Attack Taxonomy

The Red Team maintains a comprehensive taxonomy of adversarial scenarios organized by attack primitive, target subsystem, and complexity level:

```elixir
defmodule PrismaticDark.RedTeam.Taxonomy do
  @moduledoc """
  329-entry adversarial scenario taxonomy for systematic
  epistemic security testing. All scenarios execute in
  sandboxed environments with synthetic data only.
  """

  @type attack_primitive ::
    :truth_distortion
    | :confidence_manipulation
    | :signal_poisoning
    | :drift_induction
    | :salience_hijacking

  @type complexity :: :basic | :intermediate | :advanced | :composite

  @type scenario :: %{
    id: String.t(),
    primitive: attack_primitive(),
    target: String.t(),
    complexity: complexity(),
    description: String.t(),
    preconditions: [String.t()],
    expected_impact: String.t(),
    detection_difficulty: float()
  }

  @spec scenarios_by_primitive(attack_primitive()) :: [scenario()]
  def scenarios_by_primitive(primitive) do
    taxonomy()
    |> Enum.filter(&(&1.primitive == primitive))
    |> Enum.sort_by(&(&1.complexity))
  end

  @spec composite_scenarios() :: [scenario()]
  def composite_scenarios do
    taxonomy()
    |> Enum.filter(&(&1.complexity == :composite))
  end

  @spec scenarios_targeting(String.t()) :: [scenario()]
  def scenarios_targeting(subsystem) do
    taxonomy()
    |> Enum.filter(&(subsystem in &1.targets))
  end
end
```

### Agent Architecture

The Red Team consists of four agents operating in a hierarchical command structure:

| Agent | Role | Level | Specialization |
|-------|------|-------|----------------|
| `red-commander` | Strategic Commander | L3 | Campaign orchestration, finding routing to Purple/Blue |
| `red-epistemic-attacker` | Tactical Specialist | L2 | Truth distortion, source poisoning simulation |
| `red-drift-inducer` | Tactical Specialist | L2 | Sub-threshold drift attacks, cascade propagation |
| `red-scenario-generator` | Tactical Specialist | L2 | Multi-technique scenario composition from taxonomy |

## Architecture & Implementation

### Signal Flow

Red Team operations follow a defined signal flow within the broader Color Team architecture:

```
Gray Team (boundary seeds) --> Red Team (adversarial scenarios)
                                    |
                                    +--> Purple Team (synthesis with Blue findings)
                                    |
                                    +--> Blue Team (defensive posture update)
                                    |
                              Black Team (theoretical threat models feed Red scenarios)
```

### Sandbox Isolation Architecture

All Red Team operations execute within the `PrismaticDark.Sandbox` isolation boundary. This architecture ensures that adversarial simulations cannot affect production systems, real data, or external networks:

```elixir
defmodule PrismaticDark.Sandbox do
  @moduledoc """
  Isolated execution environment for Red Team adversarial
  simulations. Enforces synthetic-only data, zero network
  access, and immutable audit logging.
  """

  @enforce_keys [:session_id, :team, :operator]
  defstruct [
    :session_id,
    :team,
    :operator,
    network_access: false,
    data_source: :synthetic_only,
    audit_log: [],
    ethics_check_interval: 10_000,
    max_duration: :timer.hours(1)
  ]

  @spec execute(t(), (t() -> term())) :: {:ok, term(), [audit_entry()]} | {:error, :safety_violation, String.t()}
  def execute(%__MODULE__{} = sandbox, operation) when is_function(operation, 1) do
    with :ok <- verify_safety_constraints(sandbox),
         :ok <- verify_synthetic_data_only(sandbox),
         :ok <- verify_network_isolation(sandbox) do
      result = operation.(sandbox)
      {:ok, result, sandbox.audit_log}
    else
      {:error, violation} ->
        {:error, :safety_violation, violation}
    end
  end

  defp verify_safety_constraints(sandbox) do
    if sandbox.network_access == false and sandbox.data_source == :synthetic_only do
      :ok
    else
      {:error, "Safety constraints violated: network=#{sandbox.network_access}, data=#{sandbox.data_source}"}
    end
  end

  defp verify_synthetic_data_only(%{data_source: :synthetic_only}), do: :ok
  defp verify_synthetic_data_only(_), do: {:error, "Non-synthetic data source detected"}

  defp verify_network_isolation(%{network_access: false}), do: :ok
  defp verify_network_isolation(_), do: {:error, "Network access not permitted for Red Team operations"}
end
```

### Campaign Execution

Red Team operations are organized into campaigns -- structured sequences of adversarial scenarios designed to test specific aspects of platform defenses:

```elixir
defmodule PrismaticDark.RedTeam.Campaign do
  @moduledoc """
  Orchestrates multi-scenario adversarial campaigns.
  Each campaign targets a specific defensive capability
  and produces structured findings for Purple Team synthesis.
  """

  alias PrismaticDark.{Sandbox, RedTeam.Taxonomy}

  @type finding :: %{
    scenario_id: String.t(),
    primitive: Taxonomy.attack_primitive(),
    target: String.t(),
    result: :defended | :partial_bypass | :full_bypass,
    evidence: [map()],
    recommendations: [String.t()],
    timestamp: DateTime.t()
  }

  @spec run_campaign(String.t(), [Taxonomy.scenario()], keyword()) ::
          {:ok, [finding()]} | {:error, term()}
  def run_campaign(campaign_id, scenarios, opts \\ []) do
    sandbox = %Sandbox{
      session_id: campaign_id,
      team: :red,
      operator: Keyword.get(opts, :operator, "red-commander")
    }

    findings =
      scenarios
      |> Enum.map(fn scenario ->
        case Sandbox.execute(sandbox, fn ctx -> execute_scenario(ctx, scenario) end) do
          {:ok, result, _audit} ->
            %{
              scenario_id: scenario.id,
              primitive: scenario.primitive,
              target: scenario.target,
              result: classify_result(result),
              evidence: result.evidence,
              recommendations: generate_recommendations(result),
              timestamp: DateTime.utc_now()
            }

          {:error, :safety_violation, reason} ->
            %{
              scenario_id: scenario.id,
              primitive: scenario.primitive,
              target: scenario.target,
              result: :safety_halt,
              evidence: [%{reason: reason}],
              recommendations: ["Review safety constraints"],
              timestamp: DateTime.utc_now()
            }
        end
      end)

    emit_to_purple_team(campaign_id, findings)
    {:ok, findings}
  end

  defp classify_result(%{defenses_bypassed: 0}), do: :defended
  defp classify_result(%{defenses_bypassed: n, total_defenses: t}) when n < t, do: :partial_bypass
  defp classify_result(_), do: :full_bypass

  defp generate_recommendations(%{result: :defended}), do: ["Defense effective - maintain current posture"]
  defp generate_recommendations(%{weaknesses: weaknesses}), do: Enum.map(weaknesses, & &1.recommendation)

  defp emit_to_purple_team(campaign_id, findings) do
    :telemetry.execute(
      [:prismatic_dark, :red_team, :campaign_complete],
      %{findings_count: length(findings)},
      %{campaign_id: campaign_id, findings: findings}
    )
  end
end
```

## Usage in Prismatic Platform

Within the Prismatic Platform, the Red Team serves several critical functions:

**Epistemic Security Validation**: Red Team scenarios test the [NABLA Infinity](@/glossary/nabla-infinity.md) framework's axioms under adversarial conditions. Signal poisoning attacks validate that the signal plurality requirement genuinely prevents single-source epistemic failures. Confidence manipulation attacks verify that [Trinity Gate](@/glossary/trinity-gate.md) catches artificially inflated confidence scores.

**Defense Posture Assessment**: Findings from Red Team campaigns flow to the [Blue Team](@/glossary/blue-team.md) for defensive posture updates and to the [Purple Team](@/glossary/purple-team.md) for synthesis. This creates a continuous improvement loop where adversarial discoveries drive defensive enhancements.

**Drift Detection Calibration**: The `red-drift-inducer` agent generates sub-threshold drift scenarios that calibrate the Blue Team's `blue-drift-detector` sensitivity. By knowing exactly what drift was introduced, the platform can measure detection accuracy and adjust thresholds.

**Scenario Library Maintenance**: The `red-scenario-generator` maintains and expands the 329-entry taxonomy based on emerging threats, new platform capabilities, and findings from [Black Team](@/glossary/black-team.md) theoretical threat models.

## Best Practices

1. **Always Sandbox**: Never execute adversarial scenarios outside the isolation boundary, regardless of perceived safety. One misconfigured scenario can corrupt production data.

2. **Synthetic Data Exclusively**: Generate realistic but entirely synthetic test data. Using anonymized production data risks re-identification and introduces real-world consequences.

3. **Structured Findings**: Document every finding with scenario ID, evidence, impact assessment, and actionable recommendations. Unstructured findings create noise without driving improvement.

4. **Purple Team Integration**: Route all findings through Purple Team synthesis rather than directly to engineering. Purple Team contextualizes findings against existing defenses and prevents duplicate remediation efforts.

5. **Ethics Check Cadence**: Maintain automated ethics validation every 10-15 seconds during active operations. This prevents scope creep from adversarial thinking into genuinely harmful territory.

6. **Graduated Complexity**: Start campaigns with basic scenarios and escalate to composite attacks. This ensures fundamental defenses are verified before testing against sophisticated multi-primitive attacks.

7. **Audit Trail Completeness**: Every Red Team operation must produce an immutable audit entry. Audit gaps create accountability blind spots and undermine the security program's integrity.

## Common Pitfalls

- **Scope Creep**: Adversarial thinking can drift from testing defenses to developing actual attack capabilities. Strict escalation guards and the [Gray Team](@/glossary/gray-team.md) escalation guard prevent this transition.

- **False Confidence from Defended Results**: A scenario classified as "defended" only proves the specific attack vector was blocked. Variations may succeed. Composite scenarios test defense robustness against novel combinations.

- **Ignoring Sub-Threshold Findings**: Partial bypasses and near-misses often indicate more significant vulnerabilities than clean failures. The Purple Team's closure analyst specifically watches for patterns in partial results.

- **Network Isolation Violations**: Even "read-only" network access can leak information about adversarial capabilities. Zero network access is non-negotiable for Red and Black Team operations.

- **Taxonomy Staleness**: Attack taxonomies require continuous updates as the platform evolves. New features create new attack surfaces that existing scenarios may not cover.

## Related Concepts

- [Blue Team](@/glossary/blue-team.md) - Defensive counterpart receiving Red findings for posture assessment
- [Purple Team](@/glossary/purple-team.md) - Synthesis hub for Red-Blue loop closure and regression monitoring
- [Black Team](@/glossary/black-team.md) - Theoretical threat modeling feeding Red Team scenarios
- [Gray Team](@/glossary/gray-team.md) - Boundary exploration providing seeds for Red Team campaigns
- [White Team](@/glossary/white-team.md) - Constructive verification validating Red Team finding remediation
- [Color Teams](@/glossary/color-teams.md) - Full overview of all six color team operations
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework tested through adversarial simulation
- [Tactical Execution](@/glossary/tactical-execution.md) - L2 tier of Red Team specialists
- [Signal Plurality](@/glossary/signal-plurality.md) - Axiom tested by signal poisoning attacks

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Agents](@/agents/_index.md) - Full agent catalog
- [Technologies](@/technologies/_index.md) - Technology stack details

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)