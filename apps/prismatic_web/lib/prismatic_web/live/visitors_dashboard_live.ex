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

  # Real-time PubSub event handlers - HAWKEYE-9 Implementation

  @impl true
  def handle_info({:session_created, %{session_id: session_id} = payload}, socket) do
    # 1. New visitor session created - add to list in "analyzing" state
    Logger.debug("[HAWKEYE-9] Session created event: #{session_id}")

    # Check if session already exists (avoid duplicates)
    existing = Enum.find(socket.assigns.visitors, fn v -> v.session_id == session_id end)

    if existing do
      # Session already exists, just update last_seen
      visitors = update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
        %{visitor | last_seen: DateTime.utc_now()}
      end)
      {:noreply, assign(socket, :visitors, visitors)}
    else
      # Create new visitor entry with gray state
      new_visitor = %{
        session_id: session_id,
        company: "Detecting...",
        domain: "unknown",
        role: nil,
        confidence: 0,
        status: :analyzing,
        epistemic_status: :unknown,
        page_url: payload[:page_url],
        ip_address: payload[:ip_address],
        created_at: payload[:timestamp] || DateTime.utc_now(),
        last_seen: payload[:timestamp] || DateTime.utc_now(),
        transition_state: "gray" # For CSS transitions
      }

      # Add to top of list, keep only 50 most recent
      visitors = [new_visitor | socket.assigns.visitors] |> Enum.take(50)

      # If this is the selected visitor, update it
      selected_visitor =
        if socket.assigns.selected_visitor && socket.assigns.selected_visitor.session_id == session_id do
          new_visitor
        else
          socket.assigns.selected_visitor
        end

      {:noreply,
       socket
       |> assign(:visitors, visitors)
       |> assign(:selected_visitor, selected_visitor)}
    end
  end

  @impl true
  def handle_info({:company_identified, %{session_id: session_id} = payload}, socket) do
    # 2. Company identified - transition to yellow state
    Logger.debug("[HAWKEYE-9] Company identified event: #{session_id} - #{payload[:company_name]}")

    visitors = update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
      %{visitor |
        company: payload[:company_name] || "Unknown Company",
        domain: payload[:domain] || visitor.domain,
        company_type: payload[:company_type],
        network: payload[:network],
        status: :enriching,
        transition_state: "yellow", # For CSS transitions
        last_seen: payload[:timestamp] || DateTime.utc_now()
      }
    end)

    # Update selected visitor if it matches
    selected_visitor =
      if socket.assigns.selected_visitor && socket.assigns.selected_visitor.session_id == session_id do
        Enum.find(visitors, fn v -> v.session_id == session_id end)
      else
        socket.assigns.selected_visitor
      end

    {:noreply,
     socket
     |> assign(:visitors, visitors)
     |> assign(:selected_visitor, selected_visitor)}
  end

  @impl true
  def handle_info({:candidates_enriched, %{session_id: session_id} = payload}, socket) do
    # 3. People data fetched - update with candidate count
    Logger.debug("[HAWKEYE-9] Candidates enriched event: #{session_id} - #{payload[:candidates_count]} candidates")

    visitors = update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
      %{visitor |
        candidates_count: payload[:candidates_count],
        status: :enriching,
        enrichment_progress: "people_data",
        last_seen: payload[:timestamp] || DateTime.utc_now()
      }
    end)

    # Update selected visitor if it matches
    selected_visitor =
      if socket.assigns.selected_visitor && socket.assigns.selected_visitor.session_id == session_id do
        updated = Enum.find(visitors, fn v -> v.session_id == session_id end)
        Map.put(updated || socket.assigns.selected_visitor, :candidates, payload[:candidates])
      else
        socket.assigns.selected_visitor
      end

    {:noreply,
     socket
     |> assign(:visitors, visitors)
     |> assign(:selected_visitor, selected_visitor)}
  end

  @impl true
  def handle_info({:role_inferred, %{session_id: session_id} = payload}, socket) do
    # 4. Role hypothesis generated - transition toward green state
    Logger.debug("[HAWKEYE-9] Role inferred event: #{session_id} - #{payload[:role]} (#{round((payload[:confidence] || 0) * 100)}%)")

    visitors = update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
      %{visitor |
        role: payload[:role],
        confidence: payload[:confidence] || 0,
        epistemic_status: payload[:epistemic_status] || :unknown,
        is_decision_maker: payload[:is_decision_maker] || false,
        status: :complete,
        transition_state: "green", # For CSS transitions
        last_seen: payload[:timestamp] || DateTime.utc_now()
      }
    end)

    # Update selected visitor if it matches
    selected_visitor =
      if socket.assigns.selected_visitor && socket.assigns.selected_visitor.session_id == session_id do
        Enum.find(visitors, fn v -> v.session_id == session_id end)
      else
        socket.assigns.selected_visitor
      end

    {:noreply,
     socket
     |> assign(:visitors, visitors)
     |> assign(:selected_visitor, selected_visitor)}
  end

  @impl true
  def handle_info({:inference_completed, %{session_id: session_id} = payload}, socket) do
    # 5. Full profile ready - complete green state
    Logger.debug("[HAWKEYE-9] Inference completed event: #{session_id}")

    full_data = payload[:data] || %{}

    visitors = update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
      %{visitor |
        role: full_data[:primary_role] || visitor.role,
        confidence: full_data[:confidence] || visitor.confidence,
        company: full_data[:company_name] || visitor.company,
        domain: full_data[:domain] || visitor.domain,
        epistemic_status: full_data[:epistemic_status] || visitor.epistemic_status,
        is_decision_maker: full_data[:is_decision_maker] || visitor.is_decision_maker,
        status: :complete,
        transition_state: "green", # Final green state
        inference_completed: true,
        last_seen: payload[:timestamp] || DateTime.utc_now()
      }
    end)

    # Update selected visitor if it matches
    selected_visitor =
      if socket.assigns.selected_visitor && socket.assigns.selected_visitor.session_id == session_id do
        Enum.find(visitors, fn v -> v.session_id == session_id end)
      else
        socket.assigns.selected_visitor
      end

    {:noreply,
     socket
     |> assign(:visitors, visitors)
     |> assign(:selected_visitor, selected_visitor)}
  end

  @impl true
  def handle_info({:session_updated, %{session_id: session_id} = payload}, socket) do
    # 6. Any profile change - incremental update
    Logger.debug("[HAWKEYE-9] Session updated event: #{session_id}")

    update_data = payload[:update] || %{}

    visitors = update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
      Map.merge(visitor, update_data)
      |> Map.put(:last_seen, payload[:timestamp] || DateTime.utc_now())
    end)

    # Update selected visitor if it matches
    selected_visitor =
      if socket.assigns.selected_visitor && socket.assigns.selected_visitor.session_id == session_id do
        Enum.find(visitors, fn v -> v.session_id == session_id end)
      else
        socket.assigns.selected_visitor
      end

    {:noreply,
     socket
     |> assign(:visitors, visitors)
     |> assign(:selected_visitor, selected_visitor)}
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