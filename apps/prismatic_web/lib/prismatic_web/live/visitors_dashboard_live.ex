defmodule PrismaticWeb.VisitorsDashboardLive do
  @moduledoc """
  HAWKEYE-7 Real-Time Visitor Intelligence Dashboard

  LiveView dashboard for monitoring website visitors with:
  - Real-time visitor list with role inference
  - Epistemic confidence indicators
  - Progressive enrichment visualization
  - PubSub updates for live data streaming
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Endpoint
  alias Phoenix.PubSub
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, VisitorInference}

  import Ecto.Query
  require Logger

  @impl true
  def mount(_params, session, socket) do
    # Get customer_id from session or use default for demo
    customer_id = get_customer_id(session)

    if connected?(socket) do
      # Subscribe to real-time updates for this customer
      topic = "visitor_intelligence:customer_#{customer_id}"
      PubSub.subscribe(Prismatic.PubSub, topic)
    end

    # Fetch initial visitor data
    visitors = fetch_visitors(customer_id)

    {:ok,
     socket
     |> assign(:customer_id, customer_id)
     |> assign(:visitors, visitors)
     |> assign(:selected_visitor, nil)
     |> assign(:loading, false)
     |> assign(:page_title, "Visitor Intelligence Dashboard")}
  end

  @impl true
  def handle_params(params, _url, socket) do
    # Handle visitor selection from URL params
    selected_id = params["session_id"]

    selected_visitor =
      if selected_id do
        Enum.find(socket.assigns.visitors, fn v -> v.session_id == selected_id end)
      else
        nil
      end

    {:noreply, assign(socket, :selected_visitor, selected_visitor)}
  end

  @impl true
  def handle_event("select_visitor", %{"session-id" => session_id}, socket) do
    # Update URL params when visitor selected
    {:noreply, push_patch(socket, to: ~p"/dashboard/visitors?session_id=#{session_id}")}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    # Manual refresh button
    customer_id = socket.assigns.customer_id
    visitors = fetch_visitors(customer_id)

    {:noreply,
     socket
     |> assign(:visitors, visitors)
     |> put_flash(:info, "Visitor list refreshed")}
  end

  # Real-time PubSub event handlers

  @impl true
  def handle_info({:session_created, %{session_id: session_id} = payload}, socket) do
    # New visitor session created - add to list in "analyzing" state
    new_visitor = %{
      session_id: session_id,
      company: "Analyzing...",
      domain: payload[:domain] || "unknown",
      role: nil,
      confidence: 0,
      status: :analyzing,
      created_at: DateTime.utc_now(),
      last_seen: DateTime.utc_now()
    }

    visitors = [new_visitor | socket.assigns.visitors] |> Enum.take(50)

    {:noreply, assign(socket, :visitors, visitors)}
  end

  @impl true
  def handle_info({:company_identified, %{session_id: session_id} = payload}, socket) do
    # Company identified - update visitor
    visitors = update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
      %{visitor |
        company: payload[:company_name] || "Unknown Company",
        domain: payload[:domain] || visitor.domain,
        status: :enriching
      }
    end)

    {:noreply, assign(socket, :visitors, visitors)}
  end

  @impl true
  def handle_info({:role_inferred, %{session_id: session_id} = payload}, socket) do
    # Role inference complete - update with confidence
    visitors = update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
      %{visitor |
        role: payload[:role],
        confidence: payload[:confidence] || 0,
        status: :complete
      }
    end)

    {:noreply, assign(socket, :visitors, visitors)}
  end

  @impl true
  def handle_info({:inference_complete, %{session_id: session_id} = payload}, socket) do
    # Final inference update with all enrichment data
    visitors = update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
      %{visitor |
        role: payload[:role],
        confidence: payload[:confidence] || 0,
        company: payload[:company_name] || visitor.company,
        domain: payload[:domain] || visitor.domain,
        status: :complete,
        epistemic_status: payload[:epistemic_status] || :high_confidence
      }
    end)

    {:noreply, assign(socket, :visitors, visitors)}
  end

  # Private helper functions

  defp get_customer_id(session) do
    # Get customer ID from session
    # For demo purposes, we'll use a test customer ID
    session["customer_id"] || session["user_id"] || "test_customer_123"
  end

  defp fetch_visitors(customer_id) do
    # Fetch visitors directly from database
    try do
      # Query recent sessions with inferences
      visitors =
        from(s in VisitorSession,
          where: s.customer_id == ^customer_id,
          left_join: i in VisitorInference, on: i.session_id == s.session_id,
          order_by: [desc: s.inserted_at],
          limit: 50,
          select: %{
            session_id: s.session_id,
            company: s.company_name,
            domain: s.domain,
            role: i.role,
            confidence: i.confidence,
            epistemic_status: i.epistemic_status,
            created_at: s.inserted_at,
            last_seen: s.updated_at,
            status:
              fragment(
                "CASE WHEN ? IS NOT NULL THEN 'complete'
                      WHEN ? IS NOT NULL THEN 'enriching'
                      ELSE 'analyzing' END",
                i.role,
                s.company_name
              )
          }
        )
        |> Repo.all()
        |> Enum.map(&format_visitor/1)

      visitors
    rescue
      error ->
        Logger.error("Failed to fetch visitors: #{inspect(error)}")
        # Return demo data for development
        [
          %{
            session_id: "sess_demo_1",
            company: "Acme Corp",
            domain: "acme-corp.com",
            role: "VP Engineering",
            confidence: 0.89,
            status: :complete,
            epistemic_status: :high_confidence,
            created_at: DateTime.utc_now() |> DateTime.add(-300, :second),
            last_seen: DateTime.utc_now() |> DateTime.add(-60, :second)
          },
          %{
            session_id: "sess_demo_2",
            company: "TechStartup Inc",
            domain: "techstartup.io",
            role: "CTO",
            confidence: 0.75,
            status: :complete,
            epistemic_status: :medium_confidence,
            created_at: DateTime.utc_now() |> DateTime.add(-600, :second),
            last_seen: DateTime.utc_now() |> DateTime.add(-120, :second)
          }
        ]
    end
  end

  defp format_visitor(visitor) do
    %{
      session_id: visitor.session_id,
      company: visitor.company || "Unknown Company",
      domain: visitor.domain || "unknown",
      role: visitor.role,
      confidence: visitor.confidence || 0,
      status: parse_status(visitor.status),
      epistemic_status: parse_epistemic_status(visitor.epistemic_status),
      created_at: visitor.created_at || DateTime.utc_now(),
      last_seen: visitor.last_seen || visitor.created_at || DateTime.utc_now()
    }
  end

  defp parse_status("complete"), do: :complete
  defp parse_status("enriching"), do: :enriching
  defp parse_status("analyzing"), do: :analyzing
  defp parse_status(_), do: :analyzing

  defp parse_epistemic_status(nil), do: :unknown
  defp parse_epistemic_status(status) when is_atom(status), do: status
  defp parse_epistemic_status(status) when is_binary(status) do
    String.to_existing_atom(status)
  rescue
    _ -> :unknown
  end


  defp update_visitor_in_list(visitors, session_id, update_fn) do
    Enum.map(visitors, fn visitor ->
      if visitor.session_id == session_id do
        update_fn.(visitor)
      else
        visitor
      end
    end)
  end

  defp confidence_color(confidence) when confidence >= 0.80, do: "green"
  defp confidence_color(confidence) when confidence >= 0.50, do: "yellow"
  defp confidence_color(confidence) when confidence > 0, do: "red"
  defp confidence_color(_), do: "gray"

  defp confidence_badge_classes(confidence) do
    color = confidence_color(confidence)

    case color do
      "green" -> "bg-green-100 text-green-800"
      "yellow" -> "bg-yellow-100 text-yellow-800"
      "red" -> "bg-red-100 text-red-800"
      _ -> "bg-gray-100 text-gray-800"
    end
  end

  defp format_time_ago(datetime) do
    now = DateTime.utc_now()
    diff_seconds = DateTime.diff(now, datetime, :second)

    cond do
      diff_seconds < 60 -> "Just now"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)} min ago"
      diff_seconds < 86400 -> "#{div(diff_seconds, 3600)} hours ago"
      true -> "#{div(diff_seconds, 86400)} days ago"
    end
  end

  defp status_icon(status) do
    case status do
      :complete -> "✓"
      :enriching -> "⟳"
      :analyzing -> "◌"
      :failed -> "✗"
      _ -> "?"
    end
  end
end