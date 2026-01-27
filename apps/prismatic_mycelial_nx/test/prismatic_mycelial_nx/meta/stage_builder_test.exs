defmodule PrismaticMycelialNx.Meta.StageBuilderTest do
  @moduledoc """
  Unit tests for the Stage Builder metaprogramming module.

  Note: The StageBuilder macros generate GenStage modules at compile time.
  Due to Macro.escape limitations, anonymous functions cannot be stored
  in module attributes. Tests use modules without handlers or with
  default handlers.
  """

  use ExUnit.Case, async: true

  describe "defproducer" do
    @tag :unit
    test "generates producer module with required functions" do
      defmodule TestProducerModule do
        use PrismaticMycelialNx.Meta.StageBuilder

        defproducer SimpleProducer,
          source: :manual,
          buffer_size: 1000
      end

      assert function_exported?(TestProducerModule.SimpleProducer, :start_link, 1)
      assert function_exported?(TestProducerModule.SimpleProducer, :child_spec, 1)
      assert function_exported?(TestProducerModule.SimpleProducer, :inject, 2)
      assert function_exported?(TestProducerModule.SimpleProducer, :stats, 1)
    end

    @tag :unit
    test "starts generated producer" do
      defmodule StartableProducerModule do
        use PrismaticMycelialNx.Meta.StageBuilder

        defproducer StartableProducer, source: :manual
      end

      {:ok, producer} = StartableProducerModule.StartableProducer.start_link([])
      assert Process.alive?(producer)

      stats = StartableProducerModule.StartableProducer.stats(producer)
      assert is_map(stats)
      assert Map.has_key?(stats, :buffer_size)

      GenStage.stop(producer)
    end

    @tag :unit
    test "injects and tracks events" do
      defmodule InjectableProducerModule do
        use PrismaticMycelialNx.Meta.StageBuilder

        defproducer InjectableProducer, source: :manual, buffer_size: 100
      end

      {:ok, producer} = InjectableProducerModule.InjectableProducer.start_link([])

      :ok = InjectableProducerModule.InjectableProducer.inject(producer, [1, 2, 3])

      stats = InjectableProducerModule.InjectableProducer.stats(producer)
      assert stats.buffer_size == 3
      assert stats.injected == 3

      GenStage.stop(producer)
    end

    @tag :unit
    test "respects buffer_size limit" do
      defmodule LimitedProducerModule do
        use PrismaticMycelialNx.Meta.StageBuilder

        defproducer LimitedProducer, source: :manual, buffer_size: 5
      end

      {:ok, producer} = LimitedProducerModule.LimitedProducer.start_link([])

      :ok = LimitedProducerModule.LimitedProducer.inject(producer, [1, 2, 3, 4, 5])

      # Should reject when full
      {:error, :buffer_full} =
        LimitedProducerModule.LimitedProducer.inject(producer, [6])

      GenStage.stop(producer)
    end
  end

  describe "defprocessor" do
    @tag :unit
    test "generates processor module with required functions" do
      defmodule TestProcessorModule do
        use PrismaticMycelialNx.Meta.StageBuilder

        defprocessor SimpleProcessor, level: :l1
      end

      assert function_exported?(TestProcessorModule.SimpleProcessor, :start_link, 1)
      assert function_exported?(TestProcessorModule.SimpleProcessor, :child_spec, 1)
      assert function_exported?(TestProcessorModule.SimpleProcessor, :stats, 1)
      assert function_exported?(TestProcessorModule.SimpleProcessor, :process, 2)
    end

    @tag :unit
    test "starts generated processor" do
      defmodule StartableProcessorModule do
        use PrismaticMycelialNx.Meta.StageBuilder

        defprocessor StartableProcessor, level: :l2
      end

      {:ok, processor} = StartableProcessorModule.StartableProcessor.start_link([])
      assert Process.alive?(processor)

      stats = StartableProcessorModule.StartableProcessor.stats(processor)
      assert stats.level == :l2

      GenStage.stop(processor)
    end

    # Note: Full integration tests with wired modules are handled in
    # the pipeline integration tests. The module generation tests above
    # verify the generated modules have correct structure.
  end

  describe "defconsumer" do
    @tag :unit
    test "generates consumer module with required functions" do
      defmodule TestConsumerModule do
        use PrismaticMycelialNx.Meta.StageBuilder

        # Note: No handler specified, uses default
        defconsumer SimpleConsumer, []
      end

      assert function_exported?(TestConsumerModule.SimpleConsumer, :start_link, 1)
      assert function_exported?(TestConsumerModule.SimpleConsumer, :child_spec, 1)
      assert function_exported?(TestConsumerModule.SimpleConsumer, :stats, 1)
      assert function_exported?(TestConsumerModule.SimpleConsumer, :handle_event, 1)
    end

    @tag :unit
    test "starts generated consumer" do
      defmodule StartableConsumerModule do
        use PrismaticMycelialNx.Meta.StageBuilder

        defconsumer StartableConsumer, []
      end

      {:ok, consumer} = StartableConsumerModule.StartableConsumer.start_link([])
      assert Process.alive?(consumer)

      stats = StartableConsumerModule.StartableConsumer.stats(consumer)
      assert is_map(stats)
      assert Map.has_key?(stats, :consumed)

      GenStage.stop(consumer)
    end

    # Note: Full integration tests with wired modules are handled in
    # the pipeline integration tests. The module generation tests above
    # verify the generated modules have correct structure.
  end

  # Test helper modules
  defmodule TestProducer do
    @moduledoc false
    use GenStage

    def init(_opts) do
      {:producer, %{queue: :queue.new()}}
    end

    def handle_demand(demand, state) do
      {events, new_queue} = take_from_queue(state.queue, demand, [])
      {:noreply, events, %{state | queue: new_queue}}
    end

    def handle_call({:inject, events}, _from, state) do
      new_queue =
        Enum.reduce(events, state.queue, fn e, q -> :queue.in(e, q) end)

      {:reply, :ok, [], %{state | queue: new_queue}}
    end

    defp take_from_queue(queue, 0, acc), do: {Enum.reverse(acc), queue}

    defp take_from_queue(queue, n, acc) do
      case :queue.out(queue) do
        {:empty, _} -> {Enum.reverse(acc), queue}
        {{:value, item}, new_queue} -> take_from_queue(new_queue, n - 1, [item | acc])
      end
    end
  end

  defmodule TestConsumer do
    @moduledoc false
    use GenStage

    def init(opts) do
      {:consumer, %{}, opts}
    end

    def handle_events(_events, _from, state) do
      {:noreply, [], state}
    end
  end
end
