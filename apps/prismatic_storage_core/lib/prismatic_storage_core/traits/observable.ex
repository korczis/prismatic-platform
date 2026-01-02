defmodule PrismaticStorageCore.Traits.Observable do
  @moduledoc """
  Event observation trait for monitoring storage operations.

  This trait provides event emission capabilities for monitoring and
  auditing storage operations. It enables real-time observation of
  storage events and supports flexible subscription mechanisms.

  ## Event Types

  - `:put` - Item was stored
  - `:get` - Item was retrieved
  - `:delete` - Item was deleted
  - `:query` - Query was executed
  - `:transaction` - Transaction operations

  ## Examples

      defmodule MyAdapter do
        @behaviour PrismaticStorageCore.Traits.Observable

        def subscribe(adapter, events, callback) do
          # Subscribe to specific events
          EventManager.subscribe(adapter.id, events, callback)
        end

        def emit_event(adapter, event_type, metadata) do
          # Emit event to all subscribers
          EventManager.emit(adapter.id, event_type, metadata)
        end
      end

  ## Doctests

      defmodule TestObservableAdapter do
        @behaviour PrismaticStorageCore.Traits.Observable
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
      {:ok, {sub_id, adapter}} = TestObservableAdapter.subscribe(adapter, [:put, :delete], callback)
      TestObservableAdapter.emit_event(adapter, :put, %{key: "test", value: "data"})
      :ok
      receive do
        {:put, %{key: "test", value: "data"}} -> :received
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

  @doc """
  Subscribes to storage events.

  Returns `{:ok, subscription}` where subscription can be used to unsubscribe,
  or `{:error, reason}` on failure.

  ## Events

  - `:put` - Fired when data is stored
  - `:get` - Fired when data is retrieved
  - `:delete` - Fired when data is deleted
  - `:query` - Fired when a query is executed
  - `:transaction` - Fired for transaction events
  - `:error` - Fired when errors occur

  ## Examples

      adapter = %MyAdapter{}
      callback = fn _event_type, _metadata -> :ok end
      MyAdapter.subscribe(adapter, [:put, :delete], callback)
      {:ok, subscription_id}

      error_callback = fn _event_type, _metadata -> :ok end
      MyAdapter.subscribe(adapter, [:error], error_callback)
      {:ok, error_subscription_id}

  """
  @callback subscribe(adapter(), [event_type()], callback()) ::
              {:ok, subscription()} | {:error, error()}

  @doc """
  Unsubscribes from storage events.

  Returns `:ok` on success or `{:error, reason}` on failure.

  ## Examples

      {:ok, subscription} = MyAdapter.subscribe(adapter, [:put], callback)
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

  - `:key` - The key involved in the operation
  - `:value` - The value (for put operations)
  - `:timestamp` - When the event occurred
  - `:adapter_id` - Identifier of the adapter
  - `:operation_id` - Unique operation identifier

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.emit_event(adapter, :put, %{
        key: "user:123",
        value: %{name: "John"},
        timestamp: System.system_time(:millisecond),
        adapter_id: adapter.id
      })
      :ok

      MyAdapter.emit_event(adapter, :delete, %{
        key: "user:123",
        timestamp: System.system_time(:millisecond)
      })
      :ok

  """
  @callback emit_event(adapter(), event_type(), event_metadata()) :: :ok

  @optional_callbacks unsubscribe: 2

  @doc """
  Returns the associated types for this trait.

  ## Examples

      PrismaticStorageCore.Traits.Observable.associated_types(MyAdapter)
      %{event_type: :atom, event_metadata: :map, callback: :function, subscription: :term}

  """
  @spec associated_types(module()) :: map()
  @doc """
  Executes associated types.

    iex> PrismaticStorageCore.Traits.Observable.associated_types(arg_1)
    result

    iex> PrismaticStorageCore.Traits.Observable.associated_types(arg_2)
    result

    iex> PrismaticStorageCore.Traits.Observable.associated_types(arg_3)
    result
  """
  def associated_types(_adapter_module) do
    %{
      event_type: :atom,
      event_metadata: :map,
      callback: :function,
      subscription: :term
    }
  end

  @doc """
  Returns the associated constants for this trait.

  ## Examples

      PrismaticStorageCore.Traits.Observable.associated_constants(MyAdapter)
      %{supported_events: [:put, :get, :delete, :query, :transaction], async_events: true, event_buffer_size: 1000}

  """
  @spec associated_constants(module()) :: map()
  @doc """
  Executes associated constants.

    iex> PrismaticStorageCore.Traits.Observable.associated_constants(arg_1)
    result

    iex> PrismaticStorageCore.Traits.Observable.associated_constants(arg_2)
    result

    iex> PrismaticStorageCore.Traits.Observable.associated_constants(arg_3)
    result
  """
  def associated_constants(_adapter_module) do
    %{
      supported_events: [:put, :get, :delete, :query, :transaction],
      async_events: true,
      event_buffer_size: 1000
    }
  end
end
