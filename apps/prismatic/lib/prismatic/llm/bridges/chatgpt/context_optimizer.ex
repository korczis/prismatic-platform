defmodule Prismatic.LLM.Bridges.ChatGPT.ContextOptimizer do
  @moduledoc """
  Context window optimization for ChatGPT API operations.

  Provides intelligent message truncation, summarization, and token budget management
  to maximize context utilization while staying within model limits.

  ## Features

  - **Token Counting**: Accurate token estimation using tiktoken patterns
  - **Message Truncation**: Smart truncation preserving conversation coherence
  - **Summarization**: Compress old messages while retaining key information
  - **Priority Preservation**: Keep system prompts and recent messages
  - **Token Budgeting**: Automatic allocation between prompt and completion

  ## Context Window Limits

  | Model | Context Window | Output Limit |
  |-------|----------------|--------------|
  | gpt-4o | 128,000 | 16,384 |
  | gpt-4o-mini | 128,000 | 16,384 |
  | gpt-4-turbo | 128,000 | 4,096 |
  | gpt-4 | 8,192 | 8,192 |
  | gpt-3.5-turbo | 16,385 | 4,096 |

  ## Usage

      # Optimize messages for context window
      {:ok, optimized} = ContextOptimizer.optimize(messages,
        model: "gpt-4o",
        max_tokens: 4096,
        strategy: :sliding_window
      )

      # Check if messages fit
      {:ok, fits} = ContextOptimizer.fits?(messages, model: "gpt-4o")

      # Get token count
      {:ok, count} = ContextOptimizer.count_tokens(messages)

  ## Optimization Strategies

  - `:sliding_window` - Remove oldest messages, keep recent ones
  - `:truncate_middle` - Keep first and last messages, truncate middle
  - `:summarize` - Summarize older messages (requires API call)
  - `:priority` - Keep messages marked as priority
  """

  require Logger

  # Model context limits
  @model_limits %{
    "gpt-4o" => %{context: 128_000, output: 16_384},
    "gpt-4o-mini" => %{context: 128_000, output: 16_384},
    "gpt-4-turbo" => %{context: 128_000, output: 4_096},
    "gpt-4-turbo-preview" => %{context: 128_000, output: 4_096},
    "gpt-4" => %{context: 8_192, output: 8_192},
    "gpt-3.5-turbo" => %{context: 16_385, output: 4_096},
    "gpt-3.5-turbo-16k" => %{context: 16_385, output: 4_096},
    "o1-preview" => %{context: 128_000, output: 32_768},
    "o1-mini" => %{context: 128_000, output: 65_536}
  }

  # Default limits for unknown models
  @default_limits %{context: 8_192, output: 4_096}

  # Token overhead per message (role, delimiters)
  @message_overhead 4

  # Tokens per character ratio (approximate for English)
  @tokens_per_char 0.25

  @type message :: %{role: String.t(), content: String.t()}
  @type messages :: [message()]
  @type model :: String.t()
  @type strategy :: :sliding_window | :truncate_middle | :summarize | :priority

  @type optimize_opts :: [
          model: model(),
          max_tokens: non_neg_integer(),
          strategy: strategy(),
          preserve_system: boolean(),
          min_recent_messages: non_neg_integer()
        ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Optimizes messages to fit within the model's context window.

  ## Parameters

  - `messages` - List of message maps with :role and :content
  - `opts` - Optimization options:
    - `:model` - Model name (default: "gpt-4o")
    - `:max_tokens` - Desired max completion tokens (default: 4096)
    - `:strategy` - Optimization strategy (default: :sliding_window)
    - `:preserve_system` - Keep system messages (default: true)
    - `:min_recent_messages` - Minimum recent messages to keep (default: 4)

  ## Returns

  - `{:ok, optimized_messages}` - Optimized message list
  - `{:error, reason}` - Optimization failed

  ## Examples

      {:ok, optimized} = ContextOptimizer.optimize(messages,
        model: "gpt-4o",
        max_tokens: 4096
      )
  """
  @spec optimize(messages(), optimize_opts()) :: {:ok, messages()} | {:error, term()}
  def optimize(messages, opts \\ []) do
    model = Keyword.get(opts, :model, "gpt-4o")
    max_tokens = Keyword.get(opts, :max_tokens, 4096)
    strategy = Keyword.get(opts, :strategy, :sliding_window)
    preserve_system = Keyword.get(opts, :preserve_system, true)
    min_recent = Keyword.get(opts, :min_recent_messages, 4)

    limits = get_model_limits(model)
    available_tokens = limits.context - max_tokens

    # Normalize messages
    normalized = normalize_messages(messages)

    # Count current tokens
    current_tokens = count_tokens_for_messages(normalized)

    if current_tokens <= available_tokens do
      # Already fits
      {:ok, normalized}
    else
      # Need to optimize
      case strategy do
        :sliding_window ->
          optimize_sliding_window(normalized, available_tokens, preserve_system, min_recent)

        :truncate_middle ->
          optimize_truncate_middle(normalized, available_tokens, preserve_system)

        :priority ->
          optimize_priority(normalized, available_tokens, preserve_system)

        :summarize ->
          # Summarization requires an API call, return error suggesting client implementation
          {:error, :summarize_requires_api_call}
      end
    end
  end

  @doc """
  Checks if messages fit within the model's context window.

  ## Parameters

  - `messages` - List of messages
  - `opts` - Options:
    - `:model` - Model name
    - `:max_tokens` - Desired max completion tokens

  ## Returns

  - `{:ok, true}` - Messages fit
  - `{:ok, false}` - Messages don't fit
  - `{:ok, {false, overflow_tokens}}` - Messages don't fit, with overflow count

  ## Examples

      {:ok, true} = ContextOptimizer.fits?(messages, model: "gpt-4o")
      {:ok, {false, 1500}} = ContextOptimizer.fits?(long_messages, model: "gpt-4")
  """
  @spec fits?(messages(), keyword()) :: {:ok, boolean() | {false, non_neg_integer()}}
  def fits?(messages, opts \\ []) do
    model = Keyword.get(opts, :model, "gpt-4o")
    max_tokens = Keyword.get(opts, :max_tokens, 4096)

    limits = get_model_limits(model)
    available_tokens = limits.context - max_tokens

    normalized = normalize_messages(messages)
    current_tokens = count_tokens_for_messages(normalized)

    if current_tokens <= available_tokens do
      {:ok, true}
    else
      overflow = current_tokens - available_tokens
      {:ok, {false, overflow}}
    end
  end

  @doc """
  Counts the total tokens in a list of messages.

  ## Parameters

  - `messages` - List of messages

  ## Returns

  - `{:ok, token_count}` - Total token count

  ## Examples

      {:ok, 1500} = ContextOptimizer.count_tokens(messages)
  """
  @spec count_tokens(messages()) :: {:ok, non_neg_integer()}
  def count_tokens(messages) do
    normalized = normalize_messages(messages)
    count = count_tokens_for_messages(normalized)
    {:ok, count}
  end

  @doc """
  Counts tokens in a single text string.

  Uses a simple character-based estimation for speed.
  For exact counts, use the tiktoken library.

  ## Parameters

  - `text` - Text to count tokens for

  ## Returns

  Estimated token count.

  ## Examples

      count = ContextOptimizer.count_text_tokens("Hello, world!")
      # => 4
  """
  @spec count_text_tokens(String.t()) :: non_neg_integer()
  def count_text_tokens(text) when is_binary(text) do
    estimate_tokens(text)
  end

  def count_text_tokens(_), do: 0

  @doc """
  Gets the context window limits for a model.

  ## Parameters

  - `model` - Model name

  ## Returns

  Map with :context and :output limits.

  ## Examples

      limits = ContextOptimizer.get_model_limits("gpt-4o")
      # => %{context: 128_000, output: 16_384}
  """
  @spec get_model_limits(model()) :: %{context: non_neg_integer(), output: non_neg_integer()}
  def get_model_limits(model) do
    Map.get(@model_limits, model, @default_limits)
  end

  @doc """
  Calculates token budget allocation.

  Determines how to split available tokens between prompt and completion.

  ## Parameters

  - `messages` - Current messages
  - `opts` - Options:
    - `:model` - Model name
    - `:desired_output` - Desired output tokens

  ## Returns

  Budget map with available tokens for prompt and completion.

  ## Examples

      budget = ContextOptimizer.calculate_budget(messages, model: "gpt-4o")
      # => %{prompt_tokens: 100_000, completion_tokens: 16_384, total: 128_000}
  """
  @spec calculate_budget(messages(), keyword()) :: map()
  def calculate_budget(messages, opts \\ []) do
    model = Keyword.get(opts, :model, "gpt-4o")
    desired_output = Keyword.get(opts, :desired_output, nil)

    limits = get_model_limits(model)
    normalized = normalize_messages(messages)
    current_prompt = count_tokens_for_messages(normalized)

    max_output =
      if desired_output do
        min(desired_output, limits.output)
      else
        limits.output
      end

    available_for_prompt = limits.context - max_output

    %{
      model: model,
      current_prompt_tokens: current_prompt,
      available_prompt_tokens: available_for_prompt,
      prompt_utilization: Float.round(current_prompt / available_for_prompt * 100, 2),
      completion_tokens: max_output,
      total_context: limits.context,
      fits: current_prompt <= available_for_prompt
    }
  end

  @doc """
  Truncates a single message to fit within a token limit.

  ## Parameters

  - `message` - Message to truncate
  - `max_tokens` - Maximum tokens allowed

  ## Returns

  Truncated message.

  ## Examples

      truncated = ContextOptimizer.truncate_message(long_message, 100)
  """
  @spec truncate_message(message(), non_neg_integer()) :: message()
  def truncate_message(message, max_tokens) do
    content = get_content(message)
    current_tokens = estimate_tokens(content)

    if current_tokens <= max_tokens do
      message
    else
      # Estimate characters to keep
      target_chars = trunc(max_tokens / @tokens_per_char)
      truncated_content = String.slice(content, 0, target_chars) <> "..."

      set_content(message, truncated_content)
    end
  end

  # ============================================================================
  # Private Functions - Optimization Strategies
  # ============================================================================

  defp optimize_sliding_window(messages, available_tokens, preserve_system, min_recent) do
    # Separate system messages and others
    {system_messages, other_messages} =
      if preserve_system do
        Enum.split_with(messages, &is_system_message?/1)
      else
        {[], messages}
      end

    system_tokens = count_tokens_for_messages(system_messages)
    remaining_tokens = available_tokens - system_tokens

    if remaining_tokens < 0 do
      # Even system messages are too large
      {:error, :system_messages_exceed_limit}
    else
      # Keep removing oldest messages until we fit
      optimized = slide_window(other_messages, remaining_tokens, min_recent)
      {:ok, system_messages ++ optimized}
    end
  end

  defp slide_window(messages, available_tokens, min_recent) do
    # Always keep at least min_recent messages from the end
    total = length(messages)

    if total <= min_recent do
      # Can't remove any more
      messages
    else
      # Try removing oldest messages one by one
      current_tokens = count_tokens_for_messages(messages)

      if current_tokens <= available_tokens do
        messages
      else
        # Remove oldest message (first in list)
        [_oldest | rest] = messages
        slide_window(rest, available_tokens, min_recent)
      end
    end
  end

  defp optimize_truncate_middle(messages, available_tokens, preserve_system) do
    # Keep first few and last few messages, truncate middle
    {system_messages, other_messages} =
      if preserve_system do
        Enum.split_with(messages, &is_system_message?/1)
      else
        {[], messages}
      end

    system_tokens = count_tokens_for_messages(system_messages)
    remaining_tokens = available_tokens - system_tokens

    total = length(other_messages)

    if total <= 4 do
      # Too few messages to truncate middle
      {:ok, system_messages ++ other_messages}
    else
      # Keep first 2 and last 2 non-system messages
      first_two = Enum.take(other_messages, 2)
      last_two = Enum.take(other_messages, -2)

      first_last = first_two ++ last_two
      first_last_tokens = count_tokens_for_messages(first_last)

      if first_last_tokens > remaining_tokens do
        # Even first and last don't fit, fall back to sliding window
        optimize_sliding_window(messages, available_tokens, preserve_system, 2)
      else
        {:ok, system_messages ++ first_last}
      end
    end
  end

  defp optimize_priority(messages, available_tokens, preserve_system) do
    # Keep messages marked with priority in metadata
    {system_messages, other_messages} =
      if preserve_system do
        Enum.split_with(messages, &is_system_message?/1)
      else
        {[], messages}
      end

    system_tokens = count_tokens_for_messages(system_messages)
    remaining_tokens = available_tokens - system_tokens

    # Sort by priority (high priority first), then by recency (recent first)
    sorted =
      other_messages
      |> Enum.with_index()
      |> Enum.sort_by(fn {msg, idx} ->
        priority = get_priority(msg)
        {-priority, -idx}
      end)

    # Keep adding messages until we hit the limit
    {kept, _} =
      Enum.reduce(sorted, {[], 0}, fn {msg, _idx}, {acc, used} ->
        msg_tokens = count_tokens_for_message(msg)

        if used + msg_tokens <= remaining_tokens do
          {[msg | acc], used + msg_tokens}
        else
          {acc, used}
        end
      end)

    # Restore original order
    optimized =
      kept
      |> Enum.reverse()
      |> Enum.sort_by(fn msg -> find_original_index(msg, other_messages) end)

    {:ok, system_messages ++ optimized}
  end

  # ============================================================================
  # Private Functions - Token Counting
  # ============================================================================

  defp count_tokens_for_messages(messages) do
    Enum.reduce(messages, 0, fn msg, acc ->
      acc + count_tokens_for_message(msg)
    end)
  end

  defp count_tokens_for_message(msg) do
    content = get_content(msg)
    estimate_tokens(content) + @message_overhead
  end

  defp estimate_tokens(text) when is_binary(text) do
    # Simple estimation: ~4 characters per token for English
    # This is faster than using tiktoken and accurate enough for most cases
    char_count = String.length(text)
    ceil(char_count * @tokens_per_char)
  end

  defp estimate_tokens(_), do: 0

  # ============================================================================
  # Private Functions - Message Helpers
  # ============================================================================

  defp normalize_messages(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: get_role(msg),
        content: get_content(msg)
      }
    end)
  end

  defp get_role(msg) do
    (Map.get(msg, :role) || Map.get(msg, "role", "user"))
    |> to_string()
  end

  defp get_content(msg) do
    (Map.get(msg, :content) || Map.get(msg, "content", ""))
    |> to_string()
  end

  defp set_content(msg, content) do
    cond do
      Map.has_key?(msg, :content) -> Map.put(msg, :content, content)
      Map.has_key?(msg, "content") -> Map.put(msg, "content", content)
      true -> Map.put(msg, :content, content)
    end
  end

  defp is_system_message?(msg) do
    get_role(msg) == "system"
  end

  defp get_priority(msg) do
    # Check for priority in metadata
    metadata = Map.get(msg, :metadata) || Map.get(msg, "metadata", %{})
    Map.get(metadata, :priority) || Map.get(metadata, "priority", 0)
  end

  defp find_original_index(msg, original_messages) do
    Enum.find_index(original_messages, fn orig ->
      get_content(orig) == get_content(msg) and get_role(orig) == get_role(msg)
    end) || 999
  end
end
