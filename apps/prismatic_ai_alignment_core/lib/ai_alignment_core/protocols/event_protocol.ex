defprotocol PrismaticAiAlignmentCore.Protocols.EventProtocol do
  @moduledoc """
  Event emission protocol for alignment monitoring.

  Provides a unified interface for emitting alignment events and subscribing
  to event streams. Events are the primary mechanism for observability in the
  alignment system, enabling real-time monitoring, alerting, and audit logging.

  ## Event Types

  Common event types include:

  - `:alignment_assessed` - An alignment assessment was completed
  - `:drift_detected` - Alignment drift was detected
  - `:violation_found` - A safety constraint was violated
  - `:checkpoint_created` - An evolution checkpoint was created
  - `:axiom_enforced` - A NABLA axiom was enforced

  ## Examples

      defimpl PrismaticAiAlignmentCore.Protocols.EventProtocol, for: MyAdapter do
        def emit(adapter, event_type, metadata) do
          :telemetry.execute([:alignment, event_type], %{}, metadata)
          :ok
        end

        def subscribe(adapter, event_types) do
          ref = make_ref()
          {:ok, ref}
        end
      end

  """

  @doc """
  Emits an alignment event with the given type and metadata.

  Always returns `:ok`. Event emission is fire-and-forget; failures
  in downstream handlers do not propagate back to the emitter.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `event_type` - Atom identifying the event type
  - `metadata` - Map of event metadata

  """
  @spec emit(t(), atom(), map()) :: :ok
  def emit(adapter, event_type, metadata)

  @doc """
  Subscribes to events matching the given event types.

  Returns `{:ok, reference}` where `reference` can be used to unsubscribe.
  Returns `{:error, reason}` if subscription fails.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `event_types` - List of event type atoms to subscribe to

  """
  @spec subscribe(t(), [atom()]) :: {:ok, reference()} | {:error, term()}
  def subscribe(adapter, event_types)
end
