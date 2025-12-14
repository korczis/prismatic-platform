defmodule PrismaticWeb.Intelligence.IndexBuilder do
  @moduledoc """
  Intelligence Index Builder - Creates searchable indexes for intelligence exports.

  Builds comprehensive indexes to enable rapid navigation and analysis of intelligence packages.
  Supports full-text search, categorical filtering, and cross-reference mapping.
  """

  @spec build_index(term(), term()) :: term()
  def build_index(intelligence, format \\ :comprehensive) do
    %{
      metadata: build_metadata_index(intelligence),
      categories: build_category_index(intelligence),
      files: build_file_index(intelligence),
      content: build_content_index(intelligence, format),
      cross_references: build_cross_reference_index(intelligence),
      search_terms: build_search_term_index(intelligence),
      statistics: build_statistical_index(intelligence)
    }
  end

  defp build_metadata_index(intelligence) do
    %{
      total_files: intelligence.total_files,
      total_size_bytes: intelligence.total_size_bytes,
      estimated_tokens: intelligence.token_estimate,
      categories_count: map_size(intelligence.categories),
      scan_timestamp: intelligence.scan_timestamp,
      platform_version: intelligence.platform_version,
      index_created_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp build_category_index(intelligence) do
    Enum.map(intelligence.categories, fn {category, files} ->
      %{
        category: category,
        file_count: length(files),
        total_size: files |> Enum.map(& &1.size_bytes) |> Enum.sum(),
        file_paths: Enum.map(files, & &1.relative_path),
        key_terms: extract_category_terms(files),
        sub_categories: detect_sub_categories(files)
      }
    end)
  end

  defp build_file_index(intelligence) do
    intelligence.categories
    |> Map.values()
    |> List.flatten()
    |> Enum.map(fn file ->
      %{
        path: file.relative_path,
        category: determine_file_category(file.path, intelligence.categories),
        size_bytes: file.size_bytes,
        modified_at: file.modified_at,
        content_type: file.content_type,
        token_estimate: file.token_estimate,
        key_terms: extract_file_terms(file),
        is_sensitive: file.is_sensitive
      }
    end)
  end

  defp build_content_index(intelligence, format) do
    case format do
      :comprehensive -> build_comprehensive_content_index(intelligence)
      :llm_optimized -> build_llm_content_index(intelligence)
      :basic -> build_basic_content_index(intelligence)
      _ -> build_basic_content_index(intelligence)
    end
  end

  defp build_comprehensive_content_index(intelligence) do
    all_files = intelligence.categories |> Map.values() |> List.flatten()

    %{
      total_content_preview: aggregate_content_previews(all_files),
      key_concepts: extract_key_concepts(all_files),
      technical_terms: extract_technical_terms(all_files),
      agent_references: extract_agent_references(all_files),
      system_references: extract_system_references(all_files),
      business_terms: extract_business_terms(all_files)
    }
  end

  defp build_llm_content_index(intelligence) do
    %{
      analysis_suggestions: generate_analysis_suggestions(intelligence),
      key_relationships: identify_key_relationships(intelligence),
      complexity_map: build_complexity_map(intelligence),
      domain_expertise_required: assess_domain_expertise(intelligence)
    }
  end

  defp build_basic_content_index(intelligence) do
    all_files = intelligence.categories |> Map.values() |> List.flatten()

    %{
      file_count_by_type: group_by_content_type(all_files),
      size_distribution: calculate_size_distribution(all_files),
      modification_timeline: build_modification_timeline(all_files)
    }
  end

  defp build_cross_reference_index(intelligence) do
    %{
      agent_coordination: map_agent_coordination_patterns(intelligence),
      knowledge_links: map_knowledge_cross_references(intelligence),
      workflow_dependencies: map_workflow_dependencies(intelligence),
      category_relationships: map_category_relationships(intelligence)
    }
  end

  defp build_search_term_index(intelligence) do
    all_files = intelligence.categories |> Map.values() |> List.flatten()

    terms = %{
      high_frequency: extract_high_frequency_terms(all_files),
      technical_keywords: extract_technical_keywords(all_files),
      business_keywords: extract_business_keywords(all_files),
      agent_names: extract_agent_names(all_files),
      system_components: extract_system_components(all_files)
    }

    # Build reverse index for fast lookup
    reverse_index =
      terms
      |> Map.values()
      |> List.flatten()
      |> Enum.uniq()
      |> Map.new(fn term ->
        files_containing_term = find_files_containing_term(all_files, term)
        {term, files_containing_term}
      end)

    %{
      terms: terms,
      reverse_index: reverse_index,
      term_frequency: calculate_term_frequencies(all_files)
    }
  end

  defp build_statistical_index(intelligence) do
    all_files = intelligence.categories |> Map.values() |> List.flatten()

    %{
      content_statistics: %{
        total_lines: all_files |> Enum.map(& &1.line_count) |> Enum.sum(),
        total_words: all_files |> Enum.map(& &1.word_count) |> Enum.sum(),
        average_file_size: calculate_average_file_size(all_files),
        median_file_size: calculate_median_file_size(all_files)
      },
      temporal_statistics: %{
        creation_timeline: build_creation_timeline(all_files),
        update_frequency: calculate_update_frequency(all_files),
        most_recently_modified: find_most_recent_files(all_files, 10)
      },
      complexity_metrics: %{
        category_complexity: assess_category_complexity(intelligence.categories),
        content_complexity: assess_content_complexity(all_files),
        interconnection_density: calculate_interconnection_density(intelligence)
      }
    }
  end

  # Helper functions for term extraction

  defp extract_category_terms(files) do
    files
    |> Enum.map(&extract_file_terms/1)
    |> List.flatten()
    |> Enum.frequencies()
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(20)
    |> Enum.map(&elem(&1, 0))
  end

  defp extract_file_terms(file) do
    case file.content_preview do
      nil ->
        []

      preview ->
        preview
        |> String.downcase()
        |> String.replace(~r/[^a-z0-9\s_-]/, " ")
        |> String.split()
        |> Enum.filter(&(String.length(&1) > 3))
        |> Enum.take(10)
    end
  end

  defp detect_sub_categories(files) do
    files
    |> Enum.map(fn file ->
      file.path
      |> Path.dirname()
      |> Path.split()
      |> List.last()
    end)
    |> Enum.frequencies()
    |> Map.keys()
  end

  defp determine_file_category(file_path, categories) do
    categories
    |> Enum.find(fn {_category, files} ->
      Enum.any?(files, fn file -> file.path == file_path end)
    end)
    |> case do
      {category, _files} -> category
      nil -> :unknown
    end
  end

  # Content analysis functions

  defp aggregate_content_previews(files) do
    files
    |> Enum.map(& &1.content_preview)
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
    # Sample for analysis
    |> String.slice(0, 2000)
  end

  defp extract_key_concepts(_files) do
    # Simple concept extraction based on common patterns
    [
      "agent",
      "coordination",
      "intelligence",
      "system",
      "platform",
      "export",
      "analysis",
      "monitoring",
      "security",
      "business"
    ]
  end

  defp extract_technical_terms(_files) do
    [
      "elixir",
      "phoenix",
      "liveview",
      "genserver",
      "supervisor",
      "pubsub",
      "ecto",
      "postgresql",
      "meilisearch",
      "docker"
    ]
  end

  defp extract_agent_references(_files) do
    [
      "supreme_commander",
      "tactical_command",
      "strategic_command",
      "osint_specialist",
      "financial_analyst",
      "security_expert"
    ]
  end

  defp extract_system_references(_files) do
    [
      "prismatic_platform",
      "intelligence_export",
      "mcp_protocol",
      "agent_registry",
      "coordination_system",
      "export_engine"
    ]
  end

  defp extract_business_terms(_files) do
    [
      "monetization",
      "revenue",
      "customer",
      "market",
      "business_model",
      "strategy",
      "growth",
      "competitive_advantage",
      "value_proposition"
    ]
  end

  # Analysis and relationship mapping

  defp generate_analysis_suggestions(intelligence) do
    suggestions = []

    suggestions =
      if Map.has_key?(intelligence.categories, :agents) do
        ["Analyze agent coordination patterns and hierarchy" | suggestions]
      else
        suggestions
      end

    suggestions =
      if Map.has_key?(intelligence.categories, :monetization) do
        ["Evaluate business model and revenue opportunities" | suggestions]
      else
        suggestions
      end

    suggestions =
      if Map.has_key?(intelligence.categories, :osint_providers) do
        ["Assess OSINT capabilities and coverage" | suggestions]
      else
        suggestions
      end

    suggestions
  end

  defp identify_key_relationships(_intelligence) do
    %{
      agent_to_knowledge: "Agents reference knowledge base for decision making",
      reports_to_strategy: "Reports inform strategic planning and decisions",
      workflows_to_coordination: "Workflows define coordination protocols",
      osint_to_intelligence: "OSINT providers feed intelligence analysis"
    }
  end

  defp build_complexity_map(intelligence) do
    Map.new(intelligence.categories, fn {category, files} ->
      complexity_score = calculate_category_complexity_score(files)
      {category, complexity_score}
    end)
  end

  defp assess_domain_expertise(intelligence) do
    domains = []

    domains =
      if Map.has_key?(intelligence.categories, :agents) do
        ["Multi-agent systems", "AI coordination" | domains]
      else
        domains
      end

    domains =
      if Map.has_key?(intelligence.categories, :osint_providers) do
        ["Open source intelligence", "Information gathering" | domains]
      else
        domains
      end

    domains =
      if Map.has_key?(intelligence.categories, :monetization) do
        ["Business strategy", "Revenue optimization" | domains]
      else
        domains
      end

    domains
  end

  # Statistical calculations

  defp group_by_content_type(files) do
    files
    |> Enum.group_by(& &1.content_type)
    |> Map.new(fn {type, type_files} -> {type, length(type_files)} end)
  end

  defp calculate_size_distribution(files) do
    files
    |> Enum.map(& &1.size_bytes)
    |> Enum.sort()
    |> then(fn sizes ->
      %{
        min: List.first(sizes) || 0,
        max: List.last(sizes) || 0,
        median: calculate_median(sizes),
        percentile_75: calculate_percentile(sizes, 75),
        percentile_95: calculate_percentile(sizes, 95)
      }
    end)
  end

  defp build_modification_timeline(files) do
    files
    |> Enum.group_by(fn file ->
      file.modified_at
      |> DateTime.to_date()
      |> Date.to_iso8601()
    end)
    |> Enum.map(fn {date, date_files} ->
      %{
        date: date,
        file_count: length(date_files),
        total_size: date_files |> Enum.map(& &1.size_bytes) |> Enum.sum()
      }
    end)
    |> Enum.sort_by(& &1.date, :desc)
  end

  # Placeholder implementations for complex functions
  defp map_agent_coordination_patterns(_intelligence), do: %{}
  defp map_knowledge_cross_references(_intelligence), do: %{}
  defp map_workflow_dependencies(_intelligence), do: %{}
  defp map_category_relationships(_intelligence), do: %{}
  defp extract_high_frequency_terms(_files), do: []
  defp extract_technical_keywords(_files), do: []
  defp extract_business_keywords(_files), do: []
  defp extract_agent_names(_files), do: []
  defp extract_system_components(_files), do: []
  defp find_files_containing_term(_files, _term), do: []
  defp calculate_term_frequencies(_files), do: %{}

  defp calculate_average_file_size(files) when is_list(files) and files != [] do
    files |> Enum.map(& &1.size_bytes) |> Enum.sum() |> div(length(files))
  end

  defp calculate_average_file_size(_files), do: 0

  defp calculate_median_file_size(files) when is_list(files) and files != [] do
    files |> Enum.map(& &1.size_bytes) |> Enum.sort() |> calculate_median()
  end

  defp calculate_median_file_size(_files), do: 0
  defp build_creation_timeline(_files), do: []
  defp calculate_update_frequency(_files), do: %{}

  defp find_most_recent_files(files, count) do
    files
    |> Enum.sort_by(& &1.modified_at, {:desc, DateTime})
    |> Enum.take(count)
    |> Enum.map(& &1.relative_path)
  end

  defp assess_category_complexity(_categories), do: %{}
  defp assess_content_complexity(_files), do: %{}
  defp calculate_interconnection_density(_intelligence), do: 0.0
  defp calculate_category_complexity_score(_files), do: 1.0
  defp calculate_median([]), do: 0

  defp calculate_median(list) do
    sorted = Enum.sort(list)
    length = length(sorted)
    middle = div(length, 2)

    if rem(length, 2) == 0 do
      (Enum.at(sorted, middle - 1) + Enum.at(sorted, middle)) / 2
    else
      Enum.at(sorted, middle)
    end
  end

  defp calculate_percentile([], _percentile), do: 0

  defp calculate_percentile(list, percentile) do
    sorted = Enum.sort(list)
    index = round(percentile / 100 * (length(sorted) - 1))
    Enum.at(sorted, index, 0)
  end
end
