defmodule SparklineWeb.Plugs.QuotaEnforcer do
  @moduledoc """
  Plug for enforcing billing quotas before allowing actions.

  This plug checks if the workspace has available quota for the
  requested resource type and blocks the request if quota is exceeded.

  ## Usage

      plug SparklineWeb.Plugs.QuotaEnforcer, event_type: "analysis"

  ## Options

    * `:event_type` - The type of event to check quota for (required)
    * `:skip_if` - Function that receives the conn and returns true to skip quota check
  """
  import Plug.Conn
  alias SparklineWeb.JsonUtils

  alias Sparkline.Billing
  alias Sparkline.Billing.LedgerIntegration

  require Logger

  def init(opts) do
    unless Map.get(opts, :event_type) do
      raise ArgumentError, "QuotaEnforcer requires :event_type option"
    end

    opts
  end

  def call(conn, opts) do
    # Skip if condition is met
    if Map.get(opts, :skip_if) && Map.get(opts, :skip_if).(conn) do
      conn
    else
      enforce_quota(conn, Map.get(opts, :event_type))
    end
  end

  defp enforce_quota(conn, event_type) do
    # Skip quota enforcement in dev bypass mode
    if dev_bypass_enabled?() do
      Logger.debug("QuotaEnforcer: Skipping in dev bypass mode")
      conn
    else
      workspace = conn.assigns[:current_workspace]

      case workspace do
        nil ->
          Logger.warning("QuotaEnforcer: No workspace in conn.assigns")

          conn
          |> put_status(:unauthorized)
          |> JsonUtils.safe_json(%{
            error: %{
              code: "unauthorized",
              message: "Authentication required"
            }
          })
          |> halt()

        _ ->
          check_and_enforce(conn, workspace, event_type)
      end
    end
  end

  # Check if dev bypass is enabled (same as in ApiAuth)
  defp dev_bypass_enabled? do
    Application.get_env(:sparkline, :dev_api_bypass, false)
  end

  defp check_and_enforce(conn, workspace, event_type) do
    # For analysis events, use atomic credit consumption
    if event_type in ["analysis", "analyze"] do
      check_and_consume_credits(conn, workspace, event_type)
    else
      # For other event types, use traditional quota check
      check_traditional_quota(conn, workspace, event_type)
    end
  end

  defp check_and_consume_credits(conn, workspace, event_type) do
    # Generate unique request ID for idempotent consumption
    request_id =
      conn.assigns[:request_id] ||
        "req_#{System.unique_integer([:positive])}"

    try do
      # Atomically consume 1 credit for analysis
      LedgerIntegration.consume_credits!(workspace.id, request_id,
        description: "Analysis performed via API"
      )

      # Add credit consumption info to assigns for logging
      conn
      |> assign(:credits_consumed, 1)
      |> assign(:request_id, request_id)
      |> record_credit_consumption_async(workspace, event_type, request_id)
    rescue
      Sparkline.Billing.InsufficientCreditsError ->
        Logger.info("Insufficient credits for workspace #{workspace.id}")

        conn
        |> put_status(:payment_required)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "insufficient_credits",
            message: "You don't have enough credits to perform this analysis",
            details: %{
              required_credits: 1,
              event_type: event_type,
              upgrade_url: "/app/billing/credits"
            }
          }
        })
        |> halt()

      error ->
        Logger.error("Credit consumption failed: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "credit_system_unavailable",
            message: "Credit system temporarily unavailable"
          }
        })
        |> halt()
    end
  end

  defp check_traditional_quota(conn, workspace, event_type) do
    case Billing.check_usage_quota(workspace, event_type) do
      {:ok, :within_quota, details} ->
        # Add quota details to assigns for logging
        conn
        |> assign(:quota_details, details)
        |> record_usage_async(workspace, event_type)

      {:error, :quota_exceeded, details} ->
        Logger.info("Quota exceeded for workspace #{workspace.id}: #{inspect(details)}")

        conn
        |> put_status(:payment_required)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "quota_exceeded",
            message: "You have exceeded your #{event_type} quota for this billing period",
            details: Map.merge(details || %{}, %{upgrade_url: "/billing/upgrade"})
          }
        })
        |> halt()

      {:error, :no_quota_defined} ->
        Logger.warning("No quota defined for event_type: #{event_type}")
        # Allow through if quota not defined
        conn

      {:error, reason} ->
        Logger.error("Failed to check quota: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "quota_check_failed",
            message: "Failed to check quota"
          }
        })
        |> halt()
    end
  end

  defp record_credit_consumption_async(conn, workspace, event_type, request_id) do
    # Record additional audit info in background
    Task.start(fn ->
      metadata = %{
        user_id:
          case Map.get(conn.assigns, :current_user) do
            nil -> nil
            user -> user.id
          end,
        api_key_id:
          case Map.get(conn.assigns, :current_api_key) do
            nil -> nil
            api_key -> api_key.id
          end,
        ip_address: get_peer_ip(conn),
        user_agent: get_req_header(conn, "user-agent") |> List.first(),
        request_id: request_id,
        event_type: event_type,
        credits_consumed: 1
      }

      # Create audit trail using existing billing audit system
      case Billing.create_audit_log(workspace, "credit.consumed_via_api", metadata) do
        {:ok, _} ->
          Logger.debug("Credit consumption audit logged",
            workspace_id: workspace.id,
            request_id: request_id
          )

        {:error, reason} ->
          Logger.error("Failed to log credit consumption audit: #{inspect(reason)}")
      end
    end)

    conn
  end

  defp record_usage_async(conn, workspace, event_type) do
    # Record usage in background to not block the request
    Task.start(fn ->
      metadata = %{
        user_id:
          case Map.get(conn.assigns, :current_user) do
            nil -> nil
            user -> user.id
          end,
        api_key_id:
          case Map.get(conn.assigns, :current_api_key) do
            nil -> nil
            api_key -> api_key.id
          end,
        ip_address: get_peer_ip(conn),
        user_agent: get_req_header(conn, "user-agent") |> List.first(),
        request_id: conn.assigns[:request_id] || Logger.metadata()[:request_id]
      }

      case Billing.record_usage(workspace, event_type, metadata) do
        {:ok, _} ->
          :ok

        {:error, reason} ->
          Logger.error("Failed to record usage: #{inspect(reason)}")
      end
    end)

    conn
  end

  defp get_peer_ip(conn) do
    forwarded_for = get_req_header(conn, "x-forwarded-for") |> List.first()

    if forwarded_for do
      forwarded_for
      |> String.split(",")
      |> List.first()
      |> String.trim()
    else
      case :inet.peername(conn.adapter |> elem(1) |> elem(0)) do
        {:ok, {ip, _port}} -> :inet.ntoa(ip) |> to_string()
        _ -> "unknown"
      end
    end
  end
end
