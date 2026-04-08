defmodule PrismaticDd.Core.DecisionTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Core.Decision

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Decision)
    end

    test "uses Ecto.Schema" do
      assert function_exported?(Decision, :__schema__, 1)
    end

    test "has expected schema fields" do
      fields = Decision.__schema__(:fields)
      assert :decision_score in fields
      assert :confidence_score in fields
      assert :risk_score in fields
    end
  end
end
