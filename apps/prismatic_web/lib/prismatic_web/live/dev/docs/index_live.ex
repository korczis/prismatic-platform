defmodule PrismaticWeb.DevTools.Docs.IndexLive do
  @moduledoc """
  Documentation browser for the Prismatic Platform.

  Production-ready documentation viewer with:
  - Real-time documentation generation
  - Interactive module browser
  - Full-text search across all documentation
  - Syntax highlighting for code examples
  - Navigation breadcrumbs and filtering
  - Live updates via PubSub
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DevToolsComponents

  alias PrismaticWeb.DevTools.DocBrowser

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "doc_browser_updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "doc_generation_progress")
    end

    apps = DocBrowser.list_apps()
    status = DocBrowser.get_generation_status()

    socket =
      socket
      |> assign(:page_title, "Documentation Browser")
      |> assign(:apps, apps)
      |> assign(:generation_status, status)
      |> assign(:selected_app, nil)
      |> assign(:search_query, "")
      |> assign(:search_results, [])
      |> assign(:filter_status, "all")
      |> assign(:sort_by, "name")
      |> assign(:loading, false)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"app" => app_name}, _uri, socket) do
    app_docs = DocBrowser.get_app_docs(app_name)

    socket =
      socket
      |> assign(:selected_app, app_name)
      |> assign(:app_docs, app_docs)
      |> assign(:page_title, "Documentation - #{app_name}")

    {:noreply, socket}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :selected_app, nil)}
  end

  @impl true
  def handle_event("search", %{"search" => %{"query" => query}}, socket) do
    results =
      if query == "" do
        []
      else
        DocBrowser.search_docs(query)
      end

    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:search_results, results)

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_change", %{"filter" => filter}, socket) do
    {:noreply, assign(socket, :filter_status, filter)}
  end

  @impl true
  def handle_event("sort_change", %{"sort" => sort_by}, socket) do
    {:noreply, assign(socket, :sort_by, sort_by)}
  end

  @impl true
  def handle_event("regenerate_all", _params, socket) do
    DocBrowser.regenerate_docs()

    socket =
      socket
      |> assign(:loading, true)
      |> put_flash(:info, "Documentation regeneration started...")

    {:noreply, socket}
  end

  @impl true
  def handle_event("regenerate_app", %{"app" => app_name}, socket) do
    DocBrowser.regenerate_app_docs(app_name)

    socket = put_flash(socket, :info, "Regenerating documentation for #{app_name}...")

    {:noreply, socket}
  end

  @impl true
  def handle_event("clear_search", _params, socket) do
    socket =
      socket
      |> assign(:search_query, "")
      |> assign(:search_results, [])

    {:noreply, socket}
  end

  @impl true
  def handle_info({:doc_browser_updates, data}, socket) do
    socket =
      socket
      |> assign(:apps, data.apps)
      |> assign(:generation_status, data.generation_status)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:doc_generation_progress, status}, socket) do
    loading = status.status == :generating

    socket =
      socket
      |> assign(:generation_status, status)
      |> assign(:loading, loading)

    # Show completion flash when generation finishes
    socket =
      if not loading and socket.assigns.loading do
        put_flash(socket, :info, "Documentation generation completed!")
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 py-8">
      <.dev_breadcrumb items={breadcrumb_items(@selected_app)} />
      
    <!-- Header with Actions -->
      <div class="flex justify-between items-center mb-8">
        <div>
          <h1 class="text-3xl font-bold text-white mb-2">
            <%= if @selected_app do %>
              {@selected_app} Documentation
            <% else %>
              Documentation Browser
            <% end %>
          </h1>
          <p class="text-gray-400">
            <%= if @selected_app do %>
              Browsing documentation for {@selected_app}
            <% else %>
              Explore platform documentation with real-time generation
            <% end %>
          </p>
        </div>

        <div class="flex space-x-3">
          <button
            type="button"
            phx-click="regenerate_all"
            disabled={@generation_status.status == :generating}
            class="px-4 py-2 bg-indigo-600 hover:bg-indigo-700 disabled:bg-gray-600 text-white rounded-lg flex items-center space-x-2"
          >
            <.icon name="hero-arrow-path" class="w-4 h-4" />
            <span>
              {if @generation_status.status == :generating, do: "Generating...", else: "Regenerate All"}
            </span>
          </button>

          <%= if @selected_app do %>
            <.link navigate="/dev/docs" class="px-4 py-2 bg-gray-700 hover:bg-gray-600 text-white rounded-lg">
              ← Back to Apps
            </.link>
          <% end %>
        </div>
      </div>
      
    <!-- Generation Progress -->
      <%= if @generation_status.status == :generating do %>
        <div class="mb-6 p-4 bg-gray-800 border border-gray-700 rounded-lg">
          <div class="flex items-center space-x-4">
            <div class="animate-spin">
              <.icon name="hero-arrow-path" class="w-5 h-5 text-indigo-400" />
            </div>
            <div class="flex-1">
              <p class="text-white font-medium">
                Generating documentation
                <%= if @generation_status.current_app do %>
                  for {@generation_status.current_app}
                <% end %>
              </p>
              <div class="mt-2 bg-gray-700 rounded-full h-2">
                <div
                  class="bg-indigo-600 h-2 rounded-full transition-all duration-300"
                  style={"width: #{@generation_status.progress}%"}
                >
                </div>
              </div>
              <p class="text-sm text-gray-400 mt-1">
                {Float.round(@generation_status.progress, 1)}% complete
              </p>
            </div>
          </div>
        </div>
      <% end %>

      <%= if @selected_app do %>
        <!-- App Documentation View -->
        <.render_app_docs app={@selected_app} docs={@app_docs} />
      <% else %>
        <!-- Apps Overview -->
        <.render_apps_overview
          apps={@apps}
          search_query={@search_query}
          search_results={@search_results}
          filter_status={@filter_status}
          sort_by={@sort_by}
        />
      <% end %>
    </div>
    """
  end

  # Private render functions

  defp render_apps_overview(assigns) do
    ~H"""
    <!-- Search and Filters -->
    <div class="mb-6 space-y-4">
      <form phx-change="search" phx-submit="search" class="flex space-x-4">
        <div class="flex-1">
          <input
            type="search"
            name="search[query]"
            value={@search_query}
            placeholder="Search across all documentation..."
            class="w-full px-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white placeholder-gray-400 focus:ring-2 focus:ring-indigo-500 focus:border-transparent"
          />
        </div>
        <%= if @search_query != "" do %>
          <button
            type="button"
            phx-click="clear_search"
            class="px-4 py-2 bg-gray-700 hover:bg-gray-600 text-white rounded-lg"
          >
            Clear
          </button>
        <% end %>
      </form>

      <div class="flex space-x-4">
        <select
          name="filter"
          phx-change="filter_change"
          class="px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white"
        >
          <option value="all" selected={@filter_status == "all"}>All Apps</option>
          <option value="ready" selected={@filter_status == "ready"}>Ready</option>
          <option value="generating" selected={@filter_status == "generating"}>Generating</option>
        </select>

        <select
          name="sort"
          phx-change="sort_change"
          class="px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white"
        >
          <option value="name" selected={@sort_by == "name"}>Sort by Name</option>
          <option value="modules" selected={@sort_by == "modules"}>Sort by Module Count</option>
          <option value="status" selected={@sort_by == "status"}>Sort by Status</option>
        </select>
      </div>
    </div>

    <!-- Search Results -->
    <%= if @search_query != "" and length(@search_results) > 0 do %>
      <div class="mb-8">
        <h2 class="text-xl font-semibold text-white mb-4">
          Search Results ({length(@search_results)})
        </h2>
        <div class="space-y-3">
          <%= for result <- @search_results do %>
            <.link
              navigate={"/dev/docs/#{result.app}?module=#{result.module}"}
              class="block p-4 bg-gray-800 border border-gray-700 rounded-lg hover:border-gray-600 transition-colors"
            >
              <div class="flex items-start space-x-4">
                <.icon name="hero-document-text" class="w-5 h-5 text-indigo-400 mt-0.5 flex-shrink-0" />
                <div class="flex-1">
                  <h3 class="font-medium text-white">
                    {result.title} <span class="text-gray-400">({result.type})</span>
                  </h3>
                  <p class="text-sm text-gray-400 mt-1">
                    {result.app} • {result.module}
                  </p>
                  <p class="text-gray-300 mt-2 line-clamp-2">
                    {result.doc}
                  </p>
                </div>
              </div>
            </.link>
          <% end %>
        </div>
      </div>
    <% end %>

    <!-- Apps Grid -->
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
      <%= for app <- filtered_sorted_apps(@apps, @filter_status, @sort_by) do %>
        <.link
          navigate={"/dev/docs/#{app.app}"}
          class="block p-6 bg-gray-800 border border-gray-700 rounded-lg hover:border-gray-600 transition-colors group"
        >
          <div class="flex items-start space-x-4">
            <div class="p-2 bg-indigo-600 rounded-lg group-hover:bg-indigo-500 transition-colors">
              <.icon name="hero-book-open" class="w-6 h-6 text-white" />
            </div>
            <div class="flex-1">
              <h3 class="font-semibold text-white group-hover:text-indigo-300 transition-colors">
                {app.app}
              </h3>
              <p class="text-sm text-gray-400 mt-1">
                {length(app.modules)} modules
              </p>
              <div class="mt-2">
                <%= if app.status == :ready do %>
                  <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800">
                    <.icon name="hero-check-circle" class="w-3 h-3 mr-1" /> Ready
                  </span>
                <% else %>
                  <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-yellow-100 text-yellow-800">
                    <.icon name="hero-clock" class="w-3 h-3 mr-1" /> Generating
                  </span>
                <% end %>
              </div>
            </div>
            <button
              type="button"
              phx-click="regenerate_app"
              phx-value-app={app.app}
              class="p-2 text-gray-400 hover:text-white transition-colors"
              title="Regenerate documentation"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4" />
            </button>
          </div>
        </.link>
      <% end %>
    </div>

    <%= if length(filtered_sorted_apps(@apps, @filter_status, @sort_by)) == 0 do %>
      <div class="text-center py-16">
        <.icon name="hero-book-open" class="w-16 h-16 text-gray-600 mx-auto mb-4" />
        <h3 class="text-lg font-medium text-white mb-2">No documentation found</h3>
        <p class="text-gray-400">
          <%= if @search_query != "" do %>
            No search results for "{@search_query}"
          <% else %>
            No apps match the current filter
          <% end %>
        </p>
      </div>
    <% end %>
    """
  end

  defp render_app_docs(assigns) do
    ~H"""
    <!-- Module List -->
    <div class="space-y-6">
      <%= for doc <- @docs do %>
        <div class="bg-gray-800 border border-gray-700 rounded-lg p-6">
          <div class="flex items-start space-x-4">
            <div class="p-2 bg-indigo-600 rounded-lg flex-shrink-0">
              <%= case doc.type do %>
                <% :module -> %>
                  <.icon name="hero-cube" class="w-5 h-5 text-white" />
                <% :function -> %>
                  <.icon name="hero-code-bracket" class="w-5 h-5 text-white" />
                <% :type -> %>
                  <.icon name="hero-tag" class="w-5 h-5 text-white" />
                <% :callback -> %>
                  <.icon name="hero-arrow-right-circle" class="w-5 h-5 text-white" />
                <% _ -> %>
                  <.icon name="hero-document-text" class="w-5 h-5 text-white" />
              <% end %>
            </div>
            <div class="flex-1">
              <h3 class="text-lg font-semibold text-white mb-2">
                {doc.title}
                <span class="text-sm text-gray-400 font-normal ml-2">
                  ({doc.type})
                </span>
              </h3>
              <%= if doc.doc && doc.doc != "" do %>
                <div class="prose prose-invert prose-sm max-w-none">
                  {raw(format_doc_content(doc.doc))}
                </div>
              <% else %>
                <p class="text-gray-400 italic">No documentation available.</p>
              <% end %>
            </div>
          </div>
        </div>
      <% end %>
    </div>

    <%= if length(@docs) == 0 do %>
      <div class="text-center py-16">
        <.icon name="hero-document-text" class="w-16 h-16 text-gray-600 mx-auto mb-4" />
        <h3 class="text-lg font-medium text-white mb-2">No documentation found</h3>
        <p class="text-gray-400 mb-4">
          Documentation for {@app} is being generated or not available.
        </p>
        <button
          type="button"
          phx-click="regenerate_app"
          phx-value-app={@app}
          class="px-4 py-2 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg"
        >
          Generate Documentation
        </button>
      </div>
    <% end %>
    """
  end

  # Helper functions

  defp breadcrumb_items(nil) do
    [{"Dev Tools", "/dev"}, {"Documentation", "/dev/docs"}]
  end

  defp breadcrumb_items(app_name) do
    [
      {"Dev Tools", "/dev"},
      {"Documentation", "/dev/docs"},
      {app_name, "/dev/docs/#{app_name}"}
    ]
  end

  defp filtered_sorted_apps(apps, filter, sort_by) do
    apps
    |> filter_apps(filter)
    |> sort_apps(sort_by)
  end

  defp filter_apps(apps, "all"), do: apps
  defp filter_apps(apps, "ready"), do: Enum.filter(apps, &(&1.status == :ready))
  defp filter_apps(apps, "generating"), do: Enum.filter(apps, &(&1.status == :generating))

  defp sort_apps(apps, "name"), do: Enum.sort_by(apps, & &1.app)
  defp sort_apps(apps, "modules"), do: Enum.sort_by(apps, &length(&1.modules), :desc)
  defp sort_apps(apps, "status"), do: Enum.sort_by(apps, &(&1.status == :ready))

  defp format_doc_content(content) when is_binary(content) do
    case Earmark.as_html(content) do
      {:ok, html, _} -> html
      {:error, _html, _messages} -> Phoenix.HTML.html_escape(content)
    end
  end

  defp format_doc_content(_), do: ""
end
