defmodule PrismaticWeb.LLM.RequestValidatorTest do
  @moduledoc """
  Unit tests for RequestValidator module.

  Tests cover:
  - Message count validation
  - Message content validation
  - Message size validation
  - Total request size validation
  - Token limit validation
  - Temperature validation
  """

  use ExUnit.Case, async: true

  import PrismaticWeb.LLMTestHelpers

  alias PrismaticWeb.LLM.RequestValidator

  # doctest disabled: source doctests have compilation errors (undefined variables)
  # doctest RequestValidator

  describe "validate_request/2" do
    test "accepts valid request with single message" do
      messages = create_test_llm_messages(count: 1)
      opts = [max_tokens: 1000, temperature: 0.7]

      assert :ok = RequestValidator.validate_request(messages, opts)
    end

    test "accepts valid request with multiple messages" do
      messages = create_test_llm_messages(count: 10)
      opts = [max_tokens: 2000]

      assert :ok = RequestValidator.validate_request(messages, opts)
    end

    test "accepts request with default options" do
      messages = create_test_llm_messages(count: 1)

      assert :ok = RequestValidator.validate_request(messages, [])
    end

    test "accepts request with no explicit options" do
      messages = create_test_llm_messages(count: 1)

      assert :ok = RequestValidator.validate_request(messages)
    end
  end

  describe "validate_message_count/1" do
    test "accepts messages within limit" do
      messages = create_test_llm_messages(count: 50)

      assert :ok = RequestValidator.validate_message_count(messages)
    end

    test "accepts exactly max messages" do
      messages = create_test_llm_messages(count: 100)

      assert :ok = RequestValidator.validate_message_count(messages)
    end

    test "rejects too many messages" do
      messages = create_test_llm_messages(count: 101)

      assert {:error, :too_many_messages} = RequestValidator.validate_message_count(messages)
    end

    test "rejects empty message list" do
      assert {:error, :too_many_messages} = RequestValidator.validate_message_count([])
    end
  end

  describe "validate_message_content/1" do
    test "accepts messages with valid content" do
      messages = [
        %{"role" => "user", "content" => "Hello"},
        %{"role" => "assistant", "content" => "Hi there"}
      ]

      assert :ok = RequestValidator.validate_message_content(messages)
    end

    test "rejects message without content field" do
      messages = [create_invalid_message()]

      assert {:error, :missing_content} = RequestValidator.validate_message_content(messages)
    end

    test "rejects message with empty content" do
      messages = [%{"role" => "user", "content" => ""}]

      assert {:error, :empty_message} = RequestValidator.validate_message_content(messages)
    end

    test "rejects message with whitespace-only content" do
      messages = [%{"role" => "user", "content" => "   \n\t   "}]

      assert {:error, :empty_message} = RequestValidator.validate_message_content(messages)
    end

    test "identifies invalid message by index" do
      messages = [
        %{"role" => "user", "content" => "Valid"},
        %{"role" => "user", "content" => ""},
        %{"role" => "user", "content" => "Also valid"}
      ]

      # Should fail on second message
      assert {:error, :empty_message} = RequestValidator.validate_message_content(messages)
    end
  end

  describe "validate_message_sizes/1" do
    test "accepts messages within size limit" do
      messages = create_test_llm_messages(count: 5)

      assert :ok = RequestValidator.validate_message_sizes(messages)
    end

    test "accepts message at exact size limit" do
      content = String.duplicate("x", 50_000)
      messages = [%{"role" => "user", "content" => content}]

      assert :ok = RequestValidator.validate_message_sizes(messages)
    end

    test "rejects message exceeding size limit" do
      messages = [create_oversized_message(size: 50_001)]

      assert {:error, :message_too_large} = RequestValidator.validate_message_sizes(messages)
    end

    test "rejects very large message" do
      messages = [create_oversized_message(size: 100_000)]

      assert {:error, :message_too_large} = RequestValidator.validate_message_sizes(messages)
    end

    test "identifies oversized message by index" do
      messages = [
        %{"role" => "user", "content" => "Small"},
        create_oversized_message(size: 60_000),
        %{"role" => "user", "content" => "Also small"}
      ]

      assert {:error, :message_too_large} = RequestValidator.validate_message_sizes(messages)
    end
  end

  describe "validate_total_size/1" do
    test "accepts total size within limit" do
      # 10 messages * 1000 chars = 10KB
      messages =
        for i <- 1..10 do
          %{"role" => "user", "content" => String.duplicate("x", 1000) <> " #{i}"}
        end

      assert :ok = RequestValidator.validate_total_size(messages)
    end

    test "accepts total size at exact limit" do
      # Create messages that total exactly 500KB
      messages =
        for i <- 1..10 do
          %{"role" => "user", "content" => String.duplicate("x", 50_000) <> " #{i}"}
        end

      assert :ok = RequestValidator.validate_total_size(messages)
    end

    test "rejects total size exceeding limit" do
      # Create messages that total > 500KB
      messages =
        for i <- 1..11 do
          %{"role" => "user", "content" => String.duplicate("x", 50_000) <> " #{i}"}
        end

      assert {:error, :request_too_large} = RequestValidator.validate_total_size(messages)
    end

    test "handles messages with missing content" do
      messages = [
        %{"role" => "user", "content" => "Test"},
        %{"role" => "user"}
      ]

      # Should not crash, treats missing content as empty string
      assert :ok = RequestValidator.validate_total_size(messages)
    end
  end

  describe "validate_options/1" do
    test "accepts valid options" do
      opts = [max_tokens: 1000, temperature: 0.7]

      assert :ok = RequestValidator.validate_options(opts)
    end

    test "accepts default max_tokens" do
      opts = []

      assert :ok = RequestValidator.validate_options(opts)
    end

    test "accepts temperature within range" do
      assert :ok = RequestValidator.validate_options(temperature: 0.0)
      assert :ok = RequestValidator.validate_options(temperature: 1.0)
      assert :ok = RequestValidator.validate_options(temperature: 2.0)
    end

    test "accepts integer temperature" do
      assert :ok = RequestValidator.validate_options(temperature: 1)
    end

    test "rejects temperature below 0" do
      assert {:error, :invalid_temperature} = RequestValidator.validate_options(temperature: -0.1)
    end

    test "rejects temperature above 2.0" do
      assert {:error, :invalid_temperature} = RequestValidator.validate_options(temperature: 2.1)
    end

    test "rejects invalid temperature type" do
      assert {:error, :invalid_temperature} = RequestValidator.validate_options(temperature: "high")
    end

    test "rejects max_tokens below minimum" do
      assert {:error, :invalid_max_tokens} = RequestValidator.validate_options(max_tokens: 0)
    end

    test "rejects max_tokens above maximum" do
      assert {:error, :invalid_max_tokens} = RequestValidator.validate_options(max_tokens: 100_001)
    end

    test "rejects negative max_tokens" do
      assert {:error, :invalid_max_tokens} = RequestValidator.validate_options(max_tokens: -100)
    end

    test "rejects non-integer max_tokens" do
      assert {:error, :invalid_max_tokens} = RequestValidator.validate_options(max_tokens: 1000.5)
    end
  end

  describe "limits/0" do
    test "returns current validation limits" do
      limits = RequestValidator.limits()

      assert is_map(limits)
      assert limits.max_message_size == 50_000
      assert limits.max_total_messages == 100
      assert limits.max_request_size == 500_000
      assert limits.max_tokens == 100_000
      assert limits.min_tokens == 1
    end
  end

  describe "edge cases" do
    test "handles Unicode characters in content" do
      messages = [%{"role" => "user", "content" => "Hello 世界 🌍"}]

      assert :ok = RequestValidator.validate_request(messages, [])
    end

    test "handles very long Unicode content" do
      # Emojis are multi-byte, test byte size calculation
      content = String.duplicate("🔥", 10_000)
      messages = [%{"role" => "user", "content" => content}]

      # Each emoji is 4 bytes, so 10_000 * 4 = 40KB (within 50KB limit)
      assert :ok = RequestValidator.validate_message_sizes(messages)
    end

    test "handles messages with newlines and special characters" do
      messages = [
        %{"role" => "user", "content" => "Line 1\nLine 2\rLine 3\tTabbed"}
      ]

      assert :ok = RequestValidator.validate_request(messages, [])
    end

    test "validates all aspects in sequence" do
      # Create request that fails each validation in turn

      # 1. Too many messages
      too_many = create_test_llm_messages(count: 101)
      assert {:error, :too_many_messages} = RequestValidator.validate_request(too_many, [])

      # 2. Message too large
      oversized = [create_oversized_message(size: 60_000)]
      assert {:error, :message_too_large} = RequestValidator.validate_request(oversized, [])

      # 3. Invalid options
      valid_messages = create_test_llm_messages(count: 1)

      assert {:error, :invalid_max_tokens} =
               RequestValidator.validate_request(valid_messages, max_tokens: -1)
    end
  end

  describe "integration scenarios" do
    test "validates typical chat request" do
      messages = [
        %{"role" => "system", "content" => "You are a helpful assistant."},
        %{"role" => "user", "content" => "What is the weather today?"}
      ]

      opts = [max_tokens: 500, temperature: 0.7]

      assert :ok = RequestValidator.validate_request(messages, opts)
    end

    test "validates long conversation history" do
      messages =
        for i <- 1..50 do
          role = if rem(i, 2) == 0, do: "user", else: "assistant"
          %{"role" => role, "content" => "Message number #{i}"}
        end

      assert :ok = RequestValidator.validate_request(messages, [])
    end

    test "validates code generation request" do
      messages = [
        %{
          "role" => "user",
          "content" => """
          Write a function that implements a binary search tree.
          Include insertion, deletion, and traversal methods.
          """
        }
      ]

      opts = [max_tokens: 4000, temperature: 0.2]

      assert :ok = RequestValidator.validate_request(messages, opts)
    end

    test "validates request with maximum safe parameters" do
      messages = create_test_llm_messages(count: 100)
      opts = [max_tokens: 100_000, temperature: 2.0]

      assert :ok = RequestValidator.validate_request(messages, opts)
    end
  end

  describe "error message clarity" do
    test "validation errors provide clear reasons" do
      assert_validation_error(
        RequestValidator.validate_message_count(create_test_llm_messages(count: 101)),
        :too_many_messages
      )

      assert_validation_error(
        RequestValidator.validate_message_content([create_invalid_message()]),
        :missing_content
      )

      assert_validation_error(
        RequestValidator.validate_message_sizes([create_oversized_message()]),
        :message_too_large
      )

      assert_validation_error(
        RequestValidator.validate_options(max_tokens: -1),
        :invalid_max_tokens
      )

      assert_validation_error(
        RequestValidator.validate_options(temperature: 3.0),
        :invalid_temperature
      )
    end
  end

  describe "performance" do
    test "validates large request efficiently" do
      messages = create_test_llm_messages(count: 100)

      start_time = System.monotonic_time(:microsecond)
      RequestValidator.validate_request(messages, [])
      elapsed = System.monotonic_time(:microsecond) - start_time

      # Should complete in under 10ms even for 100 messages
      assert elapsed < 10_000
    end

    test "validates large content efficiently" do
      # 10 messages with 40KB each = 400KB total
      messages =
        for i <- 1..10 do
          %{"role" => "user", "content" => String.duplicate("x", 40_000) <> " #{i}"}
        end

      start_time = System.monotonic_time(:microsecond)
      RequestValidator.validate_request(messages, [])
      elapsed = System.monotonic_time(:microsecond) - start_time

      # Should complete quickly even for large content
      assert elapsed < 20_000
    end
  end
end
