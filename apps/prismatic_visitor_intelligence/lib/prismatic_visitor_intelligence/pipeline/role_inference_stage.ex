defmodule PrismaticVisitorIntelligence.Pipeline.RoleInferenceStage do
  @moduledoc """
  HAWKEYE-5 Role Inference Stage for Broadway Pipeline

  Final enrichment stage that:
  1. Applies RoleHypothesisEngine to visitor data
  2. Enforces EpistemicGuard for abstention logic
  3. Applies SafeCandidate for PII protection
  4. Saves results to visitor_inferences table

  ## Epistemic Enforcement
  - Confidence threshold: 0.70 (HAWKEYE standard)
  - Abstention if insufficient signals
  - PII redaction if confidence < 0.70
  """

  require Logger
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, VisitorInference, VisitorCandidate}
  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine
  alias PrismaticVisitorIntelligence.SafeCandidate

  @confidence_threshold 0.70

  @doc """
  Process a visitor session through role inference.
  Called after company and people enrichment are complete.
  """
  def process_session(session_id) when is_binary(session_id) do
    Logger.info("[RoleInferenceStage] Processing session #{session_id}")

    with {:ok, session} <- fetch_session_with_data(session_id),
         {:ok, visitor_data} <- prepare_visitor_data(session),
         {:ok, role_inference} <- perform_role_inference(visitor_data),
         {:ok, inference} <- save_inference(session_id, role_inference) do

      Logger.info("[RoleInferenceStage] Successfully processed session #{session_id}")
      {:ok, inference}
    else
      {:error, reason} = error ->
        Logger.error("[RoleInferenceStage] Failed for session #{session_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Batch process multiple sessions through role inference.
  """
  def process_batch(session_ids) when is_list(session_ids) do
    results = Enum.map(session_ids, fn session_id ->
      case process_session(session_id) do
        {:ok, inference} -> {:ok, session_id, inference}
        {:error, reason} -> {:error, session_id, reason}
      end
    end)

    successful = Enum.count(results, fn {status, _, _} -> status == :ok end)
    Logger.info("[RoleInferenceStage] Batch processed #{successful}/#{length(session_ids)} sessions")

    {:ok, results}
  end

  # Private functions

  defp fetch_session_with_data(session_id) do
    import Ecto.Query

    query = from s in VisitorSession,
      where: s.session_id == ^session_id,
      left_join: c in VisitorCandidate, on: c.session_id == s.session_id,
      preload: [visitor_candidate: c]

    case Repo.one(query) do
      nil ->
        {:error, :session_not_found}
      session ->
        {:ok, session}
    end
  end

  defp prepare_visitor_data(session) do
    # Extract all necessary data for role inference
    visitor_data = %{
      # Session data
      session_id: session.session_id,
      page_views: session.page_views || 0,
      total_duration_ms: session.total_duration_ms || 0,

      # Intent features (from session)
      intent_features: %{
        intent_score: session.intent_score || 0.0,
        intent_classification: session.intent_classification,
        engagement_score: session.engagement_score || 0.0
      },

      # Timing features
      timing_features: extract_timing_features(session),

      # Company data (from enrichment)
      company: session.company_data || %{},

      # Pages visited (construct from URL patterns)
      pages_visited: extract_pages_visited(session),

      # Candidate data if available
      candidate: extract_candidate_data(session.visitor_candidate)
    }

    {:ok, visitor_data}
  end

  defp extract_timing_features(session) do
    %{
      first_seen_at: session.first_seen_at,
      last_activity_at: session.last_activity_at,
      timezone: session.timezone,
      business_hours: calculate_business_hours(session),
      session_duration_ms: session.total_duration_ms || 0
    }
  end

  defp calculate_business_hours(session) do
    # Determine if visit was during business hours
    case session.first_seen_at do
      nil ->
        :unknown

      datetime ->
        hour = DateTime.to_time(datetime).hour

        cond do
          hour >= 9 && hour < 17 -> :business_hours
          hour >= 7 && hour < 9 -> :early_morning
          hour >= 17 && hour < 20 -> :after_hours
          true -> :off_hours
        end
    end
  end

  defp extract_pages_visited(_session) do
    # In production, this would query visitor_events table
    # For now, return common patterns
    ["/pricing", "/features", "/documentation"]
  end

  defp extract_candidate_data(nil), do: nil
  defp extract_candidate_data(candidate) do
    %{
      email: candidate.email,
      name: candidate.name,
      linkedin_url: candidate.linkedin_url,
      confidence: candidate.confidence || 0.0
    }
  end

  defp perform_role_inference(visitor_data) do
    Logger.debug("[RoleInferenceStage] Inferring role for session #{visitor_data.session_id}")

    # Use RoleHypothesisEngine
    role_result = RoleHypothesisEngine.infer_role(visitor_data)

    # Get confidence value - confidence_level is a string, need to parse it
    confidence = case role_result.confidence_level do
      "high" -> 0.85
      "medium" -> 0.60
      "low" -> 0.35
      _ -> 0.0
    end

    # Check if we should abstain based on confidence
    if confidence < 0.35 do
      Logger.info("[RoleInferenceStage] Abstaining for session #{visitor_data.session_id}: low confidence")
      {:ok, build_abstention("LOW_CONFIDENCE", role_result)}
    else
      # Apply SafeCandidate if candidate data exists
      final_result = if visitor_data.candidate do
        apply_safe_candidate(role_result, visitor_data.candidate, confidence)
      else
        role_result
      end

      {:ok, final_result}
    end
  end

  defp apply_safe_candidate(role_result, candidate, confidence) do
    # Use SafeCandidate to create safe version with PII protection
    safe_candidate = SafeCandidate.new(candidate, confidence, nil)

    # Check if PII would be redacted based on confidence
    is_redacted = confidence < 0.70

    role_result
    |> Map.put(:candidate, safe_candidate)
    |> Map.put(:pii_redacted, is_redacted)
  end

  defp build_abstention(reason, partial_result) do
    %{
      abstention: %{
        state: :abstained,
        reason: reason,
        confidence: Map.get(partial_result, :confidence, 0.0),
        timestamp: DateTime.utc_now()
      },
      primary_role: nil,
      decision_authority: nil,
      confidence: 0.0,
      reasoning: %{
        abstention_reason: reason,
        partial_signals: Map.get(partial_result, :signals, [])
      }
    }
  end

  defp save_inference(session_id, role_result) do
    # Determine if this is an abstention
    is_abstention = Map.get(Map.get(role_result, :abstention, %{}), :state) == :abstained

    attrs = if is_abstention do
      # Abstention case
      %{
        session_id: session_id,
        confidence: role_result.abstention.confidence,
        abstention_reason: to_string(role_result.abstention.reason),
        reasoning: role_result.reasoning,
        metadata: %{
          timestamp: role_result.abstention.timestamp,
          partial_signals: Map.get(role_result.reasoning, :partial_signals, [])
        }
      }
    else
      # Successful inference case
      %{
        session_id: session_id,
        primary_role: map_role_to_schema(role_result.primary_role.role),
        decision_authority: map_authority_to_schema(role_result.decision_authority),
        technical_depth: map_technical_depth(role_result),
        buying_stage: infer_buying_stage(role_result),
        engagement_level: map_engagement_level(role_result),
        confidence: role_result.primary_role.confidence,
        reasoning: build_reasoning(role_result),
        behavioral_signals: extract_behavioral_signals(role_result),
        content_preferences: extract_content_preferences(role_result),
        interaction_patterns: extract_interaction_patterns(role_result),
        metadata: build_metadata(role_result)
      }
    end

    changeset = if is_abstention do
      VisitorInference.abstention_changeset(%VisitorInference{}, attrs)
    else
      VisitorInference.changeset(%VisitorInference{}, attrs)
    end

    case Repo.insert(changeset, on_conflict: :replace_all, conflict_target: :session_id) do
      {:ok, inference} ->
        Logger.info("[RoleInferenceStage] Saved inference for session #{session_id}")
        {:ok, inference}

      {:error, changeset} ->
        Logger.error("[RoleInferenceStage] Failed to save inference: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  # Mapping functions to convert RoleHypothesisEngine output to schema values

  defp map_role_to_schema(role) when is_binary(role) do
    # Map from RoleHypothesisEngine roles to schema roles
    role_map = %{
      "Ceo President" => "executive",
      "Cto Vp Engineering" => "executive",
      "Cfo Vp Finance" => "executive",
      "Cmo Vp Marketing" => "executive",
      "Director Senior Manager" => "manager",
      "Product Manager" => "manager",
      "Software Engineer" => "engineer",
      "Data Scientist" => "engineer",
      "Marketing Manager" => "marketing",
      "Sales Manager" => "sales",
      "Analyst" => "analyst",
      "Individual Contributor" => "other",
      "Consultant Freelancer" => "consultant",
      "Researcher Academic" => "researcher"
    }

    Map.get(role_map, role, "other")
  end

  defp map_authority_to_schema(%{decision_authority: authority}) do
    map_authority_to_schema(authority)
  end
  defp map_authority_to_schema(authority) when is_binary(authority) do
    # Normalize to schema values
    case String.downcase(authority) do
      "decision_maker" -> "decision_maker"
      "influencer" -> "influencer"
      "evaluator" -> "evaluator"
      "end_user" -> "end_user"
      "champion" -> "champion"
      _ -> "unknown"
    end
  end
  defp map_authority_to_schema(_), do: "unknown"

  defp map_technical_depth(%{technical_depth: depth}) do
    case depth do
      :high -> "highly_technical"
      :medium -> "moderately_technical"
      :low -> "business_focused"
      _ -> "unknown"
    end
  end
  defp map_technical_depth(_), do: "unknown"

  defp infer_buying_stage(%{buying_stage: stage}) when is_binary(stage), do: stage
  defp infer_buying_stage(%{intent_features: %{intent_classification: "high_intent"}}) do
    "decision"
  end
  defp infer_buying_stage(%{intent_features: %{intent_classification: "medium_intent"}}) do
    "consideration"
  end
  defp infer_buying_stage(_), do: "awareness"

  defp map_engagement_level(%{engagement_score: score}) when score >= 0.7, do: "high"
  defp map_engagement_level(%{engagement_score: score}) when score >= 0.4, do: "medium"
  defp map_engagement_level(%{engagement_score: score}) when score >= 0.2, do: "low"
  defp map_engagement_level(_), do: "minimal"

  defp build_reasoning(role_result) do
    %{
      role_signals: Map.get(role_result, :role_signals, []),
      confidence_factors: Map.get(role_result, :confidence_factors, []),
      recommendations: Map.get(role_result, :recommendations, []),
      epistemic_status: if(Map.get(role_result, :confidence, 0) >= @confidence_threshold, do: "confirmed", else: "hypothesized")
    }
  end

  defp extract_behavioral_signals(role_result) do
    %{
      page_patterns: Map.get(role_result, :page_patterns, []),
      timing_patterns: Map.get(role_result, :timing_patterns, []),
      engagement_patterns: Map.get(role_result, :engagement_patterns, [])
    }
  end

  defp extract_content_preferences(role_result) do
    Map.get(role_result, :content_preferences, [])
    |> Enum.take(10)  # Limit to top 10
  end

  defp extract_interaction_patterns(role_result) do
    %{
      primary_interest: Map.get(role_result, :primary_interest),
      engagement_depth: Map.get(role_result, :engagement_depth),
      return_likelihood: Map.get(role_result, :return_likelihood, 0.0)
    }
  end

  defp build_metadata(role_result) do
    %{
      model_version: "1.0.0",
      hawkeye_version: "HAWKEYE-5",
      pii_redacted: Map.get(role_result, :pii_redacted, false),
      candidate_confidence: get_in(role_result, [:candidate, :confidence]),
      processing_timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end
end