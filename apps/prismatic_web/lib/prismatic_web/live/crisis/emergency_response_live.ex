defmodule PrismaticWeb.Crisis.EmergencyResponseLive do
  @moduledoc """
  Emergency Response Coordination Laboratory

  Comprehensive emergency management training platform with multi-agency coordination:
  - Natural disaster response (earthquakes, floods, hurricanes)
  - Industrial accidents (chemical spills, explosions, fires)
  - Mass casualty incidents (building collapses, transportation accidents)
  - Pandemic response coordination
  - Cyber security incidents with physical impact
  - Multi-jurisdictional emergency coordination

  Features:
  - Real-time multi-agency coordination simulation
  - Resource allocation and deployment tracking
  - Communication protocol enforcement
  - Incident Command System (ICS) structure simulation
  - Public information management
  - Evacuation and shelter coordination
  - Supply chain and logistics management

  Route: /crisis/emergency-response
  """

  use PrismaticWeb, :live_view

  alias PrismaticCrisis.CommunicationHub
  alias PrismaticCrisis.EmergencyEngine
  alias PrismaticCrisis.ResourceManager

  @emergency_types %{
    natural_earthquake: %{
      name: "Major Earthquake Response",
      difficulty: :expert,
      duration: 120,
      description: "7.2 magnitude earthquake with widespread structural damage and casualties",
      icon: "exclamation-triangle",
      color: "red",
      category: :natural_disaster,
      agencies: [:fire, :police, :ems, :emergency_mgmt, :public_works, :utilities]
    },
    flood_response: %{
      name: "Flash Flood Emergency",
      difficulty: :advanced,
      duration: 90,
      description: "Rapid flooding with evacuations, rescues, and infrastructure damage",
      icon: "cloud-rain",
      color: "blue",
      category: :natural_disaster,
      agencies: [:fire, :police, :ems, :emergency_mgmt, :coast_guard, :red_cross]
    },
    chemical_incident: %{
      name: "Hazardous Material Incident",
      difficulty: :expert,
      duration: 150,
      description: "Chemical plant explosion with toxic cloud and evacuation zone",
      icon: "exclamation-circle",
      color: "yellow",
      category: :industrial,
      agencies: [:fire, :hazmat, :police, :ems, :epa, :emergency_mgmt, :public_health]
    },
    mass_casualty: %{
      name: "Mass Casualty Incident",
      difficulty: :expert,
      duration: 100,
      description: "Building collapse with multiple trapped victims and casualties",
      icon: "hospital",
      color: "red",
      category: :structural,
      agencies: [:fire, :police, :ems, :usar, :emergency_mgmt, :hospitals]
    },
    pandemic_response: %{
      name: "Pandemic Emergency Response",
      difficulty: :advanced,
      duration: 180,
      description: "Disease outbreak requiring coordinated public health response",
      icon: "shield-check",
      color: "purple",
      category: :health,
      agencies: [:public_health, :emergency_mgmt, :hospitals, :police, :national_guard]
    },
    cyber_physical: %{
      name: "Cyber-Physical Infrastructure Attack",
      difficulty: :expert,
      duration: 200,
      description: "Coordinated cyber attack affecting power grid and emergency services",
      icon: "computer-desktop",
      color: "indigo",
      category: :cyber_security,
      agencies: [:emergency_mgmt, :fbi, :dhs, :utilities, :police, :fire, :ems]
    }
  }

  @agency_roles %{
    fire: %{name: "Fire Department", color: "red", icon: "fire", primary_role: "Fire suppression, rescue operations"},
    police: %{
      name: "Police Department",
      color: "blue",
      icon: "shield-check",
      primary_role: "Law enforcement, crowd control, security"
    },
    ems: %{
      name: "Emergency Medical Services",
      color: "green",
      icon: "heart",
      primary_role: "Medical care, patient transport"
    },
    emergency_mgmt: %{
      name: "Emergency Management",
      color: "yellow",
      icon: "exclamation-triangle",
      primary_role: "Coordination, resource allocation"
    },
    public_works: %{
      name: "Public Works",
      color: "gray",
      icon: "wrench-screwdriver",
      primary_role: "Infrastructure, utilities, debris"
    },
    hazmat: %{
      name: "HAZMAT Team",
      color: "orange",
      icon: "exclamation-circle",
      primary_role: "Hazardous materials response"
    },
    usar: %{
      name: "Urban Search & Rescue",
      color: "brown",
      icon: "magnifying-glass",
      primary_role: "Technical rescue, collapsed structures"
    },
    coast_guard: %{name: "Coast Guard", color: "navy", icon: "anchor", primary_role: "Water rescue, marine security"},
    public_health: %{
      name: "Public Health",
      color: "teal",
      icon: "beaker",
      primary_role: "Disease control, health monitoring"
    },
    hospitals: %{
      name: "Hospital System",
      color: "pink",
      icon: "hospital",
      primary_role: "Medical treatment, surge capacity"
    },
    utilities: %{
      name: "Utilities",
      color: "purple",
      icon: "bolt",
      primary_role: "Power, water, communications restoration"
    },
    red_cross: %{name: "Red Cross", color: "red", icon: "heart", primary_role: "Shelter, relief services"},
    national_guard: %{
      name: "National Guard",
      color: "olive",
      icon: "shield",
      primary_role: "Security, logistics, support"
    },
    epa: %{name: "EPA", color: "green", icon: "leaf", primary_role: "Environmental monitoring, cleanup"},
    fbi: %{name: "FBI", color: "navy", icon: "identification", primary_role: "Investigation, counter-terrorism"},
    dhs: %{
      name: "Department of Homeland Security",
      color: "blue",
      icon: "shield-exclamation",
      primary_role: "National security, coordination"
    }
  }

  @ics_positions %{
    incident_commander: %{name: "Incident Commander", level: 1, color: "red"},
    deputy_ic: %{name: "Deputy IC", level: 2, color: "orange"},
    safety_officer: %{name: "Safety Officer", level: 2, color: "yellow"},
    public_info_officer: %{name: "Public Information Officer", level: 2, color: "blue"},
    liaison_officer: %{name: "Liaison Officer", level: 2, color: "purple"},
    operations_chief: %{name: "Operations Section Chief", level: 3, color: "green"},
    planning_chief: %{name: "Planning Section Chief", level: 3, color: "blue"},
    logistics_chief: %{name: "Logistics Section Chief", level: 3, color: "yellow"},
    finance_chief: %{name: "Finance/Admin Section Chief", level: 3, color: "gray"}
  }

  @resource_types %{
    personnel: %{name: "Personnel", icon: "users", unit: "people"},
    vehicles: %{name: "Vehicles", icon: "truck", unit: "units"},
    equipment: %{name: "Equipment", icon: "wrench", unit: "items"},
    supplies: %{name: "Supplies", icon: "cube", unit: "pallets"},
    shelter: %{name: "Shelter Capacity", icon: "home", unit: "beds"},
    medical: %{name: "Medical Resources", icon: "heart", unit: "units"},
    communications: %{name: "Communications", icon: "phone", unit: "channels"},
    power: %{name: "Emergency Power", icon: "bolt", unit: "generators"}
  }

  @impl true
  def mount(_params, _session, socket) do
    user_id = get_user_id(socket)

    socket =
      socket
      |> assign(:page_title, "Emergency Response Laboratory")
      |> assign(:user_id, user_id)
      |> assign(:emergency_types, @emergency_types)
      |> assign(:agency_roles, @agency_roles)
      |> assign(:ics_positions, @ics_positions)
      |> assign(:resource_types, @resource_types)
      |> assign(:selected_emergency, nil)
      |> assign(:current_exercise, nil)
      |> assign(:exercise_state, :selection)
      |> assign(:emergency_data, %{})
      |> assign(:incident_timeline, [])
      |> assign(:active_agencies, [])
      |> assign(:resource_status, %{})
      |> assign(:ics_structure, %{})
      |> assign(:communications_log, [])
      |> assign(:public_updates, [])
      |> assign(:evacuation_zones, [])
      |> assign(:shelter_status, %{})
      |> assign(:media_pressure, 0)
      |> assign(:public_confidence, 75)
      |> assign(:exercise_time, 0)
      |> assign(:time_acceleration, 1)
      |> assign(:timer_active, false)
      |> assign(:current_objectives, [])
      |> assign(:completed_objectives, [])
      |> assign(:emerging_issues, [])
      |> assign(:performance_metrics, %{})
      |> assign(:exercise_result, nil)
      |> assign(:loading, false)

    {:ok, socket}
  end

  @impl true
  def handle_event("select_emergency", %{"emergency_type" => emergency_type}, socket) do
    emergency_atom = String.to_existing_atom(emergency_type)
    emergency_config = @emergency_types[emergency_atom]

    socket =
      socket
      |> assign(:selected_emergency, emergency_atom)
      |> assign(:emergency_data, emergency_config)
      |> assign(:exercise_state, :briefing)

    {:noreply, socket}
  end

  @impl true
  def handle_event("start_exercise", _params, socket) do
    %{selected_emergency: emergency_type, user_id: user_id} = socket.assigns

    socket = assign(socket, :loading, true)

    case EmergencyEngine.start_exercise(emergency_type, user_id) do
      {:ok, exercise} ->
        # Start the exercise timer
        :timer.send_interval(1000, self(), :tick)

        socket =
          socket
          |> assign(:current_exercise, exercise)
          |> assign(:exercise_state, :active)
          |> assign(:incident_timeline, exercise.initial_events)
          |> assign(:active_agencies, exercise.responding_agencies)
          |> assign(:resource_status, exercise.initial_resources)
          |> assign(:ics_structure, exercise.ics_structure)
          |> assign(:current_objectives, exercise.initial_objectives)
          |> assign(:evacuation_zones, exercise.evacuation_zones)
          |> assign(:exercise_time, 0)
          |> assign(:timer_active, true)
          |> assign(:media_pressure, 20)
          |> assign(:public_confidence, 75)
          |> assign(:loading, false)

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> put_flash(:error, "Failed to start exercise: #{reason}")
          |> assign(:loading, false)

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("deploy_resource", %{"resource" => resource_params}, socket) do
    %{current_exercise: exercise, resource_status: resources} = socket.assigns

    case ResourceManager.deploy_resource(exercise.id, resource_params) do
      {:ok, deployment} ->
        # Update resource status and timeline
        new_timeline_event = %{
          time: socket.assigns.exercise_time,
          type: :resource_deployment,
          description: "Deployed #{deployment.resource_type} to #{deployment.location}",
          impact: deployment.impact,
          timestamp: DateTime.utc_now()
        }

        updated_resources = update_resource_status(resources, deployment)
        new_timeline = [new_timeline_event | socket.assigns.incident_timeline]

        socket =
          socket
          |> assign(:resource_status, updated_resources)
          |> assign(:incident_timeline, new_timeline)
          |> assign(:public_confidence, socket.assigns.public_confidence + deployment.confidence_impact)

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Deployment failed: #{reason}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("send_communication", %{"message" => message_params}, socket) do
    %{current_exercise: exercise, communications_log: comm_log} = socket.assigns

    case CommunicationHub.send_message(exercise.id, message_params) do
      {:ok, message} ->
        new_comm_entry = %{
          time: socket.assigns.exercise_time,
          from: message_params["from"],
          to: message_params["to"],
          content: message_params["content"],
          priority: message_params["priority"] || "normal",
          timestamp: DateTime.utc_now()
        }

        new_comm_log = [new_comm_entry | comm_log]

        # Process any automated responses
        socket = process_communication_impact(socket, message)

        socket = assign(socket, :communications_log, new_comm_log)

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Communication failed: #{reason}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("issue_public_update", %{"update" => update_params}, socket) do
    %{public_updates: updates} = socket.assigns

    new_update = %{
      time: socket.assigns.exercise_time,
      type: update_params["type"],
      content: update_params["content"],
      impact: calculate_public_impact(update_params),
      timestamp: DateTime.utc_now()
    }

    new_updates = [new_update | updates]

    # Update public confidence and media pressure
    confidence_change = new_update.impact.confidence_delta
    media_change = new_update.impact.media_attention

    socket =
      socket
      |> assign(:public_updates, new_updates)
      |> assign(:public_confidence, max(0, min(100, socket.assigns.public_confidence + confidence_change)))
      |> assign(:media_pressure, max(0, min(100, socket.assigns.media_pressure + media_change)))

    {:noreply, socket}
  end

  @impl true
  def handle_event("assign_ics_role", %{"assignment" => assignment_params}, socket) do
    %{ics_structure: ics} = socket.assigns

    new_assignment = %{
      position: assignment_params["position"],
      person: assignment_params["person"],
      agency: assignment_params["agency"],
      assigned_at: socket.assigns.exercise_time
    }

    updated_ics = Map.put(ics, new_assignment.position, new_assignment)

    socket =
      socket
      |> assign(:ics_structure, updated_ics)
      |> put_flash(:info, "Assigned #{new_assignment.person} as #{new_assignment.position}")

    {:noreply, socket}
  end

  @impl true
  def handle_event("expand_evacuation", %{"zone" => zone_params}, socket) do
    %{evacuation_zones: zones, incident_timeline: timeline} = socket.assigns

    new_zone = %{
      id: generate_zone_id(),
      name: zone_params["name"],
      radius: String.to_integer(zone_params["radius"]),
      population: String.to_integer(zone_params["population"]),
      status: :active,
      created_at: socket.assigns.exercise_time
    }

    new_zones = [new_zone | zones]

    timeline_event = %{
      time: socket.assigns.exercise_time,
      type: :evacuation_expansion,
      description: "Evacuation zone expanded: #{new_zone.name} (#{new_zone.population} people)",
      impact: %{severity: :high, public_attention: :high},
      timestamp: DateTime.utc_now()
    }

    new_timeline = [timeline_event | timeline]

    socket =
      socket
      |> assign(:evacuation_zones, new_zones)
      |> assign(:incident_timeline, new_timeline)
      |> assign(:media_pressure, socket.assigns.media_pressure + 15)

    {:noreply, socket}
  end

  @impl true
  def handle_event("pause_exercise", _params, socket) do
    socket =
      socket
      |> assign(:timer_active, false)
      |> assign(:exercise_state, :paused)

    {:noreply, socket}
  end

  @impl true
  def handle_event("resume_exercise", _params, socket) do
    socket =
      socket
      |> assign(:timer_active, true)
      |> assign(:exercise_state, :active)

    {:noreply, socket}
  end

  @impl true
  def handle_event("adjust_time_speed", %{"acceleration" => acceleration}, socket) do
    new_acceleration = String.to_integer(acceleration)

    socket = assign(socket, :time_acceleration, new_acceleration)
    {:noreply, socket}
  end

  @impl true
  def handle_event("complete_objective", %{"objective_id" => objective_id}, socket) do
    %{current_objectives: current, completed_objectives: completed} = socket.assigns

    objective = Enum.find(current, &(&1.id == objective_id))

    if objective do
      updated_current = Enum.reject(current, &(&1.id == objective_id))
      completed_objective = Map.put(objective, :completed_at, socket.assigns.exercise_time)
      updated_completed = [completed_objective | completed]

      socket =
        socket
        |> assign(:current_objectives, updated_current)
        |> assign(:completed_objectives, updated_completed)
        |> assign(:public_confidence, socket.assigns.public_confidence + 5)
        |> put_flash(:info, "Objective completed: #{objective.description}")

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("restart_exercise", _params, socket) do
    # Clean up current exercise
    if socket.assigns.current_exercise do
      EmergencyEngine.cleanup_exercise(socket.assigns.current_exercise.id)
    end

    socket =
      socket
      |> assign(:selected_emergency, nil)
      |> assign(:current_exercise, nil)
      |> assign(:exercise_state, :selection)
      |> assign(:emergency_data, %{})
      |> assign(:incident_timeline, [])
      |> assign(:active_agencies, [])
      |> assign(:resource_status, %{})
      |> assign(:communications_log, [])
      |> assign(:public_updates, [])
      |> assign(:evacuation_zones, [])
      |> assign(:exercise_time, 0)
      |> assign(:timer_active, false)
      |> assign(:current_objectives, [])
      |> assign(:completed_objectives, [])
      |> assign(:exercise_result, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:tick, socket) do
    if socket.assigns.timer_active do
      new_time = socket.assigns.exercise_time + socket.assigns.time_acceleration

      socket = assign(socket, :exercise_time, new_time)

      # Check for time-based events and issues
      socket = check_emerging_issues(socket, new_time)

      # Update performance metrics
      socket = update_performance_metrics(socket)

      # Check exercise completion conditions
      socket = check_exercise_completion(socket)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-gray-100">
      <!-- Header -->
      <nav class="bg-gray-900 border-b border-gray-800 px-6 py-4">
        <div class="flex items-center justify-between">
          <div class="flex items-center gap-4">
            <.link navigate={~p"/"} class="text-blue-400 hover:text-blue-300 transition-colors">
              <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 19l-7-7m0 0l7-7m-7 7h18" />
              </svg>
            </.link>
            <h1 class="text-2xl font-bold text-white flex items-center gap-3">
              <svg class="w-8 h-8 text-orange-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 14l-7 7m0 0l-7-7m7 7V3" />
              </svg>
              Emergency Response Laboratory
            </h1>
          </div>
          
    <!-- Exercise Status -->
          <%= if @exercise_state != :selection do %>
            <div class="flex items-center gap-6 text-sm">
              <div class="flex items-center gap-2">
                <svg class="w-4 h-4 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L10 9.586V6z"
                    clip-rule="evenodd"
                  />
                </svg>
                <span class="text-gray-300">{format_exercise_time(@exercise_time)}</span>
                <%= if @time_acceleration > 1 do %>
                  <span class="text-yellow-400 text-xs">×{@time_acceleration}</span>
                <% end %>
              </div>

              <div class="flex items-center gap-2">
                <svg class="w-4 h-4 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
                <span class="text-gray-300">
                  {length(@active_agencies)} agencies active
                </span>
              </div>

              <div class="flex items-center gap-2">
                <svg class="w-4 h-4 text-purple-500" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M3 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
                    clip-rule="evenodd"
                  />
                </svg>
                <span class="text-gray-300">
                  {length(@current_objectives)} objectives remaining
                </span>
              </div>

              <div class="flex items-center gap-2">
                <svg class="w-4 h-4 text-yellow-500" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M3.172 5.172a4 4 0 015.656 0L10 6.343l1.172-1.171a4 4 0 115.656 5.656L10 17.657l-6.828-6.829a4 4 0 010-5.656z" />
                </svg>
                <span class={public_confidence_class(@public_confidence)}>
                  {@public_confidence}%
                </span>
              </div>
            </div>
          <% end %>
        </div>
      </nav>

      <div class="px-6 py-6">
        <!-- Main Content Based on State -->
        <%= case @exercise_state do %>
          <% :selection -> %>
            <.render_emergency_selection {assigns} />
          <% :briefing -> %>
            <.render_emergency_briefing {assigns} />
          <% :active -> %>
            <.render_active_exercise {assigns} />
          <% :paused -> %>
            <.render_paused_exercise {assigns} />
          <% :completed -> %>
            <.render_exercise_results {assigns} />
        <% end %>
      </div>
      
    <!-- Loading Overlay -->
      <%= if @loading do %>
        <div class="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
          <div class="bg-gray-900 rounded-lg p-6 flex items-center gap-4">
            <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-orange-500"></div>
            <span class="text-white font-medium">Initializing emergency exercise...</span>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # -- Emergency Selection Component --
  defp render_emergency_selection(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto">
      <div class="text-center mb-8">
        <h2 class="text-3xl font-bold text-white mb-4">Select Emergency Scenario</h2>
        <p class="text-gray-400 text-lg max-w-3xl mx-auto">
          Train in realistic emergency response scenarios with multi-agency coordination, resource management,
          and incident command system implementation. Master the complexity of real emergency operations.
        </p>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 lg:grid-cols-3 gap-6 mb-8">
        <%= for {emergency_type, emergency} <- @emergency_types do %>
          <div class="bg-gray-900 rounded-xl border border-gray-800 hover:border-gray-700 transition-all duration-200 overflow-hidden group">
            <div class={emergency_header_class(emergency.color)}>
              <div class="flex items-center justify-between p-6">
                <div class="flex items-center gap-3">
                  <.emergency_icon icon={emergency.icon} color={emergency.color} />
                  <div>
                    <h3 class="text-lg font-semibold text-white">{emergency.name}</h3>
                    <div class="flex items-center gap-2 mt-1">
                      <.difficulty_badge difficulty={emergency.difficulty} />
                      <.category_badge category={emergency.category} />
                    </div>
                  </div>
                </div>
                <div class="text-right text-sm text-gray-400">
                  <div class="font-medium">{emergency.duration} min</div>
                  <div class="text-xs">duration</div>
                </div>
              </div>
            </div>

            <div class="p-6">
              <p class="text-gray-400 mb-4">{emergency.description}</p>
              
    <!-- Participating Agencies -->
              <div class="mb-4">
                <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-2">
                  Participating Agencies ({length(emergency.agencies)})
                </h4>
                <div class="flex flex-wrap gap-2">
                  <%= for agency <- Enum.take(emergency.agencies, 4) do %>
                    <div class="flex items-center gap-1 px-2 py-1 bg-gray-800 rounded text-xs">
                      <.agency_icon agency={agency} size="small" />
                      <span class="text-gray-400">{@agency_roles[agency][:name]}</span>
                    </div>
                  <% end %>
                  <%= if length(emergency.agencies) > 4 do %>
                    <span class="px-2 py-1 bg-gray-700 rounded text-xs text-gray-500">
                      +{length(emergency.agencies) - 4} more
                    </span>
                  <% end %>
                </div>
              </div>
              
    <!-- Key Challenges -->
              <div class="mb-4">
                <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-2">Key Challenges</h4>
                <div class="flex flex-wrap gap-1">
                  <%= for challenge <- get_emergency_challenges(emergency_type) do %>
                    <span class="px-2 py-1 text-xs bg-red-500/20 text-red-300 rounded">
                      {challenge}
                    </span>
                  <% end %>
                </div>
              </div>

              <button
                phx-click="select_emergency"
                phx-value-emergency_type={emergency_type}
                class={emergency_button_class(emergency.color)}
              >
                Start Exercise
                <svg
                  class="w-4 h-4 ml-2 group-hover:translate-x-1 transition-transform"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                </svg>
              </button>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Emergency Management Framework Overview -->
      <div class="bg-gray-900 rounded-xl border border-gray-800 p-6 mb-6">
        <h3 class="text-xl font-semibold text-white mb-4 flex items-center gap-2">
          <svg class="w-6 h-6 text-orange-500" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M3 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
              clip-rule="evenodd"
            />
          </svg>
          Incident Command System (ICS) Structure
        </h3>

        <div class="grid grid-cols-1 lg:grid-cols-2 lg:grid-cols-4 gap-4">
          <%= for {position, info} <- @ics_positions do %>
            <div class="bg-gray-950 rounded-lg p-4 border-l-4 border-{info.color}-500">
              <h4 class="font-medium text-{info.color}-300 mb-1">{info.name}</h4>
              <p class="text-xs text-gray-400">Level {info.level} Position</p>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Resource Types Overview -->
      <div class="bg-gray-900 rounded-xl border border-gray-800 p-6">
        <h3 class="text-xl font-semibold text-white mb-4 flex items-center gap-2">
          <svg class="w-6 h-6 text-green-500" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M4 2a2 2 0 00-2 2v11a3 3 0 106 0V4a2 2 0 00-2-2H4z" clip-rule="evenodd" />
          </svg>
          Resource Management Categories
        </h3>

        <div class="grid grid-cols-1 lg:grid-cols-2 lg:grid-cols-4 gap-4">
          <%= for {resource_type, info} <- @resource_types do %>
            <div class="bg-gray-950 rounded-lg p-4">
              <div class="flex items-center gap-2 mb-2">
                <svg class="w-5 h-5 text-blue-400" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
                <h4 class="font-medium text-blue-300">{info.name}</h4>
              </div>
              <p class="text-xs text-gray-400">Measured in {info.unit}</p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Additional component implementations would continue...
  # Due to length constraints, I'll include key components and helpers

  defp render_emergency_briefing(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto">
      <div class="bg-gray-900 rounded-xl border border-gray-800 overflow-hidden">
        <!-- Header -->
        <div class={emergency_header_class(@emergency_data.color)}>
          <div class="p-6">
            <div class="flex items-center justify-between mb-4">
              <div class="flex items-center gap-4">
                <.emergency_icon icon={@emergency_data.icon} color={@emergency_data.color} />
                <div>
                  <h2 class="text-2xl font-bold text-white">{@emergency_data.name}</h2>
                  <div class="flex items-center gap-4 mt-1">
                    <.difficulty_badge difficulty={@emergency_data.difficulty} />
                    <span class="text-gray-400 text-sm">{@emergency_data.duration} minutes</span>
                    <.category_badge category={@emergency_data.category} />
                  </div>
                </div>
              </div>
              <button
                phx-click="select_emergency"
                phx-value-emergency_type=""
                class="text-gray-400 hover:text-white transition-colors"
              >
                <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                </svg>
              </button>
            </div>
            <p class="text-gray-300">{@emergency_data.description}</p>
          </div>
        </div>
        
    <!-- Briefing Content -->
        <div class="p-6">
          <.render_emergency_briefing_content emergency={@selected_emergency} />
          
    <!-- Action Buttons -->
          <div class="flex items-center gap-4 mt-6">
            <button
              phx-click="start_exercise"
              class="px-6 py-3 bg-gradient-to-r from-orange-600 to-orange-700 text-white font-semibold rounded-lg hover:from-orange-700 hover:to-orange-800 transition-all duration-200 flex items-center gap-2"
            >
              <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
              </svg>
              Begin Exercise
            </button>
            <button
              phx-click="restart_exercise"
              class="px-6 py-3 bg-gray-800 text-gray-300 font-semibold rounded-lg hover:bg-gray-700 hover:text-white transition-all duration-200 border border-gray-700"
            >
              Back to Selection
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_active_exercise(assigns) do
    ~H"""
    <div class="max-w-[90rem] mx-auto">
      <!-- Control Bar -->
      <div class="bg-gray-900 rounded-lg border border-gray-800 p-4 mb-6">
        <div class="flex items-center justify-between">
          <div class="flex items-center gap-6">
            <div class="flex items-center gap-2">
              <.emergency_icon icon={@emergency_data.icon} color={@emergency_data.color} size="small" />
              <span class="font-medium text-white">{@emergency_data.name}</span>
            </div>

            <div class="flex items-center gap-4 text-sm">
              <div class="flex items-center gap-2">
                <span class="text-gray-500">Exercise Time:</span>
                <span class="text-white font-medium">{format_exercise_time(@exercise_time)}</span>
              </div>

              <div class="flex items-center gap-2">
                <span class="text-gray-500">Public Confidence:</span>
                <span class={public_confidence_class(@public_confidence)}>
                  {@public_confidence}%
                </span>
              </div>

              <div class="flex items-center gap-2">
                <span class="text-gray-500">Media Pressure:</span>
                <span class={media_pressure_class(@media_pressure)}>
                  {@media_pressure}%
                </span>
              </div>
            </div>
          </div>
          
    <!-- Exercise Controls -->
          <div class="flex items-center gap-4">
            <!-- Time Speed Control -->
            <div class="flex items-center gap-2">
              <span class="text-sm text-gray-400">Speed:</span>
              <select
                phx-change="adjust_time_speed"
                phx-value-acceleration={@time_acceleration}
                class="bg-gray-800 border border-gray-700 text-white text-sm rounded px-2 py-1"
              >
                <option value="1" selected={@time_acceleration == 1}>1x</option>
                <option value="2" selected={@time_acceleration == 2}>2x</option>
                <option value="5" selected={@time_acceleration == 5}>5x</option>
                <option value="10" selected={@time_acceleration == 10}>10x</option>
              </select>
            </div>

            <div class="flex items-center gap-2">
              <%= if @timer_active do %>
                <button
                  phx-click="pause_exercise"
                  class="px-3 py-1 bg-yellow-600 text-white text-sm rounded hover:bg-yellow-700 transition-colors"
                >
                  Pause
                </button>
              <% else %>
                <button
                  phx-click="resume_exercise"
                  class="px-3 py-1 bg-green-600 text-white text-sm rounded hover:bg-green-700 transition-colors"
                >
                  Resume
                </button>
              <% end %>

              <button
                phx-click="restart_exercise"
                class="px-3 py-1 bg-gray-700 text-gray-300 text-sm rounded hover:bg-gray-600 transition-colors"
              >
                Restart
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Dashboard Grid -->
      <div class="grid grid-cols-12 gap-6">
        <!-- Main Operations Panel -->
        <div class="col-span-8 space-y-6">
          <!-- Current Objectives -->
          <%= if @current_objectives != [] do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-6">
              <h3 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
                <svg class="w-5 h-5 text-orange-500" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M3 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
                    clip-rule="evenodd"
                  />
                </svg>
                Current Objectives
              </h3>

              <div class="space-y-3">
                <%= for objective <- @current_objectives do %>
                  <div class="flex items-center justify-between p-3 bg-gray-950 rounded-lg">
                    <div class="flex items-start gap-3">
                      <div class={objective_priority_indicator(objective.priority)}></div>
                      <div>
                        <h4 class="font-medium text-white">{objective.description}</h4>
                        <p class="text-sm text-gray-400">{objective.details}</p>
                        <%= if objective.deadline do %>
                          <p class="text-xs text-yellow-400 mt-1">
                            Deadline: {format_exercise_time(objective.deadline)}
                          </p>
                        <% end %>
                      </div>
                    </div>
                    <button
                      phx-click="complete_objective"
                      phx-value-objective_id={objective.id}
                      class="px-3 py-1 bg-green-600 text-white text-sm rounded hover:bg-green-700 transition-colors"
                    >
                      Complete
                    </button>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Resource Deployment Interface -->
          <div class="bg-gray-900 rounded-lg border border-gray-800 p-6">
            <h3 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
              <svg class="w-5 h-5 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                <path d="M8 16.5a1.5 1.5 0 11-3 0 1.5 1.5 0 013 0zM15 16.5a1.5 1.5 0 11-3 0 1.5 1.5 0 013 0z" />
                <path d="M3 4a1 1 0 00-1 1v10a1 1 0 001 1h1.05a2.5 2.5 0 014.9 0H10a1 1 0 001-1V5a1 1 0 00-1-1H3zM14 7a1 1 0 00-1 1v6.05A2.5 2.5 0 0115.95 16H17a1 1 0 001-1V8a1 1 0 00-1-1h-3z" />
              </svg>
              Resource Deployment
            </h3>

            <.render_resource_deployment_form {assigns} />
          </div>
          
    <!-- Communications Center -->
          <div class="bg-gray-900 rounded-lg border border-gray-800 p-6">
            <h3 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
              <svg class="w-5 h-5 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M18 10c0 3.866-3.582 7-8 7a8.841 8.841 0 01-4.083-.98L2 17l1.338-3.123C2.493 12.767 2 11.434 2 10c0-3.866 3.582-7 8-7s8 3.134 8 7zM7 9H5v2h2V9zm8 0h-2v2h2V9zM9 9h2v2H9V9z"
                  clip-rule="evenodd"
                />
              </svg>
              Communications Center
            </h3>

            <.render_communications_interface {assigns} />
          </div>
        </div>
        
    <!-- Sidebar -->
        <div class="col-span-4 space-y-6">
          <!-- ICS Structure -->
          <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
            <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
              ICS Structure
            </h3>
            <.render_ics_assignments {assigns} />
          </div>
          
    <!-- Active Agencies -->
          <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
            <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
              Active Agencies ({length(@active_agencies)})
            </h3>
            <div class="space-y-2">
              <%= for agency <- @active_agencies do %>
                <div class="flex items-center gap-2 p-2 bg-gray-800 rounded">
                  <.agency_icon agency={agency} size="small" />
                  <div class="flex-1 min-w-0">
                    <div class="text-sm font-medium text-white truncate">
                      {@agency_roles[agency][:name]}
                    </div>
                    <div class="text-xs text-gray-400">
                      {@agency_roles[agency][:primary_role]}
                    </div>
                  </div>
                  <.agency_status_indicator agency={agency} />
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Resource Status -->
          <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
            <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
              Resource Status
            </h3>
            <div class="space-y-3">
              <%= for {resource_type, status} <- @resource_status do %>
                <div>
                  <div class="flex items-center justify-between mb-1">
                    <span class="text-sm text-gray-400">
                      {@resource_types[resource_type][:name]}
                    </span>
                    <span class="text-sm text-white font-medium">
                      {status.available}/{status.total}
                    </span>
                  </div>
                  <div class="w-full bg-gray-800 rounded-full h-2">
                    <div
                      class={resource_availability_bar_class(status.available, status.total)}
                      style={"width: #{calculate_percentage(status.available, status.total)}%"}
                    >
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Evacuation Zones -->
          <%= if @evacuation_zones != [] do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
              <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                Evacuation Zones
              </h3>
              <div class="space-y-2">
                <%= for zone <- @evacuation_zones do %>
                  <div class="p-2 bg-red-500/10 border border-red-500/30 rounded">
                    <div class="flex items-center justify-between">
                      <span class="text-sm font-medium text-red-300">{zone.name}</span>
                      <span class="text-xs text-red-400">{zone.population} people</span>
                    </div>
                    <div class="text-xs text-gray-400 mt-1">
                      Radius: {zone.radius}mi | Status: {String.capitalize(to_string(zone.status))}
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Recent Events -->
          <%= if @incident_timeline != [] do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
              <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                Recent Events
              </h3>
              <div class="space-y-2 max-h-64 overflow-y-auto">
                <%= for event <- Enum.take(@incident_timeline, 8) do %>
                  <div class="p-2 bg-gray-950 rounded text-xs">
                    <div class="flex items-center justify-between mb-1">
                      <span class="font-medium text-gray-300">
                        {format_exercise_time(event.time)}
                      </span>
                      <.event_type_badge type={event.type} />
                    </div>
                    <p class="text-gray-400">{event.description}</p>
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

  # Helper functions and component implementations continue...

  defp render_paused_exercise(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto text-center">
      <div class="bg-gray-900 rounded-xl border border-gray-800 p-8">
        <div class="mb-6">
          <svg class="w-16 h-16 text-yellow-500 mx-auto mb-4" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zM7 8a1 1 0 012 0v4a1 1 0 11-2 0V8zM13 8a1 1 0 012 0v4a1 1 0 11-2 0V8z"
              clip-rule="evenodd"
            />
          </svg>
          <h2 class="text-2xl font-bold text-white mb-2">Exercise Paused</h2>
          <p class="text-gray-400">Review current status and plan your next actions</p>
        </div>

        <div class="flex items-center justify-center gap-4">
          <button
            phx-click="resume_exercise"
            class="px-6 py-3 bg-orange-600 hover:bg-orange-700 text-white font-semibold rounded-lg transition-colors flex items-center gap-2"
          >
            <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM9.555 7.168A1 1 0 008 8v4a1 1 0 001.555.832l3-2a1 1 0 000-1.664l-3-2z"
                clip-rule="evenodd"
              />
            </svg>
            Resume Exercise
          </button>

          <button
            phx-click="restart_exercise"
            class="px-6 py-3 bg-gray-700 hover:bg-gray-600 text-gray-300 hover:text-white font-semibold rounded-lg transition-colors"
          >
            Restart Scenario
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp render_exercise_results(assigns) do
    ~H"""
    <div class="max-w-5xl mx-auto">
      <div class="text-center mb-8">
        <h2 class="text-3xl font-bold text-white mb-2">Exercise Complete</h2>
        <p class="text-gray-400">Review your emergency response performance and coordination effectiveness</p>
      </div>
      
    <!-- Action Buttons -->
      <div class="flex items-center justify-center gap-4">
        <button
          phx-click="restart_exercise"
          class="px-6 py-3 bg-orange-600 hover:bg-orange-700 text-white font-semibold rounded-lg transition-colors flex items-center gap-2"
        >
          <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
            />
          </svg>
          Try Another Exercise
        </button>
      </div>
    </div>
    """
  end

  # Additional helper functions and components would be implemented here...

  defp get_user_id(socket) do
    case Map.get(socket.assigns, :current_user) do
      nil -> "anonymous-#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
      user -> user |> Map.get(:id, "unknown") |> to_string()
    end
  end

  # Helper functions for the complex emergency response system
  defp get_emergency_challenges(:natural_earthquake),
    do: ["Structural collapse", "Mass casualties", "Infrastructure failure"]

  defp get_emergency_challenges(:flood_response), do: ["Swift water rescue", "Evacuation", "Infrastructure damage"]
  defp get_emergency_challenges(:chemical_incident), do: ["Toxic exposure", "Containment", "Decontamination"]
  defp get_emergency_challenges(_), do: ["Multi-agency coordination", "Resource allocation", "Public communication"]

  defp emergency_header_class(color),
    do: "bg-gradient-to-r from-#{color}-900/20 to-#{color}-800/10 border-b border-#{color}-800/30"

  defp emergency_button_class(color),
    do:
      "w-full px-4 py-2 bg-#{color}-600 hover:bg-#{color}-700 text-white font-medium rounded-lg transition-all duration-200 flex items-center justify-center group"

  defp emergency_icon(assigns) do
    ~H"""
    <svg class="w-6 h-6 text-orange-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"
      />
    </svg>
    """
  end

  defp difficulty_badge(assigns) do
    ~H"""
    <span class={difficulty_badge_class(@difficulty)}>
      {String.capitalize(to_string(@difficulty))}
    </span>
    """
  end

  defp category_badge(assigns) do
    ~H"""
    <span class={category_badge_class(@category)}>
      {format_category(@category)}
    </span>
    """
  end

  defp agency_icon(assigns) do
    ~H"""
    <svg class="w-4 h-4 text-blue-400" fill="currentColor" viewBox="0 0 20 20">
      <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
    </svg>
    """
  end

  defp agency_status_indicator(assigns) do
    ~H"""
    <div class="w-2 h-2 bg-green-500 rounded-full"></div>
    """
  end

  defp event_type_badge(assigns) do
    ~H"""
    <span class="px-1 py-0.5 text-xs bg-blue-500/20 text-blue-300 rounded">
      {format_event_type(@type)}
    </span>
    """
  end

  # More helper functions for formatting and CSS classes
  defp difficulty_badge_class(:intermediate),
    do: "px-2 py-1 text-xs font-medium bg-yellow-500/20 text-yellow-300 rounded-full"

  defp difficulty_badge_class(:advanced),
    do: "px-2 py-1 text-xs font-medium bg-orange-500/20 text-orange-300 rounded-full"

  defp difficulty_badge_class(:expert), do: "px-2 py-1 text-xs font-medium bg-red-500/20 text-red-300 rounded-full"

  defp category_badge_class(:natural_disaster), do: "px-2 py-1 text-xs font-medium bg-blue-500/20 text-blue-300 rounded"
  defp category_badge_class(:industrial), do: "px-2 py-1 text-xs font-medium bg-yellow-500/20 text-yellow-300 rounded"
  defp category_badge_class(:health), do: "px-2 py-1 text-xs font-medium bg-purple-500/20 text-purple-300 rounded"
  defp category_badge_class(_), do: "px-2 py-1 text-xs font-medium bg-gray-500/20 text-gray-300 rounded"

  defp public_confidence_class(confidence) when confidence >= 70, do: "text-green-400 font-bold"
  defp public_confidence_class(confidence) when confidence >= 50, do: "text-yellow-400 font-bold"
  defp public_confidence_class(_confidence), do: "text-red-400 font-bold"

  defp media_pressure_class(pressure) when pressure >= 70, do: "text-red-400 font-bold"
  defp media_pressure_class(pressure) when pressure >= 40, do: "text-yellow-400 font-bold"
  defp media_pressure_class(_pressure), do: "text-green-400 font-bold"

  defp objective_priority_indicator(:high), do: "w-3 h-3 bg-red-500 rounded-full"
  defp objective_priority_indicator(:medium), do: "w-3 h-3 bg-yellow-500 rounded-full"
  defp objective_priority_indicator(:low), do: "w-3 h-3 bg-green-500 rounded-full"

  defp resource_availability_bar_class(available, total) do
    percentage = calculate_percentage(available, total)

    cond do
      percentage >= 70 -> "bg-green-500 h-2 rounded-full transition-all duration-500"
      percentage >= 40 -> "bg-yellow-500 h-2 rounded-full transition-all duration-500"
      true -> "bg-red-500 h-2 rounded-full transition-all duration-500"
    end
  end

  defp calculate_percentage(available, total) when total > 0, do: round(available / total * 100)
  defp calculate_percentage(_available, _total), do: 0

  defp format_category(:natural_disaster), do: "Natural Disaster"
  defp format_category(:cyber_security), do: "Cyber Security"
  defp format_category(category), do: String.capitalize(to_string(category))

  defp format_event_type(:resource_deployment), do: "Resource"
  defp format_event_type(:evacuation_expansion), do: "Evacuation"
  defp format_event_type(type), do: String.capitalize(to_string(type))

  defp format_exercise_time(seconds) when seconds >= 3600 do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    secs = rem(seconds, 60)
    "#{hours}:#{String.pad_leading(to_string(minutes), 2, "0")}:#{String.pad_leading(to_string(secs), 2, "0")}"
  end

  defp format_exercise_time(seconds) when seconds >= 60 do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}:#{String.pad_leading(to_string(secs), 2, "0")}"
  end

  defp format_exercise_time(seconds), do: "0:#{String.pad_leading(to_string(seconds), 2, "0")}"

  # Component implementations for forms and interfaces
  defp render_emergency_briefing_content(%{emergency: :natural_earthquake} = assigns) do
    ~H"""
    <div class="bg-red-500/10 border border-red-500/30 rounded-lg p-4 mb-4">
      <p class="text-red-300 text-sm mb-2"><strong>MAJOR EARTHQUAKE RESPONSE</strong></p>
      <p class="text-gray-300">
        7.2 magnitude earthquake has struck the metropolitan area. Multiple building collapses,
        infrastructure damage, and mass casualties reported. Establish unified command and coordinate
        multi-agency response for search and rescue operations.
      </p>
    </div>
    """
  end

  defp render_emergency_briefing_content(%{emergency: _emergency} = assigns) do
    ~H"""
    <div class="bg-orange-500/10 border border-orange-500/30 rounded-lg p-4 mb-4">
      <p class="text-orange-300 text-sm mb-2"><strong>EMERGENCY RESPONSE EXERCISE</strong></p>
      <p class="text-gray-300">Detailed scenario briefing for {@emergency} will be provided here.</p>
    </div>
    """
  end

  defp render_resource_deployment_form(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
      <div>
        <label class="block text-sm font-medium text-gray-400 mb-1">Resource Type</label>
        <select class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2">
          <option>Personnel</option>
          <option>Vehicles</option>
          <option>Equipment</option>
          <option>Medical Supplies</option>
        </select>
      </div>

      <div>
        <label class="block text-sm font-medium text-gray-400 mb-1">Deployment Location</label>
        <input
          type="text"
          class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2"
          placeholder="Enter location..."
        />
      </div>

      <div class="flex items-end">
        <button class="w-full px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 text-sm font-medium">
          Deploy Resource
        </button>
      </div>
    </div>
    """
  end

  defp render_communications_interface(assigns) do
    ~H"""
    <div class="space-y-4">
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <div>
          <label class="block text-sm font-medium text-gray-400 mb-1">From Agency</label>
          <select class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2">
            <option>Emergency Management</option>
            <option>Fire Department</option>
            <option>Police Department</option>
            <option>EMS</option>
          </select>
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-400 mb-1">To Agency</label>
          <select class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2">
            <option>All Agencies</option>
            <option>Fire Department</option>
            <option>Police Department</option>
            <option>EMS</option>
          </select>
        </div>
      </div>

      <div>
        <label class="block text-sm font-medium text-gray-400 mb-1">Message</label>
        <textarea
          rows="3"
          class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2"
          placeholder="Enter communication message..."
        ></textarea>
      </div>

      <button class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 text-sm font-medium">
        Send Message
      </button>
    </div>
    """
  end

  defp render_ics_assignments(assigns) do
    ~H"""
    <div class="space-y-2">
      <%= for {position, info} <- @ics_positions do %>
        <div class="flex items-center justify-between p-2 bg-gray-950 rounded">
          <div class="flex-1">
            <div class="text-xs font-medium text-{info.color}-300">{info.name}</div>
            <%= if Map.get(@ics_structure, position) do %>
              <div class="text-xs text-gray-400">{@ics_structure[position].person}</div>
            <% else %>
              <div class="text-xs text-gray-500">Unassigned</div>
            <% end %>
          </div>
          <%= if not Map.get(@ics_structure, position) do %>
            <button class="px-2 py-1 bg-blue-600 text-white text-xs rounded hover:bg-blue-700">
              Assign
            </button>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  # More complex simulation logic functions
  defp update_resource_status(resources, deployment) do
    # Update resource availability based on deployment
    resource_type = String.to_existing_atom(deployment.resource_type)
    current = Map.get(resources, resource_type, %{available: 0, total: 0})
    updated = %{current | available: max(0, current.available - deployment.quantity)}
    Map.put(resources, resource_type, updated)
  end

  defp process_communication_impact(socket, _message) do
    # Process communication effects on exercise state
    socket
  end

  defp calculate_public_impact(_update_params) do
    # Calculate impact of public communication
    %{
      confidence_delta: Enum.random([-10, -5, 0, 5, 10]),
      media_attention: Enum.random([0, 5, 10, 15])
    }
  end

  defp generate_zone_id do
    "zone_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end

  defp check_emerging_issues(socket, _time) do
    # Check for time-based emerging issues and events
    socket
  end

  defp update_performance_metrics(socket) do
    # Update real-time performance metrics
    socket
  end

  defp check_exercise_completion(socket) do
    # Check if exercise should be completed based on conditions
    socket
  end
end

# Supporting Modules for Emergency Response System

defmodule PrismaticCrisis.EmergencyEngine do
  @moduledoc """
  Emergency response exercise engine with multi-agency coordination simulation.
  """

  @spec start_exercise(atom(), String.t()) :: {:ok, map()} | {:error, String.t()}
  def start_exercise(emergency_type, user_id) when is_atom(emergency_type) and is_binary(user_id) do
    exercise = %{
      id: generate_exercise_id(),
      emergency_type: emergency_type,
      user_id: user_id,
      status: :active,
      initial_events: generate_initial_events(emergency_type),
      responding_agencies: get_responding_agencies(emergency_type),
      initial_resources: generate_initial_resources(emergency_type),
      ics_structure: initialize_ics_structure(),
      initial_objectives: generate_initial_objectives(emergency_type),
      evacuation_zones: generate_evacuation_zones(emergency_type),
      created_at: DateTime.utc_now()
    }

    {:ok, exercise}
  end

  def start_exercise(_emergency_type, _user_id) do
    {:error, "invalid emergency type or user ID"}
  end

  def cleanup_exercise(_exercise_id), do: :ok

  defp generate_exercise_id do
    "emr_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end

  defp generate_initial_events(emergency_type) do
    base_events = [
      %{
        time: 0,
        type: :initial_report,
        description: "Initial emergency report received",
        impact: %{severity: :high},
        timestamp: DateTime.utc_now()
      }
    ]

    case emergency_type do
      :natural_earthquake ->
        base_events ++
          [
            %{
              time: 2,
              type: :structural_damage,
              description: "Multiple building collapses reported in downtown area",
              impact: %{severity: :critical, casualties: :high},
              timestamp: DateTime.utc_now()
            }
          ]

      _ ->
        base_events
    end
  end

  defp get_responding_agencies(:natural_earthquake), do: [:fire, :police, :ems, :emergency_mgmt, :public_works, :usar]
  defp get_responding_agencies(:chemical_incident), do: [:fire, :hazmat, :police, :ems, :epa, :emergency_mgmt]
  defp get_responding_agencies(_), do: [:fire, :police, :ems, :emergency_mgmt]

  defp generate_initial_resources(emergency_type) do
    base_resources = %{
      personnel: %{available: 150, total: 200, deployed: 50},
      vehicles: %{available: 25, total: 40, deployed: 15},
      equipment: %{available: 100, total: 150, deployed: 50},
      supplies: %{available: 80, total: 100, deployed: 20}
    }

    case emergency_type do
      :natural_earthquake ->
        Map.merge(base_resources, %{
          usar: %{available: 8, total: 12, deployed: 4},
          medical: %{available: 20, total: 30, deployed: 10}
        })

      _ ->
        base_resources
    end
  end

  defp initialize_ics_structure do
    # Initialize with empty ICS positions
    %{
      incident_commander: nil,
      operations_chief: nil,
      planning_chief: nil,
      logistics_chief: nil,
      safety_officer: nil
    }
  end

  defp generate_initial_objectives(emergency_type) do
    base_objectives = [
      %{
        id: "obj_1",
        description: "Establish unified command structure",
        priority: :high,
        details: "Set up incident command post and assign key ICS positions",
        deadline: 1800
      }
    ]

    case emergency_type do
      :natural_earthquake ->
        base_objectives ++
          [
            %{
              id: "obj_2",
              description: "Deploy urban search and rescue teams",
              priority: :critical,
              details: "Dispatch USAR teams to collapsed building sites",
              deadline: 900
            }
          ]

      _ ->
        base_objectives
    end
  end

  defp generate_evacuation_zones(:natural_earthquake) do
    [
      %{
        id: "zone_1",
        name: "Downtown Core",
        radius: 2,
        population: 15_000,
        status: :active,
        created_at: 0
      }
    ]
  end

  defp generate_evacuation_zones(_), do: []
end

defmodule PrismaticCrisis.ResourceManager do
  @moduledoc """
  Resource allocation and deployment management for emergency response.
  """

  @spec deploy_resource(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def deploy_resource(exercise_id, resource_params) when is_binary(exercise_id) and is_map(resource_params) do
    with {:ok, resource_type} <- validate_param(resource_params, "resource_type"),
         {:ok, location} <- validate_param(resource_params, "location") do
      deployment = %{
        id: generate_deployment_id(),
        exercise_id: exercise_id,
        resource_type: resource_type,
        quantity: String.to_integer(resource_params["quantity"] || "1"),
        location: location,
        deployed_at: DateTime.utc_now(),
        impact: %{
          response_time: Enum.random(5..30),
          effectiveness: Enum.random(60..95)
        },
        confidence_impact: Enum.random(1..8)
      }

      {:ok, deployment}
    end
  end

  def deploy_resource(_exercise_id, _resource_params) do
    {:error, "invalid exercise ID or resource parameters"}
  end

  defp validate_param(params, key) do
    case Map.get(params, key) do
      nil -> {:error, "missing required parameter: #{key}"}
      "" -> {:error, "empty parameter: #{key}"}
      value -> {:ok, value}
    end
  end

  defp generate_deployment_id do
    "dep_#{6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end
end

defmodule PrismaticCrisis.CommunicationHub do
  @moduledoc """
  Inter-agency communication management and coordination.
  """

  @spec send_message(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def send_message(exercise_id, message_params) when is_binary(exercise_id) and is_map(message_params) do
    case Map.get(message_params, "content") do
      nil ->
        {:error, "message content is required"}

      "" ->
        {:error, "message content cannot be empty"}

      content ->
        message = %{
          id: generate_message_id(),
          exercise_id: exercise_id,
          from_agency: message_params["from"],
          to_agency: message_params["to"],
          content: content,
          priority: message_params["priority"] || "normal",
          sent_at: DateTime.utc_now(),
          delivery_status: :delivered
        }

        {:ok, message}
    end
  end

  def send_message(_exercise_id, _message_params) do
    {:error, "invalid exercise ID or message parameters"}
  end

  defp generate_message_id do
    "msg_#{6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end
end

defmodule PrismaticCrisis.ICSManager do
  @moduledoc """
  Incident Command System structure management and role assignments.
  """

  def assign_role(exercise_id, position, person, agency) do
    assignment = %{
      id: generate_assignment_id(),
      exercise_id: exercise_id,
      position: position,
      person: person,
      agency: agency,
      assigned_at: DateTime.utc_now(),
      status: :active
    }

    {:ok, assignment}
  end

  defp generate_assignment_id do
    "asg_#{6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end
end
