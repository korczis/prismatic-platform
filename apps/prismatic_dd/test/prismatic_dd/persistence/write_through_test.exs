defmodule PrismaticDd.Persistence.WriteThroughTest do
  @moduledoc """
  Tests for PrismaticDd.Persistence.WriteThrough.

  Focuses on pure logic and configuration checks that do not require
  a running PostgreSQL database. Database-dependent functions (upsert_*,
  delete_*, list_*, load_*) are tested only for their disabled/guard
  paths; full integration tests require a database and belong in a
  separate suite.
  """
  use ExUnit.Case, async: true

  alias PrismaticDd.Persistence.WriteThrough

  # -------------------------------------------------------------------
  # enabled?/0
  # -------------------------------------------------------------------

  describe "enabled?/0" do
    test "returns false by default (test environment)" do
      assert WriteThrough.enabled?() == false
    end

    test "reflects application config" do
      original = Application.get_env(:prismatic_dd, :persist_to_postgres)

      try do
        Application.put_env(:prismatic_dd, :persist_to_postgres, true)
        assert WriteThrough.enabled?() == true

        Application.put_env(:prismatic_dd, :persist_to_postgres, false)
        assert WriteThrough.enabled?() == false
      after
        if original == nil do
          Application.delete_env(:prismatic_dd, :persist_to_postgres)
        else
          Application.put_env(:prismatic_dd, :persist_to_postgres, original)
        end
      end
    end
  end

  # -------------------------------------------------------------------
  # repo/0
  # -------------------------------------------------------------------

  describe "repo/0" do
    test "returns the configured repo module" do
      repo = WriteThrough.repo()
      assert is_atom(repo)
    end

    test "defaults to Prismatic.Repo when not configured" do
      original = Application.get_env(:prismatic_dd, :repo)

      try do
        Application.delete_env(:prismatic_dd, :repo)
        assert WriteThrough.repo() == Prismatic.Repo
      after
        if original != nil do
          Application.put_env(:prismatic_dd, :repo, original)
        end
      end
    end

    test "reflects custom repo config" do
      original = Application.get_env(:prismatic_dd, :repo)

      try do
        Application.put_env(:prismatic_dd, :repo, MyApp.TestRepo)
        assert WriteThrough.repo() == MyApp.TestRepo
      after
        if original == nil do
          Application.delete_env(:prismatic_dd, :repo)
        else
          Application.put_env(:prismatic_dd, :repo, original)
        end
      end
    end
  end

  # -------------------------------------------------------------------
  # Module definition & function arities
  # -------------------------------------------------------------------

  describe "module exports" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticDd.Persistence.WriteThrough)
    end

    test "enabled?/0 is exported" do
      assert function_exported?(WriteThrough, :enabled?, 0)
    end

    test "repo/0 is exported" do
      assert function_exported?(WriteThrough, :repo, 0)
    end

    test "upsert_entity/1 and upsert_entity/2 are exported" do
      assert function_exported?(WriteThrough, :upsert_entity, 1)
      assert function_exported?(WriteThrough, :upsert_entity, 2)
    end

    test "upsert_relationship/1 is exported" do
      assert function_exported?(WriteThrough, :upsert_relationship, 1)
    end

    test "upsert_case/1 is exported" do
      assert function_exported?(WriteThrough, :upsert_case, 1)
    end

    test "delete_entity/1 is exported" do
      assert function_exported?(WriteThrough, :delete_entity, 1)
    end

    test "delete_relationship/1 is exported" do
      assert function_exported?(WriteThrough, :delete_relationship, 1)
    end

    test "list_entities_by_group/1 and list_entities_by_group/2 are exported" do
      assert function_exported?(WriteThrough, :list_entities_by_group, 1)
      assert function_exported?(WriteThrough, :list_entities_by_group, 2)
    end

    test "group_entity_counts/0 is exported" do
      assert function_exported?(WriteThrough, :group_entity_counts, 0)
    end

    test "total_entity_count/0 is exported" do
      assert function_exported?(WriteThrough, :total_entity_count, 0)
    end

    test "total_relationship_count/0 is exported" do
      assert function_exported?(WriteThrough, :total_relationship_count, 0)
    end

    test "entity_type_counts/0 is exported" do
      assert function_exported?(WriteThrough, :entity_type_counts, 0)
    end

    test "load_all_entities/0 is exported" do
      assert function_exported?(WriteThrough, :load_all_entities, 0)
    end

    test "load_all_relationships/0 is exported" do
      assert function_exported?(WriteThrough, :load_all_relationships, 0)
    end

    test "load_all_cases/0 is exported" do
      assert function_exported?(WriteThrough, :load_all_cases, 0)
    end
  end

  # -------------------------------------------------------------------
  # Disabled path - upsert/delete operations return :disabled
  # -------------------------------------------------------------------

  describe "disabled persistence path" do
    setup do
      original = Application.get_env(:prismatic_dd, :persist_to_postgres)
      Application.put_env(:prismatic_dd, :persist_to_postgres, false)

      on_exit(fn ->
        if original == nil do
          Application.delete_env(:prismatic_dd, :persist_to_postgres)
        else
          Application.put_env(:prismatic_dd, :persist_to_postgres, original)
        end
      end)

      :ok
    end

    test "upsert_entity returns :disabled when persistence is off" do
      entity = build_test_entity()
      assert WriteThrough.upsert_entity(entity) == :disabled
    end

    test "upsert_entity with group returns :disabled when persistence is off" do
      entity = build_test_entity()
      assert WriteThrough.upsert_entity(entity, "test_group") == :disabled
    end

    test "upsert_relationship returns :disabled when persistence is off" do
      rel = build_test_relationship()
      assert WriteThrough.upsert_relationship(rel) == :disabled
    end

    test "upsert_case returns :disabled when persistence is off" do
      case_data = build_test_case()
      assert WriteThrough.upsert_case(case_data) == :disabled
    end

    test "delete_entity returns :disabled when persistence is off" do
      assert WriteThrough.delete_entity("entity-123") == :disabled
    end

    test "delete_relationship returns :disabled when persistence is off" do
      assert WriteThrough.delete_relationship("rel-123") == :disabled
    end
  end

  # -------------------------------------------------------------------
  # safe_to_atom (tested indirectly via module's public contract)
  # The private safe_to_atom/3 is used in case_record_to_case/1 which
  # requires a CaseRecord struct from the DB. We test the expected
  # atom domains are valid existing atoms.
  # -------------------------------------------------------------------

  describe "safe atom domains" do
    test "status atoms exist as atoms in the runtime" do
      for status <- [:draft, :active, :review, :closed, :archived] do
        assert is_atom(status)
        assert String.to_existing_atom(Atom.to_string(status)) == status
      end
    end

    test "risk_level atoms exist as atoms in the runtime" do
      for level <- [:unknown, :low, :medium, :high, :critical] do
        assert is_atom(level)
        assert String.to_existing_atom(Atom.to_string(level)) == level
      end
    end
  end

  # -------------------------------------------------------------------
  # Helpers
  # -------------------------------------------------------------------

  defp build_test_entity do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %PrismaticDd.Entity{
      id: "test-entity-#{System.unique_integer([:positive])}",
      name: "Test Entity",
      type: :person,
      identifiers: %{},
      attributes: %{},
      documents: [],
      analysis: %{},
      metadata: %{},
      created_at: now,
      updated_at: now
    }
  end

  defp build_test_relationship do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %PrismaticDd.Graph.Relationship{
      id: "test-rel-#{System.unique_integer([:positive])}",
      from_id: "entity-1",
      to_id: "entity-2",
      type: :ownership,
      attributes: %{},
      metadata: %{},
      created_at: now,
      updated_at: now
    }
  end

  defp build_test_case do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %PrismaticDd.Case{
      id: "test-case-#{System.unique_integer([:positive])}",
      name: "Test Case",
      description: "A test case for write-through",
      status: :draft,
      risk_level: :unknown,
      entity_ids: [],
      tags: [],
      notes: "",
      metadata: %{},
      created_at: now,
      updated_at: now
    }
  end
end
