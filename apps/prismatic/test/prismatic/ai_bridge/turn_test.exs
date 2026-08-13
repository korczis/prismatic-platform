defmodule Prismatic.AIBridge.TurnTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Turn

  doctest Prismatic.AIBridge.Turn

  test "a new turn defaults to zeroed usage accounting" do
    t = Turn.new(:user)
    assert t.role == :user
    assert t.sequence == 0
    assert t.input_tokens == 0
    assert t.output_tokens == 0
    assert t.cost == 0.0
  end

  test "carries provider_message_id for provider-side linkage" do
    # The discovery audit found this field absent from every pre-existing
    # conversation model; it is the reason a turn can be traced back to the
    # provider's own record of the exchange.
    t = Turn.new(:assistant, content: "hi", provider_message_id: "msg_abc123")
    assert t.provider_message_id == "msg_abc123"
  end

  test "usage fields are carried verbatim" do
    t = Turn.new(:assistant, content: "x", input_tokens: 12, output_tokens: 34, cost: 0.5)
    assert t.input_tokens == 12
    assert t.output_tokens == 34
    assert t.cost == 0.5
  end
end
