defmodule PrismaticDd.DecisionEngineTest do
  @moduledoc """
  Tests for the PrismaticDd.DecisionEngine facade module.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.DecisionEngine

  setup_all do
    Code.ensure_loaded!(DecisionEngine)
    :ok
  end

  describe "module" do
    test "exports create_case/1" do
      assert function_exported?(DecisionEngine, :create_case, 1)
    end

    test "exports get_case/1" do
      assert function_exported?(DecisionEngine, :get_case, 1)
    end

    test "exports list_cases/1" do
      assert function_exported?(DecisionEngine, :list_cases, 1)
    end

    test "exports score/1" do
      assert function_exported?(DecisionEngine, :score, 1)
    end

    test "exports recommend/1" do
      assert function_exported?(DecisionEngine, :recommend, 1)
    end
  end
end
