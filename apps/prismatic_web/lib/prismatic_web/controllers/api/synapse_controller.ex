# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.API.SynapseController do
  @moduledoc """
  Receives AI context file update notifications and broadcasts them via CrossDomainPubSub.
  """
  use PrismaticWeb, :controller

  alias PrismaticWeb.CrossDomainPubSub

  require Logger

  @doc """
  Receives a notification that an AI context file has been updated
  and broadcasts this event to the entire platform via CrossDomainPubSub.
  """
  def context_update(conn, %{"target" => target, "timestamp" => timestamp} = _params) do
    Logger.info("[Project Synapse] Received context update notification for target: #{target}")

    event_payload = %{
      type: :ai_context_updated,
      target: target,
      timestamp: timestamp,
      source: "Project Synapse Hook"
    }

    # Broadcast the event to the :ai domain for other parts of the system to consume.
    CrossDomainPubSub.broadcast_ai(event_payload)

    Logger.info("[Project Synapse] Broadcasted :ai_context_updated event for target: #{target}")

    # Send a 204 No Content response to acknowledge successful receipt.
    send_resp(conn, 204, "")
  end

  def context_update(conn, _params) do
    Logger.error("[Project Synapse] Received invalid context update payload.")

    conn
    |> put_status(:bad_request)
    |> json(%{error: "Invalid payload. Missing 'target' or 'timestamp'."})
  end
end
