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
  end
end
