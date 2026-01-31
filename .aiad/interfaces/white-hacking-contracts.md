# White Hacking Interface Contracts

**Version**: 1.0.0
**Created**: 2026-01-31
**Status**: Production Ready
**Classification**: Interface Specification - Verification Domain
**Doctrine**: NO MERCY, NO DOUBTS

---

## Overview

This document defines the formal interface contracts for the White Hacking verification domain. All data exchange between White Hacking agents and other platform components MUST conform to these contracts. These are Elixir behaviours that define the shape of all verification artifacts.

---

## 1. ProofArtifact Behaviour

The ProofArtifact is the primary output of all White Hacking verification operations. Every proof, certificate, and validation report implements this behaviour.

```elixir
defmodule PrismaticWhiteHacking.ProofArtifact do
  @moduledoc """
  Behaviour for all White Hacking proof artifacts.

  Every verification result produced by White agents MUST implement
  this behaviour. The ProofArtifact is the atomic unit of verification
  evidence in the Prismatic Platform.

  Nabla Infinity compliance:
  - proof_id: unique, traceable (Provenance Mandatory)
  - timestamp: mandatory (Time Decay)
  - confidence: 0.0-1.0 calibrated (Signal Plurality)
  - provenance: full chain (Provenance Mandatory)
  """

  @type proof_result :: :proven | :disproven | :inconclusive
  @type methodology ::
          :formal_proof_lean4
          | :formal_proof_qeve
          | :model_checking
          | :property_based_test
          | :contract_test
          | :load_test
          | :fault_injection
          | :example_based_test
  @type confidence :: float()

  @doc "Unique proof identifier. Format: WP-{uuid}"
  @callback proof_id() :: String.t()

  @doc "System component or property under verification"
  @callback target() :: String.t()

  @doc "Verification methodology used (L0-L5)"
  @callback methodology() :: methodology()

  @doc """
  Complete evidence chain supporting the proof result.
  Must include: test output, execution logs, statistical summaries,
  or formal proof references.
  """
  @callback evidence() :: map()

  @doc """
  Verification result.
  - :proven - property verified to hold
  - :disproven - property verified to NOT hold
  - :inconclusive - insufficient evidence to determine
  """
  @callback result() :: proof_result()

  @doc """
  Calibrated confidence score 0.0-1.0.
  Must meet context-appropriate threshold (tau).
  """
  @callback confidence() :: confidence()

  @doc "UTC timestamp of proof generation. Mandatory per Time Decay axiom."
  @callback timestamp() :: DateTime.t()

  @doc """
  Full provenance chain from artifact to verification method,
  inputs, operator, and authorization. Mandatory per Provenance axiom.
  """
  @callback provenance() :: map()
end
```

### ProofArtifact Implementation Example

```elixir
defmodule PrismaticWhiteHacking.Proofs.GenServerStateConsistency do
  @behaviour PrismaticWhiteHacking.ProofArtifact

  defstruct [
    :id, :target_module, :method, :test_runs,
    :failures, :proof_result, :conf, :ts, :prov
  ]

  @impl true
  def proof_id, do: "WP-" <> UUID.uuid4()

  @impl true
  def target, do: "PrismaticPerimeter.RatingEngine GenServer state consistency"

  @impl true
  def methodology, do: :property_based_test

  @impl true
  def evidence do
    %{
      test_framework: "StreamData",
      total_runs: 10_000,
      failures: 0,
      properties_tested: [
        "state_after_concurrent_calls_equals_sequential",
        "no_state_corruption_under_message_flood",
        "restart_preserves_last_known_good_state"
      ],
      execution_log: "path/to/log"
    }
  end

  @impl true
  def result, do: :proven

  @impl true
  def confidence, do: 0.95

  @impl true
  def timestamp, do: DateTime.utc_now()

  @impl true
  def provenance do
    %{
      operator: "white-invariant-prover",
      authorized_by: "white-verifier-commander",
      methodology_version: "1.0.0",
      inputs: ["PrismaticPerimeter.RatingEngine source"],
      tools: ["StreamData 0.6.0", "ExUnit"],
      trinity_gate_result: :passed
    }
  end
end
```

---

## 2. VerificationRequest Behaviour

The VerificationRequest defines the contract for requesting verification from White Hacking agents. Blue Commander, Purple Coordinator, and ARCHER SUPREME use this interface.

```elixir
defmodule PrismaticWhiteHacking.VerificationRequest do
  @moduledoc """
  Behaviour for verification requests sent to White Hacking agents.

  Any platform component requesting verification MUST conform to this
  contract. The request specifies WHAT to verify and at what priority,
  but NOT how (methodology selection is White's responsibility).
  """

  @type target_type ::
          :invariant
          | :contract
          | :robustness
          | :safety
          | :regression
  @type priority :: :critical | :high | :medium | :low

  @doc "Unique identifier for this verification request"
  @callback target_id() :: String.t()

  @doc """
  Type of verification requested.
  - :invariant - system property that must always hold
  - :contract - interface contract between components
  - :robustness - behavior under degraded conditions
  - :safety - formal safety property
  - :regression - re-verification of previously proven property
  """
  @callback target_type() :: target_type()

  @doc """
  Priority determines scheduling and resource allocation.
  - :critical - immediate verification, blocks deployment
  - :high - next available slot
  - :medium - within current verification cycle
  - :low - backlog
  """
  @callback priority() :: priority()

  @doc "Agent or component requesting verification"
  @callback requested_by() :: String.t()

  @doc "Optional deadline. nil means no deadline."
  @callback deadline() :: DateTime.t() | nil

  @doc "Optional: specific property or contract to verify"
  @callback property() :: String.t() | nil

  @doc "Optional: additional context for the verification"
  @callback context() :: map()
end
```

