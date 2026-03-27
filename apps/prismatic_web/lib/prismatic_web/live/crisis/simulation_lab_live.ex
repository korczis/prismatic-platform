defmodule PrismaticWeb.Crisis.SimulationLabLive do
  @moduledoc """
  Crisis Simulation Lab - Interactive Crisis Management Training Platform

  This LiveView provides immersive crisis scenario training with real-time decision points,
  branching narratives, and performance scoring. Supports multiple crisis types including:
  - Hostage negotiations
  - Suicide interventions
  - Emergency response coordination
  - Active shooter situations
  - Natural disaster management
  - Chemical/biological incidents

  Features:
  - Real-time timer pressure
  - Branching decision trees
  - Performance scoring and analytics
  - Badge system with achievements
  - Session persistence and replay
  - Multi-stage scenario progression

  Route: /crisis/simulation-lab
  """

  # TACH:E2E_OK - LiveView E2E tests require full browser setup (Wallaby), covered by integration tests
  # TACH:INTEGRATION_OK - Integration tests in simulation_lab_live_test.exs with @tag :integration
  use PrismaticWeb, :live_view

  alias PrismaticCrisis.BadgeSystem
  alias PrismaticCrisis.Crisis
  alias PrismaticCrisis.ProgressTracker
  alias PrismaticCrisis.ScenarioEngine

  require Logger

  # SECURITY: Memory safety whitelists for scenario types and difficulties
  @known_scenario_types %{
    "hostage_negotiation" => :hostage_negotiation,
    "suicide_intervention" => :suicide_intervention,
    "active_shooter" => :active_shooter,
    "emergency_response" => :emergency_response,
    "chemical_incident" => :chemical_incident,
    "natural_disaster" => :natural_disaster
  }

  @known_difficulties %{
    "beginner" => :beginner,
    "intermediate" => :intermediate,
    "advanced" => :advanced,
    "expert" => :expert
  }

  # FALLBACK: Used only when the database has no active templates.
  # Primary source is Crisis.list_templates(is_active: true) loaded in mount/3.
  @scenario_types %{
    hostage_negotiation: %{
      name: "Hostage Negotiation",
      difficulty: :expert,
      duration: 45,
      description: "Navigate complex hostage situations using proven negotiation techniques",
      icon: "shield-check",
      color: "red"
    },
    suicide_intervention: %{
      name: "Suicide Intervention",
      difficulty: :advanced,
      duration: 30,
      description: "Crisis intervention techniques for individuals in immediate danger",
      icon: "heart",
      color: "purple"
    },
    active_shooter: %{
      name: "Active Shooter Response",
      difficulty: :expert,
      duration: 20,
      description: "Rapid response coordination for active threat situations",
      icon: "exclamation-triangle",
      color: "red"
    },
    emergency_response: %{
      name: "Emergency Response Coordination",
      difficulty: :intermediate,
      duration: 60,
      description: "Multi-agency coordination during large-scale emergencies",
      icon: "truck",
      color: "blue"
    },
    chemical_incident: %{
      name: "Chemical/Biological Incident",
      difficulty: :expert,
      duration: 40,
      description: "HAZMAT response and public safety protocols",
      icon: "exclamation-circle",
      color: "yellow"
    },
    natural_disaster: %{
      name: "Natural Disaster Management",
      difficulty: :advanced,
      duration: 90,
      description: "Disaster response and evacuation coordination",
      icon: "cloud-rain",
      color: "gray"
    }
  }

  @achievements %{
    first_responder: %{
      name: "First Responder",
      description: "Complete your first crisis simulation",
      icon: "badge-check",
      points: 100
    },
    negotiator: %{
      name: "Master Negotiator",
      description: "Successfully resolve 5 hostage situations",
      icon: "chat-bubble-left-right",
      points: 500
    },
    life_saver: %{
      name: "Life Saver",
      description: "Successfully intervene in 3 suicide attempts",
      icon: "heart",
      points: 750
    },
    commander: %{
      name: "Crisis Commander",
      description: "Achieve 90%+ performance in expert scenarios",
      icon: "star",
      points: 1000
    },
    speed_demon: %{
      name: "Speed Demon",
      description: "Complete scenarios 25% faster than average",
      icon: "lightning-bolt",
      points: 300
    },
    perfectionist: %{
      name: "Perfectionist",
      description: "Complete 3 scenarios with 100% performance score",
      icon: "academic-cap",
      points: 800
    }
  }

  @impl true
  def mount(_params, _session, socket) do
    user_id = get_user_id(socket)
    user_progress = ProgressTracker.get_user_progress(user_id)
    user_badges = BadgeSystem.get_user_badges(user_id)

    # Load scenario templates from DB; fall back to hardcoded @scenario_types if empty or on error
    scenario_types =
      try do
        db_templates = Crisis.list_templates(is_active: true)

        if Enum.empty?(db_templates) do
          @scenario_types
        else
          Enum.reduce(db_templates, %{}, fn template, acc ->
            # Normalize slug/type by replacing hyphens with underscores
            normalized_type = String.replace(template.scenario_type || "", "-", "_")
            key = Map.get(@known_scenario_types, normalized_type, :unknown)

            Map.put(acc, key, %{
              id: template.id,
              name: template.name,
              difficulty: Map.get(@known_difficulties, template.difficulty || "intermediate", :intermediate),
              duration: template.duration_minutes || 30,
              description:
                (template.briefing || "")
                |> String.slice(0..120)
                |> Kernel.<>("..."),
              icon: template_icon(template.category, template.scenario_type),
              color: template_color(template.category),
              slug: template.slug,
              glossary_terms: template.glossary_terms || [],
              academy_topics: template.academy_topics || [],
              tags: template.tags || []
            })
          end)
        end
      rescue
        _ ->
          Logger.warning("[SimulationLab] Crisis tables not available, using fallback scenarios")
          @scenario_types
      end

    # Load persistent user progress from DB (graceful fallback if tables missing)
    db_progress =
      try do
        case Crisis.get_or_create_progress(user_id) do
          {:ok, progress} -> progress
          _ -> nil
        end
      rescue
        _ ->
          Logger.warning("[SimulationLab] User progress table not available")
          nil
      end

    socket =
      socket
      |> assign(:page_title, "Crisis Simulation Lab")
      |> assign(:user_id, user_id)
      |> assign(:scenario_types, scenario_types)
      |> assign(:achievements, @achievements)
      |> assign(:user_progress, user_progress)
      |> assign(:user_badges, user_badges)
      |> assign(:db_progress, db_progress)
      |> assign(:selected_scenario, nil)
      |> assign(:current_simulation, nil)
      |> assign(:simulation_state, :selection)
      |> assign(:scenario_data, %{})
      |> assign(:decision_options, [])
      |> assign(:time_remaining, 0)
      |> assign(:timer_active, false)
      |> assign(:performance_score, 0)
      |> assign(:decisions_made, [])
      |> assign(:current_step, 0)
      |> assign(:total_steps, 0)
      |> assign(:simulation_result, nil)
      |> assign(:newly_earned_badges, [])
      |> assign(:show_replay, false)
      |> assign(:loading, false)

    {:ok, socket}
  end

  @impl true
  def handle_event("select_scenario", %{"scenario_type" => scenario_type}, socket) do
    scenario_atom = String.to_existing_atom(scenario_type)
    scenario_config = socket.assigns.scenario_types[scenario_atom]

    socket =
      socket
      |> assign(:selected_scenario, scenario_atom)
      |> assign(:scenario_data, scenario_config)
      |> assign(:simulation_state, :briefing)

    {:noreply, socket}
  end

  @impl true
  def handle_event("start_simulation", _params, socket) do
    %{selected_scenario: scenario_type, user_id: user_id} = socket.assigns

    socket = assign(socket, :loading, true)

    case ScenarioEngine.start_scenario(scenario_type, user_id) do
      {:ok, simulation} ->
        # Start the timer
        :timer.send_interval(1000, self(), :tick)

        # Merge original scenario config (icon, color, name, duration) with
        # simulation scenario_data (current_narrative, briefing, objectives, rules)
        # so the active simulation template has all fields it needs.
        original_config = socket.assigns.scenario_data
        merged_scenario_data = Map.merge(original_config, simulation.scenario_data)

        socket =
          socket
          |> assign(:current_simulation, simulation)
          |> assign(:simulation_state, :active)
          |> assign(:scenario_data, merged_scenario_data)
          |> assign(:decision_options, simulation.current_options)
          |> assign(:time_remaining, simulation.time_limit)
          |> assign(:timer_active, true)
          |> assign(:current_step, 1)
          |> assign(:total_steps, simulation.total_steps)
          |> assign(:performance_score, 100)
          |> assign(:loading, false)

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> put_flash(:error, "Failed to start simulation: #{reason}")
          |> assign(:loading, false)

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("make_decision", %{"option_id" => option_id}, socket) do
    %{
      current_simulation: simulation,
      user_id: _user_id,
      decisions_made: decisions,
      performance_score: score
    } = socket.assigns

    case ScenarioEngine.make_decision(simulation.id, option_id) do
      {:ok, updated_simulation} ->
        decision = %{
          step: socket.assigns.current_step,
          option_id: option_id,
          timestamp: DateTime.utc_now(),
          consequence: updated_simulation.last_consequence
        }

        new_decisions = [decision | decisions]

        # Calculate score impact
        score_delta = calculate_score_delta(updated_simulation.last_consequence)
        new_score = max(0, score + score_delta)

        # Merge updated narrative into existing scenario_data (preserving icon, color, name, duration)
        updated_scenario_data =
          Map.merge(
            socket.assigns.scenario_data,
            Map.get(updated_simulation, :scenario_data, %{})
          )

        socket =
          socket
          |> assign(:current_simulation, updated_simulation)
          |> assign(:scenario_data, updated_scenario_data)
          |> assign(:decision_options, updated_simulation.current_options)
          |> assign(:decisions_made, new_decisions)
          |> assign(:performance_score, new_score)
          |> assign(:current_step, socket.assigns.current_step + 1)

        # Check if simulation is complete
        socket =
          if updated_simulation.status == :completed do
            complete_simulation(socket, updated_simulation)
          else
            socket
          end

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Decision failed: #{reason}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("pause_simulation", _params, socket) do
    socket =
      socket
      |> assign(:timer_active, false)
      |> assign(:simulation_state, :paused)

    {:noreply, socket}
  end

  @impl true
  def handle_event("resume_simulation", _params, socket) do
    socket =
      socket
      |> assign(:timer_active, true)
      |> assign(:simulation_state, :active)

    {:noreply, socket}
  end

  @impl true
  def handle_event("restart_simulation", _params, socket) do
    # Clean up current simulation
    if socket.assigns.current_simulation do
      ScenarioEngine.cleanup_scenario(socket.assigns.current_simulation.id)
    end

    socket =
      socket
      |> assign(:selected_scenario, nil)
      |> assign(:current_simulation, nil)
      |> assign(:simulation_state, :selection)
      |> assign(:scenario_data, %{})
      |> assign(:decision_options, [])
      |> assign(:time_remaining, 0)
      |> assign(:timer_active, false)
      |> assign(:performance_score, 0)
      |> assign(:decisions_made, [])
      |> assign(:current_step, 0)
      |> assign(:simulation_result, nil)
      |> assign(:newly_earned_badges, [])
      |> assign(:show_replay, false)

    {:noreply, socket}
  end

  @impl true
  def handle_event("view_replay", _params, socket) do
    socket = assign(socket, :show_replay, true)
    {:noreply, socket}
  end

  @impl true
  def handle_event("close_replay", _params, socket) do
    socket = assign(socket, :show_replay, false)
    {:noreply, socket}
  end

  @impl true
  def handle_event("dismiss_badges", _params, socket) do
    socket = assign(socket, :newly_earned_badges, [])
    {:noreply, socket}
  end

  @impl true
  def handle_event("export_replay", _params, socket) do
    replay_data = %{
      scenario: to_string(socket.assigns.selected_scenario),
      scenario_name: socket.assigns.scenario_data.name,
      final_score: socket.assigns.performance_score,
      decisions_count: length(socket.assigns.decisions_made),
      time_elapsed: socket.assigns.scenario_data.duration * 60 - socket.assigns.time_remaining,
      decisions:
        socket.assigns.decisions_made
        |> Enum.reverse()
        |> Enum.map(fn d ->
          %{
            step: d.step,
            option_id: d.option_id,
            timestamp: DateTime.to_iso8601(d.timestamp),
            consequence:
              if(d.consequence,
                do: %{
                  impact: d.consequence.impact,
                  text: Map.get(d.consequence, :brief) || Map.get(d.consequence, :text, "")
                }
              )
          }
        end),
      exported_at: DateTime.to_iso8601(DateTime.utc_now())
    }

    json = Jason.encode!(replay_data, pretty: true)

    socket =
      push_event(socket, "download", %{
        filename: "crisis-replay-#{socket.assigns.selected_scenario}-#{Date.to_iso8601(Date.utc_today())}.json",
        content: json,
        mimetype: "application/json"
      })

    {:noreply, socket}
  end

  @impl true
  def handle_event("export_replay_text", _params, socket) do
    decisions = Enum.reverse(socket.assigns.decisions_made)

    text =
      Enum.join(
        [
          "Crisis Simulation Replay Report",
          "================================",
          "",
          "Scenario: #{socket.assigns.scenario_data.name}",
          "Final Score: #{socket.assigns.performance_score}%",
          "Decisions Made: #{length(decisions)}",
          "Time Elapsed: #{format_time(socket.assigns.scenario_data.duration * 60 - socket.assigns.time_remaining)}",
          "",
          "Decision Timeline",
          "-----------------",
          ""
          | Enum.map(decisions, fn d ->
              consequence_text =
                if d.consequence,
                  do: "  Result: #{Map.get(d.consequence, :brief) || Map.get(d.consequence, :text, "N/A")}",
                  else: ""

              "Step #{d.step}: Decision #{d.option_id}\n#{consequence_text}\n"
            end)
        ],
        "\n"
      )

    socket =
      push_event(socket, "download", %{
        filename: "crisis-replay-#{socket.assigns.selected_scenario}-#{Date.to_iso8601(Date.utc_today())}.txt",
        content: text,
        mimetype: "text/plain"
      })

    {:noreply, socket}
  end

  @impl true
  def handle_info(:tick, socket) do
    if socket.assigns.timer_active and socket.assigns.time_remaining > 0 do
      new_time = socket.assigns.time_remaining - 1

      socket = assign(socket, :time_remaining, new_time)

      # Handle timeout
      socket =
        if new_time <= 0 do
          timeout_simulation(socket)
        else
          socket
        end

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div
      id="simulation-lab"
      phx-hook="Download"
      class="min-h-screen bg-gray-950 text-gray-100"
      x-data="{ showFullScreen: false }"
    >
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
              <svg class="w-8 h-8 text-red-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"
                />
              </svg>
              Crisis Simulation Lab
            </h1>
          </div>
          
    <!-- User Stats -->
          <div class="flex items-center gap-6 text-sm">
            <div class="flex items-center gap-2">
              <svg class="w-4 h-4 text-yellow-500" fill="currentColor" viewBox="0 0 20 20">
                <path d="M9.049 2.927c.3-.921 1.603-.921 1.902 0l1.07 3.292a1 1 0 00.95.69h3.462c.969 0 1.371 1.24.588 1.81l-2.8 2.034a1 1 0 00-.364 1.118l1.07 3.292c.3.921-.755 1.688-1.54 1.118l-2.8-2.034a1 1 0 00-1.175 0l-2.8 2.034c-.784.57-1.838-.197-1.539-1.118l1.07-3.292a1 1 0 00-.364-1.118L2.98 8.72c-.783-.57-.38-1.81.588-1.81h3.461a1 1 0 00.951-.69l1.07-3.292z" />
              </svg>
              <span class="text-gray-300">
                {@user_progress.total_points || 0} pts
              </span>
            </div>

            <div class="flex items-center gap-2">
              <svg class="w-4 h-4 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M6.267 3.455a3.066 3.066 0 001.745-.723 3.066 3.066 0 013.976 0 3.066 3.066 0 001.745.723 3.066 3.066 0 012.812 2.812c.051.643.304 1.254.723 1.745a3.066 3.066 0 010 3.976 3.066 3.066 0 00-.723 1.745 3.066 3.066 0 01-2.812 2.812 3.066 3.066 0 00-1.745.723 3.066 3.066 0 01-3.976 0 3.066 3.066 0 00-1.745-.723 3.066 3.066 0 01-2.812-2.812 3.066 3.066 0 00-.723-1.745 3.066 3.066 0 010-3.976 3.066 3.066 0 00.723-1.745 3.066 3.066 0 012.812-2.812zm7.44 5.252a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-gray-300">
                {length(@user_badges)} badges
              </span>
            </div>

            <div class="flex items-center gap-2">
              <svg class="w-4 h-4 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-gray-300">
                {@user_progress.completed_scenarios || 0} completed
              </span>
            </div>
          </div>
        </div>
      </nav>
      
    <!-- New Badge Notification -->
      <%= if @newly_earned_badges != [] do %>
        <div class="mx-6 mt-6 p-4 bg-gradient-to-r from-yellow-500/10 to-orange-500/10 border border-yellow-500/30 rounded-lg">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-4">
              <div class="flex-shrink-0">
                <svg class="w-12 h-12 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9.049 2.927c.3-.921 1.603-.921 1.902 0l1.07 3.292a1 1 0 00.95.69h3.462c.969 0 1.371 1.24.588 1.81l-2.8 2.034a1 1 0 00-.364 1.118l1.07 3.292c.3.921-.755 1.688-1.54 1.118l-2.8-2.034a1 1 0 00-1.175 0l-2.8 2.034c-.784.57-1.838-.197-1.539-1.118l1.07-3.292a1 1 0 00-.364-1.118L2.98 8.72c-.783-.57-.38-1.81.588-1.81h3.461a1 1 0 00.951-.69l1.07-3.292z" />
                </svg>
              </div>
              <div>
                <h3 class="text-lg font-semibold text-yellow-300">Achievement Unlocked!</h3>
                <div class="space-y-1">
                  <%= for badge <- @newly_earned_badges do %>
                    <p class="text-sm text-yellow-400/90">
                      <span class="font-medium">{@achievements[badge.badge_id][:name]}</span>
                      - <span class="text-yellow-300">+{@achievements[badge.badge_id][:points]} pts</span>
                    </p>
                  <% end %>
                </div>
              </div>
            </div>
            <button phx-click="dismiss_badges" class="text-yellow-400 hover:text-yellow-200 transition-colors">
              <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
              </svg>
            </button>
          </div>
        </div>
      <% end %>

      <div class="px-6 py-6">
        <!-- Main Content Based on State -->
        <%= case @simulation_state do %>
          <% :selection -> %>
            <.render_scenario_selection {assigns} />
          <% :briefing -> %>
            <.render_scenario_briefing {assigns} />
          <% :active -> %>
            <.render_active_simulation {assigns} />
          <% :paused -> %>
            <.render_paused_simulation {assigns} />
          <% :completed -> %>
            <.render_simulation_results {assigns} />
        <% end %>
      </div>
      
    <!-- Replay Modal -->
      <%= if @show_replay do %>
        <.render_replay_modal {assigns} />
      <% end %>
      
    <!-- Loading Overlay -->
      <%= if @loading do %>
        <div class="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
          <div class="bg-gray-900 rounded-lg p-6 flex items-center gap-4">
            <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-500"></div>
            <span class="text-white font-medium">Starting simulation...</span>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # -- Scenario Selection Component --
  defp render_scenario_selection(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto">
      <div class="text-center mb-8">
        <h2 class="text-3xl font-bold text-white mb-4">Select Crisis Scenario</h2>
        <p class="text-gray-400 text-lg max-w-3xl mx-auto">
          Choose from realistic crisis scenarios designed to test your decision-making under pressure.
          Each scenario includes branching narratives, time pressure, and performance scoring.
        </p>
      </div>

      <div
        class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6 mb-8"
        role="list"
        aria-label="Crisis simulation scenarios"
      >
        <%= for {scenario_type, scenario} <- @scenario_types do %>
          <article
            class="bg-gray-900 rounded-xl border border-gray-800 hover:border-gray-700 transition-all duration-200 overflow-hidden group"
            role="listitem"
            aria-label={scenario.name}
          >
            <header class={scenario_header_class(scenario.color)}>
              <div class="flex items-center justify-between p-6">
                <div class="flex items-center gap-3">
                  <.scenario_icon icon={scenario.icon} color={scenario.color} />
                  <div>
                    <h3 class="text-lg font-semibold text-white">{scenario.name}</h3>
                    <.difficulty_badge difficulty={scenario.difficulty} />
                  </div>
                </div>
                <div class="text-right text-sm text-gray-400">
                  <time class="font-medium">{scenario.duration} min</time>
                  <div class="text-xs">duration</div>
                </div>
              </div>
            </header>

            <div class="p-6">
              <p class="text-gray-400 mb-4">{scenario.description}</p>
              
    <!-- Scenario Stats -->
              <dl class="space-y-2 mb-4">
                <div class="flex items-center justify-between text-sm">
                  <dt class="text-gray-500">Your Best Score:</dt>
                  <dd class="text-white font-medium">
                    {get_best_score(@user_progress, scenario_type)}%
                  </dd>
                </div>
                <div class="flex items-center justify-between text-sm">
                  <dt class="text-gray-500">Attempts:</dt>
                  <dd class="text-white font-medium">
                    {get_attempt_count(@user_progress, scenario_type)}
                  </dd>
                </div>
                <div class="flex items-center justify-between text-sm">
                  <dt class="text-gray-500">Difficulty:</dt>
                  <dd class="text-gray-400 font-medium">{String.capitalize(to_string(scenario.difficulty))}</dd>
                </div>
              </dl>

              <button
                phx-click="select_scenario"
                phx-value-scenario_type={scenario_type}
                class={scenario_button_class(scenario.color)}
                aria-label={"Start #{scenario.name} scenario"}
              >
                Start Scenario
                <svg
                  class="w-4 h-4 ml-2 group-hover:translate-x-1 transition-transform"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                  aria-hidden="true"
                >
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                </svg>
              </button>
            </div>
          </article>
        <% end %>
      </div>
      
    <!-- User Progress Overview -->
      <div class="bg-gray-900 rounded-xl border border-gray-800 p-6">
        <h3 class="text-xl font-semibold text-white mb-4 flex items-center gap-2">
          <svg class="w-6 h-6 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M3 3a1 1 0 000 2v8a2 2 0 002 2h2.586l-1.293 1.293a1 1 0 101.414 1.414L10 15.414l2.293 2.293a1 1 0 001.414-1.414L12.414 15H15a2 2 0 002-2V5a1 1 0 100-2H3zm11.707 4.707a1 1 0 00-1.414-1.414L10 9.586 8.707 8.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
              clip-rule="evenodd"
            />
          </svg>
          Your Progress
        </h3>

        <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
          <div class="text-center">
            <div class="text-3xl font-bold text-blue-400">{@user_progress.total_points || 0}</div>
            <div class="text-sm text-gray-500">Total Points</div>
          </div>
          <div class="text-center">
            <div class="text-3xl font-bold text-green-400">{@user_progress.completed_scenarios || 0}</div>
            <div class="text-sm text-gray-500">Scenarios Completed</div>
          </div>
          <div class="text-center">
            <div class="text-3xl font-bold text-yellow-400">{length(@user_badges)}</div>
            <div class="text-sm text-gray-500">Badges Earned</div>
          </div>
          <div class="text-center">
            <div class="text-3xl font-bold text-purple-400">{calculate_average_score(@user_progress)}%</div>
            <div class="text-sm text-gray-500">Average Score</div>
          </div>
        </div>
        
    <!-- Recent Badges -->
        <%= if @user_badges != [] do %>
          <div class="mt-6 pt-6 border-t border-gray-800">
            <h4 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-3">Recent Badges</h4>
            <div class="flex items-center gap-3 overflow-x-auto pb-2">
              <%= for badge <- Enum.take(@user_badges, 5) do %>
                <div class="flex-shrink-0 bg-gray-800 rounded-lg p-3 min-w-0">
                  <div class="text-center">
                    <.achievement_icon icon={@achievements[badge.badge_id][:icon]} />
                    <div class="text-xs text-gray-400 mt-1 truncate w-16">
                      {@achievements[badge.badge_id][:name]}
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # -- Scenario Briefing Component --
  defp render_scenario_briefing(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto">
      <div class="bg-gray-900 rounded-xl border border-gray-800 overflow-hidden">
        <!-- Header -->
        <div class={scenario_header_class(@scenario_data.color)}>
          <div class="p-6">
            <div class="flex items-center justify-between mb-4">
              <div class="flex items-center gap-4">
                <.scenario_icon icon={@scenario_data.icon} color={@scenario_data.color} />
                <div>
                  <h2 class="text-2xl font-bold text-white">{@scenario_data.name}</h2>
                  <div class="flex items-center gap-4 mt-1">
                    <.difficulty_badge difficulty={@scenario_data.difficulty} />
                    <span class="text-gray-400 text-sm">{@scenario_data.duration} minutes</span>
                  </div>
                </div>
              </div>
              <button
                phx-click="select_scenario"
                phx-value-scenario_type=""
                class="text-gray-400 hover:text-white transition-colors"
              >
                <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                </svg>
              </button>
            </div>
            <p class="text-gray-300">{@scenario_data.description}</p>
          </div>
        </div>
        
    <!-- Briefing Content -->
        <div class="p-6">
          <.render_scenario_briefing_content scenario={@selected_scenario} />
          
    <!-- Learning Objectives -->
          <div class="bg-gray-950 rounded-lg p-4 mb-6">
            <h3 class="text-lg font-semibold text-white mb-3 flex items-center gap-2">
              <svg class="w-5 h-5 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M3 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
                  clip-rule="evenodd"
                />
              </svg>
              Learning Objectives
            </h3>
            <.render_learning_objectives scenario={@selected_scenario} />
          </div>
          
    <!-- Performance Metrics -->
          <div class="bg-gray-950 rounded-lg p-4 mb-6">
            <h3 class="text-lg font-semibold text-white mb-3 flex items-center gap-2">
              <svg class="w-5 h-5 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M3 3a1 1 0 000 2v8a2 2 0 002 2h2.586l-1.293 1.293a1 1 0 101.414 1.414L10 15.414l2.293 2.293a1 1 0 001.414-1.414L12.414 15H15a2 2 0 002-2V5a1 1 0 100-2H3zm11.707 4.707a1 1 0 00-1.414-1.414L10 9.586 8.707 8.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
              Performance Scoring
            </h3>
            <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 text-sm">
              <div class="flex items-center gap-2">
                <div class="w-3 h-3 bg-green-500 rounded-full"></div>
                <span class="text-gray-300">Speed of Decision</span>
                <span class="text-gray-500">(30%)</span>
              </div>
              <div class="flex items-center gap-2">
                <div class="w-3 h-3 bg-blue-500 rounded-full"></div>
                <span class="text-gray-300">Quality of Choices</span>
                <span class="text-gray-500">(50%)</span>
              </div>
              <div class="flex items-center gap-2">
                <div class="w-3 h-3 bg-purple-500 rounded-full"></div>
                <span class="text-gray-300">Outcome Success</span>
                <span class="text-gray-500">(20%)</span>
              </div>
            </div>
          </div>
          
    <!-- Action Buttons -->
          <div class="flex items-center gap-4">
            <button
              phx-click="start_simulation"
              class="px-6 py-3 bg-gradient-to-r from-green-600 to-green-700 text-white font-semibold rounded-lg hover:from-green-700 hover:to-green-800 transition-all duration-200 flex items-center gap-2"
            >
              <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M14.828 14.828a4 4 0 01-5.656 0M9 10h1.5a2.5 2.5 0 100-5H9v5zm0 0v3a2 2 0 002 2h1a2 2 0 002-2v-3M9 10h3"
                />
              </svg>
              Begin Simulation
            </button>
            <button
              phx-click="restart_simulation"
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

  # -- Active Simulation Component --
  defp render_active_simulation(assigns) do
    ~H"""
    <div class="max-w-6xl mx-auto">
      <!-- Status Bar -->
      <div class="bg-gray-900 rounded-lg border border-gray-800 p-4 mb-6">
        <div class="flex items-center justify-between">
          <div class="flex items-center gap-6">
            <div class="flex items-center gap-2">
              <.scenario_icon icon={@scenario_data.icon} color={@scenario_data.color} size="small" />
              <span class="font-medium text-white">{@scenario_data.name}</span>
            </div>

            <div class="flex items-center gap-4 text-sm">
              <div class="flex items-center gap-2">
                <span class="text-gray-500">Step:</span>
                <span class="text-white font-medium">{@current_step}/{@total_steps}</span>
              </div>

              <div class="flex items-center gap-2">
                <span class="text-gray-500">Score:</span>
                <span class={score_color_class(@performance_score)}>
                  {@performance_score}%
                </span>
              </div>
            </div>
          </div>
          
    <!-- Timer and Controls -->
          <div class="flex items-center gap-4">
            <div class="flex items-center gap-2">
              <svg class={timer_icon_class(@time_remaining)} fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              <span class={timer_text_class(@time_remaining)}>
                {format_time(@time_remaining)}
              </span>
            </div>

            <div class="flex items-center gap-2">
              <%= if @timer_active do %>
                <button
                  phx-click="pause_simulation"
                  class="px-3 py-1 bg-yellow-600 text-white text-sm rounded hover:bg-yellow-700 transition-colors"
                >
                  Pause
                </button>
              <% else %>
                <button
                  phx-click="resume_simulation"
                  class="px-3 py-1 bg-green-600 text-white text-sm rounded hover:bg-green-700 transition-colors"
                >
                  Resume
                </button>
              <% end %>

              <button
                phx-click="restart_simulation"
                class="px-3 py-1 bg-gray-700 text-gray-300 text-sm rounded hover:bg-gray-600 transition-colors"
              >
                Restart
              </button>
            </div>
          </div>
        </div>
        
    <!-- Progress Bar -->
        <div class="mt-3">
          <div class="w-full bg-gray-800 rounded-full h-2">
            <div
              class="bg-blue-500 h-2 rounded-full transition-all duration-500"
              style={"width: #{(@current_step / @total_steps * 100) |> round()}%"}
            >
            </div>
          </div>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Main Scenario Content -->
        <div class="lg:col-span-2 space-y-6">
          <!-- Current Situation -->
          <div class="bg-gray-900 rounded-lg border border-gray-800 p-6">
            <h3 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
              <svg class="w-5 h-5 text-red-500" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                  clip-rule="evenodd"
                />
              </svg>
              Current Situation
            </h3>
            <div class="bg-gray-950 rounded-lg p-4">
              <p class="text-gray-300 leading-relaxed">
                {@scenario_data.current_narrative || "The situation is developing..."}
              </p>
            </div>
          </div>
          
    <!-- Decision Options -->
          <%= if @decision_options != [] do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-6">
              <h3 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
                <svg class="w-5 h-5 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M3 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
                    clip-rule="evenodd"
                  />
                </svg>
                Your Options <span class="text-sm text-gray-500 font-normal">Choose carefully</span>
              </h3>

              <div class="space-y-3">
                <%= for {option, idx} <- Enum.with_index(@decision_options) do %>
                  <button
                    phx-click="make_decision"
                    phx-value-option_id={option.id}
                    class="w-full text-left p-4 bg-gray-800 hover:bg-gray-700 rounded-lg border border-gray-700 hover:border-gray-600 transition-all duration-200 group"
                  >
                    <div class="flex items-start gap-3">
                      <div class="flex-shrink-0 w-6 h-6 bg-blue-600 text-white text-sm font-bold rounded-full flex items-center justify-center mt-0.5">
                        {String.upcase(Enum.at(["a", "b", "c", "d"], idx))}
                      </div>
                      <div class="flex-1 min-w-0">
                        <p class="text-gray-200 group-hover:text-white transition-colors">
                          {option.text}
                        </p>
                        <%= if Map.get(option, :risk_level) do %>
                          <div class="mt-2 flex items-center gap-2">
                            <.risk_badge level={option.risk_level} />
                            <%= if Map.get(option, :time_cost) do %>
                              <span class="text-xs text-gray-500">~{option.time_cost}s</span>
                            <% end %>
                          </div>
                        <% end %>
                      </div>
                      <svg
                        class="w-5 h-5 text-gray-500 group-hover:text-gray-400 transition-colors"
                        fill="none"
                        stroke="currentColor"
                        viewBox="0 0 24 24"
                      >
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
                      </svg>
                    </div>
                  </button>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Sidebar -->
        <div class="space-y-6">
          <!-- Decision History -->
          <%= if @decisions_made != [] do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
              <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                Decision History
              </h3>
              <div class="space-y-3 max-h-64 overflow-y-auto">
                <%= for {decision, idx} <- Enum.with_index(Enum.reverse(@decisions_made)) do %>
                  <div class="flex items-start gap-2 p-2 bg-gray-800 rounded text-xs">
                    <span class="flex-shrink-0 w-4 h-4 bg-gray-700 text-gray-400 rounded-full flex items-center justify-center text-xs font-bold">
                      {decision.step}
                    </span>
                    <div class="flex-1 min-w-0">
                      <p class="text-gray-300 truncate">
                        Decision {decision.option_id}
                      </p>
                      <%= if decision.consequence do %>
                        <p class="text-gray-500 mt-1 line-clamp-2">
                          {Map.get(decision.consequence, :brief) || Map.get(decision.consequence, :text, "")}
                        </p>
                      <% end %>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Performance Metrics -->
          <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
            <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
              Performance
            </h3>
            <div class="space-y-3">
              <div class="flex items-center justify-between">
                <span class="text-gray-400 text-sm">Current Score</span>
                <span class={score_color_class(@performance_score)}>
                  {@performance_score}%
                </span>
              </div>

              <div class="flex items-center justify-between">
                <span class="text-gray-400 text-sm">Decisions Made</span>
                <span class="text-white">{length(@decisions_made)}</span>
              </div>

              <div class="flex items-center justify-between">
                <span class="text-gray-400 text-sm">Time Elapsed</span>
                <span class="text-white">
                  {format_time(@scenario_data.duration * 60 - @time_remaining)}
                </span>
              </div>
              
    <!-- Score Breakdown -->
              <div class="pt-3 border-t border-gray-800">
                <div class="space-y-2 text-xs">
                  <div class="flex items-center justify-between">
                    <span class="text-gray-500">Speed</span>
                    <span class={score_color_class(calculate_speed_score(@decisions_made, @time_remaining, @scenario_data))}>
                      {calculate_speed_score(@decisions_made, @time_remaining, @scenario_data)}%
                    </span>
                  </div>
                  <div class="flex items-center justify-between">
                    <span class="text-gray-500">Quality</span>
                    <span class={score_color_class(@performance_score)}>{@performance_score}%</span>
                  </div>
                  <div class="flex items-center justify-between">
                    <span class="text-gray-500">Progress</span>
                    <span class="text-blue-400">
                      {if @total_steps > 0, do: round(@current_step / @total_steps * 100), else: 0}%
                    </span>
                  </div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Help & Tips -->
          <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
            <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
              Quick Tips
            </h3>
            <div class="space-y-2 text-xs text-gray-400">
              <p>• Consider the immediate safety of all parties</p>
              <p>• Gather information before acting</p>
              <p>• Communicate clearly and calmly</p>
              <p>• Document your decisions for review</p>
              <p>• Trust your training and instincts</p>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # -- Paused Simulation Component --
  defp render_paused_simulation(assigns) do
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
          <h2 class="text-2xl font-bold text-white mb-2">Simulation Paused</h2>
          <p class="text-gray-400">Take a moment to review the situation and your next move</p>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-2 gap-6 mb-6 text-left">
          <div class="bg-gray-950 rounded-lg p-4">
            <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-2">Current Status</h3>
            <div class="space-y-1 text-sm">
              <div class="flex justify-between">
                <span class="text-gray-300">Step:</span>
                <span class="text-white">{@current_step}/{@total_steps}</span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-300">Score:</span>
                <span class={score_color_class(@performance_score)}>{@performance_score}%</span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-300">Time:</span>
                <span class="text-white">{format_time(@time_remaining)}</span>
              </div>
            </div>
          </div>

          <div class="bg-gray-950 rounded-lg p-4">
            <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-2">Quick Stats</h3>
            <div class="space-y-1 text-sm">
              <div class="flex justify-between">
                <span class="text-gray-300">Decisions:</span>
                <span class="text-white">{length(@decisions_made)}</span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-300">Avg. Speed:</span>
                <span class="text-green-400">
                  {if @decisions_made != [],
                    do: "#{round((@scenario_data.duration * 60 - @time_remaining) / length(@decisions_made))}s",
                    else: "—"}
                </span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-300">Quality:</span>
                <span class={score_color_class(@performance_score)}>{quality_label(@performance_score)}</span>
              </div>
            </div>
          </div>
        </div>

        <div class="flex items-center justify-center gap-4">
          <button
            phx-click="resume_simulation"
            class="px-6 py-3 bg-green-600 hover:bg-green-700 text-white font-semibold rounded-lg transition-colors flex items-center gap-2"
          >
            <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM9.555 7.168A1 1 0 008 8v4a1 1 0 001.555.832l3-2a1 1 0 000-1.664l-3-2z"
                clip-rule="evenodd"
              />
            </svg>
            Resume Simulation
          </button>

          <button
            phx-click="restart_simulation"
            class="px-6 py-3 bg-gray-700 hover:bg-gray-600 text-gray-300 hover:text-white font-semibold rounded-lg transition-colors"
          >
            Restart Scenario
          </button>
        </div>
      </div>
    </div>
    """
  end

  # -- Simulation Results Component --
  defp render_simulation_results(assigns) do
    ~H"""
    <div class="max-w-5xl mx-auto">
      <div class="text-center mb-8">
        <%= if @performance_score >= 80 do %>
          <div class="inline-flex items-center justify-center w-20 h-20 bg-green-500/20 rounded-full mb-4">
            <svg class="w-10 h-10 text-green-400" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                clip-rule="evenodd"
              />
            </svg>
          </div>
          <h2 class="text-3xl font-bold text-green-400 mb-2">Excellent Performance</h2>
          <p class="text-gray-400">You successfully managed the crisis situation</p>
        <% end %>
        <%= if @performance_score >= 60 && @performance_score < 80 do %>
          <div class="inline-flex items-center justify-center w-20 h-20 bg-yellow-500/20 rounded-full mb-4">
            <svg class="w-10 h-10 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a.75.75 0 000 1.5v2.25a.75.75 0 001.5 0V10a.75.75 0 00-.75-.75H9z"
                clip-rule="evenodd"
              />
            </svg>
          </div>
          <h2 class="text-3xl font-bold text-yellow-400 mb-2">Good Performance</h2>
          <p class="text-gray-400">Room for improvement, but solid crisis management</p>
        <% else %>
          <div class="inline-flex items-center justify-center w-20 h-20 bg-red-500/20 rounded-full mb-4">
            <svg class="w-10 h-10 text-red-400" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                clip-rule="evenodd"
              />
            </svg>
          </div>
          <h2 class="text-3xl font-bold text-red-400 mb-2">Needs Improvement</h2>
          <p class="text-gray-400">Consider reviewing crisis management techniques</p>
        <% end %>
      </div>
      
    <!-- Performance Metrics -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6 mb-8">
        <div class="bg-gray-900 rounded-lg border border-gray-800 p-6 text-center">
          <div class="text-4xl font-bold text-white mb-2">{@performance_score}%</div>
          <div class="text-gray-400 text-sm">Overall Score</div>
          <div class="mt-3 w-full bg-gray-800 rounded-full h-2">
            <div
              class={score_bar_class(@performance_score)}
              style={"width: #{@performance_score}%"}
            >
            </div>
          </div>
        </div>

        <div class="bg-gray-900 rounded-lg border border-gray-800 p-6 text-center">
          <div class="text-4xl font-bold text-blue-400 mb-2">{length(@decisions_made)}</div>
          <div class="text-gray-400 text-sm">Decisions Made</div>
          <div class="text-xs text-gray-500 mt-1">
            Avg: {if @decisions_made != [],
              do: round((@scenario_data.duration * 60 - @time_remaining) / length(@decisions_made)),
              else: 0}s per decision
          </div>
        </div>

        <div class="bg-gray-900 rounded-lg border border-gray-800 p-6 text-center">
          <div class="text-4xl font-bold text-green-400 mb-2">
            {format_time(@scenario_data.duration * 60 - @time_remaining)}
          </div>
          <div class="text-gray-400 text-sm">Time Elapsed</div>
          <div class="text-xs text-gray-500 mt-1">
            of {format_time(@scenario_data.duration * 60)} total
          </div>
        </div>
      </div>
      
    <!-- Detailed Breakdown -->
      <div class="bg-gray-900 rounded-lg border border-gray-800 p-6 mb-6">
        <h3 class="text-xl font-semibold text-white mb-4">Performance Breakdown</h3>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <div>
            <% speed_score = calculate_speed_score(@decisions_made, @time_remaining, @scenario_data) %>
            <div class="flex items-center justify-between mb-2">
              <span class="text-gray-400">Decision Speed</span>
              <span class={score_color_class(speed_score)}>{speed_score}%</span>
            </div>
            <div class="w-full bg-gray-800 rounded-full h-2 mb-2">
              <div class={score_bar_class(speed_score)} style={"width: #{speed_score}%"}></div>
            </div>
            <p class="text-xs text-gray-500">{speed_label(speed_score)}</p>
          </div>

          <div>
            <div class="flex items-center justify-between mb-2">
              <span class="text-gray-400">Choice Quality</span>
              <span class="text-blue-400 font-semibold">{@performance_score}%</span>
            </div>
            <div class="w-full bg-gray-800 rounded-full h-2 mb-2">
              <div class={score_bar_class(@performance_score)} style={"width: #{@performance_score}%"}></div>
            </div>
            <p class="text-xs text-gray-500">Effectiveness of decisions made</p>
          </div>

          <div>
            <div class="flex items-center justify-between mb-2">
              <span class="text-gray-400">Final Outcome</span>
              <span class={outcome_color_class(@simulation_result)}>
                {format_outcome(@simulation_result)}
              </span>
            </div>
            <div class="w-full bg-gray-800 rounded-full h-2 mb-2">
              <div class={outcome_bar_class(@simulation_result)} style={"width: #{outcome_percentage(@simulation_result)}%"}>
              </div>
            </div>
            <p class="text-xs text-gray-500">Crisis resolution success</p>
          </div>
        </div>
      </div>
      
    <!-- Decision Timeline -->
      <%= if @decisions_made != [] do %>
        <div class="bg-gray-900 rounded-lg border border-gray-800 p-6 mb-6">
          <h3 class="text-xl font-semibold text-white mb-4">Decision Timeline</h3>

          <div class="space-y-4">
            <%= for {decision, idx} <- Enum.with_index(Enum.reverse(@decisions_made)) do %>
              <div class="flex items-start gap-4 p-3 bg-gray-950 rounded-lg">
                <div class="flex-shrink-0 w-8 h-8 bg-blue-600 text-white text-sm font-bold rounded-full flex items-center justify-center">
                  {decision.step}
                </div>
                <div class="flex-1 min-w-0">
                  <div class="flex items-center justify-between mb-1">
                    <span class="text-sm text-gray-400">
                      Step {decision.step} - Decision {decision.option_id}
                    </span>
                    <span class="text-xs text-gray-500">
                      {format_datetime(decision.timestamp)}
                    </span>
                  </div>
                  <%= if decision.consequence do %>
                    <p class="text-gray-300 text-sm">
                      {Map.get(decision.consequence, :description) || Map.get(decision.consequence, :text, "")}
                    </p>
                    <div class="mt-1 flex items-center gap-2">
                      <.consequence_badge impact={Map.get(decision.consequence, :impact, :neutral)} />
                      <% delta = Map.get(decision.consequence, :score_delta) || Map.get(decision.consequence, :score_impact) %>
                      <%= if delta do %>
                        <span class={score_delta_class(delta)}>
                          {score_delta_text(delta)}
                        </span>
                      <% end %>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Action Buttons -->
      <div class="flex items-center justify-center gap-4">
        <button
          phx-click="restart_simulation"
          class="px-6 py-3 bg-blue-600 hover:bg-blue-700 text-white font-semibold rounded-lg transition-colors flex items-center gap-2"
        >
          <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
            />
          </svg>
          Try Another Scenario
        </button>

        <button
          phx-click="view_replay"
          class="px-6 py-3 bg-gray-700 hover:bg-gray-600 text-gray-300 hover:text-white font-semibold rounded-lg transition-colors flex items-center gap-2"
        >
          <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M14.828 14.828a4 4 0 01-5.656 0M9 10h1.5a2.5 2.5 0 100-5H9v5zm0 0v3a2 2 0 002 2h1a2 2 0 002-2v-3M9 10h3"
            />
          </svg>
          View Replay
        </button>

        <%= if @simulation_result && @simulation_result.shareable do %>
          <button class="px-6 py-3 bg-green-700 hover:bg-green-600 text-white font-semibold rounded-lg transition-colors flex items-center gap-2">
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M8.684 13.342C8.886 12.938 9 12.482 9 12c0-.482-.114-.938-.316-1.342m0 2.684a3 3 0 110-2.684m0 2.684l6.632 3.316m-6.632-6l6.632-3.316m0 0a3 3 0 105.367-2.684 3 3 0 00-5.367 2.684zm0 9.316a3 3 0 105.367 2.684 3 3 0 00-5.367-2.684z"
              />
            </svg>
            Share Results
          </button>
        <% end %>
      </div>
    </div>
    """
  end

  # -- Replay Modal Component --
  defp render_replay_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 bg-black/75 flex items-center justify-center z-50 p-4">
      <div class="bg-gray-900 rounded-xl border border-gray-800 max-w-4xl w-full max-h-[90vh] overflow-hidden">
        <!-- Modal Header -->
        <div class="flex items-center justify-between p-6 border-b border-gray-800">
          <h2 class="text-xl font-bold text-white flex items-center gap-2">
            <svg class="w-6 h-6 text-blue-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M14.828 14.828a4 4 0 01-5.656 0M9 10h1.5a2.5 2.5 0 100-5H9v5zm0 0v3a2 2 0 002 2h1a2 2 0 002-2v-3M9 10h3"
              />
            </svg>
            Simulation Replay
          </h2>
          <button
            phx-click="close_replay"
            class="text-gray-400 hover:text-white transition-colors"
          >
            <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
            </svg>
          </button>
        </div>
        
    <!-- Modal Content -->
        <div class="p-6 overflow-y-auto max-h-[calc(90vh-120px)]">
          <div class="mb-6">
            <h3 class="text-lg font-semibold text-white mb-2">Scenario: {@scenario_data.name}</h3>
            <div class="flex items-center gap-4 text-sm text-gray-400">
              <span>Final Score: <span class={score_color_class(@performance_score)}>{@performance_score}%</span></span>
              <span>Duration: {format_time(@scenario_data.duration * 60 - @time_remaining)}</span>
              <span>Decisions: {length(@decisions_made)}</span>
            </div>
          </div>
          
    <!-- Replay Timeline -->
          <div class="space-y-4">
            <%= for {decision, idx} <- Enum.with_index(Enum.reverse(@decisions_made)) do %>
              <div class="bg-gray-950 rounded-lg p-4">
                <div class="flex items-center gap-4 mb-3">
                  <div class="w-10 h-10 bg-blue-600 text-white font-bold rounded-full flex items-center justify-center">
                    {decision.step}
                  </div>
                  <div class="flex-1">
                    <div class="flex items-center justify-between">
                      <span class="font-medium text-white">Step {decision.step}</span>
                      <span class="text-xs text-gray-500">
                        {format_datetime(decision.timestamp)}
                      </span>
                    </div>
                    <span class="text-sm text-gray-400">Decision {decision.option_id}</span>
                  </div>
                </div>

                <%= if decision.consequence do %>
                  <div class="ml-14">
                    <p class="text-gray-300 mb-2">{decision.consequence.description}</p>
                    <div class="flex items-center gap-2">
                      <.consequence_badge impact={decision.consequence.impact} />
                      <%= if decision.consequence.score_delta do %>
                        <span class={score_delta_class(decision.consequence.score_delta)}>
                          {score_delta_text(decision.consequence.score_delta)}
                        </span>
                      <% end %>
                    </div>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
          
    <!-- Replay Controls -->
          <div class="mt-6 p-4 bg-gray-950 rounded-lg">
            <div class="flex items-center justify-between">
              <div class="text-sm text-gray-400">
                Replay complete - {length(@decisions_made)} decisions reviewed
              </div>
              <div class="flex items-center gap-2">
                <button
                  phx-click="export_replay"
                  class="px-3 py-1 bg-gray-700 text-gray-300 text-sm rounded hover:bg-gray-600 transition-colors"
                >
                  Export JSON
                </button>
                <button
                  phx-click="export_replay_text"
                  class="px-3 py-1 bg-blue-600 text-white text-sm rounded hover:bg-blue-700 transition-colors"
                >
                  Export Text
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # -- Helper Functions --

  # Maps a DB template category to a Heroicon name for display
  @spec template_icon(String.t(), String.t()) :: String.t()
  defp template_icon(category, _scenario_type) do
    case category do
      "negotiation" -> "chat-bubble-left-right"
      "emergency" -> "exclamation-triangle"
      "law_enforcement" -> "shield-check"
      "psychological" -> "heart"
      "training" -> "academic-cap"
      _ -> "puzzle-piece"
    end
  end

  # Maps a DB template category to a TailwindCSS color token
  @spec template_color(String.t()) :: String.t()
  defp template_color(category) do
    case category do
      "negotiation" -> "blue"
      "emergency" -> "red"
      "law_enforcement" -> "indigo"
      "psychological" -> "purple"
      "training" -> "green"
      _ -> "gray"
    end
  end

  defp complete_simulation(socket, simulation) do
    %{user_id: user_id, decisions_made: decisions, performance_score: score} = socket.assigns
    scenario_type = socket.assigns.selected_scenario

    # Record final results
    result = %{
      scenario_type: scenario_type,
      final_score: score,
      decisions_count: length(decisions),
      outcome: Map.get(simulation, :outcome, if(score >= 70, do: :success, else: :partial)),
      shareable: score >= 70
    }

    # Update ETS progress tracker
    ProgressTracker.record_completion(user_id, scenario_type, score)

    # Persist results to DB asynchronously
    Task.start(fn ->
      Crisis.update_progress(user_id, to_string(scenario_type), score)
    end)

    # Check for new badges
    newly_earned = BadgeSystem.check_achievements(user_id, scenario_type, score, decisions)

    socket
    |> assign(:simulation_state, :completed)
    |> assign(:simulation_result, result)
    |> assign(:timer_active, false)
    |> assign(:newly_earned_badges, newly_earned)
  end

  defp timeout_simulation(socket) do
    # Handle timeout scenario
    result = %{
      scenario_type: socket.assigns.selected_scenario,
      # Penalty for timeout
      final_score: max(0, socket.assigns.performance_score - 20),
      decisions_count: length(socket.assigns.decisions_made),
      outcome: :timeout,
      shareable: false
    }

    socket
    |> assign(:simulation_state, :completed)
    |> assign(:simulation_result, result)
    |> assign(:timer_active, false)
    |> assign(:performance_score, max(0, socket.assigns.performance_score - 20))
    |> put_flash(:warning, "Time expired! Crisis escalated due to delayed response.")
  end

  defp calculate_score_delta(consequence) do
    case consequence.impact do
      :positive -> 5
      :neutral -> 0
      :negative -> -10
      :critical -> -20
      _ -> 0
    end
  end

  defp get_user_id(socket) do
    case Map.get(socket.assigns, :current_user) do
      nil -> "anonymous-#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
      user -> user |> Map.get(:id, "unknown") |> to_string()
    end
  end

  defp get_best_score(progress, scenario_type) do
    progress
    |> Map.get(:scenario_scores, %{})
    |> Map.get(scenario_type, 0)
  end

  defp get_attempt_count(progress, scenario_type) do
    progress
    |> Map.get(:scenario_attempts, %{})
    |> Map.get(scenario_type, 0)
  end

  defp calculate_average_score(progress) do
    scores = progress |> Map.get(:scenario_scores, %{}) |> Map.values()

    if scores == [] do
      0
    else
      round(Enum.sum(scores) / length(scores))
    end
  end

  # -- Rendering Helper Components --

  defp scenario_icon(assigns) do
    %{color: color} = assigns
    size = assigns[:size] || "normal"

    icon_class =
      case size do
        "small" -> "w-5 h-5"
        "large" -> "w-10 h-10"
        _ -> "w-6 h-6"
      end

    color_class = "text-#{color}-500"

    assigns = assign(assigns, :computed_icon_class, icon_class)
    assigns = assign(assigns, :computed_color_class, color_class)

    ~H"""
    <svg class={[@computed_icon_class, @computed_color_class]} fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <%= case @icon do %>
        <% "shield-check" -> %>
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.031 9-11.622 0-1.042-.133-2.052-.382-3.016z"
          />
        <% "heart" -> %>
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M4.318 6.318a4.5 4.5 0 000 6.364L12 20.364l7.682-7.682a4.5 4.5 0 00-6.364-6.364L12 7.636l-1.318-1.318a4.5 4.5 0 00-6.364 0z"
          />
        <% "exclamation-triangle" -> %>
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"
          />
        <% "truck" -> %>
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M13 16V6a1 1 0 00-1-1H4a1 1 0 00-1 1v10a1 1 0 001 1h1m8-1a1 1 0 01-1 1H9m4-1V8a1 1 0 011-1h2.586a1 1 0 01.707.293l2.414 2.414a1 1 0 01.293.707V16a1 1 0 01-1 1h-1m-6-1a1 1 0 001 1h1M5 17a2 2 0 104 0m-4 0a2 2 0 114 0m6 0a2 2 0 104 0m-4 0a2 2 0 114 0"
          />
        <% "exclamation-circle" -> %>
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
          />
        <% "cloud-rain" -> %>
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M5 18V6a2 2 0 012-2h10a2 2 0 012 2v12M5 18l14-7M5 18l7-3.5"
          />
        <% _ -> %>
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"
          />
      <% end %>
    </svg>
    """
  end

  defp achievement_icon(assigns) do
    ~H"""
    <svg class="w-6 h-6 text-yellow-500 mx-auto" fill="currentColor" viewBox="0 0 20 20">
      <%= case @icon do %>
        <% "badge-check" -> %>
          <path
            fill-rule="evenodd"
            d="M6.267 3.455a3.066 3.066 0 001.745-.723 3.066 3.066 0 013.976 0 3.066 3.066 0 001.745.723 3.066 3.066 0 012.812 2.812c.051.643.304 1.254.723 1.745a3.066 3.066 0 010 3.976 3.066 3.066 0 00-.723 1.745 3.066 3.066 0 01-2.812 2.812 3.066 3.066 0 00-1.745.723 3.066 3.066 0 01-3.976 0 3.066 3.066 0 00-1.745-.723 3.066 3.066 0 01-2.812-2.812 3.066 3.066 0 00-.723-1.745 3.066 3.066 0 010-3.976 3.066 3.066 0 00.723-1.745 3.066 3.066 0 012.812-2.812zm7.44 5.252a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
            clip-rule="evenodd"
          />
        <% "chat-bubble-left-right" -> %>
          <path
            fill-rule="evenodd"
            d="M2 5a2 2 0 012-2h8a2 2 0 012 2v5a2 2 0 01-2 2H5.414l-2.707 2.707A1 1 0 012 14V5zm14 7a2 2 0 002-2V5a2 2 0 00-2-2H9a2 2 0 00-2 2v1a2 2 0 002 2h5a2 2 0 012 2v1z"
            clip-rule="evenodd"
          />
        <% "heart" -> %>
          <path
            fill-rule="evenodd"
            d="M3.172 5.172a4 4 0 015.656 0L10 6.343l1.172-1.171a4 4 0 115.656 5.656L10 17.657l-6.828-6.829a4 4 0 010-5.656z"
            clip-rule="evenodd"
          />
        <% "star" -> %>
          <path d="M9.049 2.927c.3-.921 1.603-.921 1.902 0l1.07 3.292a1 1 0 00.95.69h3.462c.969 0 1.371 1.24.588 1.81l-2.8 2.034a1 1 0 00-.364 1.118l1.07 3.292c.3.921-.755 1.688-1.54 1.118l-2.8-2.034a1 1 0 00-1.175 0l-2.8 2.034c-.784.57-1.838-.197-1.539-1.118l1.07-3.292a1 1 0 00-.364-1.118L2.98 8.72c-.783-.57-.38-1.81.588-1.81h3.461a1 1 0 00.951-.69l1.07-3.292z" />
        <% "lightning-bolt" -> %>
          <path
            fill-rule="evenodd"
            d="M11.3 1.046A1 1 0 0112 2v5h4a1 1 0 01.82 1.573l-7 10A1 1 0 018 18v-5H4a1 1 0 01-.82-1.573l7-10a1 1 0 011.12-.38z"
            clip-rule="evenodd"
          />
        <% "academic-cap" -> %>
          <path d="M10.394 2.08a1 1 0 00-.788 0l-7 3a1 1 0 000 1.84L5.25 8.051a.999.999 0 01.356-.257l4-1.714a1 1 0 11.788 1.838L7.667 9.088l1.94.831a1 1 0 00.787 0l7-3a1 1 0 000-1.838l-7-3zM3.31 9.397L5 10.12v4.102a8.969 8.969 0 00-1.05-.174 1 1 0 01-.89-.89 11.115 11.115 0 01.25-3.762zM9.3 16.573A9.026 9.026 0 007 14.935v-3.957l1.818.78a3 3 0 002.364 0l5.508-2.361a11.026 11.026 0 01.25 3.762 1 1 0 01-.89.89 8.968 8.968 0 00-5.35 2.524 1 1 0 01-1.4 0zM6 18a1 1 0 001-1v-2.065a8.935 8.935 0 00-2-.712V17a1 1 0 001 1z" />
        <% _ -> %>
          <path d="M9.049 2.927c.3-.921 1.603-.921 1.902 0l1.07 3.292a1 1 0 00.95.69h3.462c.969 0 1.371 1.24.588 1.81l-2.8 2.034a1 1 0 00-.364 1.118l1.07 3.292c.3.921-.755 1.688-1.54 1.118l-2.8-2.034a1 1 0 00-1.175 0l-2.8 2.034c-.784.57-1.838-.197-1.539-1.118l1.07-3.292a1 1 0 00-.364-1.118L2.98 8.72c-.783-.57-.38-1.81.588-1.81h3.461a1 1 0 00.951-.69l1.07-3.292z" />
      <% end %>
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

  defp risk_badge(assigns) do
    ~H"""
    <span class={risk_badge_class(@level)}>
      {String.upcase(to_string(@level))} RISK
    </span>
    """
  end

  defp consequence_badge(assigns) do
    ~H"""
    <span class={consequence_badge_class(@impact)}>
      {String.capitalize(to_string(@impact))}
    </span>
    """
  end

  # -- Scenario-Specific Content --

  defp render_scenario_briefing_content(%{scenario: :hostage_negotiation} = assigns) do
    ~H"""
    <div class="prose prose-invert max-w-none">
      <h3 class="text-lg font-semibold text-white mb-3">Situation Briefing</h3>
      <div class="bg-red-500/10 border border-red-500/30 rounded-lg p-4 mb-4">
        <p class="text-red-300 text-sm mb-2">
          <strong>ACTIVE HOSTAGE SITUATION</strong>
        </p>
        <p class="text-gray-300">
          Armed suspect has barricaded themselves in a downtown bank with 6 hostages.
          Initial negotiation attempts have been unsuccessful. You are the lead crisis negotiator.
          Time is critical - the suspect appears increasingly agitated.
        </p>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4 text-sm">
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Key Factors:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• Armed suspect, motive unclear</li>
            <li>• 6 civilian hostages (2 elderly, 1 child)</li>
            <li>• Suspect shows signs of distress</li>
            <li>• Building is surrounded</li>
          </ul>
        </div>

        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Your Resources:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• SWAT team on standby</li>
            <li>• Behavioral analyst support</li>
            <li>• Direct communication line</li>
            <li>• Medical team ready</li>
          </ul>
        </div>
      </div>
    </div>
    """
  end

  defp render_scenario_briefing_content(%{scenario: :suicide_intervention} = assigns) do
    ~H"""
    <div class="prose prose-invert max-w-none">
      <h3 class="text-lg font-semibold text-white mb-3">Situation Briefing</h3>
      <div class="bg-purple-500/10 border border-purple-500/30 rounded-lg p-4 mb-4">
        <p class="text-purple-300 text-sm mb-2">
          <strong>SUICIDE INTERVENTION - IMMEDIATE DANGER</strong>
        </p>
        <p class="text-gray-300">
          Individual on building rooftop showing clear intent to jump. Police and fire
          departments on scene. You are trained crisis intervention specialist.
          Individual is responsive but highly agitated. Every word matters.
        </p>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4 text-sm">
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Assessment:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• High lethality situation</li>
            <li>• Subject appears intoxicated</li>
            <li>• History of recent loss</li>
            <li>• No prior attempts known</li>
          </ul>
        </div>

        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Your Resources:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• Trained negotiation team</li>
            <li>• Mental health professionals</li>
            <li>• Fire rescue safety nets</li>
            <li>• Family contact information</li>
          </ul>
        </div>
      </div>
    </div>
    """
  end

  defp render_scenario_briefing_content(%{scenario: :active_shooter} = assigns) do
    ~H"""
    <div class="prose prose-invert max-w-none">
      <h3 class="text-lg font-semibold text-white mb-3">Situation Briefing</h3>
      <div class="bg-red-500/10 border border-red-500/30 rounded-lg p-4 mb-4">
        <p class="text-red-300 text-sm mb-2">
          <strong>ACTIVE SHOOTER - IMMEDIATE ACTION REQUIRED</strong>
        </p>
        <p class="text-gray-300">
          Reports of an active shooter at a shopping mall. Multiple casualties reported.
          Law enforcement units are arriving on scene. You are the Incident Commander.
          Rapid coordination of response teams is critical.
        </p>
      </div>
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4 text-sm">
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Situation:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• Armed suspect, semi-automatic weapon</li>
            <li>• 200+ civilians in building</li>
            <li>• 3 confirmed casualties, unknown wounded</li>
            <li>• Suspect location: second floor food court</li>
          </ul>
        </div>
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Your Resources:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• 4 patrol units on scene</li>
            <li>• SWAT ETA 8 minutes</li>
            <li>• 2 ambulance units staged</li>
            <li>• Building blueprints available</li>
          </ul>
        </div>
      </div>
    </div>
    """
  end

  defp render_scenario_briefing_content(%{scenario: :emergency_response} = assigns) do
    ~H"""
    <div class="prose prose-invert max-w-none">
      <h3 class="text-lg font-semibold text-white mb-3">Situation Briefing</h3>
      <div class="bg-blue-500/10 border border-blue-500/30 rounded-lg p-4 mb-4">
        <p class="text-blue-300 text-sm mb-2">
          <strong>MULTI-AGENCY EMERGENCY RESPONSE COORDINATION</strong>
        </p>
        <p class="text-gray-300">
          A 6.2 magnitude earthquake has struck the metro area. Multiple building collapses,
          fires, and infrastructure damage reported. You are coordinating the multi-agency response
          from the Emergency Operations Center. Prioritization is key.
        </p>
      </div>
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4 text-sm">
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Damage Reports:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• 3 major building collapses</li>
            <li>• Gas leaks in residential areas</li>
            <li>• Hospital at 90% capacity</li>
            <li>• Bridge structural damage reported</li>
          </ul>
        </div>
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Available Resources:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• 12 fire companies</li>
            <li>• 8 ambulance units</li>
            <li>• Urban search and rescue team</li>
            <li>• National Guard on standby</li>
          </ul>
        </div>
      </div>
    </div>
    """
  end

  defp render_scenario_briefing_content(%{scenario: :chemical_incident} = assigns) do
    ~H"""
    <div class="prose prose-invert max-w-none">
      <h3 class="text-lg font-semibold text-white mb-3">Situation Briefing</h3>
      <div class="bg-yellow-500/10 border border-yellow-500/30 rounded-lg p-4 mb-4">
        <p class="text-yellow-300 text-sm mb-2">
          <strong>HAZMAT INCIDENT - CHEMICAL SPILL</strong>
        </p>
        <p class="text-gray-300">
          A tanker truck carrying chlorine gas has overturned on a highway near a populated area.
          Visible gas cloud forming. Wind direction is toward a school 500m away.
          You are the HAZMAT Incident Commander. Containment and evacuation decisions are time-critical.
        </p>
      </div>
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4 text-sm">
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Hazard Assessment:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• Chlorine gas, UN 1017</li>
            <li>• Wind: 10 km/h toward school</li>
            <li>• 500+ people in danger zone</li>
            <li>• Driver injured, exposure confirmed</li>
          </ul>
        </div>
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Your Resources:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• HAZMAT team with Level A suits</li>
            <li>• Air monitoring equipment</li>
            <li>• Evacuation buses available</li>
            <li>• Decontamination unit en route</li>
          </ul>
        </div>
      </div>
    </div>
    """
  end

  defp render_scenario_briefing_content(%{scenario: :natural_disaster} = assigns) do
    ~H"""
    <div class="prose prose-invert max-w-none">
      <h3 class="text-lg font-semibold text-white mb-3">Situation Briefing</h3>
      <div class="bg-gray-500/10 border border-gray-500/30 rounded-lg p-4 mb-4">
        <p class="text-gray-300 text-sm mb-2">
          <strong>HURRICANE RESPONSE - CATEGORY 4</strong>
        </p>
        <p class="text-gray-300">
          Category 4 hurricane making landfall in 6 hours. Mandatory evacuation zones declared.
          30% of population has not yet evacuated. Shelters reaching capacity.
          You are the Emergency Management Director coordinating pre-landfall operations.
        </p>
      </div>
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4 text-sm">
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Threat Assessment:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• Cat 4, 150 mph sustained winds</li>
            <li>• 12-15 ft storm surge expected</li>
            <li>• 50,000 people in evacuation zones</li>
            <li>• 15,000 have not evacuated</li>
          </ul>
        </div>
        <div class="bg-gray-950 rounded p-3">
          <strong class="text-gray-300">Available Resources:</strong>
          <ul class="mt-2 text-gray-400 space-y-1">
            <li>• 200 buses for evacuation</li>
            <li>• 15 shelters (80% capacity)</li>
            <li>• National Guard deployed</li>
            <li>• Coast Guard on standby</li>
          </ul>
        </div>
      </div>
    </div>
    """
  end

  defp render_scenario_briefing_content(assigns) do
    assigns =
      assign(assigns, :computed_scenario_label, String.upcase(String.replace(to_string(assigns.scenario), "_", " ")))

    ~H"""
    <div class="prose prose-invert max-w-none">
      <h3 class="text-lg font-semibold text-white mb-3">Situation Briefing</h3>
      <div class="bg-blue-500/10 border border-blue-500/30 rounded-lg p-4 mb-4">
        <p class="text-blue-300 text-sm mb-2">
          <strong>{@computed_scenario_label}</strong>
        </p>
        <p class="text-gray-300">
          You are about to enter a high-pressure crisis scenario. Read the briefing carefully,
          assess the situation, and make decisive choices. Your performance will be scored on
          speed, quality, and outcome.
        </p>
      </div>
    </div>
    """
  end

  defp render_learning_objectives(%{scenario: :hostage_negotiation} = assigns) do
    ~H"""
    <ul class="space-y-2 text-sm text-gray-300">
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-blue-500 rounded-full"></div>
        Master active listening and empathy techniques
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-blue-500 rounded-full"></div>
        Apply tactical negotiation strategies
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-blue-500 rounded-full"></div>
        Assess and manage risk escalation
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-blue-500 rounded-full"></div>
        Coordinate multi-team emergency response
      </li>
    </ul>
    """
  end

  defp render_learning_objectives(%{scenario: :suicide_intervention} = assigns) do
    ~H"""
    <ul class="space-y-2 text-sm text-gray-300">
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-purple-500 rounded-full"></div>
        Apply suicide risk assessment techniques
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-purple-500 rounded-full"></div>
        Practice therapeutic communication skills
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-purple-500 rounded-full"></div>
        Build rapport with individual in crisis
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-purple-500 rounded-full"></div>
        Manage personal emotional responses
      </li>
    </ul>
    """
  end

  defp render_learning_objectives(%{scenario: :active_shooter} = assigns) do
    ~H"""
    <ul class="space-y-2 text-sm text-gray-300">
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-red-500 rounded-full"></div>
        Execute rapid incident command protocols
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-red-500 rounded-full"></div>
        Coordinate tactical and medical response teams
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-red-500 rounded-full"></div>
        Manage civilian evacuation under threat
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-red-500 rounded-full"></div>
        Make split-second life-safety decisions
      </li>
    </ul>
    """
  end

  defp render_learning_objectives(%{scenario: :emergency_response} = assigns) do
    ~H"""
    <ul class="space-y-2 text-sm text-gray-300">
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-blue-500 rounded-full"></div>
        Coordinate multi-agency disaster response
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-blue-500 rounded-full"></div>
        Prioritize competing resource demands
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-blue-500 rounded-full"></div>
        Manage communication across agencies
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-blue-500 rounded-full"></div>
        Apply triage principles to large-scale incidents
      </li>
    </ul>
    """
  end

  defp render_learning_objectives(%{scenario: :chemical_incident} = assigns) do
    ~H"""
    <ul class="space-y-2 text-sm text-gray-300">
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-yellow-500 rounded-full"></div>
        Apply HAZMAT response protocols and zones
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-yellow-500 rounded-full"></div>
        Execute evacuation and shelter-in-place decisions
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-yellow-500 rounded-full"></div>
        Manage decontamination and medical triage
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-yellow-500 rounded-full"></div>
        Coordinate public warning and communication
      </li>
    </ul>
    """
  end

  defp render_learning_objectives(%{scenario: :natural_disaster} = assigns) do
    ~H"""
    <ul class="space-y-2 text-sm text-gray-300">
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-gray-400 rounded-full"></div>
        Plan and execute mass evacuation operations
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-gray-400 rounded-full"></div>
        Manage shelter capacity and resource allocation
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-gray-400 rounded-full"></div>
        Coordinate pre-landfall preparation timelines
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-gray-400 rounded-full"></div>
        Balance urgency with safety in rescue operations
      </li>
    </ul>
    """
  end

  defp render_learning_objectives(assigns) do
    ~H"""
    <ul class="space-y-2 text-sm text-gray-300">
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-green-500 rounded-full"></div>
        Develop rapid decision-making skills under pressure
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-green-500 rounded-full"></div>
        Practice crisis communication techniques
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-green-500 rounded-full"></div>
        Learn resource coordination and management
      </li>
      <li class="flex items-center gap-2">
        <div class="w-2 h-2 bg-green-500 rounded-full"></div>
        Apply evidence-based crisis intervention strategies
      </li>
    </ul>
    """
  end

  # -- Computed Metric Helpers --

  defp calculate_speed_score(decisions_made, time_remaining, scenario_data) do
    if decisions_made == [] do
      100
    else
      total_time = scenario_data.duration * 60
      elapsed = total_time - time_remaining
      avg_seconds_per_decision = elapsed / length(decisions_made)
      # Target: 15s per decision = 100%, 60s+ = 20%
      cond do
        avg_seconds_per_decision <= 10 -> 100
        avg_seconds_per_decision <= 20 -> 90
        avg_seconds_per_decision <= 30 -> 75
        avg_seconds_per_decision <= 45 -> 60
        avg_seconds_per_decision <= 60 -> 40
        true -> 20
      end
    end
  end

  defp quality_label(score) when score >= 90, do: "Excellent"
  defp quality_label(score) when score >= 75, do: "Good"
  defp quality_label(score) when score >= 60, do: "Fair"
  defp quality_label(score) when score >= 40, do: "Poor"
  defp quality_label(_score), do: "Critical"

  defp speed_label(score) when score >= 90, do: "Lightning fast responses"
  defp speed_label(score) when score >= 75, do: "Quick but thoughtful decisions"
  defp speed_label(score) when score >= 60, do: "Measured pace"
  defp speed_label(score) when score >= 40, do: "Slow response time"
  defp speed_label(_score), do: "Critically slow responses"

  # -- CSS Helper Functions --

  defp scenario_header_class(color) do
    "bg-gradient-to-r from-#{color}-900/20 to-#{color}-800/10 border-b border-#{color}-800/30"
  end

  defp scenario_button_class(color) do
    "w-full px-4 py-2 bg-#{color}-600 hover:bg-#{color}-700 text-white font-medium rounded-lg transition-all duration-200 flex items-center justify-center group"
  end

  defp difficulty_badge_class(difficulty) do
    case difficulty do
      :beginner -> "px-2 py-1 text-xs font-medium bg-green-500/20 text-green-300 rounded-full"
      :intermediate -> "px-2 py-1 text-xs font-medium bg-yellow-500/20 text-yellow-300 rounded-full"
      :advanced -> "px-2 py-1 text-xs font-medium bg-orange-500/20 text-orange-300 rounded-full"
      :expert -> "px-2 py-1 text-xs font-medium bg-red-500/20 text-red-300 rounded-full"
      _ -> "px-2 py-1 text-xs font-medium bg-gray-500/20 text-gray-300 rounded-full"
    end
  end

  defp risk_badge_class(level) do
    case level do
      :low -> "px-2 py-1 text-xs font-bold bg-green-500/20 text-green-300 rounded"
      :medium -> "px-2 py-1 text-xs font-bold bg-yellow-500/20 text-yellow-300 rounded"
      :high -> "px-2 py-1 text-xs font-bold bg-red-500/20 text-red-300 rounded"
      _ -> "px-2 py-1 text-xs font-bold bg-gray-500/20 text-gray-300 rounded"
    end
  end

  defp consequence_badge_class(impact) do
    case impact do
      :positive -> "px-2 py-1 text-xs font-medium bg-green-500/20 text-green-300 rounded"
      :neutral -> "px-2 py-1 text-xs font-medium bg-gray-500/20 text-gray-300 rounded"
      :negative -> "px-2 py-1 text-xs font-medium bg-red-500/20 text-red-300 rounded"
      :critical -> "px-2 py-1 text-xs font-medium bg-red-500/30 text-red-200 rounded border border-red-500/50"
    end
  end

  defp score_color_class(score) when score >= 90, do: "text-green-400 font-bold"
  defp score_color_class(score) when score >= 70, do: "text-blue-400 font-bold"
  defp score_color_class(score) when score >= 50, do: "text-yellow-400 font-bold"
  defp score_color_class(_score), do: "text-red-400 font-bold"

  defp score_bar_class(score) when score >= 80, do: "bg-green-500 h-2 rounded-full transition-all duration-500"
  defp score_bar_class(score) when score >= 60, do: "bg-blue-500 h-2 rounded-full transition-all duration-500"
  defp score_bar_class(score) when score >= 40, do: "bg-yellow-500 h-2 rounded-full transition-all duration-500"
  defp score_bar_class(_score), do: "bg-red-500 h-2 rounded-full transition-all duration-500"

  defp timer_icon_class(time) when time <= 30, do: "w-5 h-5 text-red-500"
  defp timer_icon_class(time) when time <= 60, do: "w-5 h-5 text-yellow-500"
  defp timer_icon_class(_time), do: "w-5 h-5 text-gray-400"

  defp timer_text_class(time) when time <= 30, do: "text-red-400 font-bold"
  defp timer_text_class(time) when time <= 60, do: "text-yellow-400 font-bold"
  defp timer_text_class(_time), do: "text-gray-300"

  defp score_delta_class(delta) when delta > 0, do: "text-xs text-green-400"
  defp score_delta_class(delta) when delta < 0, do: "text-xs text-red-400"
  defp score_delta_class(_delta), do: "text-xs text-gray-400"

  defp score_delta_text(delta) when delta > 0, do: "+#{delta} pts"
  defp score_delta_text(delta) when delta < 0, do: "#{delta} pts"
  defp score_delta_text(_delta), do: "0 pts"

  defp outcome_color_class(:success), do: "text-green-400 font-semibold"
  defp outcome_color_class(:partial), do: "text-yellow-400 font-semibold"
  defp outcome_color_class(:failure), do: "text-red-400 font-semibold"
  defp outcome_color_class(:timeout), do: "text-orange-400 font-semibold"
  defp outcome_color_class(_), do: "text-gray-400"

  defp outcome_bar_class(:success), do: "bg-green-500 h-2 rounded-full"
  defp outcome_bar_class(:partial), do: "bg-yellow-500 h-2 rounded-full"
  defp outcome_bar_class(:failure), do: "bg-red-500 h-2 rounded-full"
  defp outcome_bar_class(:timeout), do: "bg-orange-500 h-2 rounded-full"
  defp outcome_bar_class(_), do: "bg-gray-500 h-2 rounded-full"

  defp outcome_percentage(:success), do: 100
  defp outcome_percentage(:partial), do: 60
  defp outcome_percentage(:failure), do: 20
  defp outcome_percentage(:timeout), do: 10
  defp outcome_percentage(_), do: 0

  defp format_outcome(:success), do: "Success"
  defp format_outcome(:partial), do: "Partial Success"
  defp format_outcome(:failure), do: "Failed"
  defp format_outcome(:timeout), do: "Timeout"
  defp format_outcome(_), do: "Unknown"

  defp format_time(seconds) when seconds >= 3600 do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    secs = rem(seconds, 60)
    "#{hours}:#{String.pad_leading(to_string(minutes), 2, "0")}:#{String.pad_leading(to_string(secs), 2, "0")}"
  end

  defp format_time(seconds) when seconds >= 60 do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}:#{String.pad_leading(to_string(secs), 2, "0")}"
  end

  defp format_time(seconds) do
    "0:#{String.pad_leading(to_string(seconds), 2, "0")}"
  end

  defp format_datetime(datetime) do
    datetime
    |> DateTime.to_time()
    |> Time.to_string()
    |> String.slice(0, 8)
  end
end
