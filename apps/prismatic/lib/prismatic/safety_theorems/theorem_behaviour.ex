defmodule Prismatic.SafetyTheorems.TheoremBehaviour do
  @moduledoc """
  GENERATION 18/19 SAFETY THEOREM BEHAVIOUR

  Defines the interface that all safety theorems must implement.
  This behaviour ensures consistent verification, property testing,
  and runtime validation across all safety theorems.

  ## Generation 18 Theorems (Foundation)

  1. `HumanOverridePreservation` - Axiom: Human override always available
  2. `QualityPreservation` - Quality never degrades below floor
  3. `SafetyBoundedness` - All metrics within configured bounds
  4. `RegressionPrevention` - No regressions from evolutions
  5. `TerminationGuarantee` - All operations terminate

  ## Generation 19 Theorems (Advanced Safety)

  1. `QuantumSafetyCoherence` - Safety preserved across quantum collapse
     Formal: forall(q : QuantumState), safe(q) -> safe(collapse(q))

  2. `CrossSessionInvariance` - Safety invariants persist across sessions
     Formal: forall(s1, s2 : Session), safety_invariants(s1) = safety_invariants(s2)

  3. `ZeroDowntimeGuarantee` - Evolution never interrupts availability
     Formal: forall(e : Evolution), service_available_during(e) = true

  4. `MultiDimensionalBoundedness` - Evolution bounded in all 7 consciousness dimensions
     Formal: forall(d : Dimension), evolution_delta(d) <= MAX_SAFE_DELTA(d)

  5. `PlanetaryConsensusConvergence` - Global AI consensus converges safely
     Formal: forall(agents : GlobalAINetwork), consensus_converges_safely(agents)

  ## Required Callbacks

  1. `theorem_statement/0` - Returns the formal mathematical statement
  2. `verify/3` - Verifies the theorem between two states
  3. `generate_properties/0` - Returns property-based test generators
  4. `validate_runtime/1` - Validates current runtime state

  ## Implementation Example

      defmodule MySafetyTheorem do
        @behaviour Prismatic.SafetyTheorems.TheoremBehaviour

        @impl true
        def theorem_statement do
          "For all states s: invariant(s) = true"
        end

        @impl true
        def verify(pre_state, post_state, opts) do
          # Verification logic
          {:ok, :preserved}
        end

        @impl true
        def generate_properties do
          [property_name: &property_function/0]
        end

        @impl true
        def validate_runtime(state) do
          {:ok, :valid}
        end
      end

  ## Integration with AIAD

  All theorems implementing this behaviour are automatically:
  - Registered with the TheoremValidator
  - Monitored in real-time
  - Included in property-based test suites
  - Validated during evolution operations
  """

  @type state :: map()
  @type verification_result :: {:ok, atom()} | {:error, atom(), map()}
  @type validation_result :: {:ok, :valid} | {:error, term()}
  @type property_generator :: {atom(), function()}

  @doc """
  Returns the formal mathematical statement of the theorem.

  This should be a clear, precise statement that can be understood
  by both humans and formal verification systems.

  ## Example

      def theorem_statement do
        \"\"\"
        QUALITY PRESERVATION THEOREM
        For all states s and evolution operations e:
          Q(apply(e, s)) >= Q(s) - epsilon
        \"\"\"
      end
  """
  @callback theorem_statement() :: String.t()

  @doc """
  Verify that the theorem holds between two states.

  ## Parameters

  - `pre_state` - The state before an operation
  - `post_state` - The state after an operation
  - `opts` - Optional configuration (e.g., epsilon tolerance)

  ## Returns

  - `{:ok, :preserved}` - Theorem holds
  - `{:error, reason, details}` - Theorem violated with details
  """
  @callback verify(state(), state(), keyword()) :: verification_result()

  @doc """
  Generate property-based test properties for this theorem.

  Returns a list of tuples where each tuple contains:
  - Property name (atom)
  - Property function (0-arity function returning boolean)

  These properties are used with StreamData for exhaustive testing.

  ## Example

      def generate_properties do
        [
          invariant_preservation: &property_invariant/0,
          monotonicity: &property_monotonic/0
        ]
      end
  """
  @callback generate_properties() :: [property_generator()]

  @doc """
  Validate that the current runtime state satisfies the theorem.

  This is called periodically by the monitoring system to ensure
  the theorem is being maintained in real-time.

  ## Parameters

  - `runtime_state` - Current system state including metrics

  ## Returns

  - `{:ok, :valid}` - State satisfies theorem
  - `{:error, reason}` - State violates theorem
  """
  @callback validate_runtime(map()) :: validation_result()

  # ============================================================================
  # Optional Callbacks with Defaults
  # ============================================================================

  @doc """
  Returns the theorem's priority level.

  Higher priority theorems are checked first and violations
  trigger more severe responses.

  Default: 1 (normal priority)
  """
  @callback priority() :: non_neg_integer()

  @doc """
  Returns whether this theorem is an axiom (always true by definition).

  Axioms cannot be violated - they define the system's fundamental
  constraints. The Human Override Preservation theorem is an axiom.

  Default: false
  """
  @callback is_axiom?() :: boolean()

  @doc """
  Returns the theorem's violation severity.

  Default: :high
  """
  @callback violation_severity() :: :critical | :high | :medium | :low

  @optional_callbacks priority: 0, is_axiom?: 0, violation_severity: 0
end
