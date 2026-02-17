defmodule PrismaticApi.Plugs.SerializerIntegrationTest do
  @moduledoc """
  Integration-level tests for the Serializer covering complex real-world scenarios.

  These tests verify that the serializer handles the kinds of data structures
  that actually flow through the API dispatch pipeline, including nested
  structures, mixed types, and edge cases from real Prismatic modules.
  """
  use ExUnit.Case, async: true

  alias PrismaticApi.Plugs.Serializer

  describe "serialize/1 with deeply nested structures" do
    test "serializes 5-level nested maps" do
      data = %{
        level1: %{
          level2: %{
            level3: %{
              level4: %{
                level5: "deep_value"
              }
            }
          }
        }
      }

      result = Serializer.serialize(data)

      assert result["level1"]["level2"]["level3"]["level4"]["level5"] == "deep_value"
    end

    test "serializes mixed nested structures (maps within lists within maps)" do
      data = %{
        items: [
          %{id: 1, tags: [:alpha, :beta], metadata: %{source: :api}},
          %{id: 2, tags: [:gamma], metadata: %{source: :web}}
        ],
        count: 2
      }

      result = Serializer.serialize(data)

      assert is_list(result["items"])
      assert length(result["items"]) == 2

      first = hd(result["items"])
      assert first["id"] == 1
      assert first["tags"] == ["alpha", "beta"]
      assert first["metadata"]["source"] == "api"
    end

    test "serializes keyword lists nested inside maps" do
      data = %{
        config: [timeout: 5000, retries: 3, adapter: :ets],
        name: "test"
      }

      result = Serializer.serialize(data)
      assert result["name"] == "test"

      # Keyword list should become a map
      config = result["config"]
      assert is_map(config)
      assert config["timeout"] == 5000
      assert config["retries"] == 3
      assert config["adapter"] == "ets"
    end
  end

  describe "serialize/1 with real-world API response patterns" do
    test "serializes {:ok, data} pattern from dispatch" do
      response = %{
        id: "disc_abc123",
        domain: "example.com",
        assets: [
          %{type: :dns, records: ["1.2.3.4", "5.6.7.8"]},
          %{type: :tls, certificate: %{issuer: "Let's Encrypt", valid_until: ~D[2027-01-01]}}
        ],
        status: :completed,
        started_at: ~U[2026-02-17 10:00:00Z],
        completed_at: ~U[2026-02-17 10:00:05Z]
      }

      result = Serializer.serialize(response)

      assert result["id"] == "disc_abc123"
      assert result["domain"] == "example.com"
      assert result["status"] == "completed"
      assert result["started_at"] == "2026-02-17T10:00:00Z"
      assert result["completed_at"] == "2026-02-17T10:00:05Z"

      assets = result["assets"]
      assert length(assets) == 2

      dns = hd(assets)
      assert dns["type"] == "dns"
      assert dns["records"] == ["1.2.3.4", "5.6.7.8"]

      tls = Enum.at(assets, 1)
      assert tls["type"] == "tls"
      assert tls["certificate"]["issuer"] == "Let's Encrypt"
      assert tls["certificate"]["valid_until"] == "2027-01-01"
    end

    test "serializes error response pattern" do
      error = %{
        error: :validation_failed,
        details: %{
          field: :domain,
          message: "Invalid domain format",
          received: "not-a-domain"
        },
        timestamp: ~U[2026-02-17 10:00:00Z]
      }

      result = Serializer.serialize(error)

      assert result["error"] == "validation_failed"
      assert result["details"]["field"] == "domain"
      assert result["details"]["message"] == "Invalid domain format"
    end

    test "serializes endpoint listing response" do
      endpoints = [
        %{
          app: "perimeter",
          action: "discover",
          method: :post,
          path: "/api/v1/perimeter/discover",
          module: PrismaticPerimeter,
          arity: 2
        },
        %{
          app: "storage",
          action: "get",
          method: :get,
          path: "/api/v1/storage/get",
          module: PrismaticStorage,
          arity: 1
        }
      ]

      result = Serializer.serialize(endpoints)

      assert is_list(result)
      assert length(result) == 2

      first = hd(result)
      assert first["app"] == "perimeter"
      assert first["method"] == "post"
      # Module atoms become strings
      assert is_binary(first["module"])
    end
  end

  describe "serialize/1 with edge cases" do
    test "handles empty map" do
      assert %{} == Serializer.serialize(%{})
    end

    test "handles empty list" do
      assert [] == Serializer.serialize([])
    end

    test "handles empty string" do
      assert "" == Serializer.serialize("")
    end

    test "handles map with integer keys" do
      data = %{1 => "one", 2 => "two"}
      result = Serializer.serialize(data)

      assert is_map(result)
      # Integer keys get inspected
      assert Map.values(result) |> Enum.sort() == ["one", "two"]
    end

    test "handles mixed atom and string keys" do
      data = %{"string_key" => "value2", atom_key: "value1"}
      result = Serializer.serialize(data)

      assert result["atom_key"] == "value1"
      assert result["string_key"] == "value2"
    end

    test "handles large integer" do
      big = 999_999_999_999_999_999
      assert big == Serializer.serialize(big)
    end

    test "handles negative numbers" do
      assert -42 == Serializer.serialize(-42)
      assert -3.14 == Serializer.serialize(-3.14)
    end

    test "handles unicode strings" do
      assert "Prismatic" == Serializer.serialize("Prismatic")
      assert "Lukas Rychnovsky" == Serializer.serialize("Lukas Rychnovsky")
    end

    test "handles MapSet by inspecting" do
      set = MapSet.new([1, 2, 3])
      result = Serializer.serialize(set)

      # MapSet is a struct, should be converted to map
      assert is_map(result)
    end

    test "handles Range" do
      range = 1..10
      result = Serializer.serialize(range)

      # Range is a struct, should be converted to map
      assert is_map(result)
    end

    test "handles nested tuples" do
      data = {:ok, {:nested, :tuple, [1, 2, 3]}}
      result = Serializer.serialize(data)

      assert is_list(result)
      assert length(result) == 2
      assert hd(result) == "ok"
    end

    test "handles list of tuples (non-keyword)" do
      # Non-keyword list of tuples (not all 2-tuples with atom keys)
      data = [{1, "a"}, {2, "b"}, {3, "c"}]
      result = Serializer.serialize(data)

      assert is_list(result)
      # Each tuple becomes a list
      assert hd(result) == [1, "a"]
    end
  end

  describe "serialize_result/1 comprehensive" do
    test "wraps integer in ok tuple" do
      assert {:ok, 42} = Serializer.serialize_result(42)
    end

    test "wraps boolean in ok tuple" do
      assert {:ok, true} = Serializer.serialize_result(true)
      assert {:ok, false} = Serializer.serialize_result(false)
    end

    test "wraps string in ok tuple" do
      assert {:ok, "hello"} = Serializer.serialize_result("hello")
    end

    test "serializes atom result" do
      assert {:ok, "running"} = Serializer.serialize_result(:running)
    end

    test "serializes complex {:ok, data} with nested serialization" do
      input =
        {:ok,
         %{
           items: [%{name: :alpha, status: :active}],
           count: 1,
           updated_at: ~U[2026-02-17 10:00:00Z]
         }}

      {:ok, result} = Serializer.serialize_result(input)

      assert result["count"] == 1
      assert result["updated_at"] == "2026-02-17T10:00:00Z"
      assert hd(result["items"])["name"] == "alpha"
      assert hd(result["items"])["status"] == "active"
    end

    test "handles {:error, complex_reason}" do
      {:error, reason} =
        Serializer.serialize_result({:error, %{code: :validation, field: :domain}})

      assert is_map(reason)
      assert reason["code"] == "validation"
    end

    test "handles nil result" do
      # nil is an atom, so serialize_result treats it as atom -> string "nil"
      assert {:ok, "nil"} = Serializer.serialize_result(nil)
    end

    test "handles tuple result (non ok/error)" do
      {:ok, result} = Serializer.serialize_result({:status, :ready, 42})
      assert is_list(result)
      assert result == ["status", "ready", 42]
    end
  end

  describe "JSON roundtrip safety" do
    test "all serialized values are JSON-encodable" do
      complex_data = %{
        string: "hello",
        integer: 42,
        float: 3.14,
        boolean: true,
        nil_val: nil,
        atom: :status,
        list: [1, :two, "three"],
        map: %{nested: %{deep: true}},
        datetime: DateTime.utc_now(),
        date: Date.utc_today(),
        keyword: [key: "value", another: 123],
        pid: self(),
        ref: make_ref(),
        tuple: {:a, :b},
        empty_map: %{},
        empty_list: []
      }

      serialized = Serializer.serialize(complex_data)

      # Must not raise when encoding to JSON
      assert {:ok, json} = Jason.encode(serialized)
      assert is_binary(json)

      # Must be decodable back
      assert {:ok, decoded} = Jason.decode(json)
      assert is_map(decoded)
    end

    test "deeply nested structure is JSON-safe" do
      data =
        Enum.reduce(1..10, "leaf", fn i, acc ->
          %{:"level_#{i}" => acc}
        end)

      serialized = Serializer.serialize(data)
      assert {:ok, _json} = Jason.encode(serialized)
    end
  end
end
