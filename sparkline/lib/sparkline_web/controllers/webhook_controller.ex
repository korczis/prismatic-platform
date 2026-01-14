defmodule SparklineWeb.WebhookController do
  @moduledoc """
  Controller for handling payment provider webhooks.
  """
  use SparklineWeb, :controller

  # alias Sparkline.Billing
  alias Sparkline.Billing.{BillingAudit, AIADContracts}
  alias Sparkline.{WebhookEvent, Repo}

  require Logger

  @doc """
  Handles Dodo payment provider webhooks with proper signature verification.
  """
  def dodo(conn, params) do
    # Get the raw body for signature verification (must be exact bytes)
    raw_body = conn.assigns[:raw_body] || Jason.encode!(params)

    # Collect all relevant headers for Dodo webhook verification
    headers = %{
      "webhook-id" => get_req_header(conn, "webhook-id") |> List.first(),
      "webhook-timestamp" => get_req_header(conn, "webhook-timestamp") |> List.first(),
      "webhook-signature" => get_req_header(conn, "webhook-signature") |> List.first()
    }

    event_id = headers["webhook-id"] || params["event_id"]

    # Check if this webhook event was already processed (idempotency)
    case check_webhook_processed(event_id, "dodo") do
      {:already_processed, _result} ->
        # Return success without side effects
        Logger.info(
          "Dodo webhook event #{event_id} already processed - returning cached response"
        )

        conn
        |> put_status(:ok)
        |> json(%{received: true})

      :not_processed ->
        # Process the webhook with proper signature verification
        with {:ok, _result} <- process_dodo_webhook(raw_body, headers),
             {:ok, _audit} <- log_webhook_received(conn, params, "dodo"),
             :ok <- mark_webhook_processed(event_id, "dodo") do
          conn
          |> put_status(:ok)
          |> json(%{received: true})
        else
          {:error, :invalid_signature} ->
            Logger.warning("Invalid Dodo webhook signature")

            conn
            |> put_status(:bad_request)
            |> json(%{error: "Invalid signature"})

          {:error, reason} ->
            Logger.error("Failed to process Dodo webhook: #{inspect(reason)}")

            conn
            |> put_status(:internal_server_error)
            |> json(%{error: "Processing failed"})
        end

      {:error, reason} ->
        Logger.error("Failed to check webhook idempotency: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Idempotency check failed"})
    end
  end

  @doc """
  Generic webhook endpoint for AIAD integrations.
  """
  def aiad(conn, params) do
    event_type = params["event_type"] || params["type"]
    workspace_id = params["workspace_id"]

    # Validate against AIAD contract schemas
    schema =
      case event_type do
        "analysis" <> _ -> AIADContracts.analysis_event_schema()
        "billing" <> _ -> AIADContracts.billing_event_schema()
        _ -> AIADContracts.webhook_notification_schema()
      end

    with {:ok, validated_data} <- AIADContracts.validate(params, schema),
         {:ok, _audit} <- log_webhook_received(conn, validated_data, "aiad") do
      # Emit event for internal processing
      broadcast_aiad_event(workspace_id, event_type, validated_data)

      conn
      |> put_status(:accepted)
      |> json(%{
        status: "accepted",
        event_id: params["event_id"] || Ecto.UUID.generate()
      })
    else
      {:error, validation_errors} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: "Schema validation failed",
          details: validation_errors
        })
    end
  end

  @doc """
  Health check endpoint for webhook service.
  """
  def health(conn, _params) do
    conn
    |> put_status(:ok)
    |> json(%{
      status: "healthy",
      service: "webhook_processor",
      timestamp: DateTime.utc_now()
    })
  end

  # Private functions

  defp process_dodo_webhook(raw_body, headers) do
    provider =
      Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

    # Use the new signature verification method
    provider.process_webhook(raw_body, headers)
  end

  defp log_webhook_received(conn, params, source) do
    workspace_id = params["workspace_id"] || extract_workspace_id(params)

    attrs = %{
      workspace_id: workspace_id,
      event_type: "webhook.received",
      timestamp: DateTime.utc_now(),
      details: %{
        source: source,
        event_type: params["event_type"] || params["type"],
        payload_size: byte_size(Jason.encode!(params))
      },
      metadata: %{
        ip_address: get_peer_ip(conn),
        user_agent: get_req_header(conn, "user-agent") |> List.first()
      }
    }

    case workspace_id do
      nil ->
        Logger.warning("Webhook received without workspace_id")
        {:ok, nil}

      _ ->
        %BillingAudit{}
        |> BillingAudit.changeset(attrs)
        |> Sparkline.Repo.insert()
    end
  end

  defp get_peer_ip(conn) do
    case get_req_header(conn, "x-forwarded-for") do
      [forwarded | _] ->
        # Take the first IP from the forwarded list
        forwarded |> String.split(",") |> List.first() |> String.trim()

      [] ->
        # Fall back to remote_ip
        conn.remote_ip |> :inet.ntoa() |> List.to_string()
    end
  end

  defp extract_workspace_id(params) do
    # Try to extract workspace_id from nested data structures
    cond do
      params["data"]["workspace_id"] -> params["data"]["workspace_id"]
      params["object"]["workspace_id"] -> params["object"]["workspace_id"]
      params["metadata"]["workspace_id"] -> params["metadata"]["workspace_id"]
      true -> nil
    end
  end

  defp broadcast_aiad_event(workspace_id, event_type, data) do
    Phoenix.PubSub.broadcast(
      Sparkline.PubSub,
      "aiad:#{workspace_id}",
      {:aiad_event, event_type, data}
    )
  end

  # Webhook idempotency functions

  defp check_webhook_processed(event_id, provider) do
    import Ecto.Query

    case event_id do
      nil ->
        Logger.warning("Webhook received without event_id - cannot check idempotency")
        :not_processed

      _ ->
        query =
          from(w in WebhookEvent,
            where: w.event_id == ^event_id and w.provider == ^provider
          )

        case Repo.one(query) do
          nil -> :not_processed
          webhook_event -> {:already_processed, webhook_event}
        end
    end
  rescue
    e ->
      Logger.error("Error checking webhook idempotency: #{inspect(e)}")
      {:error, e}
  end

  defp mark_webhook_processed(event_id, provider) do
    case event_id do
      nil ->
        Logger.warning("Cannot mark webhook as processed - no event_id")
        # Don't fail the webhook processing
        :ok

      _ ->
        webhook_event = WebhookEvent.new(event_id, provider)

        case Repo.insert(webhook_event) do
          {:ok, _} ->
            :ok

          {:error, %Ecto.Changeset{errors: [event_id: {"has already been taken", _}]}} ->
            # Race condition - event was marked by another process
            Logger.info("Webhook event #{event_id} already marked as processed")
            :ok

          {:error, reason} ->
            Logger.error("Failed to mark webhook as processed: #{inspect(reason)}")
            {:error, reason}
        end
    end
  rescue
    e ->
      Logger.error("Error marking webhook as processed: #{inspect(e)}")
      {:error, e}
  end
end
