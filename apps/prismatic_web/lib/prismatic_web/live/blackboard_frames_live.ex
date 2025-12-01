defmodule PrismaticWeb.BlackboardFramesLive do
  @moduledoc """
  Advanced frame visualization and management interface for the Blackboard system.

  This LiveView provides comprehensive frame management capabilities including:

  - Real-time frame visualization with filtering and search
  - Interactive frame creation and editing
  - Frame relationship graph visualization
  - Bulk operations and batch processing
  - Export and import functionality
  """

  use PrismaticWeb, :live_view

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:frames")
      :timer.send_interval(2000, self(), :update_frame_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Frame Management")
      |> assign(:loading, true)
      |> assign(:frames, [])
      |> assign(:filtered_frames, [])
      |> assign(:selected_frames, MapSet.new())
      |> assign(:search_query, "")
      |> assign(:view_mode, "grid")
      |> assign(:filters, %{
        level: "all",
        type: "all",
        tags: [],
        date_range: "all"
      })
      |> assign(:sort_by, "created_at")
      |> assign(:sort_order, "desc")
      |> assign(:show_create_modal, false)
      |> assign(:show_details_modal, false)
      |> assign(:selected_frame, nil)
      |> assign(:frame_metrics, %{})
      |> load_frames_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> apply_filters_and_search()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter", %{"filter" => filter_params}, socket) do
    filters = merge_filters(socket.assigns.filters, filter_params)

    socket =
      socket
      |> assign(:filters, filters)
      |> apply_filters_and_search()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sort", %{"by" => sort_by}, socket) do
    {sort_by, sort_order} =
      case {sort_by, socket.assigns.sort_by, socket.assigns.sort_order} do
        {same, same, "asc"} -> {same, "desc"}
        {same, same, "desc"} -> {same, "asc"}
        {new, _, _} -> {new, "desc"}
      end

    socket =
      socket
      |> assign(:sort_by, sort_by)
      |> assign(:sort_order, sort_order)
      |> apply_filters_and_search()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_view", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :view_mode, mode)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_frame", %{"frame_id" => frame_id}, socket) do
    selected = socket.assigns.selected_frames

    updated_selected =
      if MapSet.member?(selected, frame_id) do
        MapSet.delete(selected, frame_id)
      else
        MapSet.put(selected, frame_id)
      end

    {:noreply, assign(socket, :selected_frames, updated_selected)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_all", _params, socket) do
    frame_ids = MapSet.new(socket.assigns.filtered_frames, & &1.id)
    {:noreply, assign(socket, :selected_frames, frame_ids)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_selection", _params, socket) do
    {:noreply, assign(socket, :selected_frames, MapSet.new())}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_frame", %{"frame" => frame_params}, socket) do
    # create_frame_from_params always returns {:ok, frame}
    {:ok, frame} = create_frame_from_params(frame_params)

    socket =
      socket
      |> assign(:show_create_modal, false)
      |> put_flash(:info, "Frame created successfully: #{frame.id}")
      |> load_frames_data()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_frame_details", %{"frame_id" => frame_id}, socket) do
    frame = Enum.find(socket.assigns.frames, &(&1.id == frame_id))

    socket =
      socket
      |> assign(:selected_frame, frame)
      |> assign(:show_details_modal, true)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_details_modal", _params, socket) do
    socket =
      socket
      |> assign(:show_details_modal, false)
      |> assign(:selected_frame, nil)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("delete_selected", _params, socket) do
    selected_count = MapSet.size(socket.assigns.selected_frames)

    if selected_count > 0 do
      # In real implementation, would call Blackboard.delete_frames()
      socket =
        socket
        |> assign(:selected_frames, MapSet.new())
        |> put_flash(:info, "Deleted #{selected_count} frames")
        |> load_frames_data()

      {:noreply, socket}
    else
      {:noreply, put_flash(socket, :warning, "No frames selected")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_frames", %{"format" => format}, socket) do
    # In real implementation, would export frames to specified format
    {:noreply, put_flash(socket, :info, "Exporting frames to #{format} format...")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    # Navigate to the appropriate route based on the tab
    route =
      case tab do
        "knowledge_sources" -> ~p"/blackboard/knowledge_sources"
        "activations" -> ~p"/blackboard/activations"
        "performance" -> ~p"/blackboard/performance"
        "playground" -> ~p"/blackboard/playground"
        "frames" -> ~p"/blackboard/frames"
        _ -> ~p"/blackboard"
      end

    {:noreply, push_navigate(socket, to: route)}
  end

  @impl true
  def handle_info(:update_frame_metrics, socket) do
    {:noreply, update_frame_metrics(socket)}
  end

  @impl true
  def handle_info({:frame_created, frame}, socket) do
    socket =
      socket
      |> update(:frames, fn frames -> [frame | frames] end)
      |> apply_filters_and_search()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:frame_updated, frame}, socket) do
    socket =
      socket
      |> update(:frames, fn frames ->
        Enum.map(frames, fn f -> if f.id == frame.id, do: frame, else: f end)
      end)
      |> apply_filters_and_search()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:frame_deleted, frame_id}, socket) do
    socket =
      socket
      |> update(:frames, fn frames -> Enum.reject(frames, &(&1.id == frame_id)) end)
      |> apply_filters_and_search()

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:blackboard}
          current_path="/blackboard/frames"
          page_title="Blackboard Dashboard"
        /> --%>
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🧠 Blackboard Dashboard"
          subtitle="Real-time monitoring and management of the Prismatic Blackboard system"
        />
      </div>
      
    <!-- Navigation Tabs - Styled to match page header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab="frames" label="Overview" icon="🏠" />
            <.tab_button tab="frames" active_tab="frames" label="Frames" icon="📄" />
            <.tab_button
              tab="knowledge_sources"
              active_tab="frames"
              label="Knowledge Sources"
              icon="🧩"
            />
            <.tab_button tab="activations" active_tab="frames" label="Activations" icon="⚡" />
            <.tab_button tab="performance" active_tab="frames" label="Performance" icon="📊" />
            <.tab_button tab="playground" active_tab="frames" label="Playground" icon="🎮" />
          </nav>
        </div>
      </div>

      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <!-- Controls Bar -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg mb-6 p-4">
          <div class="flex flex-col lg:flex-row lg:items-center lg:justify-between space-y-4 lg:space-y-0">
            <!-- Search and Filters -->
            <div class="flex flex-col sm:flex-row space-y-2 sm:space-y-0 sm:space-x-4">
              <.search_input query={@search_query} />
              <.filter_dropdown filters={@filters} />
            </div>
            
    <!-- Action Buttons -->
            <div class="flex items-center space-x-2">
              <.view_toggle view_mode={@view_mode} />
              <.action_buttons selected_count={MapSet.size(@selected_frames)} />
            </div>
          </div>
          
    <!-- Selection Bar -->
          <%= if MapSet.size(@selected_frames) > 0 do %>
            <.selection_bar selected_count={MapSet.size(@selected_frames)} />
          <% end %>
        </div>
        
    <!-- Frame Statistics -->
        <.frame_statistics
          total={length(@frames)}
          filtered={length(@filtered_frames)}
          metrics={@frame_metrics}
        />
        
    <!-- Frame Content -->
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <%= case @view_mode do %>
            <% "grid" -> %>
              <.frames_grid frames={@filtered_frames} selected={@selected_frames} />
            <% "list" -> %>
              <.frames_list
                frames={@filtered_frames}
                selected={@selected_frames}
                sort_by={@sort_by}
                sort_order={@sort_order}
              />
            <% "graph" -> %>
              <.frames_graph frames={@filtered_frames} />
          <% end %>
        <% end %>
      </div>
      
    <!-- Modals -->
      <%= if @show_create_modal do %>
        <.create_frame_modal />
      <% end %>

      <%= if @show_details_modal and @selected_frame do %>
        <.frame_details_modal frame={@selected_frame} />
      <% end %>
    </div>
    """
  end

  # Component Implementations

  defp search_input(assigns) do
    ~H"""
    <div class="relative">
      <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
        <svg class="h-5 w-5 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z"
            clip-rule="evenodd"
          >
          </path>
        </svg>
      </div>
      <input
        type="text"
        placeholder="Search frames..."
        value={@query}
        phx-keyup="search"
        phx-debounce="300"
        class="block w-full pl-10 pr-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md leading-5 bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:outline-none focus:placeholder-gray-400 focus:ring-1 focus:ring-blue-500 focus:border-blue-500 sm:text-sm"
      />
    </div>
    """
  end

  defp filter_dropdown(assigns) do
    ~H"""
    <div class="relative inline-block text-left">
      <div>
        <button
          type="button"
          class="inline-flex justify-center w-full rounded-md border border-gray-300 dark:border-gray-600 shadow-sm px-4 py-2 bg-white dark:bg-gray-700 text-sm font-medium text-gray-700 dark:text-gray-200 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
        >
          Filters
          <svg class="-mr-1 ml-2 h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z"
              clip-rule="evenodd"
            >
            </path>
          </svg>
        </button>
      </div>
    </div>
    """
  end

  defp view_toggle(assigns) do
    ~H"""
    <div class="flex bg-gray-100 dark:bg-gray-700 rounded-lg p-1">
      <button
        phx-click="toggle_view"
        phx-value-mode="grid"
        class={[
          "px-3 py-1 rounded-md text-sm font-medium transition-colors",
          if(@view_mode == "grid",
            do: "bg-white dark:bg-gray-600 text-gray-900 dark:text-white shadow",
            else: "text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-200"
          )
        ]}
      >
        Grid
      </button>
      <button
        phx-click="toggle_view"
        phx-value-mode="list"
        class={[
          "px-3 py-1 rounded-md text-sm font-medium transition-colors",
          if(@view_mode == "list",
            do: "bg-white dark:bg-gray-600 text-gray-900 dark:text-white shadow",
            else: "text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-200"
          )
        ]}
      >
        List
      </button>
      <button
        phx-click="toggle_view"
        phx-value-mode="graph"
        class={[
          "px-3 py-1 rounded-md text-sm font-medium transition-colors",
          if(@view_mode == "graph",
            do: "bg-white dark:bg-gray-600 text-gray-900 dark:text-white shadow",
            else: "text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-200"
          )
        ]}
      >
        Graph
      </button>
    </div>
    """
  end

  defp action_buttons(assigns) do
    ~H"""
    <div class="flex items-center space-x-2">
      <button
        phx-click="show_create_modal"
        class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
      >
        <svg class="-ml-1 mr-2 h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z"
            clip-rule="evenodd"
          >
          </path>
        </svg>
        Create Frame
      </button>

      <%= if @selected_count > 0 do %>
        <button
          phx-click="delete_selected"
          class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500"
        >
          Delete ({@selected_count})
        </button>
      <% end %>
    </div>
    """
  end

  defp selection_bar(assigns) do
    ~H"""
    <div class="mt-4 bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg p-3">
      <div class="flex items-center justify-between">
        <span class="text-sm text-blue-700 dark:text-blue-300">
          {@selected_count} frame(s) selected
        </span>
        <div class="flex items-center space-x-2">
          <button
            phx-click="export_frames"
            phx-value-format="json"
            class="text-sm text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-200"
          >
            Export JSON
          </button>
          <button
            phx-click="clear_selection"
            class="text-sm text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-200"
          >
            Clear Selection
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp frame_statistics(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
      <.blackboard_stat_card title="Total Frames" value={@total} icon="📄" color="blue" />
      <.blackboard_stat_card title="Filtered" value={@filtered} icon="🔍" color="green" />
      <.blackboard_stat_card
        title="Raw Level"
        value={Map.get(@metrics, :raw_count, 0)}
        icon="🔧"
        color="yellow"
      />
      <.blackboard_stat_card
        title="Analysis Level"
        value={Map.get(@metrics, :analysis_count, 0)}
        icon="🧪"
        color="purple"
      />
    </div>
    """
  end

  defp blackboard_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
      <div class="flex items-center">
        <div class="flex-shrink-0">
          <span class="text-xl">{@icon}</span>
        </div>
        <div class="ml-3">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</p>
          <p class={[
            "text-lg font-semibold",
            case @color do
              "blue" -> "text-blue-600 dark:text-blue-400"
              "green" -> "text-green-600 dark:text-green-400"
              "yellow" -> "text-yellow-600 dark:text-yellow-400"
              "purple" -> "text-purple-600 dark:text-purple-400"
              _ -> "text-gray-900 dark:text-white"
            end
          ]}>
            {@value}
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp frames_grid(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
      <%= for frame <- @frames do %>
        <.frame_card frame={frame} selected={MapSet.member?(@selected, frame.id)} />
      <% end %>
    </div>
    """
  end

  defp frame_card(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-lg shadow-sm border-2 transition-all duration-200 hover:shadow-md",
      if(@selected,
        do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20",
        else: "border-gray-200 dark:border-gray-700"
      )
    ]}>
      <div class="p-4">
        <div class="flex items-start justify-between">
          <div class="flex-1 min-w-0">
            <h3 class="text-sm font-medium text-gray-900 dark:text-white truncate">
              {@frame.id}
            </h3>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              Type: {@frame.type}
            </p>
            <p class="text-xs text-gray-400 dark:text-gray-500">
              Level: {@frame.level}
            </p>
          </div>
          <input
            type="checkbox"
            checked={@selected}
            phx-click="select_frame"
            phx-value-frame_id={@frame.id}
            class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
          />
        </div>

        <div class="mt-3">
          <button
            phx-click="show_frame_details"
            phx-value-frame_id={@frame.id}
            class="text-xs text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-200"
          >
            View Details →
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp frames_list(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
      <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
        <thead class="bg-gray-50 dark:bg-gray-700">
          <tr>
            <th class="px-6 py-3 text-left">
              <input
                type="checkbox"
                phx-click="select_all"
                class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
              />
            </th>
            <.sortable_header field="id" sort_by={@sort_by} sort_order={@sort_order} label="ID" />
            <.sortable_header field="type" sort_by={@sort_by} sort_order={@sort_order} label="Type" />
            <.sortable_header field="level" sort_by={@sort_by} sort_order={@sort_order} label="Level" />
            <.sortable_header
              field="created_at"
              sort_by={@sort_by}
              sort_order={@sort_order}
              label="Created"
            />
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Actions
            </th>
          </tr>
        </thead>
        <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
          <%= for frame <- @frames do %>
            <tr class={
              if MapSet.member?(@selected, frame.id),
                do: "bg-blue-50 dark:bg-blue-900/20",
                else: "hover:bg-gray-50 dark:hover:bg-gray-700"
            }>
              <td class="px-6 py-4 whitespace-nowrap">
                <input
                  type="checkbox"
                  checked={MapSet.member?(@selected, frame.id)}
                  phx-click="select_frame"
                  phx-value-frame_id={frame.id}
                  class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                />
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                {frame.id}
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                {frame.type}
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                {frame.level}
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                {format_timestamp(frame.meta.created_at)}
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm font-medium">
                <button
                  phx-click="show_frame_details"
                  phx-value-frame_id={frame.id}
                  class="text-blue-600 dark:text-blue-400 hover:text-blue-900 dark:hover:text-blue-200"
                >
                  Details
                </button>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  defp sortable_header(assigns) do
    ~H"""
    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
      <button
        phx-click="sort"
        phx-value-by={@field}
        class="flex items-center space-x-1 hover:text-gray-700 dark:hover:text-gray-200"
      >
        <span>{@label}</span>
        <%= if @sort_by == @field do %>
          <%= if @sort_order == "asc" do %>
            <svg class="h-4 w-4" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M14.707 12.707a1 1 0 01-1.414 0L10 9.414l-3.293 3.293a1 1 0 01-1.414-1.414l4-4a1 1 0 011.414 0l4 4a1 1 0 010 1.414z"
                clip-rule="evenodd"
              >
              </path>
            </svg>
          <% else %>
            <svg class="h-4 w-4" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z"
                clip-rule="evenodd"
              >
              </path>
            </svg>
          <% end %>
        <% end %>
      </button>
    </th>
    """
  end

  defp frames_graph(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
        Frame Relationship Graph
      </h3>
      <div id="frame-graph" class="h-96 border border-gray-200 dark:border-gray-700 rounded">
        <div class="flex items-center justify-center h-full text-gray-500 dark:text-gray-400">
          Interactive graph visualization coming soon...
        </div>
      </div>
    </div>
    """
  end

  defp create_frame_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 z-50 overflow-y-auto">
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <div
          class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity"
          phx-click="hide_create_modal"
        >
        </div>

        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
          <div class="bg-white dark:bg-gray-800 px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
              Create New Frame
            </h3>

            <form phx-submit="create_frame">
              <div class="space-y-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Frame ID
                  </label>
                  <input
                    type="text"
                    name="frame[id]"
                    required
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white sm:text-sm"
                    placeholder="frame-001"
                  />
                </div>

                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Type
                  </label>
                  <select
                    name="frame[type]"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white sm:text-sm"
                  >
                    <option value="user_input">User Input</option>
                    <option value="sensor_data">Sensor Data</option>
                    <option value="analysis_result">Analysis Result</option>
                    <option value="decision">Decision</option>
                  </select>
                </div>

                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Content (JSON)
                  </label>
                  <textarea
                    name="frame[slots]"
                    rows="4"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white sm:text-sm"
                    placeholder='{"text": "Hello world", "confidence": 0.95}'
                  ></textarea>
                </div>
              </div>

              <div class="mt-6 flex justify-end space-x-3">
                <button
                  type="button"
                  phx-click="hide_create_modal"
                  class="bg-white dark:bg-gray-700 py-2 px-4 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  class="bg-blue-600 py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
                >
                  Create Frame
                </button>
              </div>
            </form>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp frame_details_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 z-50 overflow-y-auto">
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <div
          class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity"
          phx-click="hide_details_modal"
        >
        </div>

        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-2xl sm:w-full">
          <div class="bg-white dark:bg-gray-800 px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
            <div class="flex justify-between items-start mb-4">
              <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
                Frame Details: {@frame.id}
              </h3>
              <button
                phx-click="hide_details_modal"
                class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-200"
              >
                <svg class="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M6 18L18 6M6 6l12 12"
                  >
                  </path>
                </svg>
              </button>
            </div>

            <div class="space-y-4">
              <div class="grid grid-cols-2 gap-4">
                <div>
                  <label class="block text-sm font-medium text-gray-500 dark:text-gray-400">
                    Type
                  </label>
                  <p class="text-sm text-gray-900 dark:text-white">{@frame.type}</p>
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-500 dark:text-gray-400">
                    Level
                  </label>
                  <p class="text-sm text-gray-900 dark:text-white">{@frame.level}</p>
                </div>
              </div>

              <div>
                <label class="block text-sm font-medium text-gray-500 dark:text-gray-400">
                  Content
                </label>
                <pre class="mt-1 text-sm bg-gray-100 dark:bg-gray-700 p-3 rounded-md overflow-auto max-h-64"><%= Jason.encode!(@frame.slots, pretty: true) %></pre>
              </div>

              <%= if @frame.tags && length(@frame.tags) > 0 do %>
                <div>
                  <label class="block text-sm font-medium text-gray-500 dark:text-gray-400">
                    Tags
                  </label>
                  <div class="mt-1 flex flex-wrap gap-2">
                    <%= for tag <- @frame.tags do %>
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200">
                        {tag}
                      </span>
                    <% end %>
                  </div>
                </div>
              <% end %>

              <div>
                <label class="block text-sm font-medium text-gray-500 dark:text-gray-400">
                  Metadata
                </label>
                <pre class="mt-1 text-sm bg-gray-100 dark:bg-gray-700 p-3 rounded-md overflow-auto max-h-32"><%= Jason.encode!(@frame.meta, pretty: true) %></pre>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
    </div>
    """
  end

  # Helper Functions

  defp load_frames_data(socket) do
    frames = get_mock_frames()

    socket
    |> assign(:loading, false)
    |> assign(:frames, frames)
    |> assign(:frame_metrics, calculate_frame_metrics(frames))
    |> apply_filters_and_search()
  end

  defp get_mock_frames do
    # Mock frame data for demonstration
    [
      %{
        id: "user-input-001",
        type: :user_input,
        level: :raw,
        slots: %{text: "What is the weather in Prague?", user_id: "alice"},
        tags: [:weather, :query],
        meta: %{created_at: DateTime.truncate(DateTime.utc_now(), :second), version: 1}
      },
      %{
        id: "analysis-001",
        type: :text_analysis,
        level: :features,
        slots: %{intent: :weather_query, entities: ["Prague"], confidence: 0.95},
        tags: [:analysis, :nlp],
        meta: %{created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-60), version: 1}
      }
    ]
  end

  defp apply_filters_and_search(socket) do
    frames = socket.assigns.frames
    query = socket.assigns.search_query
    filters = socket.assigns.filters
    sort_by = socket.assigns.sort_by
    sort_order = socket.assigns.sort_order

    filtered_frames =
      frames
      |> filter_by_search(query)
      |> filter_by_criteria(filters)
      |> sort_frames(sort_by, sort_order)

    assign(socket, :filtered_frames, filtered_frames)
  end

  defp filter_by_search(frames, ""), do: frames

  defp filter_by_search(frames, query) do
    query_lower = String.downcase(query)

    Enum.filter(frames, fn frame ->
      String.contains?(String.downcase(frame.id), query_lower) ||
        String.contains?(String.downcase(to_string(frame.type)), query_lower)
    end)
  end

  defp filter_by_criteria(frames, filters) do
    frames
    |> filter_by_level(filters.level)
    |> filter_by_type(filters.type)
  end

  defp filter_by_level(frames, "all"), do: frames

  defp filter_by_level(frames, level) do
    level_atom = String.to_existing_atom(level)
    Enum.filter(frames, &(&1.level == level_atom))
  end

  defp filter_by_type(frames, "all"), do: frames

  defp filter_by_type(frames, type) do
    type_atom = String.to_existing_atom(type)
    Enum.filter(frames, &(&1.type == type_atom))
  end

  defp sort_frames(frames, sort_by, sort_order) do
    sorted =
      case sort_by do
        "id" -> Enum.sort_by(frames, & &1.id)
        "type" -> Enum.sort_by(frames, & &1.type)
        "level" -> Enum.sort_by(frames, & &1.level)
        "created_at" -> Enum.sort_by(frames, & &1.meta.created_at)
        _ -> frames
      end

    if sort_order == "desc", do: Enum.reverse(sorted), else: sorted
  end

  defp merge_filters(current_filters, new_filters) do
    Map.merge(current_filters, new_filters)
  end

  defp calculate_frame_metrics(frames) do
    %{
      raw_count: Enum.count(frames, &(&1.level == :raw)),
      features_count: Enum.count(frames, &(&1.level == :features)),
      analysis_count: Enum.count(frames, &(&1.level == :analysis)),
      decisions_count: Enum.count(frames, &(&1.level == :decisions))
    }
  end

  defp update_frame_metrics(socket) do
    metrics = calculate_frame_metrics(socket.assigns.frames)
    assign(socket, :frame_metrics, metrics)
  end

  defp create_frame_from_params(params) do
    # Mock frame creation - would integrate with Blackboard.create_frame() in real implementation
    frame_id = params["id"] || "frame-#{System.unique_integer([:positive])}"
    frame_type = String.to_existing_atom(params["type"] || "user_input")

    slots =
      case Jason.decode(params["slots"] || "{}") do
        {:ok, slots} -> slots
        {:error, _} -> %{}
      end

    frame = %{
      id: frame_id,
      type: frame_type,
      level: :raw,
      slots: slots,
      tags: [],
      meta: %{created_at: DateTime.truncate(DateTime.utc_now(), :second), version: 1}
    }

    {:ok, frame}
  end

  defp format_timestamp(datetime) do
    case DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  # Tab button component
  defp tab_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "border-b-2 py-3 px-1 text-sm font-medium transition-colors whitespace-nowrap inline-flex items-center",
        if(@tab == @active_tab,
          do: "border-indigo-600 text-indigo-600 dark:border-indigo-400 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
      aria-current={if @tab == @active_tab, do: "page", else: false}
    >
      <span class="mr-2">{@icon}</span>
      {@label}
    </button>
    """
  end
end
