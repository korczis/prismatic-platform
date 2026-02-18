defmodule PrismaticHydra.Change.DetectorTest do
  use ExUnit.Case

  alias PrismaticHydra.Change.Detector
  alias PrismaticHydra.Change.Fingerprint

  setup do
    # Clear fingerprints between tests
    Detector.clear()
    :ok
  end

  describe "detect/3" do
    test "classifies first-time data as :new" do
      {:ok, change} = Detector.detect("czech_ares", "12345678", %{name: "ACME"})

      assert change.classification == :new
      assert change.adapter_key == "czech_ares"
      assert change.entity_key == "12345678"
      assert change.previous_fingerprint == nil
      assert is_binary(change.current_fingerprint)
      assert %DateTime{} = change.detected_at
    end

    test "classifies unchanged data as :confirmed" do
      data = %{name: "ACME", status: "active"}

      {:ok, _} = Detector.detect("czech_ares", "12345678", data)
      {:ok, change} = Detector.detect("czech_ares", "12345678", data)

      assert change.classification == :confirmed
      assert change.previous_fingerprint == change.current_fingerprint
    end

    test "classifies changed data as :modified" do
      {:ok, _} = Detector.detect("czech_ares", "12345678", %{name: "ACME", status: "active"})
      {:ok, change} = Detector.detect("czech_ares", "12345678", %{name: "ACME", status: "inactive"})

      assert change.classification == :modified
      refute change.previous_fingerprint == change.current_fingerprint
    end

    test "tracks different adapters independently" do
      data = %{name: "ACME"}

      {:ok, c1} = Detector.detect("czech_ares", "entity1", data)
      {:ok, c2} = Detector.detect("global_shodan", "entity1", data)

      assert c1.classification == :new
      assert c2.classification == :new
    end

    test "tracks different entities independently" do
      data = %{name: "ACME"}

      {:ok, _} = Detector.detect("czech_ares", "entity1", data)
      {:ok, c2} = Detector.detect("czech_ares", "entity2", data)

      assert c2.classification == :new
    end
  end

  describe "record_error/3" do
    test "records error without updating fingerprint" do
      data = %{name: "ACME"}
      {:ok, _} = Detector.detect("czech_ares", "12345678", data)
      {:ok, change} = Detector.record_error("czech_ares", "12345678", %{reason: :timeout})

      assert change.classification == :error
      assert change.previous_fingerprint != nil
      assert change.current_fingerprint == nil
      assert change.metadata == %{reason: :timeout}
    end

    test "records error for unknown entity" do
      {:ok, change} = Detector.record_error("czech_ares", "unknown", %{reason: :not_found})

      assert change.classification == :error
      assert change.previous_fingerprint == nil
    end
  end

  describe "detect_batch/2" do
    test "processes multiple entities" do
      results = [
        {"entity1", %{name: "Company A"}},
        {"entity2", %{name: "Company B"}},
        {"entity3", %{name: "Company C"}}
      ]

      changes = Detector.detect_batch("czech_ares", results)

      assert length(changes) == 3
      assert Enum.all?(changes, fn c -> c.classification == :new end)
    end

    test "correctly classifies mixed changes" do
      # First pass - all new
      Detector.detect("czech_ares", "entity1", %{name: "A"})
      Detector.detect("czech_ares", "entity2", %{name: "B"})

      # Second pass - entity1 unchanged, entity2 modified, entity3 new
      results = [
        {"entity1", %{name: "A"}},
        {"entity2", %{name: "B_modified"}},
        {"entity3", %{name: "C"}}
      ]

      changes = Detector.detect_batch("czech_ares", results)
      classifications = Enum.map(changes, fn c -> c.classification end)

      assert :confirmed in classifications
      assert :modified in classifications
      assert :new in classifications
    end
  end

  describe "get_fingerprint/2" do
    test "returns stored fingerprint" do
      data = %{name: "ACME"}
      expected_fp = Fingerprint.generate(data)

      {:ok, _} = Detector.detect("czech_ares", "12345678", data)
      {:ok, fp} = Detector.get_fingerprint("czech_ares", "12345678")

      assert fp == expected_fp
    end

    test "returns error for unknown entity" do
      assert {:error, :not_found} = Detector.get_fingerprint("unknown", "unknown")
    end
  end

  describe "stats/0" do
    test "returns statistics" do
      Detector.detect("adapter1", "entity1", %{a: 1})
      Detector.detect("adapter2", "entity2", %{b: 2})

      stats = Detector.stats()

      assert stats.total_fingerprints == 2
      assert stats.table == :prismatic_hydra_fingerprints
      assert is_integer(stats.memory_bytes)
    end
  end

  describe "clear/0" do
    test "removes all fingerprints" do
      Detector.detect("adapter1", "entity1", %{a: 1})
      Detector.detect("adapter2", "entity2", %{b: 2})

      assert Detector.stats().total_fingerprints == 2

      Detector.clear()

      assert Detector.stats().total_fingerprints == 0
    end
  end
end
