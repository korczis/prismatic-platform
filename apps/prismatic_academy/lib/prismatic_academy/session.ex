defmodule PrismaticAcademy.Session do
  @moduledoc """
  Academy session management and Labs integration.

  Manages the lifecycle of Academy case sessions, integrates with
  Prismatic Labs for execution, and tracks evidence generation.
  """

  alias PrismaticAcademy.{Case, Progress}

  @type session_state :: %{
          session_id: String.t(),
          user_id: String.t(),
          case_slug: String.t(),
          labs_session_id: String.t() | nil,
          status: :active | :paused | :completed | :failed,
          started_at: DateTime.t(),
          last_activity_at: DateTime.t(),
          evidence_count: non_neg_integer(),
          current_checkpoint: String.t(),
          metadata: map()
        }

  @doc """
  Create a new Academy case session.
  """
  @spec create(String.t(), String.t()) :: {:ok, map()} | {:error, atom()}
  def create(user_id, case_slug) do
    with {:ok, case_config} <- Case.get_by_slug(case_slug),
         {:ok, labs_session} <- create_labs_session(user_id, case_config) do
      session_id = "academy_#{:crypto.strong_rand_bytes(12) |> Base.encode16()}"

      session_info = %{
        session_id: session_id,
        user_id: user_id,
        case_slug: case_slug,
        labs_session_id: labs_session.id,
        status: :active,
        started_at: DateTime.utc_now(),
        case_title: case_config.title,
        lab_type: case_config.lab_type
      }

      # Initialize progress tracking
      Progress.record_evidence(user_id, case_slug, %{
        "type" => "session_started",
        "confidence" => 1.0,
        "metadata" => %{"session_id" => session_id}
      })

      {:ok, session_info}
    else
      {:error, :not_found} -> {:error, :case_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get session information.
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(session_id) do
    # Mock implementation - would query from storage
    case session_id do
      "academy_" <> _rest ->
        session_info = %{
          session_id: session_id,
          user_id: "user_123",
          case_slug: "osint-signal-synthesis",
          labs_session_id: "labs_456",
          status: :active,
          started_at: DateTime.utc_now() |> DateTime.add(-1800, :second),
          last_activity_at: DateTime.utc_now() |> DateTime.add(-300, :second),
          evidence_count: 4,
          current_checkpoint: "signal-correlation-phase"
        }

        {:ok, session_info}

      _ ->
        {:error, :not_found}
    end
  end

  @doc """
  Record evidence from Labs execution.
  """
  @spec record_evidence(String.t(), map()) :: {:ok, map()} | {:error, atom()}
  def record_evidence(session_id, evidence_data) do
    with {:ok, session} <- get(session_id) do
      # Record evidence in progress system
      Progress.record_evidence(session.user_id, session.case_slug, evidence_data)
    end
  end

  @doc """
  Complete a case session.
  """
  @spec complete(String.t(), map()) :: {:ok, map()} | {:error, atom()}
  def complete(session_id, completion_data) do
    with {:ok, session} <- get(session_id) do
      # Calculate completion metrics
      completion_score = calculate_completion_score(completion_data)
      certification = generate_certification(session, completion_data)
      recommendations = generate_next_recommendations(session)

      result = %{
        session_id: session_id,
        completion_score: completion_score,
        certification: certification,
        next_recommendations: recommendations,
        completed_at: DateTime.utc_now(),
        evidence_summary: Map.get(completion_data, :evidence_summary, %{})
      }

      {:ok, result}
    end
  end

  @doc """
  Get Academy system health status.
  """
  @spec system_health() :: {:ok, map()} | {:error, atom()}
  def system_health do
    # Check Labs integration
    labs_status = check_labs_integration()

    health = %{
      status: if(labs_status == :ok, do: :healthy, else: :degraded),
      active_sessions: 23,
      labs_integration: labs_status,
      evidence_processing: :ok,
      progress_tracking: :ok,
      uptime_seconds: 86_400,
      memory_usage_mb: 145
    }

    {:ok, health}
  end

  # Private functions

  defp create_labs_session(user_id, case_config) do
    # Labs integration: Replace mock with PrismaticLabs.create_session/1 when available
    # Session params prepared for future Labs integration:
    # user_id, lab_type, classification_level, config
    _session_params = %{
      user_id: user_id,
      lab_type: case_config.lab_type,
      classification_level: Map.get(case_config.lab_config, :classification_level, "public"),
      config: case_config.lab_config
    }

    mock_labs_session = %{
      id: "labs_#{:crypto.strong_rand_bytes(8) |> Base.encode16()}",
      user_id: user_id,
      lab_type: case_config.lab_type,
      status: "active",
      created_at: DateTime.utc_now()
    }

    {:ok, mock_labs_session}
  end

  defp calculate_completion_score(completion_data) do
    base_score = 60
    confidence_bonus = Map.get(completion_data, :final_confidence, 0.5) * 20
    evidence_bonus = min(Map.get(completion_data, :evidence_count, 0) * 2, 15)
    time_efficiency = calculate_time_bonus(completion_data)

    round(base_score + confidence_bonus + evidence_bonus + time_efficiency)
  end

  defp calculate_time_bonus(completion_data) do
    time_spent = Map.get(completion_data, :time_spent, 3600)
    # 45 minutes
    expected_time = 2700

    cond do
      # Very efficient
      time_spent <= expected_time * 0.8 -> 5
      # Efficient
      time_spent <= expected_time -> 3
      # Acceptable
      time_spent <= expected_time * 1.5 -> 1
      # Slow
      true -> 0
    end
  end

  defp generate_certification(session, completion_data) do
    score = calculate_completion_score(completion_data)

    case_title =
      case session.case_slug do
        "osint-signal-synthesis" -> "OSINT Signal Analysis"
        "security-assessment-partial-data" -> "Security Assessment"
        "quality-velocity-tradeoffs" -> "Engineering Decision Making"
        _ -> "Academy Case"
      end

    level =
      cond do
        score >= 90 -> "Expert"
        score >= 80 -> "Proficient"
        score >= 70 -> "Competent"
        true -> "Developing"
      end

    "#{level} #{case_title} (Score: #{score}/100)"
  end

  defp generate_next_recommendations(session) do
    case session.case_slug do
      "osint-signal-synthesis" ->
        ["security-assessment-partial-data", "advanced-threat-analysis"]

      "security-assessment-partial-data" ->
        ["compliance-frameworks", "risk-quantification"]

      "quality-velocity-tradeoffs" ->
        ["formal-verification-advanced", "system-architecture-design"]

      _ ->
        ["foundation-concepts"]
    end
  end

  defp check_labs_integration do
    # Mock health check - would verify actual Labs connectivity
    :ok
  end
end
