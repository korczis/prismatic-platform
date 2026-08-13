defmodule Prismatic.AIBridge.ConversationTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Conversation
  alias Prismatic.AIBridge.Turn

  doctest Prismatic.AIBridge.Conversation

  test "append assigns sequential sequence and links conversation" do
    c = Conversation.new()

    c =
      c
      |> Conversation.append(Turn.new(:user, content: "a", input_tokens: 10))
      |> Conversation.append(Turn.new(:assistant, content: "b", output_tokens: 20))

    assert Enum.map(c.turns, & &1.sequence) == [0, 1]
    assert Enum.all?(c.turns, &(&1.conversation_id == c.id))
    assert Conversation.total_tokens(c) == 30
  end

  test "a fresh conversation is empty and costs nothing" do
    c = Conversation.new()
    assert c.turns == []
    assert Conversation.total_tokens(c) == 0
  end
end
