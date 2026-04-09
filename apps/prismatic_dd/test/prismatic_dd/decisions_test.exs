defmodule PrismaticDd.DecisionsTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decisions

  setup_all do
    Code.ensure_loaded!(Decisions)
    :ok
  end

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Decisions)
    end

    test "exports run_pipeline/1" do
      assert function_exported?(Decisions, :run_pipeline, 1)
    end

    test "exports create_decision_input/1" do
      assert function_exported?(Decisions, :create_decision_input, 1)
    end
  end
end
