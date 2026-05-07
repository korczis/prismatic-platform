defmodule PrismaticWeb.AcademyHoverDemoLive do
  @moduledoc """
  Academy Topic Hover Cards Demo - Real Data Integration

  Demonstrates the AcademyTopicHoverComponent with live Academy data from
  the real PrismaticAcademy.TopicRegistry backend. Shows all capabilities
  including real-time data, caching, bulk operations, and various themes.

  Features:
  - Real Academy topics from TopicRegistry
  - Live theme switching (light/dark)
  - Size options (small/medium/large)
  - Interconnection display toggle
  - Bulk hover card grid
  - Performance metrics display
  - Cache preloading demonstration

  Route: /academy/hover-demo
  """

  use PrismaticWeb, :live_view

  alias PrismaticAcademy.TopicRegistry
  alias PrismaticWeb.Components.AcademyTopicHoverComponent

  # ZERO: Bounded allowlist for hover card sizes
  @known_sizes %{"small" => :small, "medium" => :medium, "large" => :large}

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      send(self(), :load_real_data)
    end

    socket =
      socket
      |> assign(:page_title, "Academy Hover Cards Demo - Real Data")
      |> assign(:loading, true)
      |> assign(:topics, [])
      |> assign(:selected_topics, [])
      |> assign(:theme, :dark)
      |> assign(:size, :medium)
      |> assign(:show_interconnections, false)
      |> assign(:grid_cols, 2)
      |> assign(:registry_stats, %{})
      |> assign(:performance_metrics, %{})
      |> assign(:error, nil)

    {:ok, socket}
  end

  @impl true
  def handle_info(:load_real_data, socket) do
    case load_academy_data() do
      {:ok, data} ->
        socket =
          socket
          |> assign(:loading, false)
          |> assign(:topics, data.topics)
          |> assign(:selected_topics, Enum.take(data.topics, 4))
          |> assign(:registry_stats, data.stats)
          |> assign(:error, nil)

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> assign(:loading, false)
          |> assign(:error, "Failed to load Academy data: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("toggle_theme", _params, socket) do
    new_theme = if socket.assigns.theme == :dark, do: :light, else: :dark
    {:noreply, assign(socket, :theme, new_theme)}
  end

  @impl true
  def handle_event("change_size", %{"size" => size_str}, socket) do
    # ZERO: Use allowlist map instead of String.to_existing_atom
    size = Map.get(@known_sizes, size_str, :medium)
    {:noreply, assign(socket, :size, size)}
  end

  @impl true
  def handle_event("toggle_interconnections", _params, socket) do
    {:noreply, assign(socket, :show_interconnections, !socket.assigns.show_interconnections)}
  end

  @impl true
  def handle_event("change_grid_cols", %{"cols" => cols_str}, socket) do
    cols = String.to_integer(cols_str)
    {:noreply, assign(socket, :grid_cols, cols)}
  end

  @impl true
  def handle_event("select_topic", %{"slug" => slug}, socket) do
    topics = socket.assigns.topics
    topic = Enum.find(topics, fn t -> t.slug == slug end)

    if topic && topic not in socket.assigns.selected_topics do
      new_selected = Enum.take([topic | socket.assigns.selected_topics], 8)
      {:noreply, assign(socket, :selected_topics, new_selected)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("remove_topic", %{"slug" => slug}, socket) do
    new_selected = Enum.reject(socket.assigns.selected_topics, fn t -> t.slug == slug end)
    {:noreply, assign(socket, :selected_topics, new_selected)}
  end

  @impl true
  def handle_event("preload_cache", _params, socket) do
    selected_slugs = Enum.map(socket.assigns.selected_topics, & &1.slug)

    start_time = System.monotonic_time(:millisecond)
    AcademyTopicHoverComponent.preload_academy_topic_hovers(selected_slugs)
    end_time = System.monotonic_time(:millisecond)

    preload_time = end_time - start_time

    socket =
      socket
      |> assign(:performance_metrics, Map.put(socket.assigns.performance_metrics, :preload_time, preload_time))
      |> put_flash(:info, "Cache preloaded for #{length(selected_slugs)} topics in #{preload_time}ms")

    {:noreply, socket}
  end

  @impl true
  def handle_event("benchmark_bulk", _params, socket) do
    selected_slugs = Enum.map(socket.assigns.selected_topics, & &1.slug)

    start_time = System.monotonic_time(:millisecond)
    results = AcademyTopicHoverComponent.get_bulk_academy_topic_hover_data(selected_slugs)
    end_time = System.monotonic_time(:millisecond)

    bulk_time = end_time - start_time
    success_count = Enum.count(results, fn {_slug, result} -> match?({:ok, _}, result) end)

    socket =
      socket
      |> assign(:performance_metrics, %{
        socket.assigns.performance_metrics
        | bulk_time: bulk_time,
          bulk_success_count: success_count,
          bulk_total_count: length(results)
      })
      |> put_flash(:info, "Bulk operation: #{success_count}/#{length(results)} in #{bulk_time}ms")

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class={[
      "min-h-screen transition-colors",
      if(@theme == :light, do: "bg-gray-50 text-gray-900", else: "bg-gray-900 text-gray-100")
    ]}>
      <!-- Header -->
      <div class={[
        "border-b px-6 py-4",
        if(@theme == :light, do: "border-gray-200 bg-white", else: "border-gray-700 bg-gray-800")
      ]}>
        <div class="max-w-7xl mx-auto">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold">Academy Hover Cards Demo</h1>
              <p class={[
                "text-sm mt-1",
                if(@theme == :light, do: "text-gray-600", else: "text-gray-400")
              ]}>
                Real Academy data integration with PrismaticAcademy.TopicRegistry
              </p>
            </div>
            
    <!-- Theme toggle -->
            <button
              phx-click="toggle_theme"
              class={[
                "px-4 py-2 rounded-lg border transition-colors",
                if(@theme == :light,
                  do: "border-gray-300 bg-gray-100 hover:bg-gray-200 text-gray-700",
                  else: "border-gray-600 bg-gray-700 hover:bg-gray-600 text-gray-300"
                )
              ]}
            >
              {if @theme == :light, do: "🌙 Dark", else: "☀️ Light"}
            </button>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-6 py-8">
        <!-- Loading State -->
        <%= if @loading do %>
          <div class="flex items-center justify-center py-20">
            <div class="text-center">
              <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-500 mx-auto mb-4"></div>
              <p class={if(@theme == :light, do: "text-gray-600", else: "text-gray-400")}>
                Loading real Academy data from TopicRegistry...
              </p>
            </div>
          </div>
        <% end %>
        
    <!-- Error State -->
        <%= if @error do %>
          <div class="mb-6 p-4 bg-red-900/20 border border-red-700 rounded-lg">
            <p class="text-red-300">
              {@error}
            </p>
          </div>
        <% end %>
        
    <!-- Main Content -->
        <%= if !@loading && !@error do %>
          <div class="grid grid-cols-1 xl:grid-cols-3 gap-8">
            <!-- Control Panel -->
            <div class="xl:col-span-1">
              <div class={[
                "p-6 rounded-lg border",
                if(@theme == :light, do: "bg-white border-gray-200", else: "bg-gray-800 border-gray-700")
              ]}>
                <h2 class="text-lg font-semibold mb-4">Control Panel</h2>
                
    <!-- Registry Stats -->
                <div class="mb-6">
                  <h3 class={[
                    "text-sm font-medium mb-2",
                    if(@theme == :light, do: "text-gray-700", else: "text-gray-300")
                  ]}>
                    TopicRegistry Stats
                  </h3>
                  <div class={[
                    "text-sm p-3 rounded border",
                    if(@theme == :light,
                      do: "bg-gray-50 border-gray-200 text-gray-600",
                      else: "bg-gray-900/50 border-gray-600 text-gray-400"
                    )
                  ]}>
                    <div class="flex justify-between">
                      <span>Total Topics:</span>
                      <span>{@registry_stats[:total_topics] || 0}</span>
                    </div>
                    <div class="flex justify-between">
                      <span>Average Duration:</span>
                      <span>{@registry_stats[:average_duration] || 0} min</span>
                    </div>
                  </div>
                </div>
                
    <!-- Display Options -->
                <div class="space-y-4 mb-6">
                  <div>
                    <label class={[
                      "block text-sm font-medium mb-1",
                      if(@theme == :light, do: "text-gray-700", else: "text-gray-300")
                    ]}>
                      Size
                    </label>
                    <select
                      phx-change="change_size"
                      name="size"
                      class={[
                        "w-full px-3 py-2 border rounded-lg text-sm",
                        if(@theme == :light,
                          do: "border-gray-300 bg-white text-gray-900",
                          else: "border-gray-600 bg-gray-700 text-gray-100"
                        )
                      ]}
                    >
                      <option value="small" selected={@size == :small}>Small</option>
                      <option value="medium" selected={@size == :medium}>Medium</option>
                      <option value="large" selected={@size == :large}>Large</option>
                    </select>
                  </div>

                  <div>
                    <label class={[
                      "block text-sm font-medium mb-1",
                      if(@theme == :light, do: "text-gray-700", else: "text-gray-300")
                    ]}>
                      Grid Columns
                    </label>
                    <select
                      phx-change="change_grid_cols"
                      name="cols"
                      class={[
                        "w-full px-3 py-2 border rounded-lg text-sm",
                        if(@theme == :light,
                          do: "border-gray-300 bg-white text-gray-900",
                          else: "border-gray-600 bg-gray-700 text-gray-100"
                        )
                      ]}
                    >
                      <option value="1" selected={@grid_cols == 1}>1 Column</option>
                      <option value="2" selected={@grid_cols == 2}>2 Columns</option>
                      <option value="3" selected={@grid_cols == 3}>3 Columns</option>
                    </select>
                  </div>

                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      phx-click="toggle_interconnections"
                      checked={@show_interconnections}
                      class="mr-2"
                    />
                    <span class={[
                      "text-sm",
                      if(@theme == :light, do: "text-gray-700", else: "text-gray-300")
                    ]}>
                      Show Interconnections
                    </span>
                  </label>
                </div>
                
    <!-- Performance Controls -->
                <div class="space-y-3 mb-6">
                  <h3 class={[
                    "text-sm font-medium",
                    if(@theme == :light, do: "text-gray-700", else: "text-gray-300")
                  ]}>
                    Performance Testing
                  </h3>

                  <button
                    phx-click="preload_cache"
                    class={[
                      "w-full px-3 py-2 text-sm rounded border transition-colors",
                      if(@theme == :light,
                        do: "border-blue-300 bg-blue-50 text-blue-700 hover:bg-blue-100",
                        else: "border-blue-600 bg-blue-900/50 text-blue-300 hover:bg-blue-900/70"
                      )
                    ]}
                  >
                    Preload Cache
                  </button>

                  <button
                    phx-click="benchmark_bulk"
                    class={[
                      "w-full px-3 py-2 text-sm rounded border transition-colors",
                      if(@theme == :light,
                        do: "border-green-300 bg-green-50 text-green-700 hover:bg-green-100",
                        else: "border-green-600 bg-green-900/50 text-green-300 hover:bg-green-900/70"
                      )
                    ]}
                  >
                    Benchmark Bulk
                  </button>
                </div>
                
    <!-- Performance Metrics -->
                <%= if map_size(@performance_metrics) > 0 do %>
                  <div class={[
                    "text-sm p-3 rounded border",
                    if(@theme == :light,
                      do: "bg-gray-50 border-gray-200 text-gray-600",
                      else: "bg-gray-900/50 border-gray-600 text-gray-400"
                    )
                  ]}>
                    <h4 class="font-medium mb-2">Performance Metrics</h4>
                    <%= if @performance_metrics[:preload_time] do %>
                      <div class="flex justify-between">
                        <span>Preload Time:</span>
                        <span>{@performance_metrics[:preload_time]}ms</span>
                      </div>
                    <% end %>
                    <%= if @performance_metrics[:bulk_time] do %>
                      <div class="flex justify-between">
                        <span>Bulk Time:</span>
                        <span>{@performance_metrics[:bulk_time]}ms</span>
                      </div>
                      <div class="flex justify-between">
                        <span>Success Rate:</span>
                        <span>{@performance_metrics[:bulk_success_count]}/{@performance_metrics[:bulk_total_count]}</span>
                      </div>
                    <% end %>
                  </div>
                <% end %>
                
    <!-- Topic Selector -->
                <div class="mt-6">
                  <h3 class={[
                    "text-sm font-medium mb-2",
                    if(@theme == :light, do: "text-gray-700", else: "text-gray-300")
                  ]}>
                    Available Topics
                  </h3>
                  <div class="max-h-40 overflow-y-auto space-y-1">
                    <%= for topic <- @topics do %>
                      <div class="flex items-center justify-between">
                        <span class={[
                          "text-xs truncate flex-1",
                          if(@theme == :light, do: "text-gray-600", else: "text-gray-400")
                        ]}>
                          {topic.title}
                        </span>
                        <button
                          phx-click="select_topic"
                          phx-value-slug={topic.slug}
                          class={[
                            "ml-2 px-2 py-1 text-xs rounded border",
                            if(@theme == :light,
                              do: "border-gray-300 hover:bg-gray-500/10 text-gray-300",
                              else: "border-gray-600 hover:bg-gray-700 text-gray-400"
                            )
                          ]}
                        >
                          Add
                        </button>
                      </div>
                    <% end %>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- Hover Cards Display -->
            <div class="xl:col-span-2">
              <div class="mb-4 flex items-center justify-between">
                <h2 class="text-lg font-semibold">
                  Academy Topic Hover Cards ({length(@selected_topics)})
                </h2>
                <%= if @selected_topics != [] do %>
                  <span class={[
                    "text-sm",
                    if(@theme == :light, do: "text-gray-600", else: "text-gray-400")
                  ]}>
                    Real data from TopicRegistry
                  </span>
                <% end %>
              </div>

              <%= if @selected_topics != [] do %>
                <!-- Individual Hover Cards -->
                <div class="space-y-6">
                  <%= for topic <- @selected_topics do %>
                    <div class="relative">
                      <button
                        phx-click="remove_topic"
                        phx-value-slug={topic.slug}
                        class={[
                          "absolute -top-2 -right-2 w-6 h-6 rounded-full border text-xs z-10 transition-colors",
                          if(@theme == :light,
                            do: "bg-white border-red-300 text-red-600 hover:bg-red-50",
                            else: "bg-gray-800 border-red-600 text-red-400 hover:bg-red-900/50"
                          )
                        ]}
                      >
                        ×
                      </button>

                      {AcademyTopicHoverComponent.render_academy_topic_hover(topic.slug, %{
                        theme: @theme,
                        size: @size,
                        show_interconnections: @show_interconnections
                      })}
                    </div>
                  <% end %>
                </div>
                
    <!-- Bulk Hover Cards Demo -->
                <%= if length(@selected_topics) >= 2 do %>
                  <div class="mt-8 pt-8 border-t border-gray-600">
                    <h3 class="text-lg font-semibold mb-4">Bulk Hover Cards Grid</h3>
                    {AcademyTopicHoverComponent.render_bulk_academy_topic_hovers(
                      Enum.map(@selected_topics, & &1.slug),
                      %{
                        theme: @theme,
                        size: @size,
                        grid_cols: @grid_cols,
                        show_interconnections: @show_interconnections
                      }
                    )}
                  </div>
                <% end %>
              <% else %>
                <div class={[
                  "text-center py-12 border-2 border-dashed rounded-lg",
                  if(@theme == :light, do: "border-gray-300 text-gray-500", else: "border-gray-600 text-gray-400")
                ]}>
                  <p class="mb-2">No topics selected</p>
                  <p class="text-sm">Use the topic selector to add Academy topics for demonstration</p>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Documentation -->
      <div class={[
        "border-t mt-12 px-6 py-8",
        if(@theme == :light, do: "border-gray-200 bg-gray-50", else: "border-gray-700 bg-gray-800/50")
      ]}>
        <div class="max-w-7xl mx-auto">
          <h2 class="text-lg font-semibold mb-4">Real Backend Integration</h2>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            <div>
              <h3 class={[
                "font-medium mb-2",
                if(@theme == :light, do: "text-gray-700", else: "text-gray-300")
              ]}>
                Data Source
              </h3>
              <p class={[
                "text-sm",
                if(@theme == :light, do: "text-gray-600", else: "text-gray-400")
              ]}>
                Real Academy topics from <code>PrismaticAcademy.TopicRegistry</code> ETS tables.
                No mocks or simulations.
              </p>
            </div>

            <div>
              <h3 class={[
                "font-medium mb-2",
                if(@theme == :light, do: "text-gray-700", else: "text-gray-300")
              ]}>
                Caching System
              </h3>
              <p class={[
                "text-sm",
                if(@theme == :light, do: "text-gray-600", else: "text-gray-400")
              ]}>
                3-level caching with <code>HierarchicalCache</code> (ETS→Cachex→external)
                for sub-50ms response times.
              </p>
            </div>

            <div>
              <h3 class={[
                "font-medium mb-2",
                if(@theme == :light, do: "text-gray-700", else: "text-gray-300")
              ]}>
                Bulk Operations
              </h3>
              <p class={[
                "text-sm",
                if(@theme == :light, do: "text-gray-600", else: "text-gray-400")
              ]}>
                Concurrent processing with <code>BulkOperations</code> utility
                for 10-50x performance improvements.
              </p>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private: Real data loading
  # ---------------------------------------------------------------------------

  defp load_academy_data do
    # Load real topics from TopicRegistry
    {:ok, registry_topics} = TopicRegistry.list_topics()

    # Transform to simplified structure
    topics =
      registry_topics
      |> Enum.map(fn {_module, config} ->
        %{
          slug: config.slug,
          title: config.title,
          description: config.description,
          category: config.category,
          difficulty: config.difficulty,
          estimated_duration: config.estimated_duration
        }
      end)
      |> Enum.sort_by(& &1.title)

    # Get registry statistics
    {:ok, stats} = TopicRegistry.get_statistics()

    {:ok, %{topics: topics, stats: stats}}
  rescue
    error ->
      {:error, Exception.message(error)}
  end
end
