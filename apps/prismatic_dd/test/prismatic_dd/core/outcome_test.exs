defmodule PrismaticDd.Core.OutcomeTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Core.Outcome

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Outcome)
    end

    test "uses Ecto.Schema" do
      assert function_exported?(Outcome, :__schema__, 1)
    end

    test "has expected schema fields" do
      fields = Outcome.__schema__(:fields)
      assert :outcome_label in fields
      assert :success_score in fields
    end
  end
end
