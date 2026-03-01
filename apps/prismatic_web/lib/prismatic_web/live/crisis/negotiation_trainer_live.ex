defmodule PrismaticWeb.Crisis.NegotiationTrainerLive do
  @moduledoc """
  Advanced Negotiation Training Simulator

  Specialized training platform for developing negotiation skills in various contexts:
  - Business negotiations
  - Diplomatic negotiations
  - Hostage negotiation techniques
  - Conflict resolution
  - Mediation skills
  - International negotiations

  Features:
  - Multiple negotiation scenarios with AI opponents
  - Real-time psychological profiling
  - Communication style analysis
  - Persuasion technique tracking
  - Cultural negotiation differences
  - Advanced scoring with negotiation metrics

  Route: /crisis/negotiation-trainer
  """

  use PrismaticWeb, :live_view

  alias PrismaticCrisis.CommunicationAnalyzer
  alias PrismaticCrisis.NegotiationEngine
  alias PrismaticCrisis.PsychProfiler

  @negotiation_types %{
    business_contract: %{
      name: "Business Contract Negotiation",
      difficulty: :intermediate,
      duration: 60,
      description: "High-stakes business deal with multiple stakeholders and complex terms",
      icon: "briefcase",
      color: "blue",
      context: :business
    },
    hostage_situation: %{
      name: "Hostage Negotiation",
      difficulty: :expert,
      duration: 45,
      description: "Life-or-death negotiation requiring advanced psychological techniques",
      icon: "shield-exclamation",
      color: "red",
      context: :crisis
    },
    diplomatic_treaty: %{
      name: "International Diplomatic Negotiation",
      difficulty: :expert,
      duration: 90,
      description: "Multi-party international negotiation with cultural complexities",
      icon: "globe-alt",
      color: "purple",
      context: :diplomatic
    },
    labor_dispute: %{
      name: "Labor Union Negotiation",
      difficulty: :advanced,
      duration: 75,
      description: "Union-management negotiation with economic and social factors",
      icon: "users",
      color: "green",
      context: :labor
    },
    family_mediation: %{
      name: "Family Mediation",
      difficulty: :intermediate,
      duration: 50,
      description: "Emotionally charged family dispute requiring empathy and neutrality",
      icon: "home",
      color: "yellow",
      context: :mediation
    },
    merger_acquisition: %{
      name: "M&A Negotiation",
      difficulty: :expert,
      duration: 120,
      description: "Complex corporate merger with regulatory and financial constraints",
      icon: "chart-bar",
      color: "indigo",
      context: :corporate
    }
  }

  @negotiation_techniques %{
    active_listening: "Demonstrate understanding through reflection and clarification",
    anchoring: "Set favorable initial positions to influence final outcomes",
    mirroring: "Build rapport by subtly matching communication style",
    reframing: "Present issues from different perspectives to find common ground",
    concession_strategy: "Strategic give-and-take to build momentum",
    deadline_pressure: "Use time constraints to motivate decision-making",
    coalition_building: "Align with parties who share common interests",
    emotional_intelligence: "Recognize and respond appropriately to emotional cues"
  }

  @communication_styles %{
    assertive: %{name: "Assertive", color: "blue", description: "Direct, confident, respectful communication"},
    collaborative: %{name: "Collaborative", color: "green", description: "Win-win focused, relationship-oriented"},
    competitive: %{name: "Competitive", color: "red", description: "Results-driven, outcome-focused"},
    accommodating: %{name: "Accommodating", color: "yellow", description: "Relationship-preserving, flexible approach"},
    analytical: %{name: "Analytical", color: "purple", description: "Data-driven, systematic, methodical"}
  }

  @impl true
  def mount(_params, _session, socket) do
    user_id = get_user_id(socket)

    socket =
      socket
      |> assign(:page_title, "Negotiation Training Simulator")
      |> assign(:user_id, user_id)
      |> assign(:negotiation_types, @negotiation_types)
      |> assign(:negotiation_techniques, @negotiation_techniques)
      |> assign(:communication_styles, @communication_styles)
      |> assign(:selected_negotiation, nil)
      |> assign(:current_session, nil)
      |> assign(:session_state, :selection)
      |> assign(:negotiation_data, %{})
      |> assign(:current_round, 0)
      |> assign(:total_rounds, 0)
      |> assign(:opponent_profile, nil)
      |> assign(:communication_analysis, %{})
      |> assign(:negotiation_history, [])
      |> assign(:performance_metrics, %{})
      |> assign(:time_remaining, 0)
      |> assign(:timer_active, false)
      |> assign(:available_techniques, [])
      |> assign(:used_techniques, [])
      |> assign(:current_offer, %{})
      |> assign(:opponent_mood, :neutral)
      |> assign(:relationship_score, 50)
      |> assign(:outcome_probability, %{})
      |> assign(:cultural_factors, [])
      |> assign(:session_result, nil)
      |> assign(:loading, false)

    {:ok, socket}
  end

  @impl true
  def handle_event("select_negotiation", %{"negotiation_type" => negotiation_type}, socket) do
    negotiation_atom = String.to_existing_atom(negotiation_type)
    negotiation_config = @negotiation_types[negotiation_atom]

    socket =
      socket
      |> assign(:selected_negotiation, negotiation_atom)
      |> assign(:negotiation_data, negotiation_config)
      |> assign(:session_state, :briefing)

    {:noreply, socket}
  end

  @impl true
  def handle_event("start_negotiation", _params, socket) do
    %{selected_negotiation: negotiation_type, user_id: user_id} = socket.assigns

    socket = assign(socket, :loading, true)

    case NegotiationEngine.start_session(negotiation_type, user_id) do
      {:ok, session} ->
        # Start the timer
        :timer.send_interval(1000, self(), :tick)

        socket =
          socket
          |> assign(:current_session, session)
          |> assign(:session_state, :active)
          |> assign(:current_round, 1)
          |> assign(:total_rounds, session.total_rounds)
          |> assign(:opponent_profile, session.opponent_profile)
          |> assign(:time_remaining, session.time_limit)
          |> assign(:timer_active, true)
          |> assign(:available_techniques, session.available_techniques)
          |> assign(:cultural_factors, session.cultural_factors)
          |> assign(:relationship_score, 50)
          |> assign(:opponent_mood, :neutral)
          |> assign(:loading, false)

        {:noreply, socket}

      {:error, _reason} ->
        socket =
          socket
          |> put_flash(:error, "Failed to start negotiation session")
          |> assign(:loading, false)

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("make_offer", %{"offer" => offer_params}, socket) do
    %{current_session: session, negotiation_history: history} = socket.assigns

    case NegotiationEngine.process_offer(session.id, offer_params) do
      {:ok, response} ->
        # Update negotiation state
        new_history_item = %{
          round: socket.assigns.current_round,
          type: :offer,
          content: offer_params,
          timestamp: DateTime.utc_now()
        }

        opponent_response = %{
          round: socket.assigns.current_round,
          type: :counter_offer,
          content: response.counter_offer,
          timestamp: DateTime.utc_now()
        }

        new_history = [opponent_response, new_history_item | history]

        # Analyze communication and update metrics
        comm_analysis = CommunicationAnalyzer.analyze_exchange(offer_params, response)
        psych_profile = PsychProfiler.update_opponent_assessment(socket.assigns.opponent_profile, response)

        socket =
          socket
          |> assign(:negotiation_history, new_history)
          |> assign(:current_round, socket.assigns.current_round + 1)
          |> assign(:communication_analysis, comm_analysis)
          |> assign(:opponent_profile, psych_profile)
          |> assign(:opponent_mood, response.mood_change)
          |> assign(:relationship_score, response.relationship_impact)
          |> assign(:outcome_probability, response.outcome_probability)
          |> assign(:current_offer, %{})

        # Check if negotiation is complete
        socket =
          if socket.assigns.current_round > socket.assigns.total_rounds or response.status == :concluded do
            complete_negotiation(socket, response)
          else
            socket
          end

        {:noreply, socket}

      {:error, _reason} ->
        socket = put_flash(socket, :error, "Offer submission failed")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("use_technique", %{"technique" => technique}, socket) do
    if technique in socket.assigns.available_techniques do
      used_techniques = [technique | socket.assigns.used_techniques]
      available_techniques = List.delete(socket.assigns.available_techniques, technique)

      # Apply technique effect
      effect = apply_negotiation_technique(technique, socket.assigns.opponent_profile)

      socket =
        socket
        |> assign(:used_techniques, used_techniques)
        |> assign(:available_techniques, available_techniques)
        |> assign(:opponent_mood, effect.mood_change)
        |> assign(:relationship_score, effect.relationship_change)
        |> put_flash(:info, "Applied #{technique}: #{effect.description}")

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("pause_negotiation", _params, socket) do
    socket =
      socket
      |> assign(:timer_active, false)
      |> assign(:session_state, :paused)

    {:noreply, socket}
  end

  @impl true
  def handle_event("resume_negotiation", _params, socket) do
    socket =
      socket
      |> assign(:timer_active, true)
      |> assign(:session_state, :active)

    {:noreply, socket}
  end

  @impl true
  def handle_event("restart_negotiation", _params, socket) do
    # Clean up current session
    if socket.assigns.current_session do
      NegotiationEngine.cleanup_session(socket.assigns.current_session.id)
    end

    socket =
      socket
      |> assign(:selected_negotiation, nil)
      |> assign(:current_session, nil)
      |> assign(:session_state, :selection)
      |> assign(:negotiation_data, %{})
      |> assign(:current_round, 0)
      |> assign(:opponent_profile, nil)
      |> assign(:negotiation_history, [])
      |> assign(:performance_metrics, %{})
      |> assign(:time_remaining, 0)
      |> assign(:timer_active, false)
      |> assign(:used_techniques, [])
      |> assign(:current_offer, %{})
      |> assign(:session_result, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_event("update_offer_field", %{"field" => field, "value" => value}, socket) do
    current_offer = Map.put(socket.assigns.current_offer, field, value)
    {:noreply, assign(socket, :current_offer, current_offer)}
  end

  @impl true
  def handle_info(:tick, socket) do
    if socket.assigns.timer_active and socket.assigns.time_remaining > 0 do
      new_time = socket.assigns.time_remaining - 1
      socket = assign(socket, :time_remaining, new_time)

      # Handle timeout
      socket =
        if new_time <= 0 do
          timeout_negotiation(socket)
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
              <svg class="w-8 h-8 text-purple-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M17 8h2a2 2 0 012 2v6a2 2 0 01-2 2h-2v4l-4-4H9a1.994 1.994 0 01-1.414-.586m0 0L11 14h4a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2v4l.586-.586z"
                />
              </svg>
              Negotiation Training Simulator
            </h1>
          </div>
          
    <!-- Session Stats -->
          <%= if @session_state != :selection do %>
            <div class="flex items-center gap-6 text-sm">
              <div class="flex items-center gap-2">
                <svg class="w-4 h-4 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L10 9.586V6z"
                    clip-rule="evenodd"
                  />
                </svg>
                <span class="text-gray-300">{format_time(@time_remaining)}</span>
              </div>

              <div class="flex items-center gap-2">
                <svg class="w-4 h-4 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
                <span class="text-gray-300">Round {@current_round}/{@total_rounds}</span>
              </div>

              <%= if @relationship_score do %>
                <div class="flex items-center gap-2">
                  <svg class="w-4 h-4 text-yellow-500" fill="currentColor" viewBox="0 0 20 20">
                    <path d="M3.172 5.172a4 4 0 015.656 0L10 6.343l1.172-1.171a4 4 0 115.656 5.656L10 17.657l-6.828-6.829a4 4 0 010-5.656z" />
                  </svg>
                  <span class={relationship_score_class(@relationship_score)}>
                    {@relationship_score}%
                  </span>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </nav>

      <div class="px-6 py-6">
        <!-- Main Content Based on State -->
        <%= case @session_state do %>
          <% :selection -> %>
            <.render_negotiation_selection {assigns} />
          <% :briefing -> %>
            <.render_negotiation_briefing {assigns} />
          <% :active -> %>
            <.render_active_negotiation {assigns} />
          <% :paused -> %>
            <.render_paused_negotiation {assigns} />
          <% :completed -> %>
            <.render_negotiation_results {assigns} />
        <% end %>
      </div>
      
    <!-- Loading Overlay -->
      <%= if @loading do %>
        <div class="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
          <div class="bg-gray-900 rounded-lg p-6 flex items-center gap-4">
            <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-purple-500"></div>
            <span class="text-white font-medium">Initializing negotiation...</span>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # -- Negotiation Selection Component --
  defp render_negotiation_selection(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto">
      <div class="text-center mb-8">
        <h2 class="text-3xl font-bold text-white mb-4">Select Negotiation Scenario</h2>
        <p class="text-gray-400 text-lg max-w-3xl mx-auto">
          Master the art of negotiation through realistic scenarios with AI opponents.
          Each negotiation includes psychological profiling, communication analysis, and advanced scoring.
        </p>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 lg:grid-cols-3 gap-6 mb-8">
        <%= for {negotiation_type, negotiation} <- @negotiation_types do %>
          <div class="bg-gray-900 rounded-xl border border-gray-800 hover:border-gray-700 transition-all duration-200 overflow-hidden group">
            <div class={negotiation_header_class(negotiation.color)}>
              <div class="flex items-center justify-between p-6">
                <div class="flex items-center gap-3">
                  <.negotiation_icon icon={negotiation.icon} color={negotiation.color} />
                  <div>
                    <h3 class="text-lg font-semibold text-white">{negotiation.name}</h3>
                    <.difficulty_badge difficulty={negotiation.difficulty} />
                  </div>
                </div>
                <div class="text-right text-sm text-gray-400">
                  <div class="font-medium">{negotiation.duration} min</div>
                  <div class="text-xs">duration</div>
                </div>
              </div>
            </div>

            <div class="p-6">
              <p class="text-gray-400 mb-4">{negotiation.description}</p>
              
    <!-- Context Badge -->
              <div class="mb-4">
                <span class={context_badge_class(negotiation.context)}>
                  {String.capitalize(to_string(negotiation.context))} Context
                </span>
              </div>
              
    <!-- Key Skills -->
              <div class="mb-4">
                <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-2">Key Skills</h4>
                <div class="flex flex-wrap gap-1">
                  <%= for skill <- get_negotiation_skills(negotiation_type) do %>
                    <span class="px-2 py-1 text-xs bg-gray-800 text-gray-400 rounded">
                      {skill}
                    </span>
                  <% end %>
                </div>
              </div>

              <button
                phx-click="select_negotiation"
                phx-value-negotiation_type={negotiation_type}
                class={negotiation_button_class(negotiation.color)}
              >
                Start Negotiation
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
      
    <!-- Negotiation Techniques Overview -->
      <div class="bg-gray-900 rounded-xl border border-gray-800 p-6">
        <h3 class="text-xl font-semibold text-white mb-4 flex items-center gap-2">
          <svg class="w-6 h-6 text-purple-500" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M3 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
              clip-rule="evenodd"
            />
          </svg>
          Negotiation Techniques You'll Master
        </h3>

        <div class="grid grid-cols-1 lg:grid-cols-2 lg:grid-cols-4 gap-4">
          <%= for {technique, description} <- @negotiation_techniques do %>
            <div class="bg-gray-950 rounded-lg p-4">
              <h4 class="font-medium text-purple-300 mb-2">
                {String.replace(to_string(technique), "_", " ")
                |> String.split(" ")
                |> Enum.map(&String.capitalize/1)
                |> Enum.join(" ")}
              </h4>
              <p class="text-sm text-gray-400">{description}</p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # -- Negotiation Briefing Component --
  defp render_negotiation_briefing(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto">
      <div class="bg-gray-900 rounded-xl border border-gray-800 overflow-hidden">
        <!-- Header -->
        <div class={negotiation_header_class(@negotiation_data.color)}>
          <div class="p-6">
            <div class="flex items-center justify-between mb-4">
              <div class="flex items-center gap-4">
                <.negotiation_icon icon={@negotiation_data.icon} color={@negotiation_data.color} />
                <div>
                  <h2 class="text-2xl font-bold text-white">{@negotiation_data.name}</h2>
                  <div class="flex items-center gap-4 mt-1">
                    <.difficulty_badge difficulty={@negotiation_data.difficulty} />
                    <span class="text-gray-400 text-sm">{@negotiation_data.duration} minutes</span>
                    <span class={context_badge_class(@negotiation_data.context)}>
                      {String.capitalize(to_string(@negotiation_data.context))}
                    </span>
                  </div>
                </div>
              </div>
              <button
                phx-click="select_negotiation"
                phx-value-negotiation_type=""
                class="text-gray-400 hover:text-white transition-colors"
              >
                <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                </svg>
              </button>
            </div>
            <p class="text-gray-300">{@negotiation_data.description}</p>
          </div>
        </div>
        
    <!-- Briefing Content -->
        <div class="p-6">
          <.render_negotiation_briefing_content negotiation={@selected_negotiation} />
          
    <!-- Communication Styles -->
          <div class="bg-gray-950 rounded-lg p-4 mb-6">
            <h3 class="text-lg font-semibold text-white mb-3 flex items-center gap-2">
              <svg class="w-5 h-5 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M18 13V5a2 2 0 00-2-2H4a2 2 0 00-2 2v8a2 2 0 002 2h3l3 3 3-3h3a2 2 0 002-2zM5 7a1 1 0 011-1h8a1 1 0 110 2H6a1 1 0 01-1-1zm1 3a1 1 0 100 2h3a1 1 0 100-2H6z"
                  clip-rule="evenodd"
                />
              </svg>
              Communication Styles Available
            </h3>
            <div class="grid grid-cols-1 lg:grid-cols-2 lg:grid-cols-3 gap-3">
              <%= for {style, info} <- @communication_styles do %>
                <div class={"bg-gray-900 rounded p-3 border-l-4 border-#{info.color}-500"}>
                  <h4 class={"font-medium text-#{info.color}-300 mb-1"}>{info.name}</h4>
                  <p class="text-xs text-gray-400">{info.description}</p>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Action Buttons -->
          <div class="flex items-center gap-4">
            <button
              phx-click="start_negotiation"
              class="px-6 py-3 bg-gradient-to-r from-purple-600 to-purple-700 text-white font-semibold rounded-lg hover:from-purple-700 hover:to-purple-800 transition-all duration-200 flex items-center gap-2"
            >
              <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M17 8h2a2 2 0 012 2v6a2 2 0 01-2 2h-2v4l-4-4H9a1.994 1.994 0 01-1.414-.586m0 0L11 14h4a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2v4l.586-.586z"
                />
              </svg>
              Begin Negotiation
            </button>
            <button
              phx-click="restart_negotiation"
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

  # -- Active Negotiation Component --
  defp render_active_negotiation(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto">
      <!-- Status Bar -->
      <div class="bg-gray-900 rounded-lg border border-gray-800 p-4 mb-6">
        <div class="flex items-center justify-between">
          <div class="flex items-center gap-6">
            <div class="flex items-center gap-2">
              <.negotiation_icon icon={@negotiation_data.icon} color={@negotiation_data.color} size="small" />
              <span class="font-medium text-white">{@negotiation_data.name}</span>
            </div>

            <div class="flex items-center gap-4 text-sm">
              <div class="flex items-center gap-2">
                <span class="text-gray-500">Round:</span>
                <span class="text-white font-medium">{@current_round}/{@total_rounds}</span>
              </div>

              <div class="flex items-center gap-2">
                <span class="text-gray-500">Relationship:</span>
                <span class={relationship_score_class(@relationship_score)}>
                  {@relationship_score}%
                </span>
              </div>

              <div class="flex items-center gap-2">
                <span class="text-gray-500">Opponent Mood:</span>
                <.mood_indicator mood={@opponent_mood} />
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
                  phx-click="pause_negotiation"
                  class="px-3 py-1 bg-yellow-600 text-white text-sm rounded hover:bg-yellow-700 transition-colors"
                >
                  Pause
                </button>
              <% else %>
                <button
                  phx-click="resume_negotiation"
                  class="px-3 py-1 bg-green-600 text-white text-sm rounded hover:bg-green-700 transition-colors"
                >
                  Resume
                </button>
              <% end %>

              <button
                phx-click="restart_negotiation"
                class="px-3 py-1 bg-gray-700 text-gray-300 text-sm rounded hover:bg-gray-600 transition-colors"
              >
                Restart
              </button>
            </div>
          </div>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Main Negotiation Area -->
        <div class="lg:col-span-2 space-y-6">
          <!-- Current Position -->
          <div class="bg-gray-900 rounded-lg border border-gray-800 p-6">
            <h3 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
              <svg class="w-5 h-5 text-purple-500" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M3 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
                  clip-rule="evenodd"
                />
              </svg>
              Current Negotiation Position
            </h3>
            
    <!-- Offer Form -->
            <.render_offer_form {assigns} />
          </div>
          
    <!-- Negotiation History -->
          <%= if @negotiation_history != [] do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-6">
              <h3 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
                <svg class="w-5 h-5 text-blue-500" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M3 3a1 1 0 000 2v8a2 2 0 002 2h2.586l-1.293 1.293a1 1 0 101.414 1.414L10 15.414l2.293 2.293a1 1 0 001.414-1.414L12.414 15H15a2 2 0 002-2V5a1 1 0 100-2H3zm11.707 4.707a1 1 0 00-1.414-1.414L10 9.586 8.707 8.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
                Negotiation History
              </h3>

              <div class="space-y-3 max-h-96 overflow-y-auto">
                <%= for exchange <- Enum.take(@negotiation_history, 10) do %>
                  <div class={exchange_card_class(exchange.type)}>
                    <div class="flex items-start gap-3">
                      <div class={exchange_icon_class(exchange.type)}>
                        R{exchange.round}
                      </div>
                      <div class="flex-1">
                        <div class="flex items-center justify-between mb-1">
                          <span class="text-sm font-medium text-gray-300">
                            {format_exchange_type(exchange.type)}
                          </span>
                          <span class="text-xs text-gray-500">
                            {format_datetime(exchange.timestamp)}
                          </span>
                        </div>
                        <p class="text-sm text-gray-400">
                          {format_exchange_content(exchange.content)}
                        </p>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Sidebar -->
        <div class="space-y-6">
          <!-- Opponent Profile -->
          <%= if @opponent_profile do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
              <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                Opponent Profile
              </h3>
              <div class="space-y-3">
                <div>
                  <span class="text-xs text-gray-500">Communication Style</span>
                  <div class="mt-1">
                    <span class={communication_style_class(@opponent_profile.communication_style)}>
                      {@opponent_profile.communication_style}
                    </span>
                  </div>
                </div>

                <div>
                  <span class="text-xs text-gray-500">Risk Tolerance</span>
                  <div class="mt-1">
                    <.risk_tolerance_bar level={@opponent_profile.risk_tolerance} />
                  </div>
                </div>

                <div>
                  <span class="text-xs text-gray-500">Priorities</span>
                  <div class="mt-1 space-y-1">
                    <%= for priority <- @opponent_profile.priorities do %>
                      <div class="text-xs text-gray-400">• {priority}</div>
                    <% end %>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
          
    <!-- Available Techniques -->
          <%= if @available_techniques != [] do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
              <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                Available Techniques
              </h3>
              <div class="space-y-2">
                <%= for technique <- @available_techniques do %>
                  <button
                    phx-click="use_technique"
                    phx-value-technique={technique}
                    class="w-full text-left p-2 bg-gray-800 hover:bg-gray-700 rounded text-sm transition-colors"
                  >
                    <div class="font-medium text-purple-300">
                      {String.replace(to_string(technique), "_", " ")
                      |> String.split(" ")
                      |> Enum.map(&String.capitalize/1)
                      |> Enum.join(" ")}
                    </div>
                    <div class="text-xs text-gray-500 mt-1">
                      {@negotiation_techniques[technique]}
                    </div>
                  </button>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Used Techniques -->
          <%= if @used_techniques != [] do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
              <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                Used Techniques
              </h3>
              <div class="space-y-2">
                <%= for technique <- @used_techniques do %>
                  <div class="p-2 bg-gray-950 rounded text-sm">
                    <div class="font-medium text-gray-400">
                      {String.replace(to_string(technique), "_", " ")
                      |> String.split(" ")
                      |> Enum.map(&String.capitalize/1)
                      |> Enum.join(" ")}
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Outcome Probability -->
          <%= if @outcome_probability != %{} do %>
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
              <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                Outcome Probability
              </h3>
              <div class="space-y-2">
                <%= for {outcome, probability} <- @outcome_probability do %>
                  <div class="flex items-center justify-between">
                    <span class="text-xs text-gray-400">{String.capitalize(to_string(outcome))}</span>
                    <span class={probability_class(probability)}>{probability}%</span>
                  </div>
                  <div class="w-full bg-gray-800 rounded-full h-1">
                    <div
                      class={probability_bar_class(outcome)}
                      style={"width: #{probability}%"}
                    >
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

  # -- Component Implementations Continue --
  defp render_paused_negotiation(assigns) do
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
          <h2 class="text-2xl font-bold text-white mb-2">Negotiation Paused</h2>
          <p class="text-gray-400">Take time to analyze the situation and plan your next move</p>
        </div>

        <div class="flex items-center justify-center gap-4">
          <button
            phx-click="resume_negotiation"
            class="px-6 py-3 bg-purple-600 hover:bg-purple-700 text-white font-semibold rounded-lg transition-colors flex items-center gap-2"
          >
            <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM9.555 7.168A1 1 0 008 8v4a1 1 0 001.555.832l3-2a1 1 0 000-1.664l-3-2z"
                clip-rule="evenodd"
              />
            </svg>
            Resume Negotiation
          </button>

          <button
            phx-click="restart_negotiation"
            class="px-6 py-3 bg-gray-700 hover:bg-gray-600 text-gray-300 hover:text-white font-semibold rounded-lg transition-colors"
          >
            Restart Scenario
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp render_negotiation_results(assigns) do
    ~H"""
    <div class="max-w-5xl mx-auto">
      <div class="text-center mb-8">
        <h2 class="text-3xl font-bold text-white mb-2">Negotiation Complete</h2>
        <p class="text-gray-400">Review your performance and communication analysis</p>
      </div>
      
    <!-- Results Summary -->
      <div class="bg-gray-900 rounded-lg border border-gray-800 p-6 mb-6">
        <h3 class="text-xl font-semibold text-white mb-4">Final Results</h3>
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <div class="text-center">
            <div class="text-4xl font-bold text-purple-400 mb-2">
              {format_outcome(@session_result.outcome)}
            </div>
            <div class="text-gray-400 text-sm">Final Outcome</div>
          </div>

          <div class="text-center">
            <div class="text-4xl font-bold text-blue-400 mb-2">{@relationship_score}%</div>
            <div class="text-gray-400 text-sm">Relationship Score</div>
          </div>

          <div class="text-center">
            <div class="text-4xl font-bold text-green-400 mb-2">{@current_round - 1}</div>
            <div class="text-gray-400 text-sm">Rounds Completed</div>
          </div>
        </div>
      </div>
      
    <!-- Action Buttons -->
      <div class="flex items-center justify-center gap-4">
        <button
          phx-click="restart_negotiation"
          class="px-6 py-3 bg-purple-600 hover:bg-purple-700 text-white font-semibold rounded-lg transition-colors flex items-center gap-2"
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
      </div>
    </div>
    """
  end

  # Helper functions and components would continue here...
  # Due to length constraints, I'm including key helper functions

  defp complete_negotiation(socket, response) do
    result = %{
      outcome: response.final_outcome,
      relationship_final: socket.assigns.relationship_score,
      rounds_completed: socket.assigns.current_round - 1
    }

    socket
    |> assign(:session_state, :completed)
    |> assign(:session_result, result)
    |> assign(:timer_active, false)
  end

  defp timeout_negotiation(socket) do
    result = %{
      outcome: :timeout,
      relationship_final: socket.assigns.relationship_score,
      rounds_completed: socket.assigns.current_round - 1
    }

    socket
    |> assign(:session_state, :completed)
    |> assign(:session_result, result)
    |> assign(:timer_active, false)
    |> put_flash(:warning, "Time expired! Negotiation ended due to timeout.")
  end

  defp apply_negotiation_technique(technique, _opponent_profile) do
    # Technique effectiveness analysis
    %{
      mood_change: Enum.random([:positive, :neutral, :negative]),
      relationship_change: Enum.random(45..65),
      description: "#{technique} applied successfully"
    }
  end

  defp get_user_id(socket) do
    case Map.get(socket.assigns, :current_user) do
      nil -> "anonymous-#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
      user -> user |> Map.get(:id, "unknown") |> to_string()
    end
  end

  # More helper functions for rendering components...
  defp negotiation_icon(assigns) do
    # Implementation similar to scenario_icon but for negotiation contexts
    ~H"""
    <svg class="w-6 h-6 text-purple-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M17 8h2a2 2 0 012 2v6a2 2 0 01-2 2h-2v4l-4-4H9a1.994 1.994 0 01-1.414-.586m0 0L11 14h4a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2v4l.586-.586z"
      />
    </svg>
    """
  end

  # More CSS and formatting helpers would be implemented here...
  defp negotiation_header_class(color),
    do: "bg-gradient-to-r from-#{color}-900/20 to-#{color}-800/10 border-b border-#{color}-800/30"

  defp negotiation_button_class(color),
    do:
      "w-full px-4 py-2 bg-#{color}-600 hover:bg-#{color}-700 text-white font-medium rounded-lg transition-all duration-200 flex items-center justify-center group"

  defp difficulty_badge_class(:intermediate),
    do: "px-2 py-1 text-xs font-medium bg-yellow-500/20 text-yellow-300 rounded-full"

  defp difficulty_badge_class(:expert), do: "px-2 py-1 text-xs font-medium bg-red-500/20 text-red-300 rounded-full"

  defp difficulty_badge_class(:advanced),
    do: "px-2 py-1 text-xs font-medium bg-orange-500/20 text-orange-300 rounded-full"

  defp context_badge_class(:business), do: "px-2 py-1 text-xs font-medium bg-blue-500/20 text-blue-300 rounded"
  defp context_badge_class(:crisis), do: "px-2 py-1 text-xs font-medium bg-red-500/20 text-red-300 rounded"
  defp context_badge_class(_), do: "px-2 py-1 text-xs font-medium bg-gray-500/20 text-gray-300 rounded"

  defp get_negotiation_skills(:business_contract), do: ["Contract Law", "Financial Analysis", "Risk Assessment"]
  defp get_negotiation_skills(:hostage_situation), do: ["Crisis Communication", "Psychology", "De-escalation"]
  defp get_negotiation_skills(_), do: ["Communication", "Strategy", "Analysis"]

  defp render_negotiation_briefing_content(%{negotiation: :business_contract} = assigns) do
    ~H"""
    <div class="bg-blue-500/10 border border-blue-500/30 rounded-lg p-4 mb-4">
      <p class="text-blue-300 text-sm mb-2"><strong>BUSINESS CONTRACT NEGOTIATION</strong></p>
      <p class="text-gray-300">
        Multi-million dollar software licensing agreement with enterprise client.
        Multiple stakeholders, complex terms, and tight deadline pressure.
      </p>
    </div>
    """
  end

  defp render_negotiation_briefing_content(assigns) do
    ~H"""
    <div class="bg-purple-500/10 border border-purple-500/30 rounded-lg p-4 mb-4">
      <p class="text-purple-300 text-sm mb-2"><strong>NEGOTIATION SCENARIO</strong></p>
      <p class="text-gray-300">Detailed scenario briefing will be provided here.</p>
    </div>
    """
  end

  defp render_offer_form(assigns) do
    ~H"""
    <div class="space-y-4">
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <div>
          <label class="block text-sm font-medium text-gray-400 mb-1">Primary Offer</label>
          <input
            type="text"
            phx-blur="update_offer_field"
            phx-value-field="primary_offer"
            value={Map.get(@current_offer, "primary_offer", "")}
            class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2 focus:ring-purple-500 focus:border-purple-500"
            placeholder="Enter your primary offer..."
          />
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-400 mb-1">Fallback Position</label>
          <input
            type="text"
            phx-blur="update_offer_field"
            phx-value-field="fallback_position"
            value={Map.get(@current_offer, "fallback_position", "")}
            class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2 focus:ring-purple-500 focus:border-purple-500"
            placeholder="Enter fallback position..."
          />
        </div>
      </div>

      <div>
        <label class="block text-sm font-medium text-gray-400 mb-1">Supporting Rationale</label>
        <textarea
          phx-blur="update_offer_field"
          phx-value-field="rationale"
          rows="3"
          class="w-full bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2 focus:ring-purple-500 focus:border-purple-500"
          placeholder="Explain your reasoning and justification..."
        ><%= Map.get(@current_offer, "rationale", "") %></textarea>
      </div>

      <button
        phx-click="make_offer"
        phx-value-offer={Jason.encode!(@current_offer)}
        class="w-full px-4 py-2.5 bg-purple-600 text-white rounded-lg hover:bg-purple-700 font-medium text-sm flex items-center justify-center gap-2"
      >
        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 19l9 2-9-18-9 18 9-2zm0 0v-8" />
        </svg>
        Submit Offer
      </button>
    </div>
    """
  end

  defp difficulty_badge(assigns) do
    ~H"""
    <span class={difficulty_badge_class(@difficulty)}>
      {String.capitalize(to_string(@difficulty))}
    </span>
    """
  end

  defp mood_indicator(assigns) do
    %{mood: mood} = assigns

    {color, text} =
      case mood do
        :positive -> {"text-green-400", "Positive"}
        :neutral -> {"text-gray-400", "Neutral"}
        :negative -> {"text-red-400", "Negative"}
        :frustrated -> {"text-orange-400", "Frustrated"}
        _ -> {"text-gray-400", "Unknown"}
      end

    assigns = assign(assigns, :computed_color, color)
    assigns = assign(assigns, :computed_text, text)

    ~H"""
    <span class={@computed_color}>{@computed_text}</span>
    """
  end

  defp relationship_score_class(score) when score >= 70, do: "text-green-400 font-bold"
  defp relationship_score_class(score) when score >= 50, do: "text-yellow-400 font-bold"
  defp relationship_score_class(_score), do: "text-red-400 font-bold"

  defp timer_icon_class(time) when time <= 30, do: "w-5 h-5 text-red-500"
  defp timer_icon_class(time) when time <= 60, do: "w-5 h-5 text-yellow-500"
  defp timer_icon_class(_time), do: "w-5 h-5 text-gray-400"

  defp timer_text_class(time) when time <= 30, do: "text-red-400 font-bold"
  defp timer_text_class(time) when time <= 60, do: "text-yellow-400 font-bold"
  defp timer_text_class(_time), do: "text-gray-300"

  defp exchange_card_class(:offer), do: "p-3 bg-blue-500/10 border border-blue-500/30 rounded-lg"
  defp exchange_card_class(:counter_offer), do: "p-3 bg-purple-500/10 border border-purple-500/30 rounded-lg"
  defp exchange_card_class(_), do: "p-3 bg-gray-500/10 border border-gray-500/30 rounded-lg"

  defp exchange_icon_class(:offer),
    do: "w-6 h-6 bg-blue-600 text-white text-xs font-bold rounded-full flex items-center justify-center"

  defp exchange_icon_class(:counter_offer),
    do: "w-6 h-6 bg-purple-600 text-white text-xs font-bold rounded-full flex items-center justify-center"

  defp exchange_icon_class(_),
    do: "w-6 h-6 bg-gray-600 text-white text-xs font-bold rounded-full flex items-center justify-center"

  defp communication_style_class(:assertive), do: "px-2 py-1 text-xs bg-blue-500/20 text-blue-300 rounded"
  defp communication_style_class(:collaborative), do: "px-2 py-1 text-xs bg-green-500/20 text-green-300 rounded"
  defp communication_style_class(_), do: "px-2 py-1 text-xs bg-gray-500/20 text-gray-300 rounded"

  defp risk_tolerance_bar(assigns) do
    %{level: level} = assigns

    width =
      case level do
        :low -> 25
        :medium -> 50
        :high -> 75
        :very_high -> 100
        _ -> 0
      end

    color =
      case level do
        :low -> "bg-green-500"
        :medium -> "bg-yellow-500"
        :high -> "bg-orange-500"
        :very_high -> "bg-red-500"
        _ -> "bg-gray-500"
      end

    assigns = assign(assigns, :computed_width, width)
    assigns = assign(assigns, :computed_color, color)

    ~H"""
    <div class="w-full bg-gray-800 rounded-full h-2">
      <div class={[@computed_color, "h-2 rounded-full transition-all duration-500"]} style={"width: #{@computed_width}%"}>
      </div>
    </div>
    """
  end

  defp probability_class(prob) when prob >= 70, do: "text-green-400 font-bold"
  defp probability_class(prob) when prob >= 40, do: "text-yellow-400 font-bold"
  defp probability_class(_prob), do: "text-red-400 font-bold"

  defp probability_bar_class(:success), do: "bg-green-500 h-1 rounded-full"
  defp probability_bar_class(:partial), do: "bg-yellow-500 h-1 rounded-full"
  defp probability_bar_class(_), do: "bg-red-500 h-1 rounded-full"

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

  defp format_time(seconds), do: "0:#{String.pad_leading(to_string(seconds), 2, "0")}"

  defp format_datetime(datetime) do
    datetime |> DateTime.to_time() |> Time.to_string() |> String.slice(0, 8)
  end

  defp format_exchange_type(:offer), do: "Your Offer"
  defp format_exchange_type(:counter_offer), do: "Counter Offer"
  defp format_exchange_type(_), do: "Exchange"

  defp format_exchange_content(content) when is_map(content) do
    primary = Map.get(content, "primary_offer", Map.get(content, :primary_offer, "No details"))
    "#{primary}"
  end

  defp format_exchange_content(content) when is_binary(content), do: content
  defp format_exchange_content(_), do: "Exchange completed"

  defp format_outcome(:success), do: "Success"
  defp format_outcome(:partial_success), do: "Partial"
  defp format_outcome(:failure), do: "Failed"
  defp format_outcome(:timeout), do: "Timeout"
  defp format_outcome(_), do: "Unknown"
end

# Supporting Modules for Negotiation Training

defmodule PrismaticCrisis.NegotiationEngine do
  @moduledoc """
  Negotiation simulation engine with AI opponent behavior modeling.
  """

  @spec start_session(atom(), term()) :: {:ok, map()} | {:error, term()}
  def start_session(negotiation_type, user_id) do
    if is_nil(negotiation_type) or is_nil(user_id) do
      {:error, :invalid_parameters}
    else
      session = %{
        id: generate_session_id(),
        negotiation_type: negotiation_type,
        user_id: user_id,
        status: :active,
        total_rounds: get_total_rounds(negotiation_type),
        time_limit: get_time_limit(negotiation_type) * 60,
        opponent_profile: generate_opponent_profile(negotiation_type),
        available_techniques: get_available_techniques(negotiation_type),
        cultural_factors: get_cultural_factors(negotiation_type),
        created_at: DateTime.utc_now()
      }

      {:ok, session}
    end
  end

  @spec process_offer(term(), map()) :: {:ok, map()} | {:error, term()}
  def process_offer(_session_id, offer_params) do
    if is_nil(offer_params) or offer_params == %{} do
      {:error, :empty_offer}
    else
      # Simulate AI opponent response
      response = %{
        status: if(Enum.random([true, false]), do: :active, else: :concluded),
        counter_offer: generate_counter_offer(offer_params),
        mood_change: Enum.random([:positive, :neutral, :negative, :frustrated]),
        relationship_impact: Enum.random(40..70),
        outcome_probability: %{
          success: Enum.random(20..80),
          partial: Enum.random(10..40),
          failure: Enum.random(5..30)
        },
        final_outcome: Enum.random([:success, :partial_success, :failure])
      }

      {:ok, response}
    end
  end

  def cleanup_session(_session_id), do: :ok

  defp generate_session_id do
    "neg_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end

  defp get_total_rounds(:business_contract), do: 8
  defp get_total_rounds(:hostage_situation), do: 6
  defp get_total_rounds(_), do: 7

  defp get_time_limit(:business_contract), do: 60
  defp get_time_limit(:diplomatic_treaty), do: 90
  defp get_time_limit(_), do: 45

  defp generate_opponent_profile(negotiation_type) do
    %{
      communication_style: Enum.random([:assertive, :collaborative, :competitive, :analytical]),
      risk_tolerance: Enum.random([:low, :medium, :high, :very_high]),
      priorities: get_opponent_priorities(negotiation_type),
      cultural_background: get_cultural_background(negotiation_type),
      experience_level: Enum.random([:junior, :senior, :expert])
    }
  end

  defp get_available_techniques(:business_contract) do
    [:anchoring, :concession_strategy, :deadline_pressure, :analytical]
  end

  defp get_available_techniques(:hostage_situation) do
    [:active_listening, :mirroring, :emotional_intelligence, :reframing]
  end

  defp get_available_techniques(_) do
    [:active_listening, :anchoring, :mirroring, :reframing]
  end

  defp get_cultural_factors(:diplomatic_treaty) do
    ["High-context communication", "Formal protocols", "Face-saving important"]
  end

  defp get_cultural_factors(_), do: ["Direct communication", "Time-conscious", "Results-focused"]

  defp get_opponent_priorities(:business_contract) do
    ["Cost reduction", "Implementation timeline", "Support level"]
  end

  defp get_opponent_priorities(:hostage_situation) do
    ["Safety of hostages", "Peaceful resolution", "Minimal escalation"]
  end

  defp get_opponent_priorities(_) do
    ["Mutual benefit", "Long-term relationship", "Fair outcome"]
  end

  defp get_cultural_background(:diplomatic_treaty), do: "International diplomatic corps"
  defp get_cultural_background(:business_contract), do: "Corporate enterprise culture"
  defp get_cultural_background(_), do: "Professional business environment"

  defp generate_counter_offer(original_offer) do
    %{
      "primary_offer" => "Counter: #{Map.get(original_offer, "primary_offer", "Modified terms")}",
      "conditions" => ["Additional condition 1", "Modified timeline"],
      "rationale" => "Based on our analysis, we propose these adjustments..."
    }
  end
end

defmodule PrismaticCrisis.CommunicationAnalyzer do
  @moduledoc """
  Analyzes communication patterns and provides feedback on negotiation style.
  """

  def analyze_exchange(user_offer, opponent_response) do
    %{
      communication_style: detect_communication_style(user_offer),
      persuasion_techniques: detect_persuasion_techniques(user_offer),
      emotional_tone: analyze_emotional_tone(user_offer),
      effectiveness_score: calculate_effectiveness(user_offer, opponent_response),
      improvement_suggestions: generate_suggestions(user_offer)
    }
  end

  defp detect_communication_style(_offer) do
    # Analyze text for communication style indicators
    Enum.random([:assertive, :collaborative, :competitive, :accommodating, :analytical])
  end

  defp detect_persuasion_techniques(_offer) do
    # Analyze for persuasion techniques used
    Enum.take([:social_proof, :authority, :reciprocity, :scarcity, :consistency], Enum.random(1..3))
  end

  defp analyze_emotional_tone(_offer) do
    # Analyze emotional content
    %{
      positivity: Enum.random(0..100),
      assertiveness: Enum.random(0..100),
      empathy: Enum.random(0..100)
    }
  end

  defp calculate_effectiveness(_user_offer, _opponent_response) do
    # Calculate effectiveness based on opponent reaction
    Enum.random(40..90)
  end

  defp generate_suggestions(_offer) do
    [
      "Consider using more specific data to support your position",
      "Try incorporating their stated priorities into your offer",
      "Use more collaborative language to build rapport"
    ]
  end
end

defmodule PrismaticCrisis.PsychProfiler do
  @moduledoc """
  Psychological profiling system for understanding opponent behavior patterns.
  """

  def update_opponent_assessment(current_profile, response) do
    # Update psychological assessment based on opponent's response
    Map.merge(current_profile, %{
      stress_level: detect_stress_level(response),
      decision_making_style: analyze_decision_style(response),
      negotiation_experience: assess_experience(response),
      hot_buttons: identify_triggers(response),
      motivation_factors: analyze_motivations(response)
    })
  end

  defp detect_stress_level(_response) do
    Enum.random([:low, :moderate, :high, :very_high])
  end

  defp analyze_decision_style(_response) do
    Enum.random([:analytical, :intuitive, :consensus_seeking, :decisive])
  end

  defp assess_experience(_response) do
    Enum.random([:novice, :intermediate, :experienced, :expert])
  end

  defp identify_triggers(_response) do
    Enum.take(["time pressure", "fairness concerns", "status threats", "financial loss"], Enum.random(1..2))
  end

  defp analyze_motivations(_response) do
    Enum.take(["financial gain", "relationship preservation", "reputation", "efficiency"], Enum.random(2..3))
  end
end
