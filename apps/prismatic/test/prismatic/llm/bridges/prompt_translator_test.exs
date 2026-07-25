defmodule Prismatic.LLM.Bridges.PromptTranslatorTest do
  @moduledoc """
  Behavioral coverage for `Prismatic.LLM.Bridges.PromptTranslator`.

  Covers the real translation/transformation behavior of every public
  function with realistic Claude/GPT-shaped payloads, plus the
  malformed-input paths that the module's rescue clauses guard:

  - The prompt-pipeline functions (`translate_claude_to_gpt/1`,
    `translate_gpt_to_claude/2`, `translate/2`, `optimize/2`) are pure
    String/Regex pipelines over a guard-verified binary and, per the
    module's own `ZERO:BARE_RESCUE_OK` annotations, are not known to raise —
    so they are tested for correct transformation behavior only.
  - The map/list "bridge" functions (`mcp_to_openai_function/1`,
    `openai_function_to_mcp/1`, `mcp_tools_to_openai_functions/1`,
    `claude_response_to_openai/1`, `openai_response_to_claude/1`,
    `claude_conversation_to_openai/1`, `openai_conversation_to_claude/1`) use
    `Access` bracket syntax (`term["key"]`) internally, which raises
    `UndefinedFunctionError` for a struct without a `fetch/2` implementation,
    or `FunctionClauseError`/`ArgumentError` for a non-map/list/struct term
    (e.g. a bare string). Each is tested with both a realistic valid payload
    and a genuinely malformed one that exercises the typed rescue clause.
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.Bridges.PromptTranslator

  # ============================================================================
  # translate_claude_to_gpt/1
  # ============================================================================

  describe "translate_claude_to_gpt/1" do
    test "converts <thinking>/<artifact> blocks and Human/Assistant roles to GPT idioms" do
      claude_prompt = """
      Human: Please review this code.

      <thinking>
      Let me analyze this problem carefully.
      </thinking>

      <artifact type="code" language="elixir">
      defmodule Example do
        def hello, do: :world
      end
      </artifact>

      Assistant: Sure, I'll take a look.
      """

      assert {:ok, translated} = PromptTranslator.translate_claude_to_gpt(claude_prompt)

      assert translated =~ "step by step"
      assert translated =~ "Based on my analysis"
      assert translated =~ "```elixir"
      assert translated =~ "def hello, do: :world"
      assert translated =~ "User: Please review this code."
      assert translated =~ "Assistant: Sure, I'll take a look."
      refute translated =~ "<thinking>"
      refute translated =~ "<artifact"
    end

    test "passes plain prose through unchanged (aside from whitespace normalization)" do
      assert {:ok, "Just a plain question."} =
               PromptTranslator.translate_claude_to_gpt("Just a plain question.")
    end
  end

  # ============================================================================
  # translate_gpt_to_claude/2
  # ============================================================================

  describe "translate_gpt_to_claude/2" do
    test "converts User: role and (optionally) CoT/code-fences to Claude idioms" do
      gpt_prompt = """
      User: Let's think step by step:
      The problem is X, so the answer is Y.

      Here's the code:
      ```elixir
      defmodule Foo do
      end
      ```
      """

      assert {:ok, translated} =
               PromptTranslator.translate_gpt_to_claude(gpt_prompt,
                 use_thinking: true,
                 use_artifacts: true
               )

      assert translated =~ "Human:"
      assert translated =~ "<thinking>"
      assert translated =~ "</thinking>"
      assert translated =~ "The problem is X, so the answer is Y."
      assert translated =~ "<artifact type=\"code\" language=\"elixir\">"
      refute translated =~ "```elixir"
      refute translated =~ "User:"
    end

    test "without opts, leaves CoT text and code fences alone (only converts roles)" do
      assert {:ok, translated} =
               PromptTranslator.translate_gpt_to_claude("User: hello there")

      assert translated == "Human: hello there"
    end
  end

  # ============================================================================
  # translate/2
  # ============================================================================

  describe "translate/2" do
    test "auto-detects Claude format and routes to translate_claude_to_gpt/1" do
      assert {:ok, translated} =
               PromptTranslator.translate("<thinking>hmm</thinking>", target: :gpt)

      assert translated =~ "step by step"
    end

    test "auto-detects GPT format and routes to translate_gpt_to_claude/2" do
      assert {:ok, translated} =
               PromptTranslator.translate("User: hello", target: :claude)

      assert translated == "Human: hello"
    end

    test "passes through unchanged when source and target are the same format" do
      assert {:ok, "plain text"} =
               PromptTranslator.translate("plain text", source: :gpt, target: :gpt)
    end

    test "returns an error tuple for an unsupported source/target combination" do
      assert {:error, {:unsupported_conversion, :gpt, :weird}} =
               PromptTranslator.translate("User: hi", source: :gpt, target: :weird)
    end
  end

  # ============================================================================
  # detect_format/1
  # ============================================================================

  describe "detect_format/1" do
    test "detects :claude from <thinking>/<artifact>/Human: patterns" do
      assert PromptTranslator.detect_format("<thinking>reasoning</thinking>") == :claude
      assert PromptTranslator.detect_format("Human: hi there") == :claude
    end

    test "detects :gpt from CoT phrasing or User: role" do
      assert PromptTranslator.detect_format("Let's think step by step about this.") == :gpt
      assert PromptTranslator.detect_format("User: hello") == :gpt
    end

    test "returns :auto when neither pattern set matches" do
      assert PromptTranslator.detect_format("just a plain unrelated sentence") == :auto
    end
  end

  # ============================================================================
  # optimize/2
  # ============================================================================

  describe "optimize/2" do
    test "collapses excessive whitespace and simplifies <emphasis>/<important> tags" do
      prompt = "<emphasis>Important</emphasis>   note   with     spaces\n\n\n\nend"

      assert {:ok, optimized} = PromptTranslator.optimize(prompt)

      assert optimized =~ "**Important**"
      refute optimized =~ "<emphasis>"
      refute optimized =~ "   "
      assert optimized == String.trim(optimized)
    end

    test "prefixes short prompts for gpt-3.5 models" do
      assert {:ok, optimized} =
               PromptTranslator.optimize("Short prompt.", target: :gpt, model: "gpt-3.5-turbo")

      assert optimized =~ "Please provide a helpful, accurate response."
      assert optimized =~ "Short prompt."
    end

    test "leaves gpt-4-family prompts unchanged aside from whitespace" do
      assert {:ok, "A gpt-4o prompt."} =
               PromptTranslator.optimize("A gpt-4o prompt.", target: :gpt, model: "gpt-4o")
    end
  end

  # ============================================================================
  # mcp_to_openai_function/1
  # ============================================================================

  describe "mcp_to_openai_function/1" do
    test "converts a realistic MCP tool schema to an OpenAI function schema" do
      mcp_tool = %{
        "name" => "search_files",
        "description" => "Search for files",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{"pattern" => %{"type" => "string"}},
          "required" => ["pattern"]
        }
      }

      assert {:ok, function} = PromptTranslator.mcp_to_openai_function(mcp_tool)

      assert function["type"] == "function"
      assert function["function"]["name"] == "search_files"
      assert function["function"]["description"] == "Search for files"
      assert function["function"]["parameters"] == mcp_tool["inputSchema"]
    end

    test "defaults a missing description/inputSchema instead of crashing" do
      assert {:ok, function} = PromptTranslator.mcp_to_openai_function(%{"name" => "bare_tool"})

      assert function["function"]["description"] == ""
      assert function["function"]["parameters"] == %{"type" => "object", "properties" => %{}}
    end

    test "returns an error tuple for a struct without an Access implementation" do
      malformed = URI.parse("https://example.com")
      assert is_map(malformed)

      assert {:error, {:schema_conversion_error, message}} =
               PromptTranslator.mcp_to_openai_function(malformed)

      assert is_binary(message)
    end
  end

  # ============================================================================
  # openai_function_to_mcp/1
  # ============================================================================

  describe "openai_function_to_mcp/1" do
    test "converts a realistic OpenAI function schema to an MCP tool schema" do
      openai_function = %{
        "type" => "function",
        "function" => %{
          "name" => "search_files",
          "description" => "Search for files",
          "parameters" => %{"type" => "object", "properties" => %{}}
        }
      }

      assert {:ok, tool} = PromptTranslator.openai_function_to_mcp(openai_function)

      assert tool["name"] == "search_files"
      assert tool["description"] == "Search for files"
      assert tool["inputSchema"] == openai_function["function"]["parameters"]
    end

    test "accepts a bare function map (without the outer 'function' wrapper)" do
      bare_function = %{"name" => "bare", "parameters" => %{"type" => "object"}}

      assert {:ok, tool} = PromptTranslator.openai_function_to_mcp(bare_function)
      assert tool["name"] == "bare"
    end

    test "returns an error tuple when 'function' is a non-map term (FunctionClauseError)" do
      assert {:error, {:schema_conversion_error, message}} =
               PromptTranslator.openai_function_to_mcp(%{"function" => "not-a-map"})

      assert is_binary(message)
    end
  end

  # ============================================================================
  # mcp_tools_to_openai_functions/1
  # ============================================================================

  describe "mcp_tools_to_openai_functions/1" do
    test "converts a list of valid MCP tools" do
      tools = [
        %{"name" => "tool_a", "inputSchema" => %{"type" => "object"}},
        %{"name" => "tool_b", "inputSchema" => %{"type" => "object"}}
      ]

      assert {:ok, functions} = PromptTranslator.mcp_tools_to_openai_functions(tools)
      assert length(functions) == 2
      assert Enum.map(functions, & &1["function"]["name"]) == ["tool_a", "tool_b"]
    end

    test "returns aggregated conversion errors when any tool is malformed" do
      tools = [
        %{"name" => "tool_a", "inputSchema" => %{"type" => "object"}},
        URI.parse("https://example.com")
      ]

      assert {:error, {:conversion_errors, errors}} =
               PromptTranslator.mcp_tools_to_openai_functions(tools)

      assert length(errors) == 1
      assert match?([{:error, {:schema_conversion_error, _}}], errors)
    end
  end

  # ============================================================================
  # claude_response_to_openai/1
  # ============================================================================

  describe "claude_response_to_openai/1" do
    test "converts a realistic Claude response to OpenAI chat-completion shape" do
      claude_response = %{
        "model" => "claude-3-opus-20240229",
        "stop_reason" => "end_turn",
        "content" => [%{"type" => "text", "text" => "Hello there"}],
        "usage" => %{"input_tokens" => 10, "output_tokens" => 5}
      }

      assert {:ok, openai} = PromptTranslator.claude_response_to_openai(claude_response)

      assert openai["object"] == "chat.completion"
      assert openai["model"] == "claude-3-opus-20240229"
      assert [choice] = openai["choices"]
      assert choice["message"]["role"] == "assistant"
      assert choice["message"]["content"] == "Hello there"
      assert choice["finish_reason"] == "stop"
      assert openai["usage"]["prompt_tokens"] == 10
      assert openai["usage"]["completion_tokens"] == 5
      assert openai["usage"]["total_tokens"] == 15
    end

    test "maps tool_use stop_reason to tool_calls finish_reason" do
      claude_response = %{"content" => [], "stop_reason" => "tool_use"}

      assert {:ok, openai} = PromptTranslator.claude_response_to_openai(claude_response)
      assert [choice] = openai["choices"]
      assert choice["finish_reason"] == "tool_calls"
    end

    test "returns an error tuple for a struct without an Access implementation" do
      assert {:error, {:response_conversion_error, message}} =
               PromptTranslator.claude_response_to_openai(URI.parse("https://example.com"))

      assert is_binary(message)
    end
  end

  # ============================================================================
  # openai_response_to_claude/1
  # ============================================================================

  describe "openai_response_to_claude/1" do
    test "converts a realistic OpenAI response to Claude message shape" do
      openai_response = %{
        "model" => "gpt-4o",
        "choices" => [%{"message" => %{"content" => "Hi!"}, "finish_reason" => "stop"}],
        "usage" => %{"prompt_tokens" => 8, "completion_tokens" => 4}
      }

      assert {:ok, claude} = PromptTranslator.openai_response_to_claude(openai_response)

      assert claude["role"] == "assistant"
      assert claude["type"] == "message"
      assert [content] = claude["content"]
      assert content["type"] == "text"
      assert content["text"] == "Hi!"
      assert claude["stop_reason"] == "end_turn"
      assert claude["usage"]["input_tokens"] == 8
      assert claude["usage"]["output_tokens"] == 4
    end

    test "defaults to an empty choices list without crashing" do
      assert {:ok, claude} = PromptTranslator.openai_response_to_claude(%{})
      assert [content] = claude["content"]
      assert content["text"] == ""
    end

    test "returns an error tuple when a choice element is a non-map term (FunctionClauseError)" do
      assert {:error, {:response_conversion_error, message}} =
               PromptTranslator.openai_response_to_claude(%{"choices" => ["not-a-map"]})

      assert is_binary(message)
    end
  end

  # ============================================================================
  # claude_conversation_to_openai/1
  # ============================================================================

  describe "claude_conversation_to_openai/1" do
    test "converts human/Human/assistant roles to OpenAI's user/assistant roles" do
      messages = [
        %{"role" => "human", "content" => "Hi"},
        %{"role" => "Human", "content" => "Yo"},
        %{"role" => "assistant", "content" => "Hello!"}
      ]

      assert {:ok, converted} = PromptTranslator.claude_conversation_to_openai(messages)

      assert Enum.map(converted, & &1["role"]) == ["user", "user", "assistant"]
      assert Enum.map(converted, & &1["content"]) == ["Hi", "Yo", "Hello!"]
    end

    test "returns an error tuple when a message element is a non-map term" do
      assert {:error, {:conversation_conversion_error, message}} =
               PromptTranslator.claude_conversation_to_openai(["not-a-map"])

      assert is_binary(message)
    end
  end

  # ============================================================================
  # openai_conversation_to_claude/1
  # ============================================================================

  describe "openai_conversation_to_claude/1" do
    test "converts user/User/assistant roles to Claude's human/assistant roles" do
      messages = [
        %{"role" => "user", "content" => "Hi"},
        %{"role" => "User", "content" => "Yo"},
        %{"role" => "assistant", "content" => "Hello!"}
      ]

      assert {:ok, converted} = PromptTranslator.openai_conversation_to_claude(messages)

      assert Enum.map(converted, & &1["role"]) == ["human", "human", "assistant"]
      assert Enum.map(converted, & &1["content"]) == ["Hi", "Yo", "Hello!"]
    end

    test "returns an error tuple when a message element is a non-map term" do
      assert {:error, {:conversation_conversion_error, message}} =
               PromptTranslator.openai_conversation_to_claude(["not-a-map"])

      assert is_binary(message)
    end
  end
end
