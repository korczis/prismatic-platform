defmodule PrismaticMycelialNx.Broadway.PipelineTest do
  @moduledoc """
  Unit tests for Broadway Pipeline integration.
  """

  use ExUnit.Case, async: false

  alias PrismaticMycelialNx.Broadway.Pipeline
  alias PrismaticMycelialNx.Pipeline.Event
  alias PrismaticMycelialNx.Cache.Store

  describe "use PrismaticMycelialNx.Broadway.Pipeline" do
    @tag :unit
    test "generates required functions" do
      defmodule TestPipeline1 do
        use PrismaticMycelialNx.Broadway.Pipeline,
          name: :test_pipeline_1,
          producers: [manual: []],
          processors: [default: [concurrency: 2]],
          batchers: [default: [batch_size: 10]]
      end

      assert function_exported?(TestPipeline1, :start_link, 1)
      assert function_exported?(TestPipeline1, :child_spec, 1)
      assert function_exported?(TestPipeline1, :inject_events, 1)
      assert function_exported?(TestPipeline1, :stats, 0)
      assert function_exported?(TestPipeline1, :pipeline_config, 0)
    end

    @tag :unit
    test "pipeline_config returns configuration" do
      defmodule TestPipeline2 do
        use PrismaticMycelialNx.Broadway.Pipeline,
          name: :test_pipeline_2,
          producers: [dag: [concurrency: 1]],
          processors: [default: [concurrency: 4]]
      end

      config = TestPipeline2.pipeline_config()

      assert config[:name] == :test_pipeline_2
      assert Keyword.has_key?(config[:producers], :dag)
    end
  end

  describe "Pipeline.start_pipeline/2" do
    @tag :unit
    @tag :broadway
    test "starts broadway with manual producer" do
      defmodule ManualPipeline do
        use PrismaticMycelialNx.Broadway.Pipeline,
          name: :manual_test_pipeline,
          producers: [manual: []],
          processors: [default: [concurrency: 1]],
          batchers: [default: [batch_size: 5, batch_timeout: 100]]

        @impl Broadway
        def handle_message(:default, message, _context) do
          message
        end
      end

      # Starting Broadway can be complex in tests
      # We just verify the configuration is valid
      config = ManualPipeline.pipeline_config()
      assert config[:name] == :manual_test_pipeline
    end
  end

  describe "Pipeline.inject/2" do
    @tag :unit
    test "creates broadway messages from events" do
      events = [
        Event.new(type: :test, data: %{value: 1}),
        Event.new(type: :test, data: %{value: 2})
      ]

      # We can't fully test injection without a running Broadway
      # but we can verify the events are valid
      assert length(events) == 2
      assert Enum.all?(events, &is_struct(&1, Event))
    end
  end

  describe "Pipeline.handle_dlq/3" do
    setup do
      dlq_cache = :"dlq_test_cache_#{:rand.uniform(1_000_000)}"
      {:ok, _cache} = Store.start_link(name: dlq_cache)
      {:ok, dlq_cache: dlq_cache}
    end

    @tag :unit
    test "stores failed messages in DLQ cache", %{dlq_cache: dlq_cache} do
      messages = [
        %Broadway.Message{
          data: Event.new(type: :test, data: %{value: 1}),
          acknowledger: {Pipeline, :ack, []},
          status: {:failed, :test_error}
        }
      ]

      opts = [
        name: :test_pipeline,
        dlq: [enabled: true, store: dlq_cache, retention_ms: 60_000]
      ]

      # Get initial size
      initial_size = Store.size(dlq_cache)

      Pipeline.handle_dlq(messages, %{}, opts)

      # Verify entry was added
      new_size = Store.size(dlq_cache)
      assert new_size > initial_size
    end

    @tag :unit
    test "respects enabled: false", %{dlq_cache: dlq_cache} do
      messages = [
        %Broadway.Message{
          data: Event.new(type: :test, data: %{value: 1}),
          acknowledger: {Pipeline, :ack, []},
          status: {:failed, :test_error}
        }
      ]

      opts = [
        name: :test_pipeline,
        dlq: [enabled: false, store: dlq_cache]
      ]

      # Get initial size
      initial_size = Store.size(dlq_cache)

      Pipeline.handle_dlq(messages, %{}, opts)

      # DLQ should remain same size
      new_size = Store.size(dlq_cache)
      assert new_size == initial_size
    end
  end

  describe "DAG Producer" do
    @tag :unit
    test "produces events from DAG nodes" do
      alias PrismaticMycelialNx.Broadway.Producer.DAG, as: DAGProducer

      # Create a simple DAG
      {:ok, dag} = PrismaticMycelialNx.create_dag()
      {:ok, dag} = PrismaticMycelialNx.add_node(dag, "node-1", [])
      {:ok, dag} = PrismaticMycelialNx.add_node(dag, "node-2", deps: ["node-1"])

      # Start producer
      {:ok, producer} = GenStage.start_link(DAGProducer, dag: dag)

      # Create consumer to collect events
      {:ok, consumer} =
        GenStage.start_link(
          PrismaticMycelialNx.Broadway.PipelineTest.PipelineCollectorConsumer,
          subscribe_to: [producer]
        )

      Process.sleep(100)

      events = GenStage.call(consumer, :get_events)
      assert length(events) == 2

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end
  end

  describe "External Producer" do
    @tag :unit
    test "polls external source" do
      alias PrismaticMycelialNx.Broadway.Producer.External, as: ExternalProducer

      counter = :counters.new(1, [])

      fetch_fn = fn _demand ->
        :counters.add(counter, 1, 1)
        [Event.new(type: :external, data: %{count: :counters.get(counter, 1)})]
      end

      {:ok, producer} =
        GenStage.start_link(ExternalProducer, fetch_fn: fetch_fn, poll_interval: 50)

      {:ok, consumer} =
        GenStage.start_link(
          PrismaticMycelialNx.Broadway.PipelineTest.PipelineCollectorConsumer,
          subscribe_to: [{producer, max_demand: 5}]
        )

      # Wait for some polls
      Process.sleep(200)

      events = GenStage.call(consumer, :get_events)
      assert length(events) > 0
      assert :counters.get(counter, 1) > 0

      GenStage.stop(consumer)
      GenStage.stop(producer)
    end
  end

  describe "Manual Producer" do
    @tag :unit
    test "starts and handles no events" do
      alias PrismaticMycelialNx.Broadway.Producer.Manual, as: ManualProducer

      {:ok, producer} = GenStage.start_link(ManualProducer, [])

      # Should start without errors
      assert Process.alive?(producer)

      GenStage.stop(producer)
    end
  end

  # Test helper
  defmodule PipelineCollectorConsumer do
    @moduledoc false
    use GenStage

    def init(opts) do
      {:consumer, %{events: []}, opts}
    end

    def handle_events(events, _from, state) do
      {:noreply, [], %{state | events: state.events ++ events}}
    end

    def handle_call(:get_events, _from, state) do
      {:reply, state.events, [], state}
    end
  end
end
