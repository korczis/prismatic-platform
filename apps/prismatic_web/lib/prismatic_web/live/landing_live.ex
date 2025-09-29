defmodule PrismaticWeb.LandingLive do
  @moduledoc """
  Modern, beautiful landing page for Prismatic Platform showcasing the complete ecosystem.

  Features:
  - Stunning hero section with advanced Flowbite design
  - Interactive feature showcases with smooth animations
  - Real-time metrics and system status monitoring
  - Comprehensive platform capabilities presentation
  - Mobile-first responsive design with accessibility
  - Glass morphism effects and modern gradients
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:current_page, :home)
      |> assign(:page_title, "Prismatic Platform - Next-Generation Intelligence & Storage")
      |> assign(:hero_index, 0)
      |> assign(:feature_index, 0)
      |> assign(:stats_animated, false)

    {:ok, socket}
  end

  @impl true
  def handle_event("navigate_to", %{"path" => path}, socket) do
    {:noreply, push_navigate(socket, to: path)}
  end

  @impl true
  def handle_event("animate_stats", _params, socket) do
    {:noreply, assign(socket, :stats_animated, true)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-slate-50 via-blue-50 to-indigo-100 dark:from-gray-900 dark:via-slate-800 dark:to-indigo-900">
      <!-- Modern Hero Section -->
      <section class="relative min-h-screen flex items-center justify-center overflow-hidden">
        <!-- Animated Background -->
        <div class="absolute inset-0 bg-gradient-to-br from-indigo-600 via-purple-700 to-blue-800">
        </div>
        <div class="absolute inset-0 bg-black/20"></div>
        
    <!-- Floating Elements for Visual Interest -->
        <div class="absolute top-20 left-20 w-72 h-72 bg-white/10 rounded-full blur-3xl animate-pulse">
        </div>
        <div class="absolute bottom-20 right-20 w-96 h-96 bg-purple-500/20 rounded-full blur-3xl animate-pulse delay-1000">
        </div>
        
    <!-- Hero Content -->
        <div class="relative z-10 max-w-6xl mx-auto text-center px-6 sm:px-8 lg:px-12 py-20">
          <!-- Main Hero -->
          <div class="mb-8">
            <div class="inline-flex items-center justify-center w-20 h-20 bg-white/20 backdrop-blur-md rounded-2xl border border-white/30 shadow-2xl mb-8">
              <svg class="w-10 h-10 text-white" fill="currentColor" viewBox="0 0 20 20">
                <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
              </svg>
            </div>
          </div>

          <h1 class="text-5xl md:text-7xl lg:text-8xl font-black text-white mb-8 leading-tight tracking-tight">
            Prismatic
            <span class="block bg-gradient-to-r from-cyan-400 via-purple-400 to-pink-400 bg-clip-text text-transparent">
              Platform
            </span>
          </h1>

          <p class="text-xl md:text-3xl text-white/90 mb-12 max-w-4xl mx-auto leading-relaxed font-light">
            Next-generation intelligence platform combining unified storage, OSINT capabilities,
            enterprise analytics, and AI-powered automation in one powerful ecosystem.
          </p>
          
    <!-- CTA Buttons -->
          <div class="flex flex-col sm:flex-row gap-6 justify-center items-center mb-16">
            <.link
              navigate="/dashboard"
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
              navigate="/osint"
              class="group inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-indigo-600 bg-white/90 hover:bg-white rounded-2xl shadow-2xl backdrop-blur-md transform hover:scale-105 transition-all duration-300"
            >
              <svg
                class="w-6 h-6 mr-3 group-hover:scale-110 transition-transform"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
              </svg>
              Start Investigation
            </.link>
          </div>
          
    <!-- Feature Highlights -->
          <div class="grid grid-cols-2 md:grid-cols-4 gap-6 text-white/80 text-sm">
            <div class="flex flex-col items-center space-y-2">
              <div class="w-12 h-12 bg-white/20 rounded-xl flex items-center justify-center backdrop-blur-md">
                <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
                </svg>
              </div>
              <span class="font-medium">6+ Storage Backends</span>
            </div>

            <div class="flex flex-col items-center space-y-2">
              <div class="w-12 h-12 bg-white/20 rounded-xl flex items-center justify-center backdrop-blur-md">
                <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
              </div>
              <span class="font-medium">27k+ OSINT Sources</span>
            </div>

            <div class="flex flex-col items-center space-y-2">
              <div class="w-12 h-12 bg-white/20 rounded-xl flex items-center justify-center backdrop-blur-md">
                <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M13 6a3 3 0 11-6 0 3 3 0 016 0zM18 8a2 2 0 11-4 0 2 2 0 014 0zM14 15a4 4 0 00-8 0v3h8v-3z" />
                </svg>
              </div>
              <span class="font-medium">15+ AI Agents</span>
            </div>

            <div class="flex flex-col items-center space-y-2">
              <div class="w-12 h-12 bg-white/20 rounded-xl flex items-center justify-center backdrop-blur-md">
                <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M2 11a1 1 0 011-1h2a1 1 0 011 1v5a1 1 0 01-1 1H3a1 1 0 01-1-1v-5zM8 7a1 1 0 011-1h2a1 1 0 011 1v9a1 1 0 01-1 1H9a1 1 0 01-1-1V7zM14 4a1 1 0 011-1h2a1 1 0 011 1v12a1 1 0 01-1 1h-2a1 1 0 01-1-1V4z" />
                </svg>
              </div>
              <span class="font-medium">Real-time Analytics</span>
            </div>
          </div>
        </div>
        
    <!-- Scroll Indicator -->
        <div class="absolute bottom-8 left-1/2 transform -translate-x-1/2 animate-bounce">
          <svg class="w-6 h-6 text-white/60" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M19 14l-7 7m0 0l-7-7m7 7V3"
            />
          </svg>
        </div>
      </section>
      
    <!-- Platform Capabilities Section -->
      <section class="py-24 bg-white dark:bg-gray-900">
        <div class="max-w-7xl mx-auto px-6 sm:px-8 lg:px-12">
          <div class="text-center mb-20">
            <h2 class="text-4xl md:text-6xl font-bold text-gray-900 dark:text-white mb-6">
              Complete Intelligence
              <span class="block text-indigo-600 dark:text-indigo-400">Ecosystem</span>
            </h2>
            <p class="text-xl text-gray-600 dark:text-gray-300 max-w-3xl mx-auto">
              From storage infrastructure to intelligence gathering, enterprise analytics to legal performance -
              everything you need in one unified platform.
            </p>
          </div>
          
    <!-- Capability Cards Grid -->
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-8">
            <!-- OSINT Intelligence Hub -->
            <div class="group bg-gradient-to-br from-emerald-50 to-teal-50 dark:from-gray-800 dark:to-emerald-900 rounded-2xl p-8 border border-gray-200 dark:border-gray-700 shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300">
              <div class="w-16 h-16 bg-gradient-to-br from-emerald-600 to-teal-600 rounded-2xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
              </div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-4">
                OSINT Intelligence Hub
              </h3>
              <p class="text-gray-600 dark:text-gray-300 mb-6">
                Advanced intelligence gathering with 27k+ European sources, comprehensive analysis tools, and real-time monitoring.
              </p>
              
    <!-- OSINT Feature Links -->
              <div class="space-y-3 mb-6">
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🔍 Intelligence Hub</span>
                  <span class="text-xs">Main operations center</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint/eu/providers"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🇪🇺 EU OSINT Providers</span>
                  <span class="text-xs">27k European sources</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint/graph"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>📊 Graph Visualization</span>
                  <span class="text-xs">Maltego-style graphs</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint/analyze"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>⚡ Analysis Hub</span>
                  <span class="text-xs">Intelligence analysis tools</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint/reports"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>📋 Reports Center</span>
                  <span class="text-xs">Comprehensive reports</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint/email"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>✉️ Email Investigation</span>
                  <span class="text-xs">Email-to-profile analysis</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint/darkweb"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🕸️ Dark Web Monitoring</span>
                  <span class="text-xs">Dark web intelligence</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint/czech-legal"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>⚖️ Czech Legal OSINT</span>
                  <span class="text-xs">Czech Republic legal intelligence</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint/breach"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🚨 Breach Detection</span>
                  <span class="text-xs">Security breach analysis</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/osint/social"
                  class="w-full text-left px-3 py-2 text-sm text-emerald-700 dark:text-emerald-300 hover:bg-emerald-100 dark:hover:bg-emerald-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>📱 Social Intelligence</span>
                  <span class="text-xs">Social media OSINT</span>
                </button>
              </div>

              <button
                phx-click="navigate_to"
                phx-value-path="/osint"
                class="inline-flex items-center text-emerald-600 dark:text-emerald-400 font-semibold hover:text-emerald-800 dark:hover:text-emerald-300 transition-colors"
              >
                Explore All OSINT Features
                <svg class="w-4 h-4 ml-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5l7 7-7 7"
                  />
                </svg>
              </button>
            </div>
            <!-- Storage Ecosystem -->
            <div class="group bg-gradient-to-br from-indigo-50 to-purple-50 dark:from-gray-800 dark:to-indigo-900 rounded-2xl p-8 border border-gray-200 dark:border-gray-700 shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300">
              <div class="w-16 h-16 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-2xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
                </svg>
              </div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-4">Storage Ecosystem</h3>
              <p class="text-gray-600 dark:text-gray-300 mb-6">
                Unified abstraction layer supporting 6+ storage backends with seamless migration and type-safe APIs.
              </p>
              
    <!-- Storage Feature Links -->
              <div class="space-y-3 mb-6">
                <button
                  phx-click="navigate_to"
                  phx-value-path="/adapters"
                  class="w-full text-left px-3 py-2 text-sm text-indigo-700 dark:text-indigo-300 hover:bg-indigo-100 dark:hover:bg-indigo-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🔧 Unified API</span>
                  <span class="text-xs">All storage adapters</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/adapters/health"
                  class="w-full text-left px-3 py-2 text-sm text-indigo-700 dark:text-indigo-300 hover:bg-indigo-100 dark:hover:bg-indigo-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>❤️ Health Monitoring</span>
                  <span class="text-xs">System health checks</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/migrations"
                  class="w-full text-left px-3 py-2 text-sm text-indigo-700 dark:text-indigo-300 hover:bg-indigo-100 dark:hover:bg-indigo-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🔄 Migration Management</span>
                  <span class="text-xs">Seamless data migration</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/adapters/test"
                  class="w-full text-left px-3 py-2 text-sm text-indigo-700 dark:text-indigo-300 hover:bg-indigo-100 dark:hover:bg-indigo-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>⚡ Performance Testing</span>
                  <span class="text-xs">Adapter benchmarks</span>
                </button>
              </div>

              <div class="flex flex-wrap gap-2 mb-6">
                <span class="px-3 py-1 bg-indigo-100 dark:bg-indigo-800 text-indigo-800 dark:text-indigo-200 text-xs font-medium rounded-full">
                  ETS
                </span>
                <span class="px-3 py-1 bg-indigo-100 dark:bg-indigo-800 text-indigo-800 dark:text-indigo-200 text-xs font-medium rounded-full">
                  PostgreSQL
                </span>
                <span class="px-3 py-1 bg-indigo-100 dark:bg-indigo-800 text-indigo-800 dark:text-indigo-200 text-xs font-medium rounded-full">
                  Meilisearch
                </span>
                <span class="px-3 py-1 bg-indigo-100 dark:bg-indigo-800 text-indigo-800 dark:text-indigo-200 text-xs font-medium rounded-full">
                  KuzuDB
                </span>
              </div>
              <button
                phx-click="navigate_to"
                phx-value-path="/adapters"
                class="inline-flex items-center text-indigo-600 dark:text-indigo-400 font-semibold hover:text-indigo-800 dark:hover:text-indigo-300 transition-colors"
              >
                Explore Adapters
                <svg class="w-4 h-4 ml-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5l7 7-7 7"
                  />
                </svg>
              </button>
            </div>
            
    <!-- Enterprise Suite -->
            <div class="group bg-gradient-to-br from-orange-50 to-red-50 dark:from-gray-800 dark:to-orange-900 rounded-2xl p-8 border border-gray-200 dark:border-gray-700 shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300">
              <div class="w-16 h-16 bg-gradient-to-br from-orange-600 to-red-600 rounded-2xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M2 11a1 1 0 011-1h2a1 1 0 011 1v5a1 1 0 01-1 1H3a1 1 0 01-1-1v-5zM8 7a1 1 0 011-1h2a1 1 0 011 1v9a1 1 0 01-1 1H9a1 1 0 01-1-1V7zM14 4a1 1 0 011-1h2a1 1 0 011 1v12a1 1 0 01-1 1h-2a1 1 0 01-1-1V4z" />
                </svg>
              </div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-4">Enterprise Suite</h3>
              <p class="text-gray-600 dark:text-gray-300 mb-6">
                Comprehensive business intelligence, financial analysis, risk management, and enterprise consolidation tools.
              </p>
              
    <!-- Enterprise Feature Links -->
              <div class="space-y-3 mb-6">
                <button
                  phx-click="navigate_to"
                  phx-value-path="/enterprise/consolidation"
                  class="w-full text-left px-3 py-2 text-sm text-orange-700 dark:text-orange-300 hover:bg-orange-100 dark:hover:bg-orange-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🏢 Business Intelligence</span>
                  <span class="text-xs">Enterprise consolidation</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/enterprise/financial"
                  class="w-full text-left px-3 py-2 text-sm text-orange-700 dark:text-orange-300 hover:bg-orange-100 dark:hover:bg-orange-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>💰 Financial Analytics</span>
                  <span class="text-xs">Advanced financial analysis</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/enterprise/revenue"
                  class="w-full text-left px-3 py-2 text-sm text-orange-700 dark:text-orange-300 hover:bg-orange-100 dark:hover:bg-orange-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>📈 Revenue Management</span>
                  <span class="text-xs">Revenue tracking & forecasting</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/enterprise/risk"
                  class="w-full text-left px-3 py-2 text-sm text-orange-700 dark:text-orange-300 hover:bg-orange-100 dark:hover:bg-orange-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>⚠️ Risk Assessment</span>
                  <span class="text-xs">Risk management tools</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/enterprise/market"
                  class="w-full text-left px-3 py-2 text-sm text-orange-700 dark:text-orange-300 hover:bg-orange-100 dark:hover:bg-orange-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🎯 Market Analysis</span>
                  <span class="text-xs">Market intelligence</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/enterprise/dependencies"
                  class="w-full text-left px-3 py-2 text-sm text-orange-700 dark:text-orange-300 hover:bg-orange-100 dark:hover:bg-orange-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🔗 Dependencies</span>
                  <span class="text-xs">Dependency management</span>
                </button>
              </div>

              <div class="flex flex-wrap gap-2 mb-6">
                <span class="px-3 py-1 bg-orange-100 dark:bg-orange-800 text-orange-800 dark:text-orange-200 text-xs font-medium rounded-full">
                  BI Analytics
                </span>
                <span class="px-3 py-1 bg-orange-100 dark:bg-orange-800 text-orange-800 dark:text-orange-200 text-xs font-medium rounded-full">
                  Risk Management
                </span>
                <span class="px-3 py-1 bg-orange-100 dark:bg-orange-800 text-orange-800 dark:text-orange-200 text-xs font-medium rounded-full">
                  Financial Analysis
                </span>
              </div>
              <button
                phx-click="navigate_to"
                phx-value-path="/enterprise"
                class="inline-flex items-center text-orange-600 dark:text-orange-400 font-semibold hover:text-orange-800 dark:hover:text-orange-300 transition-colors"
              >
                View Analytics
                <svg class="w-4 h-4 ml-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5l7 7-7 7"
                  />
                </svg>
              </button>
            </div>
            
    <!-- Legal Performance -->
            <div class="group bg-gradient-to-br from-purple-50 to-pink-50 dark:from-gray-800 dark:to-purple-900 rounded-2xl p-8 border border-gray-200 dark:border-gray-700 shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300">
              <div class="w-16 h-16 bg-gradient-to-br from-purple-600 to-pink-600 rounded-2xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9 2a1 1 0 000 2h2a1 1 0 100-2H9z" />
                  <path
                    fill-rule="evenodd"
                    d="M4 5a2 2 0 012-2v1a1 1 0 001 1h6a1 1 0 001-1V3a2 2 0 012 2v6a2 2 0 01-2 2H6a2 2 0 01-2-2V5zm3 4a1 1 0 000 2h.01a1 1 0 100-2H7zm3 0a1 1 0 000 2h3a1 1 0 100-2h-3z"
                    clip-rule="evenodd"
                  />
                </svg>
              </div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-4">Legal Performance</h3>
              <p class="text-gray-600 dark:text-gray-300 mb-6">
                Advanced case management, compliance monitoring, document analysis, and legal workflow automation.
              </p>
              
    <!-- Legal Feature Links -->
              <div class="space-y-3 mb-6">
                <button
                  phx-click="navigate_to"
                  phx-value-path="/legal/performance"
                  class="w-full text-left px-3 py-2 text-sm text-purple-700 dark:text-purple-300 hover:bg-purple-100 dark:hover:bg-purple-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>⚖️ Case Management</span>
                  <span class="text-xs">Legal performance analytics</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/legal/cases"
                  class="w-full text-left px-3 py-2 text-sm text-purple-700 dark:text-purple-300 hover:bg-purple-100 dark:hover:bg-purple-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>📂 Cases</span>
                  <span class="text-xs">Case tracking & management</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/legal/compliance"
                  class="w-full text-left px-3 py-2 text-sm text-purple-700 dark:text-purple-300 hover:bg-purple-100 dark:hover:bg-purple-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>✅ Compliance</span>
                  <span class="text-xs">Compliance monitoring</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/legal/documents"
                  class="w-full text-left px-3 py-2 text-sm text-purple-700 dark:text-purple-300 hover:bg-purple-100 dark:hover:bg-purple-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>📄 Document Analysis</span>
                  <span class="text-xs">Legal document processing</span>
                </button>
              </div>

              <div class="flex flex-wrap gap-2 mb-6">
                <span class="px-3 py-1 bg-purple-100 dark:bg-purple-800 text-purple-800 dark:text-purple-200 text-xs font-medium rounded-full">
                  Case Management
                </span>
                <span class="px-3 py-1 bg-purple-100 dark:bg-purple-800 text-purple-800 dark:text-purple-200 text-xs font-medium rounded-full">
                  Compliance
                </span>
                <span class="px-3 py-1 bg-purple-100 dark:bg-purple-800 text-purple-800 dark:text-purple-200 text-xs font-medium rounded-full">
                  Document Analysis
                </span>
              </div>
              <button
                phx-click="navigate_to"
                phx-value-path="/legal/performance"
                class="inline-flex items-center text-purple-600 dark:text-purple-400 font-semibold hover:text-purple-800 dark:hover:text-purple-300 transition-colors"
              >
                Legal Dashboard
                <svg class="w-4 h-4 ml-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5l7 7-7 7"
                  />
                </svg>
              </button>
            </div>
            
    <!-- AI Agent Hub -->
            <div class="group bg-gradient-to-br from-cyan-50 to-blue-50 dark:from-gray-800 dark:to-cyan-900 rounded-2xl p-8 border border-gray-200 dark:border-gray-700 shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300">
              <div class="w-16 h-16 bg-gradient-to-br from-cyan-600 to-blue-600 rounded-2xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M13 6a3 3 0 11-6 0 3 3 0 016 0zM18 8a2 2 0 11-4 0 2 2 0 014 0zM14 15a4 4 0 00-8 0v3h8v-3z" />
                </svg>
              </div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-4">AI Agent Hub</h3>
              <p class="text-gray-600 dark:text-gray-300 mb-6">
                15+ specialized AI agents for LLM management, conversation systems, and intelligent automation workflows.
              </p>
              
    <!-- AI Agent Feature Links -->
              <div class="space-y-3 mb-6">
                <button
                  phx-click="navigate_to"
                  phx-value-path="/llm"
                  class="w-full text-left px-3 py-2 text-sm text-cyan-700 dark:text-cyan-300 hover:bg-cyan-100 dark:hover:bg-cyan-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🤖 LLM Hub</span>
                  <span class="text-xs">LLM management & chat</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/agents"
                  class="w-full text-left px-3 py-2 text-sm text-cyan-700 dark:text-cyan-300 hover:bg-cyan-100 dark:hover:bg-cyan-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>👥 Agent Registry</span>
                  <span class="text-xs">Agent directory & management</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/flowbite-ai"
                  class="w-full text-left px-3 py-2 text-sm text-cyan-700 dark:text-cyan-300 hover:bg-cyan-100 dark:hover:bg-cyan-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>✨ AI Assistant</span>
                  <span class="text-xs">Flowbite AI integration</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/blackboard"
                  class="w-full text-left px-3 py-2 text-sm text-cyan-700 dark:text-cyan-300 hover:bg-cyan-100 dark:hover:bg-cyan-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>📋 Blackboard System</span>
                  <span class="text-xs">Knowledge management</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/ide"
                  class="w-full text-left px-3 py-2 text-sm text-cyan-700 dark:text-cyan-300 hover:bg-cyan-100 dark:hover:bg-cyan-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>💻 IDE Workspace</span>
                  <span class="text-xs">Smalltalk-like IDE</span>
                </button>
              </div>

              <div class="flex flex-wrap gap-2 mb-6">
                <span class="px-3 py-1 bg-cyan-100 dark:bg-cyan-800 text-cyan-800 dark:text-cyan-200 text-xs font-medium rounded-full">
                  15+ Agents
                </span>
                <span class="px-3 py-1 bg-cyan-100 dark:bg-cyan-800 text-cyan-800 dark:text-cyan-200 text-xs font-medium rounded-full">
                  LLM Management
                </span>
                <span class="px-3 py-1 bg-cyan-100 dark:bg-cyan-800 text-cyan-800 dark:text-cyan-200 text-xs font-medium rounded-full">
                  Automation
                </span>
              </div>
              <button
                phx-click="navigate_to"
                phx-value-path="/llm"
                class="inline-flex items-center text-cyan-600 dark:text-cyan-400 font-semibold hover:text-cyan-800 dark:hover:text-cyan-300 transition-colors"
              >
                LLM Hub
                <svg class="w-4 h-4 ml-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5l7 7-7 7"
                  />
                </svg>
              </button>
            </div>
            
    <!-- Analytics & Monitoring -->
            <div class="group bg-gradient-to-br from-teal-50 to-green-50 dark:from-gray-800 dark:to-teal-900 rounded-2xl p-8 border border-gray-200 dark:border-gray-700 shadow-lg hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-300">
              <div class="w-16 h-16 bg-gradient-to-br from-teal-600 to-green-600 rounded-2xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M2 10a8 8 0 018-8v8h8a8 8 0 11-16 0z" />
                  <path d="M12 2.252A8.014 8.014 0 0117.748 8H12V2.252z" />
                </svg>
              </div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-4">
                Analytics & Monitoring
              </h3>
              <p class="text-gray-600 dark:text-gray-300 mb-6">
                Real-time dashboards with Chart.js integration, system health monitoring, and comprehensive telemetry.
              </p>
              
    <!-- Analytics Feature Links -->
              <div class="space-y-3 mb-6">
                <button
                  phx-click="navigate_to"
                  phx-value-path="/analytics/operations"
                  class="w-full text-left px-3 py-2 text-sm text-teal-700 dark:text-teal-300 hover:bg-teal-100 dark:hover:bg-teal-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>📊 Operations Analytics</span>
                  <span class="text-xs">Performance metrics</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/system/cpu"
                  class="w-full text-left px-3 py-2 text-sm text-teal-700 dark:text-teal-300 hover:bg-teal-100 dark:hover:bg-teal-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>🖥️ System Health</span>
                  <span class="text-xs">CPU, memory, storage</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/analytics/latency"
                  class="w-full text-left px-3 py-2 text-sm text-teal-700 dark:text-teal-300 hover:bg-teal-100 dark:hover:bg-teal-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>⚡ Performance Monitoring</span>
                  <span class="text-xs">Latency analysis</span>
                </button>
                <button
                  phx-click="navigate_to"
                  phx-value-path="/analytics/bi"
                  class="w-full text-left px-3 py-2 text-sm text-teal-700 dark:text-teal-300 hover:bg-teal-100 dark:hover:bg-teal-800 rounded-lg transition-colors flex items-center justify-between"
                >
                  <span>📈 Business Intelligence</span>
                  <span class="text-xs">BI dashboards</span>
                </button>
              </div>

              <div class="flex flex-wrap gap-2 mb-6">
                <span class="px-3 py-1 bg-teal-100 dark:bg-teal-800 text-teal-800 dark:text-teal-200 text-xs font-medium rounded-full">
                  Real-time Charts
                </span>
                <span class="px-3 py-1 bg-teal-100 dark:bg-teal-800 text-teal-800 dark:text-teal-200 text-xs font-medium rounded-full">
                  System Health
                </span>
                <span class="px-3 py-1 bg-teal-100 dark:bg-teal-800 text-teal-800 dark:text-teal-200 text-xs font-medium rounded-full">
                  Telemetry
                </span>
              </div>
              <button
                phx-click="navigate_to"
                phx-value-path="/analytics/operations"
                class="inline-flex items-center text-teal-600 dark:text-teal-400 font-semibold hover:text-teal-800 dark:hover:text-teal-300 transition-colors"
              >
                View Analytics
                <svg class="w-4 h-4 ml-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5l7 7-7 7"
                  />
                </svg>
              </button>
            </div>
          </div>
        </div>
      </section>
      
    <!-- Performance Stats Section -->
      <section class="py-24 bg-gradient-to-br from-slate-50 via-blue-50 to-indigo-100 dark:from-gray-900 dark:via-slate-800 dark:to-indigo-900">
        <div class="max-w-7xl mx-auto px-6 sm:px-8 lg:px-12">
          <div class="text-center mb-20">
            <h2 class="text-4xl md:text-6xl font-bold text-gray-900 dark:text-white mb-6">
              Enterprise-Grade
              <span class="block text-indigo-600 dark:text-indigo-400">Performance</span>
            </h2>
            <p class="text-xl text-gray-600 dark:text-gray-300 max-w-3xl mx-auto">
              Proven at scale with production-ready reliability, security, and performance metrics.
            </p>
          </div>
          
    <!-- Stats Grid -->
          <div class="grid grid-cols-2 md:grid-cols-4 gap-8 mb-16">
            <div class="text-center">
              <div class="w-20 h-20 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-2xl flex items-center justify-center mx-auto mb-4">
                <svg class="w-10 h-10 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M2 11a1 1 0 011-1h2a1 1 0 011 1v5a1 1 0 01-1 1H3a1 1 0 01-1-1v-5zM8 7a1 1 0 011-1h2a1 1 0 011 1v9a1 1 0 01-1 1H9a1 1 0 01-1-1V7zM14 4a1 1 0 011-1h2a1 1 0 011 1v12a1 1 0 01-1 1h-2a1 1 0 01-1-1V4z" />
                </svg>
              </div>
              <div class="text-4xl md:text-5xl font-black text-gray-900 dark:text-white mb-2">
                99.9%
              </div>
              <div class="text-gray-600 dark:text-gray-300 font-medium">Uptime</div>
            </div>

            <div class="text-center">
              <div class="w-20 h-20 bg-gradient-to-br from-emerald-600 to-teal-600 rounded-2xl flex items-center justify-center mx-auto mb-4">
                <svg class="w-10 h-10 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M13 6a3 3 0 11-6 0 3 3 0 016 0zM18 8a2 2 0 11-4 0 2 2 0 014 0zM14 15a4 4 0 00-8 0v3h8v-3z" />
                </svg>
              </div>
              <div class="text-4xl md:text-5xl font-black text-gray-900 dark:text-white mb-2">
                27k+
              </div>
              <div class="text-gray-600 dark:text-gray-300 font-medium">OSINT Sources</div>
            </div>

            <div class="text-center">
              <div class="w-20 h-20 bg-gradient-to-br from-orange-600 to-red-600 rounded-2xl flex items-center justify-center mx-auto mb-4">
                <svg class="w-10 h-10 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
                </svg>
              </div>
              <div class="text-4xl md:text-5xl font-black text-gray-900 dark:text-white mb-2">6+</div>
              <div class="text-gray-600 dark:text-gray-300 font-medium">Storage Adapters</div>
            </div>

            <div class="text-center">
              <div class="w-20 h-20 bg-gradient-to-br from-purple-600 to-pink-600 rounded-2xl flex items-center justify-center mx-auto mb-4">
                <svg class="w-10 h-10 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
              </div>
              <div class="text-4xl md:text-5xl font-black text-gray-900 dark:text-white mb-2">
                15+
              </div>
              <div class="text-gray-600 dark:text-gray-300 font-medium">AI Agents</div>
            </div>
          </div>
          
    <!-- Architecture Benefits -->
          <div class="grid grid-cols-1 md:grid-cols-3 gap-8">
            <div class="bg-white dark:bg-gray-800 rounded-2xl p-8 border border-gray-200 dark:border-gray-700 shadow-lg">
              <div class="w-12 h-12 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-xl flex items-center justify-center mb-6">
                <svg class="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
                </svg>
              </div>
              <h3 class="text-xl font-bold text-gray-900 dark:text-white mb-4">
                Unified Architecture
              </h3>
              <p class="text-gray-600 dark:text-gray-300">
                Single API layer across all storage backends with seamless migration and type-safe operations.
              </p>
            </div>

            <div class="bg-white dark:bg-gray-800 rounded-2xl p-8 border border-gray-200 dark:border-gray-700 shadow-lg">
              <div class="w-12 h-12 bg-gradient-to-br from-emerald-600 to-teal-600 rounded-xl flex items-center justify-center mb-6">
                <svg class="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
              </div>
              <h3 class="text-xl font-bold text-gray-900 dark:text-white mb-4">Production Ready</h3>
              <p class="text-gray-600 dark:text-gray-300">
                Enterprise-grade reliability with comprehensive monitoring, health checks, and automated failover.
              </p>
            </div>

            <div class="bg-white dark:bg-gray-800 rounded-2xl p-8 border border-gray-200 dark:border-gray-700 shadow-lg">
              <div class="w-12 h-12 bg-gradient-to-br from-orange-600 to-red-600 rounded-xl flex items-center justify-center mb-6">
                <svg class="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path d="M13 10V3L4 14h7v7l9-11h-7z" />
                </svg>
              </div>
              <h3 class="text-xl font-bold text-gray-900 dark:text-white mb-4">High Performance</h3>
              <p class="text-gray-600 dark:text-gray-300">
                Optimized for scale with streaming processing, parallel operations, and intelligent caching.
              </p>
            </div>
          </div>
        </div>
      </section>
      
    <!-- Call to Action -->
      <section class="py-24 bg-white dark:bg-gray-900">
        <div class="max-w-4xl mx-auto text-center px-6 sm:px-8 lg:px-12">
          <div class="bg-gradient-to-br from-indigo-600 via-purple-700 to-blue-800 rounded-3xl p-12 shadow-2xl relative overflow-hidden">
            <!-- Background Pattern -->
            <div class="absolute inset-0 bg-white/5"></div>
            <div class="absolute top-0 left-0 w-40 h-40 bg-white/10 rounded-full blur-3xl"></div>
            <div class="absolute bottom-0 right-0 w-40 h-40 bg-purple-500/20 rounded-full blur-3xl">
            </div>

            <div class="relative z-10">
              <h2 class="text-4xl md:text-6xl font-black text-white mb-8">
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
                  navigate="/dashboard"
                  class="group inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-indigo-600 bg-white hover:bg-gray-50 rounded-2xl shadow-2xl transform hover:scale-105 transition-all duration-300"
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
                  navigate="/flowbite-ai"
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
    </div>
    """
  end
end
