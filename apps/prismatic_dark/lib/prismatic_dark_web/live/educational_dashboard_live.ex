defmodule PrismaticDarkWeb.EducationalDashboardLive do
  use PrismaticDarkWeb, :live_view

  @moduledoc """
  Main Educational Dashboard for PrismaticDark Surveillance Simulations.

  **EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE**

  This LiveView provides an interactive dashboard for learning about surveillance
  techniques and their privacy implications through safe, ethical simulation
  with 100% synthetic data.

  ## Educational Features

  - **Real-time Simulation Monitoring**: Watch educational simulations in progress
  - **Interactive Scenario Selection**: Choose from 6 surveillance technique categories
  - **Privacy Implications Education**: Learn about each technique's impact
  - **Countermeasure Demonstration**: Understand protection methods
  - **Ethical Context**: Comprehensive ethical framework explanation
  - **Audit Transparency**: Real-time constraint validation display

  ## Learning Objectives

  - Understand how surveillance techniques work
  - Learn about privacy implications and risks
  - Develop countermeasure knowledge
  - Appreciate ethical considerations in intelligence
  - Build technical protection skills

  All activities are logged for educational assessment and compliance.
  """

  alias PrismaticDark.{Ethics, Sandbox, Synthetic, Telemetry}

  @system_purpose "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]"
  @scenarios [
    %{
      id: :osint_investigation,
      name: "OSINT Investigation",
      description: "Open Source Intelligence gathering using publicly available information",
      difficulty: :beginner,
      duration: "15-30 minutes",
      privacy_impact: :moderate,
      techniques: ["Web research", "Social media analysis", "Public records"],
      learning_focus: "Understanding information aggregation risks"
    },
    %{
      id: :entity_resolution,
      name: "Entity Resolution",
      description: "Identifying and linking entities across multiple data sources",
      difficulty: :intermediate,
      duration: "30-45 minutes",
      privacy_impact: :high,
      techniques: ["Cross-platform correlation", "Identity linking", "Data fusion"],
      learning_focus: "Recognizing surveillance through data correlation"
    },
    %{
      id: :communication_analysis,
      name: "Communication Analysis",
      description: "Analyzing communication patterns and metadata",
      difficulty: :intermediate,
      duration: "20-40 minutes",
      privacy_impact: :high,
      techniques: ["Metadata analysis", "Pattern detection", "Network topology"],
      learning_focus: "Understanding communication privacy implications"
    },
    %{
      id: :financial_tracking,
      name: "Financial Tracking",
      description: "Following financial transactions and identifying patterns",
      difficulty: :advanced,
      duration: "45-60 minutes",
      privacy_impact: :very_high,
      techniques: ["Transaction analysis", "Flow tracking", "Anomaly detection"],
      learning_focus: "Learning financial privacy protection methods"
    },
    %{
      id: :social_network_analysis,
      name: "Social Network Analysis",
      description: "Mapping social relationships and influence networks",
      difficulty: :intermediate,
      duration: "30-50 minutes",
      privacy_impact: :high,
      techniques: ["Graph analysis", "Community detection", "Influence mapping"],
      learning_focus: "Understanding social privacy and manipulation risks"
    },
    %{
      id: :geospatial_analysis,
      name: "Geospatial Analysis",
      description: "Analyzing location data and movement patterns",
      difficulty: :advanced,
      duration: "40-60 minutes",
      privacy_impact: :very_high,
      techniques: ["GPS tracking", "Location correlation", "Movement prediction"],
      learning_focus: "Appreciating location privacy importance"
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    # Validate ethical constraints on mount
    case Ethics.validate_all_constraints() do
      :ok ->
        # Subscribe to telemetry events for real-time updates
        Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "educational_events")
        Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "constraint_violations")
        Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "system_status")

        # Initialize dashboard state
        socket =
          socket
          |> assign(:system_purpose, @system_purpose)
          |> assign(:scenarios, @scenarios)
          |> assign(:active_simulations, [])
          |> assign(:system_status, load_system_status())
          |> assign(:ethics_status, load_ethics_status())
          |> assign(:learning_progress, load_learning_progress())
          |> assign(:page_title, "Educational Surveillance Dashboard")
          |> assign(:educational_context, true)
          |> assign(:constraint_violations, 0)
          |> assign(:last_activity, DateTime.utc_now())

        # Log dashboard access for audit
        Ethics.log_educational_activity(:dashboard_accessed, %{
          educational_context: true,
          timestamp: DateTime.utc_now()
        })

        {:ok, socket}

      {:error, :ethical_violation, reason} ->
        {:ok,
         socket
         |> put_flash(:error, "Ethical constraint violation: #{reason}")
         |> redirect(to: "/")}
    end
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("start_scenario", %{"scenario_id" => scenario_id}, socket) do
    scenario_atom = String.to_existing_atom(scenario_id)
    scenario = Enum.find(@scenarios, &(&1.id == scenario_atom))

    case scenario do
      nil ->
        {:noreply, put_flash(socket, :error, "Unknown scenario: #{scenario_id}")}

      scenario ->
        # Validate ethics before starting
        case Ethics.validate_all_constraints() do
          :ok ->
            # Start the educational simulation
            case PrismaticDark.simulate_surveillance_scenario(scenario_atom, educational_mode: true) do
              {:ok, simulation_result} ->
                # Add to active simulations
                simulation = %{
                  id: generate_simulation_id(),
                  scenario: scenario,
                  result: simulation_result,
                  started_at: DateTime.utc_now(),
                  status: :running,
                  educational_context: true
                }

                active_simulations = [simulation | socket.assigns.active_simulations]

                socket =
                  socket
                  |> assign(:active_simulations, active_simulations)
                  |> put_flash(:info, "Educational simulation started: #{scenario.name}")

                # Broadcast simulation start
                Phoenix.PubSub.broadcast(
                  PrismaticDark.PubSub,
                  "educational_events",
                  {:simulation_started, simulation}
                )

                {:noreply, socket}

              {:error, reason} ->
                {:noreply, put_flash(socket, :error, "Simulation failed: #{reason}")}
            end

          {:error, :ethical_violation, reason} ->
            {:noreply, put_flash(socket, :error, "Cannot start simulation: #{reason}")}
        end
    end
  end

  @impl true
  def handle_event("stop_simulation", %{"simulation_id" => simulation_id}, socket) do
    active_simulations =
      Enum.map(socket.assigns.active_simulations, fn sim ->
        if sim.id == simulation_id do
          %{sim | status: :completed, completed_at: DateTime.utc_now()}
        else
          sim
        end
      end)

    # Log simulation completion for educational assessment
    Ethics.log_educational_activity(:simulation_completed, %{
      simulation_id: simulation_id,
      educational_assessment: true
    })

    socket =
      socket
      |> assign(:active_simulations, active_simulations)
      |> put_flash(:info, "Educational simulation completed")

    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh_status", _params, socket) do
    socket =
      socket
      |> assign(:system_status, load_system_status())
      |> assign(:ethics_status, load_ethics_status())
      |> assign(:last_activity, DateTime.utc_now())

    {:noreply, socket}
  end

  @impl true
  def handle_event("generate_synthetic_data", %{"size" => size}, socket) do
    size_atom = String.to_existing_atom(size)

    case PrismaticDark.generate_synthetic_data(size: size_atom, educational_markers: true) do
      {:ok, dataset} ->
        # Log synthetic data generation
        Ethics.log_educational_activity(:synthetic_data_generated, %{
          size: size_atom,
          dataset_info: Map.take(dataset, [:data_type, :size, :educational_context])
        })

        socket =
          socket
          |> put_flash(:info, "Educational synthetic dataset generated (#{size})")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Dataset generation failed: #{reason}")}
    end
  end

  # PubSub event handlers

  @impl true
  def handle_info({:simulation_started, simulation}, socket) do
    {:noreply, assign(socket, :last_activity, DateTime.utc_now())}
  end

  @impl true
  def handle_info({:constraint_violation, violation}, socket) do
    violations = socket.assigns.constraint_violations + 1

    socket =
      socket
      |> assign(:constraint_violations, violations)
      |> put_flash(:error, "Ethical constraint violation detected")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:system_status_update, status}, socket) do
    socket =
      socket
      |> assign(:system_status, status)
      |> assign(:last_activity, DateTime.utc_now())

    {:noreply, socket}
  end

  # Render function

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Educational Header -->
      <div class="bg-blue-600 dark:bg-blue-800 text-white">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold">PrismaticDark Educational Dashboard</h1>
              <p class="text-blue-100 text-sm mt-1"><%= @system_purpose %></p>
            </div>
            <div class="flex items-center space-x-4">
              <div class="text-right">
                <div class="text-sm text-blue-100">System Status</div>
                <div class="text-lg font-semibold">
                  <%= if @ethics_status.constraints_valid, do: "✅ ETHICAL", else: "⚠️ VIOLATION" %>
                </div>
              </div>
              <button
                phx-click="refresh_status"
                class="bg-blue-500 hover:bg-blue-400 px-3 py-2 rounded text-sm font-medium"
              >
                Refresh
              </button>
            </div>
          </div>
        </div>
      </div>

      <!-- Main Dashboard Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- System Status Cards -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
          <!-- Ethics Status -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <%= if @ethics_status.constraints_valid do %>
                  <div class="w-8 h-8 bg-green-100 rounded-full flex items-center justify-center">
                    <svg class="w-5 h-5 text-green-600" fill="currentColor" viewBox="0 0 20 20">
                      <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd"></path>
                    </svg>
                  </div>
                <% else %>
                  <div class="w-8 h-8 bg-red-100 rounded-full flex items-center justify-center">
                    <svg class="w-5 h-5 text-red-600" fill="currentColor" viewBox="0 0 20 20">
                      <path fill-rule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z" clip-rule="evenodd"></path>
                    </svg>
                  </div>
                <% end %>
              </div>
              <div class="ml-4">
                <h3 class="text-sm font-medium text-gray-900 dark:text-white">Ethical Constraints</h3>
                <p class="text-2xl font-semibold text-gray-900 dark:text-white">
                  <%= if @ethics_status.constraints_valid, do: "VALID", else: "VIOLATION" %>
                </p>
              </div>
            </div>
          </div>

          <!-- Active Simulations -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <div class="w-8 h-8 bg-blue-100 rounded-full flex items-center justify-center">
                  <svg class="w-5 h-5 text-blue-600" fill="currentColor" viewBox="0 0 20 20">
                    <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"></path>
                  </svg>
                </div>
              </div>
              <div class="ml-4">
                <h3 class="text-sm font-medium text-gray-900 dark:text-white">Active Simulations</h3>
                <p class="text-2xl font-semibold text-gray-900 dark:text-white">
                  <%= Enum.count(@active_simulations, &(&1.status == :running)) %>
                </p>
              </div>
            </div>
          </div>

          <!-- Constraint Violations -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <div class="w-8 h-8 bg-yellow-100 rounded-full flex items-center justify-center">
                  <svg class="w-5 h-5 text-yellow-600" fill="currentColor" viewBox="0 0 20 20">
                    <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z" clip-rule="evenodd"></path>
                  </svg>
                </div>
              </div>
              <div class="ml-4">
                <h3 class="text-sm font-medium text-gray-900 dark:text-white">Violations</h3>
                <p class="text-2xl font-semibold text-gray-900 dark:text-white">
                  <%= @constraint_violations %>
                </p>
              </div>
            </div>
          </div>

          <!-- Synthetic Data -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <div class="w-8 h-8 bg-green-100 rounded-full flex items-center justify-center">
                  <svg class="w-5 h-5 text-green-600" fill="currentColor" viewBox="0 0 20 20">
                    <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"></path>
                  </svg>
                </div>
              </div>
              <div class="ml-4">
                <h3 class="text-sm font-medium text-gray-900 dark:text-white">Data Status</h3>
                <p class="text-2xl font-semibold text-green-600">SYNTHETIC</p>
              </div>
            </div>
          </div>
        </div>

        <!-- Educational Scenarios Grid -->
        <div class="mb-8">
          <h2 class="text-2xl font-bold text-gray-900 dark:text-white mb-6">Educational Surveillance Scenarios</h2>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            <%= for scenario <- @scenarios do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md hover:shadow-lg transition-shadow">
                <div class="p-6">
                  <div class="flex items-center justify-between mb-4">
                    <h3 class="text-lg font-semibold text-gray-900 dark:text-white"><%= scenario.name %></h3>
                    <span class={[
                      "px-2 py-1 text-xs font-medium rounded",
                      case scenario.difficulty do
                        :beginner -> "bg-green-100 text-green-800"
                        :intermediate -> "bg-yellow-100 text-yellow-800"
                        :advanced -> "bg-red-100 text-red-800"
                      end
                    ]}>
                      <%= String.capitalize(to_string(scenario.difficulty)) %>
                    </span>
                  </div>

                  <p class="text-gray-600 dark:text-gray-300 text-sm mb-4"><%= scenario.description %></p>

                  <div class="space-y-2 mb-4">
                    <div class="text-sm">
                      <span class="font-medium text-gray-700 dark:text-gray-200">Duration:</span>
                      <span class="text-gray-600 dark:text-gray-300"><%= scenario.duration %></span>
                    </div>
                    <div class="text-sm">
                      <span class="font-medium text-gray-700 dark:text-gray-200">Privacy Impact:</span>
                      <span class={[
                        "font-medium",
                        case scenario.privacy_impact do
                          :moderate -> "text-yellow-600"
                          :high -> "text-orange-600"
                          :very_high -> "text-red-600"
                        end
                      ]}>
                        <%= String.replace(to_string(scenario.privacy_impact), "_", " ") |> String.capitalize %>
                      </span>
                    </div>
                    <div class="text-sm">
                      <span class="font-medium text-gray-700 dark:text-gray-200">Learning Focus:</span>
                      <span class="text-gray-600 dark:text-gray-300"><%= scenario.learning_focus %></span>
                    </div>
                  </div>

                  <div class="flex space-x-2">
                    <button
                      phx-click="start_scenario"
                      phx-value-scenario_id={scenario.id}
                      class="flex-1 bg-blue-600 hover:bg-blue-700 text-white py-2 px-4 rounded-md text-sm font-medium"
                    >
                      Start Simulation
                    </button>
                    <.link
                      navigate={"/scenarios/#{scenario.id}"}
                      class="bg-gray-200 hover:bg-gray-300 dark:bg-gray-700 dark:hover:bg-gray-600 text-gray-700 dark:text-gray-200 py-2 px-4 rounded-md text-sm font-medium"
                    >
                      Learn More
                    </.link>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        </div>

        <!-- Active Simulations -->
        <%= if @active_simulations != [] do %>
          <div class="mb-8">
            <h2 class="text-2xl font-bold text-gray-900 dark:text-white mb-6">Active Educational Simulations</h2>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
              <div class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for simulation <- @active_simulations do %>
                  <div class="p-6">
                    <div class="flex items-center justify-between">
                      <div>
                        <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                          <%= simulation.scenario.name %>
                        </h3>
                        <p class="text-sm text-gray-500 dark:text-gray-400">
                          Started: <%= Calendar.strftime(simulation.started_at, "%H:%M:%S") %>
                        </p>
                        <p class="text-sm text-gray-600 dark:text-gray-300 mt-2">
                          <%= simulation.scenario.description %>
                        </p>
                      </div>
                      <div class="flex items-center space-x-2">
                        <span class={[
                          "px-3 py-1 text-xs font-medium rounded-full",
                          case simulation.status do
                            :running -> "bg-green-100 text-green-800"
                            :completed -> "bg-blue-100 text-blue-800"
                            :error -> "bg-red-100 text-red-800"
                          end
                        ]}>
                          <%= String.capitalize(to_string(simulation.status)) %>
                        </span>
                        <%= if simulation.status == :running do %>
                          <button
                            phx-click="stop_simulation"
                            phx-value-simulation_id={simulation.id}
                            class="bg-red-600 hover:bg-red-700 text-white px-3 py-1 rounded text-sm"
                          >
                            Stop
                          </button>
                        <% end %>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        <% end %>

        <!-- Synthetic Data Generation -->
        <div class="mb-8">
          <h2 class="text-2xl font-bold text-gray-900 dark:text-white mb-6">Educational Synthetic Data</h2>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="max-w-2xl">
              <p class="text-gray-600 dark:text-gray-300 mb-4">
                Generate synthetic datasets for educational analysis. All data is artificially created
                and watermarked for educational use only.
              </p>
              <div class="flex space-x-2">
                <button
                  phx-click="generate_synthetic_data"
                  phx-value-size="small"
                  class="bg-green-600 hover:bg-green-700 text-white px-4 py-2 rounded text-sm font-medium"
                >
                  Small Dataset
                </button>
                <button
                  phx-click="generate_synthetic_data"
                  phx-value-size="medium"
                  class="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded text-sm font-medium"
                >
                  Medium Dataset
                </button>
                <button
                  phx-click="generate_synthetic_data"
                  phx-value-size="large"
                  class="bg-purple-600 hover:bg-purple-700 text-white px-4 py-2 rounded text-sm font-medium"
                >
                  Large Dataset
                </button>
              </div>
            </div>
          </div>
        </div>

        <!-- Quick Navigation -->
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <.link
            navigate="/learning"
            class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow hover:shadow-lg transition-shadow"
          >
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <svg class="w-8 h-8 text-blue-600" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M10.394 2.08a1 1 0 00-.788 0l-7 3a1 1 0 000 1.84L5.25 8.051a.999.999 0 01.356-.257l4-1.714a1 1 0 11.788 1.838L7.667 9.088l1.94.831a1 1 0 00.787 0l7-3a1 1 0 000-1.838l-7-3zM3.31 9.397L5 10.12v4.102a8.969 8.969 0 00-1.05-.174 1 1 0 01-.89-.89 11.115 11.115 0 01.25-3.762zM9.3 16.573A9.026 9.026 0 007 14.935v-3.957l1.818.78a3 3 0 002.364 0l5.508-2.361a11.026 11.026 0 01.25 3.762 1 1 0 01-.89.89 8.968 8.968 0 00-5.35 2.524 1 1 0 01-1.4 0zM6 18a1 1 0 001-1v-2.065a8.935 8.935 0 00-2-.712V17a1 1 0 001 1z"></path>
                </svg>
              </div>
              <div class="ml-4">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">Learning Center</h3>
                <p class="text-sm text-gray-600 dark:text-gray-300">Access tutorials and educational resources</p>
              </div>
            </div>
          </.link>

          <.link
            navigate="/ethics"
            class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow hover:shadow-lg transition-shadow"
          >
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <svg class="w-8 h-8 text-green-600" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M2.166 4.999A11.954 11.954 0 0010 1.944 11.954 11.954 0 0017.834 5c.11.65.166 1.32.166 2.001 0 5.225-3.34 9.67-8 11.317C5.34 16.67 2 12.225 2 7c0-.682.057-1.35.166-2.001zm11.541 3.708a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd"></path>
                </svg>
              </div>
              <div class="ml-4">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">Ethics Monitor</h3>
                <p class="text-sm text-gray-600 dark:text-gray-300">View constraint validation and compliance</p>
              </div>
            </div>
          </.link>

          <.link
            navigate="/audit"
            class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow hover:shadow-lg transition-shadow"
          >
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <svg class="w-8 h-8 text-purple-600" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9 2a1 1 0 000 2h2a1 1 0 100-2H9z"></path>
                  <path fill-rule="evenodd" d="M4 5a2 2 0 012-2v1a1 1 0 102 0V3a2 2 0 012 0v1a1 1 0 102 0V3a2 2 0 012 2v6h-1a1 1 0 100 2h1v2a2 2 0 01-2 2H6a2 2 0 01-2-2v-2h1a1 1 0 100-2H4V5zM7 8a1 1 0 012 0v6a1 1 0 11-2 0V8zm5 0a1 1 0 10-2 0v6a1 1 0 102 0V8z" clip-rule="evenodd"></path>
                </svg>
              </div>
              <div class="ml-4">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">Audit Dashboard</h3>
                <p class="text-sm text-gray-600 dark:text-gray-300">Review activity logs and compliance reports</p>
              </div>
            </div>
          </.link>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp load_system_status do
    case PrismaticDark.status() do
      {:ok, status} -> status
      _ -> %{status: :unknown}
    end
  end

  defp load_ethics_status do
    case Ethics.validate_all_constraints() do
      :ok ->
        %{
          constraints_valid: true,
          audit_logging: true,
          data_integrity: :synthetic_only,
          last_check: DateTime.utc_now()
        }

      {:error, _reason} ->
        %{
          constraints_valid: false,
          audit_logging: false,
          data_integrity: :unknown,
          last_check: DateTime.utc_now()
        }
    end
  end

  defp load_learning_progress do
    # This would integrate with a learning management system
    %{
      completed_scenarios: 0,
      total_scenarios: length(@scenarios),
      learning_hours: 0,
      assessments_passed: 0
    }
  end

  defp generate_simulation_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end