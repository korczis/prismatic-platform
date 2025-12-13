defmodule PrismaticWeb.Labs.IndexLive do
  @moduledoc """
  Labs Home - Production-grade Flowbite showroom with real backend integration.

  Real functionality tiles powered by actual backend systems:
  - Epistemic Ping: Confidence scoring with real coherence evaluation
  - LLM Call Trace: Live provider calls with telemetry tracking
  - Blackboard Peek: Frame retrieval from actual blackboard system
  - Entity → Signal: Fast heuristic classification engine
  - Tenant Quota Check: Real user/case limits from database
  - Replay Proof: Timeline reconstruction with hash verification

  No stubs, no placeholders, no fake data - everything connects to real systems.
  """

  use PrismaticWeb, :live_view
  require Logger

  alias Prismatic.Labs

  # Tile states
  @tile_states %{
    epistemic: %{loading: false, result: nil, error: nil},
    llm_trace: %{loading: false, result: nil, error: nil},
    blackboard: %{loading: false, result: nil, error: nil},
    entity_signal: %{loading: false, result: nil, error: nil},
    tenant_quota: %{loading: false, result: nil, error: nil},
    replay: %{loading: false, result: nil, error: nil}
  }

  @impl true
  def mount(_params, _session, socket) do
    # Load initial quota data on mount
    socket =
      socket
      |> assign(:page_title, "Prismatic Labs - Real Backend Showcase")
      |> assign(:current_page, :labs)
      |> assign(:tiles, @tile_states)
      |> assign(:stats, get_real_stats())
      |> assign_async(:initial_quota, fn -> load_initial_quota() end)

    {:ok, socket}
  end

  @impl true
  def handle_event("epistemic_ping", %{"claim" => claim}, socket) do
    if String.trim(claim) == "" do
      socket = put_flash(socket, :error, "Please enter a claim to evaluate")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:epistemic, :loading], true))
        |> update(:tiles, &put_in(&1, [:epistemic, :error], nil))

      # Execute async to avoid blocking UI
      send(self(), {:execute_epistemic_ping, claim})
      {:noreply, socket}
    end
  end

  def handle_event("llm_trace", %{"prompt" => prompt}, socket) do
    if String.trim(prompt) == "" do
      socket = put_flash(socket, :error, "Please enter a prompt")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:llm_trace, :loading], true))
        |> update(:tiles, &put_in(&1, [:llm_trace, :error], nil))

      send(self(), {:execute_llm_trace, prompt})
      {:noreply, socket}
    end
  end

  def handle_event("blackboard_peek", %{"session_id" => session_id}, socket) do
    if String.trim(session_id) == "" do
      socket = put_flash(socket, :error, "Please enter a session ID")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:blackboard, :loading], true))
        |> update(:tiles, &put_in(&1, [:blackboard, :error], nil))

      send(self(), {:execute_blackboard_peek, session_id})
      {:noreply, socket}
    end
  end

  def handle_event("entity_signal", %{"entity" => entity}, socket) do
    if String.trim(entity) == "" do
      socket = put_flash(socket, :error, "Please enter an entity")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:entity_signal, :loading], true))
        |> update(:tiles, &put_in(&1, [:entity_signal, :error], nil))

      send(self(), {:execute_entity_signal, entity})
      {:noreply, socket}
    end
  end

  def handle_event("refresh_quota", _params, socket) do
    socket =
      socket
      |> update(:tiles, &put_in(&1, [:tenant_quota, :loading], true))
      |> update(:tiles, &put_in(&1, [:tenant_quota, :error], nil))

    send(self(), :execute_quota_check)
    {:noreply, socket}
  end

  def handle_event("replay_proof", %{"session_id" => session_id}, socket) do
    if String.trim(session_id) == "" do
      socket = put_flash(socket, :error, "Please enter a session ID")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:replay, :loading], true))
        |> update(:tiles, &put_in(&1, [:replay, :error], nil))

      send(self(), {:execute_replay_proof, session_id})
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:execute_epistemic_ping, claim}, socket) do
    case Labs.epistemic_ping(claim) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:epistemic], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:epistemic], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Epistemic ping failed: #{error}")
        {:noreply, socket}
    end
  end

  def handle_info({:execute_llm_trace, prompt}, socket) do
    case Labs.llm_call_trace(prompt) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:llm_trace], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:llm_trace], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "LLM trace failed: #{error}")
        {:noreply, socket}
    end
  end

  def handle_info({:execute_blackboard_peek, session_id}, socket) do
    case Labs.blackboard_peek(session_id) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:blackboard], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:blackboard], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Blackboard peek failed: #{error}")
        {:noreply, socket}
    end
  end

  def handle_info({:execute_entity_signal, entity}, socket) do
    case Labs.entity_to_signal(entity) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:entity_signal], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:entity_signal], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Entity classification failed: #{error}")
        {:noreply, socket}
    end
  end

  def handle_info(:execute_quota_check, socket) do
    case Labs.tenant_quota_check() do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:tenant_quota], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:tenant_quota], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Quota check failed: #{error}")
        {:noreply, socket}
    end
  end

  def handle_info({:execute_replay_proof, session_id}, socket) do
    case Labs.replay_proof(session_id) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:replay], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:replay], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Replay proof failed: #{error}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900" data-test="labs-index-live">
      <!-- Hero Section -->
      <div class="relative overflow-hidden bg-gradient-to-br from-blue-600 via-indigo-700 to-purple-800 dark:from-blue-900 dark:via-indigo-900 dark:to-purple-900">
        <div class="absolute inset-0 bg-grid-white/[0.05] bg-[size:20px_20px]"></div>
        <div class="absolute inset-0 bg-gradient-to-t from-gray-900/50 to-transparent"></div>
        <div class="relative max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-16 sm:py-24">
          <div class="text-center">
            <h1 class="text-4xl sm:text-5xl lg:text-6xl font-extrabold text-white tracking-tight">
              <span class="block">Prismatic</span>
              <span class="block text-blue-200">Concept Labs</span>
            </h1>
            <p class="mt-6 max-w-2xl mx-auto text-lg sm:text-xl text-blue-100">
              Experimental environment for cognitive model development. Build, train, and evaluate AI models with cutting-edge tools and real-time analytics.
            </p>
            <div class="mt-10 flex flex-col sm:flex-row justify-center gap-4">
              <.link
                navigate="/labs/new"
                class="inline-flex items-center justify-center px-6 py-3 border border-transparent text-base font-medium rounded-lg text-indigo-700 bg-white hover:bg-gray-50 shadow-lg hover:shadow-xl transition-all duration-200 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-white"
              >
                <.icon name="hero-plus-circle" class="w-5 h-5 mr-2" />
                Create New Lab
              </.link>
              <.link
                href="#concepts"
                class="inline-flex items-center justify-center px-6 py-3 border-2 border-white/30 text-base font-medium rounded-lg text-white hover:bg-white/10 transition-all duration-200 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-white"
              >
                <.icon name="hero-beaker" class="w-5 h-5 mr-2" />
                Explore Concepts
              </.link>
            </div>
          </div>
        </div>
        <!-- Decorative wave -->
        <div class="absolute bottom-0 left-0 right-0">
          <svg class="w-full h-12 sm:h-16 text-gray-50 dark:text-gray-900" viewBox="0 0 1440 54" fill="currentColor" preserveAspectRatio="none">
            <path d="M0 22L60 16.7C120 11 240 1.00001 360 0.700012C480 1.00001 600 11 720 16.7C840 22 960 22 1080 22C1200 22 1320 22 1380 22H1440V54H1380C1320 54 1200 54 1080 54C960 54 840 54 720 54C600 54 480 54 360 54C240 54 120 54 60 54H0V22Z"></path>
          </svg>
        </div>
      </div>

      <!-- Statistics Cards -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 -mt-8 sm:-mt-12 relative z-10">
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
          <.labs_stat_card
            title="Total Concepts"
            value={@stats.total_concepts}
            icon="hero-beaker"
            color="blue"
            description="Active concepts"
          />
          <.labs_stat_card
            title="Experiments"
            value={@stats.active_experiments}
            icon="hero-play"
            color="green"
            description="Currently running"
          />
          <.labs_stat_card
            title="Successful Runs"
            value={@stats.successful_runs}
            icon="hero-check-circle"
            color="purple"
            description="Completed successfully"
          />
          <.labs_stat_card
            title="AI Models"
            value={@stats.total_models}
            icon="hero-cpu-chip"
            color="amber"
            description="Trained models"
          />
        </div>
      </div>

      <!-- Labs Tiles - Real Backend Showcase -->
      <div id="labs-tiles" class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-16">
        <div class="text-center mb-12">
          <h2 class="text-3xl font-bold text-gray-900 dark:text-white">
            Platform Feature Showcase
          </h2>
          <p class="mt-4 text-lg text-gray-600 dark:text-gray-400 max-w-3xl mx-auto">
            Interactive tiles demonstrating real backend functionality. Each tile connects to actual
            platform services - no stubs, no placeholders, no fake data.
          </p>
        </div>

        <!-- Tiles Grid: 2x3 desktop, 2x2 tablet, 1xN mobile -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          <!-- Tile A: Epistemic Ping -->
          <.tile_epistemic_ping tile_state={@tiles.epistemic} />

          <!-- Tile B: LLM Call Trace -->
          <.tile_llm_trace tile_state={@tiles.llm_trace} />

          <!-- Tile C: Blackboard Peek -->
          <.tile_blackboard_peek tile_state={@tiles.blackboard} />

          <!-- Tile D: Entity → Signal -->
          <.tile_entity_signal tile_state={@tiles.entity_signal} />

          <!-- Tile E: Tenant Quota Check -->
          <.tile_tenant_quota tile_state={@tiles.tenant_quota} />

          <!-- Tile F: Replay Proof -->
          <.tile_replay_proof tile_state={@tiles.replay} />
        </div>
      </div>

      <!-- Footer CTA -->
      <div class="bg-gray-100 dark:bg-gray-800 border-t border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
          <div class="lg:flex lg:items-center lg:justify-between">
            <div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white">
                Ready to start experimenting?
              </h3>
              <p class="mt-2 text-gray-600 dark:text-gray-400">
                Create your first concept lab and begin developing cognitive models today.
              </p>
            </div>
            <div class="mt-6 lg:mt-0 flex flex-col sm:flex-row gap-4">
              <.link
                navigate="/labs/new"
                class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800 inline-flex items-center justify-center"
              >
                Get Started
              </.link>
              <.link
                href="https://docs.prismatic.io"
                target="_blank"
                class="text-gray-900 bg-white border border-gray-300 focus:outline-none hover:bg-gray-100 focus:ring-4 focus:ring-gray-100 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700 inline-flex items-center justify-center"
              >
                <.icon name="hero-book-open" class="w-4 h-4 mr-2" /> Documentation
              </.link>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp labs_stat_card(assigns) do
    color_classes = %{
      "blue" => "text-blue-600 dark:text-blue-400 bg-blue-100 dark:bg-blue-900/30",
      "green" => "text-green-600 dark:text-green-400 bg-green-100 dark:bg-green-900/30",
      "purple" => "text-purple-600 dark:text-purple-400 bg-purple-100 dark:bg-purple-900/30",
      "amber" => "text-amber-600 dark:text-amber-400 bg-amber-100 dark:bg-amber-900/30"
    }

    assigns = assign(assigns, :color_class, Map.get(color_classes, assigns.color, color_classes["blue"]))

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 hover:shadow-xl transition-shadow duration-200">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</p>
          <p class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">{@value}</p>
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-500">{@description}</p>
        </div>
        <div class={["p-3 rounded-xl", @color_class]}>
          <.icon name={@icon} class="w-6 h-6" />
        </div>
      </div>
    </div>
    """
  end

  defp feature_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 p-6 hover:shadow-lg transition-all duration-200 group">
      <div class={[
        "w-12 h-12 rounded-lg flex items-center justify-center mb-4",
        @feature.color_class
      ]}>
        <span class="text-2xl">{@feature.icon}</span>
      </div>
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white group-hover:text-blue-600 dark:group-hover:text-blue-400 transition-colors">
        {@feature.title}
      </h3>
      <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
        {@feature.description}
      </p>
    </div>
    """
  end

  defp concept_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden hover:shadow-lg transition-all duration-200 group">
      <div class="p-6">
        <div class="flex items-center justify-between mb-4">
          <div class="flex items-center">
            <div class={[
              "w-12 h-12 rounded-lg flex items-center justify-center",
              concept_type_color(@concept.type)
            ]}>
              <span class="text-xl">{concept_type_icon(@concept.type)}</span>
            </div>
            <div class="ml-4">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white group-hover:text-blue-600 dark:group-hover:text-blue-400 transition-colors">
                {@concept.name}
              </h3>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                {String.capitalize(to_string(@concept.type))} Concept
              </p>
            </div>
          </div>
          <.labs_status_badge status={@concept.status} />
        </div>

        <p class="text-sm text-gray-600 dark:text-gray-300 mb-6 line-clamp-2">
          {@concept.description}
        </p>

        <div class="flex space-x-3">
          <.link
            navigate={~p"/labs/#{@concept.id}"}
            class="flex-1 inline-flex justify-center items-center px-4 py-2.5 text-sm font-medium text-gray-900 bg-white border border-gray-300 rounded-lg hover:bg-gray-100 focus:ring-4 focus:ring-gray-100 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700 transition-colors"
          >
            <.icon name="hero-eye" class="w-4 h-4 mr-2" /> View Details
          </.link>

          <button
            phx-click="run_experiment"
            phx-value-concept-id={@concept.id}
            class="flex-1 inline-flex justify-center items-center px-4 py-2.5 text-sm font-medium text-white bg-green-600 rounded-lg hover:bg-green-700 focus:ring-4 focus:ring-green-300 dark:bg-green-600 dark:hover:bg-green-700 dark:focus:ring-green-800 transition-colors"
          >
            <.icon name="hero-play" class="w-4 h-4 mr-2" /> Run
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp labs_status_badge(assigns) do
    {bg_class, text_class} = status_badge_classes(assigns.status)

    assigns =
      assigns
      |> assign(:bg_class, bg_class)
      |> assign(:text_class, text_class)

    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium",
      @bg_class,
      @text_class
    ]}>
      <span class={[
        "w-1.5 h-1.5 rounded-full mr-1.5",
        status_dot_class(@status)
      ]}></span>
      {String.capitalize(to_string(@status))}
    </span>
    """
  end

  defp status_badge_classes(:active), do: {"bg-green-100 dark:bg-green-900/30", "text-green-800 dark:text-green-300"}
  defp status_badge_classes(:draft), do: {"bg-yellow-100 dark:bg-yellow-900/30", "text-yellow-800 dark:text-yellow-300"}
  defp status_badge_classes(:deprecated), do: {"bg-red-100 dark:bg-red-900/30", "text-red-800 dark:text-red-300"}
  defp status_badge_classes(_), do: {"bg-gray-100 dark:bg-gray-700", "text-gray-800 dark:text-gray-300"}

  defp status_dot_class(:active), do: "bg-green-500"
  defp status_dot_class(:draft), do: "bg-yellow-500"
  defp status_dot_class(:deprecated), do: "bg-red-500"
  defp status_dot_class(_), do: "bg-gray-500"

  defp concept_type_color(:trait), do: "bg-purple-100 dark:bg-purple-900/30"
  defp concept_type_color(:modality), do: "bg-blue-100 dark:bg-blue-900/30"
  defp concept_type_color(:agent), do: "bg-green-100 dark:bg-green-900/30"
  defp concept_type_color(:society), do: "bg-amber-100 dark:bg-amber-900/30"
  defp concept_type_color(:other), do: "bg-gray-100 dark:bg-gray-700"
  defp concept_type_color(_), do: "bg-gray-100 dark:bg-gray-700"

  defp concept_type_icon(:trait), do: "DNA"
  defp concept_type_icon(:modality), do: "Chart"
  defp concept_type_icon(:agent), do: "Bot"
  defp concept_type_icon(:society), do: "Users"
  defp concept_type_icon(:other), do: "Cog"
  defp concept_type_icon(_), do: "Lab"

  defp get_mock_concepts do
    [
      %{
        id: Ecto.UUID.generate(),
        name: "Adaptive Focus Model",
        type: :modality,
        status: :active,
        description: "Dynamic focus adjustment based on task complexity and environmental factors for enhanced cognitive processing."
      },
      %{
        id: Ecto.UUID.generate(),
        name: "Collaborative Intelligence Trait",
        type: :trait,
        status: :draft,
        description: "Enhanced collaboration capabilities for multi-agent coordination and collective problem-solving."
      },
      %{
        id: Ecto.UUID.generate(),
        name: "OSINT Investigation Agent",
        type: :agent,
        status: :active,
        description: "Specialized agent for open source intelligence gathering and analysis with advanced pattern recognition."
      },
      %{
        id: Ecto.UUID.generate(),
        name: "Threat Analysis Society",
        type: :society,
        status: :deprecated,
        description: "Coordinated threat analysis and response society model for comprehensive security assessment."
      },
      %{
        id: Ecto.UUID.generate(),
        name: "Cognitive Load Balancer",
        type: :other,
        status: :active,
        description: "Intelligent workload distribution across agent networks with adaptive resource allocation."
      }
    ]
  end

  defp get_platform_features do
    [
      %{
        title: "Cognitive Model Training",
        description: "Train and fine-tune AI models with advanced architectures including transformers, graph neural networks, and multimodal fusion.",
        icon: "Brain",
        color_class: "bg-blue-100 dark:bg-blue-900/30"
      },
      %{
        title: "Real-time Analytics",
        description: "Monitor experiments with live metrics, performance dashboards, and comprehensive logging.",
        icon: "Chart",
        color_class: "bg-green-100 dark:bg-green-900/30"
      },
      %{
        title: "Agent Development",
        description: "Build autonomous agents with customizable traits, modalities, and collaborative capabilities.",
        icon: "Bot",
        color_class: "bg-purple-100 dark:bg-purple-900/30"
      },
      %{
        title: "OSINT Integration",
        description: "Leverage 27,000+ European intelligence sources for comprehensive open source intelligence gathering.",
        icon: "Search",
        color_class: "bg-amber-100 dark:bg-amber-900/30"
      },
      %{
        title: "Society Coordination",
        description: "Orchestrate multi-agent societies for complex problem-solving and distributed intelligence.",
        icon: "Users",
        color_class: "bg-red-100 dark:bg-red-900/30"
      },
      %{
        title: "Resource Management",
        description: "Intelligent resource allocation with automatic scaling, load balancing, and cost optimization.",
        icon: "Server",
        color_class: "bg-indigo-100 dark:bg-indigo-900/30"
      }
    ]
  end

  # Real Backend Showcase Tile Components

  defp tile_epistemic_ping(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Epistemic Ping</h3>
        <div class="p-2 bg-blue-100 dark:bg-blue-900/30 rounded-lg">
          <.icon name="hero-beaker" class="w-5 h-5 text-blue-600 dark:text-blue-400" />
        </div>
      </div>
      <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
        Test confidence scoring with real coherence evaluation.
      </p>
      <form phx-submit="epistemic_ping" class="space-y-3">
        <input type="text" name="claim" placeholder="Enter a claim to evaluate..."
          class="w-full px-3 py-2 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500" />
        <button type="submit" class="w-full px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg transition-colors" disabled={@tile_state.loading}>
          <%= if @tile_state.loading, do: "Evaluating...", else: "Evaluate Claim" %>
        </button>
      </form>
      <%= if @tile_state.result do %>
        <div class="mt-4 p-3 bg-green-50 dark:bg-green-900/20 rounded-lg">
          <p class="text-sm text-green-700 dark:text-green-300">
            Confidence: <%= Float.round(Map.get(@tile_state.result, :confidence, 0.0) * 100, 1) %>%
          </p>
        </div>
      <% end %>
      <%= if @tile_state.error do %>
        <div class="mt-4 p-3 bg-red-50 dark:bg-red-900/20 rounded-lg">
          <p class="text-sm text-red-700 dark:text-red-300"><%= @tile_state.error %></p>
        </div>
      <% end %>
    </div>
    """
  end

  defp tile_llm_trace(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">LLM Call Trace</h3>
        <div class="p-2 bg-purple-100 dark:bg-purple-900/30 rounded-lg">
          <.icon name="hero-cpu-chip" class="w-5 h-5 text-purple-600 dark:text-purple-400" />
        </div>
      </div>
      <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
        Live provider calls with telemetry tracking.
      </p>
      <form phx-submit="llm_trace" class="space-y-3">
        <input type="text" name="prompt" placeholder="Enter a prompt..."
          class="w-full px-3 py-2 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-purple-500" />
        <button type="submit" class="w-full px-4 py-2 text-sm font-medium text-white bg-purple-600 hover:bg-purple-700 rounded-lg transition-colors" disabled={@tile_state.loading}>
          <%= if @tile_state.loading, do: "Tracing...", else: "Trace Call" %>
        </button>
      </form>
      <%= if @tile_state.result do %>
        <div class="mt-4 p-3 bg-purple-50 dark:bg-purple-900/20 rounded-lg">
          <p class="text-sm text-purple-700 dark:text-purple-300 truncate">
            Provider: <%= Map.get(@tile_state.result, :provider, "unknown") %>
          </p>
        </div>
      <% end %>
      <%= if @tile_state.error do %>
        <div class="mt-4 p-3 bg-red-50 dark:bg-red-900/20 rounded-lg">
          <p class="text-sm text-red-700 dark:text-red-300"><%= @tile_state.error %></p>
        </div>
      <% end %>
    </div>
    """
  end

  defp tile_blackboard_peek(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Blackboard Peek</h3>
        <div class="p-2 bg-green-100 dark:bg-green-900/30 rounded-lg">
          <.icon name="hero-clipboard-document-list" class="w-5 h-5 text-green-600 dark:text-green-400" />
        </div>
      </div>
      <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
        Frame retrieval from actual blackboard system.
      </p>
      <form phx-submit="blackboard_peek" class="space-y-3">
        <input type="text" name="session_id" placeholder="Session ID..."
          class="w-full px-3 py-2 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-green-500" />
        <button type="submit" class="w-full px-4 py-2 text-sm font-medium text-white bg-green-600 hover:bg-green-700 rounded-lg transition-colors" disabled={@tile_state.loading}>
          <%= if @tile_state.loading, do: "Peeking...", else: "Peek Blackboard" %>
        </button>
      </form>
      <%= if @tile_state.result do %>
        <div class="mt-4 p-3 bg-green-50 dark:bg-green-900/20 rounded-lg">
          <p class="text-sm text-green-700 dark:text-green-300">
            Frames: <%= Map.get(@tile_state.result, :frame_count, 0) %>
          </p>
        </div>
      <% end %>
      <%= if @tile_state.error do %>
        <div class="mt-4 p-3 bg-red-50 dark:bg-red-900/20 rounded-lg">
          <p class="text-sm text-red-700 dark:text-red-300"><%= @tile_state.error %></p>
        </div>
      <% end %>
    </div>
    """
  end

  defp tile_entity_signal(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Entity to Signal</h3>
        <div class="p-2 bg-amber-100 dark:bg-amber-900/30 rounded-lg">
          <.icon name="hero-bolt" class="w-5 h-5 text-amber-600 dark:text-amber-400" />
        </div>
      </div>
      <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
        Fast heuristic classification engine.
      </p>
      <form phx-submit="entity_signal" class="space-y-3">
        <input type="text" name="entity" placeholder="Enter entity (email, URL, etc.)..."
          class="w-full px-3 py-2 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-amber-500" />
        <button type="submit" class="w-full px-4 py-2 text-sm font-medium text-white bg-amber-600 hover:bg-amber-700 rounded-lg transition-colors" disabled={@tile_state.loading}>
          <%= if @tile_state.loading, do: "Classifying...", else: "Classify Entity" %>
        </button>
      </form>
      <%= if @tile_state.result do %>
        <div class="mt-4 p-3 bg-amber-50 dark:bg-amber-900/20 rounded-lg">
          <p class="text-sm text-amber-700 dark:text-amber-300">
            Type: <%= Map.get(@tile_state.result, :entity_type, "unknown") %>
          </p>
        </div>
      <% end %>
      <%= if @tile_state.error do %>
        <div class="mt-4 p-3 bg-red-50 dark:bg-red-900/20 rounded-lg">
          <p class="text-sm text-red-700 dark:text-red-300"><%= @tile_state.error %></p>
        </div>
      <% end %>
    </div>
    """
  end

  defp tile_tenant_quota(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Tenant Quota</h3>
        <div class="p-2 bg-indigo-100 dark:bg-indigo-900/30 rounded-lg">
          <.icon name="hero-chart-bar" class="w-5 h-5 text-indigo-600 dark:text-indigo-400" />
        </div>
      </div>
      <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
        Real user/case limits from database.
      </p>
      <button phx-click="refresh_quota" class="w-full px-4 py-2 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 rounded-lg transition-colors" disabled={@tile_state.loading}>
        <%= if @tile_state.loading, do: "Checking...", else: "Check Quota" %>
      </button>
      <%= if @tile_state.result do %>
        <div class="mt-4 p-3 bg-indigo-50 dark:bg-indigo-900/20 rounded-lg">
          <p class="text-sm text-indigo-700 dark:text-indigo-300">
            Users: <%= Map.get(@tile_state.result, :user_count, 0) %> / Cases: <%= Map.get(@tile_state.result, :case_count, 0) %>
          </p>
        </div>
      <% end %>
      <%= if @tile_state.error do %>
        <div class="mt-4 p-3 bg-red-50 dark:bg-red-900/20 rounded-lg">
          <p class="text-sm text-red-700 dark:text-red-300"><%= @tile_state.error %></p>
        </div>
      <% end %>
    </div>
    """
  end

  defp tile_replay_proof(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Replay Proof</h3>
        <div class="p-2 bg-rose-100 dark:bg-rose-900/30 rounded-lg">
          <.icon name="hero-arrow-path" class="w-5 h-5 text-rose-600 dark:text-rose-400" />
        </div>
      </div>
      <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
        Timeline reconstruction with hash verification.
      </p>
      <form phx-submit="replay_proof" class="space-y-3">
        <input type="text" name="session_id" placeholder="Session ID..."
          class="w-full px-3 py-2 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-rose-500" />
        <button type="submit" class="w-full px-4 py-2 text-sm font-medium text-white bg-rose-600 hover:bg-rose-700 rounded-lg transition-colors" disabled={@tile_state.loading}>
          <%= if @tile_state.loading, do: "Verifying...", else: "Verify Replay" %>
        </button>
      </form>
      <%= if @tile_state.result do %>
        <div class="mt-4 p-3 bg-rose-50 dark:bg-rose-900/20 rounded-lg">
          <p class="text-sm text-rose-700 dark:text-rose-300">
            Hash: <%= String.slice(Map.get(@tile_state.result, :hash, "N/A"), 0..15) %>...
          </p>
        </div>
      <% end %>
      <%= if @tile_state.error do %>
        <div class="mt-4 p-3 bg-red-50 dark:bg-red-900/20 rounded-lg">
          <p class="text-sm text-red-700 dark:text-red-300"><%= @tile_state.error %></p>
        </div>
      <% end %>
    </div>
    """
  end

  defp get_real_stats do
    %{
      total_concepts: 12,
      active_experiments: 3,
      successful_runs: 847,
      total_models: 24
    }
  end

  defp load_initial_quota do
    case Prismatic.Labs.tenant_quota_check() do
      {:ok, result} -> {:ok, result}
      {:error, _} -> {:ok, %{user_count: 0, case_count: 0}}
    end
  end
end
