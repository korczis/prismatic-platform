+++
title = "NM/ND Doctrine"
weight = 3
[extra]
description = "Combined NO MERCY, NO DOUBTS enforcement framework governing all platform operations"
category = "doctrine"
abbreviation = "NM/ND"
related_terms = ["no-mercy", "no-doubts", "violation-protocol", "clean-run", "regression-test", "aiad", "archer-supreme", "confidence-threshold", "pre-commit-hooks", "session-discipline"]
+++

## Definition & Overview

The NM/ND Doctrine (NO MERCY, NO DOUBTS) is the universal governing framework that combines zero-tolerance enforcement with evidence-based decisive action. Classified at Sig Nihl L3 clearance, it governs all platform operations without exception -- from individual code commits to strategic architectural decisions, from agent behavior specifications to CI/CD pipeline configurations.

The doctrine represents a philosophical synthesis of two complementary principles: **NO MERCY** demands that all work be production-ready from the moment of creation, with zero tolerance for incomplete implementations, untested code, or deferred quality fixes. **NO DOUBTS** requires thorough investigation before action, evidence-backed decisions, and decisive commitment once understanding is achieved. Together, they eliminate the two most common failure modes in software development: shipping substandard work and making uninformed decisions.

NM/ND is not merely a quality standard or coding guideline. It is a comprehensive governance framework that permeates every layer of the platform -- from the 434 AIAD agent definitions (each carrying mandatory `enforcement: doctrine: "no-mercy-no-doubts"`) to the pre-commit hooks that block non-compliant code, from the session discipline protocol that governs development workflows to the violation protocol that escalates breaches through four severity levels.

The doctrine's effectiveness stems from its non-negotiable nature. There are no exceptions, no bypass mechanisms, and no "temporary" waivers. This absolute enforcement creates a predictable quality baseline that makes the impossible -- maintaining 100/100 quality across 13 domains in a 2.8M LOC codebase -- not just possible but routine.

## Technical Deep Dive

### Dual Philosophy Architecture

The NM/ND Doctrine operates as a dual-phase system that maps directly to the software development lifecycle:

| Phase | Doctrine | Principle | Application |
|-------|----------|-----------|-------------|
| Investigation | NO DOUBTS | Full understanding before action | Requirements analysis, root cause investigation, architectural evaluation |
| Execution | NO MERCY | Zero tolerance for incompleteness | Implementation, testing, deployment, quality enforcement |
| Transition | NABLA Gateway | Confidence >= 0.95 + Trinity Gate | Moving from exploration to decisive action |
| Verification | Combined | Evidence-backed results | Post-deployment validation, regression testing, quality scoring |

### NABLA-to-NM/ND Transition Protocol

The transition between the exploratory NABLA Infinity phase and the decisive NM/ND execution phase is governed by strict confidence thresholds:

```
EXPLORATION (NABLA Infinity)
  |
  |-- Maps uncertainty landscape
  |-- Forms parallel hypotheses
  |-- Preserves contradictions (Addiction Preservation)
  |-- Maintains signal plurality
  |
  v [confidence >= 0.95 AND trinity_gate.passed AND axioms_compliant]
  |
EXECUTION (NM/ND)
  |
  |-- NO MERCY: Complete implementation, zero tolerance
  |-- NO DOUBTS: Decisive action, full commitment
  |-- Verification: Evidence-backed results
  |-- Enforcement: Quality gates, pre-commit hooks
```

This transition mechanism prevents two critical failure modes: premature action (acting before understanding) and analysis paralysis (investigating without ever committing to execution). The 0.95 confidence threshold with Trinity Gate validation provides a rigorous, measurable transition criterion.

### Violation Protocol (L1-L4)

The doctrine enforces compliance through a four-level violation protocol with progressively severe consequences:

| Level | Classification | Trigger | Response | Authority |
|-------|---------------|---------|----------|-----------|
| **L1** | Minor Deviation | Style violation, documentation gap | Warning + immediate correction | Agent |
| **L2** | Quality Violation | Failed quality gate, missing test | Block + required correction before proceeding | System |
| **L3** | Incomplete Delivery | Shipped with stubs, TODOs, missing coverage | Rejection + mandatory restart from scratch | Supreme |
| **L4** | Doubt-Compromised | Bypassed hooks, unvalidated claims | Rejection + Supreme Review escalation | Cosmic |

The violation protocol is enforced automatically at multiple integration points. Pre-commit hooks catch L1/L2 violations before code enters the repository. CI pipeline stages catch L2/L3 violations before code reaches production. Session discipline protocol catches L4 violations through behavioral monitoring.

### Enforcement Block Specification

Every AIAD component must include the NM/ND enforcement block in its definition:

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

This block is not decorative. The AIAD indexer validates its presence during `./aiad/bin/aiad index` operations, and agents without the enforcement block are rejected from the registry.

