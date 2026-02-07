defmodule PrismaticWeb.OsintLive do
  @moduledoc """
  OSINT Intelligence Hub - Main dashboard for Open Source Intelligence operations.

  Provides access to:
  - Email analysis
  - Domain intelligence
  - Network analysis
  - Text extraction
  - Breach monitoring
  - Social media intelligence
  - Dark web monitoring
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.CrossDomainNavigation

  alias PrismaticWeb.Contexts.Osint

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "OSINT Intelligence Hub")
      |> assign(:recent_reports, get_recent_reports())
      |> assign(:active_analyses, get_active_analyses())
      |> assign(:system_stats, get_system_stats())

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    assign(socket, :page_title, "OSINT Intelligence Hub")
  end

  defp apply_action(socket, :breach, _params) do
    assign(socket, :page_title, "Breach Intelligence")
  end

  defp apply_action(socket, :social, _params) do
    assign(socket, :page_title, "Social Media Intelligence")
  end

  defp apply_action(socket, action, _params) do
    assign(socket, :page_title, "OSINT - #{Phoenix.Naming.humanize(action)}")
  end

  @impl true
  @spec render(term()) :: term()
  def render(%{live_action: :index} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Cross-Domain Navigation -->
      <.cross_domain_sidebar
        current_page={:osint}
        current_path="/osint"
        user_context={%{}}
        show_suggestions={true}
      />
      
    <!-- Cross-Domain FAB -->
      <.cross_domain_fab current_page={:osint} />
      
    <!-- Main Content -->
      <div class="lg:ml-80">
        <!-- Enhanced Breadcrumbs -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <.enhanced_breadcrumb
            current_page={:osint}
            current_path="/osint"
            page_title="OSINT Intelligence Hub"
            show_cross_links={true}
          />
        </div>
        
    <!-- Page Header with Cross-System Integration -->
        <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
            <div class="flex items-start justify-between">
              <div class="flex-1">
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  🔍 OSINT Intelligence Hub
                </h1>
                <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                  Comprehensive Open Source Intelligence gathering and analysis platform
                </p>
                
    <!-- Cross-System Status Indicators -->
                <div class="flex items-center space-x-4 mt-3">
                  <.link
                    navigate="/investigations"
                    class="inline-flex items-center text-xs text-amber-600 dark:text-amber-400 hover:text-amber-800 dark:hover:text-amber-300"
                  >
                    <.icon name="hero-document-magnifying-glass" class="w-3 h-3 mr-1" />
                    {get_investigations_count()} Active Cases
                  </.link>
                  <.link
                    navigate="/agents"
                    class="inline-flex items-center text-xs text-purple-600 dark:text-purple-400 hover:text-purple-800 dark:hover:text-purple-300"
                  >
                    <.icon name="hero-user-group" class="w-3 h-3 mr-1" />
                    {get_active_agents_count()} Agents Ready
                  </.link>
                  <.link
                    navigate="/osint/eu/providers"
                    class="inline-flex items-center text-xs text-emerald-600 dark:text-emerald-400 hover:text-emerald-800 dark:hover:text-emerald-300"
                  >
                    <.icon name="hero-globe-europe-africa" class="w-3 h-3 mr-1" /> 27k+ EU Sources
                  </.link>
                </div>
              </div>
              <div class="flex gap-3 ml-6">
                <.link
                  navigate={~p"/osint/analyze"}
                  class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 transition-colors"
                >
                  <.icon name="hero-magnifying-glass" class="w-5 h-5 mr-2" /> New Analysis
                </.link>
                <.link
                  navigate={~p"/investigations"}
                  class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-lg shadow-sm text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 transition-colors"
                >
                  <.icon name="hero-folder-open" class="w-5 h-5 mr-2" /> View Cases
                </.link>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Main Content -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <!-- Quick Actions Grid -->
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
            <.link
              navigate={~p"/osint/analyze/email"}
              class="group relative bg-white dark:bg-gray-800 p-6 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 hover:shadow-md hover:border-blue-300 dark:hover:border-blue-600 transition-all duration-200"
            >
              <div class="flex items-center justify-between mb-4">
                <div class="p-3 bg-blue-100 dark:bg-blue-900/30 rounded-lg">
                  <.icon name="hero-envelope" class="w-6 h-6 text-blue-600 dark:text-blue-400" />
                </div>
                <.icon
                  name="hero-arrow-right"
                  class="w-5 h-5 text-gray-400 group-hover:text-blue-600 group-hover:translate-x-1 transition-all"
                />
              </div>
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-1">
                Email Analysis
              </h3>
              <p class="text-sm text-gray-600 dark:text-gray-400">
                Profile intelligence from email addresses
              </p>
            </.link>

            <.link
              navigate={~p"/osint/analyze/domain"}
              class="group relative bg-white dark:bg-gray-800 p-6 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 hover:shadow-md hover:border-emerald-300 dark:hover:border-emerald-600 transition-all duration-200"
            >
              <div class="flex items-center justify-between mb-4">
                <div class="p-3 bg-emerald-100 dark:bg-emerald-900/30 rounded-lg">
                  <.icon name="hero-globe-alt" class="w-6 h-6 text-emerald-600 dark:text-emerald-400" />
                </div>
                <.icon
                  name="hero-arrow-right"
                  class="w-5 h-5 text-gray-400 group-hover:text-emerald-600 group-hover:translate-x-1 transition-all"
                />
              </div>
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-1">
                Domain Intelligence
              </h3>
              <p class="text-sm text-gray-600 dark:text-gray-400">
                Infrastructure and website analysis
              </p>
            </.link>

            <.link
              navigate={~p"/osint/analyze/ip"}
              class="group relative bg-white dark:bg-gray-800 p-6 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 hover:shadow-md hover:border-purple-300 dark:hover:border-purple-600 transition-all duration-200"
            >
              <div class="flex items-center justify-between mb-4">
                <div class="p-3 bg-purple-100 dark:bg-purple-900/30 rounded-lg">
                  <.icon name="hero-server" class="w-6 h-6 text-purple-600 dark:text-purple-400" />
                </div>
                <.icon
                  name="hero-arrow-right"
                  class="w-5 h-5 text-gray-400 group-hover:text-purple-600 group-hover:translate-x-1 transition-all"
                />
              </div>
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-1">
                Network Analysis
              </h3>
              <p class="text-sm text-gray-600 dark:text-gray-400">
                IP address and network reconnaissance
              </p>
            </.link>

            <.link
              navigate={~p"/osint/analyze/text"}
              class="group relative bg-white dark:bg-gray-800 p-6 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 hover:shadow-md hover:border-amber-300 dark:hover:border-amber-600 transition-all duration-200"
            >
              <div class="flex items-center justify-between mb-4">
                <div class="p-3 bg-amber-100 dark:bg-amber-900/30 rounded-lg">
                  <.icon
                    name="hero-document-text"
                    class="w-6 h-6 text-amber-600 dark:text-amber-400"
                  />
                </div>
                <.icon
                  name="hero-arrow-right"
                  class="w-5 h-5 text-gray-400 group-hover:text-amber-600 group-hover:translate-x-1 transition-all"
                />
              </div>
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-1">
                Text Analysis
              </h3>
              <p class="text-sm text-gray-600 dark:text-gray-400">
                Extract intelligence from text content
              </p>
            </.link>
          </div>
          
    <!-- Dashboard Grid -->
          <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
            <!-- System Overview -->
            <div class="lg:col-span-2">
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
                <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-6">
                  System Overview
                </h2>

                <div class="grid grid-cols-1 md:grid-cols-3 gap-4 mb-6">
                  <div class="text-center p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg">
                    <div class="text-3xl font-bold text-blue-600 dark:text-blue-400">
                      {@system_stats.total_reports}
                    </div>
                    <div class="text-sm text-gray-600 dark:text-gray-300 mt-1">Total Reports</div>
                  </div>
                  <div class="text-center p-4 bg-emerald-50 dark:bg-emerald-900/20 rounded-lg">
                    <div class="text-3xl font-bold text-emerald-600 dark:text-emerald-400">
                      {@system_stats.active_analyses}
                    </div>
                    <div class="text-sm text-gray-600 dark:text-gray-300 mt-1">Active Analyses</div>
                  </div>
                  <div class="text-center p-4 bg-purple-50 dark:bg-purple-900/20 rounded-lg">
                    <div class="text-3xl font-bold text-purple-600 dark:text-purple-400">
                      {@system_stats.data_sources}
                    </div>
                    <div class="text-sm text-gray-600 dark:text-gray-300 mt-1">Data Sources</div>
                  </div>
                </div>

                <div class="flex flex-wrap gap-3">
                  <.link
                    navigate={~p"/osint/analyze"}
                    class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 transition-colors"
                  >
                    <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Start New Analysis
                  </.link>
                  <.link
                    navigate={~p"/osint/reports"}
                    class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-lg shadow-sm text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 transition-colors"
                  >
                    <.icon name="hero-document-text" class="w-4 h-4 mr-2" /> View All Reports
                  </.link>
                </div>
              </div>
            </div>
            
    <!-- Active Analyses -->
            <div>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
                <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-6">
                  Active Analyses
                </h2>

                <div class="space-y-3">
                  <%= for analysis <- @active_analyses do %>
                    <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4 hover:bg-gray-50 dark:hover:bg-gray-700/50 transition-colors">
                      <div class="flex items-center justify-between mb-2">
                        <div class="flex-1 min-w-0">
                          <div class="font-medium text-gray-900 dark:text-white truncate">
                            {analysis.target}
                          </div>
                          <div class="text-sm text-gray-600 dark:text-gray-300">
                            {analysis.type}
                          </div>
                        </div>
                        <div class="text-sm font-medium text-gray-900 dark:text-white ml-3">
                          {analysis.progress}%
                        </div>
                      </div>
                      <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                        <div
                          class="bg-blue-600 dark:bg-blue-500 h-2 rounded-full transition-all duration-300"
                          style={"width: #{analysis.progress}%"}
                        >
                        </div>
                      </div>
                    </div>
                  <% end %>
                </div>

                <%= if @active_analyses == [] do %>
                  <div class="text-center text-gray-500 dark:text-gray-400 py-8">
                    <.icon name="hero-chart-bar" class="w-12 h-12 mx-auto mb-3 opacity-50" />
                    <p class="text-sm">No active analyses</p>
                    <p class="text-xs mt-1">Start a new analysis to see progress here</p>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Recent Reports -->
          <div class="mt-8">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 flex items-center justify-between">
                <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
                  Recent Reports
                </h2>
                <.link
                  navigate={~p"/osint/reports"}
                  class="text-blue-600 hover:text-blue-700 dark:text-blue-400 dark:hover:text-blue-300 text-sm font-medium inline-flex items-center transition-colors"
                >
                  View All <.icon name="hero-arrow-right" class="w-4 h-4 ml-1" />
                </.link>
              </div>

              <div class="overflow-x-auto">
                <table class="w-full text-sm text-left">
                  <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                    <tr>
                      <th scope="col" class="px-6 py-3">Target</th>
                      <th scope="col" class="px-6 py-3">Type</th>
                      <th scope="col" class="px-6 py-3">Status</th>
                      <th scope="col" class="px-6 py-3">Created</th>
                      <th scope="col" class="px-6 py-3">Actions</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for report <- @recent_reports do %>
                      <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-700/50 transition-colors">
                        <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                          {report.target}
                        </td>
                        <td class="px-6 py-4">
                          <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900/30 dark:text-blue-300">
                            {report.type}
                          </span>
                        </td>
                        <td class="px-6 py-4">
                          <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_color(report.status)}"}>
                            {report.status}
                          </span>
                        </td>
                        <td class="px-6 py-4 text-gray-500 dark:text-gray-400">
                          {report.created_at}
                        </td>
                        <td class="px-6 py-4">
                          <.link
                            navigate={~p"/osint/reports/#{report.id}"}
                            class="font-medium text-blue-600 hover:text-blue-700 dark:text-blue-400 dark:hover:text-blue-300 transition-colors"
                          >
                            View
                          </.link>
                        </td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>

                <%= if @recent_reports == [] do %>
                  <div class="text-center text-gray-500 dark:text-gray-400 py-12">
                    <.icon name="hero-document-text" class="w-12 h-12 mx-auto mb-3 opacity-50" />
                    <p class="text-sm">No reports yet</p>
                    <p class="text-xs mt-1">Create your first analysis to generate reports</p>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @spec render(term()) :: term()
  def render(%{live_action: :breach} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <!-- Header -->
        <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700 mb-8">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
              🛡️ Breach Intelligence Hub
            </h1>
            <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
              Data breach monitoring and analysis platform
            </p>
          </div>
        </div>
        
    <!-- Main Content: System Overview and Active Analyses 50/50 -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- System Overview - Left Column -->
          <div class="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm hover:shadow-md transition-all duration-200">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white">System Overview</h2>
            </div>
            <div class="p-6">
              <div class="space-y-4">
                <div class="flex items-center justify-between p-4 bg-emerald-50 dark:bg-emerald-900/20 rounded-lg">
                  <div class="flex items-center">
                    <div class="w-10 h-10 bg-emerald-600 rounded-lg flex items-center justify-center mr-3">
                      <.icon name="hero-check-circle" class="w-5 h-5 text-white" />
                    </div>
                    <div>
                      <p class="font-medium text-gray-900 dark:text-white">Database Status</p>
                      <p class="text-sm text-gray-600 dark:text-gray-400">
                        All systems operational
                      </p>
                    </div>
                  </div>
                  <div class="text-emerald-600 dark:text-emerald-400 font-semibold">Online</div>
                </div>

                <div class="flex items-center justify-between p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg">
                  <div class="flex items-center">
                    <div class="w-10 h-10 bg-blue-600 rounded-lg flex items-center justify-center mr-3">
                      <.icon name="hero-server" class="w-5 h-5 text-white" />
                    </div>
                    <div>
                      <p class="font-medium text-gray-900 dark:text-white">Data Sources</p>
                      <p class="text-sm text-gray-600 dark:text-gray-400">12 active databases</p>
                    </div>
                  </div>
                  <div class="text-blue-600 dark:text-blue-400 font-semibold">Active</div>
                </div>

                <div class="flex items-center justify-between p-4 bg-amber-50 dark:bg-amber-900/20 rounded-lg">
                  <div class="flex items-center">
                    <div class="w-10 h-10 bg-amber-600 rounded-lg flex items-center justify-center mr-3">
                      <.icon name="hero-clock" class="w-5 h-5 text-white" />
                    </div>
                    <div>
                      <p class="font-medium text-gray-900 dark:text-white">Last Scan</p>
                      <p class="text-sm text-gray-600 dark:text-gray-400">2 minutes ago</p>
                    </div>
                  </div>
                  <div class="text-amber-600 dark:text-amber-400 font-semibold">Recent</div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Active Analyses - Right Column -->
          <div class="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm hover:shadow-md transition-all duration-200">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Active Analyses</h2>
            </div>
            <div class="p-6">
              <div class="space-y-4">
                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      Email Breach Check
                    </span>
                    <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900/30 dark:text-blue-300">
                      Running
                    </span>
                  </div>
                  <div class="text-xs text-gray-600 dark:text-gray-400 mb-2">
                    example@company.com
                  </div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div class="bg-blue-600 dark:bg-blue-500 h-2 rounded-full" style="width: 65%"></div>
                  </div>
                </div>

                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      Domain Analysis
                    </span>
                    <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-emerald-100 text-emerald-800 dark:bg-emerald-900/30 dark:text-emerald-300">
                      Complete
                    </span>
                  </div>
                  <div class="text-xs text-gray-600 dark:text-gray-400 mb-2">
                    target-company.com
                  </div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div
                      class="bg-emerald-600 dark:bg-emerald-500 h-2 rounded-full"
                      style="width: 100%"
                    >
                    </div>
                  </div>
                </div>

                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      Credential Monitor
                    </span>
                    <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-amber-100 text-amber-800 dark:bg-amber-900/30 dark:text-amber-300">
                      Pending
                    </span>
                  </div>
                  <div class="text-xs text-gray-600 dark:text-gray-400 mb-2">
                    Monitoring 1,248 accounts
                  </div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div class="bg-amber-600 dark:bg-amber-500 h-2 rounded-full" style="width: 25%"></div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-8 text-center">
          <.icon name="hero-magnifying-glass" class="w-16 h-16 mx-auto mb-4 text-gray-400" />
          <h2 class="text-2xl font-bold text-gray-900 dark:text-white mb-2">
            OSINT Feature Not Found
          </h2>
          <p class="text-gray-600 dark:text-gray-400 mb-6">
            The requested OSINT feature is not available yet.
          </p>
          <.link
            navigate={~p"/osint"}
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-blue-600 hover:bg-blue-700 transition-colors"
          >
            <.icon name="hero-arrow-left" class="w-4 h-4 mr-2" /> Back to OSINT Hub
          </.link>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp get_recent_reports do
    case Osint.get_recent_reports(10) do
      reports when is_list(reports) ->
        Enum.map(reports, fn report ->
          %{
            id: report.id,
            target: report.target || "Unknown",
            type: report.report_type || "general",
            status: report.status || "pending",
            created_at: format_relative_time(report.inserted_at || DateTime.truncate(DateTime.utc_now(), :second))
          }
        end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp get_active_analyses do
    case Osint.get_active_investigations() do
      investigations when is_list(investigations) ->
        Enum.map(investigations, fn investigation ->
          %{
            target: investigation.target || "Unknown",
            type: "#{String.capitalize(investigation.report_type || "general")} Analysis",
            progress: investigation.progress || 0
          }
        end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp get_system_stats do
    case Osint.get_system_stats() do
      %{} = stats ->
        %{
          total_reports: Map.get(stats, :total_reports, 0),
          active_analyses: Map.get(stats, :active_analyses, 0),
          data_sources: Map.get(stats, :data_sources, 0)
        }

      _ ->
        %{
          total_reports: 0,
          active_analyses: 0,
          data_sources: 0
        }
    end
  rescue
    _ ->
      %{
        total_reports: 0,
        active_analyses: 0,
        data_sources: 0
      }
  end

  defp format_relative_time(datetime) when is_struct(datetime, DateTime) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    diff_seconds = DateTime.diff(now, datetime)

    cond do
      diff_seconds < 60 -> "just now"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      diff_seconds < 604_800 -> "#{div(diff_seconds, 86_400)}d ago"
      true -> "#{div(diff_seconds, 604_800)}w ago"
    end
  end

  defp format_relative_time(_), do: "Unknown"

  defp status_color("completed"), do: "bg-emerald-100 text-emerald-800 dark:bg-emerald-900/30 dark:text-emerald-300"

  defp status_color("running"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900/30 dark:text-blue-300"

  defp status_color("failed"), do: "bg-red-100 text-red-800 dark:bg-red-900/30 dark:text-red-300"

  defp status_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900/30 dark:text-gray-300"

  # Cross-system helper functions
  # INTEGRATION_SEAM: Get from investigations context
  defp get_investigations_count do
    case Prismatic.Investigations.Investigation.count() do
      count when is_integer(count) -> count
      _ -> 0
    end
  rescue
    _ -> 0
  end

  # INTEGRATION_SEAM: Get from agent registry
  defp get_active_agents_count do
    case PrismaticWeb.Contexts.AgentRegistry.get_agent_stats() do
      %{by_status: %{"ACTIVE" => count}} -> count
      _ -> 0
    end
  rescue
    _ -> 0
  end
end
