defprotocol PrismaticAiAlignmentCore.Protocols.DecisionProtocol do
  @moduledoc """
  Decision envelope protocol for wrapping alignment decisions with metadata.

  Provides a standard way to wrap raw decisions with provenance, confidence,
  and audit metadata. Decision envelopes enable end-to-end traceability
  of alignment decisions through the system.

  ## Envelope Structure

  A decision envelope typically contains:

  - `:decision` - The core decision value
  - `:confidence` - Confidence level (0.0-1.0)
  - `:provenance` - Origin and reasoning chain
  - `:timestamp` - When the decision was made
  - `:envelope_id` - Unique identifier for the envelope

  ## Examples

      defimpl PrismaticAiAlignmentCore.Protocols.DecisionProtocol, for: MyAdapter do
        def wrap(adapter, decision, metadata) do
          envelope = %{
            decision: decision,
            confidence: Map.get(metadata, :confidence, 0.5),
            provenance: Map.get(metadata, :provenance, %{}),
            timestamp: DateTime.utc_now(),
            envelope_id: generate_id()
          }
          {:ok, envelope}
        end

        def unwrap(adapter, envelope) do
          {:ok, envelope.decision, Map.delete(envelope, :decision)}
        end
      end

  """

  @doc """
  Wraps a decision with provenance and confidence metadata.

  Returns `{:ok, envelope}` where `envelope` is a map containing
  the decision along with its metadata. Returns `{:error, reason}`
  if wrapping fails.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `decision` - The raw decision value to wrap
  - `metadata` - Map of metadata to attach (confidence, provenance, etc.)

  """
  @spec wrap(t(), term(), map()) :: {:ok, map()} | {:error, term()}
  def wrap(adapter, decision, metadata)

  @doc """
  Unwraps a decision envelope, extracting the core decision and metadata.

  Returns `{:ok, decision, metadata}` where `decision` is the unwrapped
  core value and `metadata` is the envelope metadata.
  Returns `{:error, reason}` if the envelope is invalid.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `envelope` - The decision envelope to unwrap

  """
  @spec unwrap(t(), map()) :: {:ok, term(), map()} | {:error, term()}
  def unwrap(adapter, envelope)
end