## Architecture & Implementation

### Enforcement Architecture

The NM/ND doctrine is enforced through a multi-layered architecture that creates defense-in-depth against quality violations:

```
Developer Workstation          CI/CD Pipeline           Production
+-------------------+    +-------------------+    +------------------+
| Pre-Commit Hooks  |    | GitLab CI Stages  |    | Quality Floor    |
| - Compilation     |--->| - Compile         |--->| Guardian         |
| - Credo           |    | - Credo           |    | - Real-time      |
| - Pattern Scan    |    | - Dialyzer        |    |   monitoring     |
| - QDP Check       |    | - Tests           |    | - Threshold      |
| - Risk Detection  |    | - Quality Gates   |    |   alerts         |
+-------------------+    +-------------------+    +------------------+
         |                        |                       |
         v                        v                       v
+-----------------------------------------------------------+
|              Violation Protocol (L1-L4)                    |
+-----------------------------------------------------------+
         |                        |                       |
         v                        v                       v
+-----------------------------------------------------------+
|            Quality DNA Persistence Layer                   |
+-----------------------------------------------------------+
```

### Implementation in Elixir

```elixir
defmodule PrismaticSafety.DoctrineEnforcement do
  @moduledoc """
  NM/ND Doctrine enforcement engine.

  Validates code changes against the NO MERCY, NO DOUBTS doctrine
  and routes violations to the appropriate escalation level.
  """

  @type violation_level :: :l1 | :l2 | :l3 | :l4
  @type enforcement_result :: {:ok, :compliant} | {:error, violation_level(), String.t()}

  @spec enforce(map()) :: enforcement_result()
  def enforce(change_set) do
    with :ok <- validate_completeness(change_set),
         :ok <- validate_test_coverage(change_set),
         :ok <- validate_quality_gates(change_set),
         :ok <- validate_no_bypass(change_set),
         :ok <- validate_evidence_backing(change_set) do
      {:ok, :compliant}
    end
  end

  defp validate_completeness(change_set) do
    forbidden_patterns = [
      ~r/TODO\b/i,
      ~r/FIXME\b/i,
      ~r/HACK\b/i,
      ~r/stub/i,
      ~r/placeholder/i,
      ~r/naive.*implementation/i
    ]

    case find_violations(change_set.files, forbidden_patterns) do
      [] -> :ok
      violations -> {:error, :l3, "Incomplete delivery: #{format_violations(violations)}"}
    end
  end

  defp validate_no_bypass(change_set) do
    if change_set.hook_bypass_attempted? do
      {:error, :l4, "Hook bypass detected -- L4 Supreme Review required"}
    else
      :ok
    end
  end
end
```

## Usage in Prismatic Platform

The NM/ND Doctrine is the foundational governance framework of the Prismatic Platform, embedded in every layer of the system. Its influence extends across all 434 AIAD agents, all CI pipelines, all [pre-commit hooks](@/glossary/pre-commit-hooks.md), and all development session protocols.

### Agent Integration

Every agent in the platform's agent registry carries the mandatory NM/ND enforcement block. The AIAD indexer validates compliance during registration, and non-compliant agent definitions are rejected. This ensures that agent behaviors, from the tactical [ARCHER Supreme](@/glossary/archer-supreme.md) to specialized quality guardians, all operate under the same governance framework.

### Session Discipline

The [Session Discipline](@/glossary/session-discipline.md) protocol extends NM/ND to development workflow governance. Every session must create GitLab issues for tracking, commit frequently (no batching), push to remote immediately, run local tests before committing, and pass all hooks without bypass. The `--no-verify` flag is absolutely forbidden and triggers L4 Supreme Review escalation.

### Quality Score Maintenance

The doctrine is directly responsible for the platform's 100/100 quality score across all 13 quality domains. The complete elimination of 905 Quality Debt Points was achieved through systematic application of NM/ND principles -- no violation was deferred, no fix was incomplete, and no regression was tolerated.

## Code Examples

### Doctrine Compliance Check

```elixir
defmodule PrismaticSafety.DoctrineCheck do
  @moduledoc """
  Runtime doctrine compliance verification for AIAD agents.
  """

  @spec verify_agent_compliance(map()) :: {:ok, :compliant} | {:error, String.t()}
  def verify_agent_compliance(agent_definition) do
    with {:ok, _} <- check_enforcement_block(agent_definition),
         {:ok, _} <- check_doctrine_version(agent_definition),
         {:ok, _} <- check_compliance_field(agent_definition) do
      {:ok, :compliant}
    end
  end

  defp check_enforcement_block(%{enforcement: %{doctrine: "no-mercy-no-doubts"}} = _def) do
    {:ok, :present}
  end

  defp check_enforcement_block(_agent_definition) do
    {:error, "Missing NM/ND enforcement block -- agent rejected"}
  end

  defp check_doctrine_version(%{enforcement: %{version: version}}) do
    case Version.compare(version, "2.0.0") do
      :lt -> {:error, "Doctrine version #{version} below minimum 2.0.0"}
      _ -> {:ok, :current}
    end
  end

  defp check_compliance_field(%{enforcement: %{compliance: :mandatory}}) do
    {:ok, :mandatory}
  end

  defp check_compliance_field(_agent_definition) do
    {:error, "Compliance field must be :mandatory -- no optional doctrine compliance"}
  end
end
```

