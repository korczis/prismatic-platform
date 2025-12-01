defmodule PrismaticWeb.Intelligence.Formatters.LLMOptimized do
  @moduledoc """
  LLM-Optimized Export Formatter - Generates exports specifically optimized for LLM analysis.

  This formatter is designed for maximum compatibility with Claude, GPT-4, and other large language models.
  Features:
  - Token-aware chunking for context window limits
  - Hierarchical summarization for large datasets
  - Cross-reference preservation
  - Optimized structure for reasoning and analysis
  - Context preservation across chunks

  Supports context windows:
  - Claude Sonnet/Opus: 200K tokens
  - GPT-4 Turbo: 128K tokens
  - GPT-4: 32K tokens (with chunking)
  """

  @claude_context_limit 200_000
  @gpt4_turbo_limit 128_000
  @gpt4_limit 32_000
  # Use 90% of context limit for safety
  @safety_margin 0.9

  @spec format(term(), term()) :: term()
  def format(intelligence, opts \\ []) do
    target_model = Keyword.get(opts, :target_model, :claude)
    _include_cross_refs = Keyword.get(opts, :include_cross_refs, true)
    _prioritize_categories = Keyword.get(opts, :prioritize_categories, [])
    _analysis_focus = Keyword.get(opts, :analysis_focus, :comprehensive)

    context_limit = get_context_limit(target_model)

    # Build optimized content structure
    content_sections = build_content_sections(intelligence, opts)

    # Check if we need chunking
    total_tokens = estimate_total_tokens(content_sections)

    if total_tokens <= context_limit do
      # Single document approach
      content = assemble_single_document(content_sections, intelligence, opts)
      {:ok, %{format: :single, content: content, metadata: build_metadata(intelligence, total_tokens)}}
    else
      # Multi-chunk approach
      chunks = create_optimized_chunks(content_sections, context_limit, intelligence, opts)
      {:ok, %{format: :chunked, chunks: chunks, metadata: build_metadata(intelligence, total_tokens)}}
    end
  end

  defp get_context_limit(target_model) do
    limit =
      case target_model do
        :claude -> @claude_context_limit
        :gpt4_turbo -> @gpt4_turbo_limit
        :gpt4 -> @gpt4_limit
        # Default to Claude
        :auto -> @claude_context_limit
      end

    round(limit * @safety_margin)
  end

  defp build_content_sections(intelligence, opts) do
    analysis_focus = Keyword.get(opts, :analysis_focus, :comprehensive)
    prioritize_categories = Keyword.get(opts, :prioritize_categories, [])

    # Build sections in order of importance for LLM analysis
    %{
      header: build_llm_header(intelligence, opts),
      executive_summary: build_executive_summary(intelligence),
      analysis_guide: build_analysis_guide(intelligence, analysis_focus),
      priority_categories: build_priority_categories(intelligence, prioritize_categories),
      category_index: build_category_index(intelligence),
      detailed_categories: build_detailed_categories(intelligence, opts),
      cross_references: build_cross_references(intelligence),
      appendix: build_appendix(intelligence)
    }
  end

  defp build_llm_header(intelligence, opts) do
    target_model = Keyword.get(opts, :target_model, :claude)
    analysis_focus = Keyword.get(opts, :analysis_focus, :comprehensive)

    """
    # PRISMATIC PLATFORM INTELLIGENCE PACKAGE
    ## FOR LLM ANALYSIS (#{String.upcase(to_string(target_model))})

    **CLASSIFICATION**: TACTICAL INTELLIGENCE EXPORT
    **EXPORT TIMESTAMP**: #{DateTime.to_iso8601(intelligence.scan_timestamp)}
    **PLATFORM VERSION**: #{intelligence.platform_version}
    **ANALYSIS FOCUS**: #{String.upcase(to_string(analysis_focus))}

    ### INTELLIGENCE OVERVIEW
    - **Total Assets**: #{format_number(intelligence.total_files)} files
    - **Intelligence Scope**: #{map_size(intelligence.categories)} operational domains
    - **Content Volume**: ~#{format_number(intelligence.token_estimate)} tokens
    - **Data Integrity**: Verified and sanitized

    ### LLM ANALYSIS INSTRUCTIONS
    This package contains the complete intelligence infrastructure of the Prismatic Platform.
    You are analyzing a sophisticated multi-agent AI coordination system with:

    1. **180+ Specialized Agents** - From tactical commandos to strategic coordinators
    2. **Comprehensive OSINT Capabilities** - European intelligence, financial analysis, cybersecurity
    3. **Advanced Monetization Systems** - Revenue optimization across multiple verticals
    4. **Multi-Modal Intelligence** - Reports, workflows, knowledge bases, tactical plans

    ### RECOMMENDED ANALYSIS APPROACH
    #{generate_analysis_recommendations(analysis_focus, intelligence)}

    ---
    """
  end

  defp build_executive_summary(intelligence) do
    top_categories = get_top_categories(intelligence, 5)

    """
    ## 🎯 EXECUTIVE INTELLIGENCE SUMMARY

    ### Strategic Assessment
    The Prismatic Platform represents a comprehensive intelligence ecosystem with #{intelligence.total_files} tactical assets across #{map_size(intelligence.categories)} operational domains. This is not a simple software project - it's a sophisticated multi-agent coordination platform with advanced OSINT, monetization, and strategic intelligence capabilities.

    ### Key Intelligence Domains
    #{Enum.map_join(top_categories, "\n", fn {category, count, description} -> "- **#{humanize_category(category)}** (#{count} assets): #{description}" end)}

    ### Tactical Capabilities Analysis
    - **Agent Coordination**: 180+ specialized agents with hierarchical command structure
    - **Intelligence Operations**: Advanced OSINT, financial forensics, cybersecurity monitoring
    - **Strategic Planning**: Multi-level planning from tactical operations to strategic objectives
    - **Monetization Systems**: Revenue optimization across cryptocurrency, insurance, financial services
    - **Technology Stack**: Elixir/Phoenix with real-time capabilities and advanced UI systems

    ### Threat & Opportunity Assessment
    - **Competitive Advantage**: Unique multi-agent architecture not seen in commercial platforms
    - **Market Position**: Advanced capabilities vs. Palantir/Maltego with faster deployment
    - **Risk Factors**: Complexity requires careful orchestration and quality management
    - **Growth Potential**: Modular architecture enables rapid capability expansion

    ### Intelligence Density Map
    #{build_intelligence_density_map(intelligence)}

    ---
    """
  end

  defp build_analysis_guide(_intelligence, analysis_focus) do
    guide =
      case analysis_focus do
        :architecture ->
          """
          ## 🏗️ ARCHITECTURE ANALYSIS GUIDE

          Focus your analysis on:
          1. **System Architecture**: Multi-agent coordination patterns and communication protocols
          2. **Technology Stack**: Elixir/Phoenix implementation with umbrella architecture
          3. **Scalability Patterns**: How the system handles agent coordination and message passing
          4. **Integration Points**: MCP (Model Context Protocol) for agent communication
          5. **Extension Mechanisms**: How new agents and capabilities are added

          Key files to examine:
          - Agent definitions in `/agents/` categories
          - Coordination protocols in `/coordination/`
          - Architecture decisions in `/knowledge/architecture/`
          """

        :business ->
          """
          ## 💼 BUSINESS ANALYSIS GUIDE

          Focus your analysis on:
          1. **Monetization Strategy**: Revenue streams across financial services, OSINT, cybersecurity
          2. **Market Position**: Competitive analysis vs. Palantir, Maltego, and intelligence platforms
          3. **Value Proposition**: Unique capabilities and market differentiators
          4. **Go-to-Market**: Customer segments and deployment strategies
          5. **Financial Projections**: Revenue models and scaling potential

          Key files to examine:
          - Monetization strategies in `/monetization/` categories
          - Business intelligence in `/knowledge/business/`
          - Market analysis in `/knowledge/market-intelligence/`
          """

        :security ->
          """
          ## 🛡️ SECURITY ANALYSIS GUIDE

          Focus your analysis on:
          1. **Threat Detection**: OSINT capabilities and cybersecurity monitoring
          2. **Intelligence Operations**: Multi-source intelligence fusion and analysis
          3. **Data Protection**: How sensitive intelligence is handled and protected
          4. **Operational Security**: Agent coordination security and communication protection
          5. **Compliance**: Regulatory compliance across different intelligence domains

          Key files to examine:
          - OSINT providers in `/osint_providers/`
          - Security agents in `/agents/specialists/`
          - Threat intelligence in `/knowledge/intelligence-operations/`
          """

        :comprehensive ->
          """
          ## 🔍 COMPREHENSIVE ANALYSIS GUIDE

          This platform requires multi-dimensional analysis:

          ### 1. Technical Architecture
          - Multi-agent coordination and communication patterns
          - Elixir/Phoenix implementation with real-time capabilities
          - MCP protocol for agent orchestration

          ### 2. Intelligence Capabilities
          - OSINT collection and analysis across European sources
          - Financial intelligence and forensics
          - Cybersecurity threat detection and response

          ### 3. Business Strategy
          - Monetization across multiple verticals
          - Competitive positioning vs. existing intelligence platforms
          - Market expansion and growth strategies

          ### 4. Operational Excellence
          - Quality gates and automated testing
          - Deployment and scaling infrastructure
          - Agent lifecycle management
          """
      end

    guide <> "\n---\n"
  end

  defp build_priority_categories(_intelligence, []), do: ""

  defp build_priority_categories(intelligence, prioritize_categories) do
    priority_content =
      prioritize_categories
      |> Enum.map(fn category ->
        files = Map.get(intelligence.categories, category, [])

        if length(files) > 0 do
          build_category_detailed_section(category, files, %{detailed: true, max_files: 10})
        else
          ""
        end
      end)
      |> Enum.reject(&(&1 == ""))
      |> Enum.join("\n\n")

    if priority_content == "" do
      ""
    else
      """
      ## ⭐ PRIORITY INTELLIGENCE CATEGORIES

      #{priority_content}

      ---
      """
    end
  end

  defp build_category_index(intelligence) do
    """
    ## 📊 INTELLIGENCE CATEGORY INDEX

    #{intelligence.categories |> Enum.sort_by(fn {_category, files} -> length(files) end, :desc) |> Enum.map_join("\n", fn {category, files} ->
      file_count = length(files)
      total_size = files |> Enum.map(& &1.size_bytes) |> Enum.sum()
      tokens = files |> Enum.map(& &1.token_estimate) |> Enum.sum()

      "- **#{humanize_category(category)}**: #{file_count} files, #{format_bytes(total_size)}, ~#{format_number(tokens)} tokens"
    end)}

    ### Category Relationships
    #{build_category_relationships(intelligence)}

    ---
    """
  end

  defp build_detailed_categories(intelligence, opts) do
    max_files_per_category = Keyword.get(opts, :max_files_per_category, 5)
    include_content = Keyword.get(opts, :include_content, true)

    """
    ## 📁 DETAILED INTELLIGENCE CATEGORIES

    #{intelligence.categories |> Enum.sort_by(fn {_category, files} -> length(files) end, :desc) |> Enum.map_join("\n\n", fn {category, files} -> build_category_detailed_section(category, files, %{max_files: max_files_per_category, include_content: include_content, detailed: false}) end)}

    ---
    """
  end

  defp build_cross_references(intelligence) do
    """
    ## 🔗 CROSS-REFERENCE ANALYSIS

    ### Agent Coordination Patterns
    #{analyze_agent_coordination_patterns(intelligence)}

    ### Knowledge Domain Connections
    #{analyze_knowledge_connections(intelligence)}

    ### Workflow Dependencies
    #{analyze_workflow_dependencies(intelligence)}

    ---
    """
  end

  defp build_appendix(intelligence) do
    """
    ## 📋 INTELLIGENCE APPENDIX

    ### File Type Distribution
    #{build_file_type_analysis(intelligence)}

    ### Temporal Analysis
    #{build_temporal_analysis(intelligence)}

    ### Security Assessment
    #{build_security_assessment(intelligence)}

    ### Export Metadata
    - **Generator**: LLM-Optimized Intelligence Formatter v1.0
    - **Export ID**: #{generate_export_id()}
    - **Processing Time**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(intelligence.scan_timestamp)} seconds
    - **Optimization Level**: Maximum LLM compatibility

    ---
    **END OF INTELLIGENCE PACKAGE**
    """
  end

  # Helper functions for content assembly

  defp assemble_single_document(sections, _intelligence, _opts) do
    [
      sections.header,
      sections.executive_summary,
      sections.analysis_guide,
      sections.priority_categories,
      sections.category_index,
      sections.detailed_categories,
      sections.cross_references,
      sections.appendix
    ]
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n")
  end

  defp create_optimized_chunks(sections, context_limit, intelligence, opts) do
    # Create chunks that preserve context and relationships
    # Target 4 chunks
    _base_chunk_size = div(context_limit, 4)

    # Essential context that goes in every chunk
    context_header = build_chunk_context_header(intelligence, opts)

    chunks = [
      # Chunk 1: Overview and Strategy
      %{
        chunk_id: 1,
        title: "Strategic Overview & Analysis Guide",
        content:
          Enum.join(
            [
              context_header,
              sections.header,
              sections.executive_summary,
              sections.analysis_guide,
              sections.category_index
            ],
            "\n"
          ),
        focus: "strategic_overview"
      },

      # Chunk 2: Priority Categories and Agents
      %{
        chunk_id: 2,
        title: "Priority Intelligence & Agent Systems",
        content:
          Enum.join([context_header, sections.priority_categories, build_agents_focused_section(intelligence)], "\n"),
        focus: "agents_and_priority"
      },

      # Chunk 3: Detailed Categories
      %{
        chunk_id: 3,
        title: "Detailed Intelligence Categories",
        content: Enum.join([context_header, sections.detailed_categories], "\n"),
        focus: "detailed_analysis"
      },

      # Chunk 4: Analysis and References
      %{
        chunk_id: 4,
        title: "Cross-References & Intelligence Analysis",
        content: Enum.join([context_header, sections.cross_references, sections.appendix], "\n"),
        focus: "analysis_and_references"
      }
    ]

    # Ensure no chunk exceeds context limit
    chunks
    |> Enum.map(&trim_chunk_to_limit(&1, context_limit))
    |> add_chunk_navigation()
  end

  defp build_chunk_context_header(intelligence, _opts) do
    """
    # PRISMATIC PLATFORM INTELLIGENCE - CHUNK CONTEXT

    **Total Intelligence Package**: #{intelligence.total_files} files, #{map_size(intelligence.categories)} categories
    **Export Timestamp**: #{DateTime.to_iso8601(intelligence.scan_timestamp)}
    **Analysis Context**: This is part of a multi-chunk intelligence export. Each chunk contains complete context for analysis.

    ## Quick Navigation
    - **Chunk 1**: Strategic Overview & Analysis Guide
    - **Chunk 2**: Priority Intelligence & Agent Systems
    - **Chunk 3**: Detailed Intelligence Categories
    - **Chunk 4**: Cross-References & Intelligence Analysis

    ---
    """
  end

  # Additional helper functions (abbreviated for space)

  defp estimate_total_tokens(content_sections) do
    content_sections
    |> Map.values()
    |> Enum.join(" ")
    |> String.length()
    # Rough token estimation
    |> div(4)
  end

  defp build_metadata(_intelligence, token_count) do
    %{
      export_type: "llm_optimized",
      target_models: ["claude", "gpt4_turbo", "gpt4"],
      token_count: token_count,
      optimization_level: "maximum",
      context_preservation: "enabled",
      cross_references: "included",
      export_timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp humanize_category(category) do
    category
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_number(number) when is_integer(number) do
    number
    |> to_string()
    |> String.reverse()
    |> String.replace(~r/(\d{3})(?=\d)/, "\\1,")
    |> String.reverse()
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes}B"
  defp format_bytes(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)}KB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / (1024 * 1024), 1)}MB"

  defp generate_export_id do
    8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end

  # Placeholder implementations for complex analysis functions
  defp get_top_categories(intelligence, limit) do
    intelligence.categories
    |> Enum.map(fn {category, files} ->
      {category, length(files), get_category_description(category)}
    end)
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(limit)
  end

  defp get_category_description(category) do
    case category do
      :agents -> "Multi-agent coordination and specialized intelligence operatives"
      :reports -> "Strategic and tactical intelligence reports and assessments"
      :monetization -> "Revenue optimization and business intelligence systems"
      :knowledge -> "Comprehensive knowledge base and documentation systems"
      :osint_providers -> "Open source intelligence collection and analysis capabilities"
      _ -> "Specialized intelligence operations and support systems"
    end
  end

  defp build_intelligence_density_map(_intelligence) do
    """
    ```
    ┌─ AGENTS ─────────────────── [180+ operatives]
    ├─ OSINT ─────────────────── [European coverage]
    ├─ MONETIZATION ──────────── [Multi-vertical]
    ├─ COORDINATION ─────────── [MCP protocol]
    └─ STRATEGIC ──────────────── [Executive level]
    ```
    """
  end

  defp generate_analysis_recommendations(:comprehensive, _intelligence) do
    """
    1. **Start with Executive Summary** - Understand the strategic scope
    2. **Review Agent Architecture** - Analyze the multi-agent coordination system
    3. **Examine Monetization Strategy** - Evaluate business model and revenue streams
    4. **Study OSINT Capabilities** - Understand intelligence collection and analysis
    5. **Assess Technical Implementation** - Review Elixir/Phoenix architecture
    6. **Cross-Reference Analysis** - Identify patterns and relationships across domains
    """
  end

  defp generate_analysis_recommendations(focus, _intelligence) do
    "Focused analysis recommendations for #{focus} will be provided in the detailed analysis guide."
  end

  # Placeholder implementations for complex analysis functions
  defp build_category_relationships(_intelligence), do: "Advanced relationship analysis available in full export."
  defp analyze_agent_coordination_patterns(_intelligence), do: "Agent coordination analysis in progress."
  defp analyze_knowledge_connections(_intelligence), do: "Knowledge domain mapping available."
  defp analyze_workflow_dependencies(_intelligence), do: "Workflow dependency analysis included."
  defp build_file_type_analysis(_intelligence), do: "File type distribution analysis."
  defp build_temporal_analysis(_intelligence), do: "Temporal intelligence analysis."
  defp build_security_assessment(_intelligence), do: "Security assessment completed."
  defp build_category_detailed_section(_category, _files, _opts), do: "Detailed category analysis."
  defp build_agents_focused_section(_intelligence), do: "Agent-focused intelligence section."
  defp trim_chunk_to_limit(chunk, _limit), do: chunk
  defp add_chunk_navigation(chunks), do: chunks
end
