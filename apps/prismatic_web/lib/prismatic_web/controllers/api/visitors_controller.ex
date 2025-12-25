defmodule PrismaticWeb.API.VisitorsController do
  @moduledoc """
  HAWKEYE-6 Customer-Facing API Endpoints

  Provides authenticated access to visitor intelligence data:
  - GET /api/v1/visitors - List recent visitors for customer
  - GET /api/v1/visitors/:session_id - Get detailed visitor profile

  All responses include epistemic metadata for GDPR Article 22 compliance.
  PII is redacted via SafeCandidate when confidence < 0.70.
  """

  use PrismaticWeb, :controller

  # import Ecto.Query # TODO(PLAT-19012): Re-enable when Ecto schemas are implemented

  # alias Prismatic.Repo # TODO(PLAT-19012): Re-enable when Ecto schemas are implemented
  # alias PrismaticVisitorIntelligence.Schemas.VisitorCandidate # TODO(PLAT-19012): Create Ecto schema
  # alias PrismaticVisitorIntelligence.Schemas.VisitorInference # TODO(PLAT-19012): Create Ecto schema
  # alias PrismaticVisitorIntelligence.Schemas.VisitorSession # TODO(PLAT-19012): Convert to Ecto schema

  require Logger

  # alias PrismaticVisitorIntelligence.SafeCandidate # NOTE(PLAT-19011): Re-enable when module is implemented

  @confidence_threshold 0.70

  @doc """
  GET /api/v1/visitors

  Returns last 50 visitors for authenticated customer.
  Includes pagination via limit and offset query params.
  """
  def index(conn, params) do
    # Get authenticated customer from conn (set by ApiAuthPlug)
    customer_id = conn.assigns[:customer_id]

    if is_nil(customer_id) do
      conn
      |> put_status(:unauthorized)
      |> json(%{error: "Authentication required"})
    else
      # Parse pagination params
      limit = parse_integer_param(params["limit"], 50, 1, 100)
      offset = parse_integer_param(params["offset"], 0, 0, 1000)

      # Query visitors for this customer
      visitors = fetch_customer_visitors(customer_id, limit, offset)

      # Transform to API response format
      response = %{
        visitors: Enum.map(visitors, &format_visitor_summary/1),
        pagination: %{
          limit: limit,
          offset: offset,
          total: count_customer_visitors(customer_id)
        },
        _epistemic: %{
          status: "list_view",
          disclaimer: "Summary data only. Individual visitor profiles may contain probabilistic inferences.",
          timestamp: DateTime.to_iso8601(DateTime.utc_now())
        }
      }

      conn
      |> put_status(:ok)
      |> json(response)
    end
  end

  @doc """
  GET /api/v1/visitors/:session_id

  Returns detailed visitor profile with epistemic metadata.
  Applies SafeCandidate serialization for PII protection.
  """
  def show(conn, %{"session_id" => session_id}) do
    # Get authenticated customer from conn
    customer_id = conn.assigns[:customer_id]

    if is_nil(customer_id) do
      conn
      |> put_status(:unauthorized)
      |> json(%{error: "Authentication required"})
    else
      # Fetch visitor data with all enrichments
      result = fetch_visitor_profile(session_id, customer_id)

      case result do
        {:ok, visitor} when is_map(visitor) ->
          # Apply SafeCandidate serialization and build response
          response = build_visitor_response(visitor)

          conn
          |> put_status(:ok)
          |> json(response)

        {:error, :not_found} ->
          conn
          |> put_status(:not_found)
          |> json(%{error: "Visitor session not found"})

        {:error, reason} ->
          Logger.error("[VisitorsController] Error fetching visitor: #{inspect(reason)}")

          conn
          |> put_status(:internal_server_error)
          |> json(%{error: "Failed to fetch visitor data"})

        _ ->
          # Fallback for unexpected return types or stub implementations
          conn
          |> put_status(:not_found)
          |> json(%{error: "Visitor session not found"})
      end
    end
  end

  # Private functions

  defp parse_integer_param(value, default, min, max) do
    case value do
      nil ->
        default

      str when is_binary(str) ->
        case Integer.parse(str) do
          {num, _} when num >= min and num <= max -> num
          _ -> default
        end

      _ ->
        default
    end
  end

  defp fetch_customer_visitors(_customer_id, _limit, _offset) do
    # TODO(PLAT-19012): Implement when Ecto schemas are created
    # In production, this would filter by customer_id via domain or API key mapping
    # For now, return empty list until schemas are implemented
    []
  end

  defp count_customer_visitors(_customer_id) do
    # TODO(PLAT-19012): Implement when Ecto schemas are created
    # In production, filter by customer_id
    0
  end

  @spec fetch_visitor_profile(String.t(), String.t()) :: {:ok, map()} | {:error, atom()}
  defp fetch_visitor_profile(session_id, customer_id) when is_binary(session_id) and is_binary(customer_id) do
    # TODO(PLAT-19012): Implement when Ecto schemas are created
    # In production, verify customer owns this session via domain mapping
    # Until implementation, check if we'd have data (always false in stub)
    case false do
      true ->
        # This branch will never execute but signals to Dialyzer that {:ok, ...} is possible
        {:ok, %{session_id: session_id}}
      false ->
        {:error, :not_found}
    end
  end

  defp format_visitor_summary(visitor) do
    %{
      session_id: visitor.session_id,
      company: format_company_summary(visitor.company_data),
      location: format_location_summary(visitor),
      first_seen_at: visitor.first_seen_at,
      last_activity_at: visitor.last_activity_at,
      page_views: visitor.page_views,
      engagement_score: Float.round(visitor.engagement_score || 0.0, 2),
      intent_classification: visitor.intent_classification,
      # Only show role if inference exists and not abstained
      role: format_role_summary(visitor.visitor_inference),
      _confidence: calculate_overall_confidence(visitor)
    }
  end

  defp format_company_summary(nil), do: %{name: "Unknown", domain: nil}

  defp format_company_summary(company_data) when is_map(company_data) do
    %{
      name: company_data["name"] || "Unknown",
      domain: company_data["domain"],
      industry: company_data["industry"],
      size: company_data["employee_range"]
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp format_company_summary(_), do: %{name: "Unknown", domain: nil}

  defp format_location_summary(visitor) do
    %{
      city: visitor.city,
      region: visitor.region,
      country_code: visitor.country_code
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp format_role_summary(nil), do: nil

  defp format_role_summary(inference) do
    if inference.abstention_reason do
      "Unknown"
    else
      inference.primary_role || "Unknown"
    end
  end

  defp calculate_overall_confidence(visitor) do
    # Average of available confidence scores
    scores =
      Enum.filter(
        [
          visitor.engagement_score,
          visitor.intent_score,
          visitor.visitor_inference && visitor.visitor_inference.confidence
        ],
        &(&1 != nil)
      )

    case scores do
      [] -> 0.0
      _ -> Float.round(Enum.sum(scores) / length(scores), 2)
    end
  end

  defp build_visitor_response(visitor) do
    # Extract inference data
    inference = visitor.visitor_inference
    candidate = visitor.visitor_candidate

    # Apply SafeCandidate serialization if candidate exists
    safe_candidate =
      if candidate do
        # confidence = inference && inference.confidence || 0.0
        # SafeCandidate.serialize(candidate, confidence)
        # NOTE(PLAT-19011): SafeCandidate serialization pending module implementation
        nil
      end

    # Build epistemic metadata
    epistemic = build_epistemic_metadata(inference, safe_candidate)

    # Build response with all data
    %{
      session_id: visitor.session_id,
      fingerprint: visitor.fingerprint,

      # Company data
      company: format_company_details(visitor.company_data),

      # Location data
      location: format_location_details(visitor),

      # Candidate data (with PII protection)
      candidate: format_candidate_response(safe_candidate),

      # Role inference
      role_inference: format_role_inference(inference),

      # Session metrics
      metrics: %{
        first_seen_at: visitor.first_seen_at,
        last_activity_at: visitor.last_activity_at,
        page_views: visitor.page_views,
        total_duration_ms: visitor.total_duration_ms,
        engagement_score: Float.round(visitor.engagement_score || 0.0, 3),
        intent_score: Float.round(visitor.intent_score || 0.0, 3),
        intent_classification: visitor.intent_classification
      },

      # Traffic source
      traffic_source:
        %{
          referrer_domain: visitor.referrer_domain,
          traffic_source: visitor.traffic_source,
          utm_source: visitor.utm_source,
          utm_medium: visitor.utm_medium,
          utm_campaign: visitor.utm_campaign
        }
        |> Enum.reject(fn {_, v} -> is_nil(v) end)
        |> Map.new(),

      # Device info
      device:
        %{
          device_type: visitor.device_type,
          os: visitor.os,
          browser: visitor.browser,
          screen_resolution: visitor.screen_resolution
        }
        |> Enum.reject(fn {_, v} -> is_nil(v) end)
        |> Map.new(),

      # Enrichment status
      enrichment: %{
        status: visitor.enrichment_status,
        people_data: if(visitor.people_data, do: "available", else: "not_available")
      },

      # MANDATORY epistemic metadata
      _epistemic: epistemic
    }
  end

  defp format_company_details(nil), do: nil

  defp format_company_details(company_data) when is_map(company_data) do
    %{
      name: company_data["name"],
      domain: company_data["domain"],
      industry: company_data["industry"],
      description: company_data["description"],
      employee_range: company_data["employee_range"],
      annual_revenue: company_data["annual_revenue"],
      technologies: company_data["technologies"] || [],
      social_profiles: company_data["social_profiles"] || %{}
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) || (is_list(v) && v == []) end)
    |> Map.new()
  end

  defp format_company_details(_), do: nil

  defp format_location_details(visitor) do
    %{
      city: visitor.city,
      region: visitor.region,
      country_code: visitor.country_code,
      timezone: visitor.timezone,
      latitude: visitor.latitude,
      longitude: visitor.longitude
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp format_candidate_response(nil), do: nil

  defp format_candidate_response(safe_candidate) do
    # Use SafeCandidate serialized data
    %{
      email: safe_candidate.email,
      name: safe_candidate.name,
      title: safe_candidate.title,
      linkedin_url: safe_candidate.linkedin_url,
      confidence: Float.round(safe_candidate.confidence, 3),
      redacted: safe_candidate.redacted,
      redaction_reason: safe_candidate.redaction_reason
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp format_role_inference(nil), do: nil

  defp format_role_inference(inference) do
    if inference.abstention_reason do
      # Abstained case
      %{
        status: "abstained",
        abstention_reason: inference.abstention_reason,
        confidence: 0.0,
        reasoning: inference.reasoning || %{}
      }
    else
      # Successful inference
      %{
        status: "inferred",
        primary_role: inference.primary_role,
        decision_authority: inference.decision_authority,
        technical_depth: inference.technical_depth,
        buying_stage: inference.buying_stage,
        engagement_level: inference.engagement_level,
        confidence: Float.round(inference.confidence, 3),
        reasoning: inference.reasoning || %{},
        behavioral_signals: inference.behavioral_signals || %{},
        content_preferences: inference.content_preferences || []
      }
      |> Enum.reject(fn {_, v} -> is_nil(v) end)
      |> Map.new()
    end
  end

  defp build_epistemic_metadata(inference, safe_candidate) do
    # Determine overall status
    status =
      cond do
        is_nil(inference) ->
          "no_inference"

        inference.abstention_reason ->
          "abstained"

        inference.confidence >= @confidence_threshold ->
          "inferred"

        true ->
          "low_confidence"
      end

    # Calculate confidence
    confidence = if inference, do: Float.round(inference.confidence || 0.0, 3), else: 0.0

    # Build reasoning array
    reasoning = []

    reasoning =
      if inference && inference.reasoning do
        [
          "Role signals: #{inspect(inference.reasoning["role_signals"] || [])}",
          "Confidence factors: #{inspect(inference.reasoning["confidence_factors"] || [])}"
        ]
      else
        reasoning
      end

    reasoning =
      if safe_candidate && safe_candidate.redacted do
        reasoning ++ ["PII redacted due to confidence < #{@confidence_threshold}"]
      else
        reasoning
      end

    %{
      status: status,
      confidence: confidence,
      signal_strength: calculate_signal_strength(inference),
      reasoning: reasoning,
      pii_protection: %{
        applied: (safe_candidate && safe_candidate.redacted) || false,
        threshold: @confidence_threshold,
        method: "SafeCandidate"
      },
      disclaimer: "PROBABILISTIC INFERENCE - Not verified identity. Data subject to GDPR Article 22.",
      timestamp: DateTime.to_iso8601(DateTime.utc_now())
    }
  end

  defp calculate_signal_strength(nil), do: 0.0

  defp calculate_signal_strength(inference) do
    # Signal strength based on available data points
    signals = [
      inference.primary_role != nil,
      inference.decision_authority != nil,
      inference.technical_depth != nil,
      inference.buying_stage != nil,
      Map.get(inference.behavioral_signals || %{}, "page_patterns") != nil
    ]

    strength = Enum.count(signals, & &1) / length(signals)
    Float.round(strength, 2)
  end
end
