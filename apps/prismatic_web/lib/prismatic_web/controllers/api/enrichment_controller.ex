defmodule PrismaticWeb.Api.EnrichmentController do
  @moduledoc """
  API controller for enrichment services.

  Provides HTTP endpoints for various enrichment types with entitlement enforcement.
  All endpoints require valid subscriptions and enforce usage limits.
  """

  use PrismaticWeb, :controller

  alias Hawkeye.Billing.EnrichmentUsage
  alias Hawkeye.Billing.EntitlementEnforcer
  alias Prismatic.VisitorIntelligence.Enrichment.IpinfoClient

  require Logger

  # Apply entitlement check to all actions
  plug PrismaticWeb.Plugs.EntitlementCheck

  @doc """
  Enrich an IP address with geolocation and organization data.

  ## Request
  POST /api/enrichment/ip
  {
    "ip_address": "8.8.8.8",
    "workspace_id": "workspace_123"
  }

  ## Response (200 OK)
  {
    "data": {
      "ip": "8.8.8.8",
      "city": "Mountain View",
      "region": "California",
      "country": "US",
      "org": "AS15169 Google LLC",
      ...
    }
  }

  ## Response (402 Payment Required)
  {
    "error": "payment_required",
    "message": "Active subscription required for enrichment services",
    "details": {...}
  }

  ## Response (403 Forbidden)
  {
    "error": "forbidden",
    "message": "Monthly usage limit exceeded - please upgrade your plan",
    "details": {...}
  }
  """
  def enrich_ip(conn, %{"ip_address" => ip_address} = params) do
    workspace_id = get_workspace_id(conn, params)

    Logger.info("[EnrichmentController] IP enrichment request",
      ip_address: ip_address,
      workspace_id: workspace_id
    )

    # Entitlement check already done by plug, proceed with enrichment
    case IpinfoClient.enrich_ip(ip_address, workspace_id) do
      {:ok, enrichment_data} ->
        Logger.info("[EnrichmentController] IP enrichment successful",
          ip_address: ip_address,
          workspace_id: workspace_id
        )

        conn
        |> put_status(:ok)
        |> json(%{
          data: enrichment_data,
          metadata: %{
            enrichment_type: "ip_info",
            timestamp: DateTime.to_iso8601(DateTime.utc_now())
          }
        })

      {:error, {:entitlement_denied, details}} ->
        # This shouldn't happen as plug checks entitlements, but handle it anyway
        Logger.warning("[EnrichmentController] IP enrichment denied - entitlement check failed",
          ip_address: ip_address,
          workspace_id: workspace_id,
          details: details
        )

        conn
        |> put_status(details.status)
        |> json(%{
          error: "entitlement_denied",
          message: "Enrichment service denied due to entitlement restrictions",
          details: details
        })

      {:error, :rate_limit_exceeded} ->
        Logger.warning("[EnrichmentController] IP enrichment rate limited",
          ip_address: ip_address,
          workspace_id: workspace_id
        )

        conn
        |> put_status(:too_many_requests)
        |> json(%{
          error: "rate_limit_exceeded",
          message: "API rate limit exceeded. Please try again later."
        })

      {:error, reason} ->
        Logger.error("[EnrichmentController] IP enrichment failed",
          ip_address: ip_address,
          workspace_id: workspace_id,
          error: inspect(reason)
        )

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: "enrichment_failed",
          message: "Failed to enrich IP address",
          details: %{reason: inspect(reason)}
        })
    end
  end

  def enrich_ip(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      error: "bad_request",
      message: "Missing required parameter: ip_address"
    })
  end

  @doc """
  Get enrichment usage statistics for a workspace.

  ## Request
  GET /api/enrichment/usage?workspace_id=workspace_123

  ## Response (200 OK)
  {
    "data": {
      "workspace_id": "workspace_123",
      "period": "2025-12",
      "usage": {
        "ip_info": {
          "used": 1250,
          "limit": 2000,
          "remaining": 750
        },
        "email": {
          "used": 100,
          "limit": 500,
          "remaining": 400
        }
      },
      "subscription": {
        "tier": "pro",
        "status": "active"
      }
    }
  }
  """
  def usage(conn, params) do
    workspace_id = get_workspace_id(conn, params)

    if is_nil(workspace_id) do
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: "bad_request",
        message: "Missing required parameter: workspace_id"
      })
    else
      # Get current usage from EnrichmentUsage module
      case EnrichmentUsage.get_usage_summary(workspace_id) do
        {:ok, usage_data} ->
          conn
          |> put_status(:ok)
          |> json(%{data: usage_data})

        {:error, reason} ->
          Logger.error("[EnrichmentController] Failed to get usage data",
            workspace_id: workspace_id,
            error: inspect(reason)
          )

          conn
          |> put_status(:internal_server_error)
          |> json(%{
            error: "usage_fetch_failed",
            message: "Failed to retrieve usage data"
          })
      end
    end
  end

  @doc """
  Check entitlement status for a workspace.

  ## Request
  GET /api/enrichment/entitlements?workspace_id=workspace_123&enrichment_type=ip_info

  ## Response (200 OK - Allowed)
  {
    "data": {
      "status": "allowed",
      "workspace_id": "workspace_123",
      "enrichment_type": "ip_info",
      "subscription": {
        "tier": "pro",
        "status": "active"
      },
      "usage": {
        "used": 1250,
        "limit": 20000,
        "remaining": 18750
      }
    }
  }

  ## Response (200 OK - Denied)
  {
    "data": {
      "status": "denied",
      "reason": "limit_exceeded",
      "workspace_id": "workspace_123",
      "enrichment_type": "ip_info",
      "subscription": {
        "tier": "starter",
        "status": "active"
      },
      "usage": {
        "used": 2100,
        "limit": 2000,
        "exceeded_by": 100
      },
      "upgrade_url": "https://app.hawkeye.io/billing/upgrade"
    }
  }
  """
  def check_entitlements(conn, params) do
    workspace_id = get_workspace_id(conn, params)
    enrichment_type = get_enrichment_type(params)

    cond do
      is_nil(workspace_id) ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: "bad_request",
          message: "Missing required parameter: workspace_id"
        })

      is_nil(enrichment_type) ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: "bad_request",
          message: "Missing required parameter: enrichment_type"
        })

      true ->
        case EntitlementEnforcer.check_enrichment_entitlement(workspace_id, enrichment_type) do
          :allowed ->
            # Get additional usage details
            {:ok, usage_data} = EnrichmentUsage.get_usage_for_type(workspace_id, enrichment_type)

            conn
            |> put_status(:ok)
            |> json(%{
              data: %{
                status: "allowed",
                workspace_id: workspace_id,
                enrichment_type: enrichment_type,
                usage: usage_data
              }
            })

          {:denied, reason, _http_status} ->
            # Get usage details to show why denied
            {:ok, usage_data} = EnrichmentUsage.get_usage_for_type(workspace_id, enrichment_type)

            response_data = %{
              status: "denied",
              reason: reason,
              workspace_id: workspace_id,
              enrichment_type: enrichment_type,
              usage: usage_data
            }

            # Add helpful URLs based on denial reason
            response_data =
              case reason do
                :limit_exceeded ->
                  Map.put(response_data, :upgrade_url, "#{base_url()}/billing/upgrade")

                reason when reason in [:no_subscription, :subscription_expired] ->
                  Map.put(response_data, :subscribe_url, "#{base_url()}/billing/subscribe")

                :subscription_suspended ->
                  Map.put(response_data, :billing_url, "#{base_url()}/billing")

                _ ->
                  response_data
              end

            conn
            |> put_status(:ok)
            |> json(%{data: response_data})
        end
    end
  end

  # Private helpers

  defp get_workspace_id(conn, params) do
    # Try to get from authenticated user first
    case conn.assigns[:current_user] do
      %{workspace_id: workspace_id} when not is_nil(workspace_id) ->
        workspace_id

      %{tenant_id: tenant_id} when not is_nil(tenant_id) ->
        tenant_id

      _ ->
        # Fall back to params
        params["workspace_id"] || params["tenant_id"]
    end
  end

  defp get_enrichment_type(params) do
    case params["enrichment_type"] do
      "ip_info" -> :ip_info
      "email" -> :email
      "domain" -> :domain
      "social" -> :social
      _ -> nil
    end
  end

  defp base_url do
    Application.get_env(:hawkeye, :app_base_url, "https://app.hawkeye.io")
  end
end
