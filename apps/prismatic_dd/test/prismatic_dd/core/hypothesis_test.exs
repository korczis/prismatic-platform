defmodule PrismaticDd.Core.HypothesisTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Core.Hypothesis

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Hypothesis)
    end

    test "uses Ecto.Schema" do
      assert function_exported?(Hypothesis, :__schema__, 1)
    end

    test "has expected schema fields" do
      fields = Hypothesis.__schema__(:fields)
      assert :ordinal in fields
      assert :claim in fields
      assert :reasoning_summary in fields
    end
  end
end
