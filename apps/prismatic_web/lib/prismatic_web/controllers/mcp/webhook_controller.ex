defmodule PrismaticWeb.MCP.WebhookController do
  @moduledoc """
  Webhook controller for MCP context sync notifications.

  Receives POST requests from `scripts/ai_context_sync.sh` (Project Synapse)
  when AI context files are updated after commits. Broadcasts the event
  via MCP PubSub for real-time coordination.

  ## Endpoint

      POST /webhooks/mcp/context-sync

  ## Payload

      {
        "event": "ai_context_updated",
        "target": "claude" | "gemini",
        "timestamp": "2026-02-18T22:00:00Z"
      }
  """

  use PrismaticWeb, :controller

  require Logger

  @spec handle_webhook(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def handle_webhook(conn, params) do
    event_type = Map.get(params, "event", "unknown")
    target = Map.get(params, "target", "unknown")
    timestamp = Map.get(params, "timestamp", DateTime.utc_now() |> DateTime.to_iso8601())

    Logger.info("[MCP Webhook] Context sync: event=#{event_type} target=#{target}")

    broadcast_context_update(event_type, target, timestamp)

    conn
    |> put_status(200)
    |> json(%{received: true, event: event_type, target: target})
  end

  defp broadcast_context_update(event_type, target, timestamp) do
    try do
      Prismatic.MCP.PubSub.broadcast_coordination(:ai_context_updated, %{
        event: event_type,
        target: target,
        timestamp: timestamp
      })
    rescue
      e ->
        Logger.warning("[MCP Webhook] PubSub broadcast failed: #{inspect(e)}")
    end
  end
end
