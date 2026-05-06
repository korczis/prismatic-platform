defmodule Prismatic.Blackboard.PubSubTest do
  use ExUnit.Case, async: true

  describe "@moduledoc" do
    test "interpolation syntax escaped (regression for compile-time evaluation bug)" do
      # Bug: triple-quoted @moduledoc strings with #{var} get evaluated at
      # compile time, raising "undefined variable" CompileError. Fix escapes
      # interpolation as \#{var} so it renders as literal text in docs.
      {:docs_v1, _, :elixir, _, %{"en" => moduledoc}, _, _} =
        Code.fetch_docs(Prismatic.Blackboard.PubSub)

      assert moduledoc =~ "blackboard:\#{board_id}"
      assert moduledoc =~ "blackboard:case:\#{case_id}"
    end
  end

  describe "topic helpers" do
    test "module loads without compile errors" do
      assert Code.ensure_loaded?(Prismatic.Blackboard.PubSub)
      assert function_exported?(Prismatic.Blackboard.PubSub, :subscribe, 1)
      assert function_exported?(Prismatic.Blackboard.PubSub, :unsubscribe, 1)
      assert function_exported?(Prismatic.Blackboard.PubSub, :subscribe_lobby, 0)
    end

    test "board_topic/1 constructs canonical 'blackboard:<id>' topic string" do
      assert Prismatic.Blackboard.PubSub.board_topic("abc-123") == "blackboard:abc-123"
    end

    test "board_topic/1 handles UUID-style strings" do
      uuid = "550e8400-e29b-41d4-a716-446655440000"

      assert Prismatic.Blackboard.PubSub.board_topic(uuid) ==
               "blackboard:550e8400-e29b-41d4-a716-446655440000"
    end

    test "board_topic/1 raises for non-binary input" do
      assert_raise FunctionClauseError, fn ->
        Prismatic.Blackboard.PubSub.board_topic(123)
      end
    end

    test "case_topic/1 constructs canonical 'blackboard:case:<id>' topic string" do
      assert Prismatic.Blackboard.PubSub.case_topic("case-456") == "blackboard:case:case-456"
    end

    test "case_topic/1 produces topic distinct from board_topic" do
      same_id = "id-789"
      board = Prismatic.Blackboard.PubSub.board_topic(same_id)
      case_t = Prismatic.Blackboard.PubSub.case_topic(same_id)

      refute board == case_t,
             "board_topic and case_topic must produce DIFFERENT strings even for the same id"
    end

    test "case_topic/1 raises for non-binary input" do
      assert_raise FunctionClauseError, fn ->
        Prismatic.Blackboard.PubSub.case_topic(:atom_id)
      end
    end
  end
end
