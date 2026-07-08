defmodule PrismaticClaude.ResourceRegistry.TablesTest do
  use ExUnit.Case, async: true

  require PrismaticClaude.ResourceRegistry.Tables, as: Tables

  doctest PrismaticClaude.ResourceRegistry.Tables

  describe "types/0 and tables/0" do
    test "types and tables are aligned 1:1 in canonical order" do
      assert length(Tables.types()) == length(Tables.tables())
      assert Tables.types() == [:agent, :command, :policy, :workflow, :session, :metadata]
    end

    test "tables are unique ETS names" do
      tables = Tables.tables()
      assert tables == Enum.uniq(tables)
      assert Enum.all?(tables, &is_atom/1)
    end
  end

  describe "table_for/1" do
    test "returns the canonical ETS table for every known type" do
      for type <- Tables.types() do
        assert is_atom(Tables.table_for(type))
        assert Tables.table_for(type) in Tables.tables()
      end
    end

    test "maps the documented pairs" do
      assert Tables.table_for(:agent) == :prismatic_claude_agents
      assert Tables.table_for(:metadata) == :prismatic_claude_metadata
    end

    test "returns nil for an unknown type" do
      assert Tables.table_for(:bogus) == nil
      assert Tables.table_for("agent") == nil
    end
  end

  describe "valid_type?/1 and is_resource_type/1 guard" do
    test "valid_type? agrees with the type list" do
      assert Enum.all?(Tables.types(), &Tables.valid_type?/1)
      refute Tables.valid_type?(:bogus)
      refute Tables.valid_type?(nil)
    end

    test "guard accepts known types and rejects others" do
      accepts? = fn type -> Tables.is_resource_type(type) end
      assert accepts?.(:agent)
      refute accepts?.(:bogus)
    end
  end

  describe "all_present?/0" do
    test "agrees with an independent per-table ETS existence check" do
      # Whether the canonical tables exist depends on whether the registry has
      # booted in this env, so assert the aggregate matches a direct check
      # rather than a fixed boolean.
      expected = Enum.all?(Tables.tables(), fn t -> :ets.whereis(t) != :undefined end)
      assert Tables.all_present?() == expected
    end
  end
end
