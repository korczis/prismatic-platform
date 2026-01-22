defmodule Sparkline.Analysis.LLMJudgeV1 do
  @moduledoc """
  LLM Judge V1 for Engine v1.6 - Content coherence and genre detection.

  Provides deterministic judgments about content quality and type to support
  better decision-making in the 0.30-0.65 confidence range.

  ## Key Features
  - Deterministic via temperature=0 and content-based caching
  - Fast classification using Claude Haiku
  - Strict JSON schema output
  - Graceful fallback on API failure

  ## Output Schema
  ```json
  {
    "coherence": "coherent|weak|nonsense|spam",
    "genre": "insight|reflection|how_to|announcement|story|rant|other",
    "tier1_specificity_ok": true,
    "notes": "internal only"
  }
  ```
  """

  require Logger

  @claude_api_url "https://api.anthropic.com/v1/messages"
  @claude_model "claude-3-haiku-20240307"
  @timeout 5000
  # 24 hours
  @cache_ttl_seconds 86_400
  # Deterministic
  @temperature 0

  @type judgment :: %{
          coherence: String.t(),
          genre: String.t(),
          tier1_specificity_ok: boolean(),
          notes: String.t()
        }

  @doc """
  Judge content for coherence, genre, and Tier 1 specificity.

  Returns cached result if available, otherwise makes deterministic API call.

  ## Parameters
  - `content`: The text content to judge
  - `opts`: Optional parameters (tier1_items for specificity check)

  ## Returns
  - `{:ok, judgment}` with coherence, genre, tier1_specificity_ok, notes
  - `{:error, reason}` on failure (caller should use fallback)
  """
  @spec judge(String.t(), keyword()) :: {:ok, judgment()} | {:error, term()}
  def judge(content, opts \\ [])

  def judge(content, opts) when is_binary(content) do
    # Quick validation
    cond do
      String.trim(content) == "" ->
        {:ok,
         %{
           coherence: "nonsense",
           genre: "other",
           tier1_specificity_ok: false,
           notes: "Empty content"
         }}

      byte_size(content) > 100_000 ->
        {:ok,
         %{
           coherence: "weak",
           genre: "other",
           tier1_specificity_ok: false,
           notes: "Content too long"
         }}

      true ->
        judge_with_cache(content, opts)
    end
  end

  def judge(_, _), do: {:error, :invalid_input}

  # Private functions

  defp judge_with_cache(content, opts) do
    # Generate deterministic cache key from content
    cache_key = generate_cache_key(content, opts)

    # Check cache first
    case get_cached_judgment(cache_key) do
      {:ok, cached} ->
        Logger.debug("LLMJudgeV1: Cache hit for #{cache_key}")
        {:ok, cached}

      :miss ->
        # Make API call with deterministic settings
        api_key = get_api_key()

        if is_nil(api_key) do
          Logger.warning("LLMJudgeV1: API key not configured, using fallback")
          fallback_judgment(content, opts)
        else
          tier1_items = Keyword.get(opts, :tier1_items, [])
          prompt = build_judgment_prompt(content, tier1_items)

          case make_deterministic_request(prompt, api_key, cache_key) do
            {:ok, response} ->
              case parse_judgment_response(response) do
                {:ok, judgment} ->
                  # Cache the result
                  cache_judgment(cache_key, judgment)
                  {:ok, judgment}

                {:error, reason} ->
                  Logger.error("LLMJudgeV1: Failed to parse response: #{inspect(reason)}")
                  fallback_judgment(content, opts)
              end

            {:error, reason} ->
              Logger.error("LLMJudgeV1: API error: #{inspect(reason)}")
              fallback_judgment(content, opts)
          end
        end
    end
  end

  defp generate_cache_key(content, opts) do
    # Include tier1_items in cache key if present
    tier1_str = opts |> Keyword.get(:tier1_items, []) |> Jason.encode!()
    combined = content <> "|v1.6.1|" <> tier1_str

    :crypto.hash(:sha256, combined)
    |> Base.encode16()
    # Use first 16 chars of hash
    |> String.slice(0, 16)
  end

  defp get_cached_judgment(cache_key) do
    table_name = :llm_judge_cache

    # Ensure table exists
    ensure_cache_table(table_name)

    case :ets.lookup(table_name, cache_key) do
      [{^cache_key, judgment, expiry}] ->
        if System.system_time(:second) < expiry do
          {:ok, judgment}
        else
          # Expired, delete and miss
          :ets.delete(table_name, cache_key)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp cache_judgment(cache_key, judgment) do
    table_name = :llm_judge_cache
    ensure_cache_table(table_name)

    expiry = System.system_time(:second) + @cache_ttl_seconds
    :ets.insert(table_name, {cache_key, judgment, expiry})
    :ok
  end

  defp ensure_cache_table(table_name) do
    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _tid ->
        :ok
    end
  end

  defp build_judgment_prompt(content, tier1_items) do
    # Truncate content for efficiency
    truncated =
      if String.length(content) > 800 do
        String.slice(content, 0, 800) <> "..."
      else
        content
      end

    # Format tier1 items if present
    tier1_section =
      if Enum.empty?(tier1_items) do
        "No Tier 1 counterfactuals provided."
      else
        items =
          tier1_items
          |> Enum.take(3)
          |> Enum.map(fn item -> "- #{item}" end)
          |> Enum.join("\n")

        "Tier 1 Counterfactuals to evaluate:\n#{items}"
      end

    """
    Analyze this content for coherence, genre, and specificity.

    Content:
    ---
    #{truncated}
    ---

    #{tier1_section}

    CLASSIFICATION RULES:

    1. COHERENCE:
    - "coherent": Clear message, logical flow, understandable purpose
    - "weak": Some meaning but confused, rambling, or unclear
    - "nonsense": Random text, keyboard mashing, no meaning
    - "spam": Promotional, scammy, or manipulative content

    2. GENRE:
    - "insight": Thoughtful observation, analysis, or learning
    - "reflection": Personal experience, journey, or realization
    - "how_to": Tutorial, guide, instructions, tips
    - "announcement": News, updates, launches, events
    - "story": Narrative, case study, customer story
    - "rant": Complaint, criticism, venting
    - "other": Doesn't fit clear genre

    3. TIER1_SPECIFICITY_OK:
    - true: Tier 1 advice is specific and actionable (or no Tier 1 present)
    - false: Tier 1 contains generic advice like "use numbers", "add emojis", "post at 7am"

    Respond with ONLY this JSON structure:
    {
      "coherence": "coherent|weak|nonsense|spam",
      "genre": "insight|reflection|how_to|announcement|story|rant|other",
      "tier1_specificity_ok": true/false,
      "notes": "Brief internal note about the judgment"
    }

    Be strict about coherence - if you're unsure, choose "weak" not "coherent".
    """
  end

  defp make_deterministic_request(prompt, api_key, cache_key) do
    headers = [
      {"x-api-key", api_key},
      {"anthropic-version", "2023-06-01"},
      {"content-type", "application/json"}
    ]

    body = %{
      model: @claude_model,
      max_tokens: 200,
      # Deterministic
      temperature: @temperature,
      # Note: Anthropic doesn't support seed parameter yet, but temperature=0 is deterministic
      messages: [
        %{
          role: "user",
          content: prompt
        }
      ],
      metadata: %{
        # Include cache key for debugging/tracing
        user_id: "llm_judge_v1_#{cache_key}"
      }
    }

    case Req.post(@claude_api_url, json: body, headers: headers, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}

      {:ok, %{status: status, body: body}} ->
        {:error, "API returned #{status}: #{inspect(body)}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_judgment_response(response) do
    try do
      content = get_in(response, ["content", Access.at(0), "text"]) || ""

      case extract_json(content) do
        {:ok, parsed} ->
          {:ok, normalize_judgment(parsed)}

        {:error, _} ->
          {:error, "Failed to extract JSON from response"}
      end
    rescue
      error ->
        {:error, error}
    end
  end

  defp extract_json(text) do
    case Regex.run(~r/\{[^{}]*(?:\{[^{}]*\}[^{}]*)*\}/s, text) do
      [json_str] ->
        Jason.decode(json_str)

      _ ->
        {:error, "No JSON found"}
    end
  end

  defp normalize_judgment(parsed) do
    %{
      coherence: validate_coherence(parsed["coherence"]),
      genre: validate_genre(parsed["genre"]),
      tier1_specificity_ok: parsed["tier1_specificity_ok"] == true,
      notes: parsed["notes"] || "No notes"
    }
  end

  defp validate_coherence(value) when value in ["coherent", "weak", "nonsense", "spam"], do: value
  # Conservative default
  defp validate_coherence(_), do: "weak"

  defp validate_genre(value)
       when value in ["insight", "reflection", "how_to", "announcement", "story", "rant", "other"],
       do: value

  defp validate_genre(_), do: "other"

  defp fallback_judgment(content, opts) do
    # Simple heuristic fallback
    words = content |> String.downcase() |> String.split(~r/\s+/, trim: true)
    word_count = length(words)

    # Check for common insight/reflection keywords
    insight_keywords =
      ~w(learned realized discovered insight perspective understand growth journey experience reflection thought)

    has_insight_words = Enum.any?(words, &(&1 in insight_keywords))

    # Check for how-to keywords
    howto_keywords = ~w(how steps guide tutorial tips trick method process way)
    has_howto_words = Enum.any?(words, &(&1 in howto_keywords))

    # Detect coherence via sentence structure
    sentences = String.split(content, ~r/[.!?]+/, trim: true)

    avg_sentence_length =
      if length(sentences) > 0 do
        word_count / length(sentences)
      else
        word_count
      end

    coherence =
      cond do
        word_count < 10 -> "nonsense"
        # Run-on sentences
        avg_sentence_length > 50 -> "weak"
        # Too choppy
        avg_sentence_length < 3 -> "nonsense"
        # Conservative
        true -> "weak"
      end

    genre =
      cond do
        has_insight_words -> "insight"
        has_howto_words -> "how_to"
        true -> "other"
      end

    # Check Tier 1 if provided
    tier1_items = Keyword.get(opts, :tier1_items, [])

    tier1_ok =
      not Enum.any?(tier1_items, fn item ->
        String.contains?(String.downcase(item), ["use numbers", "add emojis", "7am", "post at"])
      end)

    {:ok,
     %{
       coherence: coherence,
       genre: genre,
       tier1_specificity_ok: tier1_ok,
       notes: "Fallback heuristic judgment"
     }}
  end

  defp get_api_key do
    System.get_env("CLAUDE_API_KEY") ||
      System.get_env("ANTHROPIC_API_KEY") ||
      Application.get_env(:sparkline, :claude_api_key) ||
      Application.get_env(:sparkline, :anthropic_api_key)
  end
end
