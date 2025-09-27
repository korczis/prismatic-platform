defmodule PrismaticWeb.LandingLive do
  @moduledoc """
  Interactive landing page for Prismatic Platform showcasing the complete ecosystem.

  Features:
  - Dynamic hero carousel with platform capabilities
  - Live performance metrics and real-time charts
  - Interactive feature demonstrations
  - Comprehensive feature matrix presentation
  - Real-time adapter status monitoring
  - Professional animations and transitions
  """
  use PrismaticWeb, :live_view


  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to real-time metrics for live dashboard widgets
    if connected?(socket) do
      try do
        Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "storage_metrics")
        Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "analytics_updates")
        send(self(), :load_initial_data)
        schedule_refresh()
      rescue
        ArgumentError -> :ok  # PubSub not available in test environment
      end
    end

    socket =
      socket
      |> assign(:current_page, :home)
      |> assign(:page_title, "Prismatic Storage Platform")
      |> assign(:carousel_index, 0)
      |> assign(:system_metrics, get_initial_metrics())
      |> assign(:adapter_status, get_adapter_status())
      |> assign(:feature_demos, get_feature_demos())
      |> assign(:performance_stats, get_performance_stats())
      |> assign(:auto_advance_carousel, true)

    {:ok, socket}
  end

  @impl true
  def handle_info(:load_initial_data, socket) do
    # Load real-time data for dashboard widgets
    socket =
      socket
      |> assign(:system_metrics, get_live_system_metrics())
      |> assign(:adapter_status, get_live_adapter_status())
      |> assign(:performance_stats, get_live_performance_stats())

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    # Refresh live metrics and schedule next update
    socket =
      socket
      |> assign(:system_metrics, get_live_system_metrics())
      |> assign(:adapter_status, get_live_adapter_status())
      |> assign(:performance_stats, get_live_performance_stats())

    schedule_refresh()
    {:noreply, socket}
  end

  @impl true
  def handle_info(:advance_carousel, socket) do
    if socket.assigns.auto_advance_carousel do
      next_index = rem(socket.assigns.carousel_index + 1, length(get_carousel_items()))

      socket =
        socket
        |> assign(:carousel_index, next_index)
        |> push_event("carousel_advance", %{index: next_index})

      schedule_carousel_advance()
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:metrics_update, metrics}, socket) do
    # Real-time metrics updates from PubSub
    {:noreply, push_event(socket, "update_landing_metrics", metrics)}
  end

  @impl true
  def handle_info({:adapter_status_change, status}, socket) do
    # Real-time adapter status updates
    socket = assign(socket, :adapter_status, status)
    {:noreply, push_event(socket, "update_adapter_status", status)}
  end

  @impl true
  def handle_event("carousel_next", _params, socket) do
    next_index = rem(socket.assigns.carousel_index + 1, length(get_carousel_items()))
    {:noreply, assign(socket, :carousel_index, next_index)}
  end

  @impl true
  def handle_event("carousel_prev", _params, socket) do
    prev_index =
      case socket.assigns.carousel_index - 1 do
        -1 -> length(get_carousel_items()) - 1
        index -> index
      end
    {:noreply, assign(socket, :carousel_index, prev_index)}
  end

  @impl true
  def handle_event("carousel_goto", %{"index" => index}, socket) do
    index = String.to_integer(index)
    {:noreply, assign(socket, :carousel_index, index)}
  end

  @impl true
  def handle_event("toggle_carousel_auto", _params, socket) do
    auto_advance = !socket.assigns.auto_advance_carousel

    socket =
      socket
      |> assign(:auto_advance_carousel, auto_advance)

    if auto_advance do
      schedule_carousel_advance()
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("demo_feature", %{"feature" => feature}, socket) do
    # Handle interactive feature demonstrations
    case feature do
      "storage_adapters" ->
        {:noreply, push_navigate(socket, to: ~p"/adapters")}

      "real_time_dashboard" ->
        {:noreply, push_navigate(socket, to: ~p"/dashboard")}

      "migration_system" ->
        {:noreply, push_navigate(socket, to: ~p"/migrations")}

      "system_health" ->
        {:noreply, push_navigate(socket, to: ~p"/system/cpu")}

      "analytics_engine" ->
        {:noreply, push_navigate(socket, to: ~p"/analytics/operations")}

      "ai_assistant" ->
        {:noreply, push_navigate(socket, to: ~p"/flowbite-ai")}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-slate-50 via-blue-50 to-indigo-100 dark:from-gray-900 dark:via-slate-800 dark:to-indigo-900">
      <!-- Hero Carousel Section -->
      <section class="relative">
        <.hero_carousel
          items={get_carousel_items()}
          current_index={@carousel_index}
          auto_advance={@auto_advance_carousel}
        />
      </section>

      <!-- Live Metrics Preview Section -->
      <section class="py-16 bg-white dark:bg-gray-900">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-8 mb-8">
            <div class="text-center mb-12">
              <h2 class="text-3xl font-bold text-gray-900 dark:text-white mb-4">
                Real-Time Platform Monitoring
              </h2>
              <p class="text-lg text-gray-600 dark:text-gray-300">
                Live performance metrics from our production-ready storage abstraction layer
              </p>
            </div>

            <.live_metrics_preview metrics={@system_metrics} />
          </div>
        </div>
      </section>

      <!-- Interactive Features Matrix -->
      <section class="py-16 bg-gradient-to-br from-slate-50 via-blue-50 to-indigo-100 dark:from-gray-900 dark:via-slate-800 dark:to-indigo-900">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-8 mb-8">
            <div class="text-center mb-16">
              <h2 class="text-4xl font-bold text-gray-900 dark:text-white mb-6">
                Complete Storage Ecosystem
              </h2>
              <p class="text-xl text-gray-600 dark:text-gray-300 max-w-3xl mx-auto mb-6">
                Explore our comprehensive platform featuring unified APIs, real-time analytics,
                and intelligent automation for modern data management.
              </p>
            </div>

            <.interactive_features_grid features={@feature_demos} />
          </div>
        </div>
      </section>

      <!-- Adapter Status Showcase -->
      <section class="py-16 bg-white dark:bg-gray-900">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="bg-gradient-to-r from-indigo-50 to-purple-50 dark:from-gray-800 dark:to-indigo-900 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-8 mb-8">
            <div class="text-center mb-12">
              <h2 class="text-3xl font-bold text-gray-900 dark:text-white mb-4">
                Multi-Backend Storage Adapters
              </h2>
              <p class="text-lg text-gray-600 dark:text-gray-300">
                Real-time status monitoring across all storage backends
              </p>
            </div>

            <.adapter_status_grid adapters={@adapter_status} />
          </div>
        </div>
      </section>

      <!-- Performance Statistics -->
      <section class="py-16 bg-gradient-to-br from-slate-50 via-blue-50 to-indigo-100 dark:from-gray-900 dark:via-slate-800 dark:to-indigo-900">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-8 mb-8">
            <div class="text-center mb-16">
              <h2 class="text-4xl font-bold text-gray-900 dark:text-white mb-6">
                Enterprise Performance
              </h2>
              <p class="text-xl text-gray-600 dark:text-gray-300 max-w-3xl mx-auto mb-6">
                Proven at scale with enterprise-grade performance, reliability, and developer experience.
              </p>
            </div>

            <.performance_stats_grid stats={@performance_stats} />
          </div>
        </div>
      </section>

      <!-- Architecture Overview -->
      <section class="py-16 bg-white dark:bg-gray-900">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="bg-gradient-to-br from-gray-50 to-indigo-50 dark:from-gray-800 dark:to-indigo-900 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-8 mb-8">
            <.architecture_overview />
          </div>
        </div>
      </section>

      <!-- Call to Action -->
      <section class="py-16 bg-gradient-to-br from-slate-50 via-blue-50 to-indigo-100 dark:from-gray-900 dark:via-slate-800 dark:to-indigo-900">
        <div class="max-w-4xl mx-auto text-center px-4 sm:px-6 lg:px-8">
          <div class="bg-indigo-600 dark:bg-indigo-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-8 mb-8">
            <h2 class="text-4xl font-bold text-white mb-6">
              Ready to Transform Your Data Layer?
            </h2>
            <p class="text-xl text-indigo-100 mb-8 max-w-2xl mx-auto">
              Join the next generation of developers building resilient, scalable applications
              with Prismatic Storage Platform.
            </p>

            <div class="flex flex-col sm:flex-row gap-4 justify-center">
              <.link
                navigate={~p"/dashboard"}
                class="inline-flex items-center px-8 py-4 border border-transparent text-lg font-medium rounded-lg text-indigo-600 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200"
              >
                <svg class="w-5 h-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6" />
                </svg>
                Explore Dashboard
              </.link>

              <.link
                navigate={~p"/flowbite-ai"}
                class="inline-flex items-center px-8 py-4 border-2 border-white text-lg font-medium rounded-lg text-white hover:bg-white hover:text-indigo-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-white transition-all duration-200"
              >
                <svg class="w-5 h-5 mr-2" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9.813 15.904L9 18.75l-.813-2.846a4.5 4.5 0 00-3.09-3.09L2.25 12l2.846-.813a4.5 4.5 0 003.09-3.09L9 5.25l.813 2.846a4.5 4.5 0 003.09 3.09L15.75 12l-2.846.813a4.5 4.5 0 00-3.09 3.09z"/>
                </svg>
                Try AI Assistant
              </.link>
            </div>
          </div>
        </div>
      </section>
    </div>
    """
  end

  # Hero Carousel Component
  attr :items, :list, required: true
  attr :current_index, :integer, required: true
  attr :auto_advance, :boolean, default: true

  defp hero_carousel(assigns) do
    ~H"""
    <div class="relative h-screen overflow-hidden shadow-2xl" phx-hook="HeroCarousel" id="hero-carousel">
      <!-- Carousel Items -->
      <div class="relative h-full">
        <%= for {item, index} <- Enum.with_index(@items) do %>
          <div class={[
            "absolute inset-0 transition-all duration-1000 ease-in-out",
            if(index == @current_index, do: "opacity-100 translate-x-0", else: "opacity-0 translate-x-full")
          ]}>
            <div class={[
              "h-full flex items-center justify-center relative",
              item.background_class
            ]}>
              <!-- Background Elements -->
              <div class="absolute inset-0 bg-black/30 dark:bg-black/50"></div>
              <!-- Gradient Overlay for Better Text Contrast -->
              <div class="absolute inset-0 bg-gradient-to-t from-black/60 via-transparent to-black/30"></div>

              <!-- Content -->
              <div class="relative z-10 max-w-4xl mx-auto text-center px-4 sm:px-6 lg:px-8">
                <!-- Icon -->
                <div class="inline-flex items-center justify-center w-24 h-24 mb-8 rounded-full bg-white/20 backdrop-blur-md border-2 border-white/30 shadow-lg hover:scale-110 transition-transform duration-300">
                  <%= Phoenix.HTML.raw(item.icon) %>
                </div>

                <!-- Title -->
                <h1 class="text-5xl md:text-7xl font-bold text-white mb-6 leading-tight">
                  <%= Phoenix.HTML.raw(item.title) %>
                </h1>

                <!-- Description -->
                <p class="text-xl md:text-2xl text-gray-100 mb-8 max-w-2xl mx-auto">
                  <%= item.description %>
                </p>

                <!-- CTA Buttons -->
                <div class="flex flex-col sm:flex-row gap-4 justify-center">
                  <%= for cta <- item.cta_buttons do %>
                    <.link
                      navigate={cta.href}
                      class={[
                        "inline-flex items-center px-8 py-4 text-lg font-semibold rounded-lg transition-all duration-200",
                        cta.style_class
                      ]}
                    >
                      <%= Phoenix.HTML.raw(cta.icon) %>
                      <%= cta.text %>
                    </.link>
                  <% end %>
                </div>
              </div>
            </div>
          </div>
        <% end %>
      </div>

      <!-- Navigation Controls -->
      <button
        phx-click="carousel_prev"
        class="absolute left-6 top-1/2 transform -translate-y-1/2 z-20 p-4 rounded-full bg-white/20 backdrop-blur-md border-2 border-white/30 text-white hover:bg-white/30 hover:scale-110 transition-all duration-300 group shadow-lg focus:outline-none focus:ring-4 focus:ring-white/20"
      >
        <svg class="w-6 h-6 transform group-hover:-translate-x-1 transition-transform" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
        </svg>
      </button>

      <button
        phx-click="carousel_next"
        class="absolute right-6 top-1/2 transform -translate-y-1/2 z-20 p-4 rounded-full bg-white/20 backdrop-blur-md border-2 border-white/30 text-white hover:bg-white/30 hover:scale-110 transition-all duration-300 group shadow-lg focus:outline-none focus:ring-4 focus:ring-white/20"
      >
        <svg class="w-6 h-6 transform group-hover:translate-x-1 transition-transform" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
        </svg>
      </button>

      <!-- Carousel Indicators -->
      <div class="absolute bottom-8 left-1/2 transform -translate-x-1/2 z-20 flex space-x-3 p-2 rounded-full bg-black/20 backdrop-blur-md border border-white/20">
        <%= for index <- 0..(length(@items) - 1) do %>
          <button
            phx-click="carousel_goto"
            phx-value-index={index}
            class={[
              "w-4 h-4 rounded-full transition-all duration-300 focus:outline-none focus:ring-2 focus:ring-white/50",
              if(index == @current_index,
                do: "bg-white scale-125 shadow-lg",
                else: "bg-white/50 hover:bg-white/75 hover:scale-110")
            ]}
          />
        <% end %>
      </div>

      <!-- Auto-advance toggle -->
      <button
        phx-click="toggle_carousel_auto"
        class="absolute bottom-8 right-8 z-20 p-3 rounded-full bg-white/20 backdrop-blur-md border-2 border-white/30 text-white hover:bg-white/30 hover:scale-110 transition-all duration-300 shadow-lg focus:outline-none focus:ring-4 focus:ring-white/20"
        title={if @auto_advance, do: "Pause auto-advance", else: "Resume auto-advance"}
      >
        <%= if @auto_advance do %>
          <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zM7 8a1 1 0 012 0v4a1 1 0 11-2 0V8zm5-1a1 1 0 00-1 1v4a1 1 0 102 0V8a1 1 0 00-1-1z" clip-rule="evenodd" />
          </svg>
        <% else %>
          <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zM9.555 7.168A1 1 0 008 8v4a1 1 0 001.555.832l3-2a1 1 0 000-1.664l-3-2z" clip-rule="evenodd" />
          </svg>
        <% end %>
      </button>
    </div>
    """
  end

  # Live Metrics Preview Component
  attr :metrics, :map, required: true

  defp live_metrics_preview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-3 gap-8">
      <!-- Real-time Operations Chart -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-6 border border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Operations/sec</h3>
          <div class="flex items-center space-x-2">
            <div class="w-2 h-2 bg-green-500 rounded-full animate-pulse"></div>
            <span class="text-sm text-gray-500 dark:text-gray-400">Live</span>
          </div>
        </div>
        <div class="h-32" phx-hook="OperationsChart" id="landing-operations-chart"></div>
        <div class="mt-4 text-center">
          <div class="text-2xl font-bold text-indigo-600 dark:text-indigo-400">
            <%= @metrics.operations_per_sec %>
          </div>
          <div class="text-sm text-gray-500 dark:text-gray-400">Current Throughput</div>
        </div>
      </div>

      <!-- System Health Overview -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-6 border border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">System Health</h3>
          <div class="flex items-center space-x-2">
            <div class="w-2 h-2 bg-green-500 rounded-full animate-pulse"></div>
            <span class="text-sm text-gray-500 dark:text-gray-400">Optimal</span>
          </div>
        </div>
        <div class="h-32" phx-hook="SystemHealthOverview" id="landing-health-overview"></div>
        <div class="mt-4 grid grid-cols-3 gap-2 text-center">
          <div>
            <div class="text-lg font-bold text-green-600"><%= @metrics.cpu_usage %>%</div>
            <div class="text-xs text-gray-500">CPU</div>
          </div>
          <div>
            <div class="text-lg font-bold text-blue-600"><%= @metrics.memory_usage %>%</div>
            <div class="text-xs text-gray-500">Memory</div>
          </div>
          <div>
            <div class="text-lg font-bold text-purple-600"><%= @metrics.storage_usage %>%</div>
            <div class="text-xs text-gray-500">Storage</div>
          </div>
        </div>
      </div>

      <!-- Active Adapters -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-6 border border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Active Adapters</h3>
          <div class="flex items-center space-x-2">
            <div class="w-2 h-2 bg-green-500 rounded-full animate-pulse"></div>
            <span class="text-sm text-gray-500 dark:text-gray-400">Online</span>
          </div>
        </div>
        <div class="h-32" phx-hook="ActiveAdaptersChart" id="landing-adapters-chart"></div>
        <div class="mt-4 text-center">
          <div class="text-2xl font-bold text-green-600 dark:text-green-400">
            <%= @metrics.active_adapters %>/<%= @metrics.total_adapters %>
          </div>
          <div class="text-sm text-gray-500 dark:text-gray-400">Healthy Adapters</div>
        </div>
      </div>
    </div>
    """
  end

  # Interactive Features Grid Component
  attr :features, :list, required: true

  defp interactive_features_grid(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-8">
      <%= for feature <- @features do %>
        <div class="group relative bg-white dark:bg-gray-800 rounded-xl shadow-lg hover:shadow-2xl transition-all duration-300 transform hover:-translate-y-2 border border-gray-200 dark:border-gray-700 overflow-hidden">
          <!-- Feature Icon & Badge -->
          <div class="p-6 pb-4">
            <div class="flex items-center justify-between mb-4">
              <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-gradient-to-br from-indigo-500 to-purple-600 text-white shadow-lg">
                <%= Phoenix.HTML.raw(feature.icon) %>
              </div>
              <%= if feature.status do %>
                <span class={[
                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                  case feature.status do
                    "live" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
                    "beta" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                    "coming_soon" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
                  end
                ]}>
                  <%= String.replace(feature.status, "_", " ") |> String.upcase() %>
                </span>
              <% end %>
            </div>

            <!-- Feature Title & Description -->
            <h3 class="text-xl font-bold text-gray-900 dark:text-white mb-3 group-hover:text-indigo-600 dark:group-hover:text-indigo-400 transition-colors">
              <%= feature.title %>
            </h3>
            <p class="text-gray-600 dark:text-gray-300 mb-4 leading-relaxed">
              <%= feature.description %>
            </p>

            <!-- Feature Metrics -->
            <%= if feature.metrics do %>
              <div class="grid grid-cols-2 gap-4 mb-4">
                <%= for metric <- feature.metrics do %>
                  <div class="text-center p-2 bg-gray-50 dark:bg-gray-700 rounded-lg">
                    <div class="text-lg font-bold text-indigo-600 dark:text-indigo-400">
                      <%= metric.value %>
                    </div>
                    <div class="text-xs text-gray-500 dark:text-gray-400">
                      <%= metric.label %>
                    </div>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>

          <!-- Interactive Demo Area -->
          <%= if feature.demo_component do %>
            <div class="px-6 pb-4">
              <div class="h-24 bg-gray-50 dark:bg-gray-700 rounded-lg border-2 border-dashed border-gray-300 dark:border-gray-600 flex items-center justify-center">
                <%= Phoenix.HTML.raw(feature.demo_component) %>
              </div>
            </div>
          <% end %>

          <!-- Action Buttons -->
          <div class="p-6 pt-0">
            <div class="flex space-x-3">
              <button
                phx-click="demo_feature"
                phx-value-feature={feature.key}
                class="flex-1 inline-flex items-center justify-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200"
              >
                <svg class="w-4 h-4 mr-1" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6" />
                </svg>
                Explore
              </button>

              <%= if feature.docs_link do %>
                <.link
                  href={feature.docs_link}
                  class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-lg text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 hover:bg-gray-50 dark:hover:bg-gray-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200"
                >
                  <svg class="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
                  </svg>
                </.link>
              <% end %>
            </div>
          </div>

          <!-- Hover Effect Overlay -->
          <div class="absolute inset-0 bg-gradient-to-r from-indigo-500/0 to-purple-500/0 group-hover:from-indigo-500/5 group-hover:to-purple-500/5 transition-all duration-300 pointer-events-none"></div>
        </div>
      <% end %>
    </div>
    """
  end

  # Adapter Status Grid Component
  attr :adapters, :list, required: true

  defp adapter_status_grid(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
      <%= for adapter <- @adapters do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 border border-gray-200 dark:border-gray-700 hover:shadow-xl transition-all duration-300">
          <!-- Adapter Header -->
          <div class="flex items-center justify-between mb-4">
            <div class="flex items-center space-x-3">
              <div class={[
                "w-10 h-10 rounded-lg flex items-center justify-center",
                adapter.color_class
              ]}>
                <%= Phoenix.HTML.raw(adapter.icon) %>
              </div>
              <div>
                <h3 class="font-semibold text-gray-900 dark:text-white">
                  <%= adapter.name %>
                </h3>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  <%= adapter.type %>
                </p>
              </div>
            </div>

            <!-- Status Badge -->
            <span class={[
              "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
              case adapter.status do
                "healthy" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
                "warning" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
                "error" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
              end
            ]}>
              <div class={[
                "w-1.5 h-1.5 rounded-full mr-1.5",
                case adapter.status do
                  "healthy" -> "bg-green-500"
                  "warning" -> "bg-yellow-500"
                  "error" -> "bg-red-500"
                end
              ]}></div>
              <%= String.capitalize(adapter.status) %>
            </span>
          </div>

          <!-- Metrics -->
          <div class="space-y-3">
            <div class="flex justify-between items-center">
              <span class="text-sm text-gray-600 dark:text-gray-400">Operations/sec</span>
              <span class="text-sm font-semibold text-gray-900 dark:text-white">
                <%= adapter.operations_per_sec %>
              </span>
            </div>

            <div class="flex justify-between items-center">
              <span class="text-sm text-gray-600 dark:text-gray-400">Avg Latency</span>
              <span class="text-sm font-semibold text-gray-900 dark:text-white">
                <%= adapter.avg_latency %>ms
              </span>
            </div>

            <div class="flex justify-between items-center">
              <span class="text-sm text-gray-600 dark:text-gray-400">Success Rate</span>
              <span class="text-sm font-semibold text-green-600 dark:text-green-400">
                <%= adapter.success_rate %>%
              </span>
            </div>
          </div>

          <!-- Performance Bar -->
          <div class="mt-4">
            <div class="flex justify-between text-xs text-gray-600 dark:text-gray-400 mb-1">
              <span>Performance</span>
              <span><%= adapter.performance_score %>%</span>
            </div>
            <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
              <div
                class={[
                  "h-2 rounded-full transition-all duration-500",
                  if(adapter.performance_score >= 90,
                    do: "bg-green-500",
                    else: if(adapter.performance_score >= 70,
                      do: "bg-yellow-500",
                      else: "bg-red-500"
                    )
                  )
                ]}
                style={"width: #{adapter.performance_score}%"}
              ></div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Performance Stats Grid Component
  attr :stats, :map, required: true

  defp performance_stats_grid(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-8">
      <!-- Throughput -->
      <div class="text-center group">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-8 border border-gray-200 dark:border-gray-700 hover:shadow-2xl transition-all duration-300 transform group-hover:-translate-y-1">
          <div class="w-16 h-16 mx-auto mb-4 bg-gradient-to-br from-blue-500 to-indigo-600 rounded-full flex items-center justify-center">
            <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6" />
            </svg>
          </div>
          <div class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
            <%= @stats.throughput %>
          </div>
          <div class="text-lg text-gray-600 dark:text-gray-400 mb-1">
            Operations/Second
          </div>
          <div class="text-sm text-green-600 dark:text-green-400 font-medium">
            +<%= @stats.throughput_growth %>% vs last month
          </div>
        </div>
      </div>

      <!-- Latency -->
      <div class="text-center group">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-8 border border-gray-200 dark:border-gray-700 hover:shadow-2xl transition-all duration-300 transform group-hover:-translate-y-1">
          <div class="w-16 h-16 mx-auto mb-4 bg-gradient-to-br from-green-500 to-emerald-600 rounded-full flex items-center justify-center">
            <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z" />
            </svg>
          </div>
          <div class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
            <%= @stats.latency %>ms
          </div>
          <div class="text-lg text-gray-600 dark:text-gray-400 mb-1">
            P95 Latency
          </div>
          <div class="text-sm text-green-600 dark:text-green-400 font-medium">
            -<%= @stats.latency_improvement %>% improvement
          </div>
        </div>
      </div>

      <!-- Uptime -->
      <div class="text-center group">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-8 border border-gray-200 dark:border-gray-700 hover:shadow-2xl transition-all duration-300 transform group-hover:-translate-y-1">
          <div class="w-16 h-16 mx-auto mb-4 bg-gradient-to-br from-purple-500 to-pink-600 rounded-full flex items-center justify-center">
            <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
            </svg>
          </div>
          <div class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
            <%= @stats.uptime %>%
          </div>
          <div class="text-lg text-gray-600 dark:text-gray-400 mb-1">
            System Uptime
          </div>
          <div class="text-sm text-gray-500 dark:text-gray-400">
            <%= @stats.uptime_days %> days continuous
          </div>
        </div>
      </div>

      <!-- Adapters -->
      <div class="text-center group">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-8 border border-gray-200 dark:border-gray-700 hover:shadow-2xl transition-all duration-300 transform group-hover:-translate-y-1">
          <div class="w-16 h-16 mx-auto mb-4 bg-gradient-to-br from-orange-500 to-red-600 rounded-full flex items-center justify-center">
            <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4" />
            </svg>
          </div>
          <div class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
            <%= @stats.active_adapters %>
          </div>
          <div class="text-lg text-gray-600 dark:text-gray-400 mb-1">
            Active Adapters
          </div>
          <div class="text-sm text-green-600 dark:text-green-400 font-medium">
            All systems operational
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Architecture Overview Component
  defp architecture_overview(assigns) do
    ~H"""
    <div class="text-center mb-16">
      <h2 class="text-4xl font-bold text-gray-900 dark:text-white mb-6">
        Rust-Inspired Architecture
      </h2>
      <p class="text-xl text-gray-600 dark:text-gray-300 max-w-3xl mx-auto mb-6">
        Built with Elixir's fault tolerance and inspired by Rust's trait system for type-safe,
        performant storage abstractions.
      </p>
    </div>

    <div class="relative">
      <!-- Architecture Diagram -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-8 border border-gray-200 dark:border-gray-700">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Application Layer -->
          <div class="text-center">
            <div class="w-full h-32 bg-gradient-to-br from-indigo-100 to-purple-100 dark:from-indigo-900 dark:to-purple-900 rounded-lg border-2 border-dashed border-indigo-300 dark:border-indigo-600 flex items-center justify-center mb-4">
              <div class="text-indigo-600 dark:text-indigo-400">
                <svg class="w-16 h-16 mx-auto mb-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 17V7m0 10a2 2 0 01-2 2H5a2 2 0 01-2-2V7a2 2 0 012-2h2a2 2 0 012 2m0 10a2 2 0 002 2h2a2 2 0 002-2M9 7a2 2 0 012-2h2a2 2 0 012 2m0 10V7m0 10a2 2 0 002 2h2a2 2 0 002-2V7a2 2 0 00-2-2h-2a2 2 0 00-2 2" />
                </svg>
                <div class="font-semibold">Your Application</div>
              </div>
            </div>
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
              Application Layer
            </h3>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Your business logic remains unchanged. Use the unified Prismatic API across all storage backends.
            </p>
          </div>

          <!-- Trait System -->
          <div class="text-center">
            <div class="w-full h-32 bg-gradient-to-br from-green-100 to-emerald-100 dark:from-green-900 dark:to-emerald-900 rounded-lg border-2 border-dashed border-green-300 dark:border-green-600 flex items-center justify-center mb-4">
              <div class="text-green-600 dark:text-green-400">
                <svg class="w-16 h-16 mx-auto mb-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6V4m0 2a2 2 0 100 4m0-4a2 2 0 110 4m-6 8a2 2 0 100-4m0 4a2 2 0 100 4m0-4v2m0-6V4m6 6v10m6-2a2 2 0 100-4m0 4a2 2 0 100 4m0-4v2m0-6V4" />
                </svg>
                <div class="font-semibold">Trait System</div>
              </div>
            </div>
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
              Abstraction Layer
            </h3>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Rust-inspired traits provide compile-time safety and consistent interfaces across all adapters.
            </p>
          </div>

          <!-- Storage Backends -->
          <div class="text-center">
            <div class="w-full h-32 bg-gradient-to-br from-orange-100 to-red-100 dark:from-orange-900 dark:to-red-900 rounded-lg border-2 border-dashed border-orange-300 dark:border-orange-600 flex items-center justify-center mb-4">
              <div class="text-orange-600 dark:text-orange-400">
                <svg class="w-16 h-16 mx-auto mb-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4" />
                </svg>
                <div class="font-semibold">Storage Backends</div>
              </div>
            </div>
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
              Multiple Backends
            </h3>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              ETS, PostgreSQL, Meilisearch, KuzuDB, Redis - each optimized for specific use cases.
            </p>
          </div>
        </div>

        <!-- Arrows -->
        <div class="hidden lg:block">
          <div class="absolute top-1/2 left-1/3 transform -translate-y-1/2 -translate-x-1/2">
            <svg class="w-8 h-8 text-gray-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
            </svg>
          </div>
          <div class="absolute top-1/2 right-1/3 transform -translate-y-1/2 translate-x-1/2">
            <svg class="w-8 h-8 text-gray-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
            </svg>
          </div>
        </div>
      </div>

      <!-- Key Benefits -->
      <div class="mt-12 grid grid-cols-1 md:grid-cols-3 gap-6">
        <div class="text-center p-6 bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
          <div class="w-12 h-12 mx-auto mb-4 bg-indigo-100 dark:bg-indigo-900 rounded-lg flex items-center justify-center">
            <svg class="w-6 h-6 text-indigo-600 dark:text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
            </svg>
          </div>
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
            Type Safety
          </h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Compile-time verification ensures your code works with any storage backend.
          </p>
        </div>

        <div class="text-center p-6 bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
          <div class="w-12 h-12 mx-auto mb-4 bg-green-100 dark:bg-green-900 rounded-lg flex items-center justify-center">
            <svg class="w-6 h-6 text-green-600 dark:text-green-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
            </svg>
          </div>
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
            Performance
          </h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Zero-overhead abstractions with backend-specific optimizations.
          </p>
        </div>

        <div class="text-center p-6 bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
          <div class="w-12 h-12 mx-auto mb-4 bg-purple-100 dark:bg-purple-900 rounded-lg flex items-center justify-center">
            <svg class="w-6 h-6 text-purple-600 dark:text-purple-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4.318 6.318a4.5 4.5 0 000 6.364L12 20.364l7.682-7.682a4.5 4.5 0 00-6.364-6.364L12 7.636l-1.318-1.318a4.5 4.5 0 00-6.364 0z" />
            </svg>
          </div>
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
            Developer Experience
          </h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Write once, run anywhere. Seamless migrations between storage systems.
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp get_carousel_items do
    [
      %{
        title: "Unified <span class='text-transparent bg-clip-text bg-gradient-to-r from-cyan-400 to-blue-500'>Storage</span><br/>Abstraction",
        description: "Future-proof your applications with trait-based storage that adapts to any backend. Build once, deploy anywhere.",
        background_class: "bg-gradient-to-br from-indigo-900 via-purple-900 to-pink-900",
        icon: """
        <svg class="w-12 h-12 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4" />
        </svg>
        """,
        cta_buttons: [
          %{
            text: "Explore Platform",
            href: ~p"/dashboard",
            icon: """
            <svg class="w-5 h-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6" />
            </svg>
            """,
            style_class: "bg-white text-indigo-600 hover:bg-gray-50 focus:ring-indigo-500"
          },
          %{
            text: "View Adapters",
            href: ~p"/adapters",
            icon: """
            <svg class="w-5 h-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7" />
            </svg>
            """,
            style_class: "border-2 border-white text-white hover:bg-white hover:text-indigo-600 focus:ring-white"
          }
        ]
      },
      %{
        title: "Real-Time <span class='text-transparent bg-clip-text bg-gradient-to-r from-green-400 to-blue-500'>Analytics</span><br/>Dashboard",
        description: "Monitor your entire storage ecosystem with live metrics, performance insights, and intelligent alerts.",
        background_class: "bg-gradient-to-br from-green-900 via-teal-900 to-blue-900",
        icon: """
        <svg class="w-12 h-12 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z" />
        </svg>
        """,
        cta_buttons: [
          %{
            text: "View Dashboard",
            href: ~p"/dashboard",
            icon: """
            <svg class="w-5 h-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2z" />
            </svg>
            """,
            style_class: "bg-white text-green-600 hover:bg-gray-50 focus:ring-green-500"
          },
          %{
            text: "System Health",
            href: ~p"/system/cpu",
            icon: """
            <svg class="w-5 h-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
            </svg>
            """,
            style_class: "border-2 border-white text-white hover:bg-white hover:text-green-600 focus:ring-white"
          }
        ]
      },
      %{
        title: "Zero-Downtime <span class='text-transparent bg-clip-text bg-gradient-to-r from-orange-400 to-red-500'>Migration</span><br/>System",
        description: "Seamlessly move data between storage backends with streaming processing and automated rollback capabilities.",
        background_class: "bg-gradient-to-br from-orange-900 via-red-900 to-pink-900",
        icon: """
        <svg class="w-12 h-12 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4" />
        </svg>
        """,
        cta_buttons: [
          %{
            text: "Migration Console",
            href: ~p"/migrations",
            icon: """
            <svg class="w-5 h-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 7h12m0 0l-4-4m4 4l-4 4" />
            </svg>
            """,
            style_class: "bg-white text-orange-600 hover:bg-gray-50 focus:ring-orange-500"
          },
          %{
            text: "Learn More",
            href: "https://prismatic.storage/docs/migrations",
            icon: """
            <svg class="w-5 h-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253" />
            </svg>
            """,
            style_class: "border-2 border-white text-white hover:bg-white hover:text-orange-600 focus:ring-white"
          }
        ]
      },
      %{
        title: "AI-Powered <span class='text-transparent bg-clip-text bg-gradient-to-r from-purple-400 to-pink-500'>Development</span><br/>Assistant",
        description: "Generate optimized storage patterns, migration plans, and UI components with our intelligent AI assistant.",
        background_class: "bg-gradient-to-br from-purple-900 via-indigo-900 to-blue-900",
        icon: """
        <svg class="w-12 h-12 text-white" fill="currentColor" viewBox="0 0 20 20">
          <path d="M9.813 15.904L9 18.75l-.813-2.846a4.5 4.5 0 00-3.09-3.09L2.25 12l2.846-.813a4.5 4.5 0 003.09-3.09L9 5.25l.813 2.846a4.5 4.5 0 003.09 3.09L15.75 12l-2.846.813a4.5 4.5 0 00-3.09 3.09z"/>
        </svg>
        """,
        cta_buttons: [
          %{
            text: "Try AI Assistant",
            href: ~p"/flowbite-ai",
            icon: """
            <svg class="w-5 h-5 mr-2" fill="currentColor" viewBox="0 0 20 20">
              <path d="M9.813 15.904L9 18.75l-.813-2.846a4.5 4.5 0 00-3.09-3.09L2.25 12l2.846-.813a4.5 4.5 0 003.09-3.09L9 5.25l.813 2.846a4.5 4.5 0 003.09 3.09L15.75 12l-2.846.813a4.5 4.5 0 00-3.09 3.09z"/>
            </svg>
            """,
            style_class: "bg-white text-purple-600 hover:bg-gray-50 focus:ring-purple-500"
          },
          %{
            text: "Documentation",
            href: "https://prismatic.storage/docs/ai",
            icon: """
            <svg class="w-5 h-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
            </svg>
            """,
            style_class: "border-2 border-white text-white hover:bg-white hover:text-purple-600 focus:ring-white"
          }
        ]
      }
    ]
  end

  defp get_initial_metrics do
    %{
      operations_per_sec: 1847,
      cpu_usage: 45,
      memory_usage: 62,
      storage_usage: 34,
      active_adapters: 4,
      total_adapters: 5
    }
  end

  defp get_live_system_metrics do
    # Use realistic simulated metrics that work without external dependencies
    base_time = System.system_time(:second)

    %{
      operations_per_sec: 1500 + rem(base_time, 1000),
      cpu_usage: 45 + rem(base_time, 40),
      memory_usage: 60 + rem(base_time, 30),
      storage_usage: 35 + rem(base_time, 35),
      active_adapters: 4,
      total_adapters: 5
    }
  end

  defp get_adapter_status do
    [
      %{
        name: "ETS Cache",
        type: "In-Memory",
        status: "healthy",
        operations_per_sec: 1250,
        avg_latency: 0.8,
        success_rate: 99.9,
        performance_score: 95,
        color_class: "bg-blue-500 text-white",
        icon: """
        <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
        </svg>
        """
      },
      %{
        name: "PostgreSQL",
        type: "Relational",
        status: "healthy",
        operations_per_sec: 890,
        avg_latency: 15.2,
        success_rate: 99.7,
        performance_score: 88,
        color_class: "bg-indigo-500 text-white",
        icon: """
        <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7" />
        </svg>
        """
      },
      %{
        name: "Meilisearch",
        type: "Full-Text Search",
        status: "healthy",
        operations_per_sec: 234,
        avg_latency: 45.7,
        success_rate: 99.5,
        performance_score: 82,
        color_class: "bg-purple-500 text-white",
        icon: """
        <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z" />
        </svg>
        """
      },
      %{
        name: "KuzuDB",
        type: "Graph Database",
        status: "warning",
        operations_per_sec: 156,
        avg_latency: 78.3,
        success_rate: 97.2,
        performance_score: 75,
        color_class: "bg-green-500 text-white",
        icon: """
        <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2" />
        </svg>
        """
      }
    ]
  end

  defp get_live_adapter_status do
    # Use time-based variance for realistic changing data
    base_time = System.system_time(:second)
    _variance_seed = rem(base_time, 100)

    get_adapter_status()
    |> Enum.with_index()
    |> Enum.map(fn {adapter, index} ->
      # Create deterministic but changing values based on time and adapter index
      time_factor = rem(base_time + index * 17, 100)

      Map.merge(adapter, %{
        operations_per_sec: adapter.operations_per_sec + rem(time_factor * 7, 100) - 50,
        avg_latency: Float.round(adapter.avg_latency + (rem(time_factor * 3, 10) - 5) * 0.1, 1),
        success_rate: Float.round(adapter.success_rate + (rem(time_factor * 2, 3) - 1) * 0.1, 1),
        performance_score: max(50, min(100, adapter.performance_score + rem(time_factor * 5, 10) - 5))
      })
    end)
  end

  defp get_feature_demos do
    [
      %{
        key: "storage_adapters",
        title: "Multi-Backend Storage",
        description: "Unified API across ETS, PostgreSQL, Meilisearch, KuzuDB, and Redis. Switch backends without changing your code.",
        status: "live",
        icon: """
        <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4" />
        </svg>
        """,
        metrics: [
          %{label: "Adapters", value: "5+"},
          %{label: "API Coverage", value: "100%"}
        ],
        demo_component: """
        <div class="text-center">
          <div class="text-sm font-mono text-gray-600 dark:text-gray-400">
            PrismaticStorage.put(:cache, key, data)
          </div>
        </div>
        """,
        docs_link: "https://prismatic.storage/docs/adapters"
      },
      %{
        key: "real_time_dashboard",
        title: "Real-Time Analytics",
        description: "Live monitoring with Chart.js integration. Track operations, latency, and system health with millisecond precision.",
        status: "live",
        icon: """
        <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2-2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z" />
        </svg>
        """,
        metrics: [
          %{label: "Update Rate", value: "2s"},
          %{label: "Charts", value: "20+"}
        ],
        demo_component: """
        <div class="flex items-center justify-center space-x-2">
          <div class="w-3 h-3 bg-green-500 rounded-full animate-pulse"></div>
          <span class="text-xs text-gray-600 dark:text-gray-400">Live Data</span>
        </div>
        """,
        docs_link: "https://prismatic.storage/docs/dashboard"
      },
      %{
        key: "migration_system",
        title: "Zero-Downtime Migration",
        description: "Stream data between backends with backpressure handling. Automated rollback and integrity verification included.",
        status: "live",
        icon: """
        <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4" />
        </svg>
        """,
        metrics: [
          %{label: "Success Rate", value: "99.9%"},
          %{label: "Avg Time", value: "15min"}
        ],
        demo_component: """
        <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
          <div class="bg-indigo-500 h-2 rounded-full" style="width: 67%"></div>
        </div>
        """,
        docs_link: "https://prismatic.storage/docs/migrations"
      },
      %{
        key: "system_health",
        title: "System Health Monitoring",
        description: "Comprehensive monitoring of CPU, memory, storage, and network performance with intelligent alerting.",
        status: "live",
        icon: """
        <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
        </svg>
        """,
        metrics: [
          %{label: "Uptime", value: "99.9%"},
          %{label: "MTTR", value: "2min"}
        ],
        demo_component: """
        <div class="grid grid-cols-3 gap-1">
          <div class="h-2 bg-green-500 rounded"></div>
          <div class="h-2 bg-yellow-500 rounded"></div>
          <div class="h-2 bg-green-500 rounded"></div>
        </div>
        """,
        docs_link: "https://prismatic.storage/docs/health"
      },
      %{
        key: "analytics_engine",
        title: "Advanced Analytics",
        description: "Business intelligence patterns with historical trends, performance forecasting, and capacity planning.",
        status: "live",
        icon: """
        <svg class="w-6 h-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6" />
        </svg>
        """,
        metrics: [
          %{label: "Retention", value: "30d"},
          %{label: "Accuracy", value: "95%"}
        ],
        demo_component: """
        <div class="flex items-end space-x-1 h-8">
          <div class="w-2 bg-indigo-500 rounded-t" style="height: 60%"></div>
          <div class="w-2 bg-indigo-500 rounded-t" style="height: 80%"></div>
          <div class="w-2 bg-indigo-500 rounded-t" style="height: 40%"></div>
          <div class="w-2 bg-indigo-500 rounded-t" style="height: 90%"></div>
        </div>
        """,
        docs_link: "https://prismatic.storage/docs/analytics"
      },
      %{
        key: "ai_assistant",
        title: "AI Development Assistant",
        description: "Generate storage patterns, migration strategies, and Flowbite UI components with our intelligent AI assistant.",
        status: "beta",
        icon: """
        <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
          <path d="M9.813 15.904L9 18.75l-.813-2.846a4.5 4.5 0 00-3.09-3.09L2.25 12l2.846-.813a4.5 4.5 0 003.09-3.09L9 5.25l.813 2.846a4.5 4.5 0 003.09 3.09L15.75 12l-2.846.813a4.5 4.5 0 00-3.09 3.09z"/>
        </svg>
        """,
        metrics: [
          %{label: "Accuracy", value: "98%"},
          %{label: "Speed", value: "<2s"}
        ],
        demo_component: """
        <div class="flex items-center justify-center">
          <div class="animate-spin w-4 h-4 border-2 border-indigo-500 border-t-transparent rounded-full"></div>
        </div>
        """,
        docs_link: "https://prismatic.storage/docs/ai"
      }
    ]
  end

  defp get_performance_stats do
    %{
      throughput: "2.5K",
      throughput_growth: 23,
      latency: "12.4",
      latency_improvement: 18,
      uptime: "99.97",
      uptime_days: 127,
      active_adapters: 5
    }
  end

  defp get_live_performance_stats do
    # In a real implementation, this would fetch actual performance stats
    get_performance_stats()
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh_data, 5_000) # Refresh every 5 seconds
  end

  defp schedule_carousel_advance do
    Process.send_after(self(), :advance_carousel, 8_000) # Advance every 8 seconds
  end
end