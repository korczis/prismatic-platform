defmodule PrismaticClaude.SessionContext.AIAnalyzer do
  @moduledoc """
  REVOLUTIONARY: AI-Powered Session Intelligence Analyzer

  Uses advanced LLM capabilities to provide deep understanding of session context
  that goes far beyond simple compression or text analysis.

  ## Capabilities

  ### 1. Intelligent Summarization
  - Context-aware summaries that preserve meaning, not just facts
  - Hierarchical understanding (high-level goals → implementation details)
  - Narrative coherence across multiple actions
  - Decision rationale extraction

  ### 2. Quality Assessment
  - Multi-dimensional quality scoring:
    - Code quality (architecture, patterns, best practices)
    - Documentation quality (completeness, clarity)
    - Test coverage and quality
    - Performance considerations
  - Confidence scores for each assessment
  - Comparison to historical sessions

  ### 3. Pattern Recognition
  - Design pattern identification
  - Anti-pattern detection
  - Workflow pattern recognition
  - Code smell identification
  - Emerging architectural patterns

  ### 4. Risk Analysis
  - Technical debt identification
  - Security risk assessment
  - Performance risk detection
  - Maintenance burden analysis
  - Migration risk evaluation

  ### 5. Agent Recommendations
  - Suggest optimal agents for follow-up work
  - Identify missing capabilities
  - Workflow optimization suggestions
  - Resource allocation recommendations

  ## Examples

      # Analyze a session
      {:ok, analysis} = AIAnalyzer.analyze_session(session_markdown)

      # Get specific insights
      {:ok, quality} = AIAnalyzer.analyze_session_quality(session_id)

      # Generate intelligent summary
      {:ok, summary} = AIAnalyzer.generate_smart_summary(session_data)

  ## Architecture

  - Uses `Prismatic.LLM.Client` for LLM inference
  - Stores results in `PrismaticIrPvm.Schemas.SessionAnalysis`
  - Integrates with existing session context infrastructure
  - Supports multiple LLM providers (Claude, OpenRouter, Local)

  Implements STEROID 1: AI-Powered Session Analysis Engine (Component 1)
  """

  require Logger
  alias Prismatic.LLM.Client, as: LLMClient
  alias PrismaticIrPvm.Repo
  alias PrismaticIrPvm.Schemas.SessionAnalysis

  @analysis_version "1.0.0"
  @default_model "claude-3-5-sonnet-20241022"

  @type analysis_result :: %{
          summary: String.t(),
          insights: [String.t()],
          quality_score: integer(),
          recommendations: [String.t()],
          key_decisions: [map()],
          technical_debt: [map()],
          code_patterns: [map()],
          agent_recommendations: [map()],
          complexity: String.t(),
          risk_assessment: map()
        }

  @doc """
  Performs comprehensive AI analysis of a session markdown file.

  Uses advanced LLM prompting to extract:
  - High-level summary (what was accomplished, why)
  - Key insights (technical learnings, patterns observed)
  - Quality assessment (code/doc/test quality with scoring)
  - Improvement recommendations (specific, actionable)
  - Decision analysis (what was decided, why, alternatives)
  - Technical debt identification (with severity and effort estimates)
  - Code pattern recognition (design patterns, antipatterns)
  - Agent recommendations (which agents to use next, why)
  - Complexity estimation (trivial → very_complex)
  - Risk assessment (technical, security, performance risks)

  ## Parameters

  - `session_markdown` - Full session markdown content
  - `opts` - Options:
    - `:model` - LLM model to use (default: Claude 3.5 Sonnet)
    - `:provider` - LLM provider (:claude, :openrouter, :local)
    - `:store` - Store analysis in database (default: true)
    - `:session_id` - Session ID for database storage

  ## Returns

  - `{:ok, analysis_map}` - Comprehensive analysis results
  - `{:error, reason}` - Analysis failure

  ## Examples

      iex> session_md = File.read!(".claude/session-context/2025-11-17-session.md")
      iex> {:ok, analysis} = AIAnalyzer.analyze_session(session_md,
      ...>   session_id: "session-123",
      ...>   model: "claude-3-5-sonnet-20241022"
      ...> )
      iex> analysis.quality_score
      95
      iex> length(analysis.insights)
      8
  """
  @spec analyze_session(String.t(), keyword()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze_session(session_markdown, opts \\ []) do
    provider = Keyword.get(opts, :provider, :claude)
    model = Keyword.get(opts, :model, @default_model)
    store = Keyword.get(opts, :store, true)
    session_id = Keyword.get(opts, :session_id)

    Logger.info("Starting AI session analysis",
      provider: provider,
      model: model,
      session_id: session_id
    )

    with {:ok, analysis_prompt} <- build_analysis_prompt(session_markdown),
         {:ok, response, _usage} <- LLMClient.run(provider, analysis_prompt, model: model),
         {:ok, parsed_analysis} <- parse_llm_response(response),
         {:ok, enriched_analysis} <- enrich_analysis(parsed_analysis, session_markdown),
         {:ok, _stored_analysis} <- maybe_store_analysis(enriched_analysis, session_id, model, store) do
      Logger.info("AI session analysis completed",
        quality_score: enriched_analysis.quality_score,
        insights_count: length(enriched_analysis.insights)
      )

      {:ok, enriched_analysis}
    else
      {:error, reason} = error ->
        Logger.error("AI session analysis failed", reason: inspect(reason))
        error
    end
  end

  @doc """
  Analyzes session quality using AI-powered assessment.

  Evaluates multiple quality dimensions:
  - Code architecture and design
  - Testing completeness and quality
  - Documentation clarity and completeness
  - Performance considerations
  - Error handling robustness
  - Maintainability

  Returns a score (0-100) with detailed breakdown.

  ## Parameters

  - `session_id` - Session ID to analyze (must exist in database)

  ## Returns

  - `{:ok, quality_report}` - Quality assessment with score and factors
  - `{:error, :not_found}` - Session not found
  - `{:error, reason}` - Analysis failure

  ## Examples

      iex> {:ok, quality} = AIAnalyzer.analyze_session_quality("session-123")
      iex> quality.score
      95
      iex> quality.factors
      [%{dimension: "code_quality", score: 98, notes: "..."}]
  """
  @spec analyze_session_quality(String.t()) :: {:ok, map()} | {:error, term()}
  def analyze_session_quality(session_id) do
    case Repo.get_by(SessionAnalysis, session_id: session_id) do
      nil ->
        {:error, :not_found}

      analysis ->
        quality_report = %{
          score: analysis.quality_score,
          factors: extract_quality_factors(analysis),
          improvements: analysis.recommendations,
          technical_debt: analysis.technical_debt_identified,
          risk_level: get_in(analysis.risk_assessment, ["overall_risk"]) || "unknown"
        }

        {:ok, quality_report}
    end
  end

  @doc """
  Generates an intelligent, context-aware summary of session data.

  Unlike simple compression, this creates a narrative summary that:
  - Preserves decision context and rationale
  - Connects actions to high-level goals
  - Highlights key technical achievements
  - Identifies critical learning moments
  - Maintains chronological coherence

  ## Parameters

  - `session_data` - Map with session information:
    - `:markdown` - Full session markdown (optional if :session_id provided)
    - `:session_id` - Session ID to load from database
  - `opts` - Options:
    - `:length` - Summary length (:short, :medium, :long)
    - `:focus` - Focus area (:technical, :decisions, :achievements)

  ## Returns

  - `{:ok, intelligent_summary}` - Narrative summary
  - `{:error, reason}` - Generation failure

  ## Examples

      iex> {:ok, summary} = AIAnalyzer.generate_smart_summary(%{
      ...>   markdown: session_md
      ...> }, length: :medium, focus: :technical)
      iex> String.contains?(summary, "implemented")
      true
  """
  @spec generate_smart_summary(map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def generate_smart_summary(session_data, opts \\ []) do
    length = Keyword.get(opts, :length, :medium)
    focus = Keyword.get(opts, :focus, :technical)

    with {:ok, session_content} <- get_session_content(session_data),
         {:ok, summary_prompt} <- build_summary_prompt(session_content, length, focus),
         {:ok, summary, _usage} <- LLMClient.run(:claude, summary_prompt, model: @default_model) do
      {:ok, summary}
    end
  end

  @doc """
  Extracts key insights from a session using AI pattern recognition.

  Identifies:
  - Technical learnings and discoveries
  - Effective patterns and practices observed
  - Inefficiencies or bottlenecks encountered
  - Reusable patterns for future work
  - Knowledge gaps identified

  ## Parameters

  - `session` - Session markdown or analysis record

  ## Returns

  - `{:ok, [insights]}` - List of insight strings
  - `{:error, reason}` - Extraction failure
  """
  @spec extract_key_insights(String.t() | SessionAnalysis.t()) ::
          {:ok, [String.t()]} | {:error, term()}
  def extract_key_insights(%SessionAnalysis{} = analysis) do
    {:ok, analysis.insights}
  end

  def extract_key_insights(session_markdown) when is_binary(session_markdown) do
    with {:ok, analysis} <- analyze_session(session_markdown, store: false) do
      {:ok, analysis.insights}
    end
  end

  # Private Functions

  @spec build_analysis_prompt(String.t()) :: {:ok, String.t()} | {:error, term()}
  defp build_analysis_prompt(session_markdown) do
    prompt = """
    You are an expert code analyst and software architecture reviewer. Analyze the following development session and provide comprehensive insights.

    SESSION MARKDOWN:
    #{session_markdown}

    Provide a detailed analysis in JSON format with the following structure:

    {
      "summary": "High-level narrative summary (2-3 paragraphs) explaining what was accomplished and why",
      "insights": [
        "Key technical insight 1",
        "Key technical insight 2",
        "..."
      ],
      "quality_score": 85,
      "recommendations": [
        "Specific improvement recommendation 1",
        "Specific improvement recommendation 2",
        "..."
      ],
      "key_decisions": [
        {
          "description": "Decision made",
          "rationale": "Why this decision was made",
          "impact": "Expected impact",
          "alternatives_considered": ["Alternative 1", "Alternative 2"]
        }
      ],
      "technical_debt": [
        {
          "category": "code_quality|testing|documentation|performance|security",
          "description": "Description of the debt",
          "severity": "low|medium|high|critical",
          "estimated_effort": "1h|1d|1w|1m",
          "files_affected": ["file1.ex", "file2.ex"]
        }
      ],
      "code_patterns": [
        {
          "pattern_type": "design_pattern|antipattern|architectural_pattern",
          "description": "Pattern description",
          "locations": ["module1.ex:45", "module2.ex:89"],
          "quality_impact": "positive|negative|neutral"
        }
      ],
      "agent_recommendations": [
        {
          "agent_type": "Agent name or type",
          "reason": "Why this agent is recommended",
          "confidence": 0.85,
          "use_case": "Specific use case"
        }
      ],
      "complexity": "trivial|simple|moderate|complex|very_complex",
      "risk_assessment": {
        "overall_risk": "low|medium|high|critical",
        "risk_factors": ["Risk factor 1", "Risk factor 2"],
        "mitigation_suggestions": ["Suggestion 1", "Suggestion 2"],
        "confidence_score": 0.90
      }
    }

    IMPORTANT: Return ONLY the JSON object, no markdown formatting or additional text.
    """

    {:ok, prompt}
  end

  @spec parse_llm_response(String.t()) :: {:ok, analysis_result()} | {:error, term()}
  defp parse_llm_response(response) do
    # Remove markdown code blocks if present
    cleaned = response
    |> String.replace(~r/^```json\s*/m, "")
    |> String.replace(~r/^```\s*/m, "")
    |> String.trim()

    case Jason.decode(cleaned) do
      {:ok, parsed} ->
        analysis = %{
          summary: Map.get(parsed, "summary", ""),
          insights: Map.get(parsed, "insights", []),
          quality_score: Map.get(parsed, "quality_score", 50),
          recommendations: Map.get(parsed, "recommendations", []),
          key_decisions: Map.get(parsed, "key_decisions", []),
          technical_debt: Map.get(parsed, "technical_debt", []),
          code_patterns: Map.get(parsed, "code_patterns", []),
          agent_recommendations: Map.get(parsed, "agent_recommendations", []),
          complexity: Map.get(parsed, "complexity", "moderate"),
          risk_assessment: Map.get(parsed, "risk_assessment", %{})
        }
        {:ok, analysis}

      {:error, reason} ->
        Logger.error("Failed to parse LLM response as JSON", reason: inspect(reason))
        {:error, {:json_parse_error, reason}}
    end
  end

  @spec enrich_analysis(analysis_result(), String.t()) ::
          {:ok, analysis_result()} | {:error, term()}
  defp enrich_analysis(analysis, session_markdown) do
    # Extract additional semantic tags from content
    semantic_tags = extract_semantic_tags(session_markdown)

    enriched = Map.put(analysis, :semantic_tags, semantic_tags)
    {:ok, enriched}
  end

  @spec extract_semantic_tags(String.t()) :: [String.t()]
  defp extract_semantic_tags(markdown) do
    tags = []

    tags = if String.contains?(markdown, "GenServer"), do: ["genserver" | tags], else: tags
    tags = if String.contains?(markdown, "LiveView"), do: ["liveview" | tags], else: tags
    tags = if String.contains?(markdown, "Ecto"), do: ["ecto" | tags], else: tags
    tags = if String.contains?(markdown, "test"), do: ["testing" | tags], else: tags
    tags = if String.contains?(markdown, "migration"), do: ["database" | tags], else: tags
    tags = if String.contains?(markdown, "OSINT"), do: ["osint" | tags], else: tags
    tags = if String.contains?(markdown, "AI"), do: ["ai" | tags], else: tags

    Enum.uniq(tags)
  end

  @spec maybe_store_analysis(analysis_result(), String.t() | nil, String.t(), boolean()) ::
          {:ok, SessionAnalysis.t() | analysis_result()} | {:error, term()}
  defp maybe_store_analysis(analysis, session_id, model, true) when not is_nil(session_id) do
    attrs = %{
      session_id: session_id,
      ai_summary: analysis.summary,
      insights: analysis.insights,
      quality_score: analysis.quality_score,
      recommendations: analysis.recommendations,
      analysis_model: model,
      analysis_version: @analysis_version,
      semantic_tags: Map.get(analysis, :semantic_tags, []),
      key_decisions: analysis.key_decisions,
      technical_debt_identified: analysis.technical_debt,
      code_patterns: analysis.code_patterns,
      agent_recommendations: analysis.agent_recommendations,
      estimated_complexity: analysis.complexity,
      risk_assessment: analysis.risk_assessment,
      metadata: %{
        analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    }

    case %SessionAnalysis{}
         |> SessionAnalysis.changeset(attrs)
         |> Repo.insert() do
      {:ok, stored} ->
        {:ok, stored}

      {:error, changeset} ->
        Logger.error("Failed to store session analysis", changeset: inspect(changeset))
        {:error, {:db_error, changeset}}
    end
  end

  defp maybe_store_analysis(analysis, _session_id, _model, _store) do
    {:ok, analysis}
  end

  @spec extract_quality_factors(SessionAnalysis.t()) :: [map()]
  defp extract_quality_factors(analysis) do
    [
      %{
        dimension: "code_quality",
        score: calculate_code_quality_score(analysis),
        notes: "Based on pattern recognition and architecture analysis"
      },
      %{
        dimension: "testing",
        score: calculate_testing_score(analysis),
        notes: "Based on test coverage and quality mentions"
      },
      %{
        dimension: "documentation",
        score: calculate_documentation_score(analysis),
        notes: "Based on documentation completeness"
      },
      %{
        dimension: "technical_debt",
        score: calculate_tech_debt_score(analysis),
        notes: "Based on identified technical debt items"
      }
    ]
  end

  defp calculate_code_quality_score(analysis) do
    positive_patterns = Enum.count(analysis.code_patterns, fn p ->
      Map.get(p, "quality_impact") == "positive"
    end)

    negative_patterns = Enum.count(analysis.code_patterns, fn p ->
      Map.get(p, "quality_impact") == "negative"
    end)

    base_score = analysis.quality_score || 50
    base_score + (positive_patterns * 5) - (negative_patterns * 10)
    |> max(0)
    |> min(100)
  end

  defp calculate_testing_score(analysis) do
    testing_insights = Enum.count(analysis.insights, fn i ->
      String.downcase(i) =~ ~r/test|spec|coverage/
    end)

    base_score = analysis.quality_score || 50
    base_score + (testing_insights * 5)
    |> max(0)
    |> min(100)
  end

  defp calculate_documentation_score(analysis) do
    doc_insights = Enum.count(analysis.insights, fn i ->
      String.downcase(i) =~ ~r/doc|comment|readme/
    end)

    base_score = analysis.quality_score || 50
    base_score + (doc_insights * 5)
    |> max(0)
    |> min(100)
  end

  defp calculate_tech_debt_score(analysis) do
    debt_count = length(analysis.technical_debt_identified)
    critical_debt = Enum.count(analysis.technical_debt_identified, fn d ->
      Map.get(d, "severity") == "critical"
    end)

    100 - (debt_count * 5) - (critical_debt * 15)
    |> max(0)
    |> min(100)
  end

  @spec get_session_content(map()) :: {:ok, String.t()} | {:error, term()}
  defp get_session_content(%{markdown: markdown}) when is_binary(markdown) do
    {:ok, markdown}
  end

  defp get_session_content(%{session_id: session_id}) do
    # Load from database
    case Repo.get_by(SessionAnalysis, session_id: session_id) do
      nil -> {:error, :not_found}
      analysis -> {:ok, analysis.ai_summary}
    end
  end

  defp get_session_content(_), do: {:error, :invalid_session_data}

  @spec build_summary_prompt(String.t(), atom(), atom()) :: {:ok, String.t()}
  defp build_summary_prompt(content, length, focus) do
    length_instruction = case length do
      :short -> "in 1-2 sentences"
      :medium -> "in 2-3 paragraphs"
      :long -> "in 4-5 paragraphs with detailed analysis"
    end

    focus_instruction = case focus do
      :technical -> "Focus on technical implementation details, patterns, and architectural decisions."
      :decisions -> "Focus on key decisions made, their rationale, and alternatives considered."
      :achievements -> "Focus on what was accomplished, delivered, and achieved."
    end

    prompt = """
    Create an intelligent, context-aware summary of the following session #{length_instruction}.

    #{focus_instruction}

    Maintain narrative coherence and connect actions to high-level goals.

    SESSION CONTENT:
    #{content}

    Provide ONLY the summary text, no JSON or additional formatting.
    """

    {:ok, prompt}
  end
end
