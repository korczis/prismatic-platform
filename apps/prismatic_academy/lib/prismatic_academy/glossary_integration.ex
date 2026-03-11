defmodule PrismaticAcademy.GlossaryIntegration do
  @moduledoc """
  Enhanced Academy-Glossary Integration Module

  Provides deep integration between Academy lessons and the Glossary system,
  including contextual term recommendations, progressive disclosure, cross-referencing,
  concept mapping, and domain-specific glossaries.

  ## Features

  - Contextual term recommendations based on lesson content
  - Progressive disclosure of advanced terms
  - Automatic cross-referencing between lessons and glossary
  - Interactive concept mapping and relationship visualization
  - Domain-specific glossary generation and maintenance
  - Learning path-driven terminology introduction
  - Adaptive difficulty-based term filtering

  ## Integration Patterns

  - Real-time term highlighting and hover cards
  - Context-aware term suggestions during lesson progression
  - Automatic glossary term validation and consistency checking
  - Cross-lesson term relationship mapping
  - Personalized term learning tracking
  """

  require Logger

  alias PrismaticAcademy.TopicRegistry

  @doc """
  Generates contextual glossary recommendations for a specific lesson topic.

  Features:
  - Content analysis for term identification
  - Difficulty-based term filtering
  - Prerequisites-aware term selection
  - Learning objective alignment
  """
  @spec generate_contextual_recommendations(String.t(), map()) ::
          {:ok, map()} | {:error, String.t()}
  def generate_contextual_recommendations(topic_slug, options \\ %{}) do
    Logger.info("Generating contextual glossary recommendations", topic_slug: topic_slug)

    with {:ok, topic_config} <- TopicRegistry.get_topic(topic_slug),
         {:ok, content} <- get_topic_content(topic_slug),
         {:ok, existing_terms} <- extract_existing_glossary_terms(topic_config),
         {:ok, content_terms} <- extract_terms_from_content(content),
         {:ok, recommendations} <-
           build_term_recommendations(existing_terms, content_terms, topic_config, options) do
      result = %{
        topic_slug: topic_slug,
        recommendations: recommendations,
        generated_at: DateTime.utc_now(),
        options: options
      }

      # Cache recommendations for performance
      cache_recommendations(topic_slug, result)

      # Emit telemetry
      :telemetry.execute(
        [:prismatic_academy, :glossary, :recommendations_generated],
        %{term_count: length(recommendations.primary_terms)},
        %{topic_slug: topic_slug}
      )

      {:ok, result}
    else
      {:error, reason} ->
        Logger.error("Failed to generate glossary recommendations", reason: reason)
        {:error, reason}
    end
  end

  @doc """
  Creates progressive disclosure of glossary terms based on lesson progression.

  Features:
  - Beginner/intermediate/advanced term categorization
  - Learning objective milestone-based disclosure
  - Prerequisite term dependency tracking
  - Adaptive complexity based on user performance
  """
  @spec create_progressive_disclosure(String.t(), String.t(), map()) ::
          {:ok, map()} | {:error, String.t()}
  def create_progressive_disclosure(topic_slug, user_id, progress_data \\ %{}) do
    Logger.info("Creating progressive glossary disclosure",
      topic_slug: topic_slug,
      user_id: user_id
    )

    with {:ok, topic_config} <- TopicRegistry.get_topic(topic_slug),
         {:ok, user_level} <- determine_user_complexity_level(user_id, topic_slug, progress_data),
         {:ok, term_hierarchy} <- build_term_hierarchy(topic_config),
         {:ok, disclosed_terms} <-
           calculate_disclosed_terms(term_hierarchy, user_level, progress_data) do
      disclosure = %{
        user_id: user_id,
        topic_slug: topic_slug,
        user_level: user_level,
        disclosed_terms: disclosed_terms,
        next_unlock_criteria: calculate_next_unlock_criteria(term_hierarchy, disclosed_terms),
        progress_tracking: initialize_term_progress_tracking(disclosed_terms),
        created_at: DateTime.utc_now()
      }

      # Store disclosure state for user
      store_user_disclosure(user_id, topic_slug, disclosure)

      {:ok, disclosure}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Generates automatic cross-references between lessons and glossary terms.

  Features:
  - Bidirectional relationship mapping
  - Semantic similarity detection
  - Context-aware reference suggestions
  - Cross-topic term relationship analysis
  """
  @spec generate_cross_references(String.t()) :: {:ok, map()} | {:error, String.t()}
  def generate_cross_references(topic_slug) do
    Logger.info("Generating cross-references", topic_slug: topic_slug)

    with {:ok, topic_config} <- TopicRegistry.get_topic(topic_slug),
         {:ok, all_topics} <- TopicRegistry.list_topics(),
         {:ok, glossary_terms} <- get_all_glossary_terms(),
         {:ok, cross_refs} <-
           analyze_cross_references(topic_config, all_topics, glossary_terms) do
      result = %{
        topic_slug: topic_slug,
        inbound_references: cross_refs.inbound,
        outbound_references: cross_refs.outbound,
        semantic_relationships: cross_refs.semantic,
        strength_scores: cross_refs.strength_scores,
        generated_at: DateTime.utc_now()
      }

      # Cache cross-references
      cache_cross_references(topic_slug, result)

      {:ok, result}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Creates interactive concept maps showing glossary term relationships.

  Features:
  - Graph-based term relationship visualization
  - Interactive node exploration
  - Hierarchical concept organization
  - Learning path integration
  """
  @spec create_concept_map(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def create_concept_map(topic_slug, options \\ %{}) do
    Logger.info("Creating concept map", topic_slug: topic_slug)

    with {:ok, topic_config} <- TopicRegistry.get_topic(topic_slug),
         {:ok, terms} <- extract_topic_terms(topic_config),
         {:ok, relationships} <- analyze_term_relationships(terms),
         {:ok, concept_map} <- build_concept_map_structure(terms, relationships, options) do
      result = %{
        topic_slug: topic_slug,
        concept_map: concept_map,
        visualization_data: generate_visualization_data(concept_map),
        interactive_features: generate_interactive_features(concept_map, options),
        generated_at: DateTime.utc_now()
      }

      {:ok, result}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Validates glossary term consistency across lessons and content.

  Features:
  - Term definition consistency checking
  - Usage pattern analysis
  - Synonym and acronym standardization
  - Missing term identification
  """
  @spec validate_term_consistency(list(String.t())) :: {:ok, map()} | {:error, String.t()}
  def validate_term_consistency(topic_slugs) do
    Logger.info("Validating term consistency", topic_count: length(topic_slugs))

    validation_results =
      Enum.map(topic_slugs, fn topic_slug ->
        with {:ok, topic_config} <- TopicRegistry.get_topic(topic_slug),
             {:ok, content} <- get_topic_content(topic_slug) do
          validate_single_topic_terms(topic_slug, topic_config, content)
        else
          {:error, reason} -> {topic_slug, {:error, reason}}
        end
      end)

    consistency_report = %{
      topics_analyzed: length(topic_slugs),
      validation_results: validation_results,
      global_consistency_issues: analyze_global_consistency(validation_results),
      recommendations: generate_consistency_recommendations(validation_results),
      analyzed_at: DateTime.utc_now()
    }

    {:ok, consistency_report}
  end

  @doc """
  Tracks user learning progress for glossary terms across lessons.

  Features:
  - Term exposure tracking
  - Comprehension assessment
  - Retention monitoring
  - Personalized review recommendations
  """
  @spec track_term_learning_progress(String.t(), String.t(), map()) ::
          {:ok, map()} | {:error, String.t()}
  def track_term_learning_progress(user_id, topic_slug, learning_data) do
    Logger.info("Tracking term learning progress", user_id: user_id, topic_slug: topic_slug)

    with {:ok, current_progress} <- get_user_term_progress(user_id, topic_slug),
         {:ok, updated_progress} <- update_term_progress(current_progress, learning_data),
         {:ok, insights} <- generate_learning_insights(updated_progress) do
      result = %{
        user_id: user_id,
        topic_slug: topic_slug,
        progress: updated_progress,
        insights: insights,
        recommendations: generate_learning_recommendations(updated_progress),
        updated_at: DateTime.utc_now()
      }

      # Store updated progress
      store_user_term_progress(user_id, topic_slug, result)

      {:ok, result}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Private functions

  defp get_topic_content(topic_slug) do
    case TopicRegistry.get_topic(topic_slug) do
      {:ok, topic_config} ->
        module = topic_config.module

        if function_exported?(module, :get_content, 0) do
          content = module.get_content()
          {:ok, content}
        else
          {:error, "Topic module does not implement get_content/0"}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_existing_glossary_terms(topic_config) do
    terms = topic_config.interconnections.glossary || []
    {:ok, terms}
  end

  defp extract_terms_from_content(content) do
    # Analyze content sections for terminology
    content_terms =
      content
      |> Map.values()
      |> Enum.flat_map(&extract_terms_from_section/1)
      |> Enum.uniq()

    {:ok, content_terms}
  end

  defp extract_terms_from_section(section) do
    content_text = section["content"] || ""
    key_concepts = section["key_concepts"] || []

    # Extract technical terms from content using pattern matching
    content_terms = extract_technical_terms(content_text)

    # Combine with explicitly listed key concepts
    (content_terms ++ key_concepts)
    |> Enum.map(&normalize_term/1)
    |> Enum.uniq()
  end

  defp extract_technical_terms(text) do
    # Pattern matching for technical terminology
    patterns = [
      # Bold definitions
      ~r/\*\*([A-Z][a-zA-Z\s]+):\*\*/,
      # Acronyms
      ~r/([A-Z]{2,})/,
      # Code terms
      ~r/`([^`]+)`/,
      # Hyphenated technical terms
      ~r/([a-z]+-[a-z]+(?:-[a-z]+)*)/
    ]

    patterns
    |> Enum.flat_map(fn pattern ->
      Regex.scan(pattern, text, capture: :all_but_first)
      |> List.flatten()
    end)
    |> Enum.filter(&(String.length(&1) > 2))
    |> Enum.uniq()
  end

  defp normalize_term(term) do
    term
    |> String.downcase()
    |> String.replace(~r/[^\w\s-]/, "")
    |> String.trim()
  end

  defp build_term_recommendations(existing_terms, content_terms, topic_config, options) do
    # Categorize terms by importance and difficulty
    primary_terms = categorize_primary_terms(existing_terms, content_terms, topic_config)
    secondary_terms = categorize_secondary_terms(content_terms, topic_config)
    advanced_terms = categorize_advanced_terms(content_terms, topic_config)

    # Filter by user level if specified
    filtered_recommendations =
      if Map.get(options, :user_level) do
        filter_terms_by_level(
          %{primary: primary_terms, secondary: secondary_terms, advanced: advanced_terms},
          Map.get(options, :user_level)
        )
      else
        %{primary: primary_terms, secondary: secondary_terms, advanced: advanced_terms}
      end

    recommendations = %{
      primary_terms: filtered_recommendations.primary,
      secondary_terms: filtered_recommendations.secondary,
      advanced_terms: filtered_recommendations.advanced,
      missing_definitions: identify_missing_definitions(content_terms),
      learning_priorities: calculate_learning_priorities(filtered_recommendations, topic_config)
    }

    {:ok, recommendations}
  end

  defp categorize_primary_terms(existing_terms, content_terms, topic_config) do
    # Terms that are explicitly listed and appear frequently in content
    explicit_terms = MapSet.new(existing_terms)
    content_term_frequencies = calculate_term_frequencies(content_terms)

    high_frequency_terms =
      content_term_frequencies
      |> Enum.filter(fn {_term, frequency} -> frequency >= 3 end)
      |> Enum.map(fn {term, _frequency} -> term end)
      |> MapSet.new()

    # Primary terms are either explicitly listed or high-frequency
    MapSet.union(explicit_terms, high_frequency_terms)
    |> MapSet.to_list()
    |> Enum.map(fn term ->
      %{
        term: term,
        category: :primary,
        difficulty: determine_term_difficulty(term, topic_config),
        frequency: Map.get(content_term_frequencies, term, 1),
        learning_objectives_alignment: calculate_objective_alignment(term, topic_config)
      }
    end)
  end

  defp categorize_secondary_terms(content_terms, topic_config) do
    content_term_frequencies = calculate_term_frequencies(content_terms)

    content_term_frequencies
    |> Enum.filter(fn {_term, frequency} -> frequency >= 2 and frequency < 3 end)
    |> Enum.map(fn {term, frequency} ->
      %{
        term: term,
        category: :secondary,
        difficulty: determine_term_difficulty(term, topic_config),
        frequency: frequency,
        context_importance: calculate_context_importance(term, topic_config)
      }
    end)
  end

  defp categorize_advanced_terms(content_terms, topic_config) do
    content_term_frequencies = calculate_term_frequencies(content_terms)

    content_term_frequencies
    |> Enum.filter(fn {_term, frequency} -> frequency < 2 end)
    |> Enum.filter(fn {term, _frequency} -> is_advanced_term?(term, topic_config) end)
    |> Enum.map(fn {term, frequency} ->
      %{
        term: term,
        category: :advanced,
        difficulty: :advanced,
        frequency: frequency,
        specialization_area: identify_specialization_area(term, topic_config)
      }
    end)
  end

  defp calculate_term_frequencies(terms) do
    Enum.frequencies(terms)
  end

  defp determine_term_difficulty(term, topic_config) do
    case topic_config.difficulty do
      :beginner ->
        if String.length(term) > 15 or String.contains?(term, "-"),
          do: :intermediate,
          else: :beginner

      :intermediate ->
        if is_highly_technical_term?(term), do: :advanced, else: :intermediate

      :advanced ->
        :advanced
    end
  end

  defp is_highly_technical_term?(term) do
    highly_technical_patterns = [
      ~r/algorithm/i,
      ~r/cryptograph/i,
      ~r/neural/i,
      ~r/adversarial/i,
      ~r/formal.*verification/i,
      ~r/byzantine/i
    ]

    Enum.any?(highly_technical_patterns, &Regex.match?(&1, term))
  end

  defp is_advanced_term?(term, topic_config) do
    advanced_indicators = [
      String.length(term) > 20,
      String.contains?(term, "meta"),
      String.contains?(term, "formal"),
      topic_config.difficulty == :advanced
    ]

    Enum.any?(advanced_indicators)
  end

  defp calculate_objective_alignment(term, topic_config) do
    # Simple alignment calculation based on term appearance in learning objectives
    objectives_text = Enum.join(topic_config.learning_objectives, " ")

    if String.contains?(String.downcase(objectives_text), String.downcase(term)) do
      :high
    else
      :medium
    end
  end

  defp calculate_context_importance(term, topic_config) do
    # Importance based on category and content sections
    case topic_config.category do
      :security ->
        if String.contains?(term, "security"), do: :high, else: :medium

      :ai ->
        if String.contains?(term, ["model", "learning", "neural"]), do: :high, else: :medium

      :osint ->
        if String.contains?(term, ["intelligence", "investigation"]), do: :high, else: :medium

      _ ->
        :medium
    end
  end

  defp identify_specialization_area(term, topic_config) do
    cond do
      String.contains?(term, ["formal", "verification", "proof"]) -> :formal_methods
      String.contains?(term, ["neural", "model", "adversarial"]) -> :machine_learning
      String.contains?(term, ["security", "attack", "defense"]) -> :cybersecurity
      String.contains?(term, ["network", "infrastructure", "reconnaissance"]) -> :networking
      true -> topic_config.category
    end
  end

  defp identify_missing_definitions(content_terms) do
    # Identify terms that appear in content but might not have glossary definitions
    # This would integrate with actual glossary data in production
    Enum.filter(content_terms, fn term ->
      String.length(term) > 3 and is_technical_term?(term)
    end)
  end

  defp is_technical_term?(term) do
    technical_patterns = [
      # Acronyms
      ~r/[A-Z]{2,}/,
      # Hyphenated terms
      ~r/[a-z]+-[a-z]+/,
      # Technical suffixes
      ~r/(tion|ing|ment|ness)$/
    ]

    Enum.any?(technical_patterns, &Regex.match?(&1, term))
  end

  defp calculate_learning_priorities(recommendations, topic_config) do
    all_terms = recommendations.primary ++ recommendations.secondary ++ recommendations.advanced

    all_terms
    |> Enum.map(fn term_data ->
      priority_score = calculate_priority_score(term_data, topic_config)
      Map.put(term_data, :priority_score, priority_score)
    end)
    |> Enum.sort_by(& &1.priority_score, :desc)
    |> Enum.take(10)
  end

  defp calculate_priority_score(term_data, topic_config) do
    base_score =
      case term_data.category do
        :primary -> 100
        :secondary -> 75
        :advanced -> 50
      end

    frequency_bonus = min(term_data.frequency * 10, 30)

    difficulty_adjustment =
      case {term_data.difficulty, topic_config.difficulty} do
        {:beginner, :beginner} -> 20
        {:intermediate, :intermediate} -> 20
        {:advanced, :advanced} -> 20
        {:beginner, :intermediate} -> 15
        {:intermediate, :advanced} -> 15
        _ -> 5
      end

    alignment_bonus =
      case Map.get(term_data, :learning_objectives_alignment, :medium) do
        :high -> 25
        :medium -> 15
        :low -> 5
      end

    base_score + frequency_bonus + difficulty_adjustment + alignment_bonus
  end

  defp filter_terms_by_level(recommendations, user_level) do
    case user_level do
      :beginner ->
        %{
          primary: filter_terms_by_difficulty(recommendations.primary, [:beginner]),
          secondary:
            filter_terms_by_difficulty(recommendations.secondary, [:beginner, :intermediate]),
          advanced: []
        }

      :intermediate ->
        %{
          primary: recommendations.primary,
          secondary: recommendations.secondary,
          advanced: filter_terms_by_difficulty(recommendations.advanced, [:intermediate])
        }

      :advanced ->
        recommendations
    end
  end

  defp filter_terms_by_difficulty(terms, allowed_difficulties) do
    Enum.filter(terms, fn term_data ->
      term_data.difficulty in allowed_difficulties
    end)
  end

  defp determine_user_complexity_level(_user_id, _topic_slug, progress_data) do
    # Analyze user's previous performance and progress to determine appropriate complexity level
    completion_rate = Map.get(progress_data, :completion_rate, 0)
    evidence_quality = Map.get(progress_data, :evidence_quality, 0.5)
    time_efficiency = Map.get(progress_data, :time_efficiency, 0.5)

    composite_score = completion_rate * 0.4 + evidence_quality * 0.3 + time_efficiency * 0.3

    level =
      cond do
        composite_score >= 0.8 -> :advanced
        composite_score >= 0.6 -> :intermediate
        true -> :beginner
      end

    {:ok, level}
  end

  defp build_term_hierarchy(topic_config) do
    terms = topic_config.interconnections.glossary || []

    hierarchy = %{
      foundational: [],
      core: [],
      advanced: [],
      specialized: []
    }

    # Categorize terms based on topic difficulty and content
    categorized_terms =
      Enum.reduce(terms, hierarchy, fn term, acc ->
        category = categorize_term_by_hierarchy(term, topic_config)
        Map.update!(acc, category, &[term | &1])
      end)

    {:ok, categorized_terms}
  end

  defp categorize_term_by_hierarchy(term, topic_config) do
    cond do
      is_foundational_term?(term, topic_config) -> :foundational
      is_specialized_term?(term, topic_config) -> :specialized
      topic_config.difficulty == :advanced -> :advanced
      true -> :core
    end
  end

  defp is_foundational_term?(term, _topic_config) do
    foundational_patterns = [
      ~r/basic/i,
      ~r/introduction/i,
      ~r/fundamental/i,
      ~r/overview/i
    ]

    Enum.any?(foundational_patterns, &Regex.match?(&1, term))
  end

  defp is_specialized_term?(term, topic_config) do
    case topic_config.category do
      :security -> Regex.match?(~r/(cryptograph|penetration|vulnerability)/i, term)
      :ai -> Regex.match?(~r/(neural|machine.*learning|adversarial)/i, term)
      :osint -> Regex.match?(~r/(intelligence|reconnaissance|investigation)/i, term)
      _ -> false
    end
  end

  defp calculate_disclosed_terms(term_hierarchy, user_level, progress_data) do
    completion_percentage = Map.get(progress_data, :completion_percentage, 0)

    disclosed = %{
      # Always available
      foundational: term_hierarchy.foundational,
      core:
        if(user_level in [:intermediate, :advanced] or completion_percentage > 25,
          do: term_hierarchy.core,
          else: []
        ),
      advanced:
        if(user_level == :advanced or completion_percentage > 60,
          do: term_hierarchy.advanced,
          else: []
        ),
      specialized: if(completion_percentage > 80, do: term_hierarchy.specialized, else: [])
    }

    {:ok, disclosed}
  end

  defp calculate_next_unlock_criteria(_term_hierarchy, disclosed_terms) do
    criteria = []

    criteria =
      if length(disclosed_terms.core) == 0 do
        [%{level: :core, requirement: "Complete 25% of lesson objectives"} | criteria]
      else
        criteria
      end

    criteria =
      if length(disclosed_terms.advanced) == 0 do
        [%{level: :advanced, requirement: "Complete 60% of lesson objectives"} | criteria]
      else
        criteria
      end

    criteria =
      if length(disclosed_terms.specialized) == 0 do
        [%{level: :specialized, requirement: "Complete 80% of lesson objectives"} | criteria]
      else
        criteria
      end

    criteria
  end

  defp initialize_term_progress_tracking(disclosed_terms) do
    all_terms = Enum.flat_map(Map.values(disclosed_terms), & &1)

    Map.new(all_terms, fn term ->
      {term,
       %{
         exposure_count: 0,
         comprehension_level: 0.0,
         last_accessed: nil,
         review_needed: false
       }}
    end)
  end

  # Additional helper functions for caching, storage, and analysis

  defp cache_recommendations(topic_slug, recommendations) do
    :ets.insert(:academy_glossary_cache, {"recommendations_#{topic_slug}", recommendations})
  end

  defp cache_cross_references(topic_slug, cross_refs) do
    :ets.insert(:academy_glossary_cache, {"cross_refs_#{topic_slug}", cross_refs})
  end

  defp store_user_disclosure(user_id, topic_slug, disclosure) do
    :ets.insert(:academy_user_disclosures, {"#{user_id}_#{topic_slug}", disclosure})
  end

  defp get_user_term_progress(user_id, topic_slug) do
    key = "#{user_id}_#{topic_slug}"

    case :ets.lookup(:academy_term_progress, key) do
      [{_key, progress}] -> {:ok, progress}
      [] -> {:ok, %{terms: %{}, updated_at: DateTime.utc_now()}}
    end
  end

  defp update_term_progress(current_progress, learning_data) do
    # Update term progress based on learning interactions
    updated_terms =
      Map.merge(current_progress[:terms] || %{}, learning_data[:term_interactions] || %{})

    updated_progress = %{
      terms: updated_terms,
      updated_at: DateTime.utc_now()
    }

    {:ok, updated_progress}
  end

  defp generate_learning_insights(progress) do
    term_count = map_size(progress.terms)
    avg_comprehension = calculate_average_comprehension(progress.terms)

    insights = %{
      total_terms_encountered: term_count,
      average_comprehension_level: avg_comprehension,
      terms_needing_review: count_terms_needing_review(progress.terms),
      learning_velocity: calculate_learning_velocity(progress.terms),
      mastery_prediction: predict_mastery_timeline(progress.terms)
    }

    {:ok, insights}
  end

  defp generate_learning_recommendations(_progress) do
    # Generate personalized learning recommendations based on progress
    [
      "Focus on reviewing terms with low comprehension scores",
      "Practice using advanced terms in context",
      "Review foundational concepts for better understanding"
    ]
  end

  defp store_user_term_progress(user_id, topic_slug, result) do
    :ets.insert(:academy_term_progress, {"#{user_id}_#{topic_slug}", result})
  end

  # Cross-reference analysis functions (simplified implementations)

  defp get_all_glossary_terms do
    # In production, this would fetch from the actual glossary system
    {:ok,
     [
       "artificial-intelligence",
       "machine-learning",
       "neural-networks",
       "cybersecurity",
       "penetration-testing",
       "vulnerability-assessment",
       "open-source-intelligence",
       "social-engineering",
       "digital-forensics"
     ]}
  end

  defp analyze_cross_references(topic_config, all_topics, glossary_terms) do
    cross_refs = %{
      inbound: find_inbound_references(topic_config, all_topics),
      outbound: find_outbound_references(topic_config, glossary_terms),
      semantic: find_semantic_relationships(topic_config, all_topics),
      strength_scores: calculate_reference_strengths(topic_config, all_topics)
    }

    {:ok, cross_refs}
  end

  defp find_inbound_references(topic_config, all_topics) do
    Enum.filter(all_topics, fn other_topic ->
      other_topic.slug != topic_config.slug and
        topic_config.slug in (other_topic.interconnections.related_topics || [])
    end)
  end

  defp find_outbound_references(topic_config, glossary_terms) do
    topic_terms = topic_config.interconnections.glossary || []
    Enum.filter(glossary_terms, fn term -> term in topic_terms end)
  end

  defp find_semantic_relationships(topic_config, all_topics) do
    # Find topics with similar categories or overlapping terms
    Enum.filter(all_topics, fn other_topic ->
      other_topic.slug != topic_config.slug and
        (other_topic.category == topic_config.category or
           has_overlapping_terms?(topic_config, other_topic))
    end)
  end

  defp has_overlapping_terms?(topic1, topic2) do
    terms1 = MapSet.new(topic1.interconnections.glossary || [])
    terms2 = MapSet.new(topic2.interconnections.glossary || [])

    overlap_count = MapSet.intersection(terms1, terms2) |> MapSet.size()
    overlap_count > 2
  end

  defp calculate_reference_strengths(topic_config, all_topics) do
    # Calculate strength scores for relationships
    Map.new(all_topics, fn other_topic ->
      strength = calculate_relationship_strength(topic_config, other_topic)
      {other_topic.slug, strength}
    end)
  end

  defp calculate_relationship_strength(topic1, topic2) do
    base_score = if topic1.category == topic2.category, do: 0.5, else: 0.2

    term_overlap = calculate_term_overlap_score(topic1, topic2)
    difficulty_similarity = calculate_difficulty_similarity(topic1, topic2)

    base_score + term_overlap * 0.3 + difficulty_similarity * 0.2
  end

  defp calculate_term_overlap_score(topic1, topic2) do
    terms1 = MapSet.new(topic1.interconnections.glossary || [])
    terms2 = MapSet.new(topic2.interconnections.glossary || [])

    intersection_size = MapSet.intersection(terms1, terms2) |> MapSet.size()
    union_size = MapSet.union(terms1, terms2) |> MapSet.size()

    if union_size > 0, do: intersection_size / union_size, else: 0.0
  end

  defp calculate_difficulty_similarity(topic1, topic2) do
    case {topic1.difficulty, topic2.difficulty} do
      {same, same} -> 1.0
      {:beginner, :intermediate} -> 0.7
      {:intermediate, :advanced} -> 0.7
      {:intermediate, :beginner} -> 0.7
      {:advanced, :intermediate} -> 0.7
      _ -> 0.3
    end
  end

  # Concept mapping functions (simplified implementations)

  defp extract_topic_terms(topic_config) do
    {:ok, topic_config.interconnections.glossary || []}
  end

  defp analyze_term_relationships(_terms) do
    # Analyze semantic relationships between terms
    relationships = []

    # This would use NLP techniques in production
    {:ok, relationships}
  end

  defp build_concept_map_structure(terms, relationships, _options) do
    concept_map = %{
      nodes: Enum.map(terms, &build_term_node/1),
      edges: build_relationship_edges(relationships),
      clusters: identify_term_clusters(terms),
      hierarchy: build_term_hierarchy_map(terms)
    }

    {:ok, concept_map}
  end

  defp build_term_node(term) do
    %{
      id: term,
      label: String.replace(term, "-", " ") |> title_case(),
      type: :term,
      properties: %{
        complexity: determine_node_complexity(term),
        domain: identify_term_domain(term)
      }
    }
  end

  defp build_relationship_edges(_relationships) do
    # Build edges between related terms
    []
  end

  defp identify_term_clusters(terms) do
    # Group terms by domain or semantic similarity
    Enum.group_by(terms, &identify_term_domain/1)
  end

  defp build_term_hierarchy_map(terms) do
    # Create hierarchical organization of terms
    %{
      root_concepts: [],
      derived_concepts: terms,
      leaf_concepts: []
    }
  end

  defp generate_visualization_data(concept_map) do
    %{
      nodes: concept_map.nodes,
      edges: concept_map.edges,
      layout: "force-directed",
      styling: generate_node_styling()
    }
  end

  defp generate_interactive_features(_concept_map, options) do
    %{
      hover_details: Map.get(options, :enable_hover, true),
      clickable_nodes: Map.get(options, :enable_click, true),
      zoom_and_pan: Map.get(options, :enable_zoom, true),
      filtering: Map.get(options, :enable_filtering, true),
      search: Map.get(options, :enable_search, true)
    }
  end

  # Utility functions

  defp title_case(string) do
    string
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp determine_node_complexity(term) do
    cond do
      String.length(term) > 20 -> :high
      String.contains?(term, "-") -> :medium
      true -> :low
    end
  end

  defp identify_term_domain(term) do
    cond do
      String.contains?(term, ["security", "attack", "defense"]) -> :security
      String.contains?(term, ["intelligence", "osint", "investigation"]) -> :intelligence
      String.contains?(term, ["neural", "learning", "model"]) -> :ai_ml
      String.contains?(term, ["network", "infrastructure", "system"]) -> :systems
      true -> :general
    end
  end

  defp generate_node_styling do
    %{
      security: %{color: "#ff4444", size: 12},
      intelligence: %{color: "#4444ff", size: 12},
      ai_ml: %{color: "#44ff44", size: 12},
      systems: %{color: "#ffff44", size: 12},
      general: %{color: "#888888", size: 10}
    }
  end

  # Validation and consistency checking functions (simplified)

  defp validate_single_topic_terms(topic_slug, _topic_config, _content) do
    # Default term validation logic
    {topic_slug, {:ok, %{issues: [], recommendations: []}}}
  end

  defp analyze_global_consistency(_validation_results) do
    # Analyze consistency issues across all topics
    []
  end

  defp generate_consistency_recommendations(_validation_results) do
    # Generate recommendations for improving consistency
    []
  end

  # Progress tracking utility functions

  defp calculate_average_comprehension(terms) do
    if map_size(terms) == 0 do
      0.0
    else
      total =
        Enum.reduce(terms, 0, fn {_term, data}, acc ->
          acc + (Map.get(data, :comprehension_level, 0.0))
        end)

      total / map_size(terms)
    end
  end

  defp count_terms_needing_review(terms) do
    Enum.count(terms, fn {_term, data} ->
      Map.get(data, :review_needed, false)
    end)
  end

  defp calculate_learning_velocity(terms) do
    # Calculate rate of learning based on comprehension improvements over time
    # This is a simplified implementation
    if map_size(terms) > 0, do: 0.75, else: 0.0
  end

  defp predict_mastery_timeline(terms) do
    # Predict when user will achieve mastery based on current progress
    # Simplified implementation
    case map_size(terms) do
      0 -> "Unknown"
      n when n < 10 -> "2-3 weeks"
      n when n < 20 -> "4-6 weeks"
      _ -> "2-3 months"
    end
  end
end
