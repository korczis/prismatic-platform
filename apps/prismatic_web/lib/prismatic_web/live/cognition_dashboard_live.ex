defmodule PrismaticWeb.CognitionDashboardLive do
  @moduledoc """
  Cognition Management Dashboard LiveView.

  Provides comprehensive interface for managing the cognitive layer including:
  - Traits management and assignment
  - Modalities monitoring and control
  - Entity state visualization
  - Cognitive snapshots and history
  - Real-time cognitive metrics
  - State mutation and propagation
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Cognition
  alias Prismatic.Modalities
  alias Prismatic.Traits

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to cognition events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognition:traits")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognition:modalities")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cognition:entities")

      # Start periodic updates
      :timer.send_interval(3000, self(), :update_cognitive_state)
    end

    socket =
      socket
      |> assign(:page_title, "Cognition Dashboard")
      |> assign(:current_page, :cognition)
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "overview"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    route =
      case tab do
        "traits" -> "/cognition/traits"
        "modalities" -> "/cognition/modalities"
        "entities" -> "/cognition/entities"
        "snapshots" -> "/cognition/snapshots"
        "analytics" -> "/cognition/analytics"
        _ -> "/cognition"
      end

    {:noreply, push_navigate(socket, to: route)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_trait", %{"trait" => trait_params}, socket) do
    # Start telemetry span
    start_time = System.monotonic_time(:millisecond)

    # Comprehensive error handling for trait creation with telemetry and logging
    case Traits.create_trait(trait_params) do
      {:ok, trait} ->
        # Emit success telemetry
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :trait_created],
          %{duration: duration},
          %{trait_name: trait.name, user: "dashboard_user"}
        )

        socket =
          socket
          |> put_flash(:info, "Trait created successfully: #{trait.name}")
          |> load_traits()

        {:noreply, socket}

      # Validation errors from Ecto changeset
      {:error, %Ecto.Changeset{} = changeset} ->
        duration = System.monotonic_time(:millisecond) - start_time
        validation_errors = format_changeset_errors(changeset)

        :telemetry.execute(
          [:prismatic_web, :cognition, :trait_creation_failed],
          %{duration: duration},
          %{reason: :validation_error, field_count: length(changeset.errors)}
        )

        Logger.warning("Trait creation validation failed",
          errors: validation_errors,
          trait_params: trait_params
        )

        {:noreply, put_flash(socket, :error, "Validation failed: #{validation_errors}")}

      # Database connection issues
      {:error, :database_unavailable} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :trait_creation_failed],
          %{duration: duration},
          %{reason: :database_unavailable}
        )

        Logger.error("Trait creation failed: Database unavailable")

        {:noreply, put_flash(socket, :error, "Service temporarily unavailable. Please try again.")}

      # Duplicate trait name
      {:error, :duplicate_trait} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :trait_creation_failed],
          %{duration: duration},
          %{reason: :duplicate_trait, trait_name: trait_params["name"]}
        )

        Logger.info("Trait creation failed: Duplicate trait name",
          trait_name: trait_params["name"]
        )

        {:noreply, put_flash(socket, :error, "Trait '#{trait_params["name"]}' already exists.")}

      # Generic fallback for unexpected errors
      {:error, reason} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :trait_creation_failed],
          %{duration: duration},
          %{reason: :unknown, details: inspect(reason)}
        )

        Logger.error("Trait creation failed with unexpected error",
          reason: inspect(reason),
          trait_params: trait_params
        )

        {:noreply, put_flash(socket, :error, "Failed to create trait. Please try again.")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_modality", %{"modality" => modality_params}, socket) do
    # Start telemetry span
    start_time = System.monotonic_time(:millisecond)

    # Comprehensive error handling for modality creation with telemetry and logging
    case Modalities.create_modality(modality_params) do
      {:ok, modality} ->
        # Emit success telemetry
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :modality_created],
          %{duration: duration},
          %{modality_name: modality.name, dtype: modality.dtype, user: "dashboard_user"}
        )

        socket =
          socket
          |> put_flash(:info, "Modality created successfully: #{modality.name}")
          |> load_modalities()

        {:noreply, socket}

      # Validation errors from Ecto changeset
      {:error, %Ecto.Changeset{} = changeset} ->
        duration = System.monotonic_time(:millisecond) - start_time
        validation_errors = format_changeset_errors(changeset)

        :telemetry.execute(
          [:prismatic_web, :cognition, :modality_creation_failed],
          %{duration: duration},
          %{reason: :validation_error, field_count: length(changeset.errors)}
        )

        Logger.warning("Modality creation validation failed",
          errors: validation_errors,
          modality_params: modality_params
        )

        {:noreply, put_flash(socket, :error, "Validation failed: #{validation_errors}")}

      # Database connection issues
      {:error, :database_unavailable} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :modality_creation_failed],
          %{duration: duration},
          %{reason: :database_unavailable}
        )

        Logger.error("Modality creation failed: Database unavailable")

        {:noreply, put_flash(socket, :error, "Service temporarily unavailable. Please try again.")}

      # Invalid data type
      {:error, :invalid_dtype} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :modality_creation_failed],
          %{duration: duration},
          %{reason: :invalid_dtype, dtype: modality_params["dtype"]}
        )

        Logger.warning("Modality creation failed: Invalid data type",
          dtype: modality_params["dtype"]
        )

        {:noreply,
         put_flash(socket, :error, "Invalid data type '#{modality_params["dtype"]}'. Please select a valid type.")}

      # Duplicate modality slug
      {:error, :duplicate_modality} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :modality_creation_failed],
          %{duration: duration},
          %{reason: :duplicate_modality, slug: modality_params["slug"]}
        )

        Logger.info("Modality creation failed: Duplicate modality slug",
          slug: modality_params["slug"]
        )

        {:noreply, put_flash(socket, :error, "Modality '#{modality_params["slug"]}' already exists.")}

      # Generic fallback for unexpected errors
      {:error, reason} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :modality_creation_failed],
          %{duration: duration},
          %{reason: :unknown, details: inspect(reason)}
        )

        Logger.error("Modality creation failed with unexpected error",
          reason: inspect(reason),
          modality_params: modality_params
        )

        {:noreply, put_flash(socket, :error, "Failed to create modality. Please try again.")}
    end
  end

  @impl true
  def handle_event(
        "update_entity_modality",
        %{"entity_type" => entity_type, "entity_id" => entity_id, "modality" => modality, "value" => value},
        socket
      ) do
    # ARCHER SUPREME SECURITY: Use centralized entity type validation
    case PrismaticWeb.Security.EntityTypeValidator.validate(entity_type) do
      {:ok, entity_type_atom} ->
        case Modalities.set_state(entity_type_atom, entity_id, modality, String.to_float(value), %{
               actor: "dashboard_user",
               reason: "manual_update"
             }) do
          {:ok, _event} ->
            socket =
              socket
              |> put_flash(:info, "Modality updated: #{modality} = #{value}")
              |> load_entities()

            {:noreply, socket}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed to update modality: #{inspect(reason)}")}
        end

      {:error, :invalid_entity_type} ->
        {:noreply, put_flash(socket, :error, "Invalid entity type: #{entity_type}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_snapshot", %{"entities" => entities}, socket) do
    entities_list =
      case entities do
        "all" -> :all
        _ -> []
      end

    # Start telemetry span
    start_time = System.monotonic_time(:millisecond)

    # Comprehensive error handling for snapshot creation
    case Cognition.create_snapshot(entities: entities_list, include_history: true) do
      {:ok, snapshot} ->
        # Emit success telemetry
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :snapshot_created],
          %{duration: duration, snapshot_size_bytes: calculate_snapshot_size(snapshot) * 1024},
          %{
            snapshot_id: snapshot.snapshot_id,
            entity_count: count_entities_in_snapshot(snapshot),
            user: "dashboard_user"
          }
        )

        Logger.info("Cognitive snapshot created successfully",
          snapshot_id: snapshot.snapshot_id,
          entity_count: count_entities_in_snapshot(snapshot),
          duration_ms: duration
        )

        socket =
          socket
          |> put_flash(:info, "Cognitive snapshot created: #{snapshot.snapshot_id}")
          |> update(:recent_snapshots, fn snapshots -> [snapshot | Enum.take(snapshots, 9)] end)

        {:noreply, socket}

      # Storage backend unavailable or connection issues
      {:error, :storage_unavailable} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :snapshot_creation_failed],
          %{duration: duration},
          %{reason: :storage_unavailable, entities_requested: entities_list}
        )

        Logger.error("Snapshot creation failed: Storage backend unavailable",
          entities_requested: entities_list,
          duration_ms: duration
        )

        {:noreply, put_flash(socket, :error, "Storage service temporarily unavailable. Please try again in a moment.")}

      # Insufficient storage space for snapshot
      {:error, :insufficient_storage} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :snapshot_creation_failed],
          %{duration: duration},
          %{reason: :insufficient_storage, entities_requested: entities_list}
        )

        Logger.warning("Snapshot creation failed: Insufficient storage space",
          entities_requested: entities_list
        )

        {:noreply,
         put_flash(socket, :error, "Insufficient storage space. Please free up space or contact administrator.")}

      # No entities found to snapshot
      {:error, :no_entities_found} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :snapshot_creation_failed],
          %{duration: duration},
          %{reason: :no_entities_found, entities_requested: entities_list}
        )

        Logger.info("Snapshot creation skipped: No entities found",
          entities_requested: entities_list
        )

        {:noreply, put_flash(socket, :info, "No entities available for snapshot.")}

      # Snapshot operation timeout
      {:error, :snapshot_timeout} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :snapshot_creation_failed],
          %{duration: duration},
          %{reason: :snapshot_timeout, entities_requested: entities_list}
        )

        Logger.error("Snapshot creation failed: Operation timeout",
          entities_requested: entities_list,
          duration_ms: duration
        )

        {:noreply, put_flash(socket, :error, "Snapshot creation timed out. Try again with fewer entities.")}

      # Validation errors from snapshot creation
      {:error, %Ecto.Changeset{} = changeset} ->
        duration = System.monotonic_time(:millisecond) - start_time
        validation_errors = format_changeset_errors(changeset)

        :telemetry.execute(
          [:prismatic_web, :cognition, :snapshot_creation_failed],
          %{duration: duration},
          %{reason: :validation_error, field_count: length(changeset.errors)}
        )

        Logger.warning("Snapshot creation validation failed",
          errors: validation_errors,
          entities_requested: entities_list
        )

        {:noreply, put_flash(socket, :error, "Snapshot validation failed: #{validation_errors}")}

      # Generic fallback for unexpected errors
      {:error, reason} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :cognition, :snapshot_creation_failed],
          %{duration: duration},
          %{reason: :unknown, details: inspect(reason)}
        )

        Logger.error("Snapshot creation failed with unexpected error",
          reason: inspect(reason),
          entities_requested: entities_list,
          duration_ms: duration
        )

        {:noreply, put_flash(socket, :error, "Failed to create snapshot. Please try again.")}
    end
  end

  @impl true
  def handle_info(:update_cognitive_state, socket) do
    socket =
      socket
      |> update_cognitive_metrics()
      |> update_entity_states()

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:cognition}
          current_path="/cognition"
          page_title="Cognition Dashboard"
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🧠 Cognition Management Dashboard"
          subtitle="Monitor and manage traits, modalities, and cognitive states across all entities"
        />
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="traits" active_tab={@active_tab} label="Traits" icon="🏷️" />
            <.tab_button tab="modalities" active_tab={@active_tab} label="Modalities" icon="📊" />
            <.tab_button tab="entities" active_tab={@active_tab} label="Entities" icon="🎯" />
            <.tab_button tab="snapshots" active_tab={@active_tab} label="Snapshots" icon="📸" />
            <.tab_button tab="analytics" active_tab={@active_tab} label="Analytics" icon="📈" />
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
            <% "traits" -> %>
              <.traits_tab {assigns} />
            <% "modalities" -> %>
              <.modalities_tab {assigns} />
            <% "entities" -> %>
              <.entities_tab {assigns} />
            <% "snapshots" -> %>
              <.snapshots_tab {assigns} />
            <% "analytics" -> %>
              <.analytics_tab {assigns} />
            <% _ -> %>
              <.overview_tab {assigns} />
          <% end %>
        <% end %>
      </div>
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

  # Overview Tab
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Cognitive System Status -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.cognitive_stat_card
          title="Active Entities"
          value={@total_entities}
          icon="🎯"
          color="blue"
          subtitle={"#{@agents_count} agents, #{@societies_count} societies"}
        />
        <.cognitive_stat_card
          title="Defined Traits"
          value={@traits_count}
          icon="🏷️"
          color="green"
          subtitle={"#{@active_traits} active"}
        />
        <.cognitive_stat_card
          title="Modalities"
          value={@modalities_count}
          icon="📊"
          color="purple"
          subtitle={"#{@scalar_modalities} scalar, #{@vector_modalities} vector"}
        />
        <.cognitive_stat_card
          title="State Changes/min"
          value={@state_changes_per_minute}
          icon="⚡"
          color="yellow"
          subtitle={"#{@total_state_changes} total"}
        />
      </div>
      
    <!-- Real-time Cognitive Activity -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <.activity_card title="Recent Trait Changes" items={@recent_trait_changes} type="trait" />
        <.activity_card
          title="Recent Modality Changes"
          items={@recent_modality_changes}
          type="modality"
        />
      </div>
      
    <!-- Cognitive Health Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Cognitive System Health
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@cognitive_health.stability_score}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">System Stability</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@cognitive_health.coherence_score}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Cognitive Coherence</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {@cognitive_health.adaptation_rate}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Adaptation Rate</div>
          </div>
        </div>
      </div>
      
    <!-- Quick Actions -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Quick Actions
        </h3>
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <button
            phx-click="create_snapshot"
            phx-value-entities="all"
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-camera" class="w-4 h-4 mr-2" /> Create Snapshot
          </button>
          <.link
            navigate="/cognition/traits"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-tag" class="w-4 h-4 mr-2" /> Manage Traits
          </.link>
          <.link
            navigate="/cognition/modalities"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-chart-bar" class="w-4 h-4 mr-2" /> Manage Modalities
          </.link>
          <button
            type="button"
            phx-click="refresh_data"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
          </button>
        </div>
      </div>
    </div>
    """
  end

  # Traits Tab
  defp traits_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Traits Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Traits Management
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Define and manage behavioral traits for cognitive entities
            </p>
          </div>
          <button
            type="button"
            phx-click={JS.show(to: "#create-trait-modal")}
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Create Trait
          </button>
        </div>
        
    <!-- Traits Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.cognitive_stat_card
            title="Total Traits"
            value={@traits_count}
            icon="🏷️"
            color="blue"
          />
          <.cognitive_stat_card
            title="Active Traits"
            value={@active_traits}
            icon="✅"
            color="green"
          />
          <.cognitive_stat_card
            title="Trait Categories"
            value={@trait_categories}
            icon="📂"
            color="purple"
          />
          <.cognitive_stat_card
            title="Assignments"
            value={@trait_assignments}
            icon="🔗"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Traits Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <%= for trait <- @available_traits do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex items-start justify-between">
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

            <div class="mt-4">
              <div class="flex items-center justify-between text-sm">
                <span class="text-gray-500 dark:text-gray-400">Assignments:</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {trait.assignment_count || 0}
                </span>
              </div>
              <div class="flex items-center justify-between text-sm mt-1">
                <span class="text-gray-500 dark:text-gray-400">Strength Range:</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {trait.min_strength || 0.0} - {trait.max_strength || 1.0}
                </span>
              </div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Create Trait Modal -->
      <div
        id="create-trait-modal"
        class="hidden fixed inset-0 z-50 overflow-y-auto"
        aria-labelledby="modal-title"
        role="dialog"
        aria-modal="true"
      >
        <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
          <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
          <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
            <div class="p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Create New Trait
              </h3>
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
                  <div class="flex justify-end space-x-3">
                    <button
                      type="button"
                      phx-click={JS.hide(to: "#create-trait-modal")}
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
    </div>
    """
  end

  # Modalities Tab
  defp modalities_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Modalities Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Modalities Management
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Monitor and control dynamic state variables across all entities
            </p>
          </div>
          <button
            type="button"
            phx-click={JS.show(to: "#create-modality-modal")}
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Create Modality
          </button>
        </div>
        
    <!-- Modalities Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.cognitive_stat_card
            title="Total Modalities"
            value={@modalities_count}
            icon="📊"
            color="blue"
          />
          <.cognitive_stat_card
            title="Scalar Modalities"
            value={@scalar_modalities}
            icon="📈"
            color="green"
          />
          <.cognitive_stat_card
            title="Vector Modalities"
            value={@vector_modalities}
            icon="🎯"
            color="purple"
          />
          <.cognitive_stat_card
            title="Avg Volatility"
            value={"#{@avg_volatility}%"}
            icon="⚡"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Modalities Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <%= for modality <- @available_modalities do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex items-start justify-between">
              <div class="flex-1">
                <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                  {modality.name}
                </h4>
                <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                  Type: {String.capitalize(to_string(modality.dtype))}
                </p>
              </div>
              <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300">
                {modality.metadata.category || "General"}
              </span>
            </div>

            <div class="mt-4">
              <%= case modality.dtype do %>
                <% :scalar -> %>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Range: {modality.domain_spec.min} - {modality.domain_spec.max}
                  </div>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Default: {modality.domain_spec.default}
                  </div>
                <% :vector -> %>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Dimensions: {modality.domain_spec.dimensions}
                  </div>
                <% :enum -> %>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Values: {Enum.join(modality.domain_spec.values, ", ")}
                  </div>
                <% _ -> %>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Boolean modality
                  </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Create Modality Modal -->
      <div
        id="create-modality-modal"
        class="hidden fixed inset-0 z-50 overflow-y-auto"
        aria-labelledby="modal-title"
        role="dialog"
        aria-modal="true"
      >
        <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
          <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
          <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
            <div class="p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Create New Modality
              </h3>
              <form phx-submit="create_modality">
                <div class="space-y-4">
                  <div>
                    <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                      Modality Name
                    </label>
                    <input
                      type="text"
                      name="modality[name]"
                      required
                      class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                      placeholder="e.g., Focus Level"
                    />
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                      Slug
                    </label>
                    <input
                      type="text"
                      name="modality[slug]"
                      required
                      class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                      placeholder="e.g., focus"
                    />
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                      Data Type
                    </label>
                    <select
                      name="modality[dtype]"
                      class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    >
                      <option value="scalar">Scalar (0.0 - 1.0)</option>
                      <option value="vector">Vector (multi-dimensional)</option>
                      <option value="enum">Enum (categorical)</option>
                      <option value="boolean">Boolean (true/false)</option>
                    </select>
                  </div>
                  <div class="flex justify-end space-x-3">
                    <button
                      type="button"
                      phx-click={JS.hide(to: "#create-modality-modal")}
                      class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
                    >
                      Create Modality
                    </button>
                  </div>
                </div>
              </form>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Entities Tab
  defp entities_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Entities Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Cognitive Entities
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Monitor cognitive states of agents, societies, and other entities
        </p>
        
    <!-- Entity Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.cognitive_stat_card
            title="Total Entities"
            value={@total_entities}
            icon="🎯"
            color="blue"
          />
          <.cognitive_stat_card
            title="Agents"
            value={@agents_count}
            icon="🤖"
            color="green"
          />
          <.cognitive_stat_card
            title="Societies"
            value={@societies_count}
            icon="👥"
            color="purple"
          />
          <.cognitive_stat_card
            title="Active States"
            value={@active_states}
            icon="⚡"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Entity State Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Real-time Entity States
        </h4>
        <div class="space-y-4">
          <%= for entity <- @monitored_entities do %>
            <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
              <div class="flex items-center justify-between mb-3">
                <div>
                  <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                    {entity.type |> to_string() |> String.capitalize()}: {entity.id}
                  </h5>
                  <p class="text-xs text-gray-500 dark:text-gray-400">
                    Last updated: {format_timestamp(entity.last_updated)}
                  </p>
                </div>
                <.link
                  navigate={"/cognition/entities/#{entity.type}/#{entity.id}"}
                  class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
                >
                  View Details
                </.link>
              </div>
              
    <!-- Modality Values -->
              <div class="grid grid-cols-2 md:grid-cols-4 gap-3">
                <%= for {modality, value} <- entity.modalities do %>
                  <div class="text-center">
                    <div class="text-xs text-gray-500 dark:text-gray-400">{modality}</div>
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      <%= if is_number(value) do %>
                        {Float.round(value, 2)}
                      <% else %>
                        {to_string(value)}
                      <% end %>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Snapshots Tab
  defp snapshots_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Snapshots Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Cognitive Snapshots
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Historical snapshots of cognitive system state
            </p>
          </div>
          <button
            type="button"
            phx-click="create_snapshot"
            phx-value-entities="all"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-camera" class="w-4 h-4 mr-2" /> Create Snapshot
          </button>
        </div>
        
    <!-- Snapshots Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.cognitive_stat_card
            title="Total Snapshots"
            value={@snapshots_count}
            icon="📸"
            color="blue"
          />
          <.cognitive_stat_card
            title="Today"
            value={@snapshots_today}
            icon="📅"
            color="green"
          />
          <.cognitive_stat_card
            title="Avg Size"
            value={"#{@avg_snapshot_size}KB"}
            icon="💾"
            color="purple"
          />
          <.cognitive_stat_card
            title="Storage Used"
            value={"#{@snapshots_storage_mb}MB"}
            icon="🗄️"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Recent Snapshots -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Recent Snapshots
        </h4>
        <div class="space-y-4">
          <%= for snapshot <- @recent_snapshots do %>
            <div class="flex items-center justify-between p-4 border border-gray-200 dark:border-gray-700 rounded-lg">
              <div>
                <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                  Snapshot {String.slice(snapshot.snapshot_id, 0, 8)}...
                </h5>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  Created: {format_timestamp(snapshot.created_at)}
                </p>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  Entities: {count_entities_in_snapshot(snapshot)} • Size: {calculate_snapshot_size(snapshot)}KB
                </p>
              </div>
              <div class="flex items-center space-x-2">
                <button
                  type="button"
                  class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
                >
                  View
                </button>
                <button
                  type="button"
                  class="text-green-600 hover:text-green-900 dark:text-green-400 dark:hover:text-green-300 text-sm"
                >
                  Restore
                </button>
                <button
                  type="button"
                  class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 text-sm"
                >
                  Delete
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
      <!-- Analytics Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Cognitive Analytics
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Advanced analytics and insights into cognitive system behavior
        </p>
        
    <!-- Analytics KPIs -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.cognitive_stat_card
            title="Cognitive Load"
            value={"#{@avg_cognitive_load}%"}
            icon="🧠"
            color="blue"
          />
          <.cognitive_stat_card
            title="Adaptation Rate"
            value={@adaptation_rate}
            icon="🔄"
            color="green"
          />
          <.cognitive_stat_card
            title="Stability Index"
            value={"#{@stability_index}%"}
            icon="⚖️"
            color="purple"
          />
          <.cognitive_stat_card
            title="Coherence Score"
            value={"#{@coherence_score}%"}
            icon="🎯"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Analytics Charts Placeholder -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Cognitive Trends
        </h4>
        <div class="h-64 flex items-center justify-center border-2 border-dashed border-gray-300 dark:border-gray-600 rounded-lg">
          <div class="text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              />
            </svg>
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
              Cognitive Analytics Chart
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Advanced cognitive metrics visualization coming soon
            </p>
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
    |> load_cognitive_overview()
    |> load_traits()
    |> load_modalities()
    |> load_entities()
    |> load_snapshots()
    |> load_analytics()
  end

  defp load_cognitive_overview(socket) do
    socket
    |> assign(:total_entities, 15)
    |> assign(:agents_count, 12)
    |> assign(:societies_count, 3)
    |> assign(:state_changes_per_minute, 8.5)
    |> assign(:total_state_changes, 2456)
    |> assign(:cognitive_health, %{
      stability_score: 87.3,
      coherence_score: 92.1,
      adaptation_rate: 0.75
    })
    |> assign(:recent_trait_changes, [])
    |> assign(:recent_modality_changes, [])
  end

  defp load_traits(socket) do
    traits = Traits.list_traits()

    socket
    |> assign(:available_traits, traits)
    |> assign(:traits_count, length(traits))
    |> assign(:active_traits, Enum.count(traits, & &1.active))
    |> assign(:trait_categories, 5)
    |> assign(:trait_assignments, 45)
  end

  defp load_modalities(socket) do
    modalities = Modalities.list_modalities()

    socket
    |> assign(:available_modalities, modalities)
    |> assign(:modalities_count, length(modalities))
    |> assign(:scalar_modalities, Enum.count(modalities, &(&1.dtype == :scalar)))
    |> assign(:vector_modalities, Enum.count(modalities, &(&1.dtype == :vector)))
    |> assign(:avg_volatility, 35.2)
  end

  defp load_entities(socket) do
    # Mock entity data
    entities = [
      %{
        type: :agent,
        id: "osint-analyst-001",
        modalities: %{focus: 0.8, energy: 0.7, stress: 0.3},
        last_updated: DateTime.truncate(DateTime.utc_now(), :second)
      },
      %{
        type: :society,
        id: "osint-team-alpha",
        modalities: %{coordination: 0.9, efficiency: 0.8, morale: 0.85},
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-300, :second)
      }
    ]

    socket
    |> assign(:monitored_entities, entities)
    |> assign(:active_states, 23)
  end

  defp load_snapshots(socket) do
    socket
    |> assign(:recent_snapshots, [])
    |> assign(:snapshots_count, 12)
    |> assign(:snapshots_today, 3)
    |> assign(:avg_snapshot_size, 245)
    |> assign(:snapshots_storage_mb, 15.6)
  end

  defp load_analytics(socket) do
    socket
    |> assign(:avg_cognitive_load, 67.3)
    |> assign(:adaptation_rate, 0.75)
    |> assign(:stability_index, 87.3)
    |> assign(:coherence_score, 92.1)
  end

  defp update_cognitive_metrics(socket), do: socket
  defp update_entity_states(socket), do: socket

  defp format_timestamp(datetime) do
    case DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  defp count_entities_in_snapshot(_snapshot), do: 15
  defp calculate_snapshot_size(_snapshot), do: 245

  # Custom Stat Card Component
  defp cognitive_stat_card(assigns) do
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
              <%= if Map.get(assigns, :subtitle) do %>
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

  # Activity Card Component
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
              <.activity_item item={item} type={@type} />
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp activity_item(assigns) do
    ~H"""
    <div class="flex items-center space-x-3 p-2 rounded-lg bg-gray-50 dark:bg-gray-700">
      <div class="flex-shrink-0">
        <span class="inline-flex items-center justify-center h-8 w-8 rounded-full bg-blue-100 dark:bg-blue-900">
          <span class="text-sm font-medium text-blue-600 dark:text-blue-400">C</span>
        </span>
      </div>
      <div class="flex-1 min-w-0">
        <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
          Cognitive Activity
        </p>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          Description
        </p>
      </div>
      <div class="text-xs text-gray-400 dark:text-gray-500">
        Now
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

  # Error Formatting Helpers

  defp format_changeset_errors(%Ecto.Changeset{errors: errors}) do
    Enum.map_join(errors, "; ", fn {field, {message, _}} ->
      "#{field}: #{message}"
    end)
  end

  # Security functions extracted to PrismaticWeb.Security.EntityTypeValidator
end
