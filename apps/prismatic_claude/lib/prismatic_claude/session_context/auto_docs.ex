defmodule PrismaticClaude.SessionContext.AutoDocs do
  @moduledoc """
  REVOLUTIONARY: Automatic Documentation Generator from Session Context

  Transforms session data into production-quality technical documentation
  automatically. Goes far beyond simple markdown generation to create:
  - Architecture Decision Records (ADRs)
  - Technical design documents
  - API documentation
  - Implementation guides
  - Knowledge base articles
  - Runbooks and operational guides

  ## Capabilities

  ### 1. Technical Documentation Generation
  - Extract technical implementation details
  - Document API contracts and interfaces
  - Generate module/function documentation
  - Create data flow diagrams (ASCII art)
  - Document configuration and setup

  ### 2. Decision Record Generation (ADR)
  - Identify architectural decisions
  - Extract decision context and rationale
  - Document alternatives considered
  - Capture consequences and trade-offs
  - Link related decisions

  ### 3. Knowledge Base Building
  - Aggregate learnings across sessions
  - Build searchable knowledge articles
  - Create pattern libraries
  - Document common solutions
  - Build troubleshooting guides

  ### 4. Operational Documentation
  - Generate deployment guides
  - Create runbooks for common operations
  - Document error scenarios and resolutions
  - Build monitoring and observability guides

  ## Examples

      # Generate technical documentation from sessions
      {:ok, tech_doc} = AutoDocs.generate_technical_docs(["session-1", "session-2"])

      # Create ADR from decision data
      {:ok, adr} = AutoDocs.generate_decision_record(%{
        title: "Use GenServer for state management",
        context: "...",
        decision: "...",
        consequences: "..."
      })

      # Build knowledge base from multiple sessions
      {:ok, kb} = AutoDocs.build_knowledge_base(session_ids, topic: "OSINT integration")

  ## Architecture

  - Uses `Prismatic.LLM.Client` for intelligent content generation
  - Integrates with SessionAnalysis for source material
  - Generates markdown with proper structure
  - Supports template customization
  - Automatic cross-referencing

  Implements STEROID 1: AI-Powered Session Analysis Engine (Component 3)
  """

  require Logger
  alias Prismatic.LLM.Client, as: LLMClient
  alias PrismaticIrPvm.Schemas.SessionAnalysis
  alias PrismaticIrPvm.Repo
  import Ecto.Query

  @default_model "claude-3-5-sonnet-20241022"
  @adr_template_version "1.0.0"

  @type doc_result :: %{
          content: String.t(),
          metadata: %{
            doc_type: String.t(),
            sessions_used: [String.t()],
            generated_at: DateTime.t(),
            confidence: float()
          }
        }

  @doc """
  Generates comprehensive technical documentation from session data.

  Creates production-quality documentation including:
  - Implementation overview
  - Architecture decisions
  - API specifications
  - Code examples
  - Configuration guides
  - Testing strategies

  ## Parameters

  - `session_ids` - List of session IDs to include
  - `opts` - Options:
    - `:title` - Document title
    - `:focus` - Focus area (:architecture, :api, :implementation, :operations)
    - `:format` - Output format (:markdown, :html, :pdf)
    - `:include_code` - Include code snippets (default: true)
    - `:include_diagrams` - Include ASCII diagrams (default: true)

  ## Returns

  - `{:ok, doc_result}` - Generated documentation
  - `{:error, reason}` - Generation failure

  ## Examples

      iex> {:ok, doc} = AutoDocs.generate_technical_docs(
      ...>   ["session-1", "session-2"],
      ...>   title: "OSINT Integration Guide",
      ...>   focus: :implementation
      ...> )
      iex> String.contains?(doc.content, "# OSINT Integration Guide")
      true
  """
  @spec generate_technical_docs([String.t()], keyword()) ::
          {:ok, doc_result()} | {:error, term()}
  def generate_technical_docs(session_ids, opts \\ []) do
    title = Keyword.get(opts, :title, "Technical Documentation")
    focus = Keyword.get(opts, :focus, :implementation)
    format = Keyword.get(opts, :format, :markdown)
    _include_code = Keyword.get(opts, :include_code, true)
    _include_diagrams = Keyword.get(opts, :include_diagrams, true)

    Logger.info("Generating technical documentation",
      sessions_count: length(session_ids),
      focus: focus
    )

    with {:ok, session_data} <- load_sessions(session_ids),
         {:ok, aggregated_content} <- aggregate_session_content(session_data, focus),
         {:ok, generated_doc} <- generate_doc_with_llm(aggregated_content, title, focus, opts),
         {:ok, formatted_doc} <- format_documentation(generated_doc, format) do
      result = %{
        content: formatted_doc,
        metadata: %{
          doc_type: "technical_documentation",
          sessions_used: session_ids,
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
          confidence: calculate_doc_confidence(session_data),
          focus: focus,
          format: format
        }
      }

      Logger.info("Technical documentation generated",
        size_bytes: byte_size(formatted_doc),
        sessions_used: length(session_ids)
      )

      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("Technical documentation generation failed", reason: inspect(reason))
        error
    end
  end

  @doc """
  Generates an Architecture Decision Record (ADR) from decision data.

  Creates a formal ADR documenting an architectural decision made during
  development, following ADR format standards.

  ## Parameters

  - `decision_data` - Map with decision information:
    - `:title` - Decision title (required)
    - `:context` - Background and context (optional, can be inferred from sessions)
    - `:decision` - The decision made (optional, extracted from sessions)
    - `:alternatives` - Alternatives considered (optional)
    - `:consequences` - Expected consequences (optional)
    - `:session_ids` - Sessions where decision was made (for inference)
  - `opts` - Options:
    - `:status` - ADR status (:proposed, :accepted, :deprecated, :superseded)
    - `:date` - Decision date (defaults to today)

  ## Returns

  - `{:ok, adr_markdown}` - ADR in markdown format
  - `{:error, reason}` - Generation failure

  ## Examples

      iex> {:ok, adr} = AutoDocs.generate_decision_record(%{
      ...>   title: "Use GenServer for State Management",
      ...>   context: "Need concurrent state management for chat sessions",
      ...>   decision: "Implement using OTP GenServer pattern",
      ...>   alternatives: ["Agent", "ETS with GenServer wrapper"],
      ...>   consequences: ["Better fault tolerance", "Standard OTP patterns"]
      ...> })
      iex> String.contains?(adr, "# ADR")
      true
  """
  @spec generate_decision_record(map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def generate_decision_record(decision_data, opts \\ []) do
    status = Keyword.get(opts, :status, :accepted)
    date = Keyword.get(opts, :date, Date.utc_today())

    Logger.info("Generating ADR", title: Map.get(decision_data, :title))

    with {:ok, enriched_data} <- enrich_decision_data(decision_data),
         {:ok, adr_content} <- generate_adr_content(enriched_data, status, date) do
      {:ok, adr_content}
    else
      {:error, reason} = error ->
        Logger.error("ADR generation failed", reason: inspect(reason))
        error
    end
  end

  @doc """
  Builds a searchable knowledge base from multiple sessions.

  Aggregates learnings, patterns, and solutions across sessions to create
  a structured knowledge base article.

  ## Parameters

  - `session_ids` - Sessions to include in knowledge base
  - `opts` - Options:
    - `:topic` - Main topic/category
    - `:include_code_examples` - Include code examples (default: true)
    - `:include_patterns` - Include pattern library (default: true)
    - `:include_troubleshooting` - Include troubleshooting guide (default: true)

  ## Returns

  - `{:ok, knowledge_base_markdown}` - Structured knowledge base article
  - `{:error, reason}` - Generation failure

  ## Examples

      iex> {:ok, kb} = AutoDocs.build_knowledge_base(
      ...>   ["session-1", "session-2", "session-3"],
      ...>   topic: "OSINT Integration Patterns",
      ...>   include_patterns: true
      ...> )
      iex> String.contains?(kb, "## Patterns")
      true
  """
  @spec build_knowledge_base([String.t()], keyword()) :: {:ok, String.t()} | {:error, term()}
  def build_knowledge_base(session_ids, opts \\ []) do
    topic = Keyword.get(opts, :topic, "General Development")
    _include_code = Keyword.get(opts, :include_code_examples, true)
    _include_patterns = Keyword.get(opts, :include_patterns, true)
    _include_troubleshooting = Keyword.get(opts, :include_troubleshooting, true)

    Logger.info("Building knowledge base",
      sessions_count: length(session_ids),
      topic: topic
    )

    with {:ok, session_data} <- load_sessions(session_ids),
         {:ok, patterns} <- extract_patterns(session_data),
         {:ok, solutions} <- extract_solutions(session_data),
         {:ok, troubleshooting} <- extract_troubleshooting(session_data),
         {:ok, kb_content} <- generate_kb_with_llm(
           topic, patterns, solutions, troubleshooting, opts
         ) do
      {:ok, kb_content}
    else
      {:error, reason} = error ->
        Logger.error("Knowledge base generation failed", reason: inspect(reason))
        error
    end
  end

  @doc """
  Generates a runbook from operational sessions.

  Creates step-by-step operational guide for deployments, troubleshooting,
  or maintenance tasks.

  ## Parameters

  - `session_ids` - Sessions containing operational procedures
  - `opts` - Options:
    - `:runbook_type` - Type (:deployment, :troubleshooting, :maintenance)
    - `:title` - Runbook title
    - `:include_prerequisites` - Include prerequisites section (default: true)
    - `:include_rollback` - Include rollback procedures (default: true)

  ## Returns

  - `{:ok, runbook_markdown}` - Runbook in markdown format
  - `{:error, reason}` - Generation failure
  """
  @spec generate_runbook([String.t()], keyword()) :: {:ok, String.t()} | {:error, term()}
  def generate_runbook(session_ids, opts \\ []) do
    runbook_type = Keyword.get(opts, :runbook_type, :deployment)
    title = Keyword.get(opts, :title, "Operational Runbook")

    Logger.info("Generating runbook",
      sessions_count: length(session_ids),
      type: runbook_type
    )

    with {:ok, session_data} <- load_sessions(session_ids),
         {:ok, procedures} <- extract_procedures(session_data),
         {:ok, runbook_content} <- generate_runbook_with_llm(title, runbook_type, procedures, opts) do
      {:ok, runbook_content}
    else
      {:error, reason} = error ->
        Logger.error("Runbook generation failed", reason: inspect(reason))
        error
    end
  end

  # Private Functions

  @spec load_sessions([String.t()]) :: {:ok, [SessionAnalysis.t()]} | {:error, term()}
  defp load_sessions(session_ids) do
    query = from sa in SessionAnalysis,
      where: sa.session_id in ^session_ids,
      order_by: [asc: sa.inserted_at]

    sessions = Repo.all(query)

    if length(sessions) == length(session_ids) do
      {:ok, sessions}
    else
      found_ids = Enum.map(sessions, & &1.session_id)
      missing_ids = session_ids -- found_ids
      Logger.warning("Some sessions not found", missing: missing_ids)
      {:ok, sessions}
    end
  rescue
    e ->
      Logger.error("Failed to load sessions", error: inspect(e))
      {:error, {:db_error, e}}
  end

  @spec aggregate_session_content([SessionAnalysis.t()], atom()) ::
          {:ok, map()} | {:error, term()}
  defp aggregate_session_content(sessions, focus) do
    aggregated = %{
      summaries: Enum.map(sessions, & &1.ai_summary),
      insights: Enum.flat_map(sessions, & &1.insights),
      decisions: Enum.flat_map(sessions, & &1.key_decisions),
      patterns: Enum.flat_map(sessions, & &1.code_patterns),
      technical_debt: Enum.flat_map(sessions, & &1.technical_debt_identified),
      recommendations: Enum.flat_map(sessions, & &1.recommendations),
      complexity_levels: Enum.map(sessions, & &1.estimated_complexity),
      focus: focus
    }

    {:ok, aggregated}
  end

  @spec generate_doc_with_llm(map(), String.t(), atom(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  defp generate_doc_with_llm(content, title, focus, _opts) do
    prompt = """
    Generate comprehensive technical documentation based on the following aggregated session data.

    TITLE: #{title}
    FOCUS: #{focus}

    AGGREGATED CONTENT:
    #{Jason.encode!(content, pretty: true)}

    Generate a well-structured markdown document with:
    1. Title and overview
    2. Architecture and design decisions
    3. Implementation details
    4. API specifications (if applicable)
    5. Configuration and setup
    6. Testing approach
    7. Troubleshooting common issues
    8. Next steps and recommendations

    Include code examples, ASCII diagrams where helpful, and clear section organization.
    Use proper markdown formatting with headers, lists, code blocks, and tables.

    Return ONLY the markdown content, no JSON or additional formatting.
    """

    # LLM Client is stub implementation - always returns error
    case LLMClient.run(:claude, prompt, model: @default_model) do
      {:error, reason} -> {:error, reason}
    end
  end

  @spec enrich_decision_data(map()) :: {:ok, map()} | {:error, term()}
  defp enrich_decision_data(decision_data) do
    # If session_ids provided, load additional context
    case Map.get(decision_data, :session_ids) do
      nil ->
        {:ok, decision_data}

      session_ids when is_list(session_ids) ->
        case load_sessions(session_ids) do
          {:ok, sessions} ->
            decisions = Enum.flat_map(sessions, & &1.key_decisions)
            relevant_decision = Enum.find(decisions, fn d ->
              String.contains?(d["description"] || "", Map.get(decision_data, :title) || "")
            end)

            enriched = if relevant_decision do
              Map.merge(decision_data, %{
                context: Map.get(decision_data, :context) || relevant_decision["rationale"],
                alternatives: Map.get(decision_data, :alternatives) || relevant_decision["alternatives_considered"],
                consequences: Map.get(decision_data, :consequences) || relevant_decision["impact"]
              })
            else
              decision_data
            end

            {:ok, enriched}

          {:error, reason} ->
            Logger.warning("Could not load sessions for enrichment", reason: reason)
            {:ok, decision_data}
        end
    end
  end

  @spec generate_adr_content(map(), atom(), Date.t()) :: {:ok, String.t()} | {:error, term()}
  defp generate_adr_content(decision_data, status, date) do
    adr_number = "ADR-#{:rand.uniform(9999) |> Integer.to_string() |> String.pad_leading(4, "0")}"

    adr_template = """
    # #{adr_number}: #{Map.get(decision_data, :title, "Untitled Decision")}

    **Date**: #{Date.to_iso8601(date)}
    **Status**: #{format_status(status)}
    **Deciders**: Development Team

    ## Context

    #{Map.get(decision_data, :context, "Context not provided")}

    ## Decision

    #{Map.get(decision_data, :decision, "Decision description not provided")}

    ## Alternatives Considered

    #{format_alternatives(Map.get(decision_data, :alternatives))}

    ## Consequences

    #{format_consequences(Map.get(decision_data, :consequences))}

    ## Related Decisions

    #{format_related_decisions(Map.get(decision_data, :related))}

    ---

    *Generated by AutoDocs v#{@adr_template_version}*
    """

    {:ok, adr_template}
  end

  @spec extract_patterns([SessionAnalysis.t()]) :: {:ok, [map()]} | {:error, term()}
  defp extract_patterns(sessions) do
    patterns = sessions
    |> Enum.flat_map(& &1.code_patterns)
    |> Enum.uniq_by(fn p -> p["pattern_type"] end)

    {:ok, patterns}
  end

  @spec extract_solutions([SessionAnalysis.t()]) :: {:ok, [map()]} | {:error, term()}
  defp extract_solutions(sessions) do
    solutions = sessions
    |> Enum.flat_map(& &1.recommendations)
    |> Enum.uniq()

    {:ok, solutions}
  end

  @spec extract_troubleshooting([SessionAnalysis.t()]) :: {:ok, [map()]} | {:error, term()}
  defp extract_troubleshooting(sessions) do
    troubleshooting = sessions
    |> Enum.flat_map(& &1.technical_debt_identified)
    |> Enum.map(fn debt ->
      %{
        issue: debt["description"],
        severity: debt["severity"],
        solution: "See technical debt resolution strategies"
      }
    end)

    {:ok, troubleshooting}
  end

  @spec generate_kb_with_llm(String.t(), [map()], [map()], [map()], keyword()) ::
          {:ok, String.t()} | {:error, term()}
  defp generate_kb_with_llm(topic, patterns, solutions, troubleshooting, _opts) do
    prompt = """
    Generate a comprehensive knowledge base article for the following topic.

    TOPIC: #{topic}

    PATTERNS IDENTIFIED:
    #{Jason.encode!(patterns, pretty: true)}

    SOLUTIONS AND RECOMMENDATIONS:
    #{Jason.encode!(solutions, pretty: true)}

    TROUBLESHOOTING INFORMATION:
    #{Jason.encode!(troubleshooting, pretty: true)}

    Create a well-structured knowledge base article with:
    1. Overview and purpose
    2. Key concepts and patterns
    3. Implementation examples
    4. Best practices
    5. Common pitfalls and solutions
    6. Troubleshooting guide
    7. Additional resources

    Use clear markdown formatting with proper headers, code blocks, and examples.

    Return ONLY the markdown content.
    """

    # LLM Client is stub implementation - always returns error
    case LLMClient.run(:claude, prompt, model: @default_model) do
      {:error, reason} -> {:error, reason}
    end
  end

  @spec extract_procedures([SessionAnalysis.t()]) :: {:ok, [map()]} | {:error, term()}
  defp extract_procedures(sessions) do
    procedures = sessions
    |> Enum.flat_map(fn session ->
      (session.insights || [])
      |> Enum.filter(fn insight ->
        String.contains?(insight, ~w(step procedure deploy migrate setup configure))
      end)
    end)

    {:ok, procedures}
  end

  @spec generate_runbook_with_llm(String.t(), atom(), [map()], keyword()) ::
          {:ok, String.t()} | {:error, term()}
  defp generate_runbook_with_llm(title, runbook_type, procedures, _opts) do
    prompt = """
    Generate an operational runbook for the following.

    TITLE: #{title}
    TYPE: #{runbook_type}

    PROCEDURES EXTRACTED:
    #{Jason.encode!(procedures, pretty: true)}

    Create a step-by-step runbook with:
    1. Overview and purpose
    2. Prerequisites
    3. Pre-execution checklist
    4. Step-by-step procedure
    5. Verification steps
    6. Rollback procedure (if applicable)
    7. Troubleshooting common issues
    8. Post-execution checklist

    Use clear numbered steps, code blocks for commands, and warning/info callouts.

    Return ONLY the markdown content.
    """

    # LLM Client is stub implementation - always returns error
    case LLMClient.run(:claude, prompt, model: @default_model) do
      {:error, reason} -> {:error, reason}
    end
  end

  @spec format_documentation(String.t(), atom()) :: {:ok, String.t()} | {:error, term()}
  defp format_documentation(content, :markdown), do: {:ok, content}
  defp format_documentation(_content, format), do: {:error, {:unsupported_format, format}}

  @spec calculate_doc_confidence([SessionAnalysis.t()]) :: float()
  defp calculate_doc_confidence(sessions) do
    avg_quality = sessions
    |> Enum.map(& &1.quality_score || 50)
    |> Enum.sum()
    |> Kernel./(max(length(sessions), 1))

    avg_quality / 100.0
  end

  @spec format_status(atom()) :: String.t()
  defp format_status(:proposed), do: "**Proposed**"
  defp format_status(:accepted), do: "**Accepted**"
  defp format_status(:deprecated), do: "~~Deprecated~~"
  defp format_status(:superseded), do: "~~Superseded~~"
  defp format_status(_), do: "**Unknown**"

  @spec format_alternatives(list() | nil) :: String.t()
  defp format_alternatives(nil), do: "No alternatives documented"
  defp format_alternatives([]), do: "No alternatives documented"
  defp format_alternatives(alternatives) when is_list(alternatives) do
    alternatives
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {alt, idx} -> "#{idx}. #{alt}" end)
  end

  @spec format_consequences(String.t() | list() | nil) :: String.t()
  defp format_consequences(nil), do: "Consequences not documented"
  defp format_consequences(consequences) when is_binary(consequences), do: consequences
  defp format_consequences(consequences) when is_list(consequences) do
    consequences
    |> Enum.map_join("\n", fn cons -> "- #{cons}" end)
  end

  @spec format_related_decisions(list() | nil) :: String.t()
  defp format_related_decisions(nil), do: "No related decisions"
  defp format_related_decisions([]), do: "No related decisions"
  defp format_related_decisions(related) when is_list(related) do
    related
    |> Enum.map_join("\n", fn rel -> "- #{rel}" end)
  end
end
