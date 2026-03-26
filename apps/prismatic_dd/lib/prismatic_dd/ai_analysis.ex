defmodule PrismaticDd.AiAnalysis do
  @moduledoc """
  AI-powered analysis service for Due Diligence entities.

  Uses PrismaticOllama for local LLM inference with ETS-backed persistence.
  Provides async analysis generation with PubSub notification.
  """

  require Logger

  @ets_table :dd_ai_analysis_cache
  @default_model "qwen2.5-coder:7b"
  @analysis_ttl_ms 24 * 60 * 60 * 1000

  @doc "Initialize ETS table for analysis cache"
  def init do
    if :ets.whereis(@ets_table) == :undefined do
      :ets.new(@ets_table, [:named_table, :public, :set, read_concurrency: true])
    end

    :ok
  end

  @doc "Get cached analysis for an entity, or nil if not cached/expired"
  @spec get_analysis(String.t()) :: map() | nil
  def get_analysis(entity_id) do
    init()

    case :ets.lookup(@ets_table, entity_id) do
      [{^entity_id, analysis, timestamp}] ->
        if System.monotonic_time(:millisecond) - timestamp < @analysis_ttl_ms do
          analysis
        else
          :ets.delete(@ets_table, entity_id)
          nil
        end

      [] ->
        nil
    end
  end

  @doc "Store analysis result in ETS cache"
  @spec store_analysis(String.t(), map()) :: :ok
  def store_analysis(entity_id, analysis) do
    init()
    :ets.insert(@ets_table, {entity_id, analysis, System.monotonic_time(:millisecond)})
    :ok
  end

  @doc "Get all cached analyses"
  @spec get_all_analyses() :: map()
  def get_all_analyses do
    init()
    now = System.monotonic_time(:millisecond)

    :ets.tab2list(@ets_table)
    |> Enum.filter(fn {_id, _analysis, ts} -> now - ts < @analysis_ttl_ms end)
    |> Map.new(fn {id, analysis, _ts} -> {id, analysis} end)
  end

  @doc "Clear analysis for a specific entity"
  @spec clear_analysis(String.t()) :: :ok
  def clear_analysis(entity_id) do
    init()
    :ets.delete(@ets_table, entity_id)
    :ok
  end

  @doc """
  Analyze a single entity asynchronously.
  Sends result to the caller process via `{:ai_analysis_complete, entity_id, result}`.
  """
  @spec analyze_entity_async(map(), pid()) :: :ok
  def analyze_entity_async(entity, caller_pid) do
    Task.start(fn ->
      result = analyze_entity(entity)
      send(caller_pid, {:ai_analysis_complete, entity.id, result})
    end)

    :ok
  end

  @doc """
  Analyze multiple entities asynchronously.
  Sends `{:ai_bulk_analysis_complete, results}` when all done.
  """
  @spec analyze_entities_async([map()], pid()) :: :ok
  def analyze_entities_async(entities, caller_pid) do
    Task.start(fn ->
      results =
        entities
        |> Task.async_stream(
          fn entity -> {entity.id, analyze_entity(entity)} end,
          max_concurrency: 3,
          timeout: 30_000,
          on_timeout: :kill_task
        )
        |> Enum.reduce(%{}, fn
          {:ok, {id, result}}, acc -> Map.put(acc, id, result)
          {:exit, _reason}, acc -> acc
        end)

      send(caller_pid, {:ai_bulk_analysis_complete, results})
    end)

    :ok
  end

  @doc "Synchronously analyze a single entity"
  @spec analyze_entity(map()) :: map()
  def analyze_entity(entity) do
    case get_analysis(entity.id) do
      nil ->
        result = run_llm_analysis(entity)
        store_analysis(entity.id, result)
        result

      cached ->
        cached
    end
  end

  @doc "Force refresh analysis for an entity (ignores cache)"
  @spec refresh_entity(map()) :: map()
  def refresh_entity(entity) do
    clear_analysis(entity.id)
    result = run_llm_analysis(entity)
    store_analysis(entity.id, result)
    result
  end

  # Private: Execute the LLM analysis
  defp run_llm_analysis(entity) do
    prompt = build_analysis_prompt(entity)

    case call_ollama(prompt) do
      {:ok, content} ->
        %{
          entity_id: entity.id,
          entity_name: entity.name,
          content: content,
          model: @default_model,
          analyzed_at: DateTime.utc_now(),
          status: :complete,
          confidence: estimate_confidence(content)
        }

      {:error, reason} ->
        Logger.warning("AI analysis failed for entity #{entity.id}: #{inspect(reason)}")

        %{
          entity_id: entity.id,
          entity_name: entity.name,
          content: generate_fallback_analysis(entity),
          model: "fallback",
          analyzed_at: DateTime.utc_now(),
          status: :fallback,
          confidence: 0.3
        }
    end
  end

  defp call_ollama(prompt) do
    if Code.ensure_loaded?(PrismaticOllama) do
      try do
        case PrismaticOllama.chat(prompt, model: @default_model, temperature: 0.3) do
          {:ok, response} -> {:ok, response.content}
          error -> error
        end
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError, ErlangError] -> {:error, Exception.message(e)}
      end
    else
      {:error, :ollama_not_available}
    end
  end

  defp build_analysis_prompt(entity) do
    identifiers_text =
      entity.identifiers
      |> Enum.map(fn {k, v} -> "  - #{k}: #{v}" end)
      |> Enum.join("\n")

    analysis_text =
      case entity.analysis do
        a when is_map(a) and map_size(a) > 0 ->
          "\nExisting Analysis Data:\n" <> Jason.encode!(a, pretty: true)

        _ ->
          ""
      end

    """
    Analyze the following entity for a Due Diligence investigation.
    Provide a concise risk assessment and key findings summary.

    Entity: #{entity.name}
    Type: #{entity.type}
    Identifiers:
    #{identifiers_text}
    #{analysis_text}

    Provide your analysis in the following format:
    1. Risk Assessment (Low/Medium/High/Critical)
    2. Key Findings (3-5 bullet points)
    3. Digital Presence Summary
    4. Recommended Actions (2-3 items)

    Be concise and factual. Focus on due diligence risk factors.
    """
  end

  defp generate_fallback_analysis(entity) do
    platform_count = map_size(entity.identifiers)

    """
    ## Entity Analysis: #{entity.name}

    **Type**: #{String.capitalize(to_string(entity.type))}
    **Digital Presence**: #{platform_count} identifier(s) found

    ### Key Findings
    - Entity has #{platform_count} associated identifiers
    - #{if platform_count > 3, do: "Strong digital presence detected", else: "Limited digital presence"}
    - Manual verification recommended for comprehensive assessment

    ### Recommended Actions
    - Verify primary identifiers against authoritative sources
    - Cross-reference with OSINT databases
    - Conduct enhanced due diligence if risk indicators found

    *Note: This is a fallback analysis. Refresh when LLM service is available for detailed AI-powered assessment.*
    """
  end

  defp estimate_confidence(content) do
    word_count = content |> String.split() |> length()

    cond do
      word_count > 200 -> 0.85
      word_count > 100 -> 0.7
      word_count > 50 -> 0.55
      true -> 0.4
    end
  end
end
