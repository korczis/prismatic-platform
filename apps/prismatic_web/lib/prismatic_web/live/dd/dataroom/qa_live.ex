# OTEL:NO_LOGGING_OK - UI display LiveView, telemetry emitted via PrismaticDd.Dataroom backend
defmodule PrismaticWeb.DD.Dataroom.QALive do
  @moduledoc """
  DD Dataroom Q&A Queue - lists buyer questions and their status.

  Route: /hub/dd/dataroom/:deal_id/qa
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Dataroom
  alias PrismaticDd.Schemas.DataroomDocument
  alias PrismaticDd.Schemas.QAQuestion

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Q&A")
     |> assign(:show_new_question, false)
     |> assign(:filter_status, nil)}
  end

  @impl true
  def handle_params(%{"deal_id" => deal_id}, _uri, socket) do
    case Dataroom.get_deal(deal_id) do
      nil ->
        {:noreply, push_navigate(socket, to: ~p"/hub/dd/dataroom")}

      deal ->
        if connected?(socket) do
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:dataroom:#{deal_id}")
        end

        questions = Dataroom.list_questions(deal_id)

        {:noreply,
         socket
         |> assign(:deal, deal)
         |> assign(:page_title, "#{deal.name} - Q&A")
         |> assign(:questions, questions)}
    end
  rescue
    e in [RuntimeError, ArgumentError, DBConnection.ConnectionError] ->
      Logger.warning("#{__MODULE__} handle_params failed: #{Exception.message(e)}")
      {:noreply, push_navigate(socket, to: ~p"/hub/dd/dataroom")}
  end

  @impl true
  def handle_event("toggle_new_question", _params, socket) do
    {:noreply, assign(socket, :show_new_question, !socket.assigns.show_new_question)}
  end

  @impl true
  def handle_event("create_question", params, socket) do
    deal_id = socket.assigns.deal.id

    attrs = %{
      deal_id: deal_id,
      question_text: Map.get(params, "question_text", ""),
      category: Map.get(params, "category", "legal"),
      priority: Map.get(params, "priority", "medium"),
      source: "manual"
    }

    case Dataroom.receive_question(attrs, actor: "seller_admin") do
      {:ok, _question} ->
        questions = Dataroom.list_questions(deal_id)

        {:noreply,
         socket
         |> assign(:questions, questions)
         |> assign(:show_new_question, false)
         |> put_flash(:info, "Question added to queue")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("filter_status", %{"status" => ""}, socket) do
    questions = Dataroom.list_questions(socket.assigns.deal.id)
    {:noreply, socket |> assign(:filter_status, nil) |> assign(:questions, questions)}
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    questions = Dataroom.list_questions(socket.assigns.deal.id, status: status)
    {:noreply, socket |> assign(:filter_status, status) |> assign(:questions, questions)}
  end

  @impl true
  def handle_info({:question_received, _}, socket) do
    questions = Dataroom.list_questions(socket.assigns.deal.id)
    {:noreply, assign(socket, :questions, questions)}
  end

  @impl true
  def handle_info({:question_updated, _}, socket) do
    questions = Dataroom.list_questions(socket.assigns.deal.id)
    {:noreply, assign(socket, :questions, questions)}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-7xl mx-auto">
      <%!-- Breadcrumb --%>
      <div class="flex items-center gap-2 mb-4 text-sm">
        <.link navigate={~p"/hub/dd/dataroom"} class="text-blue-600 hover:underline dark:text-blue-400">Dataroom</.link>
        <span class="text-gray-400">/</span>
        <.link navigate={~p"/hub/dd/dataroom/#{@deal.id}"} class="text-blue-600 hover:underline dark:text-blue-400">
          {@deal.name}
        </.link>
        <span class="text-gray-400">/</span>
        <span class="text-gray-500 dark:text-gray-400">Q&A</span>
      </div>

      <%!-- Tab Navigation --%>
      <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
        <nav class="flex space-x-1 overflow-x-auto" aria-label="Deal sections">
          <.link
            navigate={~p"/hub/dd/dataroom/#{@deal.id}"}
            class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-700 hover:border-b-2 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-200 whitespace-nowrap"
          >
            Overview
          </.link>
          <.link
            navigate={~p"/hub/dd/dataroom/#{@deal.id}/documents"}
            class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-700 hover:border-b-2 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-200 whitespace-nowrap"
          >
            Documents
          </.link>
          <.link
            navigate={~p"/hub/dd/dataroom/#{@deal.id}/qa"}
            class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium border-b-2 border-blue-600 text-blue-600 dark:text-blue-400 dark:border-blue-400 whitespace-nowrap"
          >
            Q&A
          </.link>
        </nav>
      </div>

      <div class="flex items-center justify-between mb-6">
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Q&A Queue</h1>
        <button
          phx-click="toggle_new_question"
          class="px-4 py-2 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:ring-blue-300"
        >
          Add Question
        </button>
      </div>

      <%= if @show_new_question do %>
        <div class="p-6 mb-6 bg-white border border-gray-200 rounded-lg shadow dark:bg-gray-800 dark:border-gray-700">
          <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">New Question</h2>
          <form phx-submit="create_question" class="space-y-4">
            <div>
              <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Question Text *</label>
              <textarea
                name="question_text"
                rows="3"
                required
                class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              ></textarea>
            </div>
            <div class="grid grid-cols-2 gap-4">
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Category</label>
                <select
                  name="category"
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg p-2.5 w-full dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                >
                  <%= for cat <- DataroomDocument.categories() do %>
                    <option value={cat}>{String.capitalize(cat)}</option>
                  <% end %>
                </select>
              </div>
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Priority</label>
                <select
                  name="priority"
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg p-2.5 w-full dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                >
                  <%= for p <- QAQuestion.priorities() do %>
                    <option value={p}>{String.capitalize(p)}</option>
                  <% end %>
                </select>
              </div>
            </div>
            <div class="flex gap-2">
              <button
                type="submit"
                class="px-4 py-2 text-sm font-medium text-white bg-green-700 rounded-lg hover:bg-green-800"
              >
                Add Question
              </button>
              <button
                type="button"
                phx-click="toggle_new_question"
                class="px-4 py-2 text-sm font-medium text-gray-900 bg-white border border-gray-200 rounded-lg hover:bg-gray-100 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600"
              >
                Cancel
              </button>
            </div>
          </form>
        </div>
      <% end %>

      <%!-- Filters --%>
      <div class="flex gap-3 mb-4">
        <select
          phx-change="filter_status"
          name="status"
          class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg p-2 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
        >
          <option value="">All Statuses</option>
          <%= for st <- QAQuestion.statuses() do %>
            <option value={st} selected={@filter_status == st}>
              {String.replace(st, "_", " ") |> String.capitalize()}
            </option>
          <% end %>
        </select>
      </div>

      <%!-- Question List --%>
      <div class="space-y-3">
        <%= for q <- @questions do %>
          <.link
            navigate={~p"/hub/dd/dataroom/#{@deal.id}/qa/#{q.id}"}
            class="block p-4 bg-white border border-gray-200 rounded-lg hover:bg-gray-50 dark:bg-gray-800 dark:border-gray-700 dark:hover:bg-gray-700"
          >
            <div class="flex items-start justify-between">
              <div class="flex-1">
                <div class="flex items-center gap-2 mb-1">
                  <span class="text-sm font-medium text-gray-500 dark:text-gray-400">#{q.question_number}</span>
                  <span class={"px-2 py-0.5 text-xs font-medium rounded " <> priority_class(q.priority)}>
                    {q.priority}
                  </span>
                  <span class="px-2 py-0.5 text-xs font-medium rounded bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300 capitalize">
                    {q.category}
                  </span>
                </div>
                <p class="text-sm text-gray-900 dark:text-white line-clamp-2">{q.question_text}</p>
              </div>
              <div class="flex flex-col items-end gap-1 ml-4">
                <span class={"px-2 py-0.5 text-xs font-medium rounded " <> q_status_class(q.status)}>
                  {String.replace(q.status, "_", " ")}
                </span>
                <%= if q.assigned_to do %>
                  <span class="text-xs text-gray-400">{q.assigned_to}</span>
                <% end %>
              </div>
            </div>
          </.link>
        <% end %>
      </div>

      <%= if @questions == [] do %>
        <div class="p-8 text-center text-gray-400">No questions in the queue.</div>
      <% end %>
    </div>
    """
  end

  defp priority_class(priority) do
    case priority do
      "critical" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      "high" -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
      "medium" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      "low" -> "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300"
      _ -> "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp q_status_class(status) do
    case status do
      "new" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      "in_progress" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      "draft_ready" -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
      "under_review" -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
      "approved" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "sent" -> "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"
      "closed" -> "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300"
      _ -> "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300"
    end
  end
end
