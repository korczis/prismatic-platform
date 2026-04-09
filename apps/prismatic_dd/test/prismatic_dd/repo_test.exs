defmodule PrismaticDd.RepoTest do
  @moduledoc """
  Structural tests for `PrismaticDd.Repo`.

  Full DB-backed tests require sandbox + fixture setup and are tracked
  separately. This file satisfies TACH test-file existence and guards
  the public API surface against accidental removal/rename.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Repo

  setup_all do
    Code.ensure_loaded!(Repo)
    :ok
  end

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Repo)
    end

    test "repo/0 returns configured or default Ecto repo" do
      mod = Repo.repo()
      assert is_atom(mod)
      assert mod != nil
    end
  end

  describe "entity API surface" do
    test "exports upsert_entity/1", do: assert(function_exported?(Repo, :upsert_entity, 1))
    test "exports find_entity_by_source/2", do: assert(function_exported?(Repo, :find_entity_by_source, 2))
    test "exports entities_by_group/1", do: assert(function_exported?(Repo, :entities_by_group, 1))
    test "exports entities_by_group/2", do: assert(function_exported?(Repo, :entities_by_group, 2))
    test "exports count_entities_by_group/1", do: assert(function_exported?(Repo, :count_entities_by_group, 1))
    test "exports entity_counts/0", do: assert(function_exported?(Repo, :entity_counts, 0))
    test "exports get_entity/1", do: assert(function_exported?(Repo, :get_entity, 1))
  end

  describe "relationship API surface" do
    test "exports upsert_relationship/1", do: assert(function_exported?(Repo, :upsert_relationship, 1))
    test "exports relationships_for_entity/1", do: assert(function_exported?(Repo, :relationships_for_entity, 1))
    test "exports relationships_for_entity/2", do: assert(function_exported?(Repo, :relationships_for_entity, 2))
  end

  describe "fetch record API surface" do
    test "exports bulk_insert_fetch_records/1", do: assert(function_exported?(Repo, :bulk_insert_fetch_records, 1))
    test "exports pending_fetch_records/1", do: assert(function_exported?(Repo, :pending_fetch_records, 1))
    test "exports pending_fetch_records/2", do: assert(function_exported?(Repo, :pending_fetch_records, 2))
    test "exports update_fetch_record_status/2", do: assert(function_exported?(Repo, :update_fetch_record_status, 2))
    test "exports diff_fetch_records/1", do: assert(function_exported?(Repo, :diff_fetch_records, 1))
  end

  describe "load run API surface" do
    test "exports create_load_run/1", do: assert(function_exported?(Repo, :create_load_run, 1))
    test "exports update_load_run/2", do: assert(function_exported?(Repo, :update_load_run, 2))
    test "exports latest_load_run/1", do: assert(function_exported?(Repo, :latest_load_run, 1))
    test "exports list_load_runs/0", do: assert(function_exported?(Repo, :list_load_runs, 0))
    test "exports list_load_runs/1", do: assert(function_exported?(Repo, :list_load_runs, 1))
  end

  describe "attribute API surface" do
    test "exports upsert_attribute/1", do: assert(function_exported?(Repo, :upsert_attribute, 1))
  end

  describe "input validation (pure branches)" do
    test "find_entity_by_source/2 returns nil for nil source_id" do
      assert Repo.find_entity_by_source("any_group", nil) == nil
    end
  end
end
