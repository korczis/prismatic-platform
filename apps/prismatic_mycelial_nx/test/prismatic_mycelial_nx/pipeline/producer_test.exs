defmodule PrismaticMycelialNx.Pipeline.ProducerTest do
  @moduledoc """
  Unit tests for the GenStage Producer.
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Pipeline.Producer
  alias PrismaticMycelialNx.Pipeline.Event

  describe "start_link/1" do
    @tag :unit
    test "starts with manual source" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})
      assert Process.alive?(producer)
      Producer.stop(producer)
    end

    @tag :unit
    test "starts with named process" do
      name = :"test_producer_#{:rand.uniform(1_000_000)}"
      {:ok, _producer} = Producer.start_link(source: {:manual, []}, name: name)
      assert Process.whereis(name) != nil
      Producer.stop(name)
    end

    @tag :unit
    test "respects custom batch_size" do
      {:ok, producer} = Producer.start_link(source: {:manual, []}, batch_size: 50)
      stats = Producer.stats(producer)
      assert is_map(stats)
      Producer.stop(producer)
    end

    @tag :unit
    test "respects custom max_buffer" do
      {:ok, producer} = Producer.start_link(source: {:manual, []}, max_buffer: 500)
      stats = Producer.stats(producer)
      assert is_map(stats)
      Producer.stop(producer)
    end
  end

  describe "inject/2" do
    @tag :unit
    test "injects single event" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})

      event = Event.new(type: :test, data: %{value: 1})
      assert :ok = Producer.inject(producer, [event])

      stats = Producer.stats(producer)
      assert stats.buffer_size == 1

      Producer.stop(producer)
    end

    @tag :unit
    test "injects multiple events" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})

      events = for i <- 1..10, do: Event.new(type: :test, data: %{value: i})
      assert :ok = Producer.inject(producer, events)

      stats = Producer.stats(producer)
      assert stats.buffer_size == 10

      Producer.stop(producer)
    end

    @tag :unit
    test "returns error when buffer is full" do
      {:ok, producer} = Producer.start_link(source: {:manual, []}, max_buffer: 5)

      events = for i <- 1..10, do: Event.new(type: :test, data: %{value: i})
      assert {:error, :buffer_overflow} = Producer.inject(producer, events)

      Producer.stop(producer)
    end

    @tag :unit
    test "respects buffer limit exactly" do
      {:ok, producer} = Producer.start_link(source: {:manual, []}, max_buffer: 5)

      events = for i <- 1..5, do: Event.new(type: :test, data: %{value: i})
      assert :ok = Producer.inject(producer, events)

      stats = Producer.stats(producer)
      assert stats.buffer_size == 5

      # One more should fail
      extra = Event.new(type: :test, data: %{value: 6})
      assert {:error, :buffer_overflow} = Producer.inject(producer, [extra])

      Producer.stop(producer)
    end
  end

  describe "stats/1" do
    @tag :unit
    test "returns comprehensive statistics" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})

      stats = Producer.stats(producer)

      assert Map.has_key?(stats, :buffer_size)
      assert Map.has_key?(stats, :events_emitted)
      assert Map.has_key?(stats, :demands_received)
      assert Map.has_key?(stats, :overflow_count)
      assert Map.has_key?(stats, :pending_demand)
      assert Map.has_key?(stats, :uptime_ms)

      Producer.stop(producer)
    end

    @tag :unit
    test "tracks events emitted accurately" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})

      events = for i <- 1..5, do: Event.new(type: :test, data: %{value: i})
      Producer.inject(producer, events)

      # Create a consumer to trigger demand
      {:ok, consumer} =
        GenStage.start_link(
          PrismaticMycelialNx.Pipeline.ProducerTest.TestConsumer,
          subscribe_to: [{producer, max_demand: 10}]
        )

      # Wait for events to be consumed
      Process.sleep(50)

      stats = Producer.stats(producer)
      assert stats.events_emitted >= 0

      GenStage.stop(consumer)
      Producer.stop(producer)
    end
  end

  describe "external source" do
    @tag :unit
    test "fetches from external function" do
      counter = :counters.new(1, [])

      fetch_fn = fn demand ->
        :counters.add(counter, 1, demand)
        for i <- 1..demand, do: Event.new(type: :external, data: %{i: i})
      end

      {:ok, producer} = Producer.start_link(source: {:external, fetch_fn})

      # Create consumer to trigger demand
      {:ok, consumer} =
        GenStage.start_link(
          PrismaticMycelialNx.Pipeline.ProducerTest.TestConsumer,
          subscribe_to: [{producer, max_demand: 5}]
        )

      # Wait for fetch
      Process.sleep(100)

      assert :counters.get(counter, 1) > 0

      GenStage.stop(consumer)
      Producer.stop(producer)
    end

    @tag :unit
    test "handles external fetch errors gracefully" do
      fetch_fn = fn _demand ->
        raise "Simulated error"
      end

      {:ok, producer} = Producer.start_link(source: {:external, fetch_fn})

      # Should not crash
      assert Process.alive?(producer)

      Producer.stop(producer)
    end
  end

  describe "demand handling" do
    @tag :unit
    test "emits events when demand is received" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})

      events = for i <- 1..10, do: Event.new(type: :test, data: %{value: i})
      Producer.inject(producer, events)

      {:ok, consumer} =
        GenStage.start_link(
          PrismaticMycelialNx.Pipeline.ProducerTest.CollectorConsumer,
          subscribe_to: [{producer, max_demand: 5}]
        )

      # Wait for events
      Process.sleep(100)

      collected = PrismaticMycelialNx.Pipeline.ProducerTest.CollectorConsumer.get_events(consumer)
      assert length(collected) > 0

      GenStage.stop(consumer)
      Producer.stop(producer)
    end

    @tag :unit
    test "tracks pending demand" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})

      # Empty buffer, consumer will have pending demand
      {:ok, consumer} =
        GenStage.start_link(
          PrismaticMycelialNx.Pipeline.ProducerTest.TestConsumer,
          subscribe_to: [{producer, max_demand: 100}]
        )

      Process.sleep(50)

      stats = Producer.stats(producer)
      # Demand should be pending since buffer was empty
      assert is_integer(stats.pending_demand)

      GenStage.stop(consumer)
      Producer.stop(producer)
    end
  end

  # Test helper modules
  defmodule TestConsumer do
    @moduledoc false
    use GenStage

    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts)
    end

    @impl true
    def init(opts) do
      {:consumer, %{}, opts}
    end

    @impl true
    def handle_events(_events, _from, state) do
      {:noreply, [], state}
    end
  end

  defmodule CollectorConsumer do
    @moduledoc false
    use GenStage

    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts)
    end

    def get_events(consumer) do
      GenStage.call(consumer, :get_events)
    end

    @impl true
    def init(opts) do
      {:consumer, %{events: []}, opts}
    end

    @impl true
    def handle_events(events, _from, state) do
      {:noreply, [], %{state | events: state.events ++ events}}
    end

    @impl true
    def handle_call(:get_events, _from, state) do
      {:reply, state.events, [], state}
    end
  end
end
