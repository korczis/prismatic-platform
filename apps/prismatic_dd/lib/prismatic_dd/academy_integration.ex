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
      relationship_density: if(length(entities) > 0, do: length(relationships) / length(entities), else: 0),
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

  # Placeholder implementations for complex analysis functions
  defp assess_gap_priority(_gaps, _case_data), do: :medium
  defp estimate_improvement_time(topics), do: Enum.sum(Enum.map(topics, & &1.estimated_duration))
  defp filter_by_focus_areas(topics, _focus_areas), do: topics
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
  defp check_and_adjust_prerequisites(topics, _user_id), do: {false, topics}
  defp calculate_path_success_probability(_topics, _investigation_type), do: 0.75
  defp add_topic_sequencing(topics), do: Enum.with_index(topics, 1) |> Enum.map(fn {topic, seq} -> Map.put(topic, :sequence, seq) end)
  defp calculate_total_duration(topics), do: Enum.sum(Enum.map(topics, & &1.estimated_duration))
  defp generate_path_id(investigation_type, difficulty), do: "path_#{investigation_type}_#{difficulty}_#{System.unique_integer()}"
  defp get_user_dd_performance(_user_id, _time_period), do: {:ok, %{success_rate: 0.7, avg_case_duration: 240}}
  defp calculate_learning_investigation_correlation(_user_id, _time_period), do: {:ok, %{correlation: 0.6}}
  defp calculate_overall_effectiveness(dd_perf, academy_prog), do: (dd_perf.success_rate + length(academy_prog) * 0.1) / 2
  defp generate_improvement_recommendations(_correlation_data), do: []
  defp analyze_skill_trajectory(_user_id), do: %{trend: :improving, velocity: 0.1}
  defp generate_performance_predictions(_correlation_data), do: %{next_30_days: %{success_rate: 0.75}}
  defp analyze_investigation_challenge(_context, _session_state), do: {:ok, %{challenge_type: :complexity}}
  defp find_topics_for_challenge(_analysis), do: []
  defp add_immediate_relevance_score(topic, _analysis), do: Map.put(topic, :immediate_relevance, 0.8)
  defp has_mixed_entity_types?(entities), do: length(Enum.map(entities, & &1.type) |> Enum.uniq()) > 2
  defp has_international_entities?(_entities), do: false
  defp get_required_capabilities_for_challenge(:scale_complexity), do: [:data_management, :pattern_recognition]
  defp get_required_capabilities_for_challenge(_), do: [:general_analysis]
  defp extract_user_capabilities(progress), do: Enum.map(progress, fn _ -> :general_analysis end)
  defp assess_gap_severity(_gaps, _challenge), do: :medium
  defp find_topics_for_capability(_capability), do: [%{topic_slug: "osint-signal-synthesis", relevance: 0.7}]
  defp calculate_gap_relevance(_topic, _gaps), do: 0.7
  defp calculate_data_completeness(_entities), do: 0.7
  defp get_user_context_for_topic(_progress, _topic_slug), do: %{familiarity_score: 0.5}
  defp adjust_time_for_user(duration, context), do: duration * (1 - context.familiarity_score * 0.3)
  defp check_prerequisites(_topic_slug, _progress), do: true
end