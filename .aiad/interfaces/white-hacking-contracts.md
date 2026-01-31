# White Hacking - Verification Contracts & Interfaces

**Version**: 1.0.0
**Domain**: white-hacking
**Created**: 2026-01-31
**Status**: Production Ready
**Classification**: Interface Specification - Verification & Proof Domain
**Doctrine**: NO MERCY, NO DOUBTS

---

## Purpose

This document defines the formal contracts between White Hacking agents and the rest of the Prismatic Platform. White Hacking operates in the domain of verification and proof -- constructive probing, evidence production, and formal/property-based verification. It is NOT penetration testing.

White Hacking agents verify that properties hold, produce proof artifacts, check invariants, and provide evidence-backed verification results to other platform domains (Blue, Purple, Gray). All contracts conform to NABLA Infinity axioms and must pass the Trinity Gate before emission.

---

## 1. Verification Target Contract

The Verification Target Contract defines the input/output interface for all verification operations. Any platform component requesting verification of a module, function, or property set MUST use this contract.

### Input

```elixir
@type verification_target :: %{
  module: module(),
  function: atom(),
  properties_to_verify: [property_spec()]
}

@type property_spec :: %{
  name: String.t(),
  type: :invariant | :postcondition | :precondition | :state_transition | :idempotency,
  description: String.t(),
  priority: :critical | :high | :medium | :low
}
```

### Output

```elixir
@type verification_outcome ::
  {:verified, proof_artifact()}
  | {:falsified, counterexample()}
  | {:inconclusive, partial_evidence()}

@type counterexample :: %{
  input: term(),
  expected: term(),
  actual: term(),
  shrunk_input: term() | nil,
  reproduction_steps: [String.t()],
  timestamp: DateTime.t()
}

@type partial_evidence :: %{
  verified_properties: [String.t()],
  unverified_properties: [String.t()],
  reason: :timeout | :resource_exhaustion | :complexity_exceeded,
  partial_proofs: [proof_artifact()],
  timestamp: DateTime.t()
}
```

### Execution Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| **timeout** | 30_000 ms | Maximum time per verification target. Configurable per request. |
| **retry_attempts** | 3 | Maximum retries on inconclusive results. |
| **retry_strategy** | :increasing_depth | Each retry increases search depth/iterations. |
| **depth_multiplier** | 2.0 | Multiplier applied to search space per retry. |
| **initial_iterations** | 1_000 | StreamData iterations on first attempt. |
| **max_iterations** | 100_000 | Hard ceiling on iterations across all retries. |

### Retry Protocol

```
Attempt 1: 1,000 iterations, 30s timeout
  -> {:inconclusive, _} triggers retry
Attempt 2: 2,000 iterations, 60s timeout (depth * 2.0)
  -> {:inconclusive, _} triggers retry
Attempt 3: 4,000 iterations, 120s timeout (depth * 2.0)
  -> {:inconclusive, _} returns final {:inconclusive, partial_evidence}
```

### Behaviour Definition

```elixir
defmodule PrismaticWhiteHacking.Contracts.VerificationTarget do
  @moduledoc """
  Contract for verification target operations.

  Every White Hacking verification agent MUST implement this behaviour.
  The contract defines how verification targets are accepted, executed,
  and how results are returned.

  NABLA compliance:
  - Signal Plurality: minimum 2 independent verification signals
  - Time Decay: all results timestamped
  - Provenance Mandatory: full trace from input to proof
  """

  @callback verify(target :: map(), opts :: keyword()) ::
              {:verified, map()} | {:falsified, map()} | {:inconclusive, map()}

  @callback validate_target(target :: map()) :: :ok | {:error, String.t()}

  @callback estimated_duration(target :: map()) :: pos_integer()
end
```

---

## 2. Proof Artifact Contract

The Proof Artifact is the atomic unit of verification evidence in the Prismatic Platform. Every verification result that reaches :verified or :falsified status MUST produce a Proof Artifact conforming to this contract.

### Structure

