defmodule PrismaticWeb.Hawkeye.HomeLive do
  @moduledoc """
  HAWKEYE Home Page - Visitor Intelligence Platform Landing

  Simple landing page for HAWKEYE mode with login CTA.
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket = assign(socket, :page_title, "HAWKEYE - Visitor Intelligence Platform")

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-gray-900 via-blue-900 to-gray-900">
      <div class="container mx-auto px-4 py-16">
        <!-- Header -->
        <div class="text-center mb-16">
          <h1 class="text-6xl font-bold text-white mb-4">
            🦅 HAWKEYE
          </h1>
          <p class="text-2xl text-gray-300 mb-8">
            Visitor Intelligence Platform
          </p>
          <p class="text-lg text-gray-400 max-w-2xl mx-auto">
            Identify high-intent visitors, understand their behavior, and convert anonymous traffic into qualified leads.
          </p>
        </div>
        
    <!-- Features Grid -->
        <div class="grid lg:grid-cols-3 gap-8 mb-16">
          <div class="bg-gray-800/50 backdrop-blur-sm rounded-lg p-6 border border-gray-700">
            <div class="text-4xl mb-4">🎯</div>
            <h3 class="text-xl font-semibold text-white mb-2">Visitor Identification</h3>
            <p class="text-gray-400">
              Identify companies and individuals visiting your website in real-time.
            </p>
          </div>

          <div class="bg-gray-800/50 backdrop-blur-sm rounded-lg p-6 border border-gray-700">
            <div class="text-4xl mb-4">📊</div>
            <h3 class="text-xl font-semibold text-white mb-2">Behavioral Analytics</h3>
            <p class="text-gray-400">
              Track page views, engagement patterns, and intent signals.
            </p>
          </div>

          <div class="bg-gray-800/50 backdrop-blur-sm rounded-lg p-6 border border-gray-700">
            <div class="text-4xl mb-4">⚡</div>
            <h3 class="text-xl font-semibold text-white mb-2">Real-time Alerts</h3>
            <p class="text-gray-400">
              Get instant notifications when high-value prospects visit your site.
            </p>
          </div>
        </div>
        
    <!-- CTA Section -->
        <div class="text-center">
          <.link
            navigate={~p"/auth/login"}
            class="inline-flex items-center px-8 py-4 bg-blue-600 hover:bg-blue-700 text-white text-lg font-semibold rounded-lg transition-colors shadow-lg hover:shadow-xl"
          >
            Access Dashboard →
          </.link>

          <p class="mt-4 text-gray-400">
            Demo Account: <code class="text-blue-400">demo@hawkeye.app</code>
            / <code class="text-blue-400">demo123456</code>
          </p>
        </div>
        
    <!-- Stats Section -->
        <div class="mt-16 grid lg:grid-cols-4 gap-6 text-center">
          <div>
            <div class="text-3xl font-bold text-blue-400">1,000+</div>
            <div class="text-gray-400">Visitors Tracked</div>
          </div>
          <div>
            <div class="text-3xl font-bold text-blue-400">250+</div>
            <div class="text-gray-400">Companies Identified</div>
          </div>
          <div>
            <div class="text-3xl font-bold text-blue-400">Real-time</div>
            <div class="text-gray-400">Intent Scoring</div>
          </div>
          <div>
            <div class="text-3xl font-bold text-blue-400">Zero</div>
            <div class="text-gray-400">Setup Required</div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
