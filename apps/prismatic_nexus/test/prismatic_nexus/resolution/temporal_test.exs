defmodule PrismaticNexus.Resolution.TemporalTest do
  use ExUnit.Case

  alias PrismaticNexus.Resolution.Temporal

  setup do
    Temporal.clear()
    :ok
  end

  describe "record_snapshot/4" do
    test "records a snapshot successfully" do
      state = %{
        canonical_name: "Test Corp",
        confidence: 0.9,
        attributes: %{status: "active"},
        identifiers: %{ico: "12345678"}
      }

      assert {:ok, snapshot} = Temporal.record_snapshot("entity_1", state, "resolution_new")
      assert snapshot.entity_id == "entity_1"
      assert snapshot.trigger_source == "resolution_new"
      assert %DateTime{} = snapshot.timestamp
      assert snapshot.entity_state == state
      assert is_list(snapshot.changes)
    end

    test "computes changes between snapshots" do
      state_v1 = %{
        canonical_name: "Test Corp",
        confidence: 0.8,
        attributes: %{status: "active"},
        identifiers: %{ico: "12345678"}
      }

      state_v2 = %{
        canonical_name: "Test Corp",
        confidence: 0.9,
        attributes: %{status: "inactive"},
        identifiers: %{ico: "12345678"}
      }

      {:ok, _snap1} = Temporal.record_snapshot("entity_2", state_v1, "initial")
      {:ok, snap2} = Temporal.record_snapshot("entity_2", state_v2, "update")

      assert length(snap2.changes) > 0
      changed_fields = Enum.map(snap2.changes, & &1.field)
      assert :status in changed_fields or :confidence in changed_fields
    end

    test "tracks confidence delta" do
      state_v1 = %{confidence: 0.8, attributes: %{}, identifiers: %{}}
      state_v2 = %{confidence: 0.95, attributes: %{}, identifiers: %{}}

      {:ok, _} = Temporal.record_snapshot("entity_3", state_v1, "init")
      {:ok, snap2} = Temporal.record_snapshot("entity_3", state_v2, "update")

      assert_in_delta snap2.confidence_delta, 0.15, 0.01
    end
  end

  describe "timeline/1" do
    test "returns empty list for unknown entity" do
      assert Temporal.timeline("nonexistent") == []
    end

    test "returns snapshots in reverse chronological order" do
      state1 = %{confidence: 0.5, attributes: %{}, identifiers: %{}}
      state2 = %{confidence: 0.7, attributes: %{}, identifiers: %{}}
      state3 = %{confidence: 0.9, attributes: %{}, identifiers: %{}}

      {:ok, _} = Temporal.record_snapshot("entity_4", state1, "v1")
      {:ok, _} = Temporal.record_snapshot("entity_4", state2, "v2")
      {:ok, _} = Temporal.record_snapshot("entity_4", state3, "v3")

      timeline = Temporal.timeline("entity_4")
      assert length(timeline) == 3
      # Most recent first
      assert List.first(timeline).trigger_source == "v3"
      assert List.last(timeline).trigger_source == "v1"
    end

    test "timelines are isolated per entity" do
      {:ok, _} = Temporal.record_snapshot("entity_a", %{confidence: 0.5, attributes: %{}, identifiers: %{}}, "a")
      {:ok, _} = Temporal.record_snapshot("entity_b", %{confidence: 0.6, attributes: %{}, identifiers: %{}}, "b")

      assert length(Temporal.timeline("entity_a")) == 1
      assert length(Temporal.timeline("entity_b")) == 1
    end
  end

  describe "latest_snapshot/1" do
    test "returns latest snapshot" do
      {:ok, _} = Temporal.record_snapshot("entity_5", %{confidence: 0.5, attributes: %{}, identifiers: %{}}, "v1")
      {:ok, _} = Temporal.record_snapshot("entity_5", %{confidence: 0.9, attributes: %{}, identifiers: %{}}, "v2")

      assert {:ok, snapshot} = Temporal.latest_snapshot("entity_5")
      assert snapshot.trigger_source == "v2"
    end

    test "returns error for unknown entity" do
      assert {:error, :no_history} = Temporal.latest_snapshot("nonexistent")
    end
  end

  describe "snapshots_between/3" do
    test "filters snapshots by time range" do
      past = DateTime.add(DateTime.utc_now(), -10, :second)

      {:ok, _} = Temporal.record_snapshot("entity_6", %{confidence: 0.5, attributes: %{}, identifiers: %{}}, "old")
      {:ok, _} = Temporal.record_snapshot("entity_6", %{confidence: 0.7, attributes: %{}, identifiers: %{}}, "recent")

      future = DateTime.add(DateTime.utc_now(), 10, :second)
      snapshots = Temporal.snapshots_between("entity_6", past, future)
      assert length(snapshots) == 2
    end
  end

  describe "stats/0" do
    test "returns statistics" do
      {:ok, _} = Temporal.record_snapshot("entity_7", %{confidence: 0.5, attributes: %{}, identifiers: %{}}, "test")

      stats = Temporal.stats()
      assert stats.total_snapshots >= 1
      assert stats.lifetime_snapshots >= 1
      assert is_integer(stats.memory_bytes)
      assert stats.max_per_entity == 100
    end
  end

  describe "clear/0" do
    test "removes all temporal data" do
      {:ok, _} = Temporal.record_snapshot("entity_8", %{confidence: 0.5, attributes: %{}, identifiers: %{}}, "test")
      assert length(Temporal.timeline("entity_8")) > 0

      Temporal.clear()
      assert Temporal.timeline("entity_8") == []
    end
  end
end