```elixir
defmodule PrismaticWhiteHacking.Contracts.ProofArtifact do
  @moduledoc """
  Proof Artifact contract.

  The ProofArtifact is the immutable record of a completed verification.
  Once created and Trinity Gate validated, it cannot be modified.

  NABLA compliance:
  - Provenance Mandatory (Axiom 7): full chain from target to result
  - Time Decay (Axiom 4): mandatory timestamp
  - Signal Plurality (Axiom 1): methodology captures signal source
  """

  @type t :: %__MODULE__{
          type: proof_type(),
          confidence: float(),
          evidence: map(),
          methodology: methodology(),
          timestamp: DateTime.t(),
          verifier_id: String.t()
        }

  @type proof_type ::
          :property_test
          | :formal_proof
          | :invariant_check
          | :contract_test
          | :boundary_proof

  @type methodology ::
          :stream_data_property
          | :lean4_formal
          | :qeve_formal
          | :model_checking
          | :contract_verification
          | :boundary_analysis
          | :fault_injection

  defstruct [
    :type,
    :confidence,
    :evidence,
    :methodology,
    :timestamp,
    :verifier_id,
    :proof_id,
    :target_ref,
    :trinity_gate_result,
    :provenance
  ]
end
```

### Confidence Thresholds (NABLA Aligned)

| Context | Minimum Confidence (tau) | Enforcement |
|---------|--------------------------|-------------|
| **Critical** (safety, security, data integrity) | 0.95 | HARD - blocks emission below threshold |
| **Standard** (business logic, state transitions) | 0.80 | HARD - blocks emission below threshold |
| **Exploratory** (research, hypothesis testing) | 0.60 | SOFT - emits with warning below threshold |
| **Informational** (coverage gaps, observations) | 0.50 | SOFT - emits with advisory |

### Proof Type Specifications

| Type | Description | Typical Methodology | Min Confidence |
|------|-------------|---------------------|----------------|
| `:property_test` | Property-based testing via StreamData | `:stream_data_property` | 0.80 |
| `:formal_proof` | Machine-checked proof (Lean4/QEVE) | `:lean4_formal`, `:qeve_formal` | 0.95 |
| `:invariant_check` | System invariant holds under all tested conditions | `:stream_data_property`, `:model_checking` | 0.80 |
| `:contract_test` | Interface contract between modules verified | `:contract_verification` | 0.80 |
| `:boundary_proof` | Boundary/edge case behavior verified | `:boundary_analysis` | 0.80 |

### Immutability Rule

Proof Artifacts are **immutable** after Trinity Gate validation. No field may be modified post-validation. If a proof is invalidated by new evidence, a new Proof Artifact is created with a reference to the superseded artifact. The original is never deleted or modified.

---

## 3. Invariant Contract

The Invariant Contract defines the interface for verifying system invariants -- properties that must hold at all times regardless of system state or input.

### Input

```elixir
@type invariant_request :: %{
  module: module(),
  invariant_name: String.t(),
  invariant_spec: invariant_spec()
}

@type invariant_spec :: %{
  description: String.t(),
  preconditions: [term()],
  property: (term() -> boolean()),
  generator: StreamData.t(term()) | nil,
  scope: :module | :process | :cluster,
  criticality: :critical | :standard
}
```

### Output

```elixir
@type invariant_result ::
  {:holds, invariant_evidence()}
  | {:violated, counterexample()}

@type invariant_evidence :: %{
  invariant_name: String.t(),
  iterations_tested: pos_integer(),
  generator_description: String.t(),
  execution_time_ms: pos_integer(),
  proof_artifact_id: String.t(),
  timestamp: DateTime.t()
}
```

### Integration with StreamData

```elixir
defmodule PrismaticWhiteHacking.Contracts.InvariantVerifier do
  @moduledoc """
  Contract for invariant verification using property-based testing.

  Integrates with StreamData for property generation and shrinking.
  All invariant checks MUST produce a ProofArtifact on completion.
  """

  @callback check_invariant(request :: map()) ::
              {:holds, map()} | {:violated, map()}

  @callback generate_test_cases(spec :: map()) :: StreamData.t(term())

  @callback shrink_counterexample(counterexample :: term(), spec :: map()) :: term()
end
```

### Invariant Lifecycle

```
1. Receive invariant_request
2. Validate invariant_spec (preconditions, generator, property)
3. Generate test cases via StreamData (or custom generator)
4. Execute property check across generated cases
5. On violation: shrink counterexample to minimal reproduction
6. Produce ProofArtifact ({:holds, evidence} or {:violated, counterexample})
7. Submit to Trinity Gate validation
8. Emit chemical signal (white_invariant_verified or white_invariant_violated)
```

---

## 4. Interface Contract (Cross-Domain)

