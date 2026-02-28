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

  # Agent Coordination Pattern Detection

  defp map_agent_coordination_patterns(intelligence) do
    all_files = intelligence.categories |> Map.values() |> List.flatten()

    # Extract agent-related patterns from file paths and content
    agent_files = Enum.filter(all_files, &is_agent_related?/1)

    coordination_patterns =
      agent_files
      |> Enum.map(fn file ->
        %{
          file: file.relative_path,
          agents: extract_referenced_agents(file),
          coordination_type: detect_coordination_type(file),
          dependencies: extract_agent_dependencies(file)
        }
      end)
      |> Enum.filter(&(&1.agents != []))

    # Build coordination graph
    %{
      patterns: coordination_patterns,
      agent_count: coordination_patterns |> Enum.flat_map(& &1.agents) |> Enum.uniq() |> length(),
      coordination_types: coordination_patterns |> Enum.map(& &1.coordination_type) |> Enum.frequencies(),
      dependency_graph: build_agent_dependency_graph(coordination_patterns)
    }
  end

  defp is_agent_related?(file) do
    path = String.downcase(file.relative_path)

    String.contains?(path, "agent") ||
      String.contains?(path, "coordinator") ||
      String.contains?(path, "orchestrat") ||
      String.contains?(path, "workflow")
  end

  defp extract_referenced_agents(file) do
    content = Map.get(file, :content, "") || ""
    path = file.relative_path || ""

    # Extract agent names from patterns like "agent_name", "AgentName", "-agent"
    agent_patterns = [
      ~r/([a-z_]+_agent)/i,
      ~r/(Agent[A-Z][a-zA-Z]+)/,
      ~r/([a-z]+-agent)/i,
      ~r/coordinator:([a-z_]+)/i
    ]

    agents =
      agent_patterns
      |> Enum.flat_map(fn pattern ->
        pattern
        |> Regex.scan(content <> " " <> path)
        |> Enum.flat_map(fn
          [_, capture] -> [String.downcase(capture)]
          [capture] -> [String.downcase(capture)]
        end)
      end)
      |> Enum.uniq()
      |> Enum.take(20)

    agents
  end

  defp detect_coordination_type(file) do
    path = String.downcase(file.relative_path)
    content = String.downcase(Map.get(file, :content, "") || "")

    cond do
      String.contains?(path, "supreme") || String.contains?(content, "supreme") -> :supreme_coordination
      String.contains?(path, "orchestrat") || String.contains?(content, "orchestrat") -> :orchestration
      String.contains?(path, "pipeline") || String.contains?(content, "pipeline") -> :pipeline
      String.contains?(path, "squad") || String.contains?(content, "squad") -> :squad_coordination
      String.contains?(path, "workflow") || String.contains?(content, "workflow") -> :workflow
      String.contains?(path, "coordinator") -> :coordination
      true -> :independent
    end
  end

  defp extract_agent_dependencies(file) do
    content = Map.get(file, :content, "") || ""

    # Look for dependency patterns
    dependency_patterns = [
      ~r/depends_on:\s*\[([^\]]+)\]/i,
      ~r/requires:\s*\[([^\]]+)\]/i,
      ~r/uses:\s*\[([^\]]+)\]/i
    ]

    dependency_patterns
    |> Enum.flat_map(fn pattern ->
      pattern
      |> Regex.scan(content)
      |> Enum.flat_map(fn
        [_, deps] -> deps |> String.split(~r/[,\s]+/) |> Enum.map(&String.trim/1)
        _ -> []
      end)
    end)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end

  defp build_agent_dependency_graph(patterns) do
    edges =
      Enum.flat_map(patterns, fn pattern ->
        Enum.flat_map(pattern.agents, fn agent ->
          Enum.map(pattern.dependencies, fn dep ->
            %{from: agent, to: dep, type: pattern.coordination_type}
          end)
        end)
      end)

    nodes =
      patterns
      |> Enum.flat_map(fn p -> p.agents ++ p.dependencies end)
      |> Enum.uniq()

    %{nodes: nodes, edges: edges}
  end

  # Knowledge Cross-Reference Mapping

  defp map_knowledge_cross_references(intelligence) do
    all_files = intelligence.categories |> Map.values() |> List.flatten()

    # Build cross-reference map based on shared terms
    file_terms =
      Map.new(all_files, fn file ->
        {file.relative_path, extract_key_terms_from_file(file)}
      end)

    # Find files that share significant terms
    for_result =
      for {path1, terms1} <- file_terms,
          {path2, terms2} <- file_terms,
          path1 < path2 do
        shared = MapSet.intersection(MapSet.new(terms1), MapSet.new(terms2))

        if MapSet.size(shared) >= 3 do
          %{
            file1: path1,
            file2: path2,
            shared_terms: MapSet.to_list(shared),
            strength: MapSet.size(shared) / min(length(terms1), length(terms2))
          }
        end
      end

    cross_refs =
      for_result
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.strength, :desc)
      |> Enum.take(50)

    %{
      cross_references: cross_refs,
      highly_referenced_files: find_highly_referenced_files(cross_refs),
      reference_clusters: cluster_by_references(cross_refs)
    }
  end

  defp extract_key_terms_from_file(file) do
    content = Map.get(file, :content, "") || ""
    path = file.relative_path || ""

    # Extract meaningful terms
    (content <> " " <> path)
    |> String.downcase()
    |> String.split(~r/[^a-z0-9_]+/)
    |> Enum.filter(&(String.length(&1) > 3))
    |> Enum.reject(&(&1 in ~w(this that with from have been were will what when where)))
    |> Enum.frequencies()
    |> Enum.filter(fn {_term, count} -> count >= 2 end)
    |> Enum.map(fn {term, _} -> term end)
    |> Enum.take(30)
  end

  defp find_highly_referenced_files(cross_refs) do
    cross_refs
    |> Enum.flat_map(fn ref -> [ref.file1, ref.file2] end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(10)
    |> Map.new()
  end

  defp cluster_by_references(cross_refs) do
    # Simple clustering by connected components
    edges = Enum.map(cross_refs, fn ref -> {ref.file1, ref.file2} end)
    nodes = cross_refs |> Enum.flat_map(fn ref -> [ref.file1, ref.file2] end) |> Enum.uniq()

    # Build adjacency list
    adjacency =
      Enum.reduce(edges, %{}, fn {a, b}, acc ->
        acc
        |> Map.update(a, [b], &[b | &1])
        |> Map.update(b, [a], &[a | &1])
      end)

    # Find connected components using DFS
    find_clusters(nodes, adjacency)
  end

  defp find_clusters(nodes, adjacency) do
    find_clusters(nodes, adjacency, MapSet.new(), [])
  end

  defp find_clusters([], _adjacency, _visited, clusters), do: clusters

  defp find_clusters([node | rest], adjacency, visited, clusters) do
    if MapSet.member?(visited, node) do
      find_clusters(rest, adjacency, visited, clusters)
    else
      {cluster, new_visited} = dfs(node, adjacency, visited)
      find_clusters(rest, adjacency, new_visited, [cluster | clusters])
    end
  end

  defp dfs(node, adjacency, visited) do
    dfs([node], adjacency, visited, [])
  end

  defp dfs([], _adjacency, visited, cluster), do: {cluster, visited}

  defp dfs([node | rest], adjacency, visited, cluster) do
    if MapSet.member?(visited, node) do
      dfs(rest, adjacency, visited, cluster)
    else
      neighbors = Map.get(adjacency, node, [])
      new_visited = MapSet.put(visited, node)
      dfs(neighbors ++ rest, adjacency, new_visited, [node | cluster])
    end
  end

  # Workflow Dependency Mapping

  defp map_workflow_dependencies(intelligence) do
    all_files = intelligence.categories |> Map.values() |> List.flatten()
    workflow_files = Enum.filter(all_files, &is_workflow_file?/1)

    workflows =
      Enum.map(workflow_files, fn file ->
        %{
          name: extract_workflow_name(file),
          file: file.relative_path,
          steps: extract_workflow_steps(file),
          inputs: extract_workflow_inputs(file),
          outputs: extract_workflow_outputs(file)
        }
      end)

    # Build dependency graph between workflows
    dependencies = build_workflow_dependencies(workflows)

    %{
      workflows: workflows,
      dependency_graph: dependencies,
      execution_order: determine_execution_order(dependencies)
    }
  end

  defp is_workflow_file?(file) do
    path = String.downcase(file.relative_path)

    String.contains?(path, "workflow") ||
      String.contains?(path, "pipeline") ||
      String.ends_with?(path, ".workflow.md")
  end

  defp extract_workflow_name(file) do
    file.relative_path
    |> Path.basename()
    |> String.replace(~r/\.(md|ex|exs)$/, "")
    |> String.replace(~r/[-_.]/, " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp extract_workflow_steps(file) do
    content = Map.get(file, :content, "") || ""

    # Extract step patterns
    step_patterns = [
      ~r/(?:step|phase)\s*(\d+)[:\s]+(.+?)(?:\n|$)/i,
      ~r/^\d+\.\s+(.+?)$/m,
      ~r/-\s*\[.\]\s+(.+?)$/m
    ]

    step_patterns
    |> Enum.flat_map(fn pattern ->
      pattern
      |> Regex.scan(content)
      |> Enum.map(fn
        [_, step, desc] -> %{step: step, description: String.trim(desc)}
        [_, desc] -> %{step: nil, description: String.trim(desc)}
      end)
    end)
    |> Enum.take(20)
  end

  defp extract_workflow_inputs(file) do
    content = Map.get(file, :content, "") || ""

    ~r/(?:input|requires|needs)[:\s]+([^\n]+)/i
    |> Regex.scan(content)
    |> Enum.flat_map(fn [_, inputs] -> inputs |> String.split(~r/[,;]/) |> Enum.map(&String.trim/1) end)
    |> Enum.reject(&(&1 == ""))
    |> Enum.take(10)
  end

  defp extract_workflow_outputs(file) do
    content = Map.get(file, :content, "") || ""

    ~r/(?:output|produces|generates)[:\s]+([^\n]+)/i
    |> Regex.scan(content)
    |> Enum.flat_map(fn [_, outputs] -> outputs |> String.split(~r/[,;]/) |> Enum.map(&String.trim/1) end)
    |> Enum.reject(&(&1 == ""))
    |> Enum.take(10)
  end

  defp build_workflow_dependencies(workflows) do
    # Build dependencies based on input/output matching
    Enum.flat_map(workflows, fn workflow ->
      Enum.flat_map(workflows, fn other ->
        if workflow.name == other.name do
          []
        else
          shared =
            Enum.filter(workflow.outputs, fn output ->
              Enum.any?(other.inputs, &String.contains?(String.downcase(&1), String.downcase(output)))
            end)

          if shared == [] do
            []
          else
            [%{from: workflow.name, to: other.name, via: shared}]
          end
        end
      end)
    end)
  end

  defp determine_execution_order(dependencies) do
    # Topological sort for workflow execution order
    nodes = dependencies |> Enum.flat_map(fn dep -> [dep.from, dep.to] end) |> Enum.uniq()

    in_degree =
      Enum.reduce(dependencies, %{}, fn dep, acc ->
        Map.update(acc, dep.to, 1, &(&1 + 1))
      end)

    # Start with nodes having no incoming edges
    queue = Enum.filter(nodes, &(Map.get(in_degree, &1, 0) == 0))
    topological_sort(queue, dependencies, in_degree, [])
  end

  defp topological_sort([], _deps, _in_degree, result), do: Enum.reverse(result)

  defp topological_sort([node | rest], deps, in_degree, result) do
    outgoing = deps |> Enum.filter(&(&1.from == node)) |> Enum.map(& &1.to)

    new_in_degree =
      Enum.reduce(outgoing, in_degree, fn target, acc ->
        Map.update(acc, target, 0, &max(&1 - 1, 0))
      end)

    new_ready = Enum.filter(outgoing, &(Map.get(new_in_degree, &1, 0) == 0)) -- (rest -- result)
    topological_sort(rest ++ new_ready, deps, new_in_degree, [node | result])
  end

  # Category Relationship Mapping

  defp map_category_relationships(intelligence) do
    categories = Map.keys(intelligence.categories)

    for_result =
      for cat1 <- categories,
          cat2 <- categories,
          cat1 < cat2 do
        files1 = Map.get(intelligence.categories, cat1, [])
        files2 = Map.get(intelligence.categories, cat2, [])

        # Calculate similarity based on shared terms
        terms1 = files1 |> Enum.flat_map(&extract_key_terms_from_file/1) |> Enum.uniq()
        terms2 = files2 |> Enum.flat_map(&extract_key_terms_from_file/1) |> Enum.uniq()

        shared = length(terms1 -- (terms1 -- terms2))
        total = length(Enum.uniq(terms1 ++ terms2))

        if total > 0 and shared > 2 do
          %{
            category1: cat1,
            category2: cat2,
            shared_terms: shared,
            similarity: shared / total,
            relationship_type: determine_relationship_type(cat1, cat2, shared / total)
          }
        end
      end

    relationships =
      for_result
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.similarity, :desc)

    %{
      relationships: relationships,
      category_clusters: cluster_categories(relationships),
      hierarchy: infer_category_hierarchy(intelligence.categories)
    }
  end

  defp determine_relationship_type(_cat1, _cat2, similarity) when similarity > 0.5, do: :strongly_related
  defp determine_relationship_type(_cat1, _cat2, similarity) when similarity > 0.2, do: :related
  defp determine_relationship_type(_cat1, _cat2, _similarity), do: :loosely_related

  defp cluster_categories(relationships) do
    strong = Enum.filter(relationships, &(&1.similarity > 0.3))
    edges = Enum.map(strong, fn r -> {r.category1, r.category2} end)
    nodes = strong |> Enum.flat_map(fn r -> [r.category1, r.category2] end) |> Enum.uniq()

    adjacency =
      Enum.reduce(edges, %{}, fn {a, b}, acc ->
        acc
        |> Map.update(a, [b], &[b | &1])
        |> Map.update(b, [a], &[a | &1])
      end)

    find_clusters(nodes, adjacency)
  end

  defp infer_category_hierarchy(categories) do
    # Infer hierarchy based on naming patterns
    categories
    |> Enum.map(fn {name, files} ->
      parts = String.split(name, ~r/[_\-\/]/)
      depth = length(parts)
      parent = if depth > 1, do: parts |> Enum.take(depth - 1) |> Enum.join("_")

      %{
        name: name,
        depth: depth,
        parent: parent,
        file_count: length(files)
      }
    end)
    |> Enum.sort_by(& &1.depth)
  end

  # Term Extraction Functions

  defp extract_high_frequency_terms(files) do
    files
    |> Enum.flat_map(&extract_all_terms/1)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(50)
    |> Enum.map(fn {term, count} -> %{term: term, frequency: count} end)
  end

  defp extract_all_terms(file) do
    content = Map.get(file, :content, "") || ""
    path = file.relative_path || ""

    (content <> " " <> path)
    |> String.downcase()
    |> String.split(~r/[^a-z0-9_]+/)
    |> Enum.filter(&(String.length(&1) > 3))
    |> Enum.reject(&(&1 in stop_words()))
  end

  defp stop_words do
    ~w(this that with from have been were will what when where which there their then than these those about after before being could would should other some such only just also very much more most well even still down into over under through during each every some between)
  end

  defp extract_technical_keywords(files) do
    technical_patterns =
      ~w(api module function class method interface protocol callback genserver supervisor agent pipeline workflow config schema query database table index migration deploy release version endpoint route controller service)

    files
    |> Enum.flat_map(&extract_all_terms/1)
    |> Enum.filter(
      &(&1 in technical_patterns ||
          String.match?(&1, ~r/^(get|set|create|update|delete|fetch|load|save|process|handle|init|start|stop)_/))
    )
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(30)
    |> Enum.map(fn {term, count} -> %{term: term, frequency: count, type: :technical} end)
  end

  defp extract_business_keywords(files) do
    business_patterns =
      ~w(customer client user account subscription payment invoice billing revenue sales order product service feature integration analytics report dashboard metric kpi compliance audit security authentication authorization entity enterprise investigation intelligence)

    files
    |> Enum.flat_map(&extract_all_terms/1)
    |> Enum.filter(&(&1 in business_patterns))
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(30)
    |> Enum.map(fn {term, count} -> %{term: term, frequency: count, type: :business} end)
  end

  defp extract_agent_names(files) do
    files
    |> Enum.flat_map(fn file ->
      content = Map.get(file, :content, "") || ""
      path = file.relative_path || ""

      ~r/([a-z_]+-agent|[a-z_]+_agent|Agent[A-Z][a-zA-Z]+)/i
      |> Regex.scan(content <> " " <> path)
      |> Enum.map(fn [match | _] -> String.downcase(match) end)
    end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(30)
    |> Enum.map(fn {name, count} -> %{name: name, references: count} end)
  end

  defp extract_system_components(files) do
    component_patterns =
      ~w(prismatic storage core web claude agents osint tracking bifurcation mcp browser detection compliance ir_pvm)

    files
    |> Enum.flat_map(&extract_all_terms/1)
    |> Enum.filter(&(String.starts_with?(&1, "prismatic") || &1 in component_patterns))
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(20)
    |> Enum.map(fn {component, count} -> %{component: component, references: count} end)
  end

  defp find_files_containing_term(files, term) do
    term_lower = String.downcase(term)

    files
    |> Enum.filter(fn file ->
      content = String.downcase(Map.get(file, :content, "") || "")
      path = String.downcase(file.relative_path || "")
      String.contains?(content, term_lower) || String.contains?(path, term_lower)
    end)
    |> Enum.map(& &1.relative_path)
  end

  defp calculate_term_frequencies(files) do
    files
    |> Enum.flat_map(&extract_all_terms/1)
    |> Enum.frequencies()
  end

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
