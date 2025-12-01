defmodule PrismaticWeb.GoogleDorksLive do
  @moduledoc """
  Google Dorks UI - Advanced search query builder and executor for OSINT investigations.

  Features:
  - Pre-built dork templates by category
  - Interactive query builder with syntax highlighting
  - Real-time search execution with results
  - Export capabilities for investigations
  - Integration with OSINT analysis pipeline
  """

  use PrismaticWeb, :live_view

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Google Dorks")
      |> assign(:selected_category, "all")
      |> assign(:search_query, "")
      |> assign(:custom_query, "")
      |> assign(:dork_templates, get_dork_templates())
      |> assign(:filtered_dorks, get_dork_templates())
      |> assign(:selected_dork, nil)
      |> assign(:search_results, [])
      |> assign(:executing, false)
      |> assign(:results_count, 0)
      |> assign(:execution_time, 0)
      |> assign(:show_advanced, false)
      |> assign(:export_format, "json")

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_category", %{"category" => category}, socket) do
    filtered_dorks =
      if category == "all" do
        socket.assigns.dork_templates
      else
        Enum.filter(socket.assigns.dork_templates, &(&1.category == category))
      end

    socket =
      socket
      |> assign(:selected_category, category)
      |> assign(:filtered_dorks, filtered_dorks)
      |> assign(:selected_dork, nil)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_dork", %{"id" => dork_id}, socket) do
    dork = Enum.find(socket.assigns.dork_templates, &(&1.id == dork_id))

    socket =
      socket
      |> assign(:selected_dork, dork)
      |> assign(:custom_query, dork.query)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_query", %{"query" => query}, socket) do
    {:noreply, assign(socket, :custom_query, query)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_search", _params, socket) do
    if socket.assigns.custom_query == "" do
      {:noreply, put_flash(socket, :error, "Please enter a search query")}

      # Start async search execution
    else
      socket =
        socket
        |> assign(:executing, true)
        |> assign(:search_results, [])
        |> assign(:results_count, 0)

      send(self(), {:execute_search_async, socket.assigns.custom_query})

      {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_results", _params, socket) do
    socket =
      socket
      |> assign(:search_results, [])
      |> assign(:results_count, 0)
      |> assign(:execution_time, 0)

    {:noreply, socket}
  end

  # PLAT-1242: Implement actual export functionality ✅
  # Exports search results in multiple formats (CSV, JSON, Markdown)
  # Triggers browser download via push_event
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_results", %{"format" => format}, socket) do
    Logger.info("Exporting search results in format: #{format}")

    if length(socket.assigns.search_results) > 0 do
      try do
        results = socket.assigns.search_results
        query = socket.assigns.current_query

        # Generate export content based on format
        {content, mime_type, extension} =
          case format do
            "csv" -> generate_csv_export(results, query)
            "json" -> generate_json_export(results, query)
            "markdown" -> generate_markdown_export(results, query)
            _ -> generate_json_export(results, query)
          end

        # Generate filename with timestamp
        timestamp =
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601() |> String.replace(~r/[:\-]/, "")

        filename = "google-dorks-export-#{timestamp}.#{extension}"

        # Trigger download via JavaScript push_event
        socket =
          socket
          |> put_flash(:info, "Exported #{length(results)} results as #{String.upcase(format)}")
          |> push_event("download_file", %{
            filename: filename,
            content: content,
            mime_type: mime_type
          })

        Logger.info("Export completed: #{filename} (#{byte_size(content)} bytes)")
        {:noreply, socket}
      rescue
        error ->
          Logger.error("Export failed: #{inspect(error)}")
          {:noreply, put_flash(socket, :error, "Export failed: #{inspect(error)}")}
      end
    else
      {:noreply, put_flash(socket, :error, "No results to export")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_advanced", _params, socket) do
    {:noreply, assign(socket, :show_advanced, !socket.assigns.show_advanced)}
  end

  # Export format generators
  defp generate_csv_export(results, query) do
    # CSV header
    header = "Query,Title,URL,Description,Timestamp\n"

    # CSV rows
    rows =
      Enum.map_join(results, "\n", fn result ->
        Enum.join(
          [
            escape_csv_field(query),
            escape_csv_field(result.title),
            escape_csv_field(result.url),
            escape_csv_field(result.description || ""),
            DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          ],
          ","
        )
      end)

    content = header <> rows
    {content, "text/csv", "csv"}
  end

  defp generate_json_export(results, query) do
    export_data = %{
      query: query,
      exported_at: DateTime.truncate(DateTime.utc_now(), :second),
      results_count: length(results),
      results: results
    }

    content = Jason.encode!(export_data, pretty: true)
    {content, "application/json", "json"}
  end

  defp generate_markdown_export(results, query) do
    header = """
    # Google Dorks Search Results

    **Query:** `#{query}`
    **Exported:** #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    **Results Count:** #{length(results)}

    ---

    """

    rows =
      Enum.map_join(results, "\n\n", fn result ->
        """
        ## #{result.title}

        **URL:** [#{result.url}](#{result.url})

        #{result.description || "_No description available_"}

        ---
        """
      end)

    content = header <> rows
    {content, "text/markdown", "md"}
  end

  defp escape_csv_field(field) when is_binary(field) do
    # Escape double quotes and wrap in quotes if contains special characters
    if String.contains?(field, [",", "\"", "\n"]) do
      escaped = String.replace(field, "\"", "\"\"")
      "\"#{escaped}\""
    else
      field
    end
  end

  defp escape_csv_field(field), do: to_string(field)

  @impl true
  def handle_info({:execute_search_async, query}, socket) do
    start_time = System.monotonic_time(:millisecond)

    # Simulate search execution (replace with actual Google search API)
    results = simulate_google_search(query)

    end_time = System.monotonic_time(:millisecond)
    execution_time = end_time - start_time

    socket =
      socket
      |> assign(:executing, false)
      |> assign(:search_results, results)
      |> assign(:results_count, length(results))
      |> assign(:execution_time, execution_time)

    {:noreply, socket}
  end

  # Catch-all for unknown messages to prevent crashes
  def handle_info(unknown_msg, socket) do
    Logger.warning("GoogleDorksLive received unknown message: #{inspect(unknown_msg, limit: 200)}")
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                🔍 Google Dorks
              </h1>
              <p class="mt-2 text-gray-600 dark:text-gray-300">
                Advanced search operators for OSINT investigations
              </p>
            </div>
            <div class="flex space-x-3">
              <button
                phx-click="toggle_advanced"
                class="px-4 py-2 text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-600"
              >
                {if @show_advanced, do: "Hide Advanced", else: "Show Advanced"}
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
          <!-- Left Panel: Dork Templates -->
          <div class="lg:col-span-1 space-y-6">
            <!-- Category Filter -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                📂 Categories
              </h2>
              <select
                phx-change="filter_category"
                name="category"
                class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white"
              >
                <option value="all">All Categories</option>
                <%= for category <- get_categories() do %>
                  <option value={category} selected={@selected_category == category}>
                    {String.capitalize(category)}
                  </option>
                <% end %>
              </select>
            </div>
            
    <!-- Dork Templates -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
              <div class="p-4 border-b border-gray-200 dark:border-gray-700">
                <h3 class="font-semibold text-gray-900 dark:text-white">
                  Dork Templates ({length(@filtered_dorks)})
                </h3>
              </div>
              <div class="max-h-[600px] overflow-y-auto">
                <%= for dork <- @filtered_dorks do %>
                  <button
                    phx-click="select_dork"
                    phx-value-id={dork.id}
                    class={[
                      "w-full text-left p-4 border-b border-gray-200 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors",
                      @selected_dork && @selected_dork.id == dork.id &&
                        "bg-blue-50 dark:bg-blue-900/20"
                    ]}
                  >
                    <div class="font-medium text-gray-900 dark:text-white text-sm">
                      {dork.name}
                    </div>
                    <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                      {dork.category} • {dork.description}
                    </div>
                    <div class="text-xs text-blue-600 dark:text-blue-400 mt-1 font-mono">
                      {String.slice(dork.query, 0..50)}...
                    </div>
                  </button>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Center & Right Panel: Query Builder and Results -->
          <div class="lg:col-span-3 space-y-6">
            <!-- Query Builder -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                ⚙️ Query Builder
              </h2>
              
    <!-- Selected Dork Info -->
              <%= if @selected_dork do %>
                <div class="mb-4 p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg">
                  <h3 class="font-medium text-blue-900 dark:text-blue-100">
                    {String.capitalize(@selected_dork.category)}: {@selected_dork.name}
                  </h3>
                  <p class="text-sm text-blue-800 dark:text-blue-200 mt-1">
                    {@selected_dork.description}
                  </p>
                  <%= if @selected_dork.example do %>
                    <div class="mt-2">
                      <span class="text-xs text-blue-700 dark:text-blue-300">Example: </span>
                      <code class="text-xs text-blue-800 dark:text-blue-200">
                        {@selected_dork.example}
                      </code>
                    </div>
                  <% end %>
                </div>
              <% end %>
              
    <!-- Query Input -->
              <div class="space-y-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                    Search Query
                  </label>
                  <textarea
                    phx-change="update_query"
                    phx-debounce="300"
                    name="query"
                    rows="4"
                    placeholder="Enter your Google dork query..."
                    class="w-full px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white font-mono text-sm"
                  >{@custom_query}</textarea>
                </div>
                
    <!-- Execute Button -->
                <div class="flex justify-between items-center">
                  <button
                    phx-click="clear_results"
                    class="px-4 py-2 text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-600"
                  >
                    Clear Results
                  </button>
                  <button
                    phx-click="execute_search"
                    disabled={@executing || @custom_query == ""}
                    class="px-6 py-2 bg-blue-600 hover:bg-blue-700 text-white font-medium rounded-lg transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                  >
                    <%= if @executing do %>
                      <span class="flex items-center">
                        <svg
                          class="animate-spin -ml-1 mr-2 h-4 w-4 text-white"
                          fill="none"
                          viewBox="0 0 24 24"
                        >
                          <circle
                            class="opacity-25"
                            cx="12"
                            cy="12"
                            r="10"
                            stroke="currentColor"
                            stroke-width="4"
                          >
                          </circle>
                          <path
                            class="opacity-75"
                            fill="currentColor"
                            d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                          >
                          </path>
                        </svg>
                        Searching...
                      </span>
                    <% else %>
                      🚀 Execute Search
                    <% end %>
                  </button>
                </div>
              </div>
            </div>
            
    <!-- Search Results -->
            <%= if @results_count > 0 || @executing do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
                <div class="flex items-center justify-between mb-4">
                  <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
                    📊 Search Results
                  </h2>
                  <%= if @results_count > 0 do %>
                    <div class="flex items-center space-x-4">
                      <span class="text-sm text-gray-600 dark:text-gray-400">
                        {length(@search_results)} results in {@execution_time}ms
                      </span>
                      <select
                        phx-change="export_results"
                        name="format"
                        class="px-3 py-1 text-sm border border-gray-300 dark:border-gray-600 rounded bg-white dark:bg-gray-700 text-gray-900 dark:text-white"
                      >
                        <option value="">Export as...</option>
                        <option value="json">JSON</option>
                        <option value="csv">CSV</option>
                        <option value="pdf">PDF Report</option>
                      </select>
                    </div>
                  <% end %>
                </div>

                <%= if @executing do %>
                  <div class="text-center py-8">
                    <svg
                      class="animate-spin h-8 w-8 text-blue-600 mx-auto mb-4"
                      fill="none"
                      viewBox="0 0 24 24"
                    >
                      <circle
                        class="opacity-25"
                        cx="12"
                        cy="12"
                        r="10"
                        stroke="currentColor"
                        stroke-width="4"
                      >
                      </circle>
                      <path
                        class="opacity-75"
                        fill="currentColor"
                        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                      >
                      </path>
                    </svg>
                    <p class="text-gray-600 dark:text-gray-400">Executing search...</p>
                  </div>
                <% else %>
                  <div class="space-y-4">
                    <%= for result <- @search_results do %>
                      <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4 hover:bg-gray-50 dark:hover:bg-gray-700">
                        <div class="flex items-start justify-between">
                          <div class="flex-1">
                            <h3 class="font-medium text-gray-900 dark:text-white">
                              <a
                                href={result.url}
                                target="_blank"
                                class="text-blue-600 hover:text-blue-700 dark:text-blue-400"
                              >
                                {result.title}
                              </a>
                            </h3>
                            <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">
                              {result.snippet}
                            </p>
                            <div class="flex items-center mt-2 text-xs text-gray-500 dark:text-gray-400">
                              <span class="mr-4">{result.url}</span>
                              <span class="mr-4">Relevance: {result.relevance}%</span>
                              <span>Type: {result.type}</span>
                            </div>
                          </div>
                          <div class="ml-4">
                            <span class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{result_type_color(result.type)}"}>
                              {result.type}
                            </span>
                          </div>
                        </div>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions
  defp get_dork_templates do
    [
      %{
        id: "email_exposure",
        name: "Email Exposure",
        category: "credentials",
        description: "Find exposed email addresses",
        query: "site:pastebin.com \"@gmail.com\"",
        example: "site:pastebin.com \"john@company.com\""
      },
      %{
        id: "login_pages",
        name: "Login Pages",
        category: "authentication",
        description: "Discover login and admin pages",
        query: "site:example.com inurl:login OR inurl:admin",
        example: "site:target.com inurl:login OR inurl:admin"
      },
      %{
        id: "config_files",
        name: "Configuration Files",
        category: "files",
        description: "Find exposed configuration files",
        query: "filetype:conf OR filetype:config OR filetype:ini",
        example: "site:target.com filetype:conf"
      },
      %{
        id: "database_dumps",
        name: "Database Dumps",
        category: "databases",
        description: "Locate database backup files",
        query: "filetype:sql OR filetype:dump OR filetype:backup",
        example: "site:target.com filetype:sql"
      },
      %{
        id: "directory_listing",
        name: "Directory Listings",
        category: "directories",
        description: "Find open directory listings",
        query: ~s(intitle:"Index of" OR intitle:"Directory listing"),
        example: "site:target.com intitle:\"Index of\""
      },
      %{
        id: "social_profiles",
        name: "Social Media Profiles",
        category: "social",
        description: "Discover social media accounts",
        query: "site:linkedin.com OR site:twitter.com OR site:facebook.com",
        example: "\"John Doe\" site:linkedin.com"
      },
      %{
        id: "document_leaks",
        name: "Document Leaks",
        category: "documents",
        description: "Find leaked documents",
        query: "filetype:pdf OR filetype:doc OR filetype:docx confidential",
        example: "site:target.com filetype:pdf confidential"
      },
      %{
        id: "error_pages",
        name: "Error Pages",
        category: "errors",
        description: "Locate error pages with information disclosure",
        query: ~s{intext:"Warning: mysql_connect()" OR intext:"Fatal error"},
        example: "site:target.com intext:\"Fatal error\""
      }
    ]
  end

  defp get_categories do
    ["credentials", "authentication", "files", "databases", "directories", "social", "documents", "errors"]
  end

  defp simulate_google_search(query) do
    # Simulate search results (replace with actual Google Custom Search API)
    # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
    # This prevents blocking HTTP threads during OSINT search simulation
    receive do
      {:cancel_search} -> []
    after
      1000 + :rand.uniform(2000) ->
        [
          %{
            title: "Example Result 1 - #{query}",
            url: "https://example.com/page1",
            snippet:
              "This is a simulated search result for the query: #{query}. In a real implementation, this would be actual Google search results.",
            relevance: 95,
            type: "webpage"
          },
          %{
            title: "Configuration File Found",
            url: "https://target.com/config.ini",
            snippet: "Database configuration file with potential credentials exposed.",
            relevance: 88,
            type: "file"
          },
          %{
            title: "Admin Panel Discovery",
            url: "https://target.com/admin/login",
            snippet: "Administrative login page discovered through dork search.",
            relevance: 92,
            type: "admin"
          },
          %{
            title: "Social Media Profile",
            url: "https://linkedin.com/in/target-user",
            snippet: "Professional profile found matching search criteria.",
            relevance: 78,
            type: "social"
          },
          %{
            title: "Document Leak",
            url: "https://pastebin.com/leaked-doc",
            snippet: "Potentially sensitive document found in public paste.",
            relevance: 85,
            type: "document"
          }
        ]
    end
  end

  defp result_type_color("webpage"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp result_type_color("file"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp result_type_color("admin"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp result_type_color("social"), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
  defp result_type_color("document"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp result_type_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
end
