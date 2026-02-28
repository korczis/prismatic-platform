defprotocol PrismaticAiAlignmentCore.Protocols.VerificationProtocol do
  @moduledoc """
  Formal verification protocol bridging Lean4 and Prolog proof systems.

  Defines a cross-adapter interface for submitting properties for formal
  verification and validating proofs. Supports both automated theorem
  proving (Lean4) and logic programming (Prolog) backends.

  ## Examples

      defimpl PrismaticAiAlignmentCore.Protocols.VerificationProtocol, for: MyAdapter do
        def verify(adapter, property) do
          case Lean4.prove(property.statement) do
            {:ok, proof} -> {:ok, %{status: :verified, proof: proof}}
            {:error, reason} -> {:error, reason}
          end
        end

        def check_proof(adapter, proof) do
          Lean4.check(proof.statement, proof.evidence)
        end
      end

  """

  @doc """
  Submits a property for formal verification.

  The property map must contain at minimum a `:statement` key describing
  the property to verify. Returns `{:ok, result}` with verification outcome
  including `:status` (`:verified` | `:refuted` | `:unknown`) and optional
  `:proof` evidence. Returns `{:error, reason}` on failure.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `property` - Map describing the property to verify

  """
  @spec verify(t(), map()) :: {:ok, map()} | {:error, term()}
  def verify(adapter, property)

  @doc """
  Checks if a proof is valid.

  Validates a previously generated proof against its stated property.
  Returns `true` if the proof is valid, `false` otherwise.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `proof` - Map containing the proof to validate

  """
  @spec check_proof(t(), map()) :: boolean()
  def check_proof(adapter, proof)
end
