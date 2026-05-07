defmodule PrismaticAcademy.Progress do
  @moduledoc """
  Academy progress tracking and analytics.

  Tracks user learning progress across cases, manages evidence collection,
  and provides personalized recommendations based on performance.
  """

  @type progress_entry :: %{
          user_id: String.t(),
          case_slug: String.t(),
          status: :not_started | :in_progress | :completed | :failed,
          completion_percentage: float(),
          evidence_count: non_neg_integer(),
          confidence_history: [float()],
          time_spent_seconds: non_neg_integer(),
          last_activity_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil
        }

  @doc """
  Get user's progress summary across all cases.
  """
  @spec get_user_summary(String.t()) :: {:ok, [map()]} | {:error, atom()}
  def get_user_summary(_user_id) do
    # Mock implementation - would integrate with storage layer
    progress_data = [
      %{
        case_slug: "osint-signal-synthesis",
        status: :in_progress,
        completion_percentage: 0.65,
        evidence_count: 4,
        time_spent_seconds: 1680,
        last_activity_at: DateTime.utc_now() |> DateTime.add(-300, :second)
      },
      %{
        case_slug: "security-assessment-partial-data",
        status: :not_started,
        completion_percentage: 0.0,
        evidence_count: 0,
        time_spent_seconds: 0,
        last_activity_at: nil
      },
      %{
        case_slug: "quality-velocity-tradeoffs",
        status: :completed,
        completion_percentage: 1.0,
        evidence_count: 8,
        time_spent_seconds: 4200,
        last_activity_at: DateTime.utc_now() |> DateTime.add(-86_400, :second)
      }
    ]

    {:ok, progress_data}
  end

  @doc """
  Get detailed progress for a specific case.
  """
  @spec get_case_detail(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found | atom()}
  def get_case_detail(user_id, case_slug) do
    case case_slug do
      "osint-signal-synthesis" ->
        detail = %{
          user_id: user_id,
          case_slug: case_slug,
          status: :in_progress,
          completion_percentage: 0.65,
          evidence_count: 4,
          confidence_history: [0.3, 0.5, 0.7, 0.6],
          decisions_made: 3,
          time_spent_seconds: 1680,
          current_checkpoint: "signal-correlation-phase",
          evidence_collected: [
            %{
              type: "whois_analysis",
              confidence: 0.8,
              timestamp: DateTime.utc_now() |> DateTime.add(-1200, :second)
            },
            %{
              type: "social_signal_assessment",
              confidence: 0.6,
              timestamp: DateTime.utc_now() |> DateTime.add(-900, :second)
            },
            %{
              type: "technical_indicator_review",
              confidence: 0.7,
              timestamp: DateTime.utc_now() |> DateTime.add(-600, :second)
            },
            %{
              type: "source_reliability_matrix",
              confidence: 0.9,
              timestamp: DateTime.utc_now() |> DateTime.add(-300, :second)
            }
          ],
          next_steps: [
            "Complete signal correlation analysis",
            "Provide final confidence assessment",
            "Document decision reasoning"
          ]
        }

        {:ok, detail}

      "quality-velocity-tradeoffs" ->
        detail = %{
          user_id: user_id,
          case_slug: case_slug,
          status: :completed,
          completion_percentage: 1.0,
          evidence_count: 8,
          confidence_history: [0.2, 0.4, 0.6, 0.7, 0.8, 0.9, 0.85, 0.88],
          decisions_made: 12,
          time_spent_seconds: 4200,
          final_score: 88,
          certification: "Advanced Engineering Decision Making",
          evidence_collected: [
            %{
              type: "formal_proof",
              confidence: 0.95,
              description: "Quality-velocity relationship proven"
            },
            %{
              type: "business_impact",
              confidence: 0.90,
              description: "Quantified cost of technical debt"
            },
            %{
              type: "resource_allocation",
              confidence: 0.85,
              description: "Optimal allocation strategy"
            }
          ]
        }

        {:ok, detail}

      _ ->
        {:error, :not_found}
    end
  end

  @doc """
  Get platform-wide Academy analytics.
  """
  @spec get_platform_analytics() :: {:ok, map()} | {:error, atom()}
  def get_platform_analytics do
    analytics = %{
      total_users: 1247,
      total_sessions: 3891,
      completion_rate: 0.78,
      average_session_time: 2340,
      cases_by_completion_rate: %{
        "osint-signal-synthesis" => 0.82,
        "security-assessment-partial-data" => 0.75,
        "quality-velocity-tradeoffs" => 0.68
      },
      user_engagement: %{
        daily_active_users: 89,
        weekly_active_users: 234,
        monthly_active_users: 567
      },
      learning_effectiveness: %{
        knowledge_retention_rate: 0.85,
        skill_improvement_score: 7.2,
        confidence_growth_rate: 0.12
      }
    }

    {:ok, analytics}
  end

  @doc """
  Get personalized case recommendations for a user.
  """
  @spec get_user_recommendations(String.t()) :: {:ok, [map()]} | {:error, atom()}
  def get_user_recommendations(_user_id) do
    # Mock implementation - would analyze user progress and suggest next steps
    recommendations = [
      %{
        case_slug: "security-assessment-partial-data",
        priority: :high,
        reason: "Builds on OSINT skills with security focus",
        estimated_benefit: 0.85,
        prerequisites_met: true
      },
      %{
        case_slug: "advanced-threat-modeling",
        priority: :medium,
        reason: "Advanced security analysis techniques",
        estimated_benefit: 0.70,
        prerequisites_met: false,
        missing_prerequisites: ["security-fundamentals"]
      }
    ]

    {:ok, recommendations}
  end

  @doc """
  Record evidence during case execution.
  """
  @spec record_evidence(String.t(), String.t(), map()) :: {:ok, map()} | {:error, atom()}
  def record_evidence(user_id, case_slug, evidence_data) do
    # Mock implementation - would persist evidence and update progress
    evidence_id = "evidence_#{:crypto.strong_rand_bytes(8) |> Base.encode16()}"

    result = %{
      evidence_id: evidence_id,
      user_id: user_id,
      case_slug: case_slug,
      evidence_type: Map.get(evidence_data, "type", "generic"),
      confidence: Map.get(evidence_data, "confidence", 0.5),
      recorded_at: DateTime.utc_now(),
      progress_updated: true
    }

    {:ok, result}
  end

  @doc """
  Update progress checkpoint for a case session.
  """
  @spec update_checkpoint(String.t(), String.t(), String.t()) :: {:ok, map()} | {:error, atom()}
  def update_checkpoint(user_id, case_slug, checkpoint) do
    # Mock implementation - would update progress state
    result = %{
      user_id: user_id,
      case_slug: case_slug,
      previous_checkpoint: "initial",
      new_checkpoint: checkpoint,
      updated_at: DateTime.utc_now()
    }

    {:ok, result}
  end
end
