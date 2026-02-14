defmodule AppAiDrift.Enterprise.DeterministicUtilsTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Enterprise.DeterministicUtils

  describe "canonical_json_encode/1" do
    test "sorts keys deterministically" do
      input = %{"z" => 1, "a" => 2, "m" => 3}
      result = DeterministicUtils.canonical_json_encode(input)

      # Keys should be sorted alphabetically
      expected = ~s({"a":2,"m":3,"z":1})
      assert result == expected
    end

    test "nested maps are sorted recursively" do
      input = %{
        "outer" => %{"z" => 1, "a" => 2},
        "inner" => %{"y" => 3, "b" => 4}
      }

      result = DeterministicUtils.canonical_json_encode(input)

      # Parse back to verify structure
      {:ok, parsed} = Jason.decode(result)
      keys = Map.keys(parsed)

      # Top level keys should be sorted
      assert keys == ["inner", "outer"]
    end

    test "lists maintain order" do
      input = %{"items" => [3, 1, 2]}
      result = DeterministicUtils.canonical_json_encode(input)

      {:ok, parsed} = Jason.decode(result)
      assert parsed["items"] == [3, 1, 2]
    end

    test "produces identical output for same input" do
      input = %{"b" => 2, "a" => 1, "c" => %{"z" => 9, "y" => 8}}

      result1 = DeterministicUtils.canonical_json_encode(input)
      result2 = DeterministicUtils.canonical_json_encode(input)

      assert result1 == result2
    end

    test "handles special characters consistently" do
      input = %{
        "key with spaces" => "value",
        "key/with/slashes" => "another",
        "key_with_underscores" => "third"
      }

      result = DeterministicUtils.canonical_json_encode(input)
      assert is_binary(result)

      # Should be valid JSON
      assert {:ok, _} = Jason.decode(result)
    end
  end

  describe "normalize_snapshot/1" do
    test "removes Ecto metadata fields" do
      input = %{
        id: 123,
        name: "test",
        __meta__: %{source: "table"},
        __struct__: SomeStruct
      }

      result = DeterministicUtils.normalize_snapshot(input)

      refute Map.has_key?(result, :__meta__)
      refute Map.has_key?(result, :__struct__)
      refute Map.has_key?(result, "__meta__")
      refute Map.has_key?(result, "__struct__")
    end

    test "converts atom keys to strings" do
      input = %{atom_key: "value", another_atom: 123}
      result = DeterministicUtils.normalize_snapshot(input)

      assert Map.has_key?(result, "atom_key")
      assert Map.has_key?(result, "another_atom")
    end

    test "sorts keys alphabetically" do
      input = %{z: 1, a: 2, m: 3}
      result = DeterministicUtils.normalize_snapshot(input)

      keys = Map.keys(result)
      assert keys == Enum.sort(keys)
    end

    test "normalizes DateTime to ISO8601 strings" do
      dt = ~U[2024-01-15 14:30:00Z]
      input = %{timestamp: dt}

      result = DeterministicUtils.normalize_snapshot(input)

      assert result["timestamp"] == "2024-01-15T14:30:00Z"
    end

    test "handles nested maps recursively" do
      input = %{
        outer: %{z: 1, a: 2},
        inner: %{y: 3, b: 4}
      }

      result = DeterministicUtils.normalize_snapshot(input)

      assert is_map(result["outer"])
      assert is_map(result["inner"])
      assert Map.has_key?(result["outer"], "a")
      assert Map.has_key?(result["outer"], "z")
    end

    test "handles lists of values" do
      input = %{items: [1, 2, 3]}
      result = DeterministicUtils.normalize_snapshot(input)

      assert result["items"] == [1, 2, 3]
    end

    test "converts atom values to strings" do
      input = %{status: :active, type: :inference}
      result = DeterministicUtils.normalize_snapshot(input)

      assert result["status"] == "active"
      assert result["type"] == "inference"
    end
  end

  describe "canonical_order/1" do
    test "sorts by timestamp as primary key" do
      records = [
        %{timestamp: ~U[2024-01-03 00:00:00Z], id: 1, tenant_id: "a", system_id: "x"},
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 2, tenant_id: "b", system_id: "y"},
        %{timestamp: ~U[2024-01-02 00:00:00Z], id: 3, tenant_id: "c", system_id: "z"}
      ]

      result = DeterministicUtils.canonical_order(records)

      timestamps = Enum.map(result, & &1.timestamp)

      assert timestamps == [
               ~U[2024-01-01 00:00:00Z],
               ~U[2024-01-02 00:00:00Z],
               ~U[2024-01-03 00:00:00Z]
             ]
    end

    test "uses id as secondary key when timestamps match" do
      records = [
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 3, tenant_id: "a", system_id: "x"},
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 1, tenant_id: "b", system_id: "y"},
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 2, tenant_id: "c", system_id: "z"}
      ]

      result = DeterministicUtils.canonical_order(records)

      ids = Enum.map(result, & &1.id)
      assert ids == [1, 2, 3]
    end

    test "uses tenant_id as tertiary key when timestamp and id match" do
      records = [
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 1, tenant_id: "c", system_id: "x"},
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 1, tenant_id: "a", system_id: "y"},
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 1, tenant_id: "b", system_id: "z"}
      ]

      result = DeterministicUtils.canonical_order(records)

      tenant_ids = Enum.map(result, & &1.tenant_id)
      assert tenant_ids == ["a", "b", "c"]
    end

    test "uses system_id as quaternary key" do
      records = [
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 1, tenant_id: "a", system_id: "z"},
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 1, tenant_id: "a", system_id: "x"},
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 1, tenant_id: "a", system_id: "y"}
      ]

      result = DeterministicUtils.canonical_order(records)

      system_ids = Enum.map(result, & &1.system_id)
      assert system_ids == ["x", "y", "z"]
    end

    test "empty list returns empty list" do
      assert DeterministicUtils.canonical_order([]) == []
    end

    test "single element list returns unchanged" do
      record = %{timestamp: ~U[2024-01-01 00:00:00Z], id: 1, tenant_id: "a", system_id: "x"}
      assert DeterministicUtils.canonical_order([record]) == [record]
    end

    test "produces deterministic output for same input" do
      records = [
        %{timestamp: ~U[2024-01-02 00:00:00Z], id: 2, tenant_id: "b", system_id: "y"},
        %{timestamp: ~U[2024-01-01 00:00:00Z], id: 1, tenant_id: "a", system_id: "x"}
      ]

      result1 = DeterministicUtils.canonical_order(records)
      result2 = DeterministicUtils.canonical_order(records)

      assert result1 == result2
    end
  end

  describe "normalize_timestamp/1" do
    test "converts DateTime to ISO8601 string" do
      dt = ~U[2024-01-15 14:30:00Z]
      result = DeterministicUtils.normalize_timestamp(dt)

      assert result == "2024-01-15T14:30:00Z"
    end

    test "preserves ISO8601 string as-is" do
      iso_string = "2024-01-15T14:30:00Z"
      result = DeterministicUtils.normalize_timestamp(iso_string)

      assert result == iso_string
    end

    test "preserves microseconds when present" do
      {:ok, dt} = DateTime.from_naive(~N[2024-01-15 14:30:00.123456], "Etc/UTC")
      result = DeterministicUtils.normalize_timestamp(dt)

      assert result == "2024-01-15T14:30:00.123456Z"
    end
  end

  describe "deterministic hash generation" do
    test "SHA-512 produces 128-character hex string" do
      input = "test data"
      hash = :crypto.hash(:sha512, input) |> Base.encode16(case: :lower)

      assert String.length(hash) == 128
      assert hash =~ ~r/^[0-9a-f]+$/
    end

    test "same input produces same hash" do
      input = "deterministic test"

      hash1 = :crypto.hash(:sha512, input) |> Base.encode16(case: :lower)
      hash2 = :crypto.hash(:sha512, input) |> Base.encode16(case: :lower)

      assert hash1 == hash2
    end

    test "different inputs produce different hashes" do
      hash1 = :crypto.hash(:sha512, "input1") |> Base.encode16(case: :lower)
      hash2 = :crypto.hash(:sha512, "input2") |> Base.encode16(case: :lower)

      refute hash1 == hash2
    end
  end

  describe "integration: normalize + encode" do
    test "full pipeline produces deterministic JSON" do
      input = %{
        timestamp: ~U[2024-01-15 14:30:00Z],
        id: 123,
        tenant_id: "tenant-abc",
        status: :active,
        __meta__: %{source: "events"}
      }

      normalized = DeterministicUtils.normalize_snapshot(input)
      json1 = DeterministicUtils.canonical_json_encode(normalized)
      json2 = DeterministicUtils.canonical_json_encode(normalized)

      assert json1 == json2
      refute String.contains?(json1, "__meta__")
    end
  end
end
