defmodule PrismaticCrawler.Pipeline.Summarize do
  @moduledoc """
  Stage 3: Summarize - Generates AI summaries of parsed content with fallback.

  ## Features

  - **AI Integration** - Connects to Claude via MCP (if available)
  - **Fallback Extraction** - Basic extraction when AI unavailable
  - **Key Entity Extraction** - Identifies important entities, dates, topics
  - **Summary Generation** - Creates concise summaries
  - **Metadata Enrichment** - Adds structured metadata

  ## Usage

      iex> parse_result = %{title: "Test", text_content: "...", ...}
      iex> PrismaticCrawler.Pipeline.Summarize.execute(parse_result)
      {:ok, %{
        summary: "...",
        key_points: [...],
        entities: [...],
        topics: [...],
        summarized_at: ~U[2025-01-26 12:00:00Z]
      }}

  """

  require Logger

  @typedoc "Summarize result"
  @type summarize_result :: %{
          summary: String.t() | nil,
          key_points: list(String.t()),
          entities: list(String.t()),
          topics: list(String.t()),
          sentiment: String.t() | nil,
          language: String.t() | nil,
          summarized_at: DateTime.t(),
          method: :ai | :extraction,
          original_data: map()
        }

  @doc """
  Executes the summarize stage - generates AI summary with fallback.

  ## Options

    * `:use_ai` - Whether to attempt AI summarization (default: true)
    * `:max_summary_length` - Maximum summary length (default: 500)
    * `:extract_entities` - Whether to extract entities (default: true)

  ## Returns

    * `{:ok, summarize_result}` - Content summarized successfully
    * `{:error, reason}` - Summarization failed

  """
  @spec execute(map(), keyword()) :: {:ok, summarize_result()} | {:error, term()}
  def execute(parse_result, opts \\ []) when is_map(parse_result) do
    use_ai? = Keyword.get(opts, :use_ai, true)
    max_length = Keyword.get(opts, :max_summary_length, 500)
    extract_entities? = Keyword.get(opts, :extract_entities, true)

    title = Map.get(parse_result, :title)
    text_content = Map.get(parse_result, :text_content, "")
    metadata = Map.get(parse_result, :metadata, %{})

    Logger.debug("[Pipeline.Summarize] Summarizing content (#{byte_size(text_content)} bytes)")

    try do
      {result, method} =
        if use_ai? and ai_available?() do
          case summarize_with_ai(title, text_content, metadata, max_length) do
            {:error, reason} ->
              Logger.warning(
                "[Pipeline.Summarize] AI summarization failed: #{inspect(reason)}, falling back to extraction"
              )

              {extract_summary(title, text_content, metadata, max_length, extract_entities?),
               :extraction}
          end
        else
          {extract_summary(title, text_content, metadata, max_length, extract_entities?),
           :extraction}
        end

      result = Map.merge(result, %{
        summarized_at: DateTime.utc_now() |> DateTime.truncate(:second),
        method: method,
        original_data: parse_result
      })

      Logger.info("[Pipeline.Summarize] Successfully summarized using method: #{method}")

      {:ok, result}
    rescue
      error ->
        Logger.error("[Pipeline.Summarize] Failed to summarize: #{inspect(error)}")
        {:error, {:summarize_error, error}}
    end
  end

  # Private Functions

  @spec ai_available?() :: boolean()
  defp ai_available? do
    # Check if MCP Claude integration is available
    case Process.whereis(Prismatic.MCP.Exec.Server) do
      nil -> false
      _pid -> true
    end
  end

  @spec summarize_with_ai(String.t() | nil, String.t(), map(), non_neg_integer()) ::
          {:ok, map()} | {:error, term()}
  defp summarize_with_ai(title, text_content, metadata, max_length) do
    # Prepare prompt for AI summarization
    prompt = build_summarization_prompt(title, text_content, metadata, max_length)

    # Try to use MCP to call Claude
    # Note: MCP integration not yet implemented, always returns error
    case call_mcp_summarize(prompt) do
      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec call_mcp_summarize(String.t()) :: {:ok, String.t()} | {:error, term()}
  defp call_mcp_summarize(_prompt) do
    # This would integrate with MCP if available
    # For now, return error to trigger fallback
    Logger.debug("[Pipeline.Summarize] MCP not fully integrated, using fallback")
    {:error, :mcp_not_available}
  end

  @spec build_summarization_prompt(String.t() | nil, String.t(), map(), non_neg_integer()) ::
          String.t()
  defp build_summarization_prompt(title, text_content, _metadata, max_length) do
    title_part = if title, do: "Title: #{title}\n\n", else: ""

    """
    #{title_part}Content:
    #{String.slice(text_content, 0, 5000)}

    Please provide a concise summary (max #{max_length} chars) and extract:
    1. Key points (3-5 bullet points)
    2. Named entities (people, organizations, locations)
    3. Main topics/themes
    4. Overall sentiment

    Return as JSON with keys: summary, key_points, entities, topics, sentiment
    """
  end

  @spec extract_summary(
          String.t() | nil,
          String.t(),
          map(),
          non_neg_integer(),
          boolean()
        ) :: map()
  defp extract_summary(_title, text_content, metadata, max_length, extract_entities?) do
    # Fallback extraction method when AI is unavailable
    summary = create_extractive_summary(text_content, max_length)
    key_points = extract_key_sentences(text_content, 5)

    entities =
      if extract_entities? do
        extract_basic_entities(text_content)
      else
        []
      end

    topics = extract_topics(text_content, metadata)
    sentiment = detect_sentiment(text_content)
    language = detect_language(text_content)

    %{
      summary: summary,
      key_points: key_points,
      entities: entities,
      topics: topics,
      sentiment: sentiment,
      language: language
    }
  end

  @spec create_extractive_summary(String.t(), non_neg_integer()) :: String.t()
  defp create_extractive_summary(text, max_length) do
    # Simple extractive summary: take first N sentences
    text
    |> String.split(~r/[.!?]\s+/)
    |> Enum.take(3)
    |> Enum.join(". ")
    |> String.slice(0, max_length)
    |> then(fn summary -> if String.ends_with?(summary, "."), do: summary, else: summary <> "..." end)
  end

  @spec extract_key_sentences(String.t(), non_neg_integer()) :: list(String.t())
  defp extract_key_sentences(text, count) do
    text
    |> String.split(~r/[.!?]\s+/)
    |> Enum.filter(fn sentence -> String.length(sentence) > 20 end)
    |> Enum.take(count)
    |> Enum.map(&String.trim/1)
  end

  @spec extract_basic_entities(String.t()) :: list(String.t())
  defp extract_basic_entities(text) do
    # Simple entity extraction: capitalized words/phrases
    text
    |> String.split()
    |> Enum.filter(fn word ->
      String.match?(word, ~r/^[A-Z][a-z]+/) and String.length(word) > 2
    end)
    |> Enum.uniq()
    |> Enum.take(20)
  end

  @spec extract_topics(String.t(), map()) :: list(String.t())
  defp extract_topics(text, metadata) do
    # Extract topics from metadata keywords
    keywords = Map.get(metadata, "keywords", "")

    metadata_topics =
      keywords
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    # Extract frequent meaningful words from text
    text_topics =
      text
      |> String.downcase()
      |> String.split(~r/\W+/)
      |> Enum.filter(fn word -> String.length(word) > 4 end)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_word, count} -> count end, :desc)
      |> Enum.take(10)
      |> Enum.map(fn {word, _count} -> word end)

    (metadata_topics ++ text_topics)
    |> Enum.uniq()
    |> Enum.take(10)
  end

  @spec detect_sentiment(String.t()) :: String.t()
  defp detect_sentiment(text) do
    # Very basic sentiment detection
    positive_words = ["good", "great", "excellent", "amazing", "wonderful", "positive", "success"]
    negative_words = ["bad", "terrible", "awful", "negative", "failure", "poor", "disappointing"]

    text_lower = String.downcase(text)
    positive_count = Enum.count(positive_words, &String.contains?(text_lower, &1))
    negative_count = Enum.count(negative_words, &String.contains?(text_lower, &1))

    cond do
      positive_count > negative_count -> "positive"
      negative_count > positive_count -> "negative"
      true -> "neutral"
    end
  end

  @spec detect_language(String.t()) :: String.t()
  defp detect_language(text) do
    # Very basic language detection
    cond do
      String.match?(text, ~r/[áčďéěíňóřšťúůýž]/i) -> "cs"
      String.match?(text, ~r/[àâäçèéêëîïôùûü]/i) -> "fr"
      String.match?(text, ~r/[äöüß]/i) -> "de"
      true -> "en"
    end
  end
end
