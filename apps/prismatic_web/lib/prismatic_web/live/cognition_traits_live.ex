defmodule PrismaticWeb.CognitionTraitsLive do
  @moduledoc """
  Cognition Traits Management LiveView.

  Provides comprehensive interface for managing cognitive traits including:
  - Trait definition and configuration
  - Trait assignment to entities
  - Trait strength management
  - Trait category organization
  - Real-time trait monitoring
  - Trait inheritance and propagation
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Navigation

  alias Prismatic.Traits

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to trait events
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "cognition:traits")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "traits:assignments")

      # Start periodic updates
      :timer.send_interval(5000, self(), :update_trait_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Cognition Traits")
      |> assign(:current_page, :cognition)
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:selected_trait, nil)
      |> assign(:show_create_modal, false)
      |> assign(:show_assign_modal, false)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "overview"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("show_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, true)}
  end

  @impl true
  def handle_event("hide_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, false)}
  end

  @impl true
  def handle_event("create_trait", %{"trait" => trait_params}, socket) do
    case Traits.create_trait(trait_params) do
      {:ok, trait} ->
        socket =
          socket
          |> put_flash(:info, "Trait created successfully: #{trait.name}")
          |> assign(:show_create_modal, false)
          |> load_traits()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create trait: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("select_trait", %{"trait_id" => trait_id}, socket) do
    trait = Enum.find(socket.assigns.available_traits, &(&1.id == trait_id))
    {:noreply, assign(socket, :selected_trait, trait)}
  end

  @impl true
  def handle_event("show_assign_modal", %{"trait_id" => trait_id}, socket) do
    trait = Enum.find(socket.assigns.available_traits, &(&1.id == trait_id))

    socket =
      socket
      |> assign(:selected_trait, trait)
      |> assign(:show_assign_modal, true)

    {:noreply, socket}
  end

  @impl true
  def handle_event("hide_assign_modal", _params, socket) do
    {:noreply, assign(socket, :show_assign_modal, false)}
  end

  @impl true
  def handle_event("assign_trait", %{"assignment" => assignment_params}, socket) do
    case Traits.assign_trait(assignment_params) do
      {:ok, assignment} ->
        socket =
          socket
          |> put_flash(:info, "Trait assigned successfully")
          |> assign(:show_assign_modal, false)
          |> load_trait_assignments()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to assign trait: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("delete_trait", %{"trait_id" => trait_id}, socket) do
    case Traits.delete_trait(trait_id) do
      {:ok, _} ->
        socket =
          socket
          |> put_flash(:info, "Trait deleted successfully")
          |> load_traits()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to delete trait: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_trait_metrics, socket) do
    socket =
      socket
      |> update_trait_metrics()
      |> update_assignment_stats()

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <.auto_breadcrumb
          current_page={:cognition}
          current_path="/cognition/traits"
          page_title="Cognition Traits"
        />
      </div>

      <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🏷️ Cognition Traits Management"
          subtitle="Define, assign, and monitor behavioral traits across cognitive entities"
        />
      </div>

      <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="definitions" active_tab={@active_tab} label="Definitions" icon="📝" />
            <.tab_button tab="assignments" active_tab={@active_tab} label="Assignments" icon="🔗" />
            <.tab_button tab="categories" active_tab={@active_tab} label="Categories" icon="📂" />
            <.tab_button tab="analytics" active_tab={@active_tab} label="Analytics" icon="📊" />
          </nav>
        </div>
      </div>

      <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <%= case @active_tab do %>
            <% "overview" -> %>
              <.overview_tab {assigns} />
            <% "definitions" -> %>
              <.definitions_tab {assigns} />
            <% "assignments" -> %>
              <.assignments_tab {assigns} />
            <% "categories" -> %>
              <.categories_tab {assigns} />
            <% "analytics" -> %>
              <.analytics_tab {assigns} />
            <% _ -> %>
              <.overview_tab {assigns} />
          <% end %>
        <% end %>
      </div>

      <!-- Create Trait Modal -->
      <%= if @show_create_modal do %>
        <.create_trait_modal {assigns} />
      <% end %>

      <!-- Assign Trait Modal -->
      <%= if @show_assign_modal do %>
        <.assign_trait_modal {assigns} />
      <% end %>
    </div>
    """
  end

  # Tab Components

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
          else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
      aria-current={if @tab == @active_tab, do: "page", else: false}
    >
      <span class="mr-2">{@icon}</span>
      {@label}
    </button>
    """
  end

  # Overview Tab
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Traits System Status -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.trait_stat_card
          title="Total Traits"
          value={@traits_count}
          icon="🏷️"
          color="blue"
          subtitle={"#{@active_traits} active"}
        />
        <.trait_stat_card
          title="Categories"
          value={@trait_categories_count}
          icon="📂"
          color="green"
          subtitle={"#{@custom_categories} custom"}
        />
        <.trait_stat_card
          title="Assignments"
          value={@total_assignments}
          icon="🔗"
          color="purple"
          subtitle={"#{@active_assignments} active"}
        />
        <.trait_stat_card
          title="Avg Strength"
          value={"#{@avg_trait_strength}%"}
          icon="💪"
          color="yellow"
          subtitle="across all entities"
        />
      </div>

      <!-- Quick Actions -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Quick Actions
        </h3>
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <button
            phx-click="show_create_modal"
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" />
            Create Trait
          </button>
          <.link
            navigate="/cognition/traits?tab=definitions"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-document-text" class="w-4 h-4 mr-2" />
            Manage Definitions
          </.link>
          <.link
            navigate="/cognition/traits?tab=assignments"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-link" class="w-4 h-4 mr-2" />
            View Assignments
          </.link>
          <button
            phx-click="refresh_data"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" />
            Refresh
          </button>
        </div>
      </div>

      <!-- Recent Trait Activity -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <.activity_card title="Recent Trait Changes" items={@recent_trait_changes} type="trait" />
        <.activity_card title="Recent Assignments" items={@recent_assignments} type="assignment" />
      </div>
    </div>
    """
  end

  # Definitions Tab
  defp definitions_tab(assigns) do
    ~H"""
    """
  end

  # Definitions Tab
  defp definitions_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Definitions Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Trait Definitions
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Define and configure behavioral traits for cognitive entities
            </p>
          </div>
          <button
            phx-click="show_create_modal"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" />
            Create Trait
          </button>
        </div>

        <!-- Traits Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.trait_stat_card
            title="Total Traits"
            value={@traits_count}
            icon="🏷️"
            color="blue"
          />
          <.trait_stat_card
            title="Active Traits"
            value={@active_traits}
            icon="✅"
            color="green"
          />
          <.trait_stat_card
            title="Categories"
            value={@trait_categories_count}
            icon="📂"
            color="purple"
          />
          <.trait_stat_card
            title="Assignments"
            value={@total_assignments}
            icon="🔗"
            color="yellow"
          />
        </div>
      </div>

      <!-- Traits Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <%= for trait <- @available_traits do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex items-start justify-between mb-4">
              <div class="flex-1">
                <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                  {trait.name}
                </h4>
                <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                  {trait.description}
                </p>
              </div>
              <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                {trait.category || "General"}
              </span>
            </div>

            <div class="space-y-2 mb-4">
              <div class="flex items-center justify-between text-sm">
                <span class="text-gray-500 dark:text-gray-400">Assignments:</span>
                <span class="font-medium text-gray-900 dark:text-white">{trait.assignment_count || 0}</span>
              </div>
              <div class="flex items-center justify-between text-sm">
                <span class="text-gray-500 dark:text-gray-400">Strength Range:</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {trait.min_strength || 0.0} - {trait.max_strength || 1.0}
                </span>
              </div>
              <div class="flex items-center justify-between text-sm">
                <span class="text-gray-500 dark:text-gray-400">Status:</span>
                <span class={[
                  "inline-flex items-center px-2 py-0.5 rounded text-xs font-medium",
                  if(trait.active, do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", else: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300")
                ]}>
                  {if trait.active, do: "Active", else: "Inactive"}
                </span>
              </div>
            </div>

            <div class="flex items-center justify-between">
              <button
                phx-click="show_assign_modal"
                phx-value-trait_id={trait.id}
                class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm font-medium"
              >
                Assign
              </button>
              <div class="flex items-center space-x-2">
                <button
                  phx-click="select_trait"
                  phx-value-trait_id={trait.id}
                  class="text-gray-600 hover:text-gray-900 dark:text-gray-400 dark:hover:text-gray-300 text-sm"
                >
                  Edit
                </button>
                <button
                  phx-click="delete_trait"
                  phx-value-trait_id={trait.id}
                  class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 text-sm"
                  data-confirm="Are you sure you want to delete this trait?"
                >
                  Delete
                </button>
              </div>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Assignments Tab
  defp assignments_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Assignments Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Trait Assignments
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Monitor and manage trait assignments across all cognitive entities
        </p>

        <!-- Assignment Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.trait_stat_card
            title="Total Assignments"
            value={@total_assignments}
            icon="🔗"
            color="blue"
          />
          <.trait_stat_card
            title="Active Assignments"
            value={@active_assignments}
            icon="✅"
            color="green"
          />
          <.trait_stat_card
            title="Entities with Traits"
            value={@entities_with_traits}
            icon="🎯"
            color="purple"
          />
          <.trait_stat_card
            title="Avg Traits per Entity"
            value={@avg_traits_per_entity}
            icon="📊"
            color="yellow"
          />
        </div>
      </div>

      <!-- Assignment List -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-medium text-gray-900 dark:text-white">Current Assignments</h4>
        </div>
        <div class="p-6">
          <%= if Enum.empty?(@trait_assignments) do %>
            <div class="text-center py-8">
              <div class="text-gray-500 dark:text-gray-400">
                <p class="text-lg mb-2">No trait assignments found</p>
                <p class="text-sm">Create traits and assign them to entities to get started</p>
              </div>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for assignment <- @trait_assignments do %>
                <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div>
                    <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                      {assignment.trait_name} → {assignment.entity_type}:{assignment.entity_id}
                    </h5>
                    <p class="text-xs text-gray-500 dark:text-gray-400">
                      Strength: {Float.round(assignment.strength, 2)} •
                      Assigned: {format_timestamp(assignment.assigned_at)}
                    </p>
                  </div>
                  <div class="flex items-center space-x-2">
                    <span class={[
                      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                      if(assignment.active, do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", else: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300")
                    ]}>
                      {if assignment.active, do: "Active", else: "Inactive"}
                    </span>
                    <button
                      class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
                    >
                      Edit
                    </button>
                    <button
                      class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 text-sm"
                    >
                      Remove
                    </button>
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Categories Tab
  defp categories_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Categories Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Trait Categories
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Organize traits into logical categories for better management
        </p>

        <!-- Category Grid -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          <%= for category <- @trait_categories do %>
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="flex items-center justify-between mb-3">
                <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                  {category.name}
                </h4>
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {category.trait_count} traits
                </span>
              </div>
              <p class="text-sm text-gray-600 dark:text-gray-300 mb-3">
                {category.description}
              </p>
              <div class="flex items-center justify-between">
                <span class="text-xs text-gray-500 dark:text-gray-400">
                  {category.assignment_count} assignments
                </span>
                <button class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm">
                  View Traits
                </button>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Analytics Tab
  defp analytics_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Analytics Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Trait Analytics
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">Analytics dashboard coming soon</p>
            <p class="text-sm">Detailed trait usage and performance analytics will be available here</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Modal Components

  defp create_trait_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 z-50 overflow-y-auto" aria-labelledby="modal-title" role="dialog" aria-modal="true">
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
          <div class="p-6">
            <div class="flex items-center justify-between mb-4">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                Create New Trait
              </h3>
              <button
                phx-click="hide_create_modal"
                class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
              >
                <.icon name="hero-x-mark" class="w-5 h-5" />
              </button>
            </div>
            <form phx-submit="create_trait">
              <div class="space-y-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Trait Name
                  </label>
                  <input
                    type="text"
                    name="trait[name]"
                    required
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    placeholder="e.g., Analytical"
                  />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Description
                  </label>
                  <textarea
                    name="trait[description]"
                    rows="3"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    placeholder="Describe the trait's behavioral characteristics"
                  ></textarea>
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Category
                  </label>
                  <select
                    name="trait[category]"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                  >
                    <option value="cognitive">Cognitive</option>
                    <option value="behavioral">Behavioral</option>
                    <option value="emotional">Emotional</option>
                    <option value="social">Social</option>
                    <option value="operational">Operational</option>
                  </select>
                </div>
                <div class="grid grid-cols-2 gap-4">
                  <div>
                    <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                      Min Strength
                    </label>
                    <input
                      type="number"
                      name="trait[min_strength]"
                      min="0"
                      max="1"
                      step="0.1"
                      value="0.0"
                      class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    />
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                      Max Strength
                    </label>
                    <input
                      type="number"
                      name="trait[max_strength]"
                      min="0"
                      max="1"
                      step="0.1"
                      value="1.0"
                      class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    />
                  </div>
                </div>
                <div class="flex justify-end space-x-3">
                  <button
                    type="button"
                    phx-click="hide_create_modal"
                    class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
                  >
                    Create Trait
                  </button>
                </div>
              </div>
            </form>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp assign_trait_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 z-50 overflow-y-auto" aria-labelledby="modal-title" role="dialog" aria-modal="true">
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
          <div class="p-6">
            <div class="flex items-center justify-between mb-4">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                Assign Trait: {if @selected_trait, do: @selected_trait.name, else: ""}
              </h3>
              <button
                phx-click="hide_assign_modal"
                class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
              >
                <.icon name="hero-x-mark" class="w-5 h-5" />
              </button>
            </div>
            <form phx-submit="assign_trait">
              <input type="hidden" name="assignment[trait_id]" value={if @selected_trait, do: @selected_trait.id, else: ""} />
              <div class="space-y-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Entity Type
                  </label>
                  <select
                    name="assignment[entity_type]"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                  >
                    <option value="agent">Agent</option>
                    <option value="society">Society</option>
                    <option value="investigation">Investigation</option>
                  </select>
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Entity ID
                  </label>
                  <input
                    type="text"
                    name="assignment[entity_id]"
                    required
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    placeholder="e.g., agent_001"
                  />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Strength
                  </label>
                  <input
                    type="number"
                    name="assignment[strength]"
                    min="0"
                    max="1"
                    step="0.1"
                    value="0.5"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                  />
                </div>
                <div class="flex justify-end space-x-3">
                  <button
                    type="button"
                    phx-click="hide_assign_modal"
                    class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
                  >
                    Assign Trait
                  </button>
                </div>
              </div>
            </form>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    socket
    |> assign(:loading, false)
    |> assign(:error, nil)
    |> load_traits()
    |> load_trait_assignments()
    |> load_trait_categories()
    |> load_trait_metrics()
  end

  defp load_traits(socket) do
    traits = Traits.list_traits()

    socket
    |> assign(:available_traits, traits)
    |> assign(:traits_count, length(traits))
    |> assign(:active_traits, Enum.count(traits, & &1.active))
  end

  defp load_trait_assignments(socket) do
    # Mock assignment data
    assignments = [
      %{
        trait_name: "Analytical",
        entity_type: "agent",
        entity_id: "osint-analyst-001",
        strength: 0.8,
        active: true,
        assigned_at: DateTime.utc_now()
      }
    ]

    socket
    |> assign(:trait_assignments, assignments)
    |> assign(:total_assignments, length(assignments))
    |> assign(:active_assignments, Enum.count(assignments, & &1.active))
    |> assign(:entities_with_traits, 5)
    |> assign(:avg_traits_per_entity, 2.3)
  end

  defp load_trait_categories(socket) do
    categories = [
      %{name: "Cognitive", description: "Mental processing traits", trait_count: 5, assignment_count: 12},
      %{name: "Behavioral", description: "Action-oriented traits", trait_count: 3, assignment_count: 8},
      %{name: "Emotional", description: "Emotional response traits", trait_count: 4, assignment_count: 6},
      %{name: "Social", description: "Interpersonal traits", trait_count: 2, assignment_count: 4},
      %{name: "Operational", description: "Task execution traits", trait_count: 3, assignment_count: 7}
    ]

    socket
    |> assign(:trait_categories, categories)
    |> assign(:trait_categories_count, length(categories))
    |> assign(:custom_categories, 2)
  end

  defp load_trait_metrics(socket) do
    socket
    |> assign(:avg_trait_strength, 67.5)
    |> assign(:recent_trait_changes, [])
    |> assign(:recent_assignments, [])
  end

  defp update_trait_metrics(socket), do: socket
  defp update_assignment_stats(socket), do: socket

  defp format_timestamp(datetime) do
    case DateTime.diff(DateTime.utc_now(), datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  # Component Functions

  defp trait_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <span class="text-2xl">{@icon}</span>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                {@title}
              </dt>
              <dd class={[
                "text-lg font-medium",
                case @color do
                  "green" -> "text-green-600 dark:text-green-400"
                  "blue" -> "text-blue-600 dark:text-blue-400"
                  "purple" -> "text-purple-600 dark:text-purple-400"
                  "yellow" -> "text-yellow-600 dark:text-yellow-400"
                  "indigo" -> "text-indigo-600 dark:text-indigo-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
              <%= if assigns[:subtitle] do %>
                <dd class="text-sm text-gray-500 dark:text-gray-400">
                  {@subtitle}
                </dd>
              <% end %>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp activity_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
      <div class="p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          {@title}
        </h3>
        <div class="space-y-3 max-h-64 overflow-y-auto">
          <%= if Enum.empty?(@items) do %>
            <div class="text-gray-500 dark:text-gray-400 text-sm italic">
              No recent activity
            </div>
          <% else %>
            <%= for item <- Enum.take(@items, 10) do %>
              <div class="flex items-center space-x-3 p-2 rounded-lg bg-gray-50 dark:bg-gray-700">
                <div class="flex-shrink-0">
                  <span class="inline-flex items-center justify-center h-8 w-8 rounded-full bg-blue-100 dark:bg-blue-900">
                    <span class="text-sm font-medium text-blue-600 dark:text-blue-400">T</span>
                  </span>
                </div>
                <div class="flex-1 min-w-0">
                  <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
                    Trait Activity
                  </p>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    Description
                  </p>
                </div>
                <div class="text-xs text-gray-400 dark:text-gray-500">
                  Now
                </div>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Loading Spinner
  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
    </div>
    """
  end
end
