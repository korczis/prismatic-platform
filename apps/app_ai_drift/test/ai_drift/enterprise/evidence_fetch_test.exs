defmodule AppAiDrift.Enterprise.EvidenceFetchTest do
  @moduledoc """
  Tests for evidence fetching logic using deterministic ordering.

  These tests verify the query construction and ordering logic
  without requiring database access.
  """
  use ExUnit.Case, async: true

  alias AppAiDrift.Enterprise.DeterministicUtils

  describe "deterministic ordering for evidence fetch" do
    test "canonical_order sorts by timestamp as primary key" do
      events = [
        %{timestamp: ~U[2024-01-15 12:00:00Z], id: 1, tenant_id: "t1", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 2, tenant_id: "t1", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 11:00:00Z], id: 3, tenant_id: "t1", system_id: "s1"}
      ]

      sorted = DeterministicUtils.canonical_order(events)

      timestamps = Enum.map(sorted, & &1.timestamp)

      assert timestamps == [
               ~U[2024-01-15 10:00:00Z],
               ~U[2024-01-15 11:00:00Z],
               ~U[2024-01-15 12:00:00Z]
             ]
    end

    test "canonical_order uses id as secondary key" do
      events = [
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 3, tenant_id: "t1", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 1, tenant_id: "t1", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 2, tenant_id: "t1", system_id: "s1"}
      ]

      sorted = DeterministicUtils.canonical_order(events)

      ids = Enum.map(sorted, & &1.id)
      assert ids == [1, 2, 3]
    end

    test "canonical_order uses tenant_id as tertiary key" do
      events = [
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 1, tenant_id: "c", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 1, tenant_id: "a", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 1, tenant_id: "b", system_id: "s1"}
      ]

      sorted = DeterministicUtils.canonical_order(events)

      tenant_ids = Enum.map(sorted, & &1.tenant_id)
      assert tenant_ids == ["a", "b", "c"]
    end

    test "canonical_order uses system_id as quaternary key" do
      events = [
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 1, tenant_id: "t1", system_id: "z"},
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 1, tenant_id: "t1", system_id: "a"},
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 1, tenant_id: "t1", system_id: "m"}
      ]

      sorted = DeterministicUtils.canonical_order(events)

      system_ids = Enum.map(sorted, & &1.system_id)
      assert system_ids == ["a", "m", "z"]
    end
  end

  describe "evidence normalization" do
    test "normalize_snapshot removes Ecto metadata" do
      event = %{
        id: 123,
        event_type: :inference,
        timestamp: ~U[2024-01-15 10:00:00Z],
        __meta__: %{source: "ai_drift_events"},
        __struct__: SomeModule
      }

      normalized = DeterministicUtils.normalize_snapshot(event)

      refute Map.has_key?(normalized, "__meta__")
      refute Map.has_key?(normalized, "__struct__")
      refute Map.has_key?(normalized, :__meta__)
      refute Map.has_key?(normalized, :__struct__)
    end

    test "normalize_snapshot converts timestamps to ISO8601" do
      event = %{
        id: 123,
        timestamp: ~U[2024-01-15 10:00:00Z]
      }

      normalized = DeterministicUtils.normalize_snapshot(event)

      assert normalized["timestamp"] == "2024-01-15T10:00:00Z"
    end

    test "normalize_snapshot converts atom keys to strings" do
      event = %{
        event_type: :inference,
        confidence: 0.85
      }

      normalized = DeterministicUtils.normalize_snapshot(event)

      assert Map.has_key?(normalized, "event_type")
      assert Map.has_key?(normalized, "confidence")
    end
  end

  describe "evidence hash determinism" do
    test "same evidence produces same hash" do
      event = %{
        "id" => 123,
        "event_type" => "inference",
        "timestamp" => "2024-01-15T10:00:00Z",
        "confidence" => 0.85
      }

      json1 = DeterministicUtils.canonical_json_encode(event)
      json2 = DeterministicUtils.canonical_json_encode(event)

      hash1 = :crypto.hash(:sha512, json1) |> Base.encode16(case: :lower)
      hash2 = :crypto.hash(:sha512, json2) |> Base.encode16(case: :lower)

      assert hash1 == hash2
      assert String.length(hash1) == 128
    end

    test "different evidence produces different hash" do
      event1 = %{"id" => 123, "timestamp" => "2024-01-15T10:00:00Z"}
      event2 = %{"id" => 456, "timestamp" => "2024-01-15T10:00:00Z"}

      json1 = DeterministicUtils.canonical_json_encode(event1)
      json2 = DeterministicUtils.canonical_json_encode(event2)

      hash1 = :crypto.hash(:sha512, json1) |> Base.encode16(case: :lower)
      hash2 = :crypto.hash(:sha512, json2) |> Base.encode16(case: :lower)

      refute hash1 == hash2
    end
  end

  describe "time range filtering simulation" do
    test "filters events within time range" do
      events = [
        %{timestamp: ~U[2024-01-15 09:00:00Z], id: 1, tenant_id: "t1", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 10:30:00Z], id: 2, tenant_id: "t1", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 11:00:00Z], id: 3, tenant_id: "t1", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 12:00:00Z], id: 4, tenant_id: "t1", system_id: "s1"}
      ]

      from_time = ~U[2024-01-15 10:00:00Z]
      to_time = ~U[2024-01-15 11:30:00Z]

      filtered =
        Enum.filter(events, fn e ->
          DateTime.compare(e.timestamp, from_time) in [:gt, :eq] and
            DateTime.compare(e.timestamp, to_time) == :lt
        end)

      assert length(filtered) == 2
      assert Enum.map(filtered, & &1.id) == [2, 3]
    end

    test "returns empty list when no events match time range" do
      events = [
        %{timestamp: ~U[2024-01-15 09:00:00Z], id: 1, tenant_id: "t1", system_id: "s1"}
      ]

      from_time = ~U[2024-01-20 00:00:00Z]
      to_time = ~U[2024-01-21 00:00:00Z]

      filtered =
        Enum.filter(events, fn e ->
          DateTime.compare(e.timestamp, from_time) in [:gt, :eq] and
            DateTime.compare(e.timestamp, to_time) == :lt
        end)

      assert filtered == []
    end
  end

  describe "tenant isolation simulation" do
    test "filters events by tenant_id" do
      events = [
        %{timestamp: ~U[2024-01-15 10:00:00Z], id: 1, tenant_id: "tenant-a", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 11:00:00Z], id: 2, tenant_id: "tenant-b", system_id: "s1"},
        %{timestamp: ~U[2024-01-15 12:00:00Z], id: 3, tenant_id: "tenant-a", system_id: "s1"}
      ]

      tenant_a_events = Enum.filter(events, &(&1.tenant_id == "tenant-a"))

      assert length(tenant_a_events) == 2
      assert Enum.all?(tenant_a_events, &(&1.tenant_id == "tenant-a"))
    end
  end
end
