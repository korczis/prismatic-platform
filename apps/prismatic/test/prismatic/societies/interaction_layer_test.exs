defmodule Prismatic.Societies.InteractionLayerTest do
  use ExUnit.Case, async: false

  alias Prismatic.Blackboard
  alias Prismatic.Societies.InteractionLayer

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Societies.InteractionLayer)
  end

  describe "get_direct_message_history/3" do
    # Blackboard has no test-reset function, so each test uses unique agent ids
    # to stay isolated from frames posted by other tests sharing the same
    # process-wide Blackboard GenServer.
    test "returns ok tuple with matching direct messages" do
      agent1 = "agent1_#{System.unique_integer([:positive])}"
      agent2 = "agent2_#{System.unique_integer([:positive])}"

      :ok =
        Blackboard.post_frame(%{
          id: "dm_#{System.unique_integer([:positive])}",
          type: :event,
          content: %{channel_type: :direct, from: agent1, to: agent2, body: "hi"},
          source: agent1,
          timestamp: DateTime.utc_now()
        })

      assert {:ok, [message]} =
               InteractionLayer.get_direct_message_history(agent1, agent2)

      assert message.body == "hi"
    end

    # Regression: get_direct_message_history/3 used to swallow every failure via a
    # bare `rescue error ->`. Blackboard.get_frames_by_type/1 can return frames whose
    # :content is not a map (malformed producer data), which raises BadMapError from
    # `Map.get(content, :channel_type)`. The typed rescue must still catch this known
    # failure mode and return {:error, :retrieval_failed} instead of crashing the caller.
    test "returns {:error, :retrieval_failed} when a frame's content is not a map" do
      agent1 = "agent1_#{System.unique_integer([:positive])}"
      agent2 = "agent2_#{System.unique_integer([:positive])}"

      :ok =
        Blackboard.post_frame(%{
          id: "dm_malformed_#{System.unique_integer([:positive])}",
          type: :event,
          content: "not-a-map",
          source: agent1,
          timestamp: DateTime.utc_now()
        })

      assert {:error, :retrieval_failed} =
               InteractionLayer.get_direct_message_history(agent1, agent2)
    end
  end
end
