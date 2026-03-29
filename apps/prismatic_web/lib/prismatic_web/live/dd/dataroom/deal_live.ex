# OTEL:NO_LOGGING_OK - UI display LiveView, telemetry emitted via PrismaticDd.Dataroom backend
defmodule PrismaticWeb.DD.Dataroom.DealLive do
  @moduledoc """
  DD Dataroom Deal Detail - shows deal overview with document checklist,
  Q&A summary, and activity feed.

  Route: /hub/dd/dataroom/:deal_id
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Dataroom
  alias PrismaticDd.Dataroom.Activity
  alias PrismaticDd.Schemas.Deal

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Deal Detail")}
  end

  @impl true
  def handle_params(%{"deal_id" => deal_id}, _uri, socket) do
    case Dataroom.get_deal(deal_id) do
      nil ->
        {:noreply,
         socket
         |> put_flash(:error, "Deal not found")
         |> push_navigate(to: ~p"/hub/dd/dataroom")}

      deal ->
        if connected?(socket) do
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:dataroom:#{deal_id}")
        end

        completion = Dataroom.completion_by_category(deal_id)
        overall = Dataroom.overall_completion(deal_id)
        stats = Dataroom.deal_stats(deal_id)
        events = Activity.list_events(deal_id, limit: 20)

        {:noreply,
         socket
         |> assign(:page_title, deal.name)
         |> assign(:deal, deal)
         |> assign(:completion, completion)
         |> assign(:overall, overall)
         |> assign(:stats, stats)
         |> assign(:events, events)}
    end
  rescue
    e in [RuntimeError, ArgumentError, DBConnection.ConnectionError] ->
      Logger.warning("#{__MODULE__} handle_params failed: #{Exception.message(e)}")
      {:noreply, push_navigate(socket, to: ~p"/hub/dd/dataroom")}
  end

  @impl true
  def handle_event("advance_phase", _params, socket) do
    case Dataroom.advance_phase(socket.assigns.deal, actor: "seller_admin") do
      {:ok, updated_deal} ->
        {:noreply,
         socket
         |> assign(:deal, updated_deal)
         |> put_flash(:info, "Phase advanced to #{updated_deal.phase}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Cannot advance phase: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_info({:deal_updated, deal}, socket) do
    {:noreply, assign(socket, :deal, deal)}
  end

  @impl true
  def handle_info({:deal_phase_changed, deal}, socket) do
    {:noreply, assign(socket, :deal, deal)}
  end

  @impl true
  def handle_info({:document_registered, _doc}, socket) do
    reload_stats(socket)
  end

  @impl true
  def handle_info({:document_status_changed, _doc}, socket) do
    reload_stats(socket)
  end

  @impl true
  def handle_info({:question_received, _q}, socket) do
    reload_stats(socket)
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  defp reload_stats(socket) do
    deal_id = socket.assigns.deal.id
    completion = Dataroom.completion_by_category(deal_id)
    overall = Dataroom.overall_completion(deal_id)
    stats = Dataroom.deal_stats(deal_id)
    events = Activity.list_events(deal_id, limit: 20)

    {:noreply,
     socket
     |> assign(:completion, completion)
     |> assign(:overall, overall)
     |> assign(:stats, stats)
     |> assign(:events, events)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-7xl mx-auto">
      <%!-- Header --%>
      <div class="flex items-center justify-between mb-6">
        <div>
          <div class="flex items-center gap-2 mb-1">
            <.link navigate={~p"/hub/dd/dataroom"} class="text-sm text-blue-600 hover:underline dark:text-blue-400">
              Dataroom
            </.link>
            <span class="text-gray-400">/</span>
            <h1 class="text-2xl font-bold text-gray-900 dark:text-white">{@deal.name}</h1>
          </div>
          <%= if @deal.target_entity_name do %>
            <p class="text-sm text-gray-500 dark:text-gray-400">Target: {@deal.target_entity_name}</p>
          <% end %>
        </div>
        <div class="flex items-center gap-3">
          <span class={"px-3 py-1 text-sm font-medium rounded " <> phase_class(@deal.phase)}>
            {String.replace(@deal.phase, "_", " ") |> String.capitalize()}
          </span>
          <%= if Deal.next_phase(@deal.phase) do %>
            <button
              phx-click="advance_phase"
              class="px-3 py-1.5 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:ring-blue-300"
            >
              Advance Phase
            </button>
          <% end %>
        </div>
      </div>

      <%!-- Tab Navigation --%>
      <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
        <nav class="flex space-x-1 overflow-x-auto" aria-label="Deal sections">
          <.link
            navigate={~p"/hub/dd/dataroom/#{@deal.id}"}
            class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium border-b-2 border-blue-600 text-blue-600 dark:text-blue-400 dark:border-blue-400 whitespace-nowrap"
          >
            Overview
          </.link>
          <.link
            navigate={~p"/hub/dd/dataroom/#{@deal.id}/documents"}
            class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-700 hover:border-b-2 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-200 whitespace-nowrap"
          >
            Documents
            <span class="px-1.5 py-0.5 text-xs bg-gray-100 text-gray-600 rounded dark:bg-gray-700 dark:text-gray-300">
              {@overall.complete}/{@overall.total}
            </span>
          </.link>
          <.link
            navigate={~p"/hub/dd/dataroom/#{@deal.id}/qa"}
            class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-700 hover:border-b-2 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-200 whitespace-nowrap"
          >
            Q&A
            <span class="px-1.5 py-0.5 text-xs bg-gray-100 text-gray-600 rounded dark:bg-gray-700 dark:text-gray-300">
              {Map.get(@stats.questions, :pending, 0)} pending
            </span>
          </.link>
        </nav>
      </div>

      <%!-- Overall Progress --%>
      <div class="grid grid-cols-1 gap-4 mb-6 md:grid-cols-4">
        <div class="p-4 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
          <p class="text-sm text-gray-500 dark:text-gray-400">Documents</p>
          <p class="text-2xl font-bold text-gray-900 dark:text-white">{@overall.complete}/{@overall.total}</p>
          <div class="w-full bg-gray-200 rounded-full h-2 mt-2 dark:bg-gray-700">
            <div class="bg-blue-600 h-2 rounded-full" style={"width: #{@overall.pct_complete}%"}></div>
          </div>
          <p class="text-xs text-gray-400 mt-1">{@overall.pct_complete}% complete</p>
        </div>
        <div class="p-4 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
          <p class="text-sm text-gray-500 dark:text-gray-400">Missing</p>
          <p class="text-2xl font-bold text-red-600 dark:text-red-400">{@overall.missing}</p>
          <p class="text-xs text-gray-400 mt-1">documents to provide</p>
        </div>
        <div class="p-4 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
          <p class="text-sm text-gray-500 dark:text-gray-400">Overdue</p>
          <p class="text-2xl font-bold text-orange-600 dark:text-orange-400">{@overall.overdue}</p>
          <p class="text-xs text-gray-400 mt-1">past deadline</p>
        </div>
        <div class="p-4 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
          <p class="text-sm text-gray-500 dark:text-gray-400">Q&A Pending</p>
          <p class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">{Map.get(@stats.questions, :pending, 0)}</p>
          <p class="text-xs text-gray-400 mt-1">of {Map.get(@stats.questions, :total, 0)} total</p>
        </div>
      </div>

      <div class="grid grid-cols-1 gap-6 lg:grid-cols-3">
        <%!-- Category Completion --%>
        <div class="lg:col-span-2">
          <div class="p-4 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
            <div class="flex items-center justify-between mb-4">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Document Checklist</h2>
              <.link
                navigate={~p"/hub/dd/dataroom/#{@deal.id}/documents"}
                class="text-sm text-blue-600 hover:underline dark:text-blue-400"
              >
                View All
              </.link>
            </div>
            <div class="space-y-3">
              <%= for {category, metrics} <- Enum.sort_by(@completion, fn {_k, v} -> -v.pct_complete end) do %>
                <div class="flex items-center gap-3">
                  <span class="w-24 text-sm font-medium text-gray-700 dark:text-gray-300 capitalize">{category}</span>
                  <div class="flex-1">
                    <div class="w-full bg-gray-200 rounded-full h-2.5 dark:bg-gray-700">
                      <div
                        class={"h-2.5 rounded-full " <> completion_color(metrics.pct_complete)}
                        style={"width: #{metrics.pct_complete}%"}
                      >
                      </div>
                    </div>
                  </div>
                  <span class="text-sm text-gray-500 dark:text-gray-400 w-16 text-right">
                    {metrics.complete}/{metrics.total}
                  </span>
                </div>
              <% end %>
            </div>
          </div>

          <%!-- Quick Links --%>
          <div class="mt-4 grid grid-cols-2 gap-3">
            <.link
              navigate={~p"/hub/dd/dataroom/#{@deal.id}/documents"}
              class="p-4 text-center bg-white border border-gray-200 rounded-lg hover:bg-gray-50 dark:bg-gray-800 dark:border-gray-700 dark:hover:bg-gray-700"
            >
              <p class="text-sm font-medium text-gray-900 dark:text-white">Documents</p>
              <p class="text-xs text-gray-500 dark:text-gray-400">Manage checklist</p>
            </.link>
            <.link
              navigate={~p"/hub/dd/dataroom/#{@deal.id}/qa"}
              class="p-4 text-center bg-white border border-gray-200 rounded-lg hover:bg-gray-50 dark:bg-gray-800 dark:border-gray-700 dark:hover:bg-gray-700"
            >
              <p class="text-sm font-medium text-gray-900 dark:text-white">Q&A Queue</p>
              <p class="text-xs text-gray-500 dark:text-gray-400">Questions & answers</p>
            </.link>
          </div>
        </div>

        <%!-- Activity Feed --%>
        <div class="p-4 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
          <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">Activity</h2>
          <div class="space-y-3 max-h-96 overflow-y-auto">
            <%= for event <- @events do %>
              <div class="flex gap-2 text-sm">
                <span class="flex-shrink-0 w-2 h-2 mt-1.5 rounded-full bg-blue-500"></span>
                <div>
                  <p class="text-gray-700 dark:text-gray-300">
                    <span class="font-medium">{event.actor || "system"}</span>
                    {event_description(event)}
                  </p>
                  <p class="text-xs text-gray-400">{Calendar.strftime(event.inserted_at, "%m-%d %H:%M")}</p>
                </div>
              </div>
            <% end %>
            <%= if @events == [] do %>
              <p class="text-sm text-gray-400">No activity yet</p>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp phase_class(phase) do
    case phase do
      "preparation" -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
      "dataroom_live" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      "qa_active" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      "negotiation" -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
      "signing" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "closing" -> "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp completion_color(pct) when pct >= 80, do: "bg-green-600"
  defp completion_color(pct) when pct >= 50, do: "bg-yellow-500"
  defp completion_color(_), do: "bg-red-500"

  defp event_description(event) do
    case event.event_type do
      "deal_created" -> "created this deal"
      "deal_phase_changed" -> "advanced phase to #{get_in(event.details, ["to_phase"]) || "?"}"
      "document_registered" -> "registered document: #{get_in(event.details, ["title"]) || "?"}"
      "document_status_changed" -> "changed document status to #{get_in(event.details, ["to_status"]) || "?"}"
      "question_received" -> "received question ##{get_in(event.details, ["question_number"]) || "?"}"
      "draft_created" -> "created answer draft"
      "draft_approved" -> "approved answer draft"
      "draft_rejected" -> "rejected answer draft"
      "draft_submitted_for_review" -> "submitted draft for review"
      _ -> String.replace(event.event_type, "_", " ")
    end
  end
end
