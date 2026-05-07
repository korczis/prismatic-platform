defmodule PrismaticHydra.Pipeline.ProducerTest do
  use ExUnit.Case

  alias PrismaticHydra.Pipeline.Producer

  setup do
    name = :"test_producer_#{System.unique_integer([:positive])}"
    {:ok, pid} = Producer.start_link(name: name)
    {:ok, producer: name, pid: pid}
  end

  describe "push_messages/2" do
    test "enqueues messages", %{producer: name} do
      messages = [
        %{
          adapter_key: "czech_ares",
          category: :czech,
          entity_key: "1",
          adapter_module: FakeModule,
          operation: :search,
          params: %{},
          priority: 2,
          scheduled_at: DateTime.utc_now(),
          attempt: 1,
          max_attempts: 3
        },
        %{
          adapter_key: "czech_justice",
          category: :czech,
          entity_key: "2",
          adapter_module: FakeModule,
          operation: :search,
          params: %{},
          priority: 2,
          scheduled_at: DateTime.utc_now(),
          attempt: 1,
          max_attempts: 3
        }
      ]

      :ok = Producer.push_messages(name, messages)

      # Give GenStage time to process
      Process.sleep(10)

      depth = Producer.queue_depth(name)
      assert depth == 2
    end
  end

  describe "push_message/2" do
    test "enqueues a single message", %{producer: name} do
      msg = %{
        adapter_key: "global_shodan",
        category: :global,
        entity_key: "entity1",
        adapter_module: FakeModule,
        operation: :search,
        params: %{query: "test"},
        priority: 5,
        scheduled_at: DateTime.utc_now(),
        attempt: 1,
        max_attempts: 3
      }

      :ok = Producer.push_message(name, msg)
      Process.sleep(10)

      assert Producer.queue_depth(name) == 1
    end
  end

  describe "queue_depth/1" do
    test "returns 0 for empty queue", %{producer: name} do
      assert Producer.queue_depth(name) == 0
    end
  end

  describe "category_filter" do
    test "filters messages by category" do
      name = :"test_producer_filter_#{System.unique_integer([:positive])}"
      {:ok, _pid} = Producer.start_link(name: name, category_filter: :czech)

      messages = [
        %{
          adapter_key: "czech_ares",
          category: :czech,
          entity_key: "1",
          adapter_module: FakeModule,
          operation: :search,
          params: %{},
          priority: 2,
          scheduled_at: DateTime.utc_now(),
          attempt: 1,
          max_attempts: 3
        },
        %{
          adapter_key: "global_shodan",
          category: :global,
          entity_key: "2",
          adapter_module: FakeModule,
          operation: :search,
          params: %{},
          priority: 5,
          scheduled_at: DateTime.utc_now(),
          attempt: 1,
          max_attempts: 3
        }
      ]

      :ok = Producer.push_messages(name, messages)
      Process.sleep(10)

      # Only Czech message should be enqueued
      assert Producer.queue_depth(name) == 1
    end
  end
end
