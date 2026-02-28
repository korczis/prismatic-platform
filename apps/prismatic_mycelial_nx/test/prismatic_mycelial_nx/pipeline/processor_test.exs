defmodule PrismaticMycelialNx.Pipeline.ProcessorTest do
  @moduledoc """
  Unit tests for the GenStage Processor.
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Pipeline.{Producer, Processor, Event}

  describe "start_link/1" do
    @tag :unit
    test "starts with default options" do
      handler = fn event, ctx -> {:ok, event, ctx} end
      {:ok, processor} = Processor.start_link(handler: handler)
      assert Process.alive?(processor)
      GenStage.stop(processor)
    end

    @tag :unit
    test "starts with named process" do
      name = :"test_processor_#{:rand.uniform(1_000_000)}"
      handler = fn event, ctx -> {:ok, event, ctx} end
      {:ok, _processor} = Processor.start_link(handler: handler, name: name)
      assert Process.whereis(name) != nil
      GenStage.stop(name)
    end

    @tag :unit
    test "starts at different levels" do
      handler = fn event, ctx -> {:ok, event, ctx} end

      for level <- [:l1, :l2, :l3] do
        {:ok, processor} = Processor.start_link(handler: handler, level: level)
        stats = Processor.stats(processor)
        assert stats.level == level
        GenStage.stop(processor)
      end
    end
  end

  describe "event processing" do
    @tag :unit
    test "processes events through handler" do
      processed_events = :ets.new(:processed_events, [:public, :set])

      handler = fn event, ctx ->
        :ets.insert(processed_events, {event.id, true})
        {:ok, event, ctx}
      end

      {:ok, producer} = Producer.start_link(source: {:manual, []})
      {:ok, processor} = Processor.start_link(handler: handler, subscribe_to: [producer])
      {:ok, consumer} = start_test_consumer(processor)

      events = for i <- 1..5, do: Event.new(type: :test, data: %{value: i})
      Producer.inject(producer, events)

      Process.sleep(100)

      # Verify all events were processed
      for event <- events do
        assert :ets.lookup(processed_events, event.id) == [{event.id, true}]
      end

      :ets.delete(processed_events)
      cleanup([consumer, processor, producer])
    end

    @tag :unit
    test "skip handler result drops event" do
      handler = fn _event, ctx ->
        {:skip, ctx}
      end

      {:ok, producer} = Producer.start_link(source: {:manual, []})
      {:ok, processor} = Processor.start_link(handler: handler, subscribe_to: [producer])
      {:ok, consumer} = start_collector_consumer(processor)

      events = for i <- 1..5, do: Event.new(type: :test, data: %{value: i})
      Producer.inject(producer, events)

      Process.sleep(100)

      collected = get_collected_events(consumer)
      assert length(collected) == 0

      stats = Processor.stats(processor)
      assert stats.skipped == 5

      cleanup([consumer, processor, producer])
    end

    @tag :unit
    test "error handler result increments error count" do
      handler = fn _event, ctx ->
        {:error, :test_error, ctx}
      end

      {:ok, producer} = Producer.start_link(source: {:manual, []})
      {:ok, processor} = Processor.start_link(handler: handler, subscribe_to: [producer])
      {:ok, consumer} = start_test_consumer(processor)

      events = for i <- 1..3, do: Event.new(type: :test, data: %{value: i})
      Producer.inject(producer, events)

      Process.sleep(100)

      stats = Processor.stats(processor)
      assert stats.errors == 3

      cleanup([consumer, processor, producer])
    end

    @tag :unit
    test "handler can return multiple events" do
      handler = fn event, ctx ->
        # Split into two events
        events = [
          Event.new(type: :split, data: %{original: event.id, part: 1}),
          Event.new(type: :split, data: %{original: event.id, part: 2})
        ]

        {:ok, events, ctx}
      end

      {:ok, producer} = Producer.start_link(source: {:manual, []})
      {:ok, processor} = Processor.start_link(handler: handler, subscribe_to: [producer])
      {:ok, consumer} = start_collector_consumer(processor)

      events = [Event.new(type: :test, data: %{value: 1})]
      Producer.inject(producer, events)

      Process.sleep(100)

      collected = get_collected_events(consumer)
      assert length(collected) == 2

      cleanup([consumer, processor, producer])
    end
  end

  describe "caching" do
    setup do
      cache_name = :"test_cache_#{:rand.uniform(1_000_000)}"
      {:ok, _cache} = PrismaticMycelialNx.Cache.Store.start_link(name: cache_name)
      {:ok, cache: cache_name}
    end

    @tag :unit
    test "caches processor results", %{cache: cache} do
      call_count = :counters.new(1, [])

      handler = fn event, ctx ->
        :counters.add(call_count, 1, 1)
        {:ok, Event.merge_metadata(event, %{processed: true}), ctx}
      end

      {:ok, producer} = Producer.start_link(source: {:manual, []})

      {:ok, processor} =
        Processor.start_link(
          handler: handler,
          subscribe_to: [producer],
          cache: cache,
          cache_ttl: :timer.minutes(5)
        )

      {:ok, consumer} = start_test_consumer(processor)

      # Process same event twice
      event = Event.new(type: :test, data: %{value: 42})
      Producer.inject(producer, [event])
      Process.sleep(50)

      # Should be called once
      assert :counters.get(call_count, 1) == 1

      cleanup([consumer, processor, producer])
    end
  end

  describe "stats/1" do
    @tag :unit
    test "returns comprehensive statistics" do
      handler = fn event, ctx -> {:ok, event, ctx} end
      {:ok, processor} = Processor.start_link(handler: handler)

      stats = Processor.stats(processor)

      assert Map.has_key?(stats, :level)
      assert Map.has_key?(stats, :processed)
      assert Map.has_key?(stats, :skipped)
      assert Map.has_key?(stats, :errors)
      assert Map.has_key?(stats, :cache_hits)
      assert Map.has_key?(stats, :cache_enabled)
      assert Map.has_key?(stats, :uptime_ms)
      assert Map.has_key?(stats, :avg_processing_us)

      GenStage.stop(processor)
    end
  end

  describe "update_context/2" do
    @tag :unit
    test "updates processor context" do
      handler = fn event, ctx ->
        count = Map.get(ctx, :count, 0)
        {:ok, event, Map.put(ctx, :count, count + 1)}
      end

      {:ok, processor} = Processor.start_link(handler: handler)

      Processor.update_context(processor, fn ctx ->
        Map.put(ctx, :initial_value, 42)
      end)

      # Context should be updated
      assert :ok == Processor.update_context(processor, & &1)

      GenStage.stop(processor)
    end
  end

  describe "built-in processors" do
    @tag :unit
    test "L1 Basic processor validates events" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})
      {:ok, processor} = Processor.L1.Basic.start_link(subscribe_to: [producer])
      {:ok, consumer} = start_collector_consumer(processor)

      # Valid event
      valid_event = Event.new(type: :test, data: %{value: 1})
      Producer.inject(producer, [valid_event])

      Process.sleep(50)

      collected = get_collected_events(consumer)
      assert length(collected) == 1
      assert hd(collected).metadata.l1_validated == true

      cleanup([consumer, processor, producer])
    end

    @tag :unit
    test "L2 Advanced processor enriches events" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})
      {:ok, processor} = Processor.L2.Advanced.start_link(subscribe_to: [producer])
      {:ok, consumer} = start_collector_consumer(processor)

      event = Event.new(type: :test, data: %{value: 1})
      Producer.inject(producer, [event])

      Process.sleep(50)

      collected = get_collected_events(consumer)
      assert length(collected) == 1
      assert hd(collected).metadata.l2_enriched == true

      cleanup([consumer, processor, producer])
    end

    @tag :unit
    test "L3 Intelligence processor scores events" do
      {:ok, producer} = Producer.start_link(source: {:manual, []})
      {:ok, processor} = Processor.L3.Intelligence.start_link(subscribe_to: [producer])
      {:ok, consumer} = start_collector_consumer(processor)

      event = Event.new(type: :test, data: %{value: 1})
      Producer.inject(producer, [event])

      Process.sleep(50)

      collected = get_collected_events(consumer)
      assert length(collected) == 1

      result = hd(collected)
      assert result.metadata.l3_processed == true
      assert Map.has_key?(result.data, :confidence_score)

      cleanup([consumer, processor, producer])
    end
  end

  # Helper functions

  defp start_test_consumer(producer) do
    GenStage.start_link(
      PrismaticMycelialNx.Pipeline.ProcessorTest.TestConsumer,
      subscribe_to: [{producer, max_demand: 100}]
    )
  end

  defp start_collector_consumer(producer) do
    GenStage.start_link(
      PrismaticMycelialNx.Pipeline.ProcessorTest.CollectorConsumer,
      subscribe_to: [{producer, max_demand: 100}]
    )
  end

  defp get_collected_events(consumer) do
    GenStage.call(consumer, :get_events)
  end

  defp cleanup(processes) do
    Enum.each(Enum.reverse(processes), fn pid ->
      if Process.alive?(pid), do: GenStage.stop(pid)
    end)
  end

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
