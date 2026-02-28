defmodule PrismaticPluginKit.Schemas.PluginResultTest do
  use ExUnit.Case, async: true

  alias PrismaticPluginKit.Schemas.PluginResult

  describe "new/1" do
    test "creates a new PluginResult with required fields" do
      result = PluginResult.new(action: :test, data: %{test: "data"})

      assert %PluginResult{} = result
      assert result.action == :test
      assert result.data == %{test: "data"}
      assert %DateTime{} = result.timestamp
      assert result.metadata == %{}
      assert result.plugin == nil
    end

    test "creates a PluginResult with all fields" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

      result =
        PluginResult.new(
          action: :search,
          data: [%{id: 1}],
          metadata: %{count: 1},
          plugin: %{name: :test_plugin, version: "1.0.0"},
          timestamp: timestamp
        )

      assert result.action == :search
      assert result.data == [%{id: 1}]
      assert result.metadata == %{count: 1}
      assert result.plugin == %{name: :test_plugin, version: "1.0.0"}
      assert result.timestamp == timestamp
    end
  end

  describe "valid?/1" do
    test "validates a proper PluginResult" do
      result = PluginResult.new(action: :test, data: %{})
      assert PluginResult.valid?(result)
    end

    test "rejects non-PluginResult structs" do
      refute PluginResult.valid?(%{action: :test, data: %{}})
      refute PluginResult.valid?("not a struct")
      refute PluginResult.valid?(nil)
    end

    test "rejects PluginResult with invalid fields" do
      # Invalid action (not an atom)
      invalid_result = %PluginResult{
        action: "string_action",
        data: %{},
        metadata: %{},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        plugin: nil
      }

      refute PluginResult.valid?(invalid_result)

      # Invalid metadata (not a map)
      invalid_result = %PluginResult{
        action: :test,
        data: %{},
        metadata: "not a map",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        plugin: nil
      }

      refute PluginResult.valid?(invalid_result)
    end
  end

  describe "to_map/1" do
    test "converts PluginResult to map" do
      result = PluginResult.new(action: :test, data: %{key: "value"})
      map = PluginResult.to_map(result)

      assert is_map(map)
      assert map.action == :test
      assert map.data == %{key: "value"}
      assert %DateTime{} = map.timestamp
      assert map.metadata == %{}
      assert map.plugin == nil
    end
  end

  describe "put_metadata/3" do
    test "adds single metadata key" do
      result = PluginResult.new(action: :test, data: %{})
      updated = PluginResult.put_metadata(result, :count, 5)

      assert updated.metadata == %{count: 5}
    end

    test "merges metadata map" do
      result = PluginResult.new(action: :test, data: %{})
      updated = PluginResult.put_metadata(result, %{count: 5, page: 1})

      assert updated.metadata == %{count: 5, page: 1}
    end

    test "overwrites existing metadata" do
      result =
        PluginResult.new(action: :test, data: %{})
        |> PluginResult.put_metadata(:count, 5)
        |> PluginResult.put_metadata(:count, 10)

      assert result.metadata == %{count: 10}
    end
  end

  describe "put_plugin/2" do
    test "sets plugin info from keyword list" do
      result = PluginResult.new(action: :test, data: %{})
      updated = PluginResult.put_plugin(result, name: :my_plugin, version: "1.0.0")

      assert updated.plugin == %{name: :my_plugin, version: "1.0.0"}
    end

    test "sets plugin info from map" do
      result = PluginResult.new(action: :test, data: %{})
      plugin_info = %{name: :my_plugin, version: "1.0.0", type: :source}
      updated = PluginResult.put_plugin(result, plugin_info)

      assert updated.plugin == plugin_info
    end
  end

  describe "count/1" do
    test "returns count for list data" do
      result = PluginResult.new(action: :test, data: [1, 2, 3])
      assert PluginResult.count(result) == 3
    end

    test "returns 1 for non-list data" do
      result = PluginResult.new(action: :test, data: %{key: "value"})
      assert PluginResult.count(result) == 1
    end

    test "returns 0 for empty list" do
      result = PluginResult.new(action: :test, data: [])
      assert PluginResult.count(result) == 0
    end

    test "returns 0 for nil data" do
      result = PluginResult.new(action: :test, data: nil)
      assert PluginResult.count(result) == 0
    end

    test "returns 0 for empty map" do
      result = PluginResult.new(action: :test, data: %{})
      assert PluginResult.count(result) == 0
    end
  end

  if Code.ensure_loaded?(Jason) do
    describe "Jason encoding" do
      test "encodes PluginResult to JSON" do
        result = PluginResult.new(action: :search, data: [%{id: 1, name: "test"}])
        json = Jason.encode!(result)

        assert is_binary(json)
        decoded = Jason.decode!(json, keys: :atoms)

        assert decoded.action == "search"
        assert decoded.data == [%{id: 1, name: "test"}]
        assert is_binary(decoded.timestamp)
        assert decoded.metadata == %{}
        assert decoded.plugin == nil
      end
    end
  end
end
