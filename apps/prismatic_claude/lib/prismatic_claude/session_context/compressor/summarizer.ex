defmodule PrismaticClaude.SessionContext.Compressor.Summarizer do
  @moduledoc """
  Action and context summarizer for session compression.

  Reduces verbosity in non-critical sections:
  - Actions: Reduce 80% verbosity (keep WHAT, remove verbose HOW)
  - Context: Reduce 90% verbosity (extract key facts only)
  - Objective: Keep concise version
  - Next Steps: Keep action items only

  Uses natural language processing to extract key verbs and nouns,
  removing redundant explanations and verbose descriptions.

  ## Examples

      iex> sections = %{
      ...>   actions: [
      ...>     "Created a new GenServer module in apps/foo/lib/foo.ex with full implementation including init/1, handle_call/3, and handle_cast/2 callbacks",
      ...>     "Added comprehensive tests in apps/foo/test/foo_test.exs covering all edge cases"
      ...>   ]
      ...> }
      iex> {:ok, summarized} = Summarizer.summarize_verbose(sections)
      iex> [action1 | _] = summarized.actions
      iex> byte_size(action1) < 50
      true
  """

  require Logger

  @type summarized_content :: %{
    objective: String.t(),
    actions: [String.t()],
    context: String.t(),
    next_steps: [String.t()]
  }

  # Words to remove from summaries
  @filler_words ~w(
    very really quite just basically essentially
    actually currently generally typically usually
    obviously clearly definitely certainly probably
    apparently seemingly possibly potentially
    comprehensive complete full detailed extensive
    successfully properly correctly appropriately
  )

  # Action verb patterns to preserve
  @action_verbs ~w(
    created added implemented fixed updated modified
    refactored removed deleted migrated integrated
    deployed configured installed setup initialized
    tested verified validated documented reviewed
  )

  @doc """
  Summarize verbose sections while preserving key information.

  ## Parameters

  - `sections` - Parsed sections from Parser.parse/1

  ## Returns

  - `{:ok, summarized}` - Summarized content
  - `{:error, reason}` - Summarization failure
  """
  @spec summarize_verbose(map()) :: {:ok, summarized_content()} | {:error, term()}
  @doc """
  Executes summarize verbose.

    iex> PrismaticClaude.SessionContext.Compressor.Summarizer.summarize_verbose(arg_1)
    result

    iex> PrismaticClaude.SessionContext.Compressor.Summarizer.summarize_verbose(arg_2)
    result

    iex> PrismaticClaude.SessionContext.Compressor.Summarizer.summarize_verbose(arg_3)
    result
  """
  def summarize_verbose(sections) when is_map(sections) do
    try do
      summarized = %{
        objective: summarize_objective(sections.objective),
        actions: Enum.map(sections.actions || [], &summarize_action/1),
        context: summarize_context(sections.raw_sections),
        next_steps: Enum.map(sections.next_steps || [], &summarize_next_step/1)
      }

      {:ok, summarized}
    rescue
      error ->
        Logger.error("Summarization failed: #{inspect(error)}")
        {:error, {:summarization_error, error}}
    end
  end

  # Private Functions

  @spec summarize_objective(String.t()) :: String.t()
  defp summarize_objective(objective) when is_binary(objective) do
    objective
    |> remove_filler_words()
    |> extract_key_phrases()
    |> truncate_to_limit(200)
  end
  defp summarize_objective(_), do: ""

  @spec summarize_action(String.t()) :: String.t()
  defp summarize_action(action) do
    # Extract: verb + object + location (if file path)
    # "Created a new GenServer in apps/foo/lib/foo.ex" -> "Created GenServer in apps/foo/lib/foo.ex"

    action
    |> remove_filler_words()
    |> extract_action_core()
    |> truncate_to_limit(100)
  end

  @spec summarize_next_step(String.t()) :: String.t()
  defp summarize_next_step(step) do
    # Keep action items concise
    step
    |> remove_filler_words()
    |> extract_action_core()
    |> truncate_to_limit(80)
  end

  @spec summarize_context(map()) :: String.t()
  defp summarize_context(raw_sections) when is_map(raw_sections) do
    # Extract only the most important context sections
    # Skip: Actions, Decisions, Files, Tickets (already preserved elsewhere)
    important_sections = [
      "Background",
      "Context",
      "Rationale",
      "Constraints",
      "Dependencies"
    ]

    raw_sections
    |> Enum.filter(fn {key, _} ->
      Enum.any?(important_sections, &String.contains?(key, &1))
    end)
    |> Enum.map(fn {_key, content} ->
      content
      |> remove_filler_words()
      |> extract_key_sentences()
    end)
    |> Enum.join(" ")
    |> truncate_to_limit(500)
  end
  defp summarize_context(_), do: ""

  @spec remove_filler_words(String.t()) :: String.t()
  defp remove_filler_words(text) do
    # Remove common filler words while preserving meaning
    words = String.split(text, ~r/\s+/)

    filtered = Enum.reject(words, fn word ->
      normalized = String.downcase(word)
      Enum.member?(@filler_words, normalized)
    end)

    Enum.join(filtered, " ")
  end

  @spec extract_action_core(String.t()) :: String.t()
  defp extract_action_core(action) do
    # Find action verb
    words = String.split(action, ~r/\s+/)

    case find_action_verb(words) do
      nil ->
        # No action verb found, just remove filler and take first N words
        words
        |> Enum.take(10)
        |> Enum.join(" ")

      verb_index ->
        # Take verb + next 8 words (likely object and location)
        words
        |> Enum.slice(verb_index, 9)
        |> Enum.join(" ")
        |> extract_file_path(action)
    end
  end

  @spec find_action_verb([String.t()]) :: non_neg_integer() | nil
  defp find_action_verb(words) do
    Enum.find_index(words, fn word ->
      normalized = String.downcase(word)
      Enum.member?(@action_verbs, normalized)
    end)
  end

  @spec extract_file_path(String.t(), String.t()) :: String.t()
  defp extract_file_path(core, full_action) do
    # If original action had a file path, append it
    case Regex.run(~r/(?:in|at|to)\s+([a-zA-Z0-9_\-\/\.]+\.exs?)/, full_action) do
      [_, path] ->
        "#{core} (#{path})"

      _ ->
        core
    end
  end

  @spec extract_key_phrases(String.t()) :: String.t()
  defp extract_key_phrases(text) do
    # Split into sentences and take key ones
    sentences = String.split(text, ~r/[.!?]\s+/)

    sentences
    |> Enum.filter(&has_important_keywords?/1)
    |> Enum.take(2)
    |> Enum.join(". ")
  end

  @spec extract_key_sentences(String.t()) :: String.t()
  defp extract_key_sentences(text) do
    sentences = String.split(text, ~r/[.!?]\s+/)

    sentences
    |> Enum.filter(&has_important_keywords?/1)
    |> Enum.take(3)
    |> Enum.join(". ")
  end

  @spec has_important_keywords?(String.t()) :: boolean()
  defp has_important_keywords?(sentence) do
    important_keywords = [
      "must", "required", "critical", "important",
      "because", "since", "due to", "reason",
      "constraint", "limitation", "dependency",
      "decision", "chose", "selected",
      "performance", "security", "scalability"
    ]

    normalized = String.downcase(sentence)

    Enum.any?(important_keywords, &String.contains?(normalized, &1))
  end

  @spec truncate_to_limit(String.t(), non_neg_integer()) :: String.t()
  defp truncate_to_limit(text, max_chars) do
    if byte_size(text) <= max_chars do
      text
    else
      # Truncate at word boundary
      text
      |> String.slice(0, max_chars)
      |> String.split()
      |> Enum.drop(-1)
      |> Enum.join(" ")
      |> Kernel.<>("...")
    end
  end
end
