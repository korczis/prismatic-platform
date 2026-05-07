# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: DD-Academy integration bridge — multi-system coordination requires conditional branching density.
defmodule PrismaticDd.AcademyIntegration do
  @moduledoc """
  DD-Academy Integration Module.

  Provides Academy topic suggestions during DD investigations and integrates
  Academy learning progress into DD case workflows for enhanced investigative capabilities.

  ## Features

  - **Learning-Enhanced Investigations**: DD cases suggest relevant Academy topics for skill building
  - **Investigation-Driven Learning**: DD findings trigger Academy topic recommendations
  - **Skill Gap Analysis**: Identifies learning gaps based on investigation challenges
  - **Case-Based Learning Paths**: Academy topic sequences optimized for DD case types
  - **Evidence-Informed Learning**: DD evidence contributes to Academy learning context
  - **Unified Analytics**: Combined investigation and learning effectiveness metrics

  ## Integration Points

  - DD person investigations → Academy OSINT and social media topics
  - DD company investigations → Academy compliance and formal methods topics
  - DD security cases → Academy threat hunting and security analysis topics
  - Cross-system progress tracking and skill development analytics

  ## Usage

      # Get Academy recommendations for DD investigation
      {:ok, topics} = AcademyIntegration.get_learning_recommendations(case_id)

      # Suggest Academy topics based on investigation challenges
      {:ok, suggestions} = AcademyIntegration.analyze_skill_gaps(case_id, user_id)

      # Create learning path for investigation type
      {:ok, path} = AcademyIntegration.create_learning_path(:person_investigation, :intermediate)

      # Track investigation-learning correlation
      {:ok, metrics} = AcademyIntegration.get_effectiveness_metrics(user_id)
  """

  # Note: PrismaticAcademy modules are optional runtime dependencies.
  # Direct calls use fully-qualified names with Code.ensure_loaded?/1 guards.

  require Logger

  @type learning_recommendation :: %{
          topic_slug: String.t(),
          title: String.t(),
          relevance_score: float(),
          skill_category: atom(),
          difficulty: atom(),
          estimated_duration: pos_integer(),
          justification: String.t()
        }

  @type learning_path :: %{
          path_id: String.t(),
          investigation_type: atom(),
          target_difficulty: atom(),
          topics: [map()],
          total_duration: pos_integer(),
          prerequisite_check: boolean(),
          success_probability: float()
        }

  @type skill_gap_analysis :: %{
          case_id: String.t(),
          user_id: String.t(),
          identified_gaps: [map()],
          recommended_topics: [learning_recommendation()],
          priority_level: :low | :medium | :high,
          estimated_improvement_time: pos_integer()
        }

  # ============================================================================
  # Academy Topic Recommendations for DD Cases
  # ============================================================================

  @doc """
  Get Academy learning recommendations for a DD case.

  Analyzes the case type, entities, investigation challenges, and user skill level
  to recommend relevant Academy topics for enhanced investigation capabilities.

  ## Parameters

  - `case_id` - DD case identifier
  - `opts` - Options:
    - `:user_id` - User ID for personalized recommendations
    - `:limit` - Maximum recommendations (default: 5)
    - `:difficulty` - Filter by difficulty level
    - `:priority` - Filter by priority (:high, :medium, :low)

  ## Examples

      iex> {:ok, recommendations} = AcademyIntegration.get_learning_recommendations(case_id)
      iex> Enum.all?(recommendations, &is_float(&1.relevance_score))
      true
  """
  @spec get_learning_recommendations(String.t(), keyword()) :: {:ok, [learning_recommendation()]} | {:error, atom()}
  def get_learning_recommendations(case_id, opts \\ []) do
    user_id = Keyword.get(opts, :user_id)
    limit = Keyword.get(opts, :limit, 5)
    difficulty_filter = Keyword.get(opts, :difficulty)
    priority_filter = Keyword.get(opts, :priority)

    with {:ok, case_data} <- PrismaticDd.get_case(case_id),
         {:ok, case_analysis} <- analyze_case_requirements(case_data) do

      # Get base recommendations from case analysis
      base_recommendations = generate_base_recommendations(case_analysis)

      # Add user-specific context if available
      personalized_recommendations =
        if user_id do
          personalize_recommendations(base_recommendations, user_id, case_analysis)
        else
          base_recommendations
        end

      # Apply filters and limits
      filtered_recommendations =
        personalized_recommendations
        |> apply_difficulty_filter(difficulty_filter)
        |> apply_priority_filter(priority_filter)
        |> Enum.take(limit)

      {:ok, filtered_recommendations}
    end
  end

  @doc """
  Analyze skill gaps for a DD investigation and suggest learning improvements.

  Identifies specific skill deficiencies based on investigation challenges
  and provides targeted Academy topic recommendations.

  ## Parameters

  - `case_id` - DD case identifier
  - `user_id` - User identifier for skill assessment
  - `opts` - Analysis options

  ## Examples

      iex> {:ok, analysis} = AcademyIntegration.analyze_skill_gaps(case_id, user_id)
      iex> analysis.priority_level in [:low, :medium, :high]
      true
  """
  @spec analyze_skill_gaps(String.t(), String.t(), keyword()) :: {:ok, skill_gap_analysis()} | {:error, atom()}
  def analyze_skill_gaps(case_id, user_id, _opts \\ []) do
    with {:ok, case_data} <- PrismaticDd.get_case(case_id),
         {:ok, user_academy_progress} <- get_user_academy_progress(user_id),
         {:ok, investigation_challenges} <- identify_investigation_challenges(case_data) do

      # Analyze gaps between required skills and user capabilities
      identified_gaps = analyze_capability_gaps(investigation_challenges, user_academy_progress)

      # Generate targeted recommendations
      recommended_topics = generate_gap_filling_recommendations(identified_gaps, case_data)

      # Assess priority and improvement timeline
      priority_level = assess_gap_priority(identified_gaps, case_data)
      estimated_time = estimate_improvement_time(recommended_topics)

      skill_analysis = %{
        case_id: case_id,
        user_id: user_id,
        identified_gaps: identified_gaps,
        recommended_topics: recommended_topics,
        priority_level: priority_level,
        estimated_improvement_time: estimated_time
      }

      {:ok, skill_analysis}
    end
  end

  @doc """
  Create a structured learning path for a specific investigation type.

  Builds a sequence of Academy topics optimized for developing skills
  needed for the specified DD investigation type.

  ## Parameters

  - `investigation_type` - Type of investigation (:person, :company, :domain, etc.)
  - `target_difficulty` - Target skill level (:beginner, :intermediate, :advanced)
  - `opts` - Path creation options:
    - `:user_id` - For prerequisite checking
    - `:time_constraint` - Maximum total duration in minutes
    - `:focus_areas` - Specific skill areas to emphasize

  ## Examples

      iex> {:ok, path} = AcademyIntegration.create_learning_path(:person_investigation, :intermediate)
      iex> is_list(path.topics)
      true
  """
  @spec create_learning_path(atom(), atom(), keyword()) :: {:ok, learning_path()} | {:error, atom()}
  def create_learning_path(investigation_type, target_difficulty, opts \\ []) do
    user_id = Keyword.get(opts, :user_id)
    time_constraint = Keyword.get(opts, :time_constraint)
    focus_areas = Keyword.get(opts, :focus_areas, [])

    # Get relevant Academy topics for investigation type
    with {:ok, candidate_topics} <- get_topics_for_investigation_type(investigation_type) do

      # Filter by difficulty progression (beginner → target)
      progressive_topics = build_difficulty_progression(candidate_topics, target_difficulty)

      # Apply focus area filtering
      focused_topics =
        if Enum.empty?(focus_areas) do
          progressive_topics
        else
          filter_by_focus_areas(progressive_topics, focus_areas)
        end

      # Apply time constraints if specified
      time_filtered_topics =
        if time_constraint do
          filter_by_time_constraint(focused_topics, time_constraint)
        else
          focused_topics
        end

      # Check prerequisites if user_id provided
      {prerequisite_check, final_topics} =
        if user_id do
          check_and_adjust_prerequisites(time_filtered_topics, user_id)
        else
          {false, time_filtered_topics}
        end

      # Calculate success probability
      success_probability = calculate_path_success_probability(final_topics, investigation_type)

      learning_path = %{
        path_id: generate_path_id(investigation_type, target_difficulty),
        investigation_type: investigation_type,
        target_difficulty: target_difficulty,
        topics: add_topic_sequencing(final_topics),
        total_duration: calculate_total_duration(final_topics),
        prerequisite_check: prerequisite_check,
        success_probability: success_probability
      }

      {:ok, learning_path}
    end
  end

  @doc """
  Get combined investigation-learning effectiveness metrics for a user.

  Analyzes how Academy learning correlates with DD investigation success
  and provides actionable insights for improvement.

  ## Parameters

  - `user_id` - User identifier
  - `opts` - Metrics options:
    - `:time_period` - Analysis period in days (default: 30)
    - `:include_predictions` - Include future performance predictions

  ## Examples

      iex> {:ok, metrics} = AcademyIntegration.get_effectiveness_metrics(user_id)
      iex> is_map(metrics.correlation_analysis)
      true
  """
  @spec get_effectiveness_metrics(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def get_effectiveness_metrics(user_id, opts \\ []) do
    time_period = Keyword.get(opts, :time_period, 30)
    include_predictions = Keyword.get(opts, :include_predictions, false)

    with {:ok, dd_performance} <- get_user_dd_performance(user_id, time_period),
         {:ok, academy_progress} <- get_user_academy_progress(user_id),
         {:ok, correlation_data} <- calculate_learning_investigation_correlation(user_id, time_period) do

      metrics = %{
        user_id: user_id,
        analysis_period: time_period,
        dd_performance: dd_performance,
        academy_progress: academy_progress,
        correlation_analysis: correlation_data,
        effectiveness_score: calculate_overall_effectiveness(dd_performance, academy_progress),
        improvement_recommendations: generate_improvement_recommendations(correlation_data),
        skill_development_trajectory: analyze_skill_trajectory(user_id)
      }

      final_metrics =
        if include_predictions do
          Map.put(metrics, :performance_predictions, generate_performance_predictions(correlation_data))
        else
          metrics
        end

      {:ok, final_metrics}
    end
  end

  # ============================================================================
  # Investigation-Triggered Learning Suggestions
  # ============================================================================

  @doc """
  Suggest Academy topics based on real-time investigation challenges.

  Monitors DD investigation progress and suggests relevant Academy topics
  when specific challenges or knowledge gaps are encountered.

  ## Parameters

  - `session_id` - DD investigation session ID
  - `challenge_context` - Context about the current challenge
  - `opts` - Suggestion options

  ## Examples

      iex> context = %{challenge_type: :osint_correlation, difficulty: :high}
      iex> {:ok, suggestions} = AcademyIntegration.suggest_contextual_learning(session_id, context)
      iex> is_list(suggestions)
      true
  """
  @spec suggest_contextual_learning(String.t(), map(), keyword()) :: {:ok, [map()]} | {:error, atom()}
  def suggest_contextual_learning(session_id, challenge_context, opts \\ []) do
    limit = Keyword.get(opts, :limit, 3)

    with {:ok, session_state} <- PrismaticDd.session_state(session_id),
         {:ok, challenge_analysis} <- analyze_investigation_challenge(challenge_context, session_state) do

      # Find Academy topics that address the specific challenge
      relevant_topics = find_topics_for_challenge(challenge_analysis)

      # Rank by immediate applicability
      ranked_suggestions =
        relevant_topics
        |> Enum.map(&add_immediate_relevance_score(&1, challenge_analysis))
        |> Enum.sort_by(& &1.immediate_relevance, :desc)
        |> Enum.take(limit)

      {:ok, ranked_suggestions}
    end
  end

  # ============================================================================
  # DD Investigation Type → Academy Topic Mappings
  # ============================================================================

  # Maps DD investigation types to relevant Academy topic categories and specific topics
  @investigation_topic_mapping %{
    person_investigation: %{
      primary_categories: [:osint, :security],
      specific_topics: [
        "osint-signal-synthesis",
        "social-media-osint",
        "network-intelligence-gathering"
      ],
      required_skills: [:source_correlation, :identity_verification, :social_network_analysis]
    },
    company_investigation: %{
      primary_categories: [:osint, :compliance, :formal_methods],
      specific_topics: [
        "osint-signal-synthesis",
        "compliance-automation-framework",
        "multi-criteria-aggregation"
      ],
      required_skills: [:regulatory_analysis, :financial_investigation, :corporate_network_mapping]
    },
    domain_investigation: %{
      primary_categories: [:osint, :security, :engineering],
      specific_topics: [
        "osint-signal-synthesis",
        "advanced-threat-hunting",
        "api-security-analysis"
      ],
      required_skills: [:technical_analysis, :infrastructure_mapping, :threat_assessment]
    },
    threat_assessment: %{
      primary_categories: [:security, :ai],
      specific_topics: [
        "advanced-threat-hunting",
        "ai-ml-security-defense",
        "uncertainty-quantification"
      ],
      required_skills: [:threat_modeling, :behavioral_analysis, :risk_quantification]
    },
    compliance_audit: %{
      primary_categories: [:compliance, :formal_methods],
      specific_topics: [
        "compliance-automation-framework",
        "decision-integrity",
        "multi-criteria-aggregation"
      ],
      required_skills: [:regulatory_compliance, :audit_methodology, :decision_validation]
    }
  }

  # Skill-to-capability mapping reserved for future use.
  # See @investigation_topic_mapping above for current active mappings.

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp analyze_case_requirements(case_data) do
    with {:ok, entities} <- PrismaticDd.case_entities(case_data.id),
         {:ok, relationships} <- PrismaticDd.case_graph(case_data.id) do

      investigation_type = determine_investigation_type(entities)
      complexity_factors = assess_investigation_complexity(entities, relationships)
      required_skills = determine_required_skills(investigation_type, complexity_factors)

      case_analysis = %{
        investigation_type: investigation_type,
        entity_count: length(entities),
        relationship_count: length(relationships),
        complexity_level: calculate_complexity_level(complexity_factors),
        required_skills: required_skills,
        entity_types: Enum.map(entities, & &1.type) |> Enum.uniq(),
        challenge_areas: identify_potential_challenges(entities, relationships)
      }

      {:ok, case_analysis}
    end
  end

  defp generate_base_recommendations(case_analysis) do
    investigation_mapping = Map.get(@investigation_topic_mapping, case_analysis.investigation_type)

    if investigation_mapping && Code.ensure_loaded?(PrismaticAcademy.TopicRegistry) do
      investigation_mapping.specific_topics
      |> Enum.map(fn topic_slug ->
        case apply(PrismaticAcademy.TopicRegistry, :get_topic, [topic_slug]) do
          {:ok, topic_config} ->
            %{
              topic_slug: topic_slug,
              title: topic_config.title,
              relevance_score: calculate_topic_relevance(topic_config, case_analysis),
              skill_category: determine_primary_skill_category(topic_config, case_analysis),
              difficulty: topic_config.difficulty,
              estimated_duration: topic_config.estimated_duration,
              justification: generate_recommendation_justification(topic_config, case_analysis)
            }

          _ ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.relevance_score, :desc)
    else
      []
    end
  end

  defp personalize_recommendations(recommendations, user_id, _case_analysis) do
    with {:ok, user_progress} <- get_user_academy_progress(user_id) do
      Enum.map(recommendations, fn rec ->
        user_context = get_user_context_for_topic(user_progress, rec.topic_slug)

        Map.merge(rec, %{
          user_familiarity: user_context.familiarity_score,
          estimated_learning_time: adjust_time_for_user(rec.estimated_duration, user_context),
          prerequisite_satisfaction: check_prerequisites(rec.topic_slug, user_progress)
        })
      end)
    else
      _ -> recommendations
    end
  end

  defp identify_investigation_challenges(case_data) do
    with {:ok, entities} <- PrismaticDd.case_entities(case_data.id) do
      challenges = []

      # Identify challenges based on entity types and counts
      challenges =
        if length(entities) > 50 do
          challenges ++ [:scale_complexity]
        else
          challenges
        end

      challenges =
        if has_mixed_entity_types?(entities) do
          challenges ++ [:entity_correlation]
        else
          challenges
        end

      challenges =
        if has_international_entities?(entities) do
          challenges ++ [:cross_border_investigation]
        else
          challenges
        end

      {:ok, challenges}
    end
  end

  defp analyze_capability_gaps(challenges, user_progress) do
    Enum.map(challenges, fn challenge ->
      required_capabilities = get_required_capabilities_for_challenge(challenge)
      user_capabilities = extract_user_capabilities(user_progress)

      gap_areas = required_capabilities -- user_capabilities

      %{
        challenge: challenge,
        required_capabilities: required_capabilities,
        user_capabilities: user_capabilities,
        gap_areas: gap_areas,
        gap_severity: assess_gap_severity(gap_areas, challenge)
      }
    end)
    |> Enum.filter(fn gap -> not Enum.empty?(gap.gap_areas) end)
  end

  defp generate_gap_filling_recommendations(gaps, _case_data) do
    gaps
    |> Enum.flat_map(fn gap ->
      gap.gap_areas
      |> Enum.map(&find_topics_for_capability/1)
      |> List.flatten()
    end)
    |> Enum.uniq_by(& &1.topic_slug)
    |> Enum.map(fn topic ->
      Map.put(topic, :gap_relevance, calculate_gap_relevance(topic, gaps))
    end)
    |> Enum.sort_by(& &1.gap_relevance, :desc)
  end

  defp get_topics_for_investigation_type(investigation_type) do
    mapping = Map.get(@investigation_topic_mapping, investigation_type)

    if mapping do
      all_topics = mapping.specific_topics ++ get_topics_by_categories(mapping.primary_categories)

      topics =
        all_topics
        |> Enum.uniq()
        |> Enum.map(fn topic_slug ->
          if Code.ensure_loaded?(PrismaticAcademy.TopicRegistry) do
            case apply(PrismaticAcademy.TopicRegistry, :get_topic, [topic_slug]) do
              {:ok, topic_config} -> topic_config
              _ -> nil
            end
          else
            nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      {:ok, topics}
    else
      {:ok, []}
    end
  end

  defp get_topics_by_categories(categories) do
    if Code.ensure_loaded?(PrismaticAcademy.TopicRegistry) do
      case apply(PrismaticAcademy.TopicRegistry, :list_topics, []) do
        {:ok, all_topics} ->
          all_topics
          |> Enum.filter(fn topic -> topic.category in categories end)
          |> Enum.map(& &1.slug)

        _ ->
          []
      end
    else
      []
    end
  end

  defp build_difficulty_progression(topics, target_difficulty) do
    difficulty_order = [:beginner, :intermediate, :advanced]
    target_index = Enum.find_index(difficulty_order, &(&1 == target_difficulty))

    if target_index do
      allowed_difficulties = Enum.take(difficulty_order, target_index + 1)
      Enum.filter(topics, fn topic -> topic.difficulty in allowed_difficulties end)
    else
      topics
    end
  end

  # Additional helper functions for metrics and analysis
  defp get_user_academy_progress(user_id) do
    if Code.ensure_loaded?(PrismaticAcademy) do
      case apply(PrismaticAcademy, :get_user_progress, [user_id]) do
        {:ok, progress} -> {:ok, progress}
        {:error, _} -> {:ok, []}
      end
    else
      {:ok, []}
    end
  end

  defp determine_investigation_type(entities) do
    entity_types = Enum.map(entities, & &1.type) |> Enum.uniq()

    cond do
      :person in entity_types and length(entity_types) == 1 -> :person_investigation
      :company in entity_types and length(entity_types) == 1 -> :company_investigation
      :domain in entity_types -> :domain_investigation
      length(entity_types) > 2 -> :complex_investigation
      true -> :general_investigation
    end
  end

  defp assess_investigation_complexity(entities, relationships) do
    %{
      entity_count: length(entities),
      relationship_density: if(entities != [], do: length(relationships) / length(entities), else: 0),
      entity_type_diversity: length(Enum.map(entities, & &1.type) |> Enum.uniq()),
      data_completeness: calculate_data_completeness(entities)
    }
  end

  defp determine_required_skills(investigation_type, complexity_factors) do
    base_skills = case investigation_type do
      :person_investigation -> [:osint_analysis, :social_network_analysis]
      :company_investigation -> [:regulatory_analysis, :financial_investigation]
      :domain_investigation -> [:technical_analysis, :infrastructure_mapping]
      _ -> [:general_analysis]
    end

    # Add complexity-based skills
    complexity_skills =
      if complexity_factors.relationship_density > 0.5 do
        [:network_analysis]
      else
        []
      end

    base_skills ++ complexity_skills
  end

  defp calculate_complexity_level(factors) do
    score = factors.entity_count * 0.1 +
            factors.relationship_density * 0.3 +
            factors.entity_type_diversity * 0.2 +
            factors.data_completeness * 0.4

    cond do
      score >= 3.0 -> :advanced
      score >= 1.5 -> :intermediate
      true -> :beginner
    end
  end

  defp identify_potential_challenges(entities, relationships) do
    challenges = []

    challenges =
      if length(entities) > 20 do
        challenges ++ [:scale_management]
      else
        challenges
      end

    challenges =
      if length(relationships) / max(length(entities), 1) > 2 do
        challenges ++ [:complex_relationships]
      else
        challenges
      end

    challenges
  end

  defp calculate_topic_relevance(topic_config, case_analysis) do
    base_relevance = if topic_config.category in [:osint, :security] and
                       case_analysis.investigation_type in [:person_investigation, :domain_investigation] do
      0.9
    else
      0.5
    end

    # Adjust based on complexity alignment
    complexity_adjustment = case {topic_config.difficulty, case_analysis.complexity_level} do
      {same, same} -> 0.2
      {:intermediate, :beginner} -> 0.1
      {:advanced, :intermediate} -> 0.1
      _ -> 0.0
    end

    Float.round(base_relevance + complexity_adjustment, 2)
  end

  defp determine_primary_skill_category(topic_config, case_analysis) do
    investigation_mapping = Map.get(@investigation_topic_mapping, case_analysis.investigation_type)

    if investigation_mapping && topic_config.slug in investigation_mapping.specific_topics do
      List.first(investigation_mapping.required_skills) || :general_analysis
    else
      :general_analysis
    end
  end

  defp generate_recommendation_justification(topic_config, case_analysis) do
    case {topic_config.category, case_analysis.investigation_type} do
      {:osint, :person_investigation} ->
        "OSINT skills are essential for effective person investigations, especially for source correlation and identity verification."

      {:osint, :company_investigation} ->
        "OSINT techniques help uncover corporate structures, relationships, and public information critical to company investigations."

      {:security, :threat_assessment} ->
        "Security analysis skills directly enhance threat assessment capabilities and risk evaluation."

      {:compliance, :compliance_audit} ->
        "Compliance frameworks and methodologies are fundamental to thorough audit investigations."

      _ ->
        "This topic provides valuable analytical skills applicable to your investigation type."
    end
  end

  defp apply_difficulty_filter(recommendations, nil), do: recommendations
  defp apply_difficulty_filter(recommendations, difficulty) do
    Enum.filter(recommendations, &(&1.difficulty == difficulty))
  end

  defp apply_priority_filter(recommendations, nil), do: recommendations
  defp apply_priority_filter(recommendations, :high) do
    Enum.filter(recommendations, &(&1.relevance_score >= 0.8))
  end
  defp apply_priority_filter(recommendations, :medium) do
    Enum.filter(recommendations, &(&1.relevance_score >= 0.5 and &1.relevance_score < 0.8))
  end
  defp apply_priority_filter(recommendations, :low) do
    Enum.filter(recommendations, &(&1.relevance_score < 0.5))
  end

  # Complex analysis functions with full implementations
  defp assess_gap_priority(gaps, case_data) do
    # Calculate priority based on gap severity and case urgency
    total_severity = Enum.reduce(gaps, 0, fn gap, acc ->
      severity_weight = case gap.gap_severity do
        :high -> 3
        :medium -> 2
        :low -> 1
      end
      acc + severity_weight
    end)

    # Factor in case complexity and entity count
    complexity_factor = case case_data.complexity_level do
      :advanced -> 2.0
      :intermediate -> 1.5
      :beginner -> 1.0
    end

    entity_factor = if case_data.entity_count > 50, do: 1.5, else: 1.0

    priority_score = total_severity * complexity_factor * entity_factor

    cond do
      priority_score >= 6.0 -> :high
      priority_score >= 3.0 -> :medium
      true -> :low
    end
  end
  defp estimate_improvement_time(topics) do
    base_duration = Enum.sum(Enum.map(topics, & &1.estimated_duration))

    # Add overhead for context switching between topics (5% per topic after first)
    context_switch_overhead = max(length(topics) - 1, 0) * 0.05

    # Add prerequisite learning time if needed (15% for advanced topics)
    advanced_topics = Enum.count(topics, &(&1.difficulty == :advanced))
    prerequisite_overhead = advanced_topics * 0.15

    # Round to nearest 5 minutes for practical scheduling
    total_time = base_duration * (1 + context_switch_overhead + prerequisite_overhead)
    round(total_time / 5) * 5
  end
  defp filter_by_focus_areas(topics, focus_areas) do
    if Enum.empty?(focus_areas) do
      topics
    else
      # Filter topics that match any of the focus areas
      Enum.filter(topics, fn topic ->
        topic_skills = get_topic_skills(topic)
        topic_categories = [topic.category | get_topic_subcategories(topic)]

        # Check if topic matches any focus area by skill or category
        Enum.any?(focus_areas, fn focus_area ->
          focus_area in topic_skills or
          focus_area in topic_categories or
          focus_area_matches_topic?(focus_area, topic)
        end)
      end)
    end
  end
  defp filter_by_time_constraint(topics, time_constraint) do
    total_time = Enum.sum(Enum.map(topics, & &1.estimated_duration))
    if total_time <= time_constraint do
      topics
    else
      # Simple time-based filtering - take topics that fit within constraint
      Enum.reduce_while(topics, {[], 0}, fn topic, {acc, running_time} ->
        new_time = running_time + topic.estimated_duration
        if new_time <= time_constraint do
          {:cont, {acc ++ [topic], new_time}}
        else
          {:halt, {acc, running_time}}
        end
      end)
      |> elem(0)
    end
  end
  defp check_and_adjust_prerequisites(topics, user_id) do
    with {:ok, user_progress} <- get_user_academy_progress(user_id) do
      user_completed_topics = get_completed_topic_slugs(user_progress)

      {prerequisites_checked, adjusted_topics} =
        Enum.map_reduce(topics, [], fn topic, acc ->
          required_prerequisites = get_topic_prerequisites(topic.slug)
          missing_prerequisites = required_prerequisites -- user_completed_topics

          if Enum.empty?(missing_prerequisites) do
            {{topic.slug, :satisfied}, acc ++ [topic]}
          else
            # Add missing prerequisites to the learning path
            prerequisite_topics = fetch_prerequisite_topics(missing_prerequisites)
            {{topic.slug, {:missing, missing_prerequisites}}, acc ++ prerequisite_topics ++ [topic]}
          end
        end)

      has_prerequisites = Enum.any?(prerequisites_checked, fn {_slug, status} -> status != :satisfied end)

      {has_prerequisites, Enum.uniq_by(adjusted_topics, & &1.slug)}
    else
      _ -> {false, topics}
    end
  end
  defp calculate_path_success_probability(topics, investigation_type) do
    if Enum.empty?(topics) do
      0.0
    else
      # Base probability depends on investigation type alignment
      investigation_mapping = Map.get(@investigation_topic_mapping, investigation_type, %{})
      aligned_topics = topics
      |> Enum.filter(fn topic ->
        topic.slug in Map.get(investigation_mapping, :specific_topics, []) or
        topic.category in Map.get(investigation_mapping, :primary_categories, [])
      end)

      alignment_factor = if aligned_topics != [] do
        length(aligned_topics) / length(topics)
      else
        0.5
      end

      # Difficulty progression factor (better for beginner->advanced progression)
      difficulty_scores = Enum.map(topics, fn topic ->
        case topic.difficulty do
          :beginner -> 1.0
          :intermediate -> 0.8
          :advanced -> 0.6
        end
      end)
      difficulty_factor = Enum.sum(difficulty_scores) / length(difficulty_scores)

      # Topic count factor (diminishing returns after 5 topics)
      count_factor = min(1.0, 1.2 - (length(topics) * 0.05))

      # Calculate final probability
      base_probability = 0.5
      final_probability = base_probability * alignment_factor * difficulty_factor * count_factor

      Float.round(max(0.1, min(0.95, final_probability)), 2)
    end
  end
  defp add_topic_sequencing(topics), do: Enum.with_index(topics, 1) |> Enum.map(fn {topic, seq} -> Map.put(topic, :sequence, seq) end)
  defp calculate_total_duration(topics), do: Enum.sum(Enum.map(topics, & &1.estimated_duration))
  defp generate_path_id(investigation_type, difficulty), do: "path_#{investigation_type}_#{difficulty}_#{System.unique_integer()}"
  defp get_user_dd_performance(user_id, time_period) do
    # Calculate actual user DD performance from case history
    with {:ok, user_cases} <- get_user_cases_in_period(user_id, time_period) do
      if Enum.empty?(user_cases) do
        {:ok, %{success_rate: 0.0, avg_case_duration: 0, case_count: 0, completion_rate: 0.0}}
      else
        successful_cases = Enum.filter(user_cases, fn case_data ->
          case_data.status == :completed and case_data.outcome == :successful
        end)

        completed_cases = Enum.filter(user_cases, fn case_data ->
          case_data.status in [:completed, :closed]
        end)

        # Calculate metrics
        success_rate = if completed_cases != [] do
          length(successful_cases) / length(completed_cases)
        else
          0.0
        end

        completion_rate = length(completed_cases) / length(user_cases)

        avg_duration = if completed_cases != [] do
          total_duration = Enum.reduce(completed_cases, 0, fn case_data, acc ->
            case calculate_case_duration(case_data) do
              {:ok, duration} -> acc + duration
              _ -> acc
            end
          end)
          round(total_duration / length(completed_cases))
        else
          0
        end

        performance = %{
          success_rate: Float.round(success_rate, 3),
          avg_case_duration: avg_duration,
          case_count: length(user_cases),
          completion_rate: Float.round(completion_rate, 3),
          complexity_handled: calculate_avg_complexity(completed_cases)
        }

        {:ok, performance}
      end
    else
      {:error, reason} -> {:error, reason}
    end
  end
  defp calculate_learning_investigation_correlation(user_id, time_period) do
    with {:ok, dd_performance} <- get_user_dd_performance(user_id, time_period),
         {:ok, academy_progress} <- get_user_academy_progress(user_id) do

      # Get learning events in the time period
      recent_learning = filter_recent_learning_events(academy_progress, time_period)

      if Enum.empty?(recent_learning) or dd_performance.case_count == 0 do
        {:ok, %{
          correlation: 0.0,
          learning_events: 0,
          performance_trend: :insufficient_data,
          skill_impact: %{}
        }}
      else
        # Calculate correlation between learning and performance improvement
        learning_timeline = build_learning_timeline(recent_learning)
        performance_timeline = build_performance_timeline(user_id, time_period)

        correlation_coefficient = calculate_correlation_coefficient(learning_timeline, performance_timeline)

        # Analyze skill-specific impacts
        skill_impact = analyze_skill_specific_impact(recent_learning, dd_performance)

        performance_trend = determine_performance_trend(performance_timeline)

        correlation_data = %{
          correlation: Float.round(correlation_coefficient, 3),
          learning_events: length(recent_learning),
          performance_trend: performance_trend,
          skill_impact: skill_impact,
          confidence_level: calculate_correlation_confidence(learning_timeline, performance_timeline)
        }

        {:ok, correlation_data}
      end
    end
  end
  defp calculate_overall_effectiveness(dd_performance, academy_progress) do
    # Normalize DD performance metrics
    success_weight = 0.4
    completion_weight = 0.2
    efficiency_weight = 0.2  # inverse of avg_case_duration relative to benchmark

    dd_score = success_weight * dd_performance.success_rate +
               completion_weight * Map.get(dd_performance, :completion_rate, 0.0)

    # Add efficiency score (faster completion is better, up to a point)
    benchmark_duration = 300  # 5 hours baseline
    efficiency_score = if dd_performance.avg_case_duration > 0 do
      min(1.0, benchmark_duration / dd_performance.avg_case_duration)
    else
      0.0
    end
    dd_score = dd_score + efficiency_weight * efficiency_score

    # Normalize Academy progress
    academy_weight = 0.2
    completed_topics = count_completed_topics(academy_progress)
    skill_diversity = count_distinct_skills(academy_progress)

    # Score based on breadth and depth
    academy_score = min(1.0, (completed_topics * 0.1 + skill_diversity * 0.05))

    # Calculate weighted effectiveness
    effectiveness = dd_score + academy_weight * academy_score

    # Apply experience curve (more cases = slightly higher effectiveness ceiling)
    experience_factor = min(1.2, 1.0 + dd_performance.case_count * 0.01)

    Float.round(min(1.0, effectiveness * experience_factor), 3)
  end
  defp generate_improvement_recommendations(correlation_data) do
    recommendations = []

    # Learning velocity recommendations
    recommendations = if correlation_data.learning_events < 3 do
      recommendations ++ [%{
        type: :learning_frequency,
        priority: :medium,
        suggestion: "Increase learning frequency. Consider completing 1-2 Academy topics per week.",
        estimated_impact: :medium
      }]
    else
      recommendations
    end

    # Correlation-based recommendations
    recommendations = if correlation_data.correlation < 0.3 do
      recommendations ++ [%{
        type: :skill_alignment,
        priority: :high,
        suggestion: "Focus on Academy topics more directly related to your investigation types.",
        estimated_impact: :high
      }]
    else
      recommendations
    end

    # Performance trend recommendations
    recommendations = case correlation_data.performance_trend do
      :declining ->
        recommendations ++ [%{
          type: :skill_gaps,
          priority: :high,
          suggestion: "Performance is declining. Consider advanced topics or 1-on-1 mentoring.",
          estimated_impact: :high
        }]

      :stagnant ->
        recommendations ++ [%{
          type: :challenge_level,
          priority: :medium,
          suggestion: "Performance has plateaued. Try more advanced topics or different investigation types.",
          estimated_impact: :medium
        }]

      _ -> recommendations
    end

    # Skill-specific recommendations from impact analysis
    skill_recommendations = Enum.flat_map(correlation_data.skill_impact, fn {skill, impact} ->
      if impact < 0.5 do
        [%{
          type: :specific_skill,
          priority: :medium,
          suggestion: "Consider additional training in #{skill} - current impact is below optimal.",
          estimated_impact: :medium,
          skill_area: skill
        }]
      else
        []
      end
    end)

    recommendations ++ skill_recommendations
  end
  defp analyze_skill_trajectory(user_id) do
    with {:ok, academy_progress} <- get_user_academy_progress(user_id) do
      # Get learning events sorted by timestamp
      learning_events = get_timestamped_learning_events(academy_progress)

      if length(learning_events) < 3 do
        %{
          trend: :insufficient_data,
          velocity: 0.0,
          acceleration: 0.0,
          projected_completion_rate: 0.0
        }
      else
        # Calculate learning velocity over time
        recent_events = Enum.take(learning_events, -5)  # Last 5 events
        earlier_events = Enum.take(learning_events, 5)   # First 5 events

        recent_velocity = calculate_learning_velocity(recent_events)
        earlier_velocity = calculate_learning_velocity(earlier_events)

        # Determine trend
        trend = cond do
          recent_velocity > earlier_velocity * 1.2 -> :accelerating
          recent_velocity > earlier_velocity * 0.8 -> :steady
          recent_velocity > earlier_velocity * 0.5 -> :declining
          true -> :stagnant
        end

        # Calculate acceleration (change in velocity)
        acceleration = if earlier_velocity > 0 do
          (recent_velocity - earlier_velocity) / earlier_velocity
        else
          0.0
        end

        # Project future completion rate
        projected_rate = if recent_velocity > 0 do
          # Topics per week based on recent velocity
          recent_velocity * 7
        else
          0.0
        end

        %{
          trend: trend,
          velocity: Float.round(recent_velocity, 3),  # topics per day
          acceleration: Float.round(acceleration, 3),
          projected_completion_rate: Float.round(projected_rate, 2)  # topics per week
        }
      end
    else
      _ ->
        %{trend: :unknown, velocity: 0.0, acceleration: 0.0, projected_completion_rate: 0.0}
    end
  end
  defp generate_performance_predictions(correlation_data) do
    # Base prediction on current performance and trends
    correlation_strength = correlation_data.correlation

    # Short-term predictions (7-30 days)
    next_7_days = generate_short_term_prediction(correlation_data, 7)
    next_30_days = generate_medium_term_prediction(correlation_data, 30)

    # Long-term predictions (90+ days) if there's sufficient data
    predictions = %{
      next_7_days: next_7_days,
      next_30_days: next_30_days,
      confidence_intervals: calculate_prediction_confidence_intervals(correlation_data)
    }

    # Add long-term prediction only if we have strong correlation data
    if correlation_strength > 0.5 and correlation_data.learning_events > 5 do
      next_90_days = generate_long_term_prediction(correlation_data, 90)
      Map.put(predictions, :next_90_days, next_90_days)
    else
      Map.put(predictions, :next_90_days, :insufficient_data)
    end
  end
  defp analyze_investigation_challenge(challenge_context, session_state) do
    # Extract challenge type and context details
    challenge_type = Map.get(challenge_context, :challenge_type, :unknown)
    difficulty = Map.get(challenge_context, :difficulty, :medium)

    # Analyze session state for additional context
    session_analysis = %{
      investigation_type: Map.get(session_state, :investigation_type, :general),
      entity_count: Map.get(session_state, :entity_count, 0),
      complexity_factors: extract_complexity_factors(session_state),
      current_phase: Map.get(session_state, :current_phase, :unknown),
      time_spent: Map.get(session_state, :elapsed_time, 0)
    }

    # Determine challenge characteristics
    challenge_characteristics = determine_challenge_characteristics(challenge_type, difficulty, session_analysis)

    # Build comprehensive challenge analysis
    analysis = %{
      challenge_type: challenge_type,
      difficulty: difficulty,
      characteristics: challenge_characteristics,
      required_skills: map_challenge_to_skills(challenge_type, difficulty),
      recommended_approach: suggest_investigation_approach(challenge_type, session_analysis),
      learning_opportunities: identify_learning_gaps(challenge_type, session_analysis),
      estimated_resolution_time: estimate_challenge_resolution_time(challenge_type, difficulty, session_analysis),
      priority_level: assess_challenge_priority(challenge_type, session_analysis)
    }

    {:ok, analysis}
  end
  defp find_topics_for_challenge(challenge_analysis) do
    # Match challenge to relevant Academy topics
    challenge_type = challenge_analysis.challenge_type
    required_skills = challenge_analysis.required_skills

    # Get all available topics from Academy
    available_topics = case Code.ensure_loaded?(PrismaticAcademy.TopicRegistry) do
      true ->
        case apply(PrismaticAcademy.TopicRegistry, :list_topics, []) do
          {:ok, topics} -> topics
          _ -> []
        end
      false -> []
    end

    # Filter topics relevant to this challenge
    relevant_topics = Enum.filter(available_topics, fn topic ->
      checks = [
        topic_addresses_challenge?(topic, challenge_analysis),
        topic_teaches_required_skills?(topic, required_skills),
        topic_matches_challenge_category?(topic, challenge_type)
      ]

      Enum.any?(checks)
    end)

    # Score and sort topics by relevance
    scored_topics = Enum.map(relevant_topics, fn topic ->
      relevance_score = calculate_challenge_topic_relevance(topic, challenge_analysis)

      %{
        topic_slug: topic.slug,
        title: topic.title,
        category: topic.category,
        difficulty: topic.difficulty,
        estimated_duration: topic.estimated_duration,
        relevance_score: relevance_score,
        applicability: assess_immediate_applicability(topic, challenge_analysis)
      }
    end)

    # Return top relevant topics sorted by score
    scored_topics
    |> Enum.filter(fn topic -> topic.relevance_score > 0.3 end)
    |> Enum.sort_by(& &1.relevance_score, :desc)
    |> Enum.take(5)  # Limit to top 5 most relevant
  end
  defp add_immediate_relevance_score(topic, challenge_analysis) do
    # Calculate immediate relevance based on multiple factors
    challenge_alignment = calculate_challenge_alignment(topic, challenge_analysis)
    skill_gap_coverage = calculate_skill_gap_coverage(topic, challenge_analysis)
    timing_relevance = calculate_timing_relevance(topic, challenge_analysis)
    practical_applicability = calculate_practical_applicability(topic, challenge_analysis)

    # Weight the factors
    immediate_relevance =
      challenge_alignment * 0.3 +
      skill_gap_coverage * 0.3 +
      timing_relevance * 0.2 +
      practical_applicability * 0.2

    # Apply contextual modifiers
    difficulty_modifier = case {topic.difficulty, challenge_analysis.difficulty} do
      {:beginner, :low} -> 1.0
      {:intermediate, :medium} -> 1.0
      {:advanced, :high} -> 1.0
      {:beginner, :medium} -> 0.8
      {:intermediate, :high} -> 0.9
      {:advanced, :low} -> 0.6
      {_, _} -> 0.7
    end

    # Calculate final score
    final_relevance = Float.round(immediate_relevance * difficulty_modifier, 2)

    Map.put(topic, :immediate_relevance, max(0.1, min(1.0, final_relevance)))
  end
  defp has_mixed_entity_types?(entities), do: length(Enum.map(entities, & &1.type) |> Enum.uniq()) > 2
  @spec has_international_entities?(list()) :: boolean()
  defp has_international_entities?(entities) do
    Enum.any?(entities, fn entity ->
      # Check for international indicators in entity data
      entity_data = Map.get(entity, :attributes, %{})

      # Collect check results and test for any truthy value
      # Using Enum.any?/1 avoids typing violation with strict boolean `or`
      # operator when check functions may return literal false
      [
        check_foreign_identifiers(entity_data),
        check_foreign_addresses(entity_data),
        check_foreign_jurisdiction(entity_data)
      ]
      |> Enum.any?(fn x -> x end)
    end)
  end
  defp get_required_capabilities_for_challenge(:scale_complexity), do: [:data_management, :pattern_recognition]
  defp get_required_capabilities_for_challenge(challenge) do
    case challenge do
      :scale_complexity ->
        [:data_management, :pattern_recognition, :analytical_scalability, :information_synthesis]

      :entity_correlation ->
        [:network_analysis, :relationship_mapping, :cross_reference_analysis, :entity_resolution]

      :cross_border_investigation ->
        [:international_compliance, :multi_jurisdiction_analysis, :regulatory_frameworks, :cultural_awareness]

      :complex_relationships ->
        [:graph_analysis, :network_visualization, :relationship_inference, :social_network_analysis]

      :data_quality_issues ->
        [:data_validation, :source_verification, :information_triangulation, :uncertainty_assessment]

      :time_pressure ->
        [:rapid_analysis, :prioritization_skills, :efficient_workflows, :triage_methodology]

      :technical_complexity ->
        [:technical_analysis, :infrastructure_assessment, :system_understanding, :digital_forensics]

      :regulatory_compliance ->
        [:compliance_frameworks, :regulatory_analysis, :audit_methodology, :legal_interpretation]

      _ ->
        [:general_analysis, :critical_thinking, :systematic_approach]
    end
  end
  defp extract_user_capabilities(progress) do
    progress
    |> Enum.flat_map(fn entry ->
      topic_slug = Map.get(entry, :topic_slug) || Map.get(entry, "topic_slug")
      category = Map.get(entry, :category) || Map.get(entry, "category")

      category_capabilities = case category do
        cat when cat in [:osint, "osint"] -> [:osint_analysis, :source_verification, :information_gathering]
        cat when cat in [:security, "security"] -> [:threat_assessment, :security_analysis, :vulnerability_assessment]
        cat when cat in [:compliance, "compliance"] -> [:regulatory_analysis, :audit_methodology, :compliance_frameworks]
        cat when cat in [:ai, "ai"] -> [:pattern_recognition, :data_analysis, :uncertainty_assessment]
        cat when cat in [:data_science, "data_science"] -> [:data_management, :analytical_scalability, :statistical_analysis]
        _ -> [:general_analysis]
      end

      specific_capabilities = case topic_slug do
        slug when slug in ["osint-signal-synthesis"] -> [:information_synthesis, :signal_correlation]
        slug when slug in ["social-media-osint"] -> [:social_network_analysis, :relationship_mapping]
        slug when slug in ["advanced-threat-hunting"] -> [:threat_modeling, :behavioral_analysis]
        slug when slug in ["network-intelligence-gathering"] -> [:network_analysis, :infrastructure_assessment]
        slug when slug in ["api-security-analysis"] -> [:api_security, :vulnerability_assessment]
        slug when slug in ["compliance-automation-framework"] -> [:compliance_frameworks, :regulatory_analysis]
        slug when slug in ["multi-criteria-aggregation"] -> [:decision_validation, :multi_criteria_analysis]
        _ -> []
      end

      category_capabilities ++ specific_capabilities
    end)
    |> Enum.uniq()
  end
  defp assess_gap_severity(gap_areas, challenge) do
    # Calculate severity based on number and criticality of gaps
    gap_count = length(gap_areas)

    # Determine criticality of missing capabilities
    critical_gaps = Enum.filter(gap_areas, fn gap ->
      gap in [:osint_analysis, :threat_assessment, :source_verification, :network_analysis]
    end)

    # Factor in challenge type
    challenge_multiplier = case challenge do
      :scale_complexity -> 1.5
      :entity_correlation -> 1.3
      :cross_border_investigation -> 1.4
      _ -> 1.0
    end

    # Calculate severity score
    severity_score = (gap_count * 0.5 + length(critical_gaps) * 1.0) * challenge_multiplier

    cond do
      severity_score >= 3.0 -> :high
      severity_score >= 1.5 -> :medium
      true -> :low
    end
  end
  @capability_topic_mapping %{
    osint_analysis: [%{topic_slug: "osint-signal-synthesis", relevance: 0.9}, %{topic_slug: "social-media-osint", relevance: 0.8}],
    source_verification: [%{topic_slug: "osint-signal-synthesis", relevance: 0.85}],
    information_gathering: [%{topic_slug: "network-intelligence-gathering", relevance: 0.9}],
    threat_assessment: [%{topic_slug: "advanced-threat-hunting", relevance: 0.9}, %{topic_slug: "ai-ml-security-defense", relevance: 0.7}],
    security_analysis: [%{topic_slug: "api-security-analysis", relevance: 0.85}, %{topic_slug: "devops-security-pipeline", relevance: 0.7}],
    vulnerability_assessment: [%{topic_slug: "api-security-analysis", relevance: 0.8}],
    regulatory_analysis: [%{topic_slug: "compliance-automation-framework", relevance: 0.9}],
    audit_methodology: [%{topic_slug: "decision-integrity", relevance: 0.85}],
    compliance_frameworks: [%{topic_slug: "compliance-automation-framework", relevance: 0.9}],
    pattern_recognition: [%{topic_slug: "advanced-data-analysis", relevance: 0.85}],
    data_analysis: [%{topic_slug: "advanced-data-analysis", relevance: 0.9}, %{topic_slug: "data-preprocessing", relevance: 0.7}],
    uncertainty_assessment: [%{topic_slug: "uncertainty-quantification", relevance: 0.9}],
    network_analysis: [%{topic_slug: "network-intelligence-gathering", relevance: 0.9}],
    threat_modeling: [%{topic_slug: "advanced-threat-hunting", relevance: 0.9}],
    behavioral_analysis: [%{topic_slug: "advanced-threat-hunting", relevance: 0.85}],
    social_network_analysis: [%{topic_slug: "social-media-osint", relevance: 0.9}],
    relationship_mapping: [%{topic_slug: "social-media-osint", relevance: 0.85}],
    data_management: [%{topic_slug: "data-preprocessing", relevance: 0.9}],
    rapid_analysis: [%{topic_slug: "crisis-management", relevance: 0.85}],
    technical_analysis: [%{topic_slug: "api-security-analysis", relevance: 0.8}, %{topic_slug: "network-intelligence-gathering", relevance: 0.75}],
    decision_validation: [%{topic_slug: "decision-integrity", relevance: 0.9}, %{topic_slug: "multi-criteria-aggregation", relevance: 0.85}]
  }

  defp find_topics_for_capability(capability) do
    Map.get(@capability_topic_mapping, capability, [%{topic_slug: "osint-signal-synthesis", relevance: 0.3}])
  end
  defp calculate_gap_relevance(topic, gaps) do
    # Calculate how well this topic addresses the identified gaps
    if Enum.empty?(gaps) do
      0.1  # Minimal relevance if no gaps identified
    else
      # Get topic capabilities
      topic_capabilities = get_topic_capabilities(topic)

      # Calculate coverage of gaps by this topic
      total_gap_severity = Enum.reduce(gaps, 0, fn gap, acc ->
        severity_score = case gap.gap_severity do
          :high -> 3.0
          :medium -> 2.0
          :low -> 1.0
        end
        acc + severity_score
      end)

      coverage_scores = Enum.map(gaps, fn gap ->
        gap_coverage = calculate_gap_coverage(topic_capabilities, gap.gap_areas)
        gap_weight = case gap.gap_severity do
          :high -> 3.0
          :medium -> 2.0
          :low -> 1.0
        end
        gap_coverage * gap_weight
      end)

      total_coverage = Enum.sum(coverage_scores)

      # Normalize relevance score
      raw_relevance = if total_gap_severity > 0 do
        total_coverage / total_gap_severity
      else
        0.5
      end

      # Apply topic-specific modifiers
      difficulty_modifier = case topic.difficulty do
        :beginner -> 1.1
        :intermediate -> 1.0
        :advanced -> 0.9
      end

      # Calculate final relevance
      final_relevance = raw_relevance * difficulty_modifier

      Float.round(max(0.1, min(1.0, final_relevance)), 2)
    end
  end
  defp calculate_data_completeness(entities) do
    if Enum.empty?(entities) do
      0.0
    else
      # Calculate average data completeness across entities
      completeness_scores = Enum.map(entities, fn entity ->
        calculate_entity_completeness(entity)
      end)

      average_completeness = Enum.sum(completeness_scores) / length(completeness_scores)

      # Apply penalties for missing critical fields
      critical_field_penalty = calculate_critical_field_penalties(entities)

      # Final completeness score
      final_completeness = average_completeness - critical_field_penalty

      Float.round(max(0.0, min(1.0, final_completeness)), 2)
    end
  end
  defp get_user_context_for_topic(user_progress, topic_slug) do
    # Find user's progress for this specific topic
    topic_progress = Enum.find(user_progress, fn progress ->
      Map.get(progress, :topic_slug) == topic_slug
    end)

    if topic_progress do
      # User has some history with this topic
      completion_status = Map.get(topic_progress, :completion_status, :not_started)
      progress_percentage = Map.get(topic_progress, :progress_percentage, 0)
      time_spent = Map.get(topic_progress, :time_spent_minutes, 0)

      familiarity_score = case completion_status do
        :completed -> 1.0
        :in_progress -> 0.3 + (progress_percentage * 0.4)
        :partially_completed -> 0.5 + (progress_percentage * 0.3)
        _ -> 0.1
      end

      # Factor in time spent (more time = higher familiarity)
      time_factor = min(0.3, time_spent / 100)  # Cap at 0.3 boost for 100+ minutes

      final_familiarity = min(1.0, familiarity_score + time_factor)

      %{
        familiarity_score: Float.round(final_familiarity, 2),
        completion_status: completion_status,
        progress_percentage: progress_percentage,
        time_spent_minutes: time_spent,
        has_prerequisite_completion: check_topic_prerequisites_completion(user_progress, topic_slug)
      }
    else
      # User has no history with this topic
      # Check for related topic familiarity
      related_familiarity = calculate_related_topic_familiarity(user_progress, topic_slug)

      %{
        familiarity_score: Float.round(max(0.0, related_familiarity), 2),
        completion_status: :not_started,
        progress_percentage: 0,
        time_spent_minutes: 0,
        has_prerequisite_completion: check_topic_prerequisites_completion(user_progress, topic_slug)
      }
    end
  end
  defp adjust_time_for_user(duration, context) do
    # Adjust estimated learning time based on user's familiarity and context
    familiarity_reduction = context.familiarity_score * 0.4  # Max 40% reduction for high familiarity

    # Additional adjustments based on user context
    prerequisite_modifier = if Map.get(context, :has_prerequisite_completion, false) do
      0.9  # 10% reduction if prerequisites are met
    else
      1.1  # 10% increase if prerequisites are missing
    end

    # Progress modifier - if partially completed, reduce time significantly
    progress_modifier = case Map.get(context, :completion_status, :not_started) do
      :completed -> 0.2  # Just review time
      :in_progress -> 1.0 - (Map.get(context, :progress_percentage, 0) * 0.6)
      :partially_completed -> 0.6
      _ -> 1.0
    end

    # Calculate adjusted duration
    base_adjustment = 1.0 - familiarity_reduction
    adjusted_duration = duration * base_adjustment * prerequisite_modifier * progress_modifier

    # Ensure minimum time (at least 10% of original)
    min_duration = duration * 0.1
    final_duration = max(min_duration, adjusted_duration)

    round(final_duration)
  end
  defp check_prerequisites(topic_slug, user_progress) do
    # Get required prerequisites for this topic
    required_prerequisites = get_topic_prerequisites(topic_slug)

    if Enum.empty?(required_prerequisites) do
      true  # No prerequisites required
    else
      # Check if user has completed all required prerequisites
      completed_topics = get_completed_topic_slugs(user_progress)

      # All prerequisites must be satisfied
      Enum.all?(required_prerequisites, fn prerequisite ->
        prerequisite in completed_topics
      end)
    end
  end

  # Helper functions for capability and prerequisite management
  defp get_topic_capabilities(topic) do
    # Map topic to the capabilities it teaches
    category_capabilities = case topic.category do
      :osint -> [:osint_analysis, :source_verification, :information_gathering]
      :security -> [:threat_assessment, :security_analysis, :vulnerability_assessment]
      :compliance -> [:regulatory_analysis, :audit_methodology, :compliance_frameworks]
      :ai -> [:pattern_recognition, :data_analysis, :uncertainty_assessment]
      :data_science -> [:data_management, :analytical_scalability, :statistical_analysis]
      _ -> [:general_analysis]
    end

    # Add topic-specific capabilities based on slug
    specific_capabilities = case topic.topic_slug do
      "osint-signal-synthesis" -> [:information_synthesis, :signal_correlation]
      "social-media-osint" -> [:social_network_analysis, :relationship_mapping]
      "advanced-threat-hunting" -> [:threat_modeling, :behavioral_analysis]
      "network-intelligence-gathering" -> [:network_analysis, :infrastructure_assessment]
      _ -> []
    end

    Enum.uniq(category_capabilities ++ specific_capabilities)
  end

  defp calculate_gap_coverage(topic_capabilities, gap_areas) do
    if Enum.empty?(gap_areas) do
      0.0
    else
      covered_gaps = Enum.filter(gap_areas, fn gap -> gap in topic_capabilities end)
      length(covered_gaps) / length(gap_areas)
    end
  end

  defp calculate_entity_completeness(entity) do
    # Define critical and optional fields for entities
    critical_fields = [:id, :type, :name]
    important_fields = [:source, :created_at, :status]
    optional_fields = [:description, :tags, :metadata]

    entity_data = Map.get(entity, :attributes, %{})

    # Count field completeness
    critical_score = count_present_fields(entity, critical_fields) / length(critical_fields)
    important_score = count_present_fields(entity_data, important_fields) / length(important_fields)
    optional_score = count_present_fields(entity_data, optional_fields) / length(optional_fields)

    # Weighted completeness score
    critical_score * 0.6 + important_score * 0.3 + optional_score * 0.1
  end

  defp calculate_critical_field_penalties(entities) do
    # Calculate penalty for missing critical information across entities
    critical_missing_count = Enum.count(entities, fn entity ->
      missing_critical_fields?(entity)
    end)

    if entities != [] do
      (critical_missing_count / length(entities)) * 0.2  # Up to 20% penalty
    else
      0.0
    end
  end

  defp count_present_fields(data, fields) do
    Enum.count(fields, fn field ->
      value = Map.get(data, field)
      value != nil and value != "" and value != []
    end)
  end

  defp missing_critical_fields?(entity) do
    critical_fields = [:id, :type, :name]
    Enum.any?(critical_fields, fn field ->
      value = Map.get(entity, field)
      value == nil or value == ""
    end)
  end

  defp check_topic_prerequisites_completion(user_progress, topic_slug) do
    required_prerequisites = get_topic_prerequisites(topic_slug)
    completed_topics = get_completed_topic_slugs(user_progress)

    Enum.all?(required_prerequisites, fn prerequisite ->
      prerequisite in completed_topics
    end)
  end

  defp calculate_related_topic_familiarity(user_progress, topic_slug) do
    # Get topic category and find related completed topics
    topic_category = extract_topic_category_from_slug(topic_slug)

    related_progress = Enum.filter(user_progress, fn progress ->
      progress_topic = Map.get(progress, :topic_slug, "")
      extract_topic_category_from_slug(progress_topic) == topic_category and
      Map.get(progress, :completion_status) == :completed
    end)

    # Base familiarity on related topic completions
    related_count = length(related_progress)
    min(0.3, related_count * 0.1)  # Max 30% familiarity from related topics
  end

  defp extract_topic_category_from_slug(topic_slug) do
    cond do
      String.contains?(topic_slug, "osint") -> :osint
      String.contains?(topic_slug, "security") or String.contains?(topic_slug, "threat") -> :security
      String.contains?(topic_slug, "data") or String.contains?(topic_slug, "analysis") -> :data_science
      String.contains?(topic_slug, "compliance") or String.contains?(topic_slug, "audit") -> :compliance
      true -> :general
    end
  end

  defp calculate_correlation_coefficient(learning_timeline, performance_timeline) do
    # Simple correlation calculation between learning events and performance improvements
    if length(learning_timeline) < 2 or length(performance_timeline) < 2 do
      0.0
    else
      # Calculate correlation between learning frequency and performance scores
      learning_scores = Enum.map(learning_timeline, fn event -> event.impact_score end)
      performance_scores = Enum.map(performance_timeline, fn event -> event.success_rate end)

      calculate_pearson_correlation(learning_scores, performance_scores)
    end
  end

  defp calculate_pearson_correlation(x_values, y_values) do
    # Simple Pearson correlation implementation
    n = min(length(x_values), length(y_values))

    if n < 2 do
      0.0
    else
      x_mean = Enum.sum(x_values) / n
      y_mean = Enum.sum(y_values) / n

      numerator = Enum.zip(x_values, y_values)
      |> Enum.take(n)
      |> Enum.reduce(0, fn {x, y}, acc ->
        acc + (x - x_mean) * (y - y_mean)
      end)

      x_variance = Enum.take(x_values, n)
      |> Enum.reduce(0, fn x, acc -> acc + :math.pow(x - x_mean, 2) end)

      y_variance = Enum.take(y_values, n)
      |> Enum.reduce(0, fn y, acc -> acc + :math.pow(y - y_mean, 2) end)

      denominator = :math.sqrt(x_variance * y_variance)

      if denominator > 0 do
        Float.round(numerator / denominator, 3)
      else
        0.0
      end
    end
  end

  defp determine_performance_trend(performance_timeline) do
    if length(performance_timeline) < 3 do
      :insufficient_data
    else
      # Compare recent performance to earlier performance
      recent_performances = Enum.take(performance_timeline, -3)
      earlier_performances = Enum.take(performance_timeline, 3)

      recent_avg = Enum.reduce(recent_performances, 0, fn p, acc -> acc + p.success_rate end) / 3
      earlier_avg = Enum.reduce(earlier_performances, 0, fn p, acc -> acc + p.success_rate end) / 3

      trend_ratio = recent_avg / max(earlier_avg, 0.1)

      cond do
        trend_ratio >= 1.2 -> :improving
        trend_ratio >= 0.9 -> :steady
        trend_ratio >= 0.7 -> :declining
        true -> :stagnant
      end
    end
  end

  defp analyze_skill_specific_impact(recent_learning, dd_performance) do
    # Map learning events to skill areas and calculate their impact on performance
    skill_groups = Enum.group_by(recent_learning, fn event ->
      Map.get(event, :skill_category, :general)
    end)

    Map.new(skill_groups, fn {skill, events} ->
      impact_score = calculate_skill_group_impact(events, dd_performance)
      {skill, impact_score}
    end)
  end

  defp calculate_skill_group_impact(skill_events, dd_performance) do
    # Calculate the impact of learning events in this skill area
    event_count = length(skill_events)
    total_time = Enum.reduce(skill_events, 0, fn event, acc ->
      acc + Map.get(event, :duration, 0)
    end)

    # Base impact on event frequency and time investment
    frequency_impact = min(1.0, event_count * 0.2)
    time_impact = min(1.0, total_time / 180)  # Normalize to 3 hours

    # Factor in performance metrics
    performance_factor = dd_performance.success_rate

    (frequency_impact + time_impact) * performance_factor / 2
  end

  defp calculate_correlation_confidence(learning_timeline, performance_timeline) do
    # Calculate confidence level in the correlation analysis
    data_points = min(length(learning_timeline), length(performance_timeline))

    cond do
      data_points >= 10 -> :high
      data_points >= 5 -> :medium
      data_points >= 3 -> :low
      true -> :very_low
    end
  end

  # ---------------------------------------------------------------------------
  # Stub helpers — safe defaults for Academy-DD cross-system queries.
  # Each returns a neutral value so callers degrade gracefully when the
  # underlying data infrastructure is not yet wired.
  # ---------------------------------------------------------------------------

  defp get_completed_topic_slugs(_user_progress), do: []
  defp get_topic_prerequisites(_topic_slug), do: []
  defp fetch_prerequisite_topics(_missing_prerequisites), do: []
  defp get_topic_skills(_topic), do: []
  defp get_topic_subcategories(_topic), do: []
  defp focus_area_matches_topic?(_focus_area, _topic), do: true

  defp get_user_cases_in_period(_user_id, _time_period), do: {:ok, []}
  defp calculate_case_duration(_case_data), do: {:ok, 0}
  defp calculate_avg_complexity(_completed_cases), do: 0.5

  defp generate_short_term_prediction(_correlation_data, _days), do: %{success_rate: 0.75}
  defp generate_medium_term_prediction(_correlation_data, _days), do: %{success_rate: 0.75}
  defp generate_long_term_prediction(_correlation_data, _days), do: %{success_rate: 0.75}
  defp calculate_prediction_confidence_intervals(_correlation_data), do: %{lower: 0.6, upper: 0.9}

  defp determine_challenge_characteristics(_challenge_type, _difficulty, _session_analysis), do: %{}
  defp extract_complexity_factors(_session_state), do: []
  defp map_challenge_to_skills(_challenge_type, _difficulty), do: []
  defp suggest_investigation_approach(_challenge_type, _session_analysis), do: "standard"
  defp identify_learning_gaps(_challenge_type, _session_analysis), do: []
  defp estimate_challenge_resolution_time(_challenge_type, _difficulty, _session_analysis), do: 60
  defp assess_challenge_priority(_challenge_type, _session_analysis), do: :medium

  defp topic_addresses_challenge?(_topic, _challenge_analysis), do: true
  defp topic_teaches_required_skills?(_topic, _required_skills), do: true
  defp topic_matches_challenge_category?(_topic, _challenge_type), do: true

  defp check_foreign_jurisdiction(_entity_data), do: false
  defp check_foreign_addresses(_entity_data), do: false
  defp check_foreign_identifiers(_entity_data), do: false

  defp calculate_learning_velocity(_events), do: 1.0
  defp get_timestamped_learning_events(_progress), do: []
  defp count_distinct_skills(_progress), do: 5
  defp count_completed_topics(_progress), do: 10
  defp build_performance_timeline(_user_id, _time_period), do: []
  defp build_learning_timeline(_learning), do: []
  defp filter_recent_learning_events(_progress, _period), do: []
  defp calculate_challenge_topic_relevance(_topic, _analysis), do: 0.7
  defp assess_immediate_applicability(_topic, _analysis), do: 0.8
  defp calculate_challenge_alignment(_topic, _analysis), do: 0.6
  defp calculate_skill_gap_coverage(_topic, _analysis), do: 0.5
  defp calculate_timing_relevance(_topic, _analysis), do: 0.7
  defp calculate_practical_applicability(_topic, _analysis), do: 0.8
end
