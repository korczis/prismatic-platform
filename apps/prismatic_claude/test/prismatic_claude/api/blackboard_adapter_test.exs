defmodule PrismaticClaude.API.BlackboardAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.API.BlackboardAdapter

  @moduletag :api

  setup do
    on_exit(fn -> File.rm_rf("priv/replays") end)
    :ok
  end

  describe "put/4" do
    test "stores data to disk fallback" do
      result = BlackboardAdapter.put(:test_scope, "test_key", %{data: "value"})
      assert result == :ok
    end

    test "stores replay data" do
      result = BlackboardAdapter.put(:replay, "replay_123", %{messages: []})
      assert result == :ok
    end
  end

  describe "get/3" do
    test "retrieves stored data" do
      BlackboardAdapter.put(:test, "get_key", %{stored: "data"})
      result = BlackboardAdapter.get(:test, "get_key")
      assert is_map(result)
    end

    test "returns default when key not found" do
      result = BlackboardAdapter.get(:test, "nonexistent", :default)
      assert result == :default
    end
  end

  describe "exists?/2" do
    test "returns true when key exists" do
      BlackboardAdapter.put(:test, "exists_key", %{value: 1})
      assert BlackboardAdapter.exists?(:test, "exists_key") == true
    end

    test "returns false when key does not exist" do
      assert BlackboardAdapter.exists?(:test, "does_not_exist") == false
    end
  end
end
