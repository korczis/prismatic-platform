defmodule Prismatic.Evidence.Reference.ErrorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.Reference.Error

  describe "new/3" do
    test "builds a struct with the required code and message" do
      error = Error.new(:node_not_found, "no such node")

      assert %Error{code: :node_not_found, message: "no such node"} = error
      assert error.source == nil
      assert error.target == nil
      assert error.edge_type == nil
    end

    test "accepts optional source/target/edge_type context" do
      error =
        Error.new(:forbidden_cycle, "would close a cycle",
          source: "a",
          target: "b",
          edge_type: :parent_of
        )

      assert error.source == "a"
      assert error.target == "b"
      assert error.edge_type == :parent_of
    end
  end
end
