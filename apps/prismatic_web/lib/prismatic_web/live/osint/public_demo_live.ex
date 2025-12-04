defmodule PrismaticWeb.Osint.PublicDemoLive do
  @moduledoc """
  Public OSINT Demo Landing Page.

  Showcases available public OSINT investigation capabilities without authentication.
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket = assign(socket, :page_title, "OSINT Demo - Public Access")

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-gray-50 via-blue-50 to-indigo-50 dark:from-gray-900 dark:via-blue-900 dark:to-indigo-900">
      <div class="container mx-auto px-4 py-12">
        <!-- Header -->
        <div class="text-center mb-16">
          <h1 class="text-5xl font-bold text-gray-900 dark:text-white mb-4">
            🔍 Prismatic OSINT Platform
          </h1>
          <p class="text-xl text-gray-600 dark:text-gray-300 mb-2">
            Multi-Engine Open Source Intelligence
          </p>
          <p class="text-sm text-gray-500 dark:text-gray-400">
            Public Demo - No Authentication Required
          </p>
        </div>
        
    <!-- Feature Cards -->
        <div class="max-w-6xl mx-auto grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-8 mb-16">
          <!-- Email Investigation -->
          <.link
            navigate="/osint/public/email"
            class="group bg-white dark:bg-gray-800 rounded-xl shadow-lg hover:shadow-2xl transition-all duration-300 overflow-hidden"
          >
            <div class="p-8">
              <div class="text-5xl mb-4">📧</div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-3 group-hover:text-blue-600 dark:group-hover:text-blue-400 transition-colors">
                Email Investigation
              </h3>
              <p class="text-gray-600 dark:text-gray-400 mb-4">
                Multi-engine intelligence gathering for email addresses with breach detection, domain analysis, and social media discovery.
              </p>
              <div class="space-y-2 text-sm text-gray-500 dark:text-gray-400">
                <div class="flex items-center gap-2">
                  <span class="text-green-500">✓</span>
                  <span>50+ OSINT engines</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="text-green-500">✓</span>
                  <span>Breach intelligence</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="text-green-500">✓</span>
                  <span>Domain analysis</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="text-green-500">✓</span>
                  <span>Social media discovery</span>
                </div>
              </div>
            </div>
            <div class="bg-blue-50 dark:bg-blue-900/20 px-8 py-4">
              <div class="flex items-center justify-between">
                <span class="text-sm font-semibold text-blue-600 dark:text-blue-400">Try Now →</span>
                <span class="text-xs text-gray-500 dark:text-gray-400">Public Access</span>
              </div>
            </div>
          </.link>
          
    <!-- Coming Soon: Domain Analysis -->
          <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg overflow-hidden opacity-60">
            <div class="p-8">
              <div class="text-5xl mb-4">🌐</div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-3">
                Domain Analysis
              </h3>
              <p class="text-gray-600 dark:text-gray-400 mb-4">
                Comprehensive domain intelligence including DNS records, WHOIS data, SSL certificates, and subdomain enumeration.
              </p>
              <div class="space-y-2 text-sm text-gray-500 dark:text-gray-400">
                <div class="flex items-center gap-2">
                  <span class="text-gray-400">○</span>
                  <span>DNS intelligence</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="text-gray-400">○</span>
                  <span>WHOIS lookup</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="text-gray-400">○</span>
                  <span>SSL certificate analysis</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="text-gray-400">○</span>
                  <span>Subdomain discovery</span>
                </div>
              </div>
            </div>
            <div class="bg-gray-100 dark:bg-gray-700 px-8 py-4">
              <div class="flex items-center justify-between">
                <span class="text-sm font-semibold text-gray-500 dark:text-gray-400">Coming Soon</span>
                <span class="text-xs text-gray-500 dark:text-gray-400">In Development</span>
              </div>
            </div>
          </div>
          
    <!-- Coming Soon: IP Intelligence -->
          <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg overflow-hidden opacity-60">
            <div class="p-8">
              <div class="text-5xl mb-4">🖥️</div>
              <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-3">
                IP Intelligence
              </h3>
              <p class="text-gray-600 dark:text-gray-400 mb-4">
                Infrastructure intelligence for IP addresses including geolocation, ISP information, and open port scanning.
              </p>
              <div class="space-y-2 text-sm text-gray-500 dark:text-gray-400">
                <div class="flex items-center gap-2">
                  <span class="text-gray-400">○</span>
                  <span>Geolocation tracking</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="text-gray-400">○</span>
                  <span>ISP identification</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="text-gray-400">○</span>
                  <span>Port scanning</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class="text-gray-400">○</span>
                  <span>Threat intelligence</span>
                </div>
              </div>
            </div>
            <div class="bg-gray-100 dark:bg-gray-700 px-8 py-4">
              <div class="flex items-center justify-between">
                <span class="text-sm font-semibold text-gray-500 dark:text-gray-400">Coming Soon</span>
                <span class="text-xs text-gray-500 dark:text-gray-400">In Development</span>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Platform Stats -->
        <div class="max-w-4xl mx-auto">
          <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg p-8">
            <h3 class="text-2xl font-bold text-center text-gray-900 dark:text-white mb-8">
              Platform Capabilities
            </h3>
            <div class="grid grid-cols-2 md:grid-cols-4 gap-8">
              <div class="text-center">
                <div class="text-4xl font-bold text-blue-600 dark:text-blue-400 mb-2">50+</div>
                <div class="text-sm text-gray-600 dark:text-gray-400">OSINT Engines</div>
              </div>
              <div class="text-center">
                <div class="text-4xl font-bold text-green-600 dark:text-green-400 mb-2">8+</div>
                <div class="text-sm text-gray-600 dark:text-gray-400">Social Platforms</div>
              </div>
              <div class="text-center">
                <div class="text-4xl font-bold text-purple-600 dark:text-purple-400 mb-2">&lt;2s</div>
                <div class="text-sm text-gray-600 dark:text-gray-400">Avg Response Time</div>
              </div>
              <div class="text-center">
                <div class="text-4xl font-bold text-red-600 dark:text-red-400 mb-2">100%</div>
                <div class="text-sm text-gray-600 dark:text-gray-400">Public Sources</div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- CTA Section -->
        <div class="max-w-4xl mx-auto mt-16 text-center">
          <div class="bg-gradient-to-r from-blue-600 to-indigo-600 rounded-xl shadow-2xl p-8 text-white">
            <h3 class="text-3xl font-bold mb-4">Need Enterprise Access?</h3>
            <p class="text-lg mb-6 text-blue-100">
              Get access to advanced features including dark web monitoring, threat intelligence,
              corporate investigations, and comprehensive reporting.
            </p>
            <div class="flex gap-4 justify-center">
              <.link
                navigate="/users/register"
                class="px-8 py-3 bg-white text-blue-600 font-semibold rounded-lg hover:bg-blue-50 transition-colors shadow-lg"
              >
                Sign Up for Free
              </.link>
              <.link
                navigate="/users/log_in"
                class="px-8 py-3 bg-blue-700 text-white font-semibold rounded-lg hover:bg-blue-800 transition-colors"
              >
                Login
              </.link>
            </div>
          </div>
        </div>
        
    <!-- Disclaimer -->
        <div class="max-w-4xl mx-auto mt-8">
          <p class="text-xs text-center text-gray-500 dark:text-gray-400">
            ⚖️ All OSINT data is collected from publicly available sources for legitimate intelligence purposes only.
            Use responsibly and in accordance with applicable laws and regulations.
          </p>
        </div>
      </div>
    </div>
    """
  end
end
