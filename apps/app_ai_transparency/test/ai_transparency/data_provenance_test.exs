defmodule AppAiTransparency.DataProvenanceTest do
  use ExUnit.Case, async: true

  alias AppAiTransparency.DataProvenance

  setup do
    DataProvenance.init()
    :ok
  end

  defp unique_id(prefix \\ "prov") do
    "#{prefix}_#{System.unique_integer([:positive])}"
  end

  describe "track/1" do
    test "tracks valid provenance spec" do
      eid = unique_id()

      spec = %{
        entity_id: eid,
        source: :database,
        transformations: [
          %{type: :normalize, params: %{min: 0, max: 1}},
          %{type: :filter, params: %{threshold: 0.5}}
        ]
      }

      assert {:ok, record} = DataProvenance.track(spec)
      assert record.entity_id == eid
      assert record.source == :database
      assert length(record.transformations) == 2
      assert is_binary(record.id)
      assert %DateTime{} = record.tracked_at
    end

    test "tracks with default empty transformations" do
      eid = unique_id()
      spec = %{entity_id: eid, source: :api}
      assert {:ok, record} = DataProvenance.track(spec)
      assert record.transformations == []
    end

    test "tracks with metadata" do
      eid = unique_id()

      spec = %{
        entity_id: eid,
        source: :db,
        transformations: [],
        metadata: %{version: "1.0", team: "data"}
      }

      assert {:ok, record} = DataProvenance.track(spec)
      assert record.metadata == %{version: "1.0", team: "data"}
    end

    test "rejects spec without entity_id" do
      spec = %{source: :db, transformations: []}
      assert {:error, :missing_entity_id} = DataProvenance.track(spec)
    end

    test "rejects spec without source" do
      spec = %{entity_id: unique_id(), transformations: []}
      assert {:error, :missing_source} = DataProvenance.track(spec)
    end

    test "rejects non-string entity_id" do
      spec = %{entity_id: 123, source: :db, transformations: []}
      assert {:error, :invalid_entity_id} = DataProvenance.track(spec)
    end

    test "rejects non-list transformations" do
      spec = %{entity_id: unique_id(), source: :db, transformations: "not a list"}
      assert {:error, :invalid_transformations} = DataProvenance.track(spec)
    end

    test "overwrites existing record for same entity_id" do
      eid = unique_id()
      {:ok, _} = DataProvenance.track(%{entity_id: eid, source: :original})
      {:ok, updated} = DataProvenance.track(%{entity_id: eid, source: :updated_source})
      assert updated.source == :updated_source

      {:ok, fetched} = DataProvenance.get(eid)
      assert fetched.source == :updated_source
    end
  end

  describe "get/1" do
    test "retrieves existing record" do
      eid = unique_id()
      {:ok, _} = DataProvenance.track(%{entity_id: eid, source: :database})
      assert {:ok, record} = DataProvenance.get(eid)
      assert record.entity_id == eid
    end

    test "returns not_found for missing entity" do
      assert {:error, :not_found} = DataProvenance.get(unique_id("nonexistent"))
    end
  end

  describe "list/1" do
    test "lists tracked records by source filter" do
      eid1 = unique_id("listdb")
      eid2 = unique_id("listapi")
      unique_source = :"list_source_#{System.unique_integer([:positive])}"

      {:ok, _} = DataProvenance.track(%{entity_id: eid1, source: unique_source})
      {:ok, _} = DataProvenance.track(%{entity_id: eid2, source: :other_source})

      assert {:ok, filtered} = DataProvenance.list(source: unique_source)
      assert length(filtered) >= 1
      assert Enum.all?(filtered, fn r -> r.source == unique_source end)
    end

    test "filters by entity_id prefix" do
      prefix = "prefix_test_#{System.unique_integer([:positive])}"
      eid1 = "#{prefix}_a"
      eid2 = "other_#{System.unique_integer([:positive])}"

      {:ok, _} = DataProvenance.track(%{entity_id: eid1, source: :db})
      {:ok, _} = DataProvenance.track(%{entity_id: eid2, source: :api})

      assert {:ok, filtered} = DataProvenance.list(entity_id_prefix: prefix)
      assert length(filtered) >= 1
      assert Enum.all?(filtered, fn r -> String.starts_with?(r.entity_id, prefix) end)
    end
  end

  describe "lineage/1" do
    test "returns lineage chain for existing entity" do
      eid = unique_id()
      {:ok, _} = DataProvenance.track(%{entity_id: eid, source: :db, transformations: []})

      assert {:ok, chain} = DataProvenance.lineage(eid)
      assert is_list(chain)
      assert length(chain) >= 1
      assert hd(chain).entity_id == eid
    end

    test "returns not_found for missing entity" do
      assert {:error, :not_found} = DataProvenance.lineage(unique_id("nonexistent"))
    end
  end

  describe "validate/1" do
    test "accepts valid spec" do
      assert :ok = DataProvenance.validate(%{entity_id: "valid", source: :db})
    end

    test "rejects missing entity_id" do
      assert {:error, :missing_entity_id} = DataProvenance.validate(%{source: :db})
    end

    test "rejects missing source" do
      assert {:error, :missing_source} = DataProvenance.validate(%{entity_id: "e1"})
    end

    test "rejects non-string entity_id" do
      assert {:error, :invalid_entity_id} =
               DataProvenance.validate(%{entity_id: 123, source: :db})
    end

    test "rejects non-list transformations" do
      assert {:error, :invalid_transformations} =
               DataProvenance.validate(%{entity_id: "e1", source: :db, transformations: "bad"})
    end
  end
end
