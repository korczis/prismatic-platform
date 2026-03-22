# TACH:PROPERTY_OK - Facade module with delegated logic, not a pure function
# KNOW:ACADEMY_OK - This IS the Academy module itself
defmodule PrismaticAcademy do
  @moduledoc """
  Prismatic Academy - Interactive Learning Platform

  Academy provides an interactive learning environment that demonstrates
  platform capabilities through real-world cases. It integrates with
  Prismatic Labs for execution, provides evidence-based learning, and
  tracks user progress through complex decision-making scenarios.

  ## Core Principles

  - **API-First**: All operations through Prismatic API auto-discovery
  - **Dogfood Compliant**: Uses same APIs, evidence packs, quality standards
  - **Evidence-Based**: Every claim backed by verifiable evidence
  - **Interactive**: Live execution through Labs integration
  - **Progressive**: Builds complexity through connected cases

  ## Architecture

  Academy operates as a 4-layer system:
  1. **Academy Hub** - Progress tracking and navigation
  2. **Interactive Cases** - Narrative + execution + evidence visualization
  3. **API Layer** - Prismatic API integration for all operations
  4. **Execution Layer** - Labs sessions + evidence generation

  ## Auto-Discovery Support

  This module is designed for Prismatic API auto-discovery. All public
  functions with `@spec` annotations will automatically appear as REST
  endpoints at `/api/v1/prismatic_academy/:function_name`.
  """

  alias PrismaticAcademy.{Badges, Case, Progress, Session}
  alias PrismaticAcademy.Exercises.{Catalog, Exercise}

  @type case_summary :: %{
          slug: String.t(),
          title: String.t(),
          description: String.t(),
          difficulty: :beginner | :intermediate | :advanced,
          estimated_duration: pos_integer(),
          lab_type: String.t(),
          tags: [String.t()]
        }

  @type progress_summary :: %{
          user_id: String.t(),
          case_slug: String.t(),
          status: :not_started | :in_progress | :completed | :failed,
          completion_percentage: float(),
          last_activity_at: DateTime.t(),
          evidence_count: non_neg_integer()
        }

  @type session_info :: %{
          session_id: String.t(),
          labs_session_id: String.t(),
          case_slug: String.t(),
          user_id: String.t(),
          started_at: DateTime.t(),
          status: :active | :paused | :completed | :failed
        }

  # Academy Case Management

  @doc """
  List all available Academy cases with metadata.

  Returns a list of case summaries including difficulty, duration,
  and learning objectives. Cases are ordered by recommended learning path.

  ## Examples

      iex> {:ok, cases} = PrismaticAcademy.list_cases()
      iex> is_list(cases)
      true
  """
  @spec list_cases() :: {:ok, [case_summary()]} | {:error, atom()}
  def list_cases do
    Case.list_all()
  end

  @doc """
  List Academy cases with advanced filtering, sorting, and pagination.

  Uses the high-performance TopicRegistry for sub-millisecond response times.

  ## Parameters

  - `filters` - Map with filter criteria:
    - `:search` - Search query string (searches title, description, tags)
    - `:category` - Filter by category (osint/security/engineering/ai/compliance/formal_methods)
    - `:difficulty` - Filter by difficulty level (beginner/intermediate/advanced)
    - `:duration_range` - Filter by duration range (short/medium/long)
  - `pagination_opts` - Map with pagination options:
    - `:page` - Page number (default: 1)
    - `:per_page` - Items per page (default: 20)
    - `:sort_by` - Sort field (title/difficulty/duration/category)
    - `:sort_order` - Sort direction (asc/desc)

  ## Examples

      iex> {:ok, result} = PrismaticAcademy.list_cases_filtered(
      ...>   %{difficulty: :intermediate, category: :osint},
      ...>   %{page: 1, per_page: 10, sort_by: :duration}
      ...> )
      iex> length(result.topics) <= 10
      true
  """
  @spec list_cases_filtered(map(), map()) :: {:ok, map()} | {:error, atom()}
  def list_cases_filtered(filters \\ %{}, pagination_opts \\ %{}) do
    # Convert to TopicRegistry format and delegate
    PrismaticAcademy.TopicRegistry.filter_topics(filters, pagination_opts)
  end

  @doc """
  Search Academy topics by query string.

  Uses high-performance ETS-based search index for fast results.

  ## Parameters

  - `query` - Search query string

  ## Examples

      iex> {:ok, topics} = PrismaticAcademy.search_cases("osint")
      iex> length(topics) >= 1
      true
  """
  @spec search_cases(String.t()) :: {:ok, [map()]} | {:error, atom()}
  def search_cases(query) when is_binary(query) do
    PrismaticAcademy.TopicRegistry.search_topics(query)
  end

  @doc """
  Get available filter options for Academy topics.

  Returns available categories, difficulties, and duration ranges
  from the ETS-based topic registry.

  ## Examples

      iex> {:ok, filters} = PrismaticAcademy.get_filter_options()
      iex> is_list(filters.categories)
      true
  """
  @spec get_filter_options() :: {:ok, map()} | {:error, atom()}
  def get_filter_options do
    PrismaticAcademy.TopicRegistry.get_filter_options()
  end

  @doc """
  Get Academy topic statistics for dashboard display.

  Returns real-time statistics from the topic registry including
  category distribution, difficulty breakdown, and other metrics.

  ## Examples

      iex> {:ok, stats} = PrismaticAcademy.get_case_stats()
      iex> is_integer(stats.total_topics)
      true
  """
  @spec get_case_stats() :: {:ok, map()} | {:error, atom()}
  def get_case_stats do
    PrismaticAcademy.TopicRegistry.get_statistics()
  end

  @doc """
  Get interconnected content for a specific topic.

  Returns related labs, glossary terms, and other topics that are
  connected to the specified topic.

  ## Parameters

  - `topic_slug` - Slug of the topic to get interconnections for

  ## Examples

      iex> {:ok, connections} = PrismaticAcademy.get_interconnections("osint-signal-synthesis")
      iex> is_list(connections)
      true
  """
  @spec get_interconnections(String.t()) :: {:ok, [map()]} | {:error, atom()}
  def get_interconnections(topic_slug) when is_binary(topic_slug) do
    PrismaticAcademy.TopicRegistry.get_interconnections(topic_slug)
  end

  @doc """
  Get related topics based on interconnections.

  Returns topics that share labs, glossary terms, or other connections
  with the specified topic.

  ## Parameters

  - `topic_slug` - Slug of the topic to find related topics for
  - `limit` - Maximum number of related topics to return (default: 5)

  ## Examples

      iex> {:ok, related} = PrismaticAcademy.get_related_topics("osint-signal-synthesis", 3)
      iex> length(related) <= 3
      true
  """
  @spec get_related_topics(String.t(), pos_integer()) :: {:ok, [map()]} | {:error, atom()}
  def get_related_topics(topic_slug, limit \\ 5) when is_binary(topic_slug) do
    PrismaticAcademy.TopicRegistry.get_related_topics(topic_slug, limit)
  end

  @doc """
  Get detailed information about a specific case.

  Returns case metadata, learning objectives, prerequisites,
  and execution requirements.

  ## Parameters

  - `case_slug` - Unique case identifier (e.g., "osint-signal-synthesis")

  ## Examples

      iex> {:ok, case_data} = PrismaticAcademy.get_case("osint-signal-synthesis")
      iex> case_data.slug
      "osint-signal-synthesis"
  """
  @spec get_case(String.t()) :: {:ok, map()} | {:error, :not_found | atom()}
  def get_case(case_slug) when is_binary(case_slug) do
    case Case.get_by_slug(case_slug) do
      {:ok, _} = result ->
        result

      {:error, :not_found} ->
        # Fall back to TopicRegistry for dynamically registered topics
        case PrismaticAcademy.TopicRegistry.get_topic(case_slug) do
          {:ok, {module, config}} ->
            # Build a case_config from the topic module's callbacks
            case_data =
              config
              |> Map.put(:narrative, get_topic_narrative(module))
              |> Map.put(:learning_objectives, config[:learning_objectives] || [])
              |> Map.put(:prerequisites, config[:prerequisites] || [])
              |> Map.put(:evidence_types, config[:evidence_types] || [])
              |> Map.put(:success_criteria, config[:success_criteria] || %{})
              |> Map.put_new(:tags, [])

            {:ok, case_data}

          {:error, _} ->
            {:error, :not_found}
        end
    end
  end

  @spec get_topic_narrative(module()) :: String.t()
  defp get_topic_narrative(module) do
    if function_exported?(module, :get_content, 0) do
      content = module.get_content()
      Map.get(content, :narrative, Map.get(content, :overview, ""))
    else
      ""
    end
  end

  # User Progress Management

  @doc """
  Get user's progress across all Academy cases.

  Returns progress summary including completion status, evidence collected,
  and time spent on each case.

  ## Parameters

  - `user_id` - User identifier

  ## Examples

      iex> {:ok, progress} = PrismaticAcademy.get_user_progress("user123")
      iex> is_list(progress)
      true
  """
  @spec get_user_progress(String.t()) :: {:ok, [progress_summary()]} | {:error, atom()}
  def get_user_progress(user_id) when is_binary(user_id) do
    Progress.get_user_summary(user_id)
  end

  @doc """
  Get user's progress for a specific case.

  Returns detailed progress including evidence collected, confidence evolution,
  and decision points reached.

  ## Parameters

  - `user_id` - User identifier
  - `case_slug` - Case identifier

  ## Examples

      iex> {:ok, progress} = PrismaticAcademy.get_case_progress("user123", "osint-signal-synthesis")
      iex> is_map(progress)
      true
  """
  @spec get_case_progress(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found | atom()}
  def get_case_progress(user_id, case_slug)
      when is_binary(user_id) and is_binary(case_slug) do
    Progress.get_case_detail(user_id, case_slug)
  end

  # Session Management

  @doc """
  Start a new Academy case session.

  Creates a Labs execution session and initializes progress tracking.
  Returns session information for use in interactive components.

  ## Parameters

  - `user_id` - User identifier
  - `case_slug` - Case to execute

  ## Examples

      iex> {:ok, session} = PrismaticAcademy.start_case_session("user123", "osint-signal-synthesis")
      iex> is_binary(session.session_id)
      true
  """
  @spec start_case_session(String.t(), String.t()) :: {:ok, session_info()} | {:error, atom()}
  def start_case_session(user_id, case_slug)
      when is_binary(user_id) and is_binary(case_slug) do
    Session.create(user_id, case_slug)
  end

  @doc """
  Get active session information.

  Returns current session state, Labs session details, and execution context.

  ## Parameters

  - `session_id` - Academy session identifier

  ## Examples

      iex> PrismaticAcademy.get_session("nonexistent")
      {:error, :not_found}
  """
  @spec get_session(String.t()) :: {:ok, session_info()} | {:error, :not_found | atom()}
  def get_session(session_id) when is_binary(session_id) do
    Session.get(session_id)
  end

  @doc """
  Update case progress with evidence data.

  Records evidence collected during case execution, updates confidence
  scores, and triggers progress notifications.

  ## Parameters

  - `session_id` - Academy session identifier
  - `evidence_data` - Evidence pack from Labs execution

  ## Examples

      iex> evidence = %{type: "osint_correlation", confidence: 0.8}
      iex> PrismaticAcademy.record_evidence("nonexistent", evidence)
      {:error, :not_found}
  """
  @spec record_evidence(String.t(), map()) :: {:ok, map()} | {:error, atom()}
  def record_evidence(session_id, evidence_data)
      when is_binary(session_id) and is_map(evidence_data) do
    Session.record_evidence(session_id, evidence_data)
  end

  @doc """
  Complete a case session.

  Finalizes session, calculates completion metrics, and updates user progress.
  Triggers certification and recommendation generation.

  ## Parameters

  - `session_id` - Academy session identifier
  - `completion_data` - Final assessment and metrics

  ## Examples

      iex> completion = %{final_confidence: 0.85, decisions_made: 12, time_spent: 3600}
      iex> PrismaticAcademy.complete_session("nonexistent", completion)
      {:error, :not_found}
  """
  @spec complete_session(String.t(), map()) :: {:ok, map()} | {:error, atom()}
  def complete_session(session_id, completion_data)
      when is_binary(session_id) and is_map(completion_data) do
    Session.complete(session_id, completion_data)
  end

  # Academy Analytics and Recommendations

  @doc """
  Get Academy-wide analytics and metrics.

  Returns platform usage, case completion rates, and learning effectiveness
  metrics for administrative oversight.

  ## Examples

      iex> {:ok, analytics} = PrismaticAcademy.get_analytics()
      iex> is_map(analytics)
      true
  """
  @spec get_analytics() :: {:ok, map()} | {:error, atom()}
  def get_analytics do
    Progress.get_platform_analytics()
  end

  @doc """
  Get personalized case recommendations for a user.

  Analyzes user progress and suggests next cases based on skill development
  path and knowledge gaps.

  ## Parameters

  - `user_id` - User identifier

  ## Examples

      iex> {:ok, recs} = PrismaticAcademy.get_recommendations("user123")
      iex> is_list(recs)
      true
  """
  @spec get_recommendations(String.t()) :: {:ok, [map()]} | {:error, atom()}
  def get_recommendations(user_id) when is_binary(user_id) do
    Progress.get_user_recommendations(user_id)
  end

  # System Health and Diagnostics

  @doc """
  Get Academy system health status.

  Returns operational metrics, session health, and integration status
  with Labs and other platform components.

  ## Examples

      iex> {:ok, health} = PrismaticAcademy.health_check()
      iex> is_atom(health.status)
      true
  """
  @spec health_check() :: {:ok, map()} | {:error, atom()}
  def health_check do
    Session.system_health()
  end

  # Exercise Management

  @doc """
  List all exercises for a given Academy case.

  Returns exercises sorted by their order field for sequential completion.

  ## Parameters

  - `case_slug` - Case identifier (e.g., "osint-signal-synthesis")

  ## Examples

      iex> {:ok, exercises} = PrismaticAcademy.list_exercises("osint-signal-synthesis")
      iex> length(exercises) > 0
      true
  """
  @spec list_exercises(String.t()) :: {:ok, [Exercise.t()]} | {:error, atom()}
  def list_exercises(case_slug) when is_binary(case_slug) do
    exercises = Catalog.list_for_case(case_slug)
    {:ok, exercises}
  end

  @doc """
  Get a specific exercise by ID.

  ## Parameters

  - `exercise_id` - Exercise identifier (e.g., "osint-ex-1-whois")

  ## Examples

      iex> {:ok, exercise} = PrismaticAcademy.get_exercise("osint-ex-1-whois")
      iex> exercise.title
      "WHOIS Domain Analysis"
  """
  @spec get_exercise(String.t()) :: {:ok, Exercise.t()} | {:error, :not_found}
  def get_exercise(exercise_id) when is_binary(exercise_id) do
    Catalog.get(exercise_id)
  end

  @doc """
  Get total points available for a case.

  ## Parameters

  - `case_slug` - Case identifier

  ## Examples

      iex> {:ok, points} = PrismaticAcademy.total_points("osint-signal-synthesis")
      iex> points > 0
      true
  """
  @spec total_points(String.t()) :: {:ok, non_neg_integer()} | {:error, atom()}
  def total_points(case_slug) when is_binary(case_slug) do
    {:ok, Catalog.total_points(case_slug)}
  end

  # Badge and Certification Management

  @doc """
  List all available badges.

  Returns the complete badge catalog with tier, category, and criteria information.

  ## Examples

      iex> {:ok, badges} = PrismaticAcademy.list_badges()
      iex> length(badges) > 0
      true
  """
  @spec list_badges() :: {:ok, [map()]} | {:error, atom()}
  def list_badges do
    {:ok, Badges.list_badges()}
  end

  @doc """
  List all badges earned by a user.

  ## Parameters

  - `user_id` - User identifier

  ## Examples

      iex> {:ok, badges} = PrismaticAcademy.user_badges("user-1")
      iex> is_list(badges)
      true
  """
  @spec user_badges(String.t()) :: {:ok, [map()]} | {:error, atom()}
  def user_badges(user_id) when is_binary(user_id) do
    {:ok, Badges.user_badges(user_id)}
  end

  @doc """
  Check which badges a user is eligible for.

  ## Parameters

  - `user_id` - User identifier
  - `progress` - Map with completed_cases, exercise_scores, total_points

  ## Examples

      iex> progress = %{completed_cases: [], exercise_scores: %{}, total_points: 0}
      iex> {:ok, eligible} = PrismaticAcademy.check_badge_eligibility("user-1", progress)
      iex> is_list(eligible)
      true
  """
  @spec check_badge_eligibility(String.t(), map()) :: {:ok, [map()]} | {:error, atom()}
  def check_badge_eligibility(user_id, progress)
      when is_binary(user_id) and is_map(progress) do
    {:ok, Badges.check_eligibility(user_id, progress)}
  end
end
