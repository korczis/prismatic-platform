defmodule PrismaticDd.KuzuSyncTest do
  @moduledoc """
  Tests for PrismaticDd.KuzuSync GenServer.

  Validates that the GenServer starts correctly, handles sync operations,
  and degrades gracefully when the process is not running. In the test
  environment KuzuDB may or may not be available depending on NIF loading.
  """

  use ExUnit.Case, async: false

  alias PrismaticDd.KuzuSync
  alias PrismaticDd.Entity
  alias PrismaticDd.Graph.Relationship

  setup do
    db_path = "/tmp/test_dd_kuzu_#{System.unique_integer([:positive])}"

    pid = start_supervised!({KuzuSync, [db_path: db_path]})

    %{pid: pid, db_path: db_path}
  end

  defp build_test_entity do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %Entity{
      id: "person-jan-novak-#{System.unique_integer([:positive])}",
      type: :person,
      name: "Jan Novak",
      identifiers: %{"ico" => "12345678"},
      attributes: %{nationality: "CZ", role: "director"},
      documents: [],
      analysis: %{},
      metadata: %{source: "test"},
      created_at: now,
      updated_at: now
    }
  end

  defp build_test_company do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %Entity{
      id: "company-acme-sro-#{System.unique_integer([:positive])}",
      type: :company,
      name: "ACME s.r.o.",
      identifiers: %{"ico" => "87654321"},
      attributes: %{legal_form: "s.r.o.", city: "Praha"},
      documents: [],
      analysis: %{},
      metadata: %{source: "test"},
      created_at: now,
      updated_at: now
    }
  end

  defp build_test_relationship do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %Relationship{
      id: "rel-test-#{System.unique_integer([:positive])}",
      from_id: "person-jan-novak-1",
      to_id: "company-acme-sro-1",
      type: :director_of,
      attributes: %{since: "2020-01-01"},
      metadata: %{source: "test"},
      created_at: now,
      updated_at: now
    }
  end

  describe "GenServer startup" do
    test "starts successfully and is alive", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "registers under __MODULE__ name" do
      assert Process.whereis(KuzuSync) != nil
    end
  end

  describe "sync_entity/1" do
    test "does not crash for a person entity" do
      entity = build_test_entity()
      result = KuzuSync.sync_entity(entity)
      assert result == :ok or match?({:error, _}, result)
    end

    test "does not crash for a company entity" do
      entity = build_test_company()
      result = KuzuSync.sync_entity(entity)
      assert result == :ok or match?({:error, _}, result)
    end

    test "does not crash for entity with empty identifiers" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      entity = %Entity{
        id: "domain-example-com-#{System.unique_integer([:positive])}",
        type: :domain,
        name: "example.com",
        identifiers: %{},
        attributes: %{},
        documents: [],
        analysis: %{},
        metadata: %{},
        created_at: now,
        updated_at: now
      }

      result = KuzuSync.sync_entity(entity)
      assert result == :ok or match?({:error, _}, result)
    end

    test "does not crash for entity with special characters in name" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      entity = %Entity{
        id: "person-special-#{System.unique_integer([:positive])}",
        type: :person,
        name: "O'Brien & Partners \"Ltd\"",
        identifiers: %{},
        attributes: %{},
        documents: [],
        analysis: %{},
        metadata: %{},
        created_at: now,
        updated_at: now
      }

      result = KuzuSync.sync_entity(entity)
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "sync_relationship/1" do
    test "does not crash when called" do
      rel = build_test_relationship()
      result = KuzuSync.sync_relationship(rel)
      assert result == :ok or match?({:error, _}, result)
    end

    test "does not crash for ownership relationship" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      rel = %Relationship{
        id: "rel-owns-#{System.unique_integer([:positive])}",
        from_id: "person-owner-1",
        to_id: "company-target-1",
        type: :owns,
        attributes: %{percentage: 75.5},
        metadata: %{verified: true},
        created_at: now,
        updated_at: now
      }

      result = KuzuSync.sync_relationship(rel)
      assert result == :ok or match?({:error, _}, result)
    end

    test "does not crash for relationship with empty attributes" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      rel = %Relationship{
        id: "rel-empty-#{System.unique_integer([:positive])}",
        from_id: "person-a-1",
        to_id: "person-b-1",
        type: :related_to,
        attributes: %{},
        metadata: %{},
        created_at: now,
        updated_at: now
      }

      result = KuzuSync.sync_relationship(rel)
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "sync_all/0" do
    test "returns ok tuple with stats map" do
      assert {:ok, stats} = KuzuSync.sync_all()
      assert is_map(stats)
      assert Map.has_key?(stats, :entities)
      assert Map.has_key?(stats, :relationships)
      assert is_integer(stats.entities)
      assert is_integer(stats.relationships)
    end
  end

  describe "get_status/0" do
    test "returns status map with expected keys" do
      assert {:ok, status} = KuzuSync.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :schema_initialized)
      assert Map.has_key?(status, :entities_synced)
      assert Map.has_key?(status, :relationships_synced)
      assert Map.has_key?(status, :error_count)
      assert Map.has_key?(status, :last_sync)
      assert Map.has_key?(status, :db_path)
    end

    test "available field is a boolean" do
      assert {:ok, status} = KuzuSync.get_status()
      assert is_boolean(status.available)
    end

    test "reports zero counters on fresh start" do
      assert {:ok, status} = KuzuSync.get_status()
      assert status.entities_synced == 0
      assert status.relationships_synced == 0
      assert status.error_count == 0
      assert status.last_sync == nil
    end

    test "includes configured db_path", %{db_path: db_path} do
      assert {:ok, status} = KuzuSync.get_status()
      assert status.db_path == db_path
    end
  end

  describe "graceful degradation without GenServer running" do
    test "sync_entity/1 returns :ok when process is not running" do
      stop_supervised!(KuzuSync)

      entity = build_test_entity()
      assert :ok = KuzuSync.sync_entity(entity)
    end

    test "sync_relationship/1 returns :ok when process is not running" do
      stop_supervised!(KuzuSync)

      rel = build_test_relationship()
      assert :ok = KuzuSync.sync_relationship(rel)
    end

    test "sync_all/0 returns error tuple when process is not running" do
      stop_supervised!(KuzuSync)

      assert {:error, :not_running} = KuzuSync.sync_all()
    end

    test "get_status/0 returns not_running status when process is not running" do
      stop_supervised!(KuzuSync)

      assert {:ok, %{status: :not_running}} = KuzuSync.get_status()
    end
  end
end
