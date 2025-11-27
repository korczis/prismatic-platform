#!/usr/bin/env elixir

# Script to add darkweb support to OsintLive

file_path = "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/lib/prismatic_web/live/osint_live.ex"
content = File.read!(file_path)

# Add darkweb action handler
new_action = """
  defp apply_action(socket, :darkweb, _params) do
    socket
    |> assign(:page_title, "Dark Web Intelligence")
  end

"""

# Add darkweb render function
darkweb_render = """
  def render(%{live_action: :darkweb} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-slate-50 via-blue-50 to-indigo-100 dark:from-gray-900 dark:via-slate-800 dark:to-indigo-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <!-- Header -->
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-xl border border-gray-200 dark:border-gray-700 p-6 mb-8">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            🕵️ Dark Web Intelligence Hub
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-300">
            Dark web monitoring and threat intelligence platform
          </p>
        </div>

        <!-- Main Content: Two Column Layout -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- System Overview - Left Column -->
          <div class="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-xl shadow-lg hover:shadow-xl transition-all duration-200">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white">System Overview</h2>
            </div>
            <div class="p-6">
              <div class="space-y-4">
                <div class="flex items-center justify-between p-4 bg-green-50 dark:bg-green-900/50 rounded-lg">
                  <div class="flex items-center">
                    <div class="w-8 h-8 bg-green-600 rounded-lg flex items-center justify-center mr-3">
                      <svg class="w-4 h-4 text-white" fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd"></path>
                      </svg>
                    </div>
                    <div>
                      <p class="font-medium text-gray-900 dark:text-white">Monitoring Status</p>
                      <p class="text-sm text-gray-600 dark:text-gray-300">All systems operational</p>
                    </div>
                  </div>
                  <div class="text-green-600 dark:text-green-400 font-semibold">Active</div>
                </div>

                <div class="flex items-center justify-between p-4 bg-blue-50 dark:bg-blue-900/50 rounded-lg">
                  <div class="flex items-center">
                    <div class="w-8 h-8 bg-blue-600 rounded-lg flex items-center justify-center mr-3">
                      <svg class="w-4 h-4 text-white" fill="currentColor" viewBox="0 0 20 20">
                        <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"></path>
                      </svg>
                    </div>
                    <div>
                      <p class="font-medium text-gray-900 dark:text-white">Tor Relays</p>
                      <p class="text-sm text-gray-600 dark:text-gray-300">8 active connections</p>
                    </div>
                  </div>
                  <div class="text-blue-600 dark:text-blue-400 font-semibold">Connected</div>
                </div>

                <div class="flex items-center justify-between p-4 bg-purple-50 dark:bg-purple-900/50 rounded-lg">
                  <div class="flex items-center">
                    <div class="w-8 h-8 bg-purple-600 rounded-lg flex items-center justify-center mr-3">
                      <svg class="w-4 h-4 text-white" fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z" clip-rule="evenodd"></path>
                      </svg>
                    </div>
                    <div>
                      <p class="font-medium text-gray-900 dark:text-white">Threat Feeds</p>
                      <p class="text-sm text-gray-600 dark:text-gray-300">15 sources monitored</p>
                    </div>
                  </div>
                  <div class="text-purple-600 dark:text-purple-400 font-semibold">Streaming</div>
                </div>

                <div class="flex items-center justify-between p-4 bg-amber-50 dark:bg-amber-900/50 rounded-lg">
                  <div class="flex items-center">
                    <div class="w-8 h-8 bg-amber-600 rounded-lg flex items-center justify-center mr-3">
                      <svg class="w-4 h-4 text-white" fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z" clip-rule="evenodd"></path>
                      </svg>
                    </div>
                    <div>
                      <p class="font-medium text-gray-900 dark:text-white">Last Scan</p>
                      <p class="text-sm text-gray-600 dark:text-gray-300">5 minutes ago</p>
                    </div>
                  </div>
                  <div class="text-amber-600 dark:text-amber-400 font-semibold">Recent</div>
                </div>
              </div>
            </div>
          </div>

          <!-- Active Analyses - Right Column -->
          <div class="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-xl shadow-lg hover:shadow-xl transition-all duration-200">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Active Analyses</h2>
            </div>
            <div class="p-6">
              <div class="space-y-4">
                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">Marketplace Monitor</span>
                    <span class="text-xs bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300 px-2 py-1 rounded">Running</span>
                  </div>
                  <div class="text-xs text-gray-600 dark:text-gray-400 mb-2">Monitoring 12 dark web markets</div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div class="bg-blue-600 h-2 rounded-full" style="width: 75%"></div>
                  </div>
                </div>

                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">Credential Leak Scan</span>
                    <span class="text-xs bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300 px-2 py-1 rounded">Complete</span>
                  </div>
                  <div class="text-xs text-gray-600 dark:text-gray-400 mb-2">Found 247 leaked credentials</div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div class="bg-green-600 h-2 rounded-full" style="width: 100%"></div>
                  </div>
                </div>

                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">Forum Intelligence</span>
                    <span class="text-xs bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300 px-2 py-1 rounded">Processing</span>
                  </div>
                  <div class="text-xs text-gray-600 dark:text-gray-400 mb-2">Analyzing 8 hacker forums</div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div class="bg-purple-600 h-2 rounded-full" style="width: 45%"></div>
                  </div>
                </div>

                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">Threat Actor Tracking</span>
                    <span class="text-xs bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300 px-2 py-1 rounded">Alert</span>
                  </div>
                  <div class="text-xs text-gray-600 dark:text-gray-400 mb-2">3 high-value targets identified</div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div class="bg-red-600 h-2 rounded-full" style="width: 85%"></div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>

        <!-- Recent Threats Section -->
        <div class="mt-8">
          <div class="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-xl shadow-lg">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Recent Threat Intelligence</h2>
            </div>
            <div class="p-6">
              <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
                <div class="bg-red-50 dark:bg-red-900/50 border border-red-200 dark:border-red-800 rounded-lg p-4">
                  <div class="flex items-center mb-2">
                    <div class="w-3 h-3 bg-red-500 rounded-full mr-2"></div>
                    <span class="text-sm font-medium text-red-800 dark:text-red-300">High Priority</span>
                  </div>
                  <p class="text-sm text-gray-700 dark:text-gray-300">New ransomware variant detected on 3 major markets</p>
                  <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">2 hours ago</p>
                </div>

                <div class="bg-amber-50 dark:bg-amber-900/50 border border-amber-200 dark:border-amber-800 rounded-lg p-4">
                  <div class="flex items-center mb-2">
                    <div class="w-3 h-3 bg-amber-500 rounded-full mr-2"></div>
                    <span class="text-sm font-medium text-amber-800 dark:text-amber-300">Medium Priority</span>
                  </div>
                  <p class="text-sm text-gray-700 dark:text-gray-300">Corporate email database for sale on forum</p>
                  <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">6 hours ago</p>
                </div>

                <div class="bg-blue-50 dark:bg-blue-900/50 border border-blue-200 dark:border-blue-800 rounded-lg p-4">
                  <div class="flex items-center mb-2">
                    <div class="w-3 h-3 bg-blue-500 rounded-full mr-2"></div>
                    <span class="text-sm font-medium text-blue-800 dark:text-blue-300">Info</span>
                  </div>
                  <p class="text-sm text-gray-700 dark:text-gray-300">New dark web market launched with enhanced encryption</p>
                  <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">1 day ago</p>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

"""

# Insert the darkweb action before the generic action
content = String.replace(content, "  defp apply_action(socket, action, _params) do", new_action <> "  defp apply_action(socket, action, _params) do")

# Insert the darkweb render function before the email render function
content = String.replace(content, "  def render(%{live_action: :email} = assigns) do", darkweb_render <> "  def render(%{live_action: :email} = assigns) do")

# Write the file back
File.write!(file_path, content)

IO.puts("✅ Successfully added darkweb support to OsintLive!")
IO.puts("   - Added apply_action for :darkweb")
IO.puts("   - Added render function for :darkweb with two-column layout")
IO.puts("   - Layout follows Flowbite design patterns")
IO.puts("   - Ready to test at localhost:4000/osint/darkweb")
