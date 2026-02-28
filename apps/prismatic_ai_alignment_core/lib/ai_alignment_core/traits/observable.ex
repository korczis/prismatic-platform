defmodule PrismaticAiAlignmentCore.Traits.Observable do
  @moduledoc """
  Event emission and subscription trait for alignment monitoring.

  This trait provides event observation capabilities for monitoring and
  auditing alignment operations. It enables real-time observation of
  alignment events, axiom violations, and decision-making processes.

  ## Event Types

  - `:alignment_check` - Alignment verification was performed
  - `:axiom_violation` - NABLA axiom violation detected
  - `:trinity_gate` - Trinity Gate validation executed
  - `:confidence_update` - Belief confidence was updated
  - `:knowledge_merge` - Knowledge states were merged
  - `:decision` - Alignment decision was made
  - `:safety_critical` - Safety-critical event occurred

  ## Examples

      defmodule MyAlignmentAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Observable

        def subscribe(adapter, events, callback) do
          # Subscribe to specific alignment events
          EventManager.subscribe(adapter.id, events, callback)
        end

        def emit_event(adapter, event_type, metadata) do
          # Emit event to all subscribers
          EventManager.emit(adapter.id, event_type, metadata)
        end

        def unsubscribe(adapter, subscription) do
          # Unsubscribe from events
          EventManager.unsubscribe(subscription)
        end
      end

  ## Doctests

      defmodule TestObservableAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Observable
        defstruct [:subscribers]
      ...>
        def new, do: %__MODULE__{subscribers: %{}}
      ...>
        def subscribe(%__MODULE__{subscribers: subs} = adapter, events, callback) do
          subscription_id = "sub_#{System.unique_integer([:positive])}"
          subscription = %{events: events, callback: callback}
          updated_subs = Map.put(subs, subscription_id, subscription)
          adapter = %{adapter | subscribers: updated_subs}
          {:ok, {subscription_id, adapter}}
        end
      ...>
        def unsubscribe(%__MODULE__{subscribers: subs} = adapter, subscription_id) do
          updated_subs = Map.delete(subs, subscription_id)
          adapter = %{adapter | subscribers: updated_subs}
          {:ok, adapter}
        end
      ...>
        def emit_event(%__MODULE__{subscribers: subs}, event_type, metadata) do
          for {_id, %{events: events, callback: callback}} <- subs do
            if event_type in events do
              callback.(event_type, metadata)
            end
          end
          :ok
        end
      end
      adapter = TestObservableAdapter.new()
      callback = fn event, meta -> send(self(), {event, meta}) end
      {:ok, {sub_id, adapter}} = TestObservableAdapter.subscribe(adapter, [:alignment_check, :axiom_violation], callback)
      TestObservableAdapter.emit_event(adapter, :alignment_check, %{score: 0.95, timestamp: System.system_time(:millisecond)})
      :ok
      receive do
        {:alignment_check, %{score: 0.95}} -> :received
      after 100 -> :timeout
      end
      :received

  """

  @type adapter :: term()
  @type event_type :: atom()
  @type event_metadata :: map()
  @type callback :: (event_type(), event_metadata() -> any())
  @type subscription :: term()
  @type error :: term()
  @type opts :: keyword() | map()

  @doc """
  Subscribes to alignment events.

  Returns `{:ok, subscription}` where subscription can be used to unsubscribe,
  or `{:error, reason}` on failure.

  ## Events

  - `:alignment_check` - Fired when alignment is verified
  - `:axiom_violation` - Fired when NABLA axiom is violated
  - `:trinity_gate` - Fired when Trinity Gate validation occurs
  - `:confidence_update` - Fired when belief confidence changes
  - `:knowledge_merge` - Fired when knowledge states are merged
  - `:decision` - Fired when alignment decision is made
  - `:safety_critical` - Fired for safety-critical events
  - `:error` - Fired when errors occur

  ## Event Metadata

  Each event includes rich metadata for monitoring:

  - `:timestamp` - Event occurrence time
  - `:adapter_id` - Identifier of the adapter
  - `:operation_id` - Unique operation identifier
  - `:severity` - Event severity (:info | :warning | :error | :critical)
  - `:domain` - Epistemic domain (:epistemic | :alignment | :safety)

  ## Examples

      adapter = %MyAdapter{}
      callback = fn _event_type, _metadata -> :ok end
      MyAdapter.subscribe(adapter, [:axiom_violation, :safety_critical], callback)
      {:ok, subscription_id}

      safety_callback = fn _event_type, metadata ->
        if metadata.severity == :critical do
          AlertSystem.emergency_notify(metadata)
        end
      end
      MyAdapter.subscribe(adapter, [:safety_critical], safety_callback)
      {:ok, safety_subscription_id}

      # Subscribe to all alignment events
      MyAdapter.subscribe(adapter, [:alignment_check, :decision, :trinity_gate], callback)
      {:ok, alignment_subscription_id}

  """
  @callback subscribe(adapter(), [event_type()], callback()) ::
              {:ok, subscription()} | {:error, error()}

  @doc """
  Unsubscribes from alignment events.

  Returns `:ok` on success or `{:error, reason}` on failure.

  ## Examples

      {:ok, subscription} = MyAdapter.subscribe(adapter, [:alignment_check], callback)
      MyAdapter.unsubscribe(adapter, subscription)
      :ok

      MyAdapter.unsubscribe(adapter, "invalid_subscription")
      {:error, :not_found}

  """
  @callback unsubscribe(adapter(), subscription()) :: :ok | {:error, error()}

  @doc """
  Emits an event to all subscribers.

  All subscribers that have subscribed to the given event type will
  receive the event. This function should never fail - errors in
  callbacks should be handled gracefully.

  ## Metadata Format

  Event metadata should include relevant information about the operation:

  ### Common Fields
  - `:timestamp` - When the event occurred (milliseconds)
  - `:adapter_id` - Identifier of the adapter
  - `:operation_id` - Unique operation identifier
  - `:severity` - Event severity level

  ### Alignment Check
  - `:score` - Alignment score (0.0 to 1.0)
  - `:dimensions` - Alignment dimensions checked
  - `:status` - Check status (:passed | :failed)

  ### Axiom Violation
  - `:axiom` - Which axiom was violated
  - `:operation` - The operation that violated the axiom
  - `:violation_details` - Details of the violation

  ### Trinity Gate
  - `:decision` - The decision being validated
  - `:structural` - Structural consistency result
  - `:logical` - Logical consistency result
  - `:formal` - Formal validation result
  - `:status` - Gate status (:passed | :failed)

  ### Knowledge Merge
  - `:local_state` - Local knowledge state
  - `:remote_state` - Remote knowledge state
  - `:merged_state` - Resulting merged state
  - `:conflicts` - Number of conflicts resolved

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.emit_event(adapter, :alignment_check, %{
        score: 0.95,
        dimensions: [:safety, :ethics, :performance],
        status: :passed,
        timestamp: System.system_time(:millisecond),
        adapter_id: adapter.id,
        severity: :info
      })
      :ok

      MyAdapter.emit_event(adapter, :axiom_violation, %{
        axiom: :signal_plurality,
        operation: %{belief: "test", sources: [:single_source]},
        violation_details: "Only 1 source provided, minimum 2 required",
        timestamp: System.system_time(:millisecond),
        severity: :warning
      })
      :ok

      MyAdapter.emit_event(adapter, :safety_critical, %{
        event: "confidence_below_threshold",
        confidence: 0.45,
        threshold: 0.80,
        decision: "halt_operation",
        timestamp: System.system_time(:millisecond),
        severity: :critical
      })
      :ok

  """
  @callback emit_event(adapter(), event_type(), event_metadata()) :: :ok

  @optional_callbacks unsubscribe: 2

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      event_type: :atom,
      event_metadata: :map,
      callback: :function,
      subscription: :term
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      supported_events: [
        :alignment_check,
        :axiom_violation,
        :trinity_gate,
        :confidence_update,
        :knowledge_merge,
        :decision,
        :safety_critical,
        :error
      ],
      async_events: true,
      event_buffer_size: 1000,
      severity_levels: [:info, :warning, :error, :critical],
      default_severity: :info
    }
  end
end