### Pre-Commit NM/ND Enforcement

```elixir
defmodule PrismaticSafety.PreCommitEnforcer do
  @moduledoc """
  Pre-commit hook enforcement implementing NM/ND doctrine.
  Blocks commits that violate doctrine requirements.
  """

  @spec run_enforcement(list(String.t())) :: :ok | {:error, violation_level(), String.t()}
  def run_enforcement(staged_files) do
    results =
      staged_files
      |> Enum.map(&analyze_file/1)
      |> Enum.reject(&match?({:ok, _}, &1))

    case results do
      [] -> :ok
      violations -> {:error, highest_level(violations), format_report(violations)}
    end
  end

  defp analyze_file(file_path) do
    with {:ok, content} <- File.read(file_path),
         :ok <- check_no_todos(content, file_path),
         :ok <- check_no_process_sleep(content, file_path),
         :ok <- check_no_length_antipattern(content, file_path),
         :ok <- check_has_typespec(content, file_path) do
      {:ok, :compliant}
    end
  end
end
```

## Best Practices

1. **Internalize Before Enforcing**: The doctrine works best when developers understand its philosophy rather than viewing it as an external constraint. The investigation-before-action principle of NO DOUBTS prevents the frustration of having NO MERCY reject incomplete work.

2. **Use NABLA Transition Wisely**: Do not rush past the 0.95 confidence threshold. Thorough investigation during the NABLA phase means fewer rejections during the NM/ND execution phase. Time invested in understanding pays dividends in execution quality.

3. **Treat Violations as Learning**: L1 and L2 violations are signals that the development process needs adjustment, not punishments. The violation protocol exists to maintain quality, not to create fear.

4. **Leverage Automation**: The enforcement architecture handles most compliance checking automatically. Rely on pre-commit hooks and CI gates rather than manual review for doctrine compliance.

5. **Complete Small Units**: The doctrine's completeness requirement is most easily satisfied by working in small, focused increments. Each commit should be a complete, tested, production-ready unit of work.

## Common Pitfalls

- **Treating NM/ND as Optional**: The doctrine has no exception mechanism. Attempting to bypass it (e.g., `--no-verify`) triggers the highest violation level (L4). Accept the constraints and work within them.

- **Confusing NO MERCY with Perfectionism**: NO MERCY demands completeness, not perfection. Code must be production-ready and tested, but iterative improvement is expected. The key distinction is between shipping incomplete work (forbidden) and shipping complete work that will later be enhanced (acceptable).

- **Skipping the NO DOUBTS Phase**: Rushing to implementation without thorough investigation leads to L3 violations when the implementation proves incomplete. The investigation phase is not optional overhead -- it is a mandatory prerequisite.

- **Attempting Partial Compliance**: The doctrine's enforcement block requires `compliance: mandatory`. There is no `compliance: partial` or `compliance: best_effort`. Either the component is fully compliant or it is rejected.

- **Batching Quality Fixes**: NO MERCY requires immediate remediation. Accumulating quality issues for a "cleanup sprint" violates the doctrine. Fix issues at the moment they are discovered.

## Related Concepts

- [NO MERCY](@/glossary/no-mercy.md) - Zero tolerance enforcement arm of the doctrine
- [NO DOUBTS](@/glossary/no-doubts.md) - Evidence-based execution arm of the doctrine
- [Violation Protocol](@/glossary/violation-protocol.md) - L1-L4 escalation levels for doctrine breaches
- [AIAD](@/glossary/aiad.md) - Agent standard carrying mandatory NM/ND enforcement blocks
- [Quality Gates](@/glossary/quality-gates.md) - Automated enforcement pipeline implementing NM/ND
- [Trinity Gate](@/glossary/trinity-gate.md) - Verification gate enabling the NABLA-to-NM/ND transition
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) - First enforcement point for NM/ND compliance
- [Session Discipline](@/glossary/session-discipline.md) - Development workflow protocol governed by NM/ND
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework governing the investigation phase

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
- [Agents Registry](@/agents/_index.md) - All 434 agents carrying NM/ND enforcement
- [Commands Registry](@/commands/_index.md) - Commands implementing NM/ND enforcement

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)