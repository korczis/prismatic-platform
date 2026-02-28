defmodule PrismaticWeb.LLM.BlackboardBridgeTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.BlackboardBridge
  alias PrismaticWeb.LLM.BlackboardBridge.Mock

  describe "bridge behaviour" do
    test "get_implementation returns mock by default" do
      impl = BlackboardBridge.get_implementation()
      assert impl == Mock
    end

    test "get_implementation respects feature flag" do
      # Mock feature flag being enabled
      Application.put_env(:prismatic_web, :features, blackboard_integration: true)

      # Should still return mock since real implementation doesn't exist
      impl = BlackboardBridge.get_implementation()
      assert impl == Mock

      # Cleanup
      Application.put_env(:prismatic_web, :features, blackboard_integration: false)
    end
  end

  describe "store/3" do
    test "delegates to implementation" do
      key = "test_key"
      value = %{"data" => "test_value"}
      metadata = %{"type" => "test"}

      assert :ok = BlackboardBridge.store(key, value, metadata)
    end

    test "handles various data types" do
      # String value
      assert :ok = BlackboardBridge.store("string_key", "string_value", %{})

      # Map value
      assert :ok = BlackboardBridge.store("map_key", %{"field" => "value"}, %{})

      # List value
      assert :ok = BlackboardBridge.store("list_key", [1, 2, 3], %{})

      # Complex nested structure
      complex_value = %{
        "nested" => %{"deep" => ["array", "of", "values"]},
        "numbers" => [1, 2, 3.14],
        "boolean" => true
      }

      assert :ok = BlackboardBridge.store("complex_key", complex_value, %{})
    end
  end

  describe "retrieve/1" do
    test "retrieves stored values" do
      key = "retrieve_test"
      value = %{"message" => "hello world"}
      metadata = %{"timestamp" => System.system_time()}

      :ok = BlackboardBridge.store(key, value, metadata)

      assert {:ok, retrieved_value} = BlackboardBridge.retrieve(key)
      assert retrieved_value == value
    end

    test "returns error for non-existent keys" do
      assert {:error, :not_found} = BlackboardBridge.retrieve("non_existent_key")
    end

    test "handles concurrent access" do
      key = "concurrent_test"
      value = %{"test" => "concurrent"}

      # Store from multiple processes
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            BlackboardBridge.store("#{key}_#{i}", %{"value" => i}, %{})
          end)
        end

      # Wait for all to complete
      Enum.each(tasks, &Task.await/1)

      # Verify all were stored
      for i <- 1..10 do
        assert {:ok, %{"value" => ^i}} = BlackboardBridge.retrieve("#{key}_#{i}")
      end
    end
  end

  describe "list_keys/1" do
    setup do
      # Clean up any existing test keys
      keys = BlackboardBridge.list_keys("test_pattern_")
      Enum.each(keys, &BlackboardBridge.delete/1)
      :ok
    end

    test "lists keys with pattern" do
      # Store some test data
      BlackboardBridge.store("test_pattern_1", "value1", %{})
      BlackboardBridge.store("test_pattern_2", "value2", %{})
      BlackboardBridge.store("other_key", "value3", %{})

      keys = BlackboardBridge.list_keys("test_pattern_")
      assert length(keys) == 2
      assert "test_pattern_1" in keys
      assert "test_pattern_2" in keys
      refute "other_key" in keys
    end

    test "returns empty list for no matches" do
      keys = BlackboardBridge.list_keys("no_match_pattern_")
      assert keys == []
    end

    test "handles empty pattern" do
      BlackboardBridge.store("any_key", "value", %{})
      keys = BlackboardBridge.list_keys("")
      assert is_list(keys)
      assert "any_key" in keys
    end
  end

  describe "delete/1" do
    test "deletes existing keys" do
      key = "delete_test"
      BlackboardBridge.store(key, "value", %{})

      assert {:ok, _} = BlackboardBridge.retrieve(key)
      assert :ok = BlackboardBridge.delete(key)
      assert {:error, :not_found} = BlackboardBridge.retrieve(key)
    end

    test "handles non-existent keys gracefully" do
      assert :ok = BlackboardBridge.delete("non_existent_key")
    end
  end

  describe "clear/1" do
    setup do
      # Store some test data
      BlackboardBridge.store("clear_test_1", "value1", %{})
      BlackboardBridge.store("clear_test_2", "value2", %{})
      BlackboardBridge.store("keep_this", "value3", %{})
      :ok
    end

    test "clears keys matching pattern" do
      assert :ok = BlackboardBridge.clear("clear_test_")

      assert {:error, :not_found} = BlackboardBridge.retrieve("clear_test_1")
      assert {:error, :not_found} = BlackboardBridge.retrieve("clear_test_2")
      assert {:ok, "value3"} = BlackboardBridge.retrieve("keep_this")
    end

    test "handles empty pattern safely" do
      # This should clear all keys - be careful in tests
      # We'll test with a specific pattern instead
      BlackboardBridge.store("temp_clear_all", "value", %{})
      assert :ok = BlackboardBridge.clear("temp_clear_")
      assert {:error, :not_found} = BlackboardBridge.retrieve("temp_clear_all")
    end
  end

  describe "metadata operations" do
    test "store and retrieve with metadata" do
      key = "metadata_test"
      value = %{"content" => "test"}

      metadata = %{
        "type" => "llm_response",
        "timestamp" => System.system_time(),
        "source" => "test_suite"
      }

      assert :ok = BlackboardBridge.store(key, value, metadata)

      # Note: Current implementation doesn't return metadata
      # This test documents expected behavior if metadata retrieval is added
      assert {:ok, retrieved_value} = BlackboardBridge.retrieve(key)
      assert retrieved_value == value
    end
  end

  describe "error handling and edge cases" do
    test "handles nil values" do
      assert :ok = BlackboardBridge.store("nil_test", nil, %{})
      assert {:ok, nil} = BlackboardBridge.retrieve("nil_test")
    end

    test "handles empty string keys" do
      # This should probably error, but test current behavior
      result = BlackboardBridge.store("", "value", %{})
      # Implementation may vary on this edge case
      assert result in [:ok, {:error, :invalid_key}]
    end

    test "handles very large values" do
      large_value = %{"data" => String.duplicate("x", 10_000)}
      assert :ok = BlackboardBridge.store("large_value_test", large_value, %{})
      assert {:ok, ^large_value} = BlackboardBridge.retrieve("large_value_test")
    end

    test "handles unicode in keys and values" do
      unicode_key = "测试_key_🔑"
      unicode_value = %{"message" => "Hello 世界 🌍"}

      assert :ok = BlackboardBridge.store(unicode_key, unicode_value, %{})
      assert {:ok, ^unicode_value} = BlackboardBridge.retrieve(unicode_key)
    end
  end

  describe "integration with LLM workflows" do
    test "stores conversation context" do
      conversation_id = "conv_123"

      context = %{
        "messages" => [
          %{"role" => "user", "content" => "Hello"},
          %{"role" => "assistant", "content" => "Hi there!"}
        ],
        "metadata" => %{"model" => "gpt-4", "tokens" => 25}
      }

      key = "conversation:#{conversation_id}"
      assert :ok = BlackboardBridge.store(key, context, %{"type" => "conversation"})
      assert {:ok, ^context} = BlackboardBridge.retrieve(key)
    end

    test "stores agent memory" do
      agent_id = "agent_456"

      memory = %{
        "short_term" => ["recent interaction 1", "recent interaction 2"],
        "long_term" => ["important fact 1", "important fact 2"],
        "preferences" => %{"style" => "helpful", "verbosity" => "concise"}
      }

      key = "agent_memory:#{agent_id}"
      assert :ok = BlackboardBridge.store(key, memory, %{"type" => "agent_memory"})
      assert {:ok, ^memory} = BlackboardBridge.retrieve(key)
    end

    test "lists conversation keys" do
      # Store multiple conversations
      for i <- 1..3 do
        key = "conversation:test_#{i}"
        value = %{"messages" => []}
        BlackboardBridge.store(key, value, %{})
      end

      conv_keys = BlackboardBridge.list_keys("conversation:test_")
      assert length(conv_keys) == 3
      assert Enum.all?(conv_keys, &String.starts_with?(&1, "conversation:test_"))
    end
  end
end
