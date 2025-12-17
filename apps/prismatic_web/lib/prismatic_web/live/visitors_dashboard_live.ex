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

  import Ecto.Query

  alias Phoenix.PubSub
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Schemas.VisitorInference
  alias PrismaticVisitorIntelligence.Schemas.VisitorSession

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
    socket =
      socket
      |> assign(:customer_id, customer_id)
      |> assign(:visitors, [])
      |> assign(:selected_visitor, nil)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:show_company_panel, true)
      |> assign(:show_role_panel, true)
      |> assign(:page_title, "Visitor Intelligence Dashboard")
      |> load_visitors()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    # Handle visitor selection from URL params
    selected_id = params["session_id"]

    selected_visitor =
      if selected_id do
        Enum.find(socket.assigns.visitors, fn v -> v.session_id == selected_id end)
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
    # Manual refresh button with loading state
    {:noreply,
     socket
     |> assign(:loading, true)
     |> assign(:error, nil)
     |> load_visitors()
     |> put_flash(:info, "Visitor list refreshed")}
  end

  @impl true
  def handle_event("toggle_company_panel", _params, socket) do
    {:noreply, Phoenix.Component.update(socket, :show_company_panel, &(!&1))}
  end

  @impl true
  def handle_event("toggle_role_panel", _params, socket) do
    {:noreply, Phoenix.Component.update(socket, :show_role_panel, &(!&1))}
  end

  @impl true
  def handle_event("retry_load", _params, socket) do
    {:noreply,
     socket
     |> assign(:loading, true)
     |> assign(:error, nil)
     |> load_visitors()}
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
      visitors =
        update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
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
        page_url: Map.get(payload, :page_url, nil),
        ip_address: Map.get(payload, :ip_address, nil),
        created_at: Map.get(payload, :timestamp, DateTime.utc_now()),
        last_seen: Map.get(payload, :timestamp, DateTime.utc_now()),
        # For CSS transitions
        transition_state: "gray"
      }

      # Add to top of list, keep only 50 most recent
      visitors = Enum.take([new_visitor | socket.assigns.visitors], 50)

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
    Logger.debug("[HAWKEYE-9] Company identified event: #{session_id} - #{Map.get(payload, :company_name, nil)}")

    visitors =
      update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
        %{
          visitor
          | company: Map.get(payload, :company_name, "Unknown Company"),
            domain: Map.get(payload, :domain, visitor.domain),
            company_type: Map.get(payload, :company_type, nil),
            network: Map.get(payload, :network, nil),
            status: :enriching,
            # For CSS transitions
            transition_state: "yellow",
            last_seen: Map.get(payload, :timestamp, DateTime.utc_now())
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
    Logger.debug("[HAWKEYE-9] Candidates enriched event: #{session_id} - #{Map.get(payload, :candidates_count, 0)} candidates")

    visitors =
      update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
        %{
          visitor
          | candidates_count: Map.get(payload, :candidates_count, 0),
            status: :enriching,
            enrichment_progress: "people_data",
            last_seen: Map.get(payload, :timestamp, DateTime.utc_now())
        }
      end)

    # Update selected visitor if it matches
    selected_visitor =
      if socket.assigns.selected_visitor && socket.assigns.selected_visitor.session_id == session_id do
        updated = Enum.find(visitors, fn v -> v.session_id == session_id end)
        Map.put(updated || socket.assigns.selected_visitor, :candidates, Map.get(payload, :candidates, []))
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
    role = Map.get(payload, :role)
    confidence_pct = round(Map.get(payload, :confidence, 0) * 100)

    Logger.debug(
      "[HAWKEYE-9] Role inferred event: #{session_id} - #{role} (#{confidence_pct}%)"
    )

    visitors =
      update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
        %{
          visitor
          | role: Map.get(payload, :role, nil),
            confidence: Map.get(payload, :confidence, 0),
            epistemic_status: Map.get(payload, :epistemic_status, :unknown),
            is_decision_maker: Map.get(payload, :is_decision_maker, false),
            status: :complete,
            # For CSS transitions
            transition_state: "green",
            last_seen: Map.get(payload, :timestamp, DateTime.utc_now())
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

    full_data = Map.get(payload, :data, %{})

    visitors =
      update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
        %{
          visitor
          | role: Map.get(full_data, :primary_role, visitor.role),
            confidence: Map.get(full_data, :confidence, visitor.confidence),
            company: Map.get(full_data, :company_name, visitor.company),
            domain: Map.get(full_data, :domain, visitor.domain),
            epistemic_status: Map.get(full_data, :epistemic_status, visitor.epistemic_status),
            is_decision_maker: Map.get(full_data, :is_decision_maker, visitor.is_decision_maker),
            status: :complete,
            # Final green state
            transition_state: "green",
            inference_completed: true,
            last_seen: Map.get(payload, :timestamp, DateTime.utc_now())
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

    update_data = Map.get(payload, :update, %{})

    visitors =
      update_visitor_in_list(socket.assigns.visitors, session_id, fn visitor ->
        visitor
        |> Map.merge(update_data)
        |> Map.put(:last_seen, Map.get(payload, :timestamp, DateTime.utc_now()))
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
  def handle_info({:visitors_loaded, visitors}, socket) do
    {:noreply,
     socket
     |> assign(:visitors, visitors)
     |> assign(:loading, false)
     |> assign(:error, nil)}
  end

  @impl true
  def handle_info({:visitors_error, reason}, socket) do
    error_message =
      case reason do
        :network_error -> "Network error. Please check your connection and try again."
        :rate_limited -> "Rate limit exceeded. Please wait a moment before refreshing."
        :invalid_session -> "Invalid session. Please log in again."
        _ -> "An unexpected error occurred. Please try again."
      end

    {:noreply,
     socket
     |> assign(:loading, false)
     |> assign(:error, error_message)
     |> put_flash(:error, error_message)}
  end

  @impl true
  def handle_info({:load_visitors_async, customer_id}, socket) do
    # fetch_visitors always returns {:ok, visitors} now
    {:ok, visitors} = fetch_visitors(customer_id)

    {:noreply,
     socket
     |> assign(:visitors, visitors)
     |> assign(:loading, false)
     |> assign(:error, nil)}
  end

  # Private helper functions

  defp load_visitors(socket) do
    customer_id = socket.assigns.customer_id

    # Schedule async loading with Process.send_after for non-blocking behavior
    Process.send_after(self(), {:load_visitors_async, customer_id}, 500)

    socket
  end

  defp get_customer_id(session) do
    # Get customer ID from session with fallback to configured demo ID
    session["customer_id"] ||
      session["user_id"] ||
      Application.get_env(:prismatic_web, :demo_customer_id, "demo_customer")
  end

  # Fetch visitors directly from database
  # Query recent sessions with inferences
  defp fetch_visitors(customer_id) do
    visitors =
      from(s in VisitorSession,
        where: s.customer_id == ^customer_id,
        left_join: i in VisitorInference,
        on: i.session_id == s.session_id,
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

    {:ok, visitors}
  rescue
    error ->
      Logger.error("Failed to fetch visitors: #{inspect(error)}")
      # Return demo data for development
      {:ok, get_demo_visitors()}
  end

  defp get_demo_visitors do
    [
      %{
        session_id: "sess_demo_1",
        company: "Acme Corp",
        domain: "acme-corp.com",
        company_industry: "Technology",
        company_size: "500-1000",
        company_logo: nil,
        linkedin_url: "https://linkedin.com/company/acme-corp",
        role: "VP Engineering",
        confidence: 0.89,
        status: :complete,
        epistemic_status: :high_confidence,
        epistemic_quality: 0.92,
        gdpr_article_22: true,
        inference_reasoning:
          "High behavioral match with engineering leadership patterns. Multiple visits to technical documentation and pricing pages indicate decision-making authority.",
        inference_sources: [
          "Behavioral pattern analysis (12 page views)",
          "Company profile matching (500+ employees, Tech sector)",
          "Time spent on technical documentation (>15 minutes)",
          "Decision-maker indicators (pricing page access)"
        ],
        data_sources: ["Hunter.io", "PeopleDataLabs", "Clearbit"],
        created_at: DateTime.add(DateTime.utc_now(), -300, :second),
        last_seen: DateTime.add(DateTime.utc_now(), -60, :second)
      },
      %{
        session_id: "sess_demo_2",
        company: "TechStartup Inc",
        domain: "techstartup.io",
        company_industry: "SaaS",
        company_size: "50-100",
        company_logo: nil,
        linkedin_url: "https://linkedin.com/company/techstartup",
        role: "CTO",
        confidence: 0.75,
        status: :complete,
        epistemic_status: :medium_confidence,
        epistemic_quality: 0.78,
        gdpr_article_22: true,
        inference_reasoning:
          "Moderate confidence based on startup profile and technical engagement patterns. Limited data points but consistent with C-level technical leadership.",
        inference_sources: [
          "Startup ecosystem indicators",
          "Technical content engagement (API docs)",
          "Company size match (<100 employees)"
        ],
        data_sources: ["Hunter.io", "Lusha"],
        created_at: DateTime.add(DateTime.utc_now(), -600, :second),
        last_seen: DateTime.add(DateTime.utc_now(), -120, :second)
      },
      %{
        session_id: "sess_demo_3",
        company: "Enterprise Solutions Ltd",
        domain: "enterprise-solutions.com",
        company_industry: "Enterprise Software",
        company_size: "10000+",
        role: nil,
        confidence: 0.45,
        status: :enriching,
        epistemic_status: :abstained,
        abstention_state: :insufficient_confidence,
        created_at: DateTime.add(DateTime.utc_now(), -900, :second),
        last_seen: DateTime.add(DateTime.utc_now(), -180, :second)
      }
    ]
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
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)} hours ago"
      true -> "#{div(diff_seconds, 86_400)} days ago"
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
