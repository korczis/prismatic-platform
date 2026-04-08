defmodule PrismaticDd.Core.EvaluationTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Core.Evaluation

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Evaluation)
    end

    test "uses Ecto.Schema" do
      assert function_exported?(Evaluation, :__schema__, 1)
    end

    test "has expected schema fields" do
      fields = Evaluation.__schema__(:fields)
      assert :confidence_score in fields
      assert :uncertainty_score in fields
      assert :risk_score in fields
    end
  end
end
