defmodule PrismaticWeb.HomeLive do
  @moduledoc """
  Landing page for Prismatic Platform.

  Sleek single-page design with:
  - Hero section with main CTA
  - Features grid showcasing platform capabilities
  - Stats section with key metrics
  - Final CTA section

  Uses TailwindCSS + Flowbite components only.
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      assign(socket,
        page_title: "Prismatic - AI-Powered OSINT Intelligence Platform",
        stats: fetch_stats()
      )

    {:ok, socket}
  end

  defp fetch_stats do
    %{
      ai_agents: 233,
      slash_commands: 70,
      umbrella_apps: 43,
      elixir_files: 6000
    }
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-white dark:bg-gray-900">
      <!-- Hero Section -->
      <section class="relative min-h-screen flex items-center justify-center bg-gradient-to-br from-blue-600 via-blue-700 to-purple-700 overflow-hidden">
        <!-- Background pattern -->
        <div class="absolute inset-0 opacity-10">
          <svg class="w-full h-full" xmlns="http://www.w3.org/2000/svg">
            <defs>
              <pattern id="grid" width="40" height="40" patternUnits="userSpaceOnUse">
                <path d="M 40 0 L 0 0 0 40" fill="none" stroke="white" stroke-width="1" />
              </pattern>
            </defs>
            <rect width="100%" height="100%" fill="url(#grid)" />
          </svg>
        </div>

        <div class="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 text-center">
          <!-- Logo/Brand -->
          <div class="mb-8">
            <span class="inline-flex items-center justify-center w-20 h-20 rounded-2xl bg-white/10 backdrop-blur-sm mb-6">
              <svg class="w-12 h-12 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9.663 17h4.673M12 3v1m6.364 1.636l-.707.707M21 12h-1M4 12H3m3.343-5.657l-.707-.707m2.828 9.9a5 5 0 117.072 0l-.548.547A3.374 3.374 0 0014 18.469V19a2 2 0 11-4 0v-.531c0-.895-.356-1.754-.988-2.386l-.548-.547z"
                />
              </svg>
            </span>
          </div>
          
    <!-- Main headline -->
          <h1 class="text-5xl md:text-6xl lg:text-7xl font-bold text-white mb-6 tracking-tight">
            PRISMATIC
          </h1>
          
    <!-- Subtitle -->
          <p class="text-xl md:text-2xl lg:text-3xl text-blue-100 mb-4 font-light">
            AI-Powered OSINT Intelligence Platform
          </p>

          <p class="text-lg text-blue-200 mb-12 max-w-2xl mx-auto">
            Due diligence za minuty, ne dny. 233 AI agent&uuml;,
            napojen&iacute; na cesk&eacute; registry, real-time monitoring.
          </p>
          
    <!-- CTA buttons -->
          <div class="flex flex-col sm:flex-row gap-4 justify-center items-center">
            <a
              href="/investigations"
              data-test="cta-start"
              class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-blue-700 bg-white rounded-lg hover:bg-blue-50 focus:ring-4 focus:ring-blue-300 transition-all duration-200 shadow-lg hover:shadow-xl"
            >
              <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
              Zacit Investigate
            </a>

            <a
              href="/contact"
              data-test="cta-demo"
              class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white border-2 border-white/30 rounded-lg hover:bg-white/10 focus:ring-4 focus:ring-white/30 transition-all duration-200"
            >
              <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                />
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              Sjednat Demo
            </a>
          </div>
          
    <!-- Scroll indicator -->
          <div class="absolute bottom-8 left-1/2 transform -translate-x-1/2 animate-bounce">
            <svg class="w-6 h-6 text-white/60" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 14l-7 7m0 0l-7-7m7 7V3" />
            </svg>
          </div>
        </div>
      </section>
      
    <!-- Features Section -->
      <section class="py-16 md:py-24 bg-gray-50 dark:bg-gray-800">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="text-center mb-16">
            <h2 class="text-3xl md:text-4xl font-bold text-gray-900 dark:text-white mb-4">
              Kompletni Intelligence Platform
            </h2>
            <p class="text-lg text-gray-600 dark:text-gray-300 max-w-2xl mx-auto">
              Vsechno co potrebujete pro due diligence, compliance a investigace na jednom miste.
            </p>
          </div>

          <div class="grid grid-cols-1 md:grid-cols-3 gap-8">
            <!-- Feature 1: OSINT -->
            <div
              data-test="feature-osint"
              class="group bg-white dark:bg-gray-700 rounded-xl p-8 shadow-sm hover:shadow-lg transition-all duration-300 hover:-translate-y-1"
            >
              <div class="w-14 h-14 bg-blue-100 dark:bg-blue-900 rounded-xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg class="w-7 h-7 text-blue-600 dark:text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                  />
                </svg>
              </div>
              <h3 class="text-xl font-bold text-gray-900 dark:text-white mb-3">
                OSINT Intelligence
              </h3>
              <p class="text-gray-600 dark:text-gray-300 mb-4">
                233 AI agentu automatizuje proverovan&iacute; z 50+ zdroju.
                Deep web, social media, public records.
              </p>
              <ul class="space-y-2 text-sm text-gray-500 dark:text-gray-400">
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Email Intelligence
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Domain Analysis
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Social Mapping
                </li>
              </ul>
            </div>
            
    <!-- Feature 2: Compliance -->
            <div
              data-test="feature-compliance"
              class="group bg-white dark:bg-gray-700 rounded-xl p-8 shadow-sm hover:shadow-lg transition-all duration-300 hover:-translate-y-1"
            >
              <div class="w-14 h-14 bg-purple-100 dark:bg-purple-900 rounded-xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg
                  class="w-7 h-7 text-purple-600 dark:text-purple-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                  />
                </svg>
              </div>
              <h3 class="text-xl font-bold text-gray-900 dark:text-white mb-3">
                Compliance &amp; AML
              </h3>
              <p class="text-gray-600 dark:text-gray-300 mb-4">
                Real-time monitoring sankcn&iacute;ch seznamu, PEP databaz&iacute;.
                Automatick&eacute; KYC/AML kontroly.
              </p>
              <ul class="space-y-2 text-sm text-gray-500 dark:text-gray-400">
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Sanctions Screening
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  PEP Detection
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Audit Trail
                </li>
              </ul>
            </div>
            
    <!-- Feature 3: Czech Registries -->
            <div
              data-test="feature-diligence"
              class="group bg-white dark:bg-gray-700 rounded-xl p-8 shadow-sm hover:shadow-lg transition-all duration-300 hover:-translate-y-1"
            >
              <div class="w-14 h-14 bg-green-100 dark:bg-green-900 rounded-xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg
                  class="w-7 h-7 text-green-600 dark:text-green-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                  />
                </svg>
              </div>
              <h3 class="text-xl font-bold text-gray-900 dark:text-white mb-3">
                Ceske Registry
              </h3>
              <p class="text-gray-600 dark:text-gray-300 mb-4">
                P&rcaron;&iacute;me napojen&iacute; na ARES, Justice.cz, Insolvent&iacute; rejst&rcaron;&iacute;k
                a dal&scaron;&iacute;ch 20+ ceskych zdroju.
              </p>
              <ul class="space-y-2 text-sm text-gray-500 dark:text-gray-400">
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  ARES Integration
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Justice.cz
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Insolventni Rejstrik
                </li>
              </ul>
            </div>
          </div>
        </div>
      </section>
      
    <!-- Stats Section -->
      <section class="py-16 md:py-20 bg-white dark:bg-gray-900">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="grid grid-cols-2 md:grid-cols-4 gap-8 text-center">
            <div class="p-6">
              <div class="text-4xl md:text-5xl font-bold text-blue-600 dark:text-blue-400 mb-2">
                {@stats.ai_agents}
              </div>
              <div class="text-gray-600 dark:text-gray-400 font-medium">
                AI Agentu
              </div>
            </div>

            <div class="p-6 border-l border-gray-200 dark:border-gray-700">
              <div class="text-4xl md:text-5xl font-bold text-purple-600 dark:text-purple-400 mb-2">
                {@stats.slash_commands}+
              </div>
              <div class="text-gray-600 dark:text-gray-400 font-medium">
                Slash Commands
              </div>
            </div>

            <div class="p-6 border-l border-gray-200 dark:border-gray-700">
              <div class="text-4xl md:text-5xl font-bold text-green-600 dark:text-green-400 mb-2">
                {@stats.umbrella_apps}
              </div>
              <div class="text-gray-600 dark:text-gray-400 font-medium">
                Umbrella Apps
              </div>
            </div>

            <div class="p-6 border-l border-gray-200 dark:border-gray-700">
              <div class="text-4xl md:text-5xl font-bold text-orange-600 dark:text-orange-400 mb-2">
                {@stats.elixir_files |> Integer.to_string() |> String.slice(0, 1)}K+
              </div>
              <div class="text-gray-600 dark:text-gray-400 font-medium">
                Elixir Files
              </div>
            </div>
          </div>
        </div>
      </section>
      
    <!-- Charts Section -->
      <section class="py-16 md:py-24 bg-gray-50 dark:bg-gray-800">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="text-center mb-16">
            <h2 class="text-3xl md:text-4xl font-bold text-gray-900 dark:text-white mb-4">
              Platform Analytics
            </h2>
            <p class="text-lg text-gray-600 dark:text-gray-300 max-w-2xl mx-auto">
              Real-time insights into platform usage and performance.
            </p>
          </div>
          <div
            id="chart-container"
            class="bg-white dark:bg-gray-700 rounded-xl p-8 shadow-sm"
            phx-hook="Chart"
            data-chart-data={Jason.encode!(@stats)}
          >
            <canvas id="myChart"></canvas>
          </div>
        </div>
      </section>
      
    <!-- Use Cases Section -->
      <section class="py-16 md:py-24 bg-white dark:bg-gray-900">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="text-center mb-16">
            <h2 class="text-3xl md:text-4xl font-bold text-gray-900 dark:text-white mb-4">
              Pro Koho Je Prismatic
            </h2>
          </div>

          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
            <!-- Use Case 1 -->
            <div class="bg-white dark:bg-gray-700 rounded-lg p-6 text-center">
              <div class="w-12 h-12 bg-blue-100 dark:bg-blue-900 rounded-full flex items-center justify-center mx-auto mb-4">
                <svg class="w-6 h-6 text-blue-600 dark:text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M3 6l3 1m0 0l-3 9a5.002 5.002 0 006.001 0M6 7l3 9M6 7l6-2m6 2l3-1m-3 1l-3 9a5.002 5.002 0 006.001 0M18 7l3 9m-3-9l-6-2m0-2v2m0 16V5m0 16H9m3 0h3"
                  />
                </svg>
              </div>
              <h3 class="font-bold text-gray-900 dark:text-white mb-2">Advokati</h3>
              <p class="text-sm text-gray-600 dark:text-gray-300">M&amp;A due diligence, KYC klientu</p>
            </div>
            
    <!-- Use Case 2 -->
            <div class="bg-white dark:bg-gray-700 rounded-lg p-6 text-center">
              <div class="w-12 h-12 bg-purple-100 dark:bg-purple-900 rounded-full flex items-center justify-center mx-auto mb-4">
                <svg
                  class="w-6 h-6 text-purple-600 dark:text-purple-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                  />
                </svg>
              </div>
              <h3 class="font-bold text-gray-900 dark:text-white mb-2">Compliance</h3>
              <p class="text-sm text-gray-600 dark:text-gray-300">AML audity, risk assessment</p>
            </div>
            
    <!-- Use Case 3 -->
            <div class="bg-white dark:bg-gray-700 rounded-lg p-6 text-center">
              <div class="w-12 h-12 bg-green-100 dark:bg-green-900 rounded-full flex items-center justify-center mx-auto mb-4">
                <svg
                  class="w-6 h-6 text-green-600 dark:text-green-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                  />
                </svg>
              </div>
              <h3 class="font-bold text-gray-900 dark:text-white mb-2">Investigatori</h3>
              <p class="text-sm text-gray-600 dark:text-gray-300">OSINT, background checks</p>
            </div>
            
    <!-- Use Case 4 -->
            <div class="bg-white dark:bg-gray-700 rounded-lg p-6 text-center">
              <div class="w-12 h-12 bg-orange-100 dark:bg-orange-900 rounded-full flex items-center justify-center mx-auto mb-4">
                <svg
                  class="w-6 h-6 text-orange-600 dark:text-orange-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                  />
                </svg>
              </div>
              <h3 class="font-bold text-gray-900 dark:text-white mb-2">Korporaty</h3>
              <p class="text-sm text-gray-600 dark:text-gray-300">Vendor screening, fraud detection</p>
            </div>
          </div>
        </div>
      </section>
      
    <!-- Final CTA Section -->
      <section class="py-16 md:py-24 bg-gray-900">
        <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 text-center">
          <h2 class="text-3xl md:text-4xl font-bold text-white mb-6">
            Pripraveni transformovat vase investigace?
          </h2>
          <p class="text-lg text-gray-400 mb-10 max-w-2xl mx-auto">
            Zacnete s Prismatic jiz dnes. Prvni investigace zdarma.
          </p>

          <div class="flex flex-col sm:flex-row gap-4 justify-center">
            <a
              href="/investigations"
              class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-gray-900 bg-white rounded-lg hover:bg-gray-100 focus:ring-4 focus:ring-gray-300 transition-all duration-200"
            >
              Zacit Zdarma
            </a>

            <a
              href="/contact"
              class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white border border-gray-600 rounded-lg hover:bg-gray-800 focus:ring-4 focus:ring-gray-700 transition-all duration-200"
            >
              Kontaktovat Sales
            </a>
          </div>
        </div>
      </section>
      
    <!-- Footer -->
      <footer class="bg-gray-950 py-12">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex flex-col md:flex-row justify-between items-center">
            <div class="text-gray-500 text-sm mb-4 md:mb-0">
              &copy; 2025 Prismatic. Vsechna prava vyhrazena.
            </div>
            <div class="flex space-x-6 text-sm">
              <a href="/contact" class="text-gray-500 hover:text-white transition-colors">Kontakt</a>
              <a href="#" class="text-gray-500 hover:text-white transition-colors">Privacy</a>
              <a href="#" class="text-gray-500 hover:text-white transition-colors">Terms</a>
            </div>
          </div>
        </div>
      </footer>
    </div>
    """
  end
end
