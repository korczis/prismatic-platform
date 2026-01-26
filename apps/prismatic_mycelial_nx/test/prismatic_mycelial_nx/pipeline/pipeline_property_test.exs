defmodule PrismaticMycelialNx.Pipeline.PipelinePropertyTest do
  @moduledoc """
  Property-based tests for the GenStage pipeline components.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticMycelialNx.Pipeline.{Producer, Processor, Consumer, Event}
  alias PrismaticMycelialNx.Testing.Generators, as: Gen

  @moduletag :property

  describe "Producer properties" do
    property "buffer size never exceeds max_buffer" do
      check all(
              max_buffer <- integer(10..1000),
              events <- list_of(Gen.message_data(), min_length: 1, max_length: 200)
            ) do
        {:ok, producer} = Producer.start_link(source: {:manual, []}, max_buffer: max_buffer)

        pipeline_events = Enum.map(events, &Event.new(type: :test, data: &1))

        # Inject in batches
        Enum.chunk_every(pipeline_events, max_buffer)
        |> Enum.each(fn batch ->
          Producer.inject(producer, batch)
        end)

        stats = Producer.stats(producer)
        assert stats.buffer_size <= max_buffer

        Producer.stop(producer)
      end
    end

    property "all injected events are eventually emitted" do
      check all(
              events <- list_of(Gen.message_data(), min_length: 1, max_length: 50)
            ) do
        {:ok, producer} = Producer.start_link(source: {:manual, []}, max_buffer: 100)

        {:ok, consumer} =
          GenStage.start_link(
            PrismaticMycelialNx.Pipeline.PipelinePropertyTest.CollectorConsumer,
            subscribe_to: [{producer, max_demand: 100}]
          )

        pipeline_events = Enum.map(events, &Event.new(type: :test, data: &1))
        :ok = Producer.inject(producer, pipeline_events)

        # Wait for processing
        Process.sleep(100)

        collected =
          GenStage.call(
            consumer,
            :get_events
          )

        assert length(collected) == length(events)

        GenStage.stop(consumer)
        Producer.stop(producer)
      end
    end

    property "events maintain order within buffer" do
      check all(
              values <- list_of(integer(), min_length: 5, max_length: 30)
            ) do
        {:ok, producer} = Producer.start_link(source: {:manual, []})

        {:ok, consumer} =
          GenStage.start_link(
            PrismaticMycelialNx.Pipeline.PipelinePropertyTest.CollectorConsumer,
            subscribe_to: [{producer, max_demand: 100}]
          )

        events = Enum.map(values, &Event.new(type: :test, data: %{value: &1}))
        Producer.inject(producer, events)

        Process.sleep(100)

        collected = GenStage.call(consumer, :get_events)
        collected_values = Enum.map(collected, & &1.data.value)

        assert collected_values == values

        GenStage.stop(consumer)
        Producer.stop(producer)
      end
    end
  end

  describe "Processor properties" do
    property "processed count equals input count for pass-through handler" do
      check all(
              count <- integer(1..50)
            ) do
        handler = fn event, ctx -> {:ok, event, ctx} end

        {:ok, producer} = Producer.start_link(source: {:manual, []})
        {:ok, processor} = Processor.start_link(handler: handler, subscribe_to: [producer])

        {:ok, consumer} =
          GenStage.start_link(
            PrismaticMycelialNx.Pipeline.PipelinePropertyTest.CollectorConsumer,
            subscribe_to: [{processor, max_demand: 100}]
          )

        events = for i <- 1..count, do: Event.new(type: :test, data: %{i: i})
        Producer.inject(producer, events)

        Process.sleep(100)

        stats = Processor.stats(processor)
        collected = GenStage.call(consumer, :get_events)

        assert stats.processed == count
        assert length(collected) == count

        GenStage.stop(consumer)
        GenStage.stop(processor)
        Producer.stop(producer)
      end
    end

    property "skipped + processed + errors equals total input" do
      check all(
              skip_indices <- list_of(integer(0..49), max_length: 20),
              error_indices <- list_of(integer(0..49), max_length: 10)
            ) do
        skip_set = MapSet.new(skip_indices)
        error_set = MapSet.new(error_indices) |> MapSet.difference(skip_set)

        handler = fn event, ctx ->
          idx = event.data.idx

          cond do
            MapSet.member?(skip_set, idx) -> {:skip, ctx}
            MapSet.member?(error_set, idx) -> {:error, :test_error, ctx}
            true -> {:ok, event, ctx}
          end
        end

        {:ok, producer} = Producer.start_link(source: {:manual, []})
        {:ok, processor} = Processor.start_link(handler: handler, subscribe_to: [producer])

        {:ok, consumer} =
          GenStage.start_link(
            PrismaticMycelialNx.Pipeline.PipelinePropertyTest.CollectorConsumer,
            subscribe_to: [{processor, max_demand: 100}]
          )

        count = 50
        events = for i <- 0..(count - 1), do: Event.new(type: :test, data: %{idx: i})
        Producer.inject(producer, events)

        Process.sleep(150)

        stats = Processor.stats(processor)
        total = stats.processed + stats.skipped + stats.errors

        assert total == count

        GenStage.stop(consumer)
        GenStage.stop(processor)
        Producer.stop(producer)
      end
    end
  end

  describe "Consumer properties" do
    property "consumed count matches input count" do
      check all(
              count <- integer(1..30)
            ) do
        handler = fn _event -> :ok end

        {:ok, producer} = Producer.start_link(source: {:manual, []})

        {:ok, processor} =
          Processor.start_link(
            handler: fn e, c -> {:ok, e, c} end,
            subscribe_to: [producer]
          )

        {:ok, consumer} =
          Consumer.start_link(
            handler: handler,
            subscribe_to: [processor]
          )

        events = for i <- 1..count, do: Event.new(type: :test, data: %{i: i})
        Producer.inject(producer, events)

        Process.sleep(150)

        stats = Consumer.stats(consumer)
        assert stats.consumed == count

        GenStage.stop(consumer)
        GenStage.stop(processor)
        Producer.stop(producer)
      end
    end

    property "success rate is accurate" do
      check all(
              fail_rate <- float(min: 0.0, max: 0.5)
            ) do
        handler = fn _event ->
          if :rand.uniform() < fail_rate do
            {:error, :random_failure}
          else
            :ok
          end
        end

        {:ok, producer} = Producer.start_link(source: {:manual, []})

        {:ok, processor} =
          Processor.start_link(
            handler: fn e, c -> {:ok, e, c} end,
            subscribe_to: [producer]
          )

        {:ok, consumer} =
          Consumer.start_link(
            handler: handler,
            subscribe_to: [processor],
            max_retries: 0
          )

        count = 100
        events = for i <- 1..count, do: Event.new(type: :test, data: %{i: i})
        Producer.inject(producer, events)

        Process.sleep(200)

        stats = Consumer.stats(consumer)

        assert stats.succeeded + stats.failed == count

        # Success rate should be roughly (1 - fail_rate) * 100
        # Allow for variance due to randomness
        if count > 20 do
          expected_success_rate = (1 - fail_rate) * 100
          actual_success_rate = stats.success_rate

          # Allow 30% variance for random sampling
          assert abs(actual_success_rate - expected_success_rate) < 30
        end

        GenStage.stop(consumer)
        GenStage.stop(processor)
        Producer.stop(producer)
      end
    end
  end

  describe "Pipeline integration properties" do
    property "events flow through complete pipeline" do
      check all(
              count <- integer(5..25)
            ) do
        {:ok, producer} = Producer.start_link(source: {:manual, []})

        {:ok, l1} =
          Processor.start_link(
            level: :l1,
            handler: fn e, c -> {:ok, Event.merge_metadata(e, %{l1: true}), c} end,
            subscribe_to: [producer]
          )

        {:ok, l2} =
          Processor.start_link(
            level: :l2,
            handler: fn e, c -> {:ok, Event.merge_metadata(e, %{l2: true}), c} end,
            subscribe_to: [l1]
          )

        {:ok, consumer} =
          GenStage.start_link(
            PrismaticMycelialNx.Pipeline.PipelinePropertyTest.CollectorConsumer,
            subscribe_to: [{l2, max_demand: 100}]
          )

        events = for i <- 1..count, do: Event.new(type: :test, data: %{i: i})
        Producer.inject(producer, events)

        Process.sleep(200)

        collected = GenStage.call(consumer, :get_events)

        # All events should have passed through both processors
        assert length(collected) == count

        Enum.each(collected, fn event ->
          assert event.metadata.l1 == true
          assert event.metadata.l2 == true
        end)

        GenStage.stop(consumer)
        GenStage.stop(l2)
        GenStage.stop(l1)
        Producer.stop(producer)
      end
    end

    property "pipeline handles variable backpressure" do
      check all(
              batch_sizes <- list_of(integer(1..20), min_length: 3, max_length: 10)
            ) do
        {:ok, producer} = Producer.start_link(source: {:manual, []})

        slow_handler = fn e, c ->
          # Simulate slow processing
          Process.sleep(1)
          {:ok, e, c}
        end

        {:ok, processor} =
          Processor.start_link(
            handler: slow_handler,
            subscribe_to: [{producer, max_demand: 5, min_demand: 2}]
          )

        {:ok, consumer} =
          GenStage.start_link(
            PrismaticMycelialNx.Pipeline.PipelinePropertyTest.CollectorConsumer,
            subscribe_to: [{processor, max_demand: 5, min_demand: 2}]
          )

        total_events =
          batch_sizes
          |> Enum.with_index()
          |> Enum.flat_map(fn {size, batch_idx} ->
            for i <- 1..size, do: Event.new(type: :test, data: %{batch: batch_idx, i: i})
          end)

        # Inject in batches with delays
        batch_sizes
        |> Enum.with_index()
        |> Enum.each(fn {size, batch_idx} ->
          batch =
            Enum.filter(total_events, fn e -> e.data.batch == batch_idx end)
            |> Enum.take(size)

          Producer.inject(producer, batch)
          Process.sleep(10)
        end)

        # Wait for all processing
        Process.sleep(length(total_events) * 5 + 100)

        collected = GenStage.call(consumer, :get_events)
        assert length(collected) == length(total_events)

        GenStage.stop(consumer)
        GenStage.stop(processor)
        Producer.stop(producer)
      end
    end
  end

  # Test helper module
  defmodule CollectorConsumer do
    @moduledoc false
    use GenStage

    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts)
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
