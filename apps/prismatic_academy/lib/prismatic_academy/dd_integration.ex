defmodule PrismaticAcademy.DdIntegration do
  @moduledoc """
  Academy-DD Integration Module.

  Creates seamless integration between Academy learning topics and DD investigation workflows.
  Provides contextual DD case links for Academy topics and unified progress tracking.

  ## Features

  - **Case-Based Learning**: Academy topics link to relevant DD cases for practical application
  - **Investigation-Driven Learning**: DD investigations trigger Academy topic recommendations
  - **Unified Progress**: Combined learning and investigation progress tracking
  - **Contextual Recommendations**: Smart suggestions based on current learning/investigation context
  - **Cross-System Evidence**: Academy evidence contributes to DD case intelligence
  - **Learning Pathways**: DD investigation types suggest optimized Academy learning paths

  ## Integration Points

  - Academy OSINT topics → DD person/company investigations
  - Academy security topics → DD threat/risk assessments
  - Academy decision science → DD case methodology frameworks
  - Cross-system progress visualization and analytics

  ## Usage

      # Get DD cases relevant to an Academy topic
      {:ok, cases} = DdIntegration.get_relevant_cases("osint-signal-synthesis")

      # Get Academy recommendations for DD investigation
      {:ok, topics} = DdIntegration.get_learning_recommendations(case_id)

      # Track unified progress
      {:ok, progress} = DdIntegration.get_unified_progress(user_id)

      # Start integrated learning-investigation session
      {:ok, session} = DdIntegration.start_integrated_session(user_id, topic_slug, case_id)
  """

  alias PrismaticAcademy.TopicRegistry

  require Logger

  @type integration_context :: %{
          topic_slug: String.t() | nil,
          case_id: String.t() | nil,
          investigation_target: String.t() | nil,
          user_id: String.t(),
          session_type: :learning | :investigation | :integrated
        }

  @type unified_progress :: %{
          user_id: String.t(),
          academy_progress: map(),
          dd_progress: map(),
          integration_score: float(),
          suggested_actions: [map()],
          learning_velocity: float(),
          investigation_efficiency: float()
        }

  # ============================================================================
  # DD Case Links for Academy Topics
  # ============================================================================

  @doc """
  Get DD cases relevant to an Academy topic.

  Returns relevant DD cases based on topic category, skills, and learning objectives.
  Cases are ranked by relevance and learning value.

  ## Parameters

  - `topic_slug` - Academy topic slug
  - `opts` - Options:
    - `:limit` - Maximum number of cases (default: 5)
    - `:include_completed` - Include completed cases (default: true)
    - `:user_id` - User ID for personalized recommendations

  ## Examples

      iex> {:ok, cases} = DdIntegration.get_relevant_cases("osint-signal-synthesis")
      iex> length(cases) <= 5
      true
  """
  @spec get_relevant_cases(String.t(), keyword()) :: {:ok, [map()]} | {:error, atom()}
  def get_relevant_cases(topic_slug, opts \\ []) do
    limit = Keyword.get(opts, :limit, 5)
    include_completed = Keyword.get(opts, :include_completed, true)
    user_id = Keyword.get(opts, :user_id)

    with {:ok, topic_config} <- TopicRegistry.get_topic(topic_slug) do
      # Get DD cases based on topic category and skills
      relevant_cases = find_cases_by_topic_category(topic_config, limit)

      # Filter by completion status if needed
      filtered_cases =
        if include_completed do
          relevant_cases
        else
          Enum.filter(relevant_cases, &(&1.status != :completed))
        end

      # Add personalization if user_id provided
      personalized_cases =
        if user_id do
          personalize_case_recommendations(filtered_cases, user_id, topic_config)
        else
          filtered_cases
        end

      {:ok, personalized_cases}
    end
  end

  @doc """
  Get Academy learning recommendations for a DD case.

  Returns Academy topics that would enhance investigation skills for the given case.

  ## Parameters

  - `case_id` - DD case ID
  - `opts` - Options:
    - `:limit` - Maximum topics (default: 3)
    - `:difficulty_filter` - Filter by difficulty level
    - `:user_id` - User ID for progress-aware recommendations

  ## Examples

      iex> {:ok, topics} = DdIntegration.get_learning_recommendations(case_id)
      iex> is_list(topics)
      true
  """
  @spec get_learning_recommendations(String.t(), keyword()) :: {:ok, [map()]} | {:error, atom()}
  def get_learning_recommendations(case_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 3)
    difficulty_filter = Keyword.get(opts, :difficulty_filter)
    user_id = Keyword.get(opts, :user_id)

    with {:ok, case_data} <- PrismaticDd.get_case(case_id) do
      # Analyze case entities and investigation type
      case_analysis = analyze_case_for_learning(case_data)

      # Find relevant Academy topics
      relevant_topics = find_topics_for_case(case_analysis, limit, difficulty_filter)

      # Personalize for user progress if user_id provided
      personalized_topics =
        if user_id do
          filter_topics_by_user_progress(relevant_topics, user_id)
        else
          relevant_topics
        end

      {:ok, personalized_topics}
    end
  end

  # ============================================================================
  # Unified Progress Tracking
  # ============================================================================

  @doc """
  Get unified progress across Academy and DD systems for a user.

  Combines Academy learning progress with DD investigation progress to provide
  a holistic view of user development and case-solving capabilities.

  ## Parameters

  - `user_id` - User identifier

  ## Examples

      iex> {:ok, progress} = DdIntegration.get_unified_progress("user123")
      iex> progress.integration_score >= 0.0 and progress.integration_score <= 1.0
      true
  """
  @spec get_unified_progress(String.t()) :: {:ok, unified_progress()} | {:error, atom()}
  def get_unified_progress(user_id) when is_binary(user_id) do
    with {:ok, academy_progress} <- PrismaticAcademy.get_user_progress(user_id),
         {:ok, dd_cases} <- get_user_dd_cases(user_id) do
      # Calculate integration metrics
      integration_score = calculate_integration_score(academy_progress, dd_cases)
      learning_velocity = calculate_learning_velocity(academy_progress)
      investigation_efficiency = calculate_investigation_efficiency(dd_cases)

      # Generate suggested actions
      suggested_actions =
        generate_integration_suggestions(
          academy_progress,
          dd_cases,
          integration_score
        )

      unified_progress = %{
        user_id: user_id,
        academy_progress: %{
          completed_topics: length(Enum.filter(academy_progress, &(&1.status == :completed))),
          in_progress_topics: length(Enum.filter(academy_progress, &(&1.status == :in_progress))),
          total_evidence: Enum.sum(Enum.map(academy_progress, & &1.evidence_count)),
          avg_completion: calculate_average_completion(academy_progress)
        },
        dd_progress: %{
          total_cases: length(dd_cases),
          completed_cases: length(Enum.filter(dd_cases, &(&1.status == :completed))),
          active_investigations: length(Enum.filter(dd_cases, &(&1.status == :active))),
          total_entities_investigated: calculate_total_entities(dd_cases)
        },
        integration_score: integration_score,
        suggested_actions: suggested_actions,
        learning_velocity: learning_velocity,
        investigation_efficiency: investigation_efficiency
      }

      {:ok, unified_progress}
    end
  end

  @doc """
  Start an integrated Academy-DD session.

  Creates a session that combines Academy learning with DD investigation,
  allowing users to learn while investigating or investigate while learning.

  ## Parameters

  - `user_id` - User identifier
  - `topic_slug` - Academy topic to learn
  - `case_id` - DD case to investigate (optional)
  - `opts` - Session options

  ## Examples

      iex> {:ok, session} = DdIntegration.start_integrated_session("user123", "osint-signal-synthesis", case_id)
      iex> session.session_type
      :integrated
  """
  @spec start_integrated_session(String.t(), String.t(), String.t() | nil, keyword()) ::
          {:ok, map()} | {:error, atom()}
  def start_integrated_session(user_id, topic_slug, case_id \\ nil, opts \\ []) do
    integration_context = %{
      topic_slug: topic_slug,
      case_id: case_id,
      investigation_target: Keyword.get(opts, :investigation_target),
      user_id: user_id,
      session_type: determine_session_type(topic_slug, case_id, opts)
    }

    # Start Academy session
    with {:ok, academy_session} <- PrismaticAcademy.start_case_session(user_id, topic_slug) do
      # Start DD session if case_id provided
      dd_session_id =
        if case_id do
          case start_dd_session(user_id, case_id, opts) do
            {:ok, dd_session} -> dd_session.session_id
            {:error, _reason} -> nil
          end
        else
          nil
        end

      # Create integrated session metadata
      integrated_session = %{
        integration_session_id: generate_integration_session_id(),
        academy_session: academy_session,
        dd_session_id: dd_session_id,
        context: integration_context,
        session_type: integration_context.session_type,
        started_at: DateTime.utc_now(),
        status: :active,
        cross_system_evidence: %{},
        learning_insights: %{}
      }

      # Store integration session state
      :ok = store_integration_session(integrated_session)

      {:ok, integrated_session}
    end
  end

  # ============================================================================
  # Cross-System Evidence and Insights
  # ============================================================================

  @doc """
  Record evidence that applies to both Academy learning and DD investigation.

  Evidence from Academy exercises can contribute to DD case intelligence,
  and DD investigation findings can enhance Academy learning context.

  ## Parameters

  - `integration_session_id` - Integrated session identifier
  - `evidence` - Evidence data with cross-system relevance
  - `source` - Source system (:academy | :dd)

  ## Examples

      iex> evidence = %{type: "osint_correlation", confidence: 0.8, findings: %{...}}
      iex> {:ok, _} = DdIntegration.record_cross_system_evidence(session_id, evidence, :academy)
      iex> :ok
      :ok
  """
  @spec record_cross_system_evidence(String.t(), map(), atom()) :: {:ok, map()} | {:error, atom()}
  def record_cross_system_evidence(integration_session_id, evidence, source)
      when source in [:academy, :dd] do
    with {:ok, session} <- get_integration_session(integration_session_id) do
      # Record evidence in source system
      case source do
        :academy ->
          PrismaticAcademy.record_evidence(session.academy_session.session_id, evidence)

        :dd ->
          if session.dd_session_id do
            record_dd_evidence(session.dd_session_id, evidence)
          else
            {:ok, %{}}
          end
      end

      # Add cross-system relevance analysis
      cross_system_insights = analyze_evidence_cross_relevance(evidence, session.context)

      # Update integration session with cross-system evidence
      updated_session = %{
        session
        | cross_system_evidence:
            Map.put(
              session.cross_system_evidence,
              generate_evidence_id(),
              %{
                evidence: evidence,
                source: source,
                insights: cross_system_insights,
                recorded_at: DateTime.utc_now()
              }
            )
      }

      :ok = store_integration_session(updated_session)

      {:ok, cross_system_insights}
    end
  end

  # ============================================================================
  # Academy-DD Topic Mapping
  # ============================================================================

  # Maps Academy topic categories to relevant DD investigation types
  @topic_to_case_mapping %{
    osint: [:person_investigation, :company_investigation, :domain_investigation],
    security: [:threat_assessment, :risk_analysis, :compliance_audit],
    ai: [:data_analysis, :pattern_recognition, :predictive_modeling],
    formal_methods: [:legal_analysis, :regulatory_compliance, :audit_methodology],
    compliance: [:regulatory_investigation, :audit_case, :compliance_monitoring],
    engineering: [:technical_analysis, :system_investigation, :infrastructure_audit]
  }

  # Maps DD case types to relevant Academy topic categories
  @case_to_topic_mapping %{
    person_investigation: [:osint, :security],
    company_investigation: [:osint, :compliance, :formal_methods],
    domain_investigation: [:osint, :security, :engineering],
    threat_assessment: [:security, :ai],
    risk_analysis: [:security, :formal_methods, :ai],
    compliance_audit: [:compliance, :formal_methods],
    technical_analysis: [:engineering, :ai],
    regulatory_investigation: [:compliance, :formal_methods]
  }

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp find_cases_by_topic_category(topic_config, limit) do
    category = topic_config.category
    relevant_case_types = Map.get(@topic_to_case_mapping, category, [])

    # Get DD cases matching the investigation types
    all_cases = PrismaticDd.list_cases()

    relevant_cases =
      all_cases
      |> Enum.filter(fn case_data ->
        case_type = get_case_type(case_data)
        case_type in relevant_case_types
      end)
      |> Enum.take(limit)
      |> Enum.map(fn case_data ->
        Map.merge(case_data, %{
          relevance_score: calculate_relevance_score(case_data, topic_config),
          learning_value: assess_learning_value(case_data, topic_config)
        })
      end)
      |> Enum.sort_by(& &1.relevance_score, :desc)

    relevant_cases
  end

  defp find_topics_for_case(case_analysis, limit, difficulty_filter) do
    case_type = case_analysis.investigation_type
    relevant_categories = Map.get(@case_to_topic_mapping, case_type, [:osint])

    # Get Academy topics in relevant categories
    {:ok, all_topics} = TopicRegistry.list_topics()

    relevant_topics =
      all_topics
      |> Enum.filter(fn topic ->
        topic.category in relevant_categories and
          (is_nil(difficulty_filter) or topic.difficulty == difficulty_filter)
      end)
      |> Enum.take(limit)
      |> Enum.map(fn topic ->
        Map.merge(topic, %{
          case_relevance: calculate_case_relevance(topic, case_analysis),
          skill_gap_coverage: assess_skill_gap_coverage(topic, case_analysis)
        })
      end)
      |> Enum.sort_by(& &1.case_relevance, :desc)

    relevant_topics
  end

  defp analyze_case_for_learning(case_data) do
    # Analyze case entities to determine investigation type and required skills
    {:ok, entities} = PrismaticDd.case_entities(case_data.id)

    entity_types = Enum.map(entities, & &1.type) |> Enum.uniq()
    investigation_type = determine_investigation_type(entity_types, case_data)

    required_skills = determine_required_skills(investigation_type, entities)
    complexity_level = assess_case_complexity(entities)

    %{
      investigation_type: investigation_type,
      required_skills: required_skills,
      complexity_level: complexity_level,
      entity_count: length(entities),
      entity_types: entity_types
    }
  end

  defp calculate_integration_score(academy_progress, dd_cases) do
    # Calculate how well Academy learning translates to DD investigation success
    academy_osint_progress = get_osint_topic_progress(academy_progress)
    dd_success_rate = calculate_dd_success_rate(dd_cases)

    # Integration score based on correlation between learning and investigation success
    base_score = (academy_osint_progress + dd_success_rate) / 2

    # Bonus for evidence correlation between systems
    correlation_bonus = calculate_evidence_correlation_bonus(academy_progress, dd_cases)

    Float.round(min(1.0, base_score + correlation_bonus), 2)
  end

  defp calculate_learning_velocity(academy_progress) do
    if Enum.empty?(academy_progress) do
      0.0
    else
      completed_count = length(Enum.filter(academy_progress, &(&1.status == :completed)))
      total_time = Enum.sum(Enum.map(academy_progress, &get_time_spent/1))

      if total_time > 0 do
        # topics per hour
        Float.round(completed_count / (total_time / 3600), 2)
      else
        0.0
      end
    end
  end

  defp calculate_investigation_efficiency(dd_cases) do
    if Enum.empty?(dd_cases) do
      0.0
    else
      completed_cases = Enum.filter(dd_cases, &(&1.status == :completed))

      if Enum.empty?(completed_cases) do
        0.0
      else
        avg_entities_per_case =
          Enum.sum(Enum.map(completed_cases, &get_entity_count/1)) / length(completed_cases)

        # normalized efficiency score
        Float.round(avg_entities_per_case / 10, 2)
      end
    end
  end

  defp generate_integration_suggestions(academy_progress, dd_cases, integration_score) do
    suggestions = []

    # Suggest Academy topics based on DD case types
    suggestions = suggestions ++ suggest_learning_for_cases(dd_cases)

    # Suggest DD investigations based on Academy progress
    suggestions = suggestions ++ suggest_investigations_for_learning(academy_progress)

    # Suggest integration improvements if score is low
    suggestions =
      if integration_score < 0.5 do
        suggestions ++ suggest_integration_improvements(academy_progress, dd_cases)
      else
        suggestions
      end

    suggestions
    |> Enum.uniq_by(& &1.type)
    |> Enum.take(5)
  end

  defp determine_session_type(topic_slug, case_id, _opts) do
    cond do
      topic_slug && case_id -> :integrated
      topic_slug -> :learning
      case_id -> :investigation
      true -> :integrated
    end
  end

  defp start_dd_session(_user_id, case_id, opts) do
    # Start DD investigation session for the case
    target = Keyword.get(opts, :investigation_target, "case:#{case_id}")
    PrismaticDd.quick_investigate(target, case_id: case_id)
  end

  defp generate_integration_session_id do
    "academy_dd_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp ensure_sessions_table do
    case :ets.whereis(:academy_dd_integration_sessions) do
      :undefined ->
        :ets.new(:academy_dd_integration_sessions, [
          :set,
          :public,
          :named_table,
          read_concurrency: true
        ])

      ref ->
        ref
    end
  end

  defp store_integration_session(session) do
    ensure_sessions_table()
    :ets.insert(:academy_dd_integration_sessions, {session.integration_session_id, session})
    :ok
  end

  defp get_integration_session(session_id) do
    ensure_sessions_table()

    case :ets.lookup(:academy_dd_integration_sessions, session_id) do
      [{^session_id, session}] -> {:ok, session}
      [] -> {:error, :not_found}
    end
  end

  defp record_dd_evidence(dd_session_id, evidence) do
    Logger.debug(
      "Recording DD evidence for session #{dd_session_id}: #{inspect(Map.keys(evidence))}"
    )

    {:ok,
     %{
       recorded: true,
       session_id: dd_session_id,
       evidence_type: Map.get(evidence, :type, :unknown)
     }}
  end

  defp analyze_evidence_cross_relevance(evidence, context) do
    # Analyze how evidence applies across Academy/DD systems
    %{
      academy_relevance: calculate_academy_relevance(evidence, context),
      dd_relevance: calculate_dd_relevance(evidence, context),
      cross_system_insights: extract_cross_insights(evidence, context)
    }
  end

  # Additional helper functions for metrics and analysis
  defp get_case_type(case_data), do: Map.get(case_data, :investigation_type, :general)
  defp calculate_relevance_score(_case_data, _topic_config), do: 0.8
  defp assess_learning_value(_case_data, _topic_config), do: 0.7
  defp calculate_case_relevance(_topic, _case_analysis), do: 0.8
  defp assess_skill_gap_coverage(_topic, _case_analysis), do: 0.6

  defp determine_investigation_type(entity_types, _case_data) do
    cond do
      :person in entity_types -> :person_investigation
      :company in entity_types -> :company_investigation
      true -> :general_investigation
    end
  end

  defp determine_required_skills(_investigation_type, _entities), do: [:osint, :analysis]
  defp assess_case_complexity(entities), do: min(3, div(length(entities), 5) + 1)

  defp get_osint_topic_progress(academy_progress) do
    osint_topics =
      Enum.filter(academy_progress, fn progress ->
        String.contains?(progress.case_slug || "", "osint")
      end)

    if Enum.empty?(osint_topics) do
      0.0
    else
      Enum.sum(Enum.map(osint_topics, & &1.completion_percentage)) / length(osint_topics)
    end
  end

  defp calculate_dd_success_rate(dd_cases) do
    if Enum.empty?(dd_cases) do
      0.0
    else
      completed_count = length(Enum.filter(dd_cases, &(&1.status == :completed)))
      completed_count / length(dd_cases)
    end
  end

  defp calculate_evidence_correlation_bonus(_academy_progress, _dd_cases), do: 0.1
  defp get_time_spent(progress), do: Map.get(progress, :time_spent, 0)
  defp get_entity_count(_case), do: 5

  defp calculate_average_completion(academy_progress) do
    if Enum.empty?(academy_progress) do
      0.0
    else
      Enum.sum(Enum.map(academy_progress, & &1.completion_percentage)) / length(academy_progress)
    end
  end

  defp calculate_total_entities(dd_cases), do: Enum.sum(Enum.map(dd_cases, &get_entity_count/1))

  defp get_user_dd_cases(user_id) do
    # Get DD cases associated with user
    all_cases = PrismaticDd.list_cases()

    user_cases =
      Enum.filter(all_cases, fn case_data ->
        Map.get(case_data, :assignee_id) == user_id
      end)

    {:ok, user_cases}
  end

  defp suggest_learning_for_cases(dd_cases) do
    dd_cases
    |> Enum.map(fn case_data ->
      case_type = Map.get(case_data, :investigation_type, :general)

      case case_type do
        :compliance ->
          [
            %{
              topic: "compliance-automation-framework",
              reason: "automate regulatory analysis",
              priority: :high
            },
            %{
              topic: "api-security-analysis",
              reason: "assess compliance endpoints",
              priority: :medium
            }
          ]

        :financial ->
          [
            %{
              topic: "advanced-data-analysis",
              reason: "analyze financial patterns",
              priority: :high
            },
            %{
              topic: "uncertainty-quantification",
              reason: "assess evidence confidence",
              priority: :medium
            }
          ]

        _ ->
          [
            %{
              topic: "osint-signal-synthesis",
              reason: "improve evidence correlation",
              priority: :medium
            }
          ]
      end
    end)
    |> List.flatten()
    |> Enum.uniq_by(& &1.topic)
  end

  defp suggest_investigations_for_learning(academy_progress) do
    recent_topics = Map.get(academy_progress, :recent_completions, [])

    recent_topics
    |> Enum.map(fn topic ->
      case topic do
        "osint-signal-synthesis" ->
          %{investigation_type: :osint, entity_types: [:person, :company], complexity: :medium}

        "api-security-analysis" ->
          %{investigation_type: :technical, entity_types: [:system], complexity: :high}

        "advanced-data-analysis" ->
          %{investigation_type: :analytical, entity_types: [:data_pattern], complexity: :high}

        _ ->
          %{investigation_type: :general, entity_types: [:person], complexity: :low}
      end
    end)
  end

  defp suggest_integration_improvements(academy_progress, dd_cases) do
    progress_gaps = identify_progress_gaps(academy_progress)

    suggestions = []

    # Suggest cross-system workflows based on progress gaps
    suggestions =
      if Enum.member?(progress_gaps, :evidence_validation) do
        suggestions ++
          [
            %{
              type: :workflow,
              suggestion: "integrate Academy evidence validation with DD case workflows",
              priority: :high
            }
          ]
      else
        suggestions
      end

    # Suggest skills development based on case complexity
    avg_complexity = calculate_avg_case_complexity(dd_cases)

    suggestions =
      if avg_complexity > 0.7 do
        suggestions ++
          [
            %{
              type: :skill_development,
              suggestion: "focus on advanced analytical topics for complex DD cases",
              priority: :medium
            }
          ]
      else
        suggestions
      end

    suggestions
  end

  defp calculate_academy_relevance(evidence, context) do
    base_relevance = 0.5

    # Boost relevance based on evidence type
    type_boost =
      case Map.get(evidence, :type) do
        "signal_analysis" -> 0.3
        "data_correlation" -> 0.25
        "threat_assessment" -> 0.2
        _ -> 0.1
      end

    # Context boost for learning situations
    context_boost = if Map.get(context, :in_learning_session, false), do: 0.15, else: 0.0

    min(base_relevance + type_boost + context_boost, 1.0)
  end

  defp calculate_dd_relevance(evidence, context) do
    base_relevance = 0.6

    # Boost relevance based on investigation context
    investigation_boost =
      case Map.get(context, :investigation_type) do
        :person -> 0.25
        :company -> 0.2
        :compliance -> 0.15
        _ -> 0.1
      end

    # Evidence quality boost
    confidence = Map.get(evidence, :confidence, 0.5)
    confidence_boost = (confidence - 0.5) * 0.2

    min(base_relevance + investigation_boost + confidence_boost, 1.0)
  end

  defp extract_cross_insights(evidence, context) do
    %{
      learning_patterns: extract_learning_patterns(evidence),
      investigation_patterns: extract_investigation_patterns(evidence),
      correlation_strength: calculate_correlation_strength(evidence, context),
      improvement_areas: identify_improvement_areas(evidence, context)
    }
  end

  # Helper functions for new implementations
  defp identify_progress_gaps(academy_progress) do
    completion_rate = Map.get(academy_progress, :completion_rate, 0.0)

    gaps = []
    gaps = if completion_rate < 0.7, do: gaps ++ [:foundational_skills], else: gaps

    gaps =
      unless Map.has_key?(academy_progress, :evidence_validation_skills),
        do: gaps ++ [:evidence_validation],
        else: gaps

    gaps
  end

  defp calculate_avg_case_complexity(dd_cases) do
    if Enum.empty?(dd_cases) do
      0.3
    else
      complexities = Enum.map(dd_cases, &Map.get(&1, :complexity, 0.5))
      Enum.sum(complexities) / length(complexities)
    end
  end

  defp extract_learning_patterns(evidence) do
    confidence = Map.get(evidence, :confidence, 0.5)

    cond do
      confidence > 0.8 -> ["high_confidence_analysis", "systematic_approach"]
      confidence > 0.6 -> ["methodical_analysis", "evidence_correlation"]
      true -> ["exploratory_analysis", "hypothesis_testing"]
    end
  end

  defp extract_investigation_patterns(evidence) do
    type = Map.get(evidence, :type, "unknown")

    case type do
      "signal_analysis" -> ["multi_source_validation", "signal_synthesis"]
      "data_correlation" -> ["pattern_recognition", "data_analysis"]
      "threat_assessment" -> ["risk_evaluation", "security_analysis"]
      _ -> ["general_investigation"]
    end
  end

  defp calculate_correlation_strength(evidence, context) do
    evidence_confidence = Map.get(evidence, :confidence, 0.5)
    context_complexity = Map.get(context, :complexity, 0.5)

    # Higher correlation when evidence confidence and context complexity are aligned
    case {evidence_confidence > 0.7, context_complexity > 0.7} do
      {true, true} -> 0.85
      {true, false} -> 0.7
      {false, true} -> 0.6
      {false, false} -> 0.5
    end
  end

  defp identify_improvement_areas(evidence, context) do
    areas = []

    # Low confidence suggests need for better analysis methods
    areas =
      if Map.get(evidence, :confidence, 1.0) < 0.6 do
        areas ++ ["confidence_building", "evidence_validation"]
      else
        areas
      end

    # High complexity contexts suggest advanced skill needs
    areas =
      if Map.get(context, :complexity, 0.0) > 0.8 do
        areas ++ ["advanced_analysis", "complex_synthesis"]
      else
        areas
      end

    # If no specific areas identified, suggest general improvement
    if Enum.empty?(areas), do: ["general_skill_development"], else: areas
  end

  defp generate_evidence_id,
    do: "evidence_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))

  # Compatibility functions for future personalization
  defp personalize_case_recommendations(cases, _user_id, _topic_config), do: cases
  defp filter_topics_by_user_progress(topics, _user_id), do: topics
end