Cross-domain interfaces define how White Hacking agents communicate with agents in other color-coded domains. All cross-domain communication is unidirectional per interface and mediated through the platform's chemical signaling system.

### White -> Blue (Defense Evidence)

White sends verification results to Blue as defense evidence. Blue uses this evidence to strengthen defensive posture and validate that defensive measures work as intended.

```elixir
@type white_to_blue :: %{
  interface: :white_to_blue,
  direction: :outbound,
  payload_type: :defense_evidence,
  content: %{
    verification_id: String.t(),
    target_component: String.t(),
    property_verified: String.t(),
    result: :verified | :failed | :inconclusive,
    proof_artifact_ref: String.t(),
    confidence: float(),
    recommendations: [String.t()],
    timestamp: DateTime.t()
  }
}
```

**Blue's obligations**: Acknowledge receipt, incorporate into defense posture assessment, request re-verification on component changes.

### White -> Purple (Closure Evaluation)

White sends proof artifacts to Purple for closure evaluation. Purple uses these to determine whether a finding (from Red or Blue) can be formally closed.

```elixir
@type white_to_purple :: %{
  interface: :white_to_purple,
  direction: :outbound,
  payload_type: :closure_proof,
  content: %{
    finding_ref: String.t(),
    remediation_ref: String.t(),
    proof_artifact_ref: String.t(),
    methodology: atom(),
    result: :proven | :disproven | :inconclusive,
    confidence: float(),
    evidence_summary: String.t(),
    timestamp: DateTime.t()
  }
}
```

**Purple's obligations**: Evaluate proof against closure criteria, update finding status, request additional verification if confidence below threshold.

### White -> Gray (Formal Verification Response)

White sends formal verification results to Gray in response to boundary case analysis requests. Gray provides the boundary cases; White provides the formal proof.

```elixir
@type white_to_gray :: %{
  interface: :white_to_gray,
  direction: :outbound,
  payload_type: :boundary_verification,
  content: %{
    boundary_case_ref: String.t(),
    formal_proof_ref: String.t(),
    methodology: :lean4_formal | :qeve_formal | :boundary_analysis,
    verified_boundaries: [String.t()],
    failed_boundaries: [String.t()],
    confidence: float(),
    timestamp: DateTime.t()
  }
}
```

### Gray -> White (Inbound Request)

Gray sends boundary cases to White for formal verification.

```elixir
@type gray_to_white :: %{
  interface: :gray_to_white,
  direction: :inbound,
  payload_type: :boundary_verification_request,
  content: %{
    boundary_case_id: String.t(),
    target_module: module(),
    boundary_conditions: [term()],
    expected_behavior: String.t(),
    priority: :critical | :high | :medium | :low,
    deadline: DateTime.t() | nil
  }
}
```

### White -> Black: BLOCKED

There is NO direct interface between White and Black domains. All communication between White and Black MUST route through Purple. This is a hard architectural constraint enforced at the chemical signaling layer.

```
White -> Black: BLOCKED (compile-time enforcement)
White -> Purple -> Black: ALLOWED (mediated path)
Black -> Purple -> White: ALLOWED (mediated path)
Black -> White: BLOCKED (compile-time enforcement)
```

**Rationale**: White operates on verification and proof. Black operates on offensive simulation. Direct coupling would compromise the independence of verification results (NABLA Axiom 6: Source Independence).

---

## 5. Chemical Signals Contract

Chemical signals are the event-driven communication mechanism for White Hacking agents. All signals are emitted via the platform's telemetry system and consumed by registered listeners.

### Emitted Signals

| Signal | Emitted When | Payload |
|--------|-------------|---------|
| `white_verification_complete` | Any verification finishes (pass, fail, inconclusive) | `{verification_id, target, result, confidence, timestamp}` |
| `white_proof_generated` | A new ProofArtifact passes Trinity Gate | `{proof_id, type, methodology, confidence, target_ref, timestamp}` |
| `white_invariant_violated` | An invariant check discovers a violation | `{invariant_name, module, counterexample, shrunk_input, timestamp}` |

### Signal Emission Implementation

