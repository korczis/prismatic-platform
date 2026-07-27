defmodule PrismaticStorageCore.Traits.ObservableTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Traits.Observable

  # Test adapter implementation
  defmodule TestObservableAdapter do
    @behaviour Observable

    defstruct [:id, :subscribers, :event_buffer]

    def new(opts \\ []) do
      %__MODULE__{
        id: Keyword.get(opts, :id, "adapter_#{System.unique_integer([:positive])}"),
        subscribers: %{},
        event_buffer: []
      }
    end

    @impl true
    def subscribe(%__MODULE__{subscribers: subs} = adapter, events, callback) do
      subscription_id = generate_subscription_id()
      subscription = %{events: events, callback: callback}
      updated_subs = Map.put(subs, subscription_id, subscription)
      adapter = %{adapter | subscribers: updated_subs}
      {:ok, {subscription_id, adapter}}
    end

    @impl true
    def unsubscribe(%__MODULE__{subscribers: subs} = adapter, subscription_id) do
      case Map.has_key?(subs, subscription_id) do
        true ->
          updated_subs = Map.delete(subs, subscription_id)
          {:ok, %{adapter | subscribers: updated_subs}}

        false ->
          {:error, :not_found}
      end
    end

    @impl true
    def emit_event(
          %__MODULE__{subscribers: subs, event_buffer: buffer} = adapter,
          event_type,
          metadata
        ) do
      # Emit to all matching subscribers
      for {_id, %{events: events, callback: callback}} <- subs do
        if event_type in events do
          try do
            callback.(event_type, metadata)
          rescue
            _ -> :ok
          end
        end
      end

      # Add to buffer for testing
      updated_buffer = [{event_type, metadata} | buffer]
      %{adapter | event_buffer: updated_buffer}
    end

    defp generate_subscription_id do
      "sub_#{System.unique_integer([:positive, :monotonic])}"
    end
  end

  describe "associated_types/1" do
    test "returns correct type map" do
      types = Observable.associated_types(TestObservableAdapter)

      assert types == %{
               event_type: :atom,
               event_metadata: :map,
               callback: :function,
               subscription: :term
             }
    end

    test "type map has all required keys" do
      types = Observable.associated_types(TestObservableAdapter)

      assert Map.has_key?(types, :event_type)
      assert Map.has_key?(types, :event_metadata)
      assert Map.has_key?(types, :callback)
      assert Map.has_key?(types, :subscription)
    end
  end

  describe "associated_constants/1" do
    test "returns correct constants map" do
      constants = Observable.associated_constants(TestObservableAdapter)

      assert constants.supported_events == [:put, :get, :delete, :query, :transaction]
      assert constants.async_events == true
      assert constants.event_buffer_size == 1000
    end

    test "supported events include standard event types" do
      constants = Observable.associated_constants(TestObservableAdapter)

      assert :put in constants.supported_events
      assert :get in constants.supported_events
      assert :delete in constants.supported_events
      assert :query in constants.supported_events
      assert :transaction in constants.supported_events
    end
  end

  describe "subscribe/3" do
    test "subscribes to single event" do
      adapter = TestObservableAdapter.new()
      callback = fn event, _meta -> send(self(), {:event, event}) end

      {:ok, {subscription_id, adapter}} =
        TestObservableAdapter.subscribe(adapter, [:put], callback)

      assert is_binary(subscription_id)
      assert String.starts_with?(subscription_id, "sub_")
      assert map_size(adapter.subscribers) == 1
    end

    test "subscribes to multiple events" do
      adapter = TestObservableAdapter.new()
      callback = fn event, _meta -> send(self(), {:event, event}) end

      {:ok, {_sub_id, adapter}} =
        TestObservableAdapter.subscribe(adapter, [:put, :get, :delete], callback)

      assert map_size(adapter.subscribers) == 1
      [subscription] = Map.values(adapter.subscribers)
      assert :put in subscription.events
      assert :get in subscription.events
      assert :delete in subscription.events
    end

    test "supports multiple subscribers" do
      adapter = TestObservableAdapter.new()
      callback1 = fn _event, _meta -> :ok end
      callback2 = fn _event, _meta -> :ok end
      callback3 = fn _event, _meta -> :ok end

      {:ok, {_sub1, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback1)
      {:ok, {_sub2, adapter}} = TestObservableAdapter.subscribe(adapter, [:get], callback2)
      {:ok, {_sub3, adapter}} = TestObservableAdapter.subscribe(adapter, [:delete], callback3)

      assert map_size(adapter.subscribers) == 3
    end

    test "generates unique subscription IDs" do
      adapter = TestObservableAdapter.new()
      callback = fn _event, _meta -> :ok end

      {:ok, {sub1, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)
      {:ok, {sub2, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)
      {:ok, {sub3, _adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)

      assert sub1 != sub2
      assert sub2 != sub3
      assert sub1 != sub3
    end

    test "stores callback function in subscription" do
      adapter = TestObservableAdapter.new()
      callback = fn event, meta -> {event, meta} end

      {:ok, {sub_id, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)

      subscription = Map.get(adapter.subscribers, sub_id)
      assert is_function(subscription.callback, 2)
    end
  end

  describe "unsubscribe/2" do
    test "removes subscription successfully" do
      adapter = TestObservableAdapter.new()
      callback = fn _event, _meta -> :ok end

      {:ok, {sub_id, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)
      assert map_size(adapter.subscribers) == 1

      {:ok, adapter} = TestObservableAdapter.unsubscribe(adapter, sub_id)
      assert map_size(adapter.subscribers) == 0
    end

    test "returns error for non-existent subscription" do
      adapter = TestObservableAdapter.new()

      assert {:error, :not_found} = TestObservableAdapter.unsubscribe(adapter, "nonexistent_sub")
    end

    test "does not affect other subscriptions" do
      adapter = TestObservableAdapter.new()
      callback = fn _event, _meta -> :ok end

      {:ok, {sub1, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)
      {:ok, {sub2, adapter}} = TestObservableAdapter.subscribe(adapter, [:get], callback)
      {:ok, {_sub3, adapter}} = TestObservableAdapter.subscribe(adapter, [:delete], callback)

      assert map_size(adapter.subscribers) == 3

      {:ok, adapter} = TestObservableAdapter.unsubscribe(adapter, sub2)

      assert map_size(adapter.subscribers) == 2
      assert Map.has_key?(adapter.subscribers, sub1)
      refute Map.has_key?(adapter.subscribers, sub2)
    end

    test "allows unsubscribe of all subscriptions" do
      adapter = TestObservableAdapter.new()
      callback = fn _event, _meta -> :ok end

      {:ok, {sub1, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)
      {:ok, {sub2, adapter}} = TestObservableAdapter.subscribe(adapter, [:get], callback)

      {:ok, adapter} = TestObservableAdapter.unsubscribe(adapter, sub1)
      {:ok, adapter} = TestObservableAdapter.unsubscribe(adapter, sub2)

      assert map_size(adapter.subscribers) == 0
    end
  end

  describe "emit_event/3" do
    test "emits event to matching subscribers" do
      adapter = TestObservableAdapter.new()
      callback = fn event, meta -> send(self(), {event, meta}) end

      {:ok, {_sub_id, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)

      metadata = %{key: "test", value: "data"}
      adapter = TestObservableAdapter.emit_event(adapter, :put, metadata)

      assert_received {:put, ^metadata}
      assert length(adapter.event_buffer) == 1
    end

    test "does not emit to non-matching subscribers" do
      adapter = TestObservableAdapter.new()
      callback = fn event, meta -> send(self(), {event, meta}) end

      {:ok, {_sub_id, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)

      metadata = %{key: "test"}
      TestObservableAdapter.emit_event(adapter, :get, metadata)

      refute_received {:get, _}
    end

    test "emits to multiple matching subscribers" do
      adapter = TestObservableAdapter.new()

      pid1 = self()
      callback1 = fn event, meta -> send(pid1, {:callback1, event, meta}) end

      pid2 =
        spawn(fn ->
          receive do
            _ -> :ok
          end
        end)

      callback2 = fn event, meta -> send(pid2, {:callback2, event, meta}) end

      {:ok, {_sub1, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback1)
      {:ok, {_sub2, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback2)

      metadata = %{key: "test", value: "data"}
      TestObservableAdapter.emit_event(adapter, :put, metadata)

      assert_received {:callback1, :put, ^metadata}
    end

    test "emits different event types correctly" do
      adapter = TestObservableAdapter.new()
      callback = fn event, meta -> send(self(), {event, meta}) end

      {:ok, {_sub_id, adapter}} =
        TestObservableAdapter.subscribe(adapter, [:put, :get, :delete], callback)

      adapter = TestObservableAdapter.emit_event(adapter, :put, %{key: "k1"})
      adapter = TestObservableAdapter.emit_event(adapter, :get, %{key: "k2"})
      adapter = TestObservableAdapter.emit_event(adapter, :delete, %{key: "k3"})

      assert_received {:put, %{key: "k1"}}
      assert_received {:get, %{key: "k2"}}
      assert_received {:delete, %{key: "k3"}}
      assert length(adapter.event_buffer) == 3
    end

    test "handles event metadata correctly" do
      adapter = TestObservableAdapter.new()
      callback = fn _event, meta -> send(self(), {:metadata, meta}) end

      {:ok, {_sub_id, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)

      complex_metadata = %{
        key: "user:123",
        value: %{name: "John", age: 30},
        timestamp: System.system_time(:millisecond),
        adapter_id: "test_adapter",
        operation_id: "op_123"
      }

      TestObservableAdapter.emit_event(adapter, :put, complex_metadata)

      assert_received {:metadata, ^complex_metadata}
    end

    test "gracefully handles callback errors" do
      adapter = TestObservableAdapter.new()

      # Callback that raises error
      failing_callback = fn _event, _meta -> raise "callback error" end
      # Callback that succeeds
      success_callback = fn event, meta -> send(self(), {event, meta}) end

      {:ok, {_sub1, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], failing_callback)
      {:ok, {_sub2, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], success_callback)

      # Should not crash and should still call success_callback
      adapter = TestObservableAdapter.emit_event(adapter, :put, %{key: "test"})

      assert_received {:put, %{key: "test"}}
      assert length(adapter.event_buffer) == 1
    end
  end

  describe "event subscription patterns" do
    test "wildcard subscription to all events" do
      adapter = TestObservableAdapter.new()
      callback = fn event, _meta -> send(self(), event) end

      {:ok, {_sub_id, adapter}} =
        TestObservableAdapter.subscribe(
          adapter,
          [:put, :get, :delete, :query, :transaction],
          callback
        )

      TestObservableAdapter.emit_event(adapter, :put, %{})
      TestObservableAdapter.emit_event(adapter, :get, %{})
      TestObservableAdapter.emit_event(adapter, :delete, %{})

      assert_received :put
      assert_received :get
      assert_received :delete
    end

    test "selective event subscription" do
      adapter = TestObservableAdapter.new()

      # Subscribe to only write events
      write_callback = fn event, _meta -> send(self(), {:write, event}) end

      {:ok, {_write_sub, adapter}} =
        TestObservableAdapter.subscribe(adapter, [:put, :delete], write_callback)

      # Subscribe to only read events
      read_callback = fn event, _meta -> send(self(), {:read, event}) end

      {:ok, {_read_sub, adapter}} =
        TestObservableAdapter.subscribe(adapter, [:get, :query], read_callback)

      TestObservableAdapter.emit_event(adapter, :put, %{})
      TestObservableAdapter.emit_event(adapter, :get, %{})
      TestObservableAdapter.emit_event(adapter, :delete, %{})

      assert_received {:write, :put}
      assert_received {:read, :get}
      assert_received {:write, :delete}
      refute_received {:read, :put}
      refute_received {:write, :get}
    end

    test "audit logging pattern" do
      adapter = TestObservableAdapter.new()

      # Simulated audit log
      audit_log = Agent.start_link(fn -> [] end)
      {:ok, audit_pid} = audit_log

      audit_callback = fn event, meta ->
        timestamp = System.system_time(:millisecond)
        entry = %{event: event, metadata: meta, timestamp: timestamp}
        Agent.update(audit_pid, fn log -> [entry | log] end)
      end

      {:ok, {_sub_id, adapter}} =
        TestObservableAdapter.subscribe(adapter, [:put, :delete], audit_callback)

      TestObservableAdapter.emit_event(adapter, :put, %{key: "k1", value: "v1"})
      TestObservableAdapter.emit_event(adapter, :delete, %{key: "k1"})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      log_entries = Agent.get(audit_pid, & &1)
      assert length(log_entries) == 2

      Agent.stop(audit_pid)
    end

    test "metrics collection pattern" do
      adapter = TestObservableAdapter.new()

      # Metrics collector
      metrics = Agent.start_link(fn -> %{puts: 0, gets: 0, deletes: 0} end)
      {:ok, metrics_pid} = metrics

      metrics_callback = fn event, _meta ->
        Agent.update(metrics_pid, fn m ->
          case event do
            :put -> Map.update(m, :puts, 1, &(&1 + 1))
            :get -> Map.update(m, :gets, 1, &(&1 + 1))
            :delete -> Map.update(m, :deletes, 1, &(&1 + 1))
            _ -> m
          end
        end)
      end

      {:ok, {_sub_id, adapter}} =
        TestObservableAdapter.subscribe(adapter, [:put, :get, :delete], metrics_callback)

      # Simulate operations
      TestObservableAdapter.emit_event(adapter, :put, %{})
      TestObservableAdapter.emit_event(adapter, :put, %{})
      TestObservableAdapter.emit_event(adapter, :get, %{})
      TestObservableAdapter.emit_event(adapter, :delete, %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      metrics_data = Agent.get(metrics_pid, & &1)
      assert metrics_data.puts == 2
      assert metrics_data.gets == 1
      assert metrics_data.deletes == 1

      Agent.stop(metrics_pid)
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "event emission scales with subscriber count" do
      adapter = TestObservableAdapter.new()

      # Add increasing numbers of subscribers
      subscriber_counts = [1, 10, 100, 1000]

      results =
        for count <- subscriber_counts do
          adapter_with_subs =
            Enum.reduce(1..count, adapter, fn _i, acc ->
              callback = fn _event, _meta -> :ok end
              {:ok, {_sub_id, updated}} = TestObservableAdapter.subscribe(acc, [:put], callback)
              updated
            end)

          {time_us, _adapter} =
            :timer.tc(fn ->
              TestObservableAdapter.emit_event(adapter_with_subs, :put, %{key: "test"})
            end)

          {count, time_us}
        end

      # Verify roughly linear scaling
      [{_c1, t1}, {_c2, t2}, {_c3, t3}, {_c4, t4}] = results

      # Time should scale approximately linearly. Ratio assertions are only
      # meaningful when the denominator exceeds timer resolution/scheduler
      # noise (~50us for a single emit); below that the ratio is dominated
      # by measurement jitter (observed 361x on healthy O(n) code with a
      # single-digit-microsecond denominator).
      measurable_us = 50

      if t1 >= measurable_us, do: assert(t2 / t1 < 100, "t2/t1 = #{t2 / t1}")
      if t2 >= measurable_us, do: assert(t3 / t2 < 100, "t3/t2 = #{t3 / t2}")
      if t3 >= measurable_us, do: assert(t4 / t3 < 100, "t4/t3 = #{t4 / t3}")
    end

    test "subscription and unsubscription are fast" do
      adapter = TestObservableAdapter.new()
      callback = fn _event, _meta -> :ok end

      {time_us, _results} =
        :timer.tc(fn ->
          # 1000 subscribe/unsubscribe cycles
          Enum.reduce(1..1000, adapter, fn _i, acc ->
            {:ok, {sub_id, acc}} = TestObservableAdapter.subscribe(acc, [:put], callback)
            {:ok, acc} = TestObservableAdapter.unsubscribe(acc, sub_id)
            acc
          end)
        end)

      # Should complete in under 100ms
      assert time_us < 100_000
    end

    test "event buffer maintains recent events" do
      adapter = TestObservableAdapter.new()

      # Emit 100 events
      adapter =
        Enum.reduce(1..100, adapter, fn i, acc ->
          TestObservableAdapter.emit_event(acc, :put, %{index: i})
        end)

      assert length(adapter.event_buffer) == 100
      # Most recent event should be first (prepended)
      [{_event, first_meta} | _rest] = adapter.event_buffer
      assert first_meta.index == 100
    end
  end

  describe "edge cases" do
    test "emitting to adapter with no subscribers" do
      adapter = TestObservableAdapter.new()

      adapter = TestObservableAdapter.emit_event(adapter, :put, %{key: "test"})

      assert map_size(adapter.subscribers) == 0
      assert length(adapter.event_buffer) == 1
    end

    test "subscribing with empty event list" do
      adapter = TestObservableAdapter.new()
      callback = fn _event, _meta -> :ok end

      {:ok, {_sub_id, adapter}} = TestObservableAdapter.subscribe(adapter, [], callback)

      # Subscription created but won't receive any events
      TestObservableAdapter.emit_event(adapter, :put, %{})

      refute_received _any
    end

    test "callback that returns different values" do
      adapter = TestObservableAdapter.new()

      callbacks = [
        fn _e, _m -> :ok end,
        fn _e, _m -> {:ok, "result"} end,
        fn _e, _m -> nil end,
        fn _e, _m -> %{status: :processed} end
      ]

      adapter =
        Enum.reduce(callbacks, adapter, fn callback, acc ->
          {:ok, {_sub_id, updated}} = TestObservableAdapter.subscribe(acc, [:put], callback)
          updated
        end)

      # All callbacks should be invoked regardless of return value
      adapter = TestObservableAdapter.emit_event(adapter, :put, %{key: "test"})

      assert map_size(adapter.subscribers) == 4
      assert length(adapter.event_buffer) == 1
    end

    test "concurrent event emissions" do
      adapter = TestObservableAdapter.new()

      callback = fn _event, _meta ->
        # Simulate some processing time
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          1 -> :ok
        end
      end

      {:ok, {_sub_id, adapter}} = TestObservableAdapter.subscribe(adapter, [:put], callback)

      # Emit multiple events in parallel (simulated)
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            TestObservableAdapter.emit_event(adapter, :put, %{index: i})
          end)
        end

      results = Task.await_many(tasks)

      # All emissions should complete
      assert length(results) == 10
    end
  end
end
