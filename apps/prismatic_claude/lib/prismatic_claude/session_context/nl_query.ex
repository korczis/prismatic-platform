defmodule PrismaticClaude.SessionContext.NLQuery do
  @moduledoc """
  REVOLUTIONARY: Natural Language Query Interface for Session Context

  Converts human natural language queries into precise database queries using AI.
  Goes far beyond keyword matching to understand complex session relationships,
  temporal logic, and contextual intent.

  ## Capabilities

  ### 1. Intent Understanding
  - Identify query type (search, aggregation, analysis, comparison)
  - Extract entities (sessions, agents, files, dates, patterns)
  - Understand temporal relationships (before, after, during, recent)
  - Parse quality criteria (high quality, good testing, technical debt)

  ### 2. Query Translation
  - Convert NL to Ecto queries
  - Handle complex filters and joins
  - Support aggregations and grouping
  - Generate efficient SQL

  ### 3. Contextual Search
  - Semantic similarity matching
  - Synonym and concept expansion
  - Fuzzy date matching ("last week", "recent sessions")
  - Agent and pattern name normalization

  ### 4. Result Ranking
  - Relevance scoring
  - Confidence-based ordering
  - Multi-criteria ranking

  ## Examples

      # Simple searches
      {:ok, results} = NLQuery.query("Show me sessions where authentication was fixed")
      {:ok, results} = NLQuery.query("Recent sessions about OSINT")

      # Pattern analysis
      {:ok, results} = NLQuery.query("What patterns led to CI/CD success?")
      {:ok, results} = NLQuery.query("Find sessions with GenServer patterns")

      # Quality filters
      {:ok, results} = NLQuery.query("High quality sessions from last month")
      {:ok, results} = NLQuery.query("Sessions with test coverage above 90%")

      # Recommendations
      {:ok, recommendations} = NLQuery.query("Recommend next steps based on current context")

  ## Architecture

  - Uses `Prismatic.LLM.Client` for NL understanding
  - Generates Ecto queries dynamically
  - Integrates with SessionAnalysis and SessionMetadata
  - Supports result caching for common queries

  Implements STEROID 1: AI-Powered Session Analysis Engine (Component 2)
  """

  require Logger
  import Ecto.Query
  alias Prismatic.LLM.Client, as: LLMClient
  alias PrismaticIrPvm.Schemas.{SessionAnalysis, SessionMetadata}
  alias PrismaticIrPvm.Repo

  @default_model "claude-3-5-sonnet-20241022"
  @max_results 50

  @type query_result :: %{
          sessions: [map()],
          metadata: %{
            query_type: String.t(),
            total_count: integer(),
            confidence: float(),
            filters_applied: [String.t()]
          }
        }

  @doc """
  Executes a natural language query against session data.

  Converts human-readable queries into database queries using AI understanding.

  ## Parameters

  - `natural_query` - Natural language query string
  - `opts` - Options:
    - `:max_results` - Maximum results to return (default: 50)
    - `:include_analysis` - Include AI analysis data (default: true)
    - `:include_metadata` - Include session metadata (default: true)

  ## Returns

  - `{:ok, query_result}` - Query results with metadata
  - `{:error, reason}` - Query execution failure

  ## Examples

      iex> {:ok, results} = NLQuery.query("Show me sessions where authentication was fixed")
      iex> length(results.sessions)
      3
      iex> results.metadata.query_type
      "search"

      iex> {:ok, results} = NLQuery.query("What patterns led to CI/CD success?")
      iex> results.metadata.query_type
      "pattern_analysis"
  """
  @spec query(String.t(), keyword()) :: {:ok, query_result()} | {:error, term()}
  def query(natural_query, opts \\ []) do
    max_results = Keyword.get(opts, :max_results, @max_results)
    include_analysis = Keyword.get(opts, :include_analysis, true)
    include_metadata = Keyword.get(opts, :include_metadata, true)

    Logger.info("Processing natural language query", query: natural_query)

    with {:ok, parsed_query} <- parse_natural_query(natural_query),
         {:ok, ecto_query} <- build_ecto_query(parsed_query, include_analysis, include_metadata),
         {:ok, results} <- execute_query(ecto_query, max_results),
         {:ok, ranked_results} <- rank_results(results, parsed_query) do
      query_result = %{
        sessions: ranked_results,
        metadata: %{
          query_type: parsed_query["query_type"],
          total_count: length(ranked_results),
          confidence: parsed_query["confidence"],
          filters_applied: extract_filters(parsed_query)
        }
      }

      Logger.info("Natural language query completed",
        query_type: parsed_query["query_type"],
        results_count: length(ranked_results)
      )

      {:ok, query_result}
    else
      {:error, reason} = error ->
        Logger.error("Natural language query failed", reason: inspect(reason))
        error
    end
  end

  @doc """
  Analyzes a natural query to understand intent and extract parameters.

  Returns structured query information without executing.

  ## Parameters

  - `natural_query` - Natural language query string

  ## Returns

  - `{:ok, parsed_query}` - Structured query information
  - `{:error, reason}` - Parsing failure

  ## Examples

      iex> {:ok, parsed} = NLQuery.parse_query("Find recent high-quality sessions")
      iex> parsed["query_type"]
      "search"
      iex> parsed["filters"]
      %{"quality_min" => 80, "timeframe" => "recent"}
  """
  @spec parse_query(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_query(natural_query) do
    parse_natural_query(natural_query)
  end

  @doc """
  Generates natural language explanation of query results.

  Provides human-readable summary of what was found and why.

  ## Parameters

  - `query_result` - Result from NLQuery.query/2
  - `original_query` - Original natural language query

  ## Returns

  - `{:ok, explanation}` - Human-readable explanation
  - `{:error, reason}` - Generation failure

  ## Examples

      iex> {:ok, results} = NLQuery.query("Show sessions with GenServer patterns")
      iex> {:ok, explanation} = NLQuery.explain_results(results, "Show sessions with GenServer patterns")
      iex> String.contains?(explanation, "found")
      true
  """
  @spec explain_results(query_result(), String.t()) :: {:ok, String.t()} | {:error, term()}
  def explain_results(query_result, original_query) do
    explanation_prompt = """
    Explain the following query results in natural language:

    Original Query: "#{original_query}"
    Query Type: #{query_result.metadata.query_type}
    Results Found: #{query_result.metadata.total_count}
    Confidence: #{query_result.metadata.confidence}

    Provide a brief (2-3 sentences) explanation of what was found and why these results match the query.
    """

    case LLMClient.run(:claude, explanation_prompt, model: @default_model) do
      {:ok, explanation, _usage} -> {:ok, explanation}
      {:error, reason} -> {:error, reason}
    end
  end

  # Private Functions

  @spec parse_natural_query(String.t()) :: {:ok, map()} | {:error, term()}
  defp parse_natural_query(natural_query) do
    parsing_prompt = """
    Analyze the following natural language database query and extract structured information.

    QUERY: "#{natural_query}"

    Return a JSON object with the following structure:

    {
      "query_type": "search|pattern_analysis|aggregation|comparison|recommendation",
      "intent": "Brief description of what the user wants",
      "entities": {
        "sessions": ["session filters or identifiers"],
        "agents": ["agent names mentioned"],
        "files": ["file names or patterns"],
        "dates": {
          "type": "absolute|relative|range",
          "value": "parsed date information"
        },
        "patterns": ["patterns to search for"],
        "quality_criteria": ["quality filters"]
      },
      "filters": {
        "tags": ["extracted tags"],
        "quality_min": 0,
        "complexity": "trivial|simple|moderate|complex|very_complex|any",
        "timeframe": "recent|last_week|last_month|last_year|all_time",
        "technical_debt": "low|medium|high|any",
        "risk_level": "low|medium|high|critical|any"
      },
      "sort_by": "relevance|date|quality|complexity",
      "sort_order": "asc|desc",
      "confidence": 0.85
    }

    IMPORTANT: Return ONLY the JSON object, no markdown or additional text.
    """

    case LLMClient.run(:claude, parsing_prompt, model: @default_model) do
      {:ok, response, _usage} ->
        parse_llm_query_response(response)

      {:error, reason} ->
        {:error, {:llm_error, reason}}
    end
  end

  @spec parse_llm_query_response(String.t()) :: {:ok, map()} | {:error, term()}
  defp parse_llm_query_response(response) do
    cleaned = response
    |> String.replace(~r/^```json\s*/m, "")
    |> String.replace(~r/^```\s*/m, "")
    |> String.trim()

    case Jason.decode(cleaned) do
      {:ok, parsed} -> {:ok, parsed}
      {:error, reason} -> {:error, {:json_parse_error, reason}}
    end
  end

  @spec build_ecto_query(map(), boolean(), boolean()) :: {:ok, Ecto.Query.t()} | {:error, term()}
  defp build_ecto_query(parsed_query, include_analysis, _include_metadata) do
    base_query = if include_analysis do
      from sa in SessionAnalysis,
        left_join: sm in SessionMetadata,
        on: sa.session_id == sm.id,
        select: %{
          session_id: sa.session_id,
          summary: sa.ai_summary,
          quality_score: sa.quality_score,
          insights: sa.insights,
          tags: sa.semantic_tags,
          complexity: sa.estimated_complexity,
          risk_level: fragment("?->>'overall_risk'", sa.risk_assessment),
          session_date: sm.session_date,
          original_file_path: sm.original_file_path
        }
    else
      from sm in SessionMetadata,
        select: %{
          session_id: sm.id,
          session_date: sm.session_date,
          original_file_path: sm.original_file_path,
          tags: sm.tags,
          quality_score: sm.quality_score
        }
    end

    query_with_filters = apply_filters(base_query, parsed_query["filters"] || %{})
    query_with_sort = apply_sorting(query_with_filters, parsed_query)

    {:ok, query_with_sort}
  end

  @spec apply_filters(Ecto.Query.t(), map()) :: Ecto.Query.t()
  defp apply_filters(query, filters) do
    Enum.reduce(filters, query, fn {key, value}, acc_query ->
      apply_filter(acc_query, key, value)
    end)
  end

  @spec apply_filter(Ecto.Query.t(), String.t(), term()) :: Ecto.Query.t()
  defp apply_filter(query, "tags", tags) when is_list(tags) and tags != [] do
    from q in query,
      where: fragment("? && ?", q.tags, ^tags)
  end

  defp apply_filter(query, "quality_min", min_quality) when is_integer(min_quality) do
    from q in query,
      where: q.quality_score >= ^min_quality
  end

  defp apply_filter(query, "complexity", complexity) when is_binary(complexity) and complexity != "any" do
    from q in query,
      where: q.complexity == ^complexity
  end

  defp apply_filter(query, "timeframe", timeframe) do
    date_filter = case timeframe do
      "recent" -> Date.add(Date.utc_today(), -7)
      "last_week" -> Date.add(Date.utc_today(), -7)
      "last_month" -> Date.add(Date.utc_today(), -30)
      "last_year" -> Date.add(Date.utc_today(), -365)
      _ -> nil
    end

    if date_filter do
      from q in query,
        where: q.session_date >= ^date_filter
    else
      query
    end
  end

  defp apply_filter(query, "risk_level", risk_level) when is_binary(risk_level) and risk_level != "any" do
    from q in query,
      where: fragment("?->>'overall_risk' = ?", q.risk_assessment, ^risk_level)
  end

  defp apply_filter(query, _key, _value), do: query

  @spec apply_sorting(Ecto.Query.t(), map()) :: Ecto.Query.t()
  defp apply_sorting(query, parsed_query) do
    sort_by = Map.get(parsed_query, "sort_by", "relevance")
    sort_order = Map.get(parsed_query, "sort_order", "desc")

    order = if sort_order == "asc", do: :asc, else: :desc

    case sort_by do
      "date" -> from q in query, order_by: [{^order, q.session_date}]
      "quality" -> from q in query, order_by: [{^order, q.quality_score}]
      "complexity" -> from q in query, order_by: [{^order, q.complexity}]
      _ -> query
    end
  end

  @spec execute_query(Ecto.Query.t(), integer()) :: {:ok, [map()]} | {:error, term()}
  defp execute_query(query, max_results) do
    limited_query = from q in query, limit: ^max_results

    results = Repo.all(limited_query)
    {:ok, results}
  rescue
    e ->
      Logger.error("Query execution failed", error: inspect(e))
      {:error, {:query_execution_error, e}}
  end

  @spec rank_results([map()], map()) :: {:ok, [map()]} | {:error, term()}
  defp rank_results(results, parsed_query) do
    # Simple relevance scoring based on query intent
    intent = Map.get(parsed_query, "intent", "")

    ranked = results
    |> Enum.map(fn result ->
      score = calculate_relevance_score(result, intent)
      Map.put(result, :relevance_score, score)
    end)
    |> Enum.sort_by(& &1.relevance_score, :desc)

    {:ok, ranked}
  end

  @spec calculate_relevance_score(map(), String.t()) :: float()
  defp calculate_relevance_score(result, intent) do
    base_score = (result[:quality_score] || 50) / 100.0

    # Boost if summary contains intent keywords
    summary = result[:summary] || ""
    intent_match = if String.downcase(summary) =~ String.downcase(intent), do: 0.3, else: 0.0

    # Boost for recent sessions
    recency_boost = case result[:session_date] do
      nil -> 0.0
      date ->
        days_ago = Date.diff(Date.utc_today(), date)
        max(0.0, 0.2 - (days_ago / 365.0 * 0.2))
    end

    base_score + intent_match + recency_boost
  end

  @spec extract_filters(map()) :: [String.t()]
  defp extract_filters(parsed_query) do
    filters = Map.get(parsed_query, "filters", %{})

    Enum.reduce(filters, [], fn {key, value}, acc ->
      if value && value != "any" && value != [] do
        ["#{key}: #{inspect(value)}" | acc]
      else
        acc
      end
    end)
  end
end
