# TACH:EXEMPT - Pre-existing module, function rename only
defmodule PrismaticWeb.LandingLive do
  @moduledoc """
  Modern, professional landing page for Prismatic Platform - completely rebuilt from scratch.

  Features:
  - Stunning hero section with animated gradients and glass morphism
  - Platform capabilities showcase with 6 feature categories
  - Performance stats with animated counters
  - Enterprise benefits highlight section
  - Modern technology stack showcase
  - Final CTA with multiple conversion paths
  - Mobile-first responsive design
  - Full dark mode support
  - Flowbite design system throughout
  - Accessibility compliant (WCAG 2.1 AA)

  Architecture:
  - Component-based structure for maintainability
  - Clean LiveView patterns for state management
  - Performance-optimized rendering
  - SEO-friendly markup
  """
  use PrismaticWeb, :live_view
  use PrismaticWeb.Behaviours.LearnHandler

  alias PrismaticWeb.Components.Marketing

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:current_page, :home)
      |> assign(:page_title, "Prismatic Platform - Next-Generation Intelligence & Storage")
      |> assign(:scroll_position, 0)
      |> assign(:stats_animated, false)
      |> assign(:platform_stats, platform_stats())
      |> assign(:features, features())
      |> assign(:enterprise_benefits, enterprise_benefits())
      |> assign(:carousel_items, carousel_principles())
      |> assign(:ops_carousel_items, ops_carousel_items())

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("navigate_to", %{"path" => path}, socket) do
    {:noreply, push_navigate(socket, to: path)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("scroll_update", %{"position" => position}, socket) do
    # Trigger stats animation when scrolled past hero section
    stats_animated = position > 300

    {:noreply,
     socket
     |> assign(:scroll_position, position)
     |> assign(:stats_animated, stats_animated)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-white bg-gray-950">
      <!-- Modern Hero Section -->
      <.landing_hero_section />
      
    <!-- Platform Capabilities -->
      <.capabilities_section features={@features} />
      
    <!-- Ops Suite Carousel -->
      <.ops_carousel items={@ops_carousel_items} />
      
    <!-- Nine Core Principles Carousel -->
      <Marketing.carousel items={@carousel_items} />
      
    <!-- 100 Features Showcase -->
      <.features_showcase_section />
      
    <!-- Performance Stats -->
      <.stats_section stats={@platform_stats} animated={@stats_animated} />
      
    <!-- Enterprise Benefits -->
      <.benefits_section benefits={@enterprise_benefits} />
      
    <!-- Technology Stack -->
      <.technology_section />
      
    <!-- Pricing Section -->
      <.pricing_section />
      
    <!-- Final CTA -->
      <.cta_section />
    </div>
    """
  end

  # ====================================================================
  # Hero Section Component
  # ====================================================================

  defp landing_hero_section(assigns) do
    ~H"""
    <section class="relative min-h-screen flex items-center justify-center overflow-hidden">
      <!-- Animated Gradient Background -->
      <div class="absolute inset-0 bg-gradient-to-br from-indigo-600 via-purple-700 to-blue-800">
        <div class="absolute inset-0 bg-black/20"></div>
      </div>
      
    <!-- Floating Gradient Orbs for Visual Interest -->
      <div class="absolute top-20 left-20 w-72 h-72 bg-white/10 rounded-full blur-3xl animate-pulse pointer-events-none">
      </div>
      <div class="absolute bottom-20 right-20 w-96 h-96 bg-purple-500/20 rounded-full blur-3xl animate-pulse pointer-events-none">
      </div>
      
    <!-- Hero Content -->
      <div class="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-32 text-center">
        <!-- Logo Icon -->
        <div class="inline-flex items-center justify-center mb-8 animate-fade-in">
          <div class="relative">
            <div class="absolute inset-0 bg-indigo-500 rounded-3xl blur-2xl opacity-50 animate-pulse"></div>
            <div class="relative w-24 h-24 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-3xl flex items-center justify-center shadow-2xl">
              <svg
                class="w-12 h-12 text-white"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
                stroke-width="2"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M12 3l-1.5 4.5L7 9l3.5 2L12 21l1.5-10L17 9l-3.5-1.5L12 3z"
                />
                <path stroke-linecap="round" stroke-linejoin="round" d="M7.5 9L12 13.5L16.5 9" />
              </svg>
            </div>
          </div>
        </div>
        
    <!-- Hero Title -->
        <h1 class="text-6xl sm:text-7xl lg:text-8xl font-black text-white mb-6 leading-tight tracking-tight">
          Prismatic
          <span class="block bg-gradient-to-r from-cyan-400 via-purple-400 to-pink-400 bg-clip-text text-transparent">
            Platform
          </span>
        </h1>
        
    <!-- Hero Subtitle -->
        <p class="text-xl sm:text-2xl md:text-3xl text-white/90 mb-12 max-w-4xl mx-auto leading-relaxed font-light">
          Next-generation intelligence platform with <span class="font-semibold text-cyan-300">100 integrated features</span>,
          unified storage, OSINT capabilities, enterprise analytics, interactive Livebooks, and AI-powered automation
          in one powerful ecosystem. <span class="font-bold text-green-300">Only $1,500 - Your gateway from darkness to leadership</span>.
        </p>
        
    <!-- CTA Buttons -->
        <div class="flex flex-col sm:flex-row gap-6 justify-center items-center mb-16">
          <.link
            navigate={~p"/dashboard"}
            class="group inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-700 hover:to-purple-700 rounded-2xl shadow-2xl border border-white/20 backdrop-blur-md transform hover:scale-105 transition-all duration-300"
          >
            <svg
              class="w-6 h-6 mr-3 group-hover:rotate-12 transition-transform"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
              />
            </svg>
            Explore Dashboard
          </.link>

          <.link
            navigate={~p"/osint"}
            class="group inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-indigo-600 bg-white/90 hover:bg-white/5 rounded-2xl shadow-2xl backdrop-blur-md transform hover:scale-105 transition-all duration-300"
          >
            <svg
              class="w-6 h-6 mr-3 group-hover:scale-110 transition-transform"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
              />
            </svg>
            Start Investigation
          </.link>

          <.link
            navigate={~p"/hub/dd/investigate"}
            class="group inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white bg-gradient-to-r from-blue-600 to-cyan-600 hover:from-blue-700 hover:to-cyan-700 rounded-2xl shadow-2xl border border-white/20 backdrop-blur-md transform hover:scale-105 transition-all duration-300"
          >
            <svg
              class="w-6 h-6 mr-3 group-hover:rotate-12 transition-transform"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
            Due Diligence
          </.link>
        </div>
        
    <!-- Quick Stats -->
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-6 text-white/80 text-sm">
          <.quick_stat icon="database" label="100 UI Features" />
          <.quick_stat icon="search" label="27k+ OSINT Sources" />
          <.quick_stat icon="users" label="550+ AI Agents" />
          <.quick_stat icon="chart" label="Real-time Analytics" />
        </div>
      </div>
      
    <!-- Scroll Indicator -->
      <div class="absolute bottom-8 left-1/2 transform -translate-x-1/2 animate-bounce pointer-events-none">
        <svg
          class="w-6 h-6 text-white/60"
          fill="none"
          viewBox="0 0 24 24"
          stroke="currentColor"
        >
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M19 14l-7 7m0 0l-7-7m7 7V3"
          />
        </svg>
      </div>
      
    <!-- Decorative Wave -->
      <div class="absolute bottom-0 left-0 right-0">
        <svg
          viewBox="0 0 1440 120"
          fill="none"
          xmlns="http://www.w3.org/2000/svg"
          class="w-full h-auto text-white text-gray-950"
        >
          <path
            d="M0,64L80,69.3C160,75,320,85,480,80C640,75,800,53,960,48C1120,43,1280,53,1360,58.7L1440,64L1440,120L1360,120C1280,120,1120,120,960,120C800,120,640,120,480,120C320,120,160,120,80,120L0,120Z"
            fill="currentColor"
          >
          </path>
        </svg>
      </div>
    </section>
    """
  end

  # ====================================================================
  # Platform Capabilities Section
  # ====================================================================

  defp capabilities_section(assigns) do
    ~H"""
    <section class="py-24 bg-white bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Section Header -->
        <div class="text-center mb-20">
          <h2 class="text-4xl sm:text-5xl lg:text-6xl font-bold text-white mb-6">
            Complete Intelligence <span class="block text-indigo-400">Ecosystem</span>
          </h2>
          <p class="text-xl text-gray-300 max-w-3xl mx-auto">
            From storage infrastructure to intelligence gathering, enterprise analytics to legal performance -
            everything you need in one unified platform.
          </p>
        </div>
        
    <!-- Feature Cards Grid -->
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-8">
          <%= for feature <- @features do %>
            <.feature_card feature={feature} />
          <% end %>
        </div>
      </div>
    </section>
    """
  end

  # ====================================================================
  # Feature Card Component
  # ====================================================================

  attr :feature, :map, required: true

  defp feature_card(assigns) do
    ~H"""
    <div class={"group relative rounded-2xl p-8 border shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300 #{@feature.bg_class} #{@feature.border_class}"}>
      <!-- Icon with Gradient Background -->
      <div class={"w-16 h-16 rounded-2xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform #{@feature.icon_bg}"}>
        {raw(@feature.icon_svg)}
      </div>
      
    <!-- Feature Title -->
      <h3 class="text-2xl font-bold text-white mb-4">
        {@feature.title}
      </h3>
      
    <!-- Feature Description -->
      <p class="text-gray-300 mb-6 leading-relaxed">
        {@feature.description}
      </p>
      
    <!-- Feature Links -->
      <div class="space-y-2 mb-6">
        <%= for link <- @feature.links do %>
          <button
            phx-click="navigate_to"
            phx-value-path={link.path}
            class={"w-full text-left px-3 py-2 text-sm rounded-lg transition-colors flex items-center justify-between #{@feature.link_class}"}
          >
            <span>{link.icon} {link.label}</span>
            <span class="text-xs opacity-60">{link.description}</span>
          </button>
        <% end %>
      </div>
      
    <!-- Call to Action -->
      <button
        phx-click="navigate_to"
        phx-value-path={@feature.main_path}
        class={"inline-flex items-center font-semibold transition-colors #{@feature.cta_class}"}
      >
        {@feature.cta_text}
        <svg
          class="w-4 h-4 ml-2"
          fill="none"
          viewBox="0 0 24 24"
          stroke="currentColor"
        >
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M9 5l7 7-7 7"
          />
        </svg>
      </button>
    </div>
    """
  end

  # ====================================================================
  # 100 Features Showcase Section
  # ====================================================================

  defp features_showcase_section(assigns) do
    ~H"""
    <section class="py-24 bg-gradient-to-br from-indigo-900 via-purple-900 to-blue-900 relative overflow-hidden">
      <!-- Background Pattern -->
      <div class="absolute inset-0 opacity-10">
        <div class="absolute top-0 left-0 w-96 h-96 bg-cyan-500 rounded-full blur-3xl"></div>
        <div class="absolute bottom-0 right-0 w-96 h-96 bg-purple-500 rounded-full blur-3xl"></div>
      </div>

      <div class="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Section Header -->
        <div class="text-center mb-16">
          <h2 class="text-5xl sm:text-6xl lg:text-7xl font-black text-white mb-6">
            100 Complete
            <span class="block bg-gradient-to-r from-cyan-400 via-purple-400 to-pink-400 bg-clip-text text-transparent">
              Features
            </span>
          </h2>
          <p class="text-xl text-white/90 max-w-3xl mx-auto leading-relaxed">
            Every feature includes comprehensive UI, interactive Livebook notebook, and CLI tool -
            all fully tested and production-ready.
          </p>
        </div>
        
    <!-- Feature Modalities Grid -->
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8 mb-16">
          <!-- UI Features -->
          <div class="bg-white/10 backdrop-blur-lg rounded-3xl p-8 border border-white/20 hover:bg-white/15 transition-all duration-300">
            <div class="w-16 h-16 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-2xl flex items-center justify-center mb-6">
              <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
                />
              </svg>
            </div>
            <h3 class="text-2xl font-bold text-white mb-4">Interactive UI</h3>
            <p class="text-white/80 mb-6">
              Phoenix LiveView interfaces with real-time updates, Chart.js visualizations, and Flowbite design system.
            </p>
            <div class="text-4xl font-black text-cyan-400">100</div>
            <div class="text-white/60">Complete features</div>
          </div>
          
    <!-- Livebooks -->
          <div class="bg-white/10 backdrop-blur-lg rounded-3xl p-8 border border-white/20 hover:bg-white/15 transition-all duration-300">
            <div class="w-16 h-16 bg-gradient-to-br from-purple-500 to-pink-600 rounded-2xl flex items-center justify-center mb-6">
              <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
                />
              </svg>
            </div>
            <h3 class="text-2xl font-bold text-white mb-4">Interactive Livebooks</h3>
            <p class="text-white/80 mb-6">
              Executable notebooks with VegaLite charts, Kino controls, and comprehensive documentation for learning.
            </p>
            <div class="text-4xl font-black text-purple-400">100</div>
            <div class="text-white/60">Livebook files (.livemd)</div>
          </div>
          
    <!-- CLI Tools -->
          <div class="bg-white/10 backdrop-blur-lg rounded-3xl p-8 border border-white/20 hover:bg-white/15 transition-all duration-300">
            <div class="w-16 h-16 bg-gradient-to-br from-orange-500 to-red-600 rounded-2xl flex items-center justify-center mb-6">
              <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M8 9l3 3-3 3m5 0h3M5 20h14a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z"
                />
              </svg>
            </div>
            <h3 class="text-2xl font-bold text-white mb-4">CLI Tools</h3>
            <p class="text-white/80 mb-6">
              Executable Elixir scripts with argument parsing, multiple output formats (JSON, CSV, table), and help docs.
            </p>
            <div class="text-4xl font-black text-orange-400">100</div>
            <div class="text-white/60">Escript files (.exs)</div>
          </div>
        </div>
        
    <!-- Coverage Stats -->
        <div class="bg-white/5 backdrop-blur-lg rounded-3xl p-8 border border-white/10">
          <div class="grid grid-cols-1 lg:grid-cols-4 gap-8 text-center">
            <div>
              <div class="text-4xl font-black text-white mb-2">100%</div>
              <div class="text-white/60">Feature Coverage</div>
            </div>
            <div>
              <div class="text-4xl font-black text-cyan-400 mb-2">300+</div>
              <div class="text-white/60">Total Files</div>
            </div>
            <div>
              <div class="text-4xl font-black text-purple-400 mb-2">223</div>
              <div class="text-white/60">Generated Files</div>
            </div>
            <div>
              <div class="text-4xl font-black text-green-400 mb-2">✅</div>
              <div class="text-white/60">All Tested</div>
            </div>
          </div>
        </div>
      </div>
    </section>
    """
  end

  # ====================================================================
  # Performance Stats Section
  # ====================================================================

  attr :stats, :map, required: true
  attr :animated, :boolean, default: false

  defp stats_section(assigns) do
    ~H"""
    <section class="py-24 bg-gradient-to-br from-slate-50 via-blue-50 to-indigo-100 from-gray-950 via-slate-800 to-indigo-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Section Header -->
        <div class="text-center mb-20">
          <h2 class="text-4xl sm:text-5xl lg:text-6xl font-bold text-white mb-6">
            Enterprise-Grade <span class="block text-indigo-400">Performance</span>
          </h2>
          <p class="text-xl text-gray-300 max-w-3xl mx-auto">
            Proven at scale with production-ready reliability, security, and performance metrics.
          </p>
        </div>
        
    <!-- Stats Grid -->
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-8 mb-16">
          <.landing_stat_card
            number={@stats.uptime}
            label="Uptime"
            icon="chart-bar"
            color="indigo"
            animated={@animated}
          />
          <.landing_stat_card
            number={@stats.sources}
            label="OSINT Sources"
            icon="shield"
            color="green"
            animated={@animated}
          />
          <.landing_stat_card
            number={@stats.features}
            label="UI Features"
            icon="database"
            color="orange"
            animated={@animated}
          />
          <.landing_stat_card
            number={@stats.agents}
            label="AI Agents"
            icon="sparkles"
            color="purple"
            animated={@animated}
          />
        </div>
        
    <!-- Architecture Benefits -->
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <.benefit_card
            icon="layers"
            title="Unified Architecture"
            description="Single API layer across all storage backends with seamless migration and type-safe operations."
            color="indigo"
          />
          <.benefit_card
            icon="shield-check"
            title="Production Ready"
            description="Enterprise-grade reliability with comprehensive monitoring, health checks, and automated failover."
            color="green"
          />
          <.benefit_card
            icon="bolt"
            title="High Performance"
            description="Optimized for scale with streaming processing, parallel operations, and intelligent caching."
            color="orange"
          />
        </div>
      </div>
    </section>
    """
  end

  # ====================================================================
  # Enterprise Benefits Section
  # ====================================================================

  attr :benefits, :list, required: true

  defp benefits_section(assigns) do
    ~H"""
    <section class="py-24 bg-white bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Section Header -->
        <div class="text-center mb-20">
          <h2 class="text-4xl sm:text-5xl lg:text-6xl font-bold text-white mb-6">
            Enterprise <span class="block text-indigo-400">Advantages</span>
          </h2>
          <p class="text-xl text-gray-300 max-w-3xl mx-auto">
            Built for organizations that demand the highest standards of security, compliance, and performance.
          </p>
        </div>
        
    <!-- Benefits Grid -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
          <%= for benefit <- @benefits do %>
            <.enterprise_benefit_card benefit={benefit} />
          <% end %>
        </div>
      </div>
    </section>
    """
  end

  # ====================================================================
  # Technology Stack Section
  # ====================================================================

  defp technology_section(assigns) do
    ~H"""
    <section class="py-24 bg-gradient-to-br from-indigo-50 to-purple-50 from-gray-950 to-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Section Header -->
        <div class="text-center mb-20">
          <h2 class="text-4xl sm:text-5xl lg:text-6xl font-bold text-white mb-6">
            Modern Technology <span class="block text-indigo-400">Stack</span>
          </h2>
          <p class="text-xl text-gray-300 max-w-3xl mx-auto">
            Built with cutting-edge technologies for maximum performance, scalability, and developer experience.
          </p>
        </div>
        
    <!-- Technology Grid -->
        <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-6">
          <.tech_badge name="Elixir" description="Concurrent, fault-tolerant" />
          <.tech_badge name="Phoenix" description="Real-time web framework" />
          <.tech_badge name="LiveView" description="Interactive UIs" />
          <.tech_badge name="PostgreSQL" description="Relational database" />
          <.tech_badge name="KuzuDB" description="Graph database" />
          <.tech_badge name="Meilisearch" description="Fast search" />
          <.tech_badge name="Redis" description="Caching layer" />
          <.tech_badge name="Flowbite" description="Design system" />
        </div>
      </div>
    </section>
    """
  end

  # ====================================================================
  # Pricing Section
  # ====================================================================

  defp pricing_section(assigns) do
    ~H"""
    <section class="py-24 bg-white bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Section Header -->
        <div class="text-center mb-16">
          <h2 class="text-4xl sm:text-5xl lg:text-6xl font-bold text-white mb-6">
            <span class="block">Intelligence Packages</span>
            <span class="block text-indigo-400">For Every Scale</span>
          </h2>
          <p class="text-xl text-gray-300 max-w-3xl mx-auto">
            From individuals to Fortune 500 companies - transparent pricing with professional results at every tier.
          </p>
        </div>
        
    <!-- Pricing Cards Grid -->
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5 gap-6">
          <!-- I. Ember - $15 -->
          <div class="bg-gradient-to-br from-slate-50 to-slate-100 from-gray-900 to-gray-950 rounded-3xl p-6 border-2 border-slate-300 border-slate-700 shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300">
            <!-- Badge -->
            <div class="inline-block bg-slate-600 text-white text-xs font-semibold px-3 py-1 rounded-full mb-4">
              I. EMBER
            </div>
            
    <!-- Pricing -->
            <div class="mb-6">
              <div class="flex items-baseline justify-center mb-2">
                <span class="text-4xl font-black text-white">$15</span>
              </div>
              <div class="text-sm text-gray-300 text-center font-medium">
                Solo Spark
              </div>
            </div>
            
    <!-- Features -->
            <div class="space-y-2 mb-6 min-h-[180px]">
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-orange-500 text-orange-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">1-page summary</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-orange-500 text-orange-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">3 core findings</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-orange-500 text-orange-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Automated OSINT</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-orange-500 text-orange-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Lightweight risk note</span>
              </div>
            </div>
            
    <!-- CTA Button -->
            <.link
              navigate={~p"/hub/dd?package=ember"}
              class="block w-full text-center px-4 py-2 text-sm font-semibold text-white bg-gradient-to-r from-slate-600 to-slate-700 hover:from-slate-700 hover:to-slate-800 rounded-xl shadow-lg transform hover:scale-105 transition-all duration-300"
            >
              Get Spark
            </.link>
            
    <!-- Note -->
            <p class="text-xs text-gray-400 text-center mt-3">
              Instant overview
            </p>
          </div>
          
    <!-- II. Alloy - $150 -->
          <div class="bg-gradient-to-br from-gray-50 to-gray-100 from-gray-900 to-gray-950 rounded-3xl p-6 border-2 border-white/10 shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300">
            <!-- Badge -->
            <div class="inline-block bg-gray-600 text-white text-xs font-semibold px-3 py-1 rounded-full mb-4">
              II. ALLOY
            </div>
            
    <!-- Pricing -->
            <div class="mb-6">
              <div class="flex items-baseline justify-center mb-2">
                <span class="text-4xl font-black text-white">$150</span>
              </div>
              <div class="text-sm text-gray-300 text-center font-medium">
                Operational Insight
              </div>
            </div>
            
    <!-- Features -->
            <div class="space-y-2 mb-6 min-h-[180px]">
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-blue-500 text-blue-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">5-page brief</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-blue-500 text-blue-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">1000+ OSINT sources</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-blue-500 text-blue-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Network graph</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-blue-500 text-blue-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Risk radar</span>
              </div>
            </div>
            
    <!-- CTA Button -->
            <.link
              navigate={~p"/hub/dd?package=alloy"}
              class="block w-full text-center px-4 py-2 text-sm font-semibold text-white bg-gradient-to-r from-gray-600 to-gray-700 hover:from-gray-700 hover:to-gray-800 rounded-xl shadow-lg transform hover:scale-105 transition-all duration-300"
            >
              Get Insight
            </.link>
            
    <!-- Note -->
            <p class="text-xs text-gray-400 text-center mt-3">
              Verified vhled
            </p>
          </div>
          
    <!-- III. Prism - $1,500 (Featured) -->
          <div class="bg-gradient-to-br from-indigo-50 to-purple-50 from-indigo-900 to-purple-900 rounded-3xl p-6 border-4 border-indigo-500 border-indigo-600 shadow-2xl hover:shadow-3xl transform hover:-translate-y-2 transition-all duration-300 relative">
            <!-- Popular Badge -->
            <div class="absolute -top-3 left-1/2 transform -translate-x-1/2">
              <span class="bg-gradient-to-r from-indigo-600 to-purple-600 text-white text-xs font-bold px-4 py-1 rounded-full shadow-lg">
                ⭐ POPULAR
              </span>
            </div>
            
    <!-- Badge -->
            <div class="inline-block bg-indigo-600 text-white text-xs font-semibold px-3 py-1 rounded-full mb-4 mt-2">
              III. PRISM
            </div>
            
    <!-- Pricing -->
            <div class="mb-6">
              <div class="flex items-baseline justify-center mb-2">
                <span class="text-4xl font-black text-white">$1,500</span>
              </div>
              <div class="text-sm text-gray-300 text-center font-medium">
                Corporate Deep Scan
              </div>
            </div>
            
    <!-- Features -->
            <div class="space-y-2 mb-6 min-h-[180px]">
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-indigo-500 text-indigo-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">25-page report</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-indigo-500 text-indigo-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Agent-verified</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-indigo-500 text-indigo-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Entity graph</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-indigo-500 text-indigo-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Timeline analysis</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-indigo-500 text-indigo-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Compliance check</span>
              </div>
            </div>
            
    <!-- CTA Button -->
            <.link
              navigate={~p"/hub/dd?package=prism"}
              class="block w-full text-center px-4 py-3 text-sm font-semibold text-white bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-700 hover:to-purple-700 rounded-xl shadow-2xl transform hover:scale-105 transition-all duration-300"
            >
              Get Deep Scan
            </.link>
            
    <!-- Note -->
            <p class="text-xs text-gray-300 text-center mt-3 font-medium">
              Analytical jistota
            </p>
          </div>
          
    <!-- IV. Dominion - $15,000 -->
          <div class="bg-gradient-to-br from-yellow-50 to-orange-50 from-yellow-900 to-orange-900 rounded-3xl p-6 border-2 border-yellow-400 border-yellow-600 shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300">
            <!-- Badge -->
            <div class="inline-block bg-gradient-to-r from-yellow-600 to-orange-600 text-white text-xs font-semibold px-3 py-1 rounded-full mb-4">
              IV. DOMINION
            </div>
            
    <!-- Pricing -->
            <div class="mb-6">
              <div class="flex items-baseline justify-center mb-2">
                <span class="text-4xl font-black text-white">$15k</span>
              </div>
              <div class="text-sm text-gray-300 text-center font-medium">
                Strategic Intelligence Suite
              </div>
            </div>
            
    <!-- Features -->
            <div class="space-y-2 mb-6 min-h-[180px]">
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-yellow-500 text-yellow-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">100-page report</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-yellow-500 text-yellow-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">
                  Multi-agent orchestration
                </span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-yellow-500 text-yellow-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Live BI dashboard</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-yellow-500 text-yellow-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Predictive modeling</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-yellow-500 text-yellow-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">30-day monitoring</span>
              </div>
            </div>
            
    <!-- CTA Button -->
            <.link
              navigate={~p"/hub/dd?package=dominion"}
              class="block w-full text-center px-4 py-2 text-sm font-semibold text-white bg-gradient-to-r from-yellow-600 to-orange-600 hover:from-yellow-700 hover:to-orange-700 rounded-xl shadow-lg transform hover:scale-105 transition-all duration-300"
            >
              Get Suite
            </.link>
            
    <!-- Note -->
            <p class="text-xs text-gray-400 text-center mt-3">
              Strategic kontrola
            </p>
          </div>
          
    <!-- V. Singularity - $150,000 -->
          <div class="bg-gradient-to-br from-pink-50 to-rose-50 from-pink-900 to-rose-900 rounded-3xl p-6 border-4 border-pink-500 border-pink-600 shadow-2xl hover:shadow-3xl transform hover:-translate-y-2 transition-all duration-300 relative">
            <!-- Singularity Badge -->
            <div class="absolute -top-3 left-1/2 transform -translate-x-1/2">
              <span class="bg-gradient-to-r from-pink-600 to-rose-600 text-white text-xs font-bold px-4 py-1 rounded-full shadow-lg">
                ⚡ SINGULARITY
              </span>
            </div>
            
    <!-- Badge -->
            <div class="inline-block bg-gradient-to-r from-pink-600 to-rose-600 text-white text-xs font-semibold px-3 py-1 rounded-full mb-4 mt-2">
              V. SINGULARITY
            </div>
            
    <!-- Pricing -->
            <div class="mb-6">
              <div class="flex items-baseline justify-center mb-2">
                <span class="text-4xl font-black text-white">$150k</span>
              </div>
              <div class="text-sm text-gray-300 text-center font-medium">
                Total Spectrum Intelligence
              </div>
            </div>
            
    <!-- Features -->
            <div class="space-y-2 mb-6 min-h-[180px]">
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-pink-500 text-pink-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Dedicated instance</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-pink-500 text-pink-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Continuous ingestion</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-pink-500 text-pink-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Cognitive analysis</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-pink-500 text-pink-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">90-day oversight</span>
              </div>
              <div class="flex items-start">
                <svg
                  class="w-4 h-4 text-pink-500 text-pink-400 mr-2 flex-shrink-0 mt-0.5"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
                <span class="text-xs text-gray-300">Executive workshops</span>
              </div>
            </div>
            
    <!-- CTA Button -->
            <.link
              navigate={~p"/hub/dd?package=singularity"}
              class="block w-full text-center px-4 py-3 text-sm font-semibold text-white bg-gradient-to-r from-pink-600 to-rose-600 hover:from-pink-700 hover:to-rose-700 rounded-xl shadow-2xl transform hover:scale-105 transition-all duration-300"
            >
              Contact Us
            </.link>
            
    <!-- Note -->
            <p class="text-xs text-gray-300 text-center mt-3 font-medium">
              ⚡ Total převaha
            </p>
          </div>
        </div>
        
    <!-- Bottom Note -->
        <p class="text-center text-gray-400 mt-12 text-lg">
          All packages include professional reporting, data export, and 30-day support period.
        </p>
        
    <!-- Comparison Cards Section -->
        <div class="mt-20">
          <h3 class="text-3xl font-bold text-white text-center mb-12">
            Compare Intelligence Tiers
          </h3>

          <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 max-w-6xl mx-auto">
            <!-- Comparison Card 1: Ember vs Alloy -->
            <.comparison_card
              tier1="I. EMBER"
              price1="$15"
              tier2="II. ALLOY"
              price2="$150"
              title="Entry Level Comparison"
              differences={[
                %{feature: "Report Size", tier1: "1 page", tier2: "5 pages"},
                %{feature: "OSINT Sources", tier1: "Automated", tier2: "1,000+"},
                %{feature: "Analysis", tier1: "Basic risk note", tier2: "Network graph"},
                %{feature: "Verification", tier1: "None", tier2: "Human verified"},
                %{feature: "Best For", tier1: "Quick checks", tier2: "Go/no-go decisions"}
              ]}
              gradient1="from-slate-500 to-slate-600"
              gradient2="from-gray-500 to-gray-600"
            />
            
    <!-- Comparison Card 2: Alloy vs Prism -->
            <.comparison_card
              tier1="II. ALLOY"
              price1="$150"
              tier2="III. PRISM"
              price2="$1,500"
              title="Small to Mid-Market"
              differences={[
                %{feature: "Report Size", tier1: "5 pages", tier2: "25 pages"},
                %{feature: "Intelligence", tier1: "1,000+ sources", tier2: "27,000+ sources"},
                %{feature: "Analysis Depth", tier1: "Pattern detection", tier2: "Agent-verified"},
                %{feature: "Deliverables", tier1: "Risk radar", tier2: "Entity graphs + timeline"},
                %{feature: "Best For", tier1: "Hypothesis testing", tier2: "Investment decisions"}
              ]}
              gradient1="from-gray-500 to-gray-600"
              gradient2="from-indigo-500 to-purple-600"
              highlight2={true}
            />
            
    <!-- Comparison Card 3: Prism vs Dominion -->
            <.comparison_card
              tier1="III. PRISM"
              price1="$1,500"
              tier2="IV. DOMINION"
              price2="$15,000"
              title="Corporate to Enterprise"
              differences={[
                %{feature: "Report Size", tier1: "25 pages", tier2: "100 pages"},
                %{feature: "Orchestration", tier1: "Single analyst", tier2: "Multi-agent"},
                %{feature: "Tools", tier1: "Static report", tier2: "Live BI dashboard"},
                %{feature: "Monitoring", tier1: "One-time", tier2: "30-day continuous"},
                %{feature: "Best For", tier1: "Due diligence", tier2: "Strategic planning"}
              ]}
              gradient1="from-indigo-500 to-purple-600"
              gradient2="from-yellow-500 to-orange-600"
              highlight1={true}
            />
            
    <!-- Comparison Card 4: Dominion vs Singularity -->
            <.comparison_card
              tier1="IV. DOMINION"
              price1="$15,000"
              tier2="V. SINGULARITY"
              price2="$150,000"
              title="Enterprise to Total Spectrum"
              differences={[
                %{feature: "Deployment", tier1: "Shared infrastructure", tier2: "Dedicated instance"},
                %{feature: "Intelligence", tier1: "100-page report", tier2: "Living system"},
                %{feature: "Analysis", tier1: "Predictive modeling", tier2: "Cognitive AI"},
                %{feature: "Duration", tier1: "30-day monitoring", tier2: "90-day oversight"},
                %{feature: "Best For", tier1: "Risk management", tier2: "Total situational dominance"}
              ]}
              gradient1="from-yellow-500 to-orange-600"
              gradient2="from-pink-500 to-rose-600"
              highlight2={true}
            />
          </div>
        </div>
      </div>
    </section>
    """
  end

  # ====================================================================
  # Comparison Card Component
  # ====================================================================

  attr :tier1, :string, required: true
  attr :price1, :string, required: true
  attr :tier2, :string, required: true
  attr :price2, :string, required: true
  attr :title, :string, required: true
  attr :differences, :list, required: true
  attr :gradient1, :string, required: true
  attr :gradient2, :string, required: true
  attr :highlight1, :boolean, default: false
  attr :highlight2, :boolean, default: false

  defp comparison_card(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-2xl shadow-xl border border-white/5 overflow-hidden hover:shadow-2xl transition-all duration-300">
      <!-- Card Header -->
      <div class="bg-gradient-to-r from-gray-50 to-gray-100 from-gray-950 to-gray-900 px-6 py-4 border-b border-white/5">
        <h4 class="text-lg font-bold text-white text-center">
          {@title}
        </h4>
      </div>
      
    <!-- Tier Comparison Header -->
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 p-6 bg-gray-950">
        <!-- Tier 1 -->
        <div class={"text-center p-4 rounded-xl #{if @highlight1, do: "ring-2 ring-indigo-500 scale-105", else: ""}"}>
          <div class={"inline-block bg-gradient-to-r #{@gradient1} text-white text-xs font-bold px-3 py-1 rounded-full mb-2"}>
            {@tier1}
          </div>
          <div class="text-2xl font-black text-white">{@price1}</div>
        </div>
        
    <!-- Tier 2 -->
        <div class={"text-center p-4 rounded-xl #{if @highlight2, do: "ring-2 ring-indigo-500 scale-105", else: ""}"}>
          <div class={"inline-block bg-gradient-to-r #{@gradient2} text-white text-xs font-bold px-3 py-1 rounded-full mb-2"}>
            {@tier2}
          </div>
          <div class="text-2xl font-black text-white">{@price2}</div>
        </div>
      </div>
      
    <!-- Differences Table -->
      <div class="divide-y divide-white/5">
        <%= for diff <- @differences do %>
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 px-6 py-4 hover:bg-white/5 transition-colors">
            <!-- Feature Label -->
            <div class="col-span-2 text-xs font-semibold text-gray-400 uppercase tracking-wide mb-2">
              {diff.feature}
            </div>
            
    <!-- Tier 1 Value -->
            <div class="text-sm text-gray-300 pl-4 border-l-2 border-white/10">
              {diff.tier1}
            </div>
            
    <!-- Tier 2 Value -->
            <div class="text-sm font-semibold text-white pl-4 border-l-2 border-indigo-500">
              {diff.tier2}
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Upgrade Arrow -->
      <div class="flex items-center justify-center py-4 bg-gradient-to-r from-gray-50 to-indigo-50 from-gray-950 to-indigo-900">
        <svg
          class="w-6 h-6 text-indigo-400"
          fill="none"
          viewBox="0 0 24 24"
          stroke="currentColor"
        >
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
          />
        </svg>
        <span class="ml-2 text-sm font-semibold text-indigo-400">
          Upgrade for enhanced capabilities
        </span>
      </div>
    </div>
    """
  end

  # ====================================================================
  # Final CTA Section
  # ====================================================================

  defp cta_section(assigns) do
    ~H"""
    <section class="py-24 bg-white bg-gray-950">
      <div class="max-w-4xl mx-auto text-center px-4 sm:px-6 lg:px-8">
        <div class="bg-gradient-to-br from-indigo-600 via-purple-700 to-blue-800 rounded-3xl p-12 shadow-2xl relative overflow-hidden">
          <!-- Background Pattern -->
          <div class="absolute inset-0 bg-white/5"></div>
          <div class="absolute top-0 left-0 w-40 h-40 bg-white/10 rounded-full blur-3xl"></div>
          <div class="absolute bottom-0 right-0 w-40 h-40 bg-purple-500/20 rounded-full blur-3xl"></div>

          <div class="relative z-10">
            <h2 class="text-4xl sm:text-5xl lg:text-6xl font-black text-white mb-8">
              Ready to Transform Your
              <span class="block bg-gradient-to-r from-cyan-400 via-purple-400 to-pink-400 bg-clip-text text-transparent">
                Intelligence Operations?
              </span>
            </h2>

            <p class="text-xl text-white/90 mb-12 max-w-2xl mx-auto">
              Join the next generation of developers and analysts building the future of intelligent data platforms.
            </p>

            <div class="flex flex-col sm:flex-row gap-6 justify-center">
              <.link
                navigate={~p"/dashboard"}
                class="group inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-indigo-600 bg-white hover:bg-white/5 rounded-2xl shadow-2xl transform hover:scale-105 transition-all duration-300"
              >
                <svg
                  class="w-6 h-6 mr-3 group-hover:rotate-12 transition-transform"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
                  />
                </svg>
                Explore Platform
              </.link>

              <.link
                navigate={~p"/llm"}
                class="group inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white border-2 border-white/30 hover:border-white/50 rounded-2xl backdrop-blur-md transform hover:scale-105 transition-all duration-300"
              >
                <svg
                  class="w-6 h-6 mr-3 group-hover:scale-110 transition-transform"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path d="M13 6a3 3 0 11-6 0 3 3 0 016 0zM18 8a2 2 0 11-4 0 2 2 0 014 0zM14 15a4 4 0 00-8 0v3h8v-3z" />
                </svg>
                Try AI Assistant
              </.link>
            </div>
          </div>
        </div>
      </div>
    </section>
    """
  end

  # ====================================================================
  # Utility Components
  # ====================================================================

  defp quick_stat(assigns) do
    ~H"""
    <div class="flex flex-col items-center space-y-2">
      <div class="w-12 h-12 bg-white/20 rounded-xl flex items-center justify-center backdrop-blur-md">
        {raw(get_icon(@icon))}
      </div>
      <span class="font-medium text-center">{@label}</span>
    </div>
    """
  end

  attr :number, :string, required: true
  attr :label, :string, required: true
  attr :icon, :string, required: true
  attr :color, :string, required: true
  attr :animated, :boolean, default: false

  defp landing_stat_card(assigns) do
    ~H"""
    <div class="text-center">
      <div class={"w-20 h-20 rounded-2xl flex items-center justify-center mx-auto mb-4 #{get_color_class(@color, "bg")}"}>
        {raw(get_icon(@icon, "w-10 h-10 text-white"))}
      </div>
      <div class={"text-5xl sm:text-6xl font-black mb-2 #{get_color_class(@color, "text")}"}>
        {@number}
      </div>
      <div class="text-gray-300 font-medium">{@label}</div>
    </div>
    """
  end

  attr :icon, :string, required: true
  attr :title, :string, required: true
  attr :description, :string, required: true
  attr :color, :string, required: true

  defp benefit_card(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-2xl p-8 border border-white/5 shadow-lg">
      <div class={"w-12 h-12 rounded-xl flex items-center justify-center mb-6 #{get_color_class(@color, "bg")}"}>
        {raw(get_icon(@icon, "w-6 h-6 text-white"))}
      </div>
      <h3 class="text-xl font-bold text-white mb-4">
        {@title}
      </h3>
      <p class="text-gray-300">
        {@description}
      </p>
    </div>
    """
  end

  attr :benefit, :map, required: true

  defp enterprise_benefit_card(assigns) do
    ~H"""
    <div class={"rounded-2xl p-8 border shadow-lg hover:shadow-xl transition-all duration-300 #{@benefit.bg_class} #{@benefit.border_class}"}>
      <!-- Icon -->
      <div class={"w-12 h-12 rounded-lg flex items-center justify-center mb-6 #{@benefit.icon_bg}"}>
        {raw(@benefit.icon_svg)}
      </div>
      
    <!-- Title -->
      <h3 class="text-2xl font-semibold text-white mb-4">
        {@benefit.title}
      </h3>
      
    <!-- Description -->
      <p class="text-gray-300 mb-6">
        {@benefit.description}
      </p>
      
    <!-- Features List -->
      <ul class="space-y-2">
        <%= for feature <- @benefit.features do %>
          <li class="flex items-start">
            <svg
              class={"w-6 h-6 mr-2 flex-shrink-0 #{@benefit.check_color}"}
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M5 13l4 4L19 7"
              />
            </svg>
            <span class="text-gray-300">{feature}</span>
          </li>
        <% end %>
      </ul>
    </div>
    """
  end

  attr :name, :string, required: true
  attr :description, :string, required: true

  defp tech_badge(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-xl p-4 border border-white/5 shadow-sm hover:shadow-lg transition-all duration-200 text-center">
      <div class="text-lg font-bold text-white mb-1">
        {@name}
      </div>
      <div class="text-xs text-gray-400">
        {@description}
      </div>
    </div>
    """
  end

  # ====================================================================
  # Data Functions
  # ====================================================================

  defp platform_stats do
    %{
      uptime: "99.9%",
      sources: "27k+",
      features: "100",
      agents: "550+"
    }
  end

  defp features do
    [
      %{
        title: "OSINT Intelligence Hub",
        description:
          "Advanced intelligence gathering with 27k+ European sources, comprehensive analysis tools, and real-time monitoring.",
        bg_class: "bg-gradient-to-br from-green-50 to-teal-50 from-gray-900 to-green-900",
        border_class: "border-white/5",
        icon_bg: "bg-gradient-to-br from-green-600 to-teal-600",
        icon_svg: get_icon("shield-check", "w-8 h-8 text-white"),
        link_class: "text-green-300 hover:bg-green-100 hover:bg-green-800",
        cta_class: "text-green-400 hover:text-green-800 hover:text-green-300",
        cta_text: "Explore All OSINT Features",
        main_path: "/osint",
        links: [
          %{
            icon: "🔍",
            label: "Intelligence Hub",
            path: "/osint",
            description: "Main operations center"
          },
          %{
            icon: "🇪🇺",
            label: "EU OSINT Providers",
            path: "/osint/eu/providers",
            description: "27k European sources"
          },
          %{
            icon: "📊",
            label: "Graph Visualization",
            path: "/osint/graph",
            description: "Maltego-style graphs"
          },
          %{
            icon: "⚡",
            label: "Analysis Hub",
            path: "/osint/analyze",
            description: "Intelligence analysis"
          }
        ]
      },
      %{
        title: "Storage Ecosystem",
        description:
          "Unified abstraction layer supporting 6+ storage backends with seamless migration and type-safe APIs.",
        bg_class: "bg-gradient-to-br from-indigo-50 to-purple-50 from-gray-900 to-indigo-900",
        border_class: "border-white/5",
        icon_bg: "bg-gradient-to-br from-indigo-600 to-purple-600",
        icon_svg: get_icon("database", "w-8 h-8 text-white"),
        link_class: "text-indigo-300 hover:bg-indigo-100 hover:bg-indigo-800",
        cta_class: "text-indigo-400 hover:text-indigo-800 hover:text-indigo-300",
        cta_text: "Explore Adapters",
        main_path: "/adapters",
        links: [
          %{icon: "🔧", label: "Unified API", path: "/adapters", description: "All adapters"},
          %{
            icon: "❤️",
            label: "Health Monitoring",
            path: "/adapters/health",
            description: "System health"
          },
          %{
            icon: "🔄",
            label: "Migration Management",
            path: "/migrations",
            description: "Data migration"
          },
          %{icon: "⚡", label: "Performance Testing", path: "/adapters/test", description: "Benchmarks"}
        ]
      },
      %{
        title: "Enterprise Suite",
        description:
          "Comprehensive business intelligence, financial analysis, risk management, and enterprise consolidation tools.",
        bg_class: "bg-gradient-to-br from-orange-50 to-red-50 from-gray-900 to-orange-900",
        border_class: "border-white/5",
        icon_bg: "bg-gradient-to-br from-orange-600 to-red-600",
        icon_svg: get_icon("chart-bar", "w-8 h-8 text-white"),
        link_class: "text-orange-300 hover:bg-orange-100 hover:bg-orange-800",
        cta_class: "text-orange-600 text-orange-400 hover:text-orange-800 hover:text-orange-300",
        cta_text: "View Analytics",
        main_path: "/enterprise",
        links: [
          %{
            icon: "🏢",
            label: "Business Intelligence",
            path: "/enterprise/consolidation",
            description: "Consolidation"
          },
          %{
            icon: "💰",
            label: "Financial Analytics",
            path: "/enterprise/financial",
            description: "Financial analysis"
          },
          %{
            icon: "📈",
            label: "Revenue Management",
            path: "/hub/enterprise/revenue",
            description: "Revenue tracking"
          },
          %{
            icon: "⚠️",
            label: "Risk Assessment",
            path: "/hub/enterprise/risk",
            description: "Risk management"
          }
        ]
      },
      %{
        title: "Legal Performance",
        description:
          "Advanced case management, compliance monitoring, document analysis, and legal workflow automation.",
        bg_class: "bg-gradient-to-br from-purple-50 to-pink-50 from-gray-900 to-purple-900",
        border_class: "border-white/5",
        icon_bg: "bg-gradient-to-br from-purple-600 to-pink-600",
        icon_svg: get_icon("scale", "w-8 h-8 text-white"),
        link_class: "text-purple-300 hover:bg-purple-100 hover:bg-purple-800",
        cta_class: "text-purple-400 hover:text-purple-800 hover:text-purple-300",
        cta_text: "Legal Dashboard",
        main_path: "/legal/performance",
        links: [
          %{
            icon: "⚖️",
            label: "Case Management",
            path: "/legal/performance",
            description: "Performance analytics"
          },
          %{icon: "📂", label: "Cases", path: "/legal/cases", description: "Case tracking"},
          %{icon: "✅", label: "Compliance", path: "/legal/compliance", description: "Monitoring"},
          %{
            icon: "📄",
            label: "Document Analysis",
            path: "/legal/documents",
            description: "Processing"
          }
        ]
      },
      %{
        title: "AI Agent Hub",
        description:
          "550+ specialized AI agents for LLM management, OSINT operations, tactical coordination, and intelligent automation workflows.",
        bg_class: "bg-gradient-to-br from-cyan-50 to-blue-50 from-gray-900 to-cyan-900",
        border_class: "border-white/5",
        icon_bg: "bg-gradient-to-br from-cyan-600 to-blue-600",
        icon_svg: get_icon("users", "w-8 h-8 text-white"),
        link_class: "text-cyan-700 text-cyan-300 hover:bg-cyan-100 hover:bg-cyan-800",
        cta_class: "text-cyan-600 text-cyan-400 hover:text-cyan-800 hover:text-cyan-300",
        cta_text: "LLM Hub",
        main_path: "/llm",
        links: [
          %{icon: "🤖", label: "LLM Hub", path: "/llm", description: "LLM management"},
          %{icon: "👥", label: "Agent Registry", path: "/hub/agents", description: "550+ agents"},
          %{icon: "✨", label: "AI Assistant", path: "/flowbite-ai", description: "Flowbite AI"},
          %{icon: "📋", label: "Blackboard System", path: "/blackboard", description: "Knowledge"}
        ]
      },
      %{
        title: "Analytics & Monitoring",
        description:
          "100 comprehensive features with real-time dashboards, Chart.js integration, system health monitoring, interactive Livebooks, and CLI tools.",
        bg_class: "bg-gradient-to-br from-teal-50 to-green-50 from-gray-900 to-teal-900",
        border_class: "border-white/5",
        icon_bg: "bg-gradient-to-br from-teal-600 to-green-600",
        icon_svg: get_icon("chart-pie", "w-8 h-8 text-white"),
        link_class: "text-teal-700 text-teal-300 hover:bg-teal-100 hover:bg-teal-800",
        cta_class: "text-teal-600 text-teal-400 hover:text-teal-800 hover:text-teal-300",
        cta_text: "View Analytics",
        main_path: "/analytics/operations",
        links: [
          %{
            icon: "📊",
            label: "100 UI Features",
            path: "/dashboard",
            description: "Complete suite"
          },
          %{icon: "📓", label: "Interactive Livebooks", path: "/analytics/operations", description: "100 notebooks"},
          %{
            icon: "⚡",
            label: "CLI Tools",
            path: "/analytics/latency",
            description: "100 scripts"
          },
          %{icon: "📈", label: "Business Intelligence", path: "/analytics/bi", description: "BI dashboards"}
        ]
      },
      %{
        title: "Due Diligence",
        description:
          "One-click corporate investigations with 157 OSINT sources, deterministic risk scoring, and exportable reports in HTML, PDF, Markdown, and JSON.",
        bg_class: "bg-gradient-to-br from-red-50 to-pink-50 from-gray-900 to-red-900",
        border_class: "border-white/5",
        icon_bg: "bg-gradient-to-br from-red-600 to-pink-600",
        icon_svg: get_icon("shield-check", "w-8 h-8 text-white"),
        link_class: "text-red-300 hover:bg-red-100 hover:bg-red-800",
        cta_class: "text-red-400 hover:text-red-800 hover:text-red-300",
        cta_text: "Start Investigation",
        main_path: "/corporate-dd",
        links: [
          %{
            icon: "🔍",
            label: "Quick Investigate",
            path: "/hub/dd/investigate",
            description: "One-click DD"
          },
          %{
            icon: "🏢",
            label: "Entity Research",
            path: "/hub/dd/entities",
            description: "Company profiles"
          },
          %{
            icon: "🔗",
            label: "Relationship Graph",
            path: "/hub/dd/graph",
            description: "Interactive explorer"
          },
          %{
            icon: "📋",
            label: "Case Management",
            path: "/hub/dd/cases",
            description: "Investigation cases"
          }
        ]
      }
    ]
  end

  defp enterprise_benefits do
    [
      %{
        title: "Intelligence & Insights",
        description: "Advanced OSINT capabilities with 27k+ sources, real-time analysis, and comprehensive reporting.",
        bg_class: "bg-gradient-to-br from-blue-50 to-indigo-50 from-gray-900 to-blue-900",
        border_class: "border-blue-200 border-blue-900",
        icon_bg: "bg-blue-500 bg-blue-600",
        icon_svg: get_icon("search", "w-6 h-6 text-white"),
        check_color: "text-blue-500 text-blue-400",
        features: [
          "27,000+ intelligence sources across Europe",
          "Real-time monitoring and alerts",
          "Advanced analysis and correlation",
          "Comprehensive reporting and visualization"
        ]
      },
      %{
        title: "Scalability & Performance",
        description:
          "Built for enterprise scale with distributed architecture, intelligent caching, and optimized queries.",
        bg_class: "bg-gradient-to-br from-purple-50 to-pink-50 from-gray-900 to-purple-900",
        border_class: "border-purple-200 border-purple-900",
        icon_bg: "bg-purple-500 bg-purple-600",
        icon_svg: get_icon("bolt", "w-6 h-6 text-white"),
        check_color: "text-purple-500 text-purple-400",
        features: [
          "Horizontal scaling for growing workloads",
          "Multi-tier caching strategy",
          "Query optimization and indexing",
          "Real-time streaming processing"
        ]
      },
      %{
        title: "Security & Compliance",
        description: "Enterprise security with encryption, audit logs, GDPR compliance, and role-based access control.",
        bg_class: "bg-gradient-to-br from-green-50 to-teal-50 from-gray-900 to-green-900",
        border_class: "border-green-200 border-green-900",
        icon_bg: "bg-green-500 bg-green-600",
        icon_svg: get_icon("shield-check", "w-6 h-6 text-white"),
        check_color: "text-green-500 text-green-400",
        features: [
          "End-to-end encryption at rest and in transit",
          "Comprehensive audit logging",
          "GDPR and data protection compliance",
          "Role-based access control (RBAC)"
        ]
      },
      %{
        title: "Integration & Extensibility",
        description: "Seamless integration with existing systems through REST APIs, webhooks, and custom adapters.",
        bg_class: "bg-gradient-to-br from-orange-50 to-red-50 from-gray-900 to-orange-900",
        border_class: "border-orange-200 border-orange-900",
        icon_bg: "bg-orange-500 bg-orange-600",
        icon_svg: get_icon("puzzle", "w-6 h-6 text-white"),
        check_color: "text-orange-500 text-orange-400",
        features: [
          "RESTful API for all operations",
          "Webhook integrations for real-time events",
          "Custom storage adapter support",
          "GraphQL API (coming soon)"
        ]
      }
    ]
  end

  # ====================================================================
  # Icon Helper Functions
  # ====================================================================

  # Function head with default argument (required by Elixir)
  defp get_icon(icon_name, class \\ "w-6 h-6")

  defp get_icon("database", class) do
    """
    <svg class="#{class}" fill="currentColor" viewBox="0 0 20 20">
      <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
    </svg>
    """
  end

  defp get_icon("search", class) do
    """
    <svg class="#{class}" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z" />
    </svg>
    """
  end

  defp get_icon("users", class) do
    """
    <svg class="#{class}" fill="currentColor" viewBox="0 0 20 20">
      <path d="M13 6a3 3 0 11-6 0 3 3 0 016 0zM18 8a2 2 0 11-4 0 2 2 0 014 0zM14 15a4 4 0 00-8 0v3h8v-3z" />
    </svg>
    """
  end

  defp get_icon("chart", class) do
    """
    <svg class="#{class}" fill="currentColor" viewBox="0 0 20 20">
      <path d="M2 11a1 1 0 011-1h2a1 1 0 011 1v5a1 1 0 01-1 1H3a1 1 0 01-1-1v-5zM8 7a1 1 0 011-1h2a1 1 0 011 1v9a1 1 0 01-1 1H9a1 1 0 01-1-1V7zM14 4a1 1 0 011-1h2a1 1 0 011 1v12a1 1 0 01-1 1h-2a1 1 0 01-1-1V4z" />
    </svg>
    """
  end

  defp get_icon("chart-bar", class) do
    get_icon("chart", class)
  end

  defp get_icon("shield", class) do
    """
    <svg class="#{class}" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M10 1.944A11.954 11.954 0 012.166 5C2.056 5.649 2 6.319 2 7c0 5.225 3.34 9.67 8 11.317C14.66 16.67 18 12.225 18 7c0-.682-.057-1.35-.166-2.001A11.954 11.954 0 0110 1.944zM11 14a1 1 0 11-2 0 1 1 0 012 0zm0-7a1 1 0 10-2 0v3a1 1 0 102 0V7z" clip-rule="evenodd" />
    </svg>
    """
  end

  defp get_icon("shield-check", class) do
    """
    <svg class="#{class}" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z" />
    </svg>
    """
  end

  defp get_icon("sparkles", class) do
    """
    <svg class="#{class}" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 3v4M3 5h4M6 17v4m-2-2h4m5-16l2.286 6.857L21 12l-5.714 2.143L13 21l-2.286-6.857L5 12l5.714-2.143L13 3z" />
    </svg>
    """
  end

  defp get_icon("scale", class) do
    """
    <svg class="#{class}" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M3 6l3 1m0 0l-3 9a5.002 5.002 0 006.001 0M6 7l3 9M6 7l6-2m6 2l3-1m-3 1l-3 9a5.002 5.002 0 006.001 0M18 7l3 9m-3-9l-6-2m0-2v2m0 16V5m0 16H9m3 0h3" />
    </svg>
    """
  end

  defp get_icon("chart-pie", class) do
    """
    <svg class="#{class}" fill="currentColor" viewBox="0 0 20 20">
      <path d="M2 10a8 8 0 018-8v8h8a8 8 0 11-16 0z" />
      <path d="M12 2.252A8.014 8.014 0 0117.748 8H12V2.252z" />
    </svg>
    """
  end

  defp get_icon("layers", class) do
    """
    <svg class="#{class}" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4" />
    </svg>
    """
  end

  defp get_icon("bolt", class) do
    """
    <svg class="#{class}" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M11.3 1.046A1 1 0 0112 2v5h4a1 1 0 01.82 1.573l-7 10A1 1 0 018 18v-5H4a1 1 0 01-.82-1.573l7-10a1 1 0 011.12-.38z" clip-rule="evenodd" />
    </svg>
    """
  end

  defp get_icon("puzzle", class) do
    """
    <svg class="#{class}" fill="currentColor" viewBox="0 0 20 20">
      <path d="M10 3.5a1.5 1.5 0 013 0V4a1 1 0 001 1h3a1 1 0 011 1v3a1 1 0 01-1 1h-.5a1.5 1.5 0 000 3h.5a1 1 0 011 1v3a1 1 0 01-1 1h-3a1 1 0 01-1-1v-.5a1.5 1.5 0 00-3 0v.5a1 1 0 01-1 1H6a1 1 0 01-1-1v-3a1 1 0 00-1-1h-.5a1.5 1.5 0 010-3H4a1 1 0 001-1V6a1 1 0 011-1h3a1 1 0 001-1v-.5z" />
    </svg>
    """
  end

  defp get_color_class("indigo", "bg"), do: "bg-gradient-to-br from-indigo-600 to-purple-600"
  defp get_color_class("indigo", "text"), do: "text-indigo-400"
  defp get_color_class("green", "bg"), do: "bg-gradient-to-br from-green-600 to-teal-600"
  defp get_color_class("green", "text"), do: "text-green-400"
  defp get_color_class("orange", "bg"), do: "bg-gradient-to-br from-orange-600 to-red-600"
  defp get_color_class("orange", "text"), do: "text-orange-600 text-orange-400"
  defp get_color_class("purple", "bg"), do: "bg-gradient-to-br from-purple-600 to-pink-600"
  defp get_color_class("purple", "text"), do: "text-purple-400"

  # ====================================================================
  # Nine Core Principles Data for Carousel
  # ====================================================================

  defp carousel_principles do
    [
      %{
        id: "blackboard",
        quote: "Sdílená paměť agentů je zákon.",
        sub: "Blackboard drží realitu pohromadě, zbytek je šum.",
        href: "/blackboard",
        img: "/images/landing/blackboard.png",
        aria: "Přejít na Blackboard - sdílenou paměť agentů"
      },
      %{
        id: "agents",
        quote: "Spolupráce před genialitou jednotlivce.",
        sub: "550+ agentů v orchestraci, ne chaos.",
        href: "/hub/agents",
        img: "/images/landing/agents.png",
        aria: "Přejít na Agent Registry - správu agentů"
      },
      %{
        id: "societies",
        quote: "Společnosti agentů, ne chaos procesů.",
        sub: "Koordinované týmy řeší komplexní mise.",
        href: "/societies",
        img: "/images/landing/societies.png",
        aria: "Přejít na Agent Societies - společnosti agentů"
      },
      %{
        id: "analytics",
        quote: "Měř to, co řídíš. Řiď to, co měříš.",
        sub: "Real-time BI dashboards pro každou operaci.",
        href: "/analytics/operations",
        img: "/images/landing/analytics.png",
        aria: "Přejít na Analytics - operační analytiku"
      },
      %{
        id: "adapters",
        quote: "Jeden API povládne všem backendům.",
        sub: "Trait-based storage abstrakce pro svobodu.",
        href: "/adapters",
        img: "/images/landing/adapters.png",
        aria: "Přejít na Adapters - správu adaptérů"
      },
      %{
        id: "swagger",
        quote: "Dokumentace je smlouva, ne omluva.",
        sub: "Živá API spec jako jediný zdroj pravdy.",
        href: "/swaggerui",
        img: "/images/landing/swagger.png",
        aria: "Přejít na Swagger - API dokumentaci"
      },
      %{
        id: "chat",
        quote: "Konverzace je rozhraní, ne dekorace.",
        sub: "Multi-agent chat jako pracovní nástroj.",
        href: "/multi-agent-chat",
        img: "/images/landing/chat.png",
        aria: "Přejít na Multi-Agent Chat"
      },
      %{
        id: "osint",
        quote: "Viditelnost je síla.",
        sub: "Czech legal, EU institutions, 50+ OSINT zdrojů.",
        href: "/osint",
        img: "/images/landing/osint.jpg",
        aria: "Přejít na OSINT - intelligence hub"
      },
      %{
        id: "docs",
        quote: "Bez čitelnosti není udržitelnost.",
        sub: "835+ dokumentů v KNOWLEDGE_INDEX.md.",
        href: "/swaggerui",
        img: "/images/landing/docs.jpg",
        aria: "Přejít na dokumentaci - KNOWLEDGE_INDEX"
      }
    ]
  end

  # ====================================================================
  # Ops Suite Carousel Data and Component
  # ====================================================================

  defp ops_carousel_items do
    [
      %{
        id: "white_ops",
        title: "White Ops",
        subtitle: "Intelligence Gathering",
        description: "Open-source intelligence collection and analysis operations with transparent methodologies.",
        taxonomy: :white,
        classification: :public,
        icon: "⚪",
        href: "/ops?taxonomy=white",
        color_scheme: "gray",
        features: [
          "Public data collection",
          "Open-source analysis",
          "Transparent reporting",
          "Community verification"
        ]
      },
      %{
        id: "gray_ops",
        title: "Gray Ops",
        subtitle: "Reconnaissance & OSINT",
        description: "Advanced reconnaissance operations using sophisticated OSINT techniques and data correlation.",
        taxonomy: :gray,
        classification: :internal,
        icon: "⚫",
        href: "/ops?taxonomy=gray",
        color_scheme: "slate",
        features: [
          "Advanced OSINT techniques",
          "Data correlation analysis",
          "Pattern recognition",
          "Intelligence synthesis"
        ]
      },
      %{
        id: "black_ops",
        title: "Black Ops",
        subtitle: "Covert Operations",
        description: "Highly classified operations with restricted access and advanced security protocols.",
        taxonomy: :black,
        classification: :top_secret,
        icon: "🔒",
        href: "/ops?taxonomy=black",
        color_scheme: "red",
        features: [
          "Classified methodologies",
          "Advanced security protocols",
          "Compartmentalized access",
          "Covert intelligence"
        ]
      },
      %{
        id: "tactical_ops",
        title: "Tactical Ops",
        subtitle: "Field Operations",
        description: "Immediate response operations with real-time coordination and tactical decision support.",
        taxonomy: :tactical,
        classification: :confidential,
        icon: "🎯",
        href: "/ops?taxonomy=tactical",
        color_scheme: "green",
        features: [
          "Real-time coordination",
          "Immediate response protocols",
          "Field operation support",
          "Tactical decision making"
        ]
      },
      %{
        id: "strategic_ops",
        title: "Strategic Ops",
        subtitle: "Long-term Planning",
        description: "Strategic planning operations with comprehensive analysis and long-term coordination frameworks.",
        taxonomy: :strategic,
        classification: :secret,
        icon: "🗺️",
        href: "/ops?taxonomy=strategic",
        color_scheme: "blue",
        features: [
          "Long-term planning",
          "Strategic analysis",
          "Resource coordination",
          "Future scenario modeling"
        ]
      },
      %{
        id: "psychological_ops",
        title: "Psychological Ops",
        subtitle: "Influence Operations",
        description: "Behavioral analysis and influence operations using advanced psychological frameworks.",
        taxonomy: :psychological,
        classification: :secret,
        icon: "🧠",
        href: "/ops?taxonomy=psychological",
        color_scheme: "purple",
        features: [
          "Behavioral analysis",
          "Influence operations",
          "Psychological profiling",
          "Cognitive assessment"
        ]
      },
      %{
        id: "cognitive_ops",
        title: "Cognitive Ops",
        subtitle: "AI & Analysis",
        description: "AI-powered cognitive operations with advanced reasoning and automated decision support.",
        taxonomy: :cognitive,
        classification: :secret,
        icon: "🤖",
        href: "/ops?taxonomy=cognitive",
        color_scheme: "indigo",
        features: [
          "AI-powered analysis",
          "Automated reasoning",
          "Decision support systems",
          "Cognitive modeling"
        ]
      }
    ]
  end

  defp ops_carousel(assigns) do
    ~H"""
    <section class="py-24 bg-gradient-to-br from-gray-900 via-purple-900 to-indigo-900 relative overflow-hidden">
      <!-- Background Pattern -->
      <div class="absolute inset-0 opacity-10">
        <div class="absolute top-0 left-0 w-96 h-96 bg-purple-500 rounded-full blur-3xl"></div>
        <div class="absolute bottom-0 right-0 w-96 h-96 bg-indigo-500 rounded-full blur-3xl"></div>
      </div>

      <div class="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Section Header -->
        <div class="text-center mb-16">
          <h2 class="text-4xl sm:text-5xl lg:text-6xl font-bold text-white mb-6">
            Operations
            <span class="block bg-gradient-to-r from-purple-400 via-pink-400 to-red-400 bg-clip-text text-transparent">
              Taxonomy
            </span>
          </h2>
          <p class="text-xl text-white/90 max-w-3xl mx-auto leading-relaxed">
            Comprehensive operational framework spanning the full spectrum from open intelligence to classified operations
          </p>
        </div>
        
    <!-- Ops Carousel Container -->
        <div class="relative" data-carousel="slide" id="ops-carousel">
          <!-- Carousel Wrapper -->
          <div class="relative h-[500px] overflow-hidden rounded-3xl shadow-2xl bg-white/5 backdrop-blur-lg border border-white/10">
            <%= for {item, index} <- Enum.with_index(@items) do %>
              <div
                class={[
                  "duration-700 ease-in-out absolute inset-0 transition-all transform",
                  if(index == 0, do: "block", else: "hidden")
                ]}
                data-carousel-item={if index == 0, do: "active", else: ""}
              >
                <!-- Slide Content -->
                <div class="grid grid-cols-1 lg:grid-cols-2 h-full">
                  <!-- Content Column -->
                  <div class="flex flex-col justify-center p-8 lg:p-12 bg-white/10 backdrop-blur-md">
                    <!-- Classification Badge -->
                    <div class="flex items-center space-x-3 mb-6">
                      <span class={[
                        "inline-flex items-center px-3 py-1 rounded-full text-xs font-bold",
                        get_classification_badge_classes(item.classification)
                      ]}>
                        {get_classification_icon(item.classification)} {String.upcase(to_string(item.classification))}
                      </span>
                      <span class={[
                        "inline-flex items-center px-3 py-1 rounded-full text-xs font-bold",
                        get_taxonomy_badge_classes(item.taxonomy)
                      ]}>
                        {item.icon} {String.upcase(to_string(item.taxonomy))}
                      </span>
                    </div>
                    
    <!-- Title -->
                    <h3 class="text-4xl lg:text-5xl font-bold text-white mb-4 leading-tight">
                      {item.title}
                    </h3>
                    
    <!-- Subtitle -->
                    <p class="text-xl text-purple-200 mb-6 font-medium">
                      {item.subtitle}
                    </p>
                    
    <!-- Description -->
                    <p class="text-lg text-white/80 mb-8 leading-relaxed">
                      {item.description}
                    </p>
                    
    <!-- Features List -->
                    <div class="grid grid-cols-1 sm:grid-cols-2 gap-3 mb-8">
                      <%= for feature <- item.features do %>
                        <div class="flex items-center text-white/90">
                          <.icon name="hero-check-circle" class="w-5 h-5 mr-2 text-green-400" />
                          <span class="text-sm">{feature}</span>
                        </div>
                      <% end %>
                    </div>
                    
    <!-- CTA Button -->
                    <.link
                      navigate={item.href}
                      class={[
                        "inline-flex items-center justify-center px-6 py-3 text-base font-semibold text-white rounded-xl shadow-lg transform hover:scale-105 transition-all duration-300 focus:ring-4 focus:ring-white/20 focus:outline-none",
                        get_cta_button_classes(item.color_scheme)
                      ]}
                    >
                      Explore {item.title}
                      <.icon name="hero-arrow-right" class="w-5 h-5 ml-2" />
                    </.link>
                  </div>
                  
    <!-- Visual Column -->
                  <div class={[
                    "relative overflow-hidden flex items-center justify-center",
                    get_visual_bg_classes(item.color_scheme)
                  ]}>
                    <!-- Large Icon Display -->
                    <div class="text-9xl opacity-20 text-white">
                      {item.icon}
                    </div>
                    
    <!-- Overlay Pattern -->
                    <div class="absolute inset-0 bg-gradient-to-t from-black/40 to-transparent"></div>
                    
    <!-- Floating Elements -->
                    <div class="absolute top-8 right-8 w-16 h-16 bg-white/10 rounded-full blur-xl"></div>
                    <div class="absolute bottom-8 left-8 w-24 h-24 bg-white/5 rounded-full blur-2xl"></div>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
          
    <!-- Slider Indicators -->
          <div
            class="absolute z-30 flex -translate-x-1/2 bottom-8 left-1/2 space-x-3"
            role="group"
            aria-label="Ops carousel pagination"
          >
            <%= for {_item, index} <- Enum.with_index(@items) do %>
              <button
                type="button"
                class={
                  "w-3 h-3 rounded-full transition-all duration-300 focus:ring-4 focus:ring-white/50 focus:outline-none " <>
                    if index == 0 do
                      "bg-white"
                    else
                      "bg-white/30 hover:bg-white/60"
                    end
                }
                aria-current={if index == 0, do: "true", else: "false"}
                aria-label={"Ops slide #{index + 1}"}
                data-carousel-slide-to={index}
              >
              </button>
            <% end %>
          </div>
          
    <!-- Slider Controls -->
          <button
            type="button"
            class="absolute top-0 start-0 z-30 flex items-center justify-center h-full px-4 cursor-pointer group focus:outline-none focus:ring-4 focus:ring-white/20"
            data-carousel-prev
            aria-label="Previous ops slide"
          >
            <span class="inline-flex items-center justify-center w-10 h-10 rounded-full bg-white/20 group-hover:bg-white/30 backdrop-blur-sm">
              <.icon name="hero-chevron-left" class="w-6 h-6 text-white" />
              <span class="sr-only">Previous</span>
            </span>
          </button>

          <button
            type="button"
            class="absolute top-0 end-0 z-30 flex items-center justify-center h-full px-4 cursor-pointer group focus:outline-none focus:ring-4 focus:ring-white/20"
            data-carousel-next
            aria-label="Next ops slide"
          >
            <span class="inline-flex items-center justify-center w-10 h-10 rounded-full bg-white/20 group-hover:bg-white/30 backdrop-blur-sm">
              <.icon name="hero-chevron-right" class="w-6 h-6 text-white" />
              <span class="sr-only">Next</span>
            </span>
          </button>
        </div>
        
    <!-- Navigation Hint -->
        <div class="mt-8 text-center">
          <p class="text-sm text-white/60">
            <kbd class="px-2 py-1 text-xs font-semibold text-gray-200 bg-white/20 border border-white/30 rounded-lg backdrop-blur-sm">
              ←
            </kbd>
            <kbd class="px-2 py-1 text-xs font-semibold text-gray-200 bg-white/20 border border-white/30 rounded-lg backdrop-blur-sm">
              →
            </kbd>
            Navigate through operational categories
          </p>
        </div>
      </div>
    </section>
    """
  end

  # Helper functions for Ops carousel styling
  defp get_classification_badge_classes(:public), do: "bg-green-500/20 text-green-300 border border-green-400/30"
  defp get_classification_badge_classes(:internal), do: "bg-blue-500/20 text-blue-300 border border-blue-400/30"

  defp get_classification_badge_classes(:confidential),
    do: "bg-yellow-500/20 text-yellow-300 border border-yellow-400/30"

  defp get_classification_badge_classes(:secret), do: "bg-orange-500/20 text-orange-300 border border-orange-400/30"
  defp get_classification_badge_classes(:top_secret), do: "bg-red-500/20 text-red-300 border border-red-400/30"

  defp get_taxonomy_badge_classes(:white), do: "bg-gray-500/20 text-gray-300 border border-gray-400/30"
  defp get_taxonomy_badge_classes(:gray), do: "bg-slate-500/20 text-slate-300 border border-slate-400/30"
  defp get_taxonomy_badge_classes(:tactical), do: "bg-green-500/20 text-green-300 border border-green-400/30"
  defp get_taxonomy_badge_classes(:strategic), do: "bg-blue-500/20 text-blue-300 border border-blue-400/30"
  defp get_taxonomy_badge_classes(:psychological), do: "bg-purple-500/20 text-purple-300 border border-purple-400/30"
  defp get_taxonomy_badge_classes(:cognitive), do: "bg-indigo-500/20 text-indigo-300 border border-indigo-400/30"
  defp get_taxonomy_badge_classes(:black), do: "bg-red-500/20 text-red-300 border border-red-400/30"

  defp get_classification_icon(:public), do: "🌐"
  defp get_classification_icon(:internal), do: "🏢"
  defp get_classification_icon(:confidential), do: "🔐"
  defp get_classification_icon(:secret), do: "🔒"
  defp get_classification_icon(:top_secret), do: "🚫"

  defp get_cta_button_classes("gray"),
    do: "bg-gradient-to-r from-gray-600 to-slate-600 hover:from-gray-700 hover:to-slate-700"

  defp get_cta_button_classes("slate"),
    do: "bg-gradient-to-r from-slate-600 to-gray-600 hover:from-slate-700 hover:to-gray-700"

  defp get_cta_button_classes("red"),
    do: "bg-gradient-to-r from-red-600 to-rose-600 hover:from-red-700 hover:to-rose-700"

  defp get_cta_button_classes("green"),
    do: "bg-gradient-to-r from-green-600 to-emerald-600 hover:from-green-700 hover:to-emerald-700"

  defp get_cta_button_classes("blue"),
    do: "bg-gradient-to-r from-blue-600 to-cyan-600 hover:from-blue-700 hover:to-cyan-700"

  defp get_cta_button_classes("purple"),
    do: "bg-gradient-to-r from-purple-600 to-violet-600 hover:from-purple-700 hover:to-violet-700"

  defp get_cta_button_classes("indigo"),
    do: "bg-gradient-to-r from-indigo-600 to-blue-600 hover:from-indigo-700 hover:to-blue-700"

  defp get_visual_bg_classes("gray"), do: "bg-gradient-to-br from-gray-700 to-slate-800"
  defp get_visual_bg_classes("slate"), do: "bg-gradient-to-br from-slate-700 to-gray-800"
  defp get_visual_bg_classes("red"), do: "bg-gradient-to-br from-red-700 to-rose-800"
  defp get_visual_bg_classes("green"), do: "bg-gradient-to-br from-green-700 to-emerald-800"
  defp get_visual_bg_classes("blue"), do: "bg-gradient-to-br from-blue-700 to-cyan-800"
  defp get_visual_bg_classes("purple"), do: "bg-gradient-to-br from-purple-700 to-violet-800"
  defp get_visual_bg_classes("indigo"), do: "bg-gradient-to-br from-indigo-700 to-blue-800"
end
