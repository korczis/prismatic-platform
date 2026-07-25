defmodule Prismatic.LLM.Bridges.PromptTranslator do
  @moduledoc """
  Bidirectional prompt translation between Claude and ChatGPT/OpenAI formats.

  Handles conversion of:
  - Prompt structures and formatting
  - Tool/function schemas
  - Response formats
  - Conversation histories

  ## Claude-Specific Patterns

  - `<thinking>` blocks for chain-of-thought reasoning
  - `<artifact>` blocks for code and structured content
  - XML-based structure
  - Human/Assistant role naming

  ## GPT-Specific Patterns

  - "Let's think step by step" for chain-of-thought
  - Markdown code fences for code
  - JSON-based structure
  - User/Assistant role naming

  ## Usage

      alias Prismatic.LLM.Bridges.PromptTranslator

      # Convert Claude prompt to GPT
      {:ok, gpt_prompt} = PromptTranslator.translate_claude_to_gpt(claude_prompt)

      # Convert GPT prompt to Claude
      {:ok, claude_prompt} = PromptTranslator.translate_gpt_to_claude(gpt_prompt)

      # Optimize prompt for specific model
      {:ok, optimized} = PromptTranslator.optimize(prompt, target: :gpt, model: "gpt-4o")

  """

  require Logger

  # Pattern definitions for Claude format
  @claude_thinking_open ~r/<thinking>/i
  @claude_thinking_close ~r{</thinking>}i
  @claude_artifact_open ~r/<artifact[^>]*>/i
  # Note: claude_artifact_close reserved for future artifact detection
  # @claude_artifact_close ~r{</artifact>}i
  @claude_human_role ~r/^Human:\s*/mi
  @claude_assistant_role ~r/^Assistant:\s*/mi

  # Pattern definitions for GPT format
  @gpt_cot_pattern ~r/let's think (through this )?step by step/i
  @gpt_code_fence ~r/```(\w+)?\n([\s\S]*?)\n```/

  # Type definitions
  @type prompt :: String.t()
  @type format :: :claude | :gpt | :auto
  @type translation_opts :: [
          source: format(),
          target: format(),
          optimize: boolean(),
          preserve_structure: boolean()
        ]

  # ============================================================================
  # Public API - Prompt Translation
  # ============================================================================

  @doc """
  Translate a prompt from Claude format to GPT format.

  ## Translations Applied

  1. `<thinking>` tags -> "Let's think step by step:" prefix
  2. `<artifact>` blocks -> Markdown code fences
  3. Human/Assistant roles -> User/Assistant roles
  4. XML structure -> Markdown/JSON structure

  ## Examples

      {:ok, gpt_prompt} = translate_claude_to_gpt(~S'''
      <thinking>
      Let me analyze this problem.
      </thinking>

      Please review this code:
      <artifact type="code" language="elixir">
      defmodule Example do
        def hello, do: :world
      end
      </artifact>
      ''')

  """
  @spec translate_claude_to_gpt(prompt()) :: {:ok, prompt()} | {:error, term()}
  def translate_claude_to_gpt(prompt) when is_binary(prompt) do
    translated =
      prompt
      |> convert_thinking_blocks_to_cot()
      |> convert_artifacts_to_code_fences()
      |> convert_claude_roles_to_gpt()
      |> convert_xml_to_markdown()
      |> normalize_whitespace()

    {:ok, translated}
    # ZERO:BARE_RESCUE_OK - pure String/Regex pipeline on a guard-verified
    # binary; empirically verified (incl. invalid-UTF-8 input) to raise
    # nothing. No typed exception found.
  rescue
    e -> {:error, {:translation_error, Exception.message(e)}}
  end

  @doc """
  Translate a prompt from GPT format to Claude format.

  ## Translations Applied

  1. Step-by-step markers -> `<thinking>` blocks (optional)
  2. Code fences -> `<artifact>` blocks (optional)
  3. User/Assistant roles -> Human/Assistant roles
  4. Markdown structure -> XML structure (optional)

  ## Options

  - `:use_thinking` - Wrap CoT in thinking tags (default: false)
  - `:use_artifacts` - Convert code to artifacts (default: false)

  """
  @spec translate_gpt_to_claude(prompt(), keyword()) :: {:ok, prompt()} | {:error, term()}
  def translate_gpt_to_claude(prompt, opts \\ []) when is_binary(prompt) do
    use_thinking = Keyword.get(opts, :use_thinking, false)
    use_artifacts = Keyword.get(opts, :use_artifacts, false)

    translated =
      prompt
      |> convert_gpt_roles_to_claude()
      |> maybe_convert_cot_to_thinking(use_thinking)
      |> maybe_convert_code_to_artifacts(use_artifacts)
      |> normalize_whitespace()

    {:ok, translated}
    # ZERO:BARE_RESCUE_OK - pure String/Regex pipeline on a guard-verified
    # binary; empirically verified (incl. invalid-UTF-8 input) to raise
    # nothing. No typed exception found.
  rescue
    e -> {:error, {:translation_error, Exception.message(e)}}
  end

  @doc """
  Auto-detect prompt format and translate to target format.

  ## Parameters

  - `prompt` - Input prompt
  - `opts` - Options including:
    - `:target` - Target format (:claude or :gpt), required
    - `:optimize` - Apply format-specific optimizations (default: true)

  """
  @spec translate(prompt(), translation_opts()) :: {:ok, prompt()} | {:error, term()}
  def translate(prompt, opts) when is_binary(prompt) do
    target = Keyword.fetch!(opts, :target)
    source = Keyword.get(opts, :source, detect_format(prompt))

    case {source, target} do
      {:claude, :gpt} -> translate_claude_to_gpt(prompt)
      {:gpt, :claude} -> translate_gpt_to_claude(prompt, opts)
      {same, same} -> {:ok, prompt}
      _ -> {:error, {:unsupported_conversion, source, target}}
    end
  end

  @doc """
  Detect the format of a prompt.

  Returns `:claude` if Claude-specific patterns are found,
  `:gpt` if GPT-specific patterns are found,
  or `:unknown` if format cannot be determined.
  """
  @spec detect_format(prompt()) :: format()
  def detect_format(prompt) when is_binary(prompt) do
    cond do
      has_claude_patterns?(prompt) -> :claude
      has_gpt_patterns?(prompt) -> :gpt
      true -> :auto
    end
  end

  @doc """
  Optimize a prompt for a specific model/format.

  ## Optimizations

  - Token efficiency improvements
  - Format-specific best practices
  - Structure simplification

  """
  @spec optimize(prompt(), keyword()) :: {:ok, prompt()} | {:error, term()}
  def optimize(prompt, opts \\ []) when is_binary(prompt) do
    target = Keyword.get(opts, :target, :gpt)
    model = Keyword.get(opts, :model)

    optimized =
      prompt
      |> remove_excessive_whitespace()
      |> simplify_structure(target)
      |> apply_model_optimizations(model)

    {:ok, optimized}
    # ZERO:BARE_RESCUE_OK - pure String/Regex pipeline on a guard-verified
    # binary; empirically verified (incl. invalid-UTF-8 input) to raise
    # nothing. No typed exception found.
  rescue
    e -> {:error, {:optimization_error, Exception.message(e)}}
  end

  # ============================================================================
  # Public API - Tool Schema Translation
  # ============================================================================

  @doc """
  Convert MCP tool schema to OpenAI function schema.

  ## Example

      mcp_tool = %{
        "name" => "search_files",
        "description" => "Search for files",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "pattern" => %{"type" => "string"}
          },
          "required" => ["pattern"]
        }
      }

      {:ok, openai_function} = mcp_to_openai_function(mcp_tool)

  """
  @spec mcp_to_openai_function(map()) :: {:ok, map()} | {:error, term()}
  def mcp_to_openai_function(mcp_tool) when is_map(mcp_tool) do
    function = %{
      "type" => "function",
      "function" => %{
        "name" => sanitize_function_name(mcp_tool["name"]),
        "description" => mcp_tool["description"] || "",
        "parameters" => mcp_tool["inputSchema"] || %{"type" => "object", "properties" => %{}}
      }
    }

    {:ok, function}
    # mcp_tool["name"] etc. (Access bracket-syntax) raises UndefinedFunctionError
    # if mcp_tool is a struct without a fetch/2 implementation (is_map/1 permits
    # structs too). Verified empirically via Access.get/3.
  rescue
    e in [UndefinedFunctionError] -> {:error, {:schema_conversion_error, Exception.message(e)}}
  end

  @doc """
  Convert OpenAI function schema to MCP tool schema.
  """
  @spec openai_function_to_mcp(map()) :: {:ok, map()} | {:error, term()}
  def openai_function_to_mcp(openai_function) when is_map(openai_function) do
    func = openai_function["function"] || openai_function

    tool = %{
      "name" => func["name"],
      "description" => func["description"] || "",
      "inputSchema" => func["parameters"] || %{"type" => "object", "properties" => %{}}
    }

    {:ok, tool}
    # Bracket access raises UndefinedFunctionError for a struct without fetch/2,
    # or FunctionClauseError if `func` (from openai_function["function"]) is a
    # non-map/struct/nil term, e.g. a string. Verified empirically via Access.get/3.
  rescue
    e in [FunctionClauseError, UndefinedFunctionError] ->
      {:error, {:schema_conversion_error, Exception.message(e)}}
  end

  @doc """
  Convert a list of MCP tools to OpenAI functions.
  """
  @spec mcp_tools_to_openai_functions([map()]) :: {:ok, [map()]} | {:error, term()}
  def mcp_tools_to_openai_functions(tools) when is_list(tools) do
    results = Enum.map(tools, &mcp_to_openai_function/1)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      functions = Enum.map(results, fn {:ok, f} -> f end)
      {:ok, functions}
    else
      {:error, {:conversion_errors, errors}}
    end
  end

  # ============================================================================
  # Public API - Response Translation
  # ============================================================================

  @doc """
  Convert Claude response format to OpenAI response format.
  """
  @spec claude_response_to_openai(map()) :: {:ok, map()} | {:error, term()}
  def claude_response_to_openai(claude_response) when is_map(claude_response) do
    openai_response = %{
      "id" => "chatcmpl-" <> generate_id(),
      "object" => "chat.completion",
      "created" => DateTime.utc_now() |> DateTime.to_unix(),
      "model" => Map.get(claude_response, "model", "unknown"),
      "choices" => [
        %{
          "index" => 0,
          "message" => %{
            "role" => "assistant",
            "content" => extract_claude_content(claude_response)
          },
          "finish_reason" => map_stop_reason(claude_response["stop_reason"])
        }
      ],
      "usage" => %{
        "prompt_tokens" => get_in(claude_response, ["usage", "input_tokens"]) || 0,
        "completion_tokens" => get_in(claude_response, ["usage", "output_tokens"]) || 0,
        "total_tokens" =>
          (get_in(claude_response, ["usage", "input_tokens"]) || 0) +
            (get_in(claude_response, ["usage", "output_tokens"]) || 0)
      }
    }

    {:ok, openai_response}
    # Bracket access / get_in raise UndefinedFunctionError for a struct
    # without fetch/2, or FunctionClauseError if a nested value (e.g. the
    # "usage" field) isn't a map. Verified empirically via Access.get/3.
  rescue
    e in [FunctionClauseError, UndefinedFunctionError] ->
      {:error, {:response_conversion_error, Exception.message(e)}}
  end

  @doc """
  Convert OpenAI response format to Claude response format.
  """
  @spec openai_response_to_claude(map()) :: {:ok, map()} | {:error, term()}
  def openai_response_to_claude(openai_response) when is_map(openai_response) do
    choice = List.first(openai_response["choices"] || []) || %{}
    message = choice["message"] || %{}

    claude_response = %{
      "id" => "msg_" <> generate_id(),
      "type" => "message",
      "role" => "assistant",
      "content" => [
        %{
          "type" => "text",
          "text" => message["content"] || ""
        }
      ],
      "model" => openai_response["model"],
      "stop_reason" => map_finish_reason(choice["finish_reason"]),
      "usage" => %{
        "input_tokens" => get_in(openai_response, ["usage", "prompt_tokens"]) || 0,
        "output_tokens" => get_in(openai_response, ["usage", "completion_tokens"]) || 0
      }
    }

    {:ok, claude_response}
    # Bracket access / get_in raise UndefinedFunctionError for a struct
    # without fetch/2, or FunctionClauseError if `choice`/`message` (list
    # elements, not guaranteed to be maps) are non-map terms. Verified
    # empirically via Access.get/3.
  rescue
    e in [FunctionClauseError, UndefinedFunctionError] ->
      {:error, {:response_conversion_error, Exception.message(e)}}
  end

  # ============================================================================
  # Public API - Conversation Translation
  # ============================================================================

  @doc """
  Convert Claude conversation format to OpenAI messages format.
  """
  @spec claude_conversation_to_openai([map()]) :: {:ok, [map()]} | {:error, term()}
  def claude_conversation_to_openai(messages) when is_list(messages) do
    converted =
      Enum.map(messages, fn msg ->
        role =
          case msg["role"] do
            "human" -> "user"
            "Human" -> "user"
            other -> other
          end

        %{"role" => role, "content" => msg["content"]}
      end)

    {:ok, converted}
    # msg["role"]/msg["content"] (Access bracket-syntax) raise UndefinedFunctionError
    # for a struct without fetch/2, or FunctionClauseError since list elements
    # aren't guaranteed to be maps. Verified empirically via Access.get/3.
  rescue
    e in [FunctionClauseError, UndefinedFunctionError] ->
      {:error, {:conversation_conversion_error, Exception.message(e)}}
  end

  @doc """
  Convert OpenAI messages format to Claude conversation format.
  """
  @spec openai_conversation_to_claude([map()]) :: {:ok, [map()]} | {:error, term()}
  def openai_conversation_to_claude(messages) when is_list(messages) do
    converted =
      Enum.map(messages, fn msg ->
        role =
          case msg["role"] do
            "user" -> "human"
            "User" -> "human"
            other -> other
          end

        %{"role" => role, "content" => msg["content"]}
      end)

    {:ok, converted}
    # msg["role"]/msg["content"] (Access bracket-syntax) raise UndefinedFunctionError
    # for a struct without fetch/2, or FunctionClauseError since list elements
    # aren't guaranteed to be maps. Verified empirically via Access.get/3.
  rescue
    e in [FunctionClauseError, UndefinedFunctionError] ->
      {:error, {:conversation_conversion_error, Exception.message(e)}}
  end

  # ============================================================================
  # Private - Claude to GPT Conversion
  # ============================================================================

  defp convert_thinking_blocks_to_cot(prompt) do
    # Replace <thinking>content</thinking> with structured reasoning
    prompt
    |> String.replace(@claude_thinking_open, "I'll think through this step by step:\n\n")
    |> String.replace(@claude_thinking_close, "\n\nBased on my analysis:")
  end

  defp convert_artifacts_to_code_fences(prompt) do
    # Replace <artifact type="code" language="elixir">code</artifact>
    # with ```elixir\ncode\n```
    Regex.replace(
      ~r{<artifact[^>]*type="code"[^>]*language="(\w+)"[^>]*>([\s\S]*?)</artifact>}i,
      prompt,
      fn _, lang, code -> "```#{lang}\n#{String.trim(code)}\n```" end
    )
    |> then(fn p ->
      # Handle artifacts without language
      Regex.replace(
        ~r{<artifact[^>]*type="code"[^>]*>([\s\S]*?)</artifact>}i,
        p,
        fn _, code -> "```\n#{String.trim(code)}\n```" end
      )
    end)
    |> then(fn p ->
      # Handle generic artifacts
      Regex.replace(
        ~r{<artifact[^>]*>([\s\S]*?)</artifact>}i,
        p,
        fn _, content -> "```\n#{String.trim(content)}\n```" end
      )
    end)
  end

  defp convert_claude_roles_to_gpt(prompt) do
    prompt
    |> String.replace(@claude_human_role, "User: ")
    |> String.replace(@claude_assistant_role, "Assistant: ")
  end

  defp convert_xml_to_markdown(prompt) do
    # Convert remaining XML-like structures to markdown
    prompt
    |> String.replace(~r/<(\w+)>/, "**\\1:**\n")
    |> String.replace(~r{</\w+>}, "\n")
  end

  # ============================================================================
  # Private - GPT to Claude Conversion
  # ============================================================================

  defp convert_gpt_roles_to_claude(prompt) do
    prompt
    |> String.replace(~r/^User:\s*/mi, "Human: ")
    |> String.replace(~r/^user:\s*/mi, "Human: ")
  end

  defp maybe_convert_cot_to_thinking(prompt, true) do
    if Regex.match?(@gpt_cot_pattern, prompt) do
      # Find the reasoning section and wrap it
      Regex.replace(
        ~r/(let's think (?:through this )?step by step[:\.]?\s*)([\s\S]*?)(?=\n\n|\z)/i,
        prompt,
        "<thinking>\n\\2\n</thinking>"
      )
    else
      prompt
    end
  end

  defp maybe_convert_cot_to_thinking(prompt, false), do: prompt

  defp maybe_convert_code_to_artifacts(prompt, true) do
    Regex.replace(
      @gpt_code_fence,
      prompt,
      fn _, lang, code ->
        lang = if lang == "", do: "code", else: lang
        "<artifact type=\"code\" language=\"#{lang}\">\n#{code}\n</artifact>"
      end
    )
  end

  defp maybe_convert_code_to_artifacts(prompt, false), do: prompt

  # ============================================================================
  # Private - Format Detection
  # ============================================================================

  defp has_claude_patterns?(prompt) do
    Regex.match?(@claude_thinking_open, prompt) or
      Regex.match?(@claude_artifact_open, prompt) or
      Regex.match?(@claude_human_role, prompt)
  end

  defp has_gpt_patterns?(prompt) do
    Regex.match?(@gpt_cot_pattern, prompt) or
      Regex.match?(~r/^User:\s/mi, prompt)
  end

  # ============================================================================
  # Private - Optimization
  # ============================================================================

  defp remove_excessive_whitespace(prompt) do
    prompt
    |> String.replace(~r/\n{3,}/, "\n\n")
    |> String.replace(~r/[ \t]+/, " ")
    |> String.trim()
  end

  defp normalize_whitespace(prompt) do
    prompt
    |> String.replace(~r/\r\n/, "\n")
    |> String.replace(~r/\n{3,}/, "\n\n")
    |> String.trim()
  end

  defp simplify_structure(prompt, :gpt) do
    # GPT prefers markdown over XML
    prompt
    |> String.replace(~r{<emphasis>([^<]+)</emphasis>}, "**\\1**")
    |> String.replace(~r{<important>([^<]+)</important>}, "**\\1**")
  end

  defp simplify_structure(prompt, _), do: prompt

  defp apply_model_optimizations(prompt, nil), do: prompt

  defp apply_model_optimizations(prompt, model) when is_binary(model) do
    cond do
      String.contains?(model, "gpt-3.5") ->
        # GPT-3.5 benefits from more explicit instructions
        if String.length(prompt) < 100 do
          "Please provide a helpful, accurate response.\n\n" <> prompt
        else
          prompt
        end

      String.contains?(model, "gpt-4") ->
        # GPT-4 handles complex prompts well as-is
        prompt

      true ->
        prompt
    end
  end

  # ============================================================================
  # Private - Helpers
  # ============================================================================

  defp sanitize_function_name(name) when is_binary(name) do
    name
    |> String.replace(~r/[^a-zA-Z0-9_]/, "_")
    |> String.slice(0, 64)
  end

  defp sanitize_function_name(_), do: "unnamed_function"

  defp extract_claude_content(%{"content" => content}) when is_list(content) do
    content
    |> Enum.filter(&(&1["type"] == "text"))
    |> Enum.map(& &1["text"])
    |> Enum.join("\n")
  end

  defp extract_claude_content(%{"content" => content}) when is_binary(content) do
    content
  end

  defp extract_claude_content(_), do: ""

  defp map_stop_reason("end_turn"), do: "stop"
  defp map_stop_reason("max_tokens"), do: "length"
  defp map_stop_reason("stop_sequence"), do: "stop"
  defp map_stop_reason("tool_use"), do: "tool_calls"
  defp map_stop_reason(other), do: other || "stop"

  defp map_finish_reason("stop"), do: "end_turn"
  defp map_finish_reason("length"), do: "max_tokens"
  defp map_finish_reason("tool_calls"), do: "tool_use"
  defp map_finish_reason(other), do: other || "end_turn"

  defp generate_id do
    :crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower)
  end
end
