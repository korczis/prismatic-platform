defmodule Prismatic.MCP.PubSubTest do
  use ExUnit.Case, async: false
  doctest Prismatic.MCP.PubSub
  alias Prismatic.MCP.PubSub

  setup do
    # Unsubscribe from all topics before each test
    Enum.each(PubSub.topics(), &PubSub.unsubscribe/1)
    :ok
  end

  describe "subscribe/2" do
    test "subscribes to system topic successfully" do
      assert :ok = PubSub.subscribe("mcp:system")
    end

    test "subscribes to coordination topic successfully" do
      assert :ok = PubSub.subscribe("mcp:coordination")
    end

    test "subscribes to tools topic successfully" do
      assert :ok = PubSub.subscribe("mcp:tools")
    end

    test "subscribes to cache topic successfully" do
      assert :ok = PubSub.subscribe("mcp:cache")
    end

    test "subscribes with filter function" do
      filter = fn event -> event.type == :instance_registered end
      assert :ok = PubSub.subscribe("mcp:system", filter: filter)
    end
  end

  describe "unsubscribe/1" do
    test "unsubscribes from topic successfully" do
      PubSub.subscribe("mcp:system")
      assert :ok = PubSub.unsubscribe("mcp:system")
    end

    test "can unsubscribe without prior subscription" do
      assert :ok = PubSub.unsubscribe("mcp:system")
    end
  end

  describe "broadcast/2" do
    test "broadcasts event to system topic" do
      PubSub.subscribe("mcp:system")

      event = %{
        type: :instance_registered,
        data: %{instance_id: "test-1", url: "http://localhost:5000"}
      }

      assert :ok = PubSub.broadcast("mcp:system", event)

      assert_receive {:mcp_event, received_event}, 1000
      assert received_event.type == :instance_registered
      assert received_event.data.instance_id == "test-1"
      assert %DateTime{} = received_event.timestamp
    end

    test "broadcasts event to coordination topic" do
      PubSub.subscribe("mcp:coordination")

      event = %{
        type: :work_distributed,
        data: %{task_id: "task-1", assigned_to: "instance-2"}
      }

      assert :ok = PubSub.broadcast("mcp:coordination", event)

      assert_receive {:mcp_event, received_event}, 1000
      assert received_event.type == :work_distributed
    end

    test "broadcasts event to tools topic" do
      PubSub.subscribe("mcp:tools")

      event = %{
        type: :tool_executed,
        data: %{tool_name: "echo", result: %{output: "test"}}
      }

      assert :ok = PubSub.broadcast("mcp:tools", event)

      assert_receive {:mcp_event, received_event}, 1000
      assert received_event.type == :tool_executed
      assert received_event.data.tool_name == "echo"
    end

    test "broadcasts event to cache topic" do
      PubSub.subscribe("mcp:cache")

      event = %{
        type: :cache_invalidated,
        data: %{instance_id: "instance-1", reason: :manual}
      }

      assert :ok = PubSub.broadcast("mcp:cache", event)

      assert_receive {:mcp_event, received_event}, 1000
      assert received_event.type == :cache_invalidated
    end

    test "automatically adds timestamp to event" do
      PubSub.subscribe("mcp:system")

      event = %{
        type: :test_event,
        data: %{message: "test"}
      }

      PubSub.broadcast("mcp:system", event)

      assert_receive {:mcp_event, received_event}, 1000
      assert %DateTime{} = received_event.timestamp
    end

    test "automatically adds source_instance to event" do
      PubSub.subscribe("mcp:system")

      event = %{
        type: :test_event,
        data: %{message: "test"}
      }

      PubSub.broadcast("mcp:system", event)

      assert_receive {:mcp_event, received_event}, 1000
      assert is_binary(received_event.source_instance)
    end
  end

  describe "broadcast_multi/2" do
    test "broadcasts to multiple topics simultaneously" do
      PubSub.subscribe("mcp:system")
      PubSub.subscribe("mcp:coordination")

      event = %{
        type: :multi_topic_event,
        data: %{message: "broadcast to multiple topics"}
      }

      assert {:ok, 2} = PubSub.broadcast_multi(["mcp:system", "mcp:coordination"], event)

      # Should receive the event twice (once per topic)
      assert_receive {:mcp_event, event1}, 1000
      assert_receive {:mcp_event, event2}, 1000

      assert event1.type == :multi_topic_event
      assert event2.type == :multi_topic_event
    end

    test "returns correct success count" do
      event = %{type: :test, data: %{}}

      assert {:ok, 3} =
               PubSub.broadcast_multi(["mcp:system", "mcp:coordination", "mcp:tools"], event)
    end
  end

  describe "topic-specific helpers" do
    test "broadcast_instance_registered/2" do
      PubSub.subscribe("mcp:system")

      assert :ok = PubSub.broadcast_instance_registered("instance-1", "http://localhost:5000")

      assert_receive {:mcp_event, event}, 1000
      assert event.type == :instance_registered
      assert event.data.instance_id == "instance-1"
      assert event.data.url == "http://localhost:5000"
    end

    test "broadcast_health_check/3" do
      PubSub.subscribe("mcp:system")

      assert :ok = PubSub.broadcast_health_check("instance-1", :online, %{latency: 50})

      assert_receive {:mcp_event, event}, 1000
      assert event.type == :health_check
      assert event.data.instance_id == "instance-1"
      assert event.data.status == :online
      assert event.data.metadata.latency == 50
    end

    test "broadcast_tool_executed/3" do
      PubSub.subscribe("mcp:tools")

      result = %{output: "Hello World"}
      metadata = %{duration_ms: 150}

      assert :ok = PubSub.broadcast_tool_executed("echo", result, metadata)

      assert_receive {:mcp_event, event}, 1000
      assert event.type == :tool_executed
      assert event.data.tool_name == "echo"
      assert event.data.result == result
      assert event.data.metadata == metadata
    end

    test "broadcast_cache_invalidated/2" do
      PubSub.subscribe("mcp:cache")

      assert :ok = PubSub.broadcast_cache_invalidated("instance-1", :manual)

      assert_receive {:mcp_event, event}, 1000
      assert event.type == :cache_invalidated
      assert event.data.instance_id == "instance-1"
      assert event.data.reason == :manual
    end

    test "broadcast_coordination/2" do
      PubSub.subscribe("mcp:coordination")

      assert :ok = PubSub.broadcast_coordination(:leader_elected, %{leader: "instance-1"})

      assert_receive {:mcp_event, event}, 1000
      assert event.type == :leader_elected
      assert event.data.leader == "instance-1"
    end
  end

  describe "multiple subscribers" do
    test "all subscribers receive the same event" do
      # Spawn 3 test processes that subscribe
      test_pids =
        for _ <- 1..3 do
          parent = self()

          spawn(fn ->
            PubSub.subscribe("mcp:system")
            send(parent, :ready)

            receive do
              {:mcp_event, event} -> send(parent, {:received, self(), event})
            after
              1000 -> send(parent, {:timeout, self()})
            end
          end)
        end

      # Wait for all to subscribe
      for _ <- 1..3, do: assert_receive(:ready, 1000)

      # Broadcast event
      event = %{type: :test, data: %{message: "multi-subscriber test"}}
      PubSub.broadcast("mcp:system", event)

      # All 3 should receive
      for pid <- test_pids do
        assert_receive {:received, ^pid, received_event}, 1000
        assert received_event.type == :test
      end
    end
  end

  describe "telemetry integration" do
    test "emits telemetry event on broadcast" do
      test_pid = self()
      handler_id = "test-pubsub-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :pubsub, :broadcast],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_broadcast, metadata})
        end,
        nil
      )

      event = %{type: :test, data: %{}}
      PubSub.broadcast("mcp:system", event)

      assert_receive {:telemetry_broadcast, metadata}, 1000
      assert metadata.topic == "mcp:system"
      assert metadata.event_type == :test

      :telemetry.detach(handler_id)
    end
  end

  describe "utility functions" do
    test "topics/0 returns all available topics" do
      topics = PubSub.topics()
      assert is_list(topics)
      assert "mcp:system" in topics
      assert "mcp:coordination" in topics
      assert "mcp:tools" in topics
      assert "mcp:cache" in topics
    end

    test "pubsub_name/0 returns the PubSub adapter name" do
      assert PubSub.pubsub_name() == Prismatic.PubSub
    end
  end
end