```elixir
defmodule PrismaticWhiteHacking.Signals do
  @moduledoc """
  Chemical signal emission for White Hacking domain.

  All signals are emitted via :telemetry and conform to the
  platform's chemical signaling protocol.
  """

  @spec emit_verification_complete(map()) :: :ok
  def emit_verification_complete(payload) do
    :telemetry.execute(
      [:prismatic, :white_hacking, :verification_complete],
      %{confidence: payload.confidence, duration_ms: payload.duration_ms},
      %{
        verification_id: payload.verification_id,
        target: payload.target,
        result: payload.result,
        timestamp: DateTime.utc_now()
      }
    )
  end

  @spec emit_proof_generated(map()) :: :ok
  def emit_proof_generated(payload) do
    :telemetry.execute(
      [:prismatic, :white_hacking, :proof_generated],
      %{confidence: payload.confidence},
      %{
        proof_id: payload.proof_id,
        type: payload.type,
        methodology: payload.methodology,
        target_ref: payload.target_ref,
        timestamp: DateTime.utc_now()
      }
    )
  end

  @spec emit_invariant_violated(map()) :: :ok
  def emit_invariant_violated(payload) do
    :telemetry.execute(
      [:prismatic, :white_hacking, :invariant_violated],
      %{severity: payload.severity},
      %{
        invariant_name: payload.invariant_name,
        module: payload.module,
        counterexample: payload.counterexample,
        shrunk_input: payload.shrunk_input,
        timestamp: DateTime.utc_now()
      }
    )
  end
end
```

### Listened Signals

| Signal | Source | Action |
|--------|--------|--------|
| `blue_defense_needs_verification` | Blue domain | Enqueue verification request for defensive component |
| `purple_closure_needs_proof` | Purple domain | Enqueue proof generation for finding closure |
| `gray_boundary_needs_verification` | Gray domain | Enqueue formal verification of boundary cases |

### Signal Listener Implementation

```elixir
defmodule PrismaticWhiteHacking.SignalHandler do
  @moduledoc """
  Handles inbound chemical signals from other domains.

  Registers telemetry handlers for signals that White Hacking
  agents need to respond to.
  """

  @spec attach() :: :ok
  def attach do
    :telemetry.attach_many(
      "white-hacking-signal-handler",
      [
        [:prismatic, :blue, :defense_needs_verification],
        [:prismatic, :purple, :closure_needs_proof],
        [:prismatic, :gray, :boundary_needs_verification]
      ],
      &handle_signal/4,
      %{}
    )
  end

  @spec handle_signal(
          :telemetry.event_name(),
          :telemetry.event_measurements(),
          :telemetry.event_metadata(),
          :telemetry.handler_config()
        ) :: :ok
  def handle_signal(event, measurements, metadata, _config) do
    case event do
      [:prismatic, :blue, :defense_needs_verification] ->
        enqueue_defense_verification(metadata)

      [:prismatic, :purple, :closure_needs_proof] ->
        enqueue_closure_proof(metadata)

      [:prismatic, :gray, :boundary_needs_verification] ->
        enqueue_boundary_verification(metadata)
    end
  end

  defp enqueue_defense_verification(metadata), do: :ok
  defp enqueue_closure_proof(metadata), do: :ok
  defp enqueue_boundary_verification(metadata), do: :ok
end
```

---

## 6. NABLA Integration Contract

All White Hacking verification operations are subject to NABLA Infinity epistemic framework requirements. This contract defines how White Hacking agents integrate with NABLA.

### Trinity Gate Requirement

Every Proof Artifact MUST pass all three Trinity Gate checks before emission:

| Gate | Check | White Hacking Application |
|------|-------|---------------------------|
| **Structural Consistency** | Graph theory validation | Proof dependency graph is acyclic, all references resolve |
| **Logical Consistency** | Rule-based validation | No contradictory evidence within the same proof chain |
| **Formal Necessity** | Modal logic + Lean4 | For critical proofs: machine-checked formal verification |

### Trinity Gate Integration

```elixir
defmodule PrismaticWhiteHacking.Contracts.TrinityGateIntegration do
  @moduledoc """
  Contract for Trinity Gate validation of White Hacking proof artifacts.

  ALL proof artifacts must pass Trinity Gate before:
  1. Being emitted as chemical signals
  2. Being stored in the proof repository
  3. Being sent to other domains (Blue, Purple, Gray)

  Failure at any gate level blocks emission entirely.
  """

  @callback validate_structural(proof :: map()) :: :pass | {:fail, String.t()}
  @callback validate_logical(proof :: map()) :: :pass | {:fail, String.t()}
  @callback validate_formal(proof :: map()) :: :pass | {:fail, String.t()} | :skip

  @doc """
  Run all three Trinity Gate checks.
  Returns :passed only if ALL gates pass.
  Formal gate may return :skip for non-critical proofs (tau < 0.95).
  """
  @callback validate(proof :: map()) ::
              {:passed, map()} | {:failed, gate :: atom(), reason :: String.t()}
end
```

