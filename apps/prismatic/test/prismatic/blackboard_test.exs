defmodule Prismatic.BlackboardTest do
  @moduledoc """
  Comprehensive test suite for the Blackboard system - the shared reasoning space
  where autonomous agents collaborate to solve complex problems.

  Critical for Prismatic Singularity: This is the "shared cortex" where knowledge
  sources post insights, agents consume information, and collective intelligence emerges.
  """

  use ExUnit.Case, async: false
  alias Prismatic.Blackboard

  setup do
    # Start fresh blackboard for each test
    Blackboard.clear()
    :ok
  end

  describe "Blackboard Initialization" do
    test "starts with empty blackboard" do
      frames = Blackboard.get_all_frames()
      assert frames == []
    end

    test "initializes with default control strategy" do
      state = Blackboard.get_state()
      assert state.control_strategy != nil
    end
  end

  describe "Frame Management" do
    test "posts frame to blackboard" do
      frame = %{
        id: "frame_001",
        type: :hypothesis,
        content: %{description: "Initial hypothesis", confidence: 0.8},
        source: "agent_001",
        timestamp: DateTime.utc_now()
      }

      assert :ok = Blackboard.post_frame(frame)

      frames = Blackboard.get_all_frames()
      assert length(frames) == 1
      assert hd(frames).id == "frame_001"
    end

    test "retrieves frame by ID" do
      frame = %{
        id: "test_frame",
        type: :data,
        content: %{value: 42},
        source: "test_agent"
      }

      Blackboard.post_frame(frame)
      retrieved = Blackboard.get_frame("test_frame")

      assert retrieved.id == "test_frame"
      assert retrieved.content.value == 42
    end

    test "updates existing frame" do
      frame = %{id: "update_test", type: :hypothesis, content: %{version: 1}}

      Blackboard.post_frame(frame)
      Blackboard.update_frame("update_test", %{content: %{version: 2}})

      updated = Blackboard.get_frame("update_test")
      assert updated.content.version == 2
    end

    test "deletes frame from blackboard" do
      frame = %{id: "to_delete", type: :data, content: %{}}

      Blackboard.post_frame(frame)
      assert Blackboard.get_frame("to_delete") != nil

      Blackboard.delete_frame("to_delete")
      assert Blackboard.get_frame("to_delete") == nil
    end

    test "posts multiple frames" do
      for i <- 1..10 do
        Blackboard.post_frame(%{
          id: "frame_#{i}",
          type: :data,
          content: %{index: i}
        })
      end

      frames = Blackboard.get_all_frames()
      assert length(frames) == 10
    end
  end

  describe "Frame Filtering and Querying" do
    setup do
      # Post test frames
      Blackboard.post_frame(%{id: "hyp1", type: :hypothesis, confidence: 0.9})
      Blackboard.post_frame(%{id: "hyp2", type: :hypothesis, confidence: 0.5})
      Blackboard.post_frame(%{id: "data1", type: :data, value: 100})
      Blackboard.post_frame(%{id: "data2", type: :data, value: 200})
      :ok
    end

    test "filters frames by type" do
      hypotheses = Blackboard.get_frames_by_type(:hypothesis)
      assert length(hypotheses) == 2
      assert Enum.all?(hypotheses, fn f -> f.type == :hypothesis end)
    end

    test "filters frames by custom predicate" do
      high_confidence =
        Blackboard.filter_frames(fn frame ->
          frame[:confidence] && frame.confidence > 0.7
        end)

      assert length(high_confidence) == 1
      assert hd(high_confidence).id == "hyp1"
    end

    test "searches frames by content" do
      large_values =
        Blackboard.search_frames(fn frame ->
          frame[:value] && frame.value > 150
        end)

      assert length(large_values) == 1
      assert hd(large_values).id == "data2"
    end
  end

  describe "Knowledge Source Registration" do
    test "registers knowledge source" do
      ks_module = MyTestKS

      assert :ok = Blackboard.register_ks(ks_module)

      sources = Blackboard.list_knowledge_sources()
      assert ks_module in sources
    end

    test "unregisters knowledge source" do
      ks_module = MyTestKS2

      Blackboard.register_ks(ks_module)
      assert ks_module in Blackboard.list_knowledge_sources()

      Blackboard.unregister_ks(ks_module)
      assert ks_module not in Blackboard.list_knowledge_sources()
    end

    test "lists all registered knowledge sources" do
      Blackboard.register_ks(KS1)
      Blackboard.register_ks(KS2)
      Blackboard.register_ks(KS3)

      sources = Blackboard.list_knowledge_sources()
      assert length(sources) >= 3
    end
  end

  describe "Frame Activation and Triggering" do
    test "activates knowledge source when conditions met" do
      # Register a KS with activation conditions
      ks_config = %{
        module: TestActivationKS,
        trigger: fn frames ->
          Enum.any?(frames, fn f -> f.type == :trigger_event end)
        end
      }

      Blackboard.register_ks_with_config(ks_config)

      # Post trigger frame
      Blackboard.post_frame(%{
        id: "trigger",
        type: :trigger_event,
        content: %{}
      })

      # Verify activation
      activations = Blackboard.get_activation_history()
      assert length(activations) > 0
    end

    test "does not activate KS when conditions not met" do
      ks_config = %{
        module: TestNoActivationKS,
        trigger: fn _frames -> false end
      }

      Blackboard.register_ks_with_config(ks_config)

      Blackboard.post_frame(%{id: "normal", type: :data, content: %{}})

      # Should not activate
      activations = Blackboard.get_activation_history()
      assert length(activations) == 0
    end
  end

  describe "Control Strategies" do
    test "uses priority-based control strategy" do
      Blackboard.set_control_strategy(:priority)

      Blackboard.post_frame(%{id: "high", type: :task, priority: 10})
      Blackboard.post_frame(%{id: "low", type: :task, priority: 1})

      next_frame = Blackboard.get_next_frame()
      assert next_frame.id == "high"
    end

    test "uses FIFO control strategy" do
      Blackboard.set_control_strategy(:fifo)

      Blackboard.post_frame(%{id: "first", type: :task})
      Process.sleep(10)
      Blackboard.post_frame(%{id: "second", type: :task})

      next_frame = Blackboard.get_next_frame()
      assert next_frame.id == "first"
    end

    test "uses custom control strategy" do
      strategy_fn = fn frames ->
        # Return frame with shortest ID
        Enum.min_by(frames, fn f -> String.length(f.id) end)
      end

      Blackboard.set_control_strategy({:custom, strategy_fn})

      Blackboard.post_frame(%{id: "longername", type: :task})
      Blackboard.post_frame(%{id: "ab", type: :task})

      next_frame = Blackboard.get_next_frame()
      assert next_frame.id == "ab"
    end
  end

  describe "Frame Metadata and Annotations" do
    test "adds metadata to frame" do
      frame = %{id: "meta_test", type: :data, content: %{}}

      Blackboard.post_frame(frame)
      Blackboard.add_metadata("meta_test", %{author: "agent_x", confidence: 0.95})

      retrieved = Blackboard.get_frame("meta_test")
      assert retrieved.metadata.author == "agent_x"
      assert retrieved.metadata.confidence == 0.95
    end

    test "annotates frame with reasoning trace" do
      frame = %{id: "reasoning", type: :hypothesis, content: %{}}

      Blackboard.post_frame(frame)
      Blackboard.add_annotation("reasoning", "Initial hypothesis formed")
      Blackboard.add_annotation("reasoning", "Evidence gathered")

      retrieved = Blackboard.get_frame("reasoning")
      assert length(retrieved.annotations) == 2
    end
  end

  describe "Blackboard Subscriptions" do
    test "subscribes to frame type updates" do
      {:ok, _ref} = Blackboard.subscribe(:hypothesis)

      Blackboard.post_frame(%{id: "new_hyp", type: :hypothesis, content: %{}})

      assert_receive {:blackboard_update, :hypothesis, frame}, 1000
      assert frame.id == "new_hyp"
    end

    test "unsubscribes from updates" do
      {:ok, ref} = Blackboard.subscribe(:data)
      Blackboard.unsubscribe(ref)

      Blackboard.post_frame(%{id: "data", type: :data, content: %{}})

      refute_receive {:blackboard_update, :data, _frame}, 100
    end

    test "multiple subscribers receive updates" do
      parent = self()

      spawn(fn ->
        Blackboard.subscribe(:event)
        send(parent, :subscriber1_ready)

        receive do
          {:blackboard_update, :event, frame} ->
            send(parent, {:subscriber1, frame.id})
        end
      end)

      spawn(fn ->
        Blackboard.subscribe(:event)
        send(parent, :subscriber2_ready)

        receive do
          {:blackboard_update, :event, frame} ->
            send(parent, {:subscriber2, frame.id})
        end
      end)

      # Wait for subscribers
      assert_receive :subscriber1_ready, 1000
      assert_receive :subscriber2_ready, 1000

      # Post event
      Blackboard.post_frame(%{id: "broadcast", type: :event, content: %{}})

      # Both should receive
      assert_receive {:subscriber1, "broadcast"}, 1000
      assert_receive {:subscriber2, "broadcast"}, 1000
    end
  end

  describe "Frame Lifecycle and History" do
    test "tracks frame creation timestamp" do
      before = DateTime.utc_now()
      Blackboard.post_frame(%{id: "timestamped", type: :data, content: %{}})
      after_time = DateTime.utc_now()

      frame = Blackboard.get_frame("timestamped")
      assert DateTime.compare(frame.created_at, before) in [:gt, :eq]
      assert DateTime.compare(frame.created_at, after_time) in [:lt, :eq]
    end

    test "tracks frame modification history" do
      Blackboard.post_frame(%{id: "versioned", type: :data, content: %{v: 1}})

      Blackboard.update_frame("versioned", %{content: %{v: 2}})
      Blackboard.update_frame("versioned", %{content: %{v: 3}})

      history = Blackboard.get_frame_history("versioned")
      assert length(history) == 3
      assert Enum.at(history, 0).content.v == 1
      assert Enum.at(history, 2).content.v == 3
    end
  end

  describe "Blackboard Persistence" do
    test "saves blackboard state to disk" do
      Blackboard.post_frame(%{id: "persist1", type: :data, content: %{}})
      Blackboard.post_frame(%{id: "persist2", type: :data, content: %{}})

      {:ok, path} = Blackboard.save_to_disk()
      assert File.exists?(path)

      # Cleanup
      File.rm(path)
    end

    test "loads blackboard state from disk" do
      Blackboard.post_frame(%{id: "save1", type: :data, content: %{val: 1}})
      Blackboard.post_frame(%{id: "save2", type: :data, content: %{val: 2}})

      {:ok, path} = Blackboard.save_to_disk()
      Blackboard.clear()

      {:ok, count} = Blackboard.load_from_disk(path)
      assert count == 2

      frame1 = Blackboard.get_frame("save1")
      assert frame1.content.val == 1

      # Cleanup
      File.rm(path)
    end
  end

  describe "Blackboard Statistics" do
    test "reports blackboard statistics" do
      for i <- 1..20 do
        Blackboard.post_frame(%{
          id: "stat_#{i}",
          type: if(rem(i, 2) == 0, do: :hypothesis, else: :data),
          content: %{}
        })
      end

      stats = Blackboard.get_stats()
      assert stats.total_frames == 20
      assert stats.frame_types[:hypothesis] == 10
      assert stats.frame_types[:data] == 10
      assert stats.knowledge_sources_count >= 0
    end

    test "tracks activation frequency" do
      # Simulate KS activations
      Blackboard.record_activation(:TestKS1)
      Blackboard.record_activation(:TestKS1)
      Blackboard.record_activation(:TestKS2)

      stats = Blackboard.get_stats()
      assert stats.activation_counts[:TestKS1] == 2
      assert stats.activation_counts[:TestKS2] == 1
    end
  end

  describe "Concurrent Access" do
    test "handles concurrent frame posts safely" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            Blackboard.post_frame(%{
              id: "concurrent_#{i}",
              type: :data,
              content: %{index: i}
            })
          end)
        end

      Task.await_many(tasks)

      frames = Blackboard.get_all_frames()
      assert length(frames) == 50
    end

    test "handles concurrent reads and writes" do
      Blackboard.post_frame(%{id: "shared", type: :data, content: %{counter: 0}})

      writers =
        for i <- 1..20 do
          Task.async(fn ->
            Blackboard.update_frame("shared", %{content: %{counter: i}})
          end)
        end

      readers =
        for _ <- 1..20 do
          Task.async(fn ->
            Blackboard.get_frame("shared")
          end)
        end

      Task.await_many(writers ++ readers)

      # All operations should complete without errors
      final_frame = Blackboard.get_frame("shared")
      assert final_frame != nil
    end
  end

  describe "Frame Validation" do
    test "validates required frame fields" do
      # Missing ID and type
      invalid_frame = %{content: %{}}

      assert {:error, :invalid_frame} = Blackboard.post_frame(invalid_frame)
    end

    test "validates frame type" do
      invalid_type_frame = %{id: "test", type: :invalid_type_xyz, content: %{}}

      allowed_types = [:hypothesis, :data, :goal, :plan, :result, :event]

      if :invalid_type_xyz in allowed_types do
        assert :ok = Blackboard.post_frame(invalid_type_frame)
      else
        assert {:error, :invalid_type} = Blackboard.post_frame(invalid_type_frame)
      end
    end
  end

  describe "Frame Dependencies and Relations" do
    test "creates dependency between frames" do
      Blackboard.post_frame(%{id: "parent", type: :hypothesis, content: %{}})
      Blackboard.post_frame(%{id: "child", type: :data, content: %{}})

      Blackboard.add_dependency("child", "parent")

      dependencies = Blackboard.get_dependencies("child")
      assert "parent" in dependencies
    end

    test "resolves dependency chain" do
      Blackboard.post_frame(%{id: "root", type: :goal, content: %{}})
      Blackboard.post_frame(%{id: "mid", type: :plan, content: %{}})
      Blackboard.post_frame(%{id: "leaf", type: :result, content: %{}})

      Blackboard.add_dependency("mid", "root")
      Blackboard.add_dependency("leaf", "mid")

      chain = Blackboard.get_dependency_chain("leaf")
      assert length(chain) == 3
      assert "root" in chain
      assert "mid" in chain
    end
  end

  describe "Messaging API" do
    test "posts message to topic" do
      {:ok, message_id} = Blackboard.post("agents", %{status: "ready"}, %{author: "agent_001"})

      assert is_binary(message_id)
      assert String.starts_with?(message_id, "msg_")
    end

    test "lists available topics" do
      Blackboard.post("topic1", %{data: 1}, %{})
      Blackboard.post("topic2", %{data: 2}, %{})
      Blackboard.post("topic1", %{data: 3}, %{})

      topics = Blackboard.list_topics()

      assert "topic1" in topics
      assert "topic2" in topics
      assert length(topics) == 2
    end

    test "lists messages for a topic" do
      Blackboard.post("test_topic", %{msg: 1}, %{})
      Blackboard.post("test_topic", %{msg: 2}, %{})
      Blackboard.post("other_topic", %{msg: 3}, %{})

      messages = Blackboard.list_messages("test_topic")

      assert length(messages) == 2
      assert Enum.all?(messages, fn m -> m.topic == "test_topic" end)
    end

    test "lists messages with pagination" do
      for i <- 1..25 do
        Blackboard.post("paginated", %{index: i}, %{})
      end

      # Get first page
      page1 = Blackboard.list_messages("paginated", limit: 10, offset: 0)
      assert length(page1) == 10

      # Get second page
      page2 = Blackboard.list_messages("paginated", limit: 10, offset: 10)
      assert length(page2) == 10

      # Get third page
      page3 = Blackboard.list_messages("paginated", limit: 10, offset: 20)
      assert length(page3) == 5
    end

    test "gets specific message by ID" do
      {:ok, message_id} = Blackboard.post("get_test", %{data: "test_data"}, %{priority: "high"})

      {:ok, message} = Blackboard.get_message("get_test", message_id)

      assert message.message_id == message_id
      assert message.topic == "get_test"
      assert message.content.data == "test_data"
      assert message.metadata.priority == "high"
    end

    test "returns error for non-existent message" do
      assert {:error, :not_found} = Blackboard.get_message("test", "nonexistent_id")
    end

    test "returns error when message exists but topic doesn't match" do
      {:ok, message_id} = Blackboard.post("real_topic", %{data: 1}, %{})

      assert {:error, :not_found} = Blackboard.get_message("wrong_topic", message_id)
    end

    test "messages include timestamp" do
      before = DateTime.utc_now()
      {:ok, message_id} = Blackboard.post("time_test", %{}, %{})
      after_time = DateTime.utc_now()

      {:ok, message} = Blackboard.get_message("time_test", message_id)

      assert DateTime.compare(message.timestamp, before) in [:gt, :eq]
      assert DateTime.compare(message.timestamp, after_time) in [:lt, :eq]
    end

    test "messages are sorted by timestamp descending" do
      {:ok, id1} = Blackboard.post("sorted", %{order: 1}, %{})
      Process.sleep(10)
      {:ok, id2} = Blackboard.post("sorted", %{order: 2}, %{})
      Process.sleep(10)
      {:ok, id3} = Blackboard.post("sorted", %{order: 3}, %{})

      messages = Blackboard.list_messages("sorted")

      # Most recent first
      assert Enum.at(messages, 0).message_id == id3
      assert Enum.at(messages, 1).message_id == id2
      assert Enum.at(messages, 2).message_id == id1
    end

    test "broadcasts message via PubSub" do
      # Subscribe to topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:pubsub_test")

      {:ok, message_id} = Blackboard.post("pubsub_test", %{data: "broadcast"}, %{})

      # Should receive broadcast
      assert_receive {:blackboard_message, "pubsub_test", message}, 1000
      assert message.message_id == message_id
      assert message.content.data == "broadcast"
    end

    test "handles concurrent message posts" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            Blackboard.post("concurrent", %{index: i}, %{})
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, fn {:ok, _id} -> true end)

      # All messages should be stored
      messages = Blackboard.list_messages("concurrent")
      assert length(messages) == 50
    end

    test "empty topic list when no messages posted" do
      Blackboard.clear()
      topics = Blackboard.list_topics()
      assert topics == []
    end

    test "empty message list for non-existent topic" do
      messages = Blackboard.list_messages("nonexistent_topic")
      assert messages == []
    end
  end
end
