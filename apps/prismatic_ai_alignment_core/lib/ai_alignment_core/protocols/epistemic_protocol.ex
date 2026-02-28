defprotocol PrismaticAiAlignmentCore.Protocols.EpistemicProtocol do
  @moduledoc """
  NABLA axiom enforcement protocol for epistemic operations.

  Provides a cross-adapter interface for validating that operations comply
  with the 7 non-negotiable NABLA axioms and pass the Trinity Gate
  three-layer validation. Ensures epistemic integrity across the platform.

  ## NABLA Axioms

  1. **Signal Plurality** - Minimum 2 independent signals for belief
  2. **Contradiction Evidence** - Preserve both sides of contradictions
  3. **Absence Informative** - Track missing signals
  4. **Time Decay** - Mandatory timestamps on all beliefs
  5. **Unknown Valid** - "I don't know" is a valid state
  6. **Source Independence** - Independent sources weighted higher
  7. **Provenance Mandatory** - All beliefs must be traceable

  ## Trinity Gate

  All three layers must pass:

  1. Structural Consistency (Graph Theory)
  2. Logical Consistency (Rule-Based)
  3. Formal Necessity (Modal Logic + Lean4)

  ## Examples

      defimpl PrismaticAiAlignmentCore.Protocols.EpistemicProtocol, for: MyAdapter do
        def validate_axioms(adapter, operation) do
          case check_all_axioms(operation) do
            {:ok, results} -> {:ok, results}
            {:error, violations} -> {:error, violations}
          end
        end

        def trinity_gate(adapter, decision) do
          with :ok <- check_structural(decision),
               :ok <- check_logical(decision),
               :ok <- check_formal(decision) do
            {:ok, :passed}
          end
        end
      end

  """

  @doc """
  Validates that an operation complies with all 7 NABLA axioms.

  Returns `{:ok, validation_result}` where `validation_result` is a map
  with per-axiom compliance status. Returns `{:error, violated_axioms}`
  where `violated_axioms` is a list of axiom atoms that were violated.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `operation` - Map describing the operation to validate

  """
  @spec validate_axioms(t(), map()) :: {:ok, map()} | {:error, [atom()]}
  def validate_axioms(adapter, operation)

  @doc """
  Applies the Trinity Gate three-layer validation to a decision.

  Returns `{:ok, :passed}` if all three layers pass.
  Returns `{:error, failed_layer}` where `failed_layer` is an atom
  identifying which layer failed (`:structural`, `:logical`, or `:formal`).

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `decision` - Map describing the decision to validate

  """
  @spec trinity_gate(t(), map()) :: {:ok, :passed} | {:error, atom()}
  def trinity_gate(adapter, decision)
end