### Confidence Validation

```elixir
@spec validate_confidence(proof_type :: atom(), confidence :: float(), context :: atom()) ::
        :ok | {:error, String.t()}
def validate_confidence(proof_type, confidence, context) do
  threshold = case context do
    :critical -> 0.95
    :standard -> 0.80
    :exploratory -> 0.60
    :informational -> 0.50
  end

  if confidence >= threshold do
    :ok
  else
    {:error,
     "Confidence #{confidence} below threshold #{threshold} " <>
     "for context #{context} on proof type #{proof_type}"}
  end
end
```

### NABLA Axiom Compliance Matrix

| Axiom | Enforcement | White Hacking Application |
|-------|-------------|---------------------------|
| **1. Signal Plurality** | HARD | Minimum 2 independent verification signals per proof |
| **2. Contradiction Evidence** | HARD | Counterexamples preserved alongside proofs, never discarded |
| **3. Absence Informative** | SOFT | Missing test coverage tracked as informational signal |
| **4. Time Decay** | HARD | All artifacts timestamped; proofs decay in relevance after code changes |
| **5. Unknown Valid** | HARD | :inconclusive is a valid and preserved result, never forced to :verified |
| **6. Source Independence** | SOFT | Independent verification methodologies weighted higher |
| **7. Provenance Mandatory** | HARD | Full trace from verification target to proof artifact |

### Provenance Chain

Every Proof Artifact MUST include a complete provenance chain:

```elixir
@type provenance :: %{
  operator: String.t(),
  authorized_by: String.t(),
  methodology_version: String.t(),
  inputs: [String.t()],
  tools: [String.t()],
  configuration: map(),
  trinity_gate_result: :passed | :failed,
  parent_artifacts: [String.t()],
  timestamp: DateTime.t()
}
```

---

## Contract Validation Rules

### Pre-conditions (ALL verification requests)

- `module` must be a valid, loaded module
- `function` must exist in the module (or `:*` for module-level verification)
- `properties_to_verify` must be a non-empty list of valid property specs
- Requesting agent must be a recognized platform agent
- Request must include a valid priority level

### Post-conditions (ALL verification results)

- Result must be one of `{:verified, _}`, `{:falsified, _}`, `{:inconclusive, _}`
- Proof artifacts must have confidence in range 0.0-1.0
- Proof artifacts must pass Trinity Gate before emission
- Timestamp must be >= request timestamp
- Provenance chain must be complete and non-empty
- All referenced artifacts must exist

### System Invariants

- Every verification request eventually receives exactly one result
- No verification operation modifies the system under test
- All proof artifacts are immutable after Trinity Gate validation
- White agents observe and report; they never prescribe fixes
- No direct White-Black communication path exists

---

## Error Handling

| Error Condition | Response | Signal |
|----------------|----------|--------|
| Target module not found | `{:error, :module_not_found}` | None |
| Target function not found | `{:error, :function_not_found}` | None |
| Timeout exceeded (all retries) | `{:inconclusive, partial_evidence}` | `white_verification_complete` |
| StreamData generator failure | `{:error, :generator_failure}` | None |
| Trinity Gate failure | Proof blocked, not emitted | Internal log only |
| Confidence below threshold | Proof blocked or downgraded | `white_verification_complete` with advisory |

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  contract_validation: "compile_time_and_runtime"
  trinity_gate: "mandatory_all_proofs"
  nabla_axioms: "full_compliance"
  cross_domain_isolation: "enforced"
  white_black_firewall: "hard_block"
```

---

## References

- [NABLA Infinity Doctrine](../../.aiad/doctrine/nabla-infinity.doctrine.md) - Epistemic framework
- [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) - Execution doctrine
- [AIAD Standard](../../.aiad/README.md) - Agent specification standard
- [Elixir Best Practices](../../.aiad/policies/elixir-best-practices.policy.md) - Code standards

---

*White Hacking Verification Contracts & Interfaces v1.0.0 - Prismatic Platform*
*Domain: white-hacking | Doctrine: NO MERCY, NO DOUBTS | NABLA: Full Compliance*
*Last Updated: 2026-01-31*
