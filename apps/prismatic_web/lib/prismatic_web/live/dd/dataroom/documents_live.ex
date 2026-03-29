# OTEL:NO_LOGGING_OK - UI display LiveView, telemetry emitted via PrismaticDd.Dataroom backend
defmodule PrismaticWeb.DD.Dataroom.DocumentsLive do
  @moduledoc """
  DD Dataroom Document Checklist - view and manage documents by category.

  Route: /hub/dd/dataroom/:deal_id/documents
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Dataroom
  alias PrismaticDd.Schemas.DataroomDocument

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Documents")
     |> assign(:filter_category, nil)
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

        {:noreply, load_data(socket, deal)}
    end
  rescue
    e in [RuntimeError, ArgumentError, DBConnection.ConnectionError] ->
      Logger.warning("#{__MODULE__} handle_params failed: #{Exception.message(e)}")
      {:noreply, push_navigate(socket, to: ~p"/hub/dd/dataroom")}
  end

  @impl true
  def handle_event("filter_category", %{"category" => ""}, socket) do
    {:noreply, socket |> assign(:filter_category, nil) |> reload_documents()}
  end

  @impl true
  def handle_event("filter_category", %{"category" => cat}, socket) do
    {:noreply, socket |> assign(:filter_category, cat) |> reload_documents()}
  end

  @impl true
  def handle_event("filter_status", %{"status" => ""}, socket) do
    {:noreply, socket |> assign(:filter_status, nil) |> reload_documents()}
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    {:noreply, socket |> assign(:filter_status, status) |> reload_documents()}
  end

  @impl true
  def handle_event("change_status", %{"doc_id" => doc_id, "status" => new_status}, socket) do
    case Dataroom.get_document(doc_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Document not found")}

      doc ->
        case Dataroom.change_document_status(doc, new_status, actor: "seller_admin") do
          {:ok, _updated} ->
            {:noreply, reload_documents(socket)}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_info({:document_registered, _}, socket), do: {:noreply, reload_documents(socket)}
  def handle_info({:document_updated, _}, socket), do: {:noreply, reload_documents(socket)}
  def handle_info({:document_status_changed, _}, socket), do: {:noreply, reload_documents(socket)}
  def handle_info(_msg, socket), do: {:noreply, socket}

  defp load_data(socket, deal) do
    docs = Dataroom.list_documents(deal.id)
    completion = Dataroom.completion_by_category(deal.id)
    overall = Dataroom.overall_completion(deal.id)

    socket
    |> assign(:deal, deal)
    |> assign(:page_title, "#{deal.name} - Documents")
    |> assign(:documents, docs)
    |> assign(:completion, completion)
    |> assign(:overall, overall)
  end

  defp reload_documents(socket) do
    deal_id = socket.assigns.deal.id
    cat = socket.assigns.filter_category
    status = socket.assigns.filter_status

    opts = Enum.reject([category: cat, status: status], fn {_k, v} -> is_nil(v) end)
    docs = Dataroom.list_documents(deal_id, opts)
    completion = Dataroom.completion_by_category(deal_id)
    overall = Dataroom.overall_completion(deal_id)

    socket
    |> assign(:documents, docs)
    |> assign(:completion, completion)
    |> assign(:overall, overall)
  end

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
        <span class="text-gray-500 dark:text-gray-400">Documents</span>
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
            class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium border-b-2 border-blue-600 text-blue-600 dark:text-blue-400 dark:border-blue-400 whitespace-nowrap"
          >
            Documents
          </.link>
          <.link
            navigate={~p"/hub/dd/dataroom/#{@deal.id}/qa"}
            class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-gray-500 hover:text-gray-700 hover:border-b-2 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-200 whitespace-nowrap"
          >
            Q&A
          </.link>
        </nav>
      </div>

      <div class="flex items-center justify-between mb-6">
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Document Checklist</h1>
        <div class="flex items-center gap-3 text-sm">
          <span class="text-gray-500 dark:text-gray-400">
            {@overall.complete}/{@overall.total} complete ({@overall.pct_complete}%)
          </span>
        </div>
      </div>

      <%!-- Filters --%>
      <div class="flex gap-3 mb-4">
        <select
          phx-change="filter_category"
          name="category"
          class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg p-2 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
        >
          <option value="">All Categories</option>
          <%= for cat <- DataroomDocument.categories() do %>
            <option value={cat} selected={@filter_category == cat}>{String.capitalize(cat)}</option>
          <% end %>
        </select>
        <select
          phx-change="filter_status"
          name="status"
          class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg p-2 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
        >
          <option value="">All Statuses</option>
          <%= for st <- DataroomDocument.statuses() do %>
            <option value={st} selected={@filter_status == st}>
              {String.replace(st, "_", " ") |> String.capitalize()}
            </option>
          <% end %>
        </select>
      </div>

      <%!-- Document Table --%>
      <div class="overflow-x-auto">
        <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <th scope="col" class="px-4 py-3">Title</th>
              <th scope="col" class="px-4 py-3">Category</th>
              <th scope="col" class="px-4 py-3">Status</th>
              <th scope="col" class="px-4 py-3">Responsible</th>
              <th scope="col" class="px-4 py-3">Deadline</th>
              <th scope="col" class="px-4 py-3">Actions</th>
            </tr>
          </thead>
          <tbody>
            <%= for doc <- @documents do %>
              <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                <td class="px-4 py-3">
                  <div>
                    <p class="font-medium text-gray-900 dark:text-white">{doc.title}</p>
                    <%= if doc.title_local do %>
                      <p class="text-xs text-gray-400">{doc.title_local}</p>
                    <% end %>
                  </div>
                </td>
                <td class="px-4 py-3 capitalize">{doc.category}</td>
                <td class="px-4 py-3">
                  <span class={"px-2 py-0.5 text-xs font-medium rounded " <> doc_status_class(doc.status)}>
                    {String.replace(doc.status, "_", " ")}
                  </span>
                </td>
                <td class="px-4 py-3">{doc.responsible_person || "-"}</td>
                <td class="px-4 py-3">
                  <%= if doc.deadline do %>
                    <span class={
                      if Date.compare(doc.deadline, Date.utc_today()) == :lt && doc.status not in ~w(approved uploaded),
                        do: "text-red-600 font-medium",
                        else: ""
                    }>
                      {doc.deadline}
                    </span>
                  <% else %>
                    -
                  <% end %>
                </td>
                <td class="px-4 py-3">
                  <select
                    phx-change="change_status"
                    name="status"
                    phx-value-doc_id={doc.id}
                    class="bg-gray-50 border border-gray-300 text-xs rounded-lg p-1 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                  >
                    <%= for st <- DataroomDocument.statuses() do %>
                      <option value={st} selected={doc.status == st}>{String.replace(st, "_", " ")}</option>
                    <% end %>
                  </select>
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>

      <%= if @documents == [] do %>
        <div class="p-8 text-center text-gray-400">No documents match the current filters.</div>
      <% end %>
    </div>
    """
  end

  defp doc_status_class(status) do
    case status do
      "missing" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      "requested" -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
      "in_progress" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      "uploaded" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      "under_review" -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
      "approved" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "expired" -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end
end
