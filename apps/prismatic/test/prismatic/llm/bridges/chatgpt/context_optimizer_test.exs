defmodule Prismatic.LLM.Bridges.ChatGPT.ContextOptimizerTest do
  @moduledoc """
  Test suite for ChatGPT ContextOptimizer module.
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.Bridges.ChatGPT.ContextOptimizer

  describe "count_tokens/1" do
    test "counts tokens for simple messages" do
      messages = [
        %{role: "user", content: "Hello, world!"}
      ]

      {:ok, count} = ContextOptimizer.count_tokens(messages)

      assert is_integer(count)
      assert count > 0
    end

    test "counts tokens for multiple messages" do
      messages = [
        %{role: "system", content: "You are a helpful assistant."},
        %{role: "user", content: "Hello!"},
        %{role: "assistant", content: "Hi there! How can I help you today?"},
        %{role: "user", content: "Tell me about Elixir."}
      ]

      {:ok, count} = ContextOptimizer.count_tokens(messages)

      assert is_integer(count)
      assert count > 0
    end

    test "handles empty messages" do
      {:ok, count} = ContextOptimizer.count_tokens([])

      assert count == 0
    end

    test "handles messages with string keys" do
      messages = [
        %{"role" => "user", "content" => "Hello!"}
      ]

      {:ok, count} = ContextOptimizer.count_tokens(messages)

      assert is_integer(count)
      assert count > 0
    end
  end

  describe "count_text_tokens/1" do
    test "counts tokens for text" do
      count = ContextOptimizer.count_text_tokens("Hello, world!")

      assert is_integer(count)
      assert count > 0
    end

    test "counts tokens for longer text" do
      text = String.duplicate("This is a test sentence. ", 100)
      count = ContextOptimizer.count_text_tokens(text)

      assert is_integer(count)
      assert count > 100
    end

    test "returns 0 for empty text" do
      assert ContextOptimizer.count_text_tokens("") == 0
    end

    test "returns 0 for nil" do
      assert ContextOptimizer.count_text_tokens(nil) == 0
    end
  end

  describe "get_model_limits/1" do
    test "returns limits for gpt-4o" do
      limits = ContextOptimizer.get_model_limits("gpt-4o")

      assert limits.context == 128_000
      assert limits.output == 16_384
    end

    test "returns limits for gpt-4o-mini" do
      limits = ContextOptimizer.get_model_limits("gpt-4o-mini")

      assert limits.context == 128_000
      assert limits.output == 16_384
    end

    test "returns limits for gpt-4" do
      limits = ContextOptimizer.get_model_limits("gpt-4")

      assert limits.context == 8_192
      assert limits.output == 8_192
    end

    test "returns limits for gpt-3.5-turbo" do
      limits = ContextOptimizer.get_model_limits("gpt-3.5-turbo")

      assert limits.context == 16_385
      assert limits.output == 4_096
    end

    test "returns default limits for unknown model" do
      limits = ContextOptimizer.get_model_limits("unknown-model")

      assert limits.context == 8_192
      assert limits.output == 4_096
    end
  end

  describe "fits?/2" do
    test "returns true for short messages" do
      messages = [
        %{role: "user", content: "Hello!"}
      ]

      {:ok, result} = ContextOptimizer.fits?(messages, model: "gpt-4o")

      assert result == true
    end

    test "returns false with overflow for very long messages" do
      # Create a message that exceeds the context window
      long_content = String.duplicate("word ", 200_000)

      messages = [
        %{role: "user", content: long_content}
      ]

      {:ok, result} = ContextOptimizer.fits?(messages, model: "gpt-4")

      assert {false, overflow} = result
      assert overflow > 0
    end

    test "considers max_tokens parameter" do
      messages = [
        %{role: "system", content: "You are a helpful assistant."},
        %{role: "user", content: "Hello!"}
      ]

      {:ok, result1} = ContextOptimizer.fits?(messages, model: "gpt-4o", max_tokens: 4096)
      {:ok, result2} = ContextOptimizer.fits?(messages, model: "gpt-4o", max_tokens: 100_000)

      # With low max_tokens, more room for prompt
      assert result1 == true
      # With high max_tokens, less room for prompt but should still fit
      assert result2 == true
    end
  end

  describe "optimize/2 with :sliding_window strategy" do
    test "returns original messages when they fit" do
      messages = [
        %{role: "system", content: "You are helpful."},
        %{role: "user", content: "Hello!"}
      ]

      {:ok, optimized} =
        ContextOptimizer.optimize(messages,
          model: "gpt-4o",
          strategy: :sliding_window
        )

      assert length(optimized) == 2
    end

    test "removes oldest messages when exceeding limit" do
      # Create many messages that together exceed a small model's context
      messages =
        for i <- 1..100 do
          %{role: "user", content: "Message #{i}: #{String.duplicate("test ", 100)}"}
        end

      {:ok, optimized} =
        ContextOptimizer.optimize(messages,
          model: "gpt-4",
          max_tokens: 4096,
          strategy: :sliding_window
        )

      # Should have fewer messages
      assert length(optimized) < 100
      # Should preserve recent messages
      last_optimized = List.last(optimized)
      last_original = List.last(messages)
      assert last_optimized.content == last_original.content
    end

    test "preserves system messages by default" do
      messages = [
        %{role: "system", content: "You are a helpful assistant."},
        %{role: "user", content: String.duplicate("test ", 5000)},
        %{role: "assistant", content: String.duplicate("response ", 5000)},
        %{role: "user", content: "Final question"}
      ]

      {:ok, optimized} =
        ContextOptimizer.optimize(messages,
          model: "gpt-4",
          max_tokens: 2000,
          strategy: :sliding_window
        )

      # System message should be preserved
      system_messages = Enum.filter(optimized, fn m -> m.role == "system" end)
      assert length(system_messages) == 1
    end

    test "respects min_recent_messages" do
      messages =
        for i <- 1..20 do
          %{role: "user", content: "Message #{i}: #{String.duplicate("test ", 500)}"}
        end

      {:ok, optimized} =
        ContextOptimizer.optimize(messages,
          model: "gpt-4",
          max_tokens: 4096,
          strategy: :sliding_window,
          min_recent_messages: 5
        )

      # Should keep at least 5 messages
      assert length(optimized) >= 5
    end
  end

  describe "optimize/2 with :truncate_middle strategy" do
    test "keeps first and last messages" do
      messages =
        for i <- 1..10 do
          %{role: "user", content: "Message #{i}: #{String.duplicate("test ", 200)}"}
        end

      {:ok, optimized} =
        ContextOptimizer.optimize(messages,
          model: "gpt-4",
          max_tokens: 4096,
          strategy: :truncate_middle
        )

      # Should have first and last messages
      first_opt = List.first(optimized)
      last_opt = List.last(optimized)

      assert first_opt.content =~ "Message 1"
      assert last_opt.content =~ "Message 10"
    end
  end

  describe "optimize/2 with :priority strategy" do
    test "keeps high priority messages" do
      messages = [
        %{role: "user", content: "Low priority", metadata: %{priority: 1}},
        %{role: "user", content: "High priority", metadata: %{priority: 10}},
        %{role: "user", content: "Medium priority", metadata: %{priority: 5}},
        %{role: "user", content: "Highest priority", metadata: %{priority: 100}}
      ]

      {:ok, optimized} =
        ContextOptimizer.optimize(messages,
          model: "gpt-4o",
          strategy: :priority
        )

      # All should fit, but high priority should be included
      contents = Enum.map(optimized, & &1.content)
      assert "Highest priority" in contents
      assert "High priority" in contents
    end
  end

  describe "optimize/2 with :summarize strategy" do
    test "returns error requiring API call" do
      messages = [
        %{role: "user", content: String.duplicate("test ", 10_000)}
      ]

      result =
        ContextOptimizer.optimize(messages,
          model: "gpt-4",
          strategy: :summarize
        )

      assert {:error, :summarize_requires_api_call} = result
    end
  end

  describe "calculate_budget/2" do
    test "calculates correct budget" do
      messages = [
        %{role: "system", content: "You are helpful."},
        %{role: "user", content: "Hello!"}
      ]

      budget = ContextOptimizer.calculate_budget(messages, model: "gpt-4o")

      assert budget.model == "gpt-4o"
      assert is_integer(budget.current_prompt_tokens)
      assert budget.current_prompt_tokens > 0
      assert budget.total_context == 128_000
      assert budget.completion_tokens == 16_384
      assert budget.available_prompt_tokens == 128_000 - 16_384
      assert budget.fits == true
    end

    test "calculates budget with custom desired_output" do
      messages = [
        %{role: "user", content: "Hello!"}
      ]

      budget =
        ContextOptimizer.calculate_budget(messages,
          model: "gpt-4o",
          desired_output: 1000
        )

      assert budget.completion_tokens == 1000
      assert budget.available_prompt_tokens == 128_000 - 1000
    end

    test "reports correct utilization" do
      messages = [
        %{role: "user", content: "Hello!"}
      ]

      budget = ContextOptimizer.calculate_budget(messages, model: "gpt-4o")

      assert is_float(budget.prompt_utilization)
      assert budget.prompt_utilization > 0
      assert budget.prompt_utilization < 1
    end
  end

  describe "truncate_message/2" do
    test "returns message unchanged if under limit" do
      message = %{role: "user", content: "Hello!"}

      truncated = ContextOptimizer.truncate_message(message, 1000)

      assert truncated.content == "Hello!"
    end

    test "truncates long content" do
      long_content = String.duplicate("word ", 1000)
      message = %{role: "user", content: long_content}

      truncated = ContextOptimizer.truncate_message(message, 100)

      assert String.length(truncated.content) < String.length(long_content)
      assert String.ends_with?(truncated.content, "...")
    end

    test "preserves message role" do
      message = %{role: "assistant", content: String.duplicate("test ", 500)}

      truncated = ContextOptimizer.truncate_message(message, 50)

      assert truncated.role == "assistant"
    end

    test "handles string keys" do
      message = %{"role" => "user", "content" => String.duplicate("test ", 500)}

      truncated = ContextOptimizer.truncate_message(message, 50)

      assert Map.has_key?(truncated, "content")
      assert String.ends_with?(truncated["content"], "...")
    end
  end

  describe "edge cases" do
    test "handles empty message content" do
      messages = [
        %{role: "user", content: ""}
      ]

      {:ok, count} = ContextOptimizer.count_tokens(messages)
      assert is_integer(count)
    end

    test "handles messages with only system role" do
      messages = [
        %{role: "system", content: "You are a helpful assistant."}
      ]

      {:ok, optimized} =
        ContextOptimizer.optimize(messages,
          model: "gpt-4o",
          strategy: :sliding_window
        )

      assert length(optimized) == 1
    end

    test "handles mixed string and atom keys" do
      messages = [
        %{role: "user", content: "First"},
        %{"role" => "assistant", "content" => "Second"},
        %{role: "user", content: "Third"}
      ]

      {:ok, count} = ContextOptimizer.count_tokens(messages)
      assert is_integer(count)

      {:ok, optimized} = ContextOptimizer.optimize(messages, model: "gpt-4o")
      assert length(optimized) == 3
    end
  end
end
