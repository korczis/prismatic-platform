defmodule PrismaticDd.Core.DecisionInputTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Core.DecisionInput

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(DecisionInput)
    end

    test "uses Ecto.Schema" do
      assert function_exported?(DecisionInput, :__schema__, 1)
    end

    test "has expected schema fields" do
      fields = DecisionInput.__schema__(:fields)
      assert :title in fields
      assert :problem_statement in fields
      assert :source_type in fields
      assert :status in fields
    end
  end
end
