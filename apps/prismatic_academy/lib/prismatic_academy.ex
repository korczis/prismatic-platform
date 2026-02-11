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

  alias PrismaticAcademy.{Case, Progress, Session}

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
    Case.get_by_slug(case_slug)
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
end