### VerificationRequest Implementation Example

```elixir
defmodule PrismaticWhiteHacking.Requests.BlueInvariantCheck do
  @behaviour PrismaticWhiteHacking.VerificationRequest

  defstruct [:id, :type, :prio, :requester, :dead, :prop, :ctx]

  @impl true
  def target_id, do: "VR-" <> UUID.uuid4()

  @impl true
  def target_type, do: :invariant

  @impl true
  def priority, do: :high

  @impl true
  def requested_by, do: "blue-commander"

  @impl true
  def deadline, do: nil

  @impl true
  def property, do: "rate_limiter_never_exceeds_configured_threshold"

  @impl true
  def context do
    %{
      component: "PrismaticPerimeter.RateLimiter",
      recent_change: "Updated threshold from 100 to 200 req/s",
      related_ticket: "PLAT-1450"
    }
  end
end
```

---

## 3. VerificationResult Behaviour

The VerificationResult defines the contract for verification responses sent from White Hacking agents back to requestors.

```elixir
defmodule PrismaticWhiteHacking.VerificationResult do
  @moduledoc """
  Behaviour for verification results returned by White Hacking agents.

  Every verification request receives a result conforming to this
  contract. The result includes the proof artifact reference, status,
  and human-readable summary.
  """

  @type status :: :verified | :failed | :inconclusive | :rejected | :partial

  @doc "Identifier of the original VerificationRequest this responds to"
  @callback request_id() :: String.t()

  @doc """
  Verification status.
  - :verified - property holds, proof generated
  - :failed - property does NOT hold, evidence of failure
  - :inconclusive - insufficient evidence to determine
  - :rejected - request out of scope or unauthorized
  - :partial - resource exhaustion, partial results available
  """
  @callback status() :: status()

  @doc """
  Reference to the ProofArtifact produced by this verification.
  nil if status is :rejected.
  """
  @callback proof_artifact() :: String.t() | nil

  @doc "Human-readable summary of the verification outcome"
  @callback summary() :: String.t()

  @doc "Confidence score from the underlying proof (0.0-1.0)"
  @callback confidence() :: float() | nil

  @doc "UTC timestamp of result generation"
  @callback timestamp() :: DateTime.t()

  @doc """
  Recommendations (observational only, not prescriptive).
  White agents observe and report. They do not prescribe fixes.
  """
  @callback recommendations() :: [String.t()]
end
```

### VerificationResult Implementation Example

```elixir
defmodule PrismaticWhiteHacking.Results.InvariantVerified do
  @behaviour PrismaticWhiteHacking.VerificationResult

  defstruct [:req_id, :stat, :proof_ref, :sum, :conf, :ts, :recs]

  @impl true
  def request_id, do: "VR-abc123"

  @impl true
  def status, do: :verified

  @impl true
  def proof_artifact, do: "WP-def456"

  @impl true
  def summary do
    "Rate limiter threshold invariant verified via property-based testing. " <>
    "10,000 concurrent request simulations, 0 threshold violations observed. " <>
    "Confidence 0.95."
  end

  @impl true
  def confidence, do: 0.95

  @impl true
  def timestamp, do: DateTime.utc_now()

  @impl true
  def recommendations do
    [
      "Coverage gap: cold-start behavior not tested (system assumed warm)",
      "Re-verification recommended after next threshold configuration change"
    ]
  end
end
```

---

## 4. Cross-Domain Interface Summary

### Blue-White Interface

```
BlueInvariant (Blue --> White):
  invariant_id:  String.t()         # unique identifier
  target:        String.t()         # component to verify
  property:      String.t()         # invariant to check
  priority:      :critical | :high | :medium | :low
  deadline:      DateTime.t() | nil

WhiteVerification (White --> Blue):
  target_id:       String.t()       # component identifier
  property:        String.t()       # what was verified
  result:          :verified | :failed | :inconclusive
  evidence:        String.t()       # proof artifact reference
  confidence:      float()
  recommendations: [String.t()]     # observational only
```

### Purple-White Interface

```
PurpleClosure (Purple --> White):
  closure_id:          String.t()   # identifier
  finding:             String.t()   # original finding
  remediation:         String.t()   # applied fix
  verification_needed: String.t()   # what to verify
  priority:            :critical | :high | :medium | :low

WhiteProof (White --> Purple):
  proof_id:        String.t()       # unique identifier
  related_finding: String.t()       # Red/Blue finding reference
  methodology:     atom()           # verification method
  evidence:        map()            # complete evidence chain
  result:          :proven | :disproven | :inconclusive
  confidence:      float()
```

---

## 5. Contract Validation Rules

### Pre-conditions (ALL requests)

- `target_id` must be non-empty string
- `target_type` must be a valid atom from the type union
- `priority` must be a valid atom from the priority union
- `requested_by` must identify a recognized platform agent

### Post-conditions (ALL results)

- `request_id` must match an existing request
- `status` must be a valid atom from the status union
- `proof_artifact` must reference an existing ProofArtifact (unless :rejected)
- `timestamp` must be >= request timestamp
- `confidence` must be in range 0.0-1.0 (unless nil for :rejected)

### Invariants

- Every VerificationRequest eventually receives exactly one VerificationResult
- Every VerificationResult with status :verified references a Trinity-Gate-validated ProofArtifact
- No VerificationResult modifies system state
- All artifacts are immutable after Trinity Gate validation

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  contract_validation: "compile_time_and_runtime"
```

---

*White Hacking Interface Contracts v1.0.0 - Prismatic Platform*
*Last Updated: 2026-01-31*
