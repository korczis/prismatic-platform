defmodule Hawkeye.Billing.LimitEvents do
  @moduledoc """
  PubSub event emitter for billing limit violations.

  Handles emission of billing-related events to notify the UI and other systems
  about limit violations. Ensures tracking continues uninterrupted while
  providing real-time notifications for upgrade prompts and feature flags.

  ## Event Types

  - `{:billing_limit_exceeded, :visitors, metadata}` - Visitor limit exceeded
  - `{:billing_limit_approaching, :visitors, metadata}` - Visitor limit at 80%+
  - `{:billing_limit_restored, :visitors, metadata}` - Back under limit after violation

  ## Broadcast Topics

  - `"billing:\#{workspace_id}"` - Per-workspace events
  - `"billing:global"` - System-wide events

  ## Integration Points

  - UI may show upgrade banners
  - Feature flags may disable enrichment
  - Tracking continues uninterrupted
  - Admin notifications for monitoring

  ## Examples

      # Limit exceeded event
      LimitEvents.emit_limit_exceeded(workspace_id, :visitors, %{
        used: 2100,
        limit: 2000,
        tier: "starter",
        exceeded_by: 100
      })

      # Approaching limit warning
      LimitEvents.emit_approaching_limit(workspace_id, :visitors, %{
        used: 1800,
        limit: 2000,
        percentage_used: 90.0
      })

  """

  require Logger

  @type workspace_id :: binary()
  @type limit_type :: :visitors | :enrichments | :api_calls
  @type event_metadata :: map()

  @doc """
  Emits billing limit exceeded event.

  Notifies the system that a workspace has exceeded their billing limit.
  This is purely informational - tracking continues uninterrupted.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace
  - limit_type: Type of limit exceeded (:visitors, :enrichments, etc.)
  - metadata: Additional context about the violation

  ## Examples

      LimitEvents.emit_limit_exceeded("ws_123", :visitors, %{
        used: 2100,
        limit: 2000,
        tier: "starter",
        exceeded_by: 100,
        year_month: "2025-12"
      })

  """
  @spec emit_limit_exceeded(workspace_id(), limit_type(), event_metadata()) :: :ok
  def emit_limit_exceeded(workspace_id, limit_type, metadata) do
    event = {:billing_limit_exceeded, limit_type, metadata}

    Logger.warning("[LimitEvents] Billing limit exceeded",
      workspace_id: workspace_id,
      limit_type: limit_type,
      used: metadata[:used],
      limit: metadata[:limit],
      exceeded_by: metadata[:exceeded_by]
    )

    # Broadcast to workspace-specific topic
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "billing:#{workspace_id}",
      event
    )

    # Broadcast to global billing topic for admin monitoring
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "billing:global",
      {event, workspace_id}
    )

    :ok
  end

  @doc """
  Emits billing limit approaching event.

  Notifies the system that a workspace is approaching their billing limit.
  Used for proactive upgrade prompts at 80% threshold.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace
  - limit_type: Type of limit approaching (:visitors, :enrichments, etc.)
  - metadata: Additional context about the usage

  ## Examples

      LimitEvents.emit_approaching_limit("ws_123", :visitors, %{
        used: 1800,
        limit: 2000,
        percentage_used: 90.0,
        tier: "starter",
        year_month: "2025-12"
      })

  """
  @spec emit_approaching_limit(workspace_id(), limit_type(), event_metadata()) :: :ok
  def emit_approaching_limit(workspace_id, limit_type, metadata) do
    event = {:billing_limit_approaching, limit_type, metadata}

    Logger.info("[LimitEvents] Billing limit approaching",
      workspace_id: workspace_id,
      limit_type: limit_type,
      used: metadata[:used],
      limit: metadata[:limit],
      percentage_used: metadata[:percentage_used]
    )

    # Broadcast to workspace-specific topic
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "billing:#{workspace_id}",
      event
    )

    # Broadcast to global billing topic for admin monitoring
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "billing:global",
      {event, workspace_id}
    )

    :ok
  end

  @doc """
  Emits billing limit restored event.

  Notifies the system that a workspace has returned to within their billing limit
  after previously exceeding it. Used to clear warnings and banners.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace
  - limit_type: Type of limit restored (:visitors, :enrichments, etc.)
  - metadata: Additional context about the restoration

  ## Examples

      LimitEvents.emit_limit_restored("ws_123", :visitors, %{
        used: 1900,
        limit: 2000,
        tier: "starter",
        year_month: "2025-12"
      })

  """
  @spec emit_limit_restored(workspace_id(), limit_type(), event_metadata()) :: :ok
  def emit_limit_restored(workspace_id, limit_type, metadata) do
    event = {:billing_limit_restored, limit_type, metadata}

    Logger.info("[LimitEvents] Billing limit restored",
      workspace_id: workspace_id,
      limit_type: limit_type,
      used: metadata[:used],
      limit: metadata[:limit]
    )

    # Broadcast to workspace-specific topic
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "billing:#{workspace_id}",
      event
    )

    # Broadcast to global billing topic for admin monitoring
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "billing:global",
      {event, workspace_id}
    )

    :ok
  end

  @doc """
  Subscribes to billing events for a specific workspace.

  Used by LiveView processes to receive real-time billing limit notifications.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace

  ## Examples

      # In a LiveView mount/3
      LimitEvents.subscribe_workspace("ws_123")

      # Handle events in handle_info/2
      def handle_info({:billing_limit_exceeded, :visitors, metadata}, socket) do
        # Show upgrade banner
        {:noreply, put_flash(socket, :warning, "Visitor limit exceeded!")}
      end

  """
  @spec subscribe_workspace(workspace_id()) :: :ok
  def subscribe_workspace(workspace_id) do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "billing:#{workspace_id}")
  end

  @doc """
  Subscribes to global billing events for admin monitoring.

  Used by admin dashboards to monitor billing violations across all workspaces.

  ## Examples

      # In admin LiveView
      LimitEvents.subscribe_global()

      # Handle events in handle_info/2
      def handle_info({{:billing_limit_exceeded, :visitors, metadata}, workspace_id}, socket) do
        # Update admin dashboard
        {:noreply, assign(socket, :violations, [violation | socket.assigns.violations])}
      end

  """
  @spec subscribe_global() :: :ok
  def subscribe_global do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "billing:global")
  end

  @doc """
  Unsubscribes from billing events for a specific workspace.

  ## Parameters

  - workspace_id: Binary UUID identifying the workspace

  """
  @spec unsubscribe_workspace(workspace_id()) :: :ok
  def unsubscribe_workspace(workspace_id) do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "billing:#{workspace_id}")
  end

  @doc """
  Unsubscribes from global billing events.

  """
  @spec unsubscribe_global() :: :ok
  def unsubscribe_global do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "billing:global")
  end

  # Helper function to ensure consistent metadata structure
  @spec _normalize_metadata(event_metadata(), workspace_id(), limit_type()) :: event_metadata()
  defp _normalize_metadata(metadata, workspace_id, limit_type) do
    Map.merge(metadata, %{
      workspace_id: workspace_id,
      limit_type: limit_type,
      timestamp: DateTime.utc_now(),
      event_source: "hawkeye.billing.limit_events"
    })
  end
end