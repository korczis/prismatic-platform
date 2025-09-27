# Flowbite-Compliant Landing Page Components
# These are the improved versions that should replace the current implementations

# 1. IMPROVED live_metrics_preview component
def live_metrics_preview(assigns) do
  ~H"""
  <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
    <!-- Real-time Operations Chart -->
    <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Operations/sec</h3>
          <div class="flex items-center space-x-2">
            <div class="w-2 h-2 bg-emerald-500 rounded-full animate-pulse"></div>
            <span class="text-sm text-gray-500 dark:text-gray-400">Live</span>
          </div>
        </div>
      </div>
      <div class="p-6">
        <div class="h-32" phx-hook="OperationsChart" id="landing-operations-chart"></div>
        <div class="mt-4 text-center">
          <div class="text-2xl font-bold text-indigo-600 dark:text-indigo-400">
            <%= @metrics.operations_per_sec %>
          </div>
          <div class="text-sm text-gray-500 dark:text-gray-400">Current Throughput</div>
        </div>
      </div>
    </div>

    <!-- System Health Overview -->
    <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">System Health</h3>
          <div class="flex items-center space-x-2">
            <div class="w-2 h-2 bg-emerald-500 rounded-full animate-pulse"></div>
            <span class="text-sm text-gray-500 dark:text-gray-400">Optimal</span>
          </div>
        </div>
      </div>
      <div class="p-6">
        <div class="h-32" phx-hook="SystemHealthOverview" id="landing-health-overview"></div>
        <div class="mt-4 grid grid-cols-3 gap-4">
          <div class="text-center">
            <div class="text-lg font-bold text-emerald-600 dark:text-emerald-400"><%= @metrics.cpu_usage %>%</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">CPU</div>
          </div>
          <div class="text-center">
            <div class="text-lg font-bold text-indigo-600 dark:text-indigo-400"><%= @metrics.memory_usage %>%</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Memory</div>
          </div>
          <div class="text-center">
            <div class="text-lg font-bold text-indigo-600 dark:text-indigo-400"><%= @metrics.storage_usage %>%</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Storage</div>
          </div>
        </div>
      </div>
    </div>

    <!-- Active Adapters -->
    <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Active Adapters</h3>
          <div class="flex items-center space-x-2">
            <div class="w-2 h-2 bg-emerald-500 rounded-full animate-pulse"></div>
            <span class="text-sm text-gray-500 dark:text-gray-400">Online</span>
          </div>
        </div>
      </div>
      <div class="p-6">
        <div class="h-32" phx-hook="ActiveAdaptersChart" id="landing-adapters-chart"></div>
        <div class="mt-4 text-center">
          <div class="text-2xl font-bold text-emerald-600 dark:text-emerald-400">
            <%= @metrics.active_adapters %>/<%= @metrics.total_adapters %>
          </div>
          <div class="text-sm text-gray-500 dark:text-gray-400">Healthy Adapters</div>
        </div>
      </div>
    </div>
  </div>
  """
end

# 2. IMPROVED interactive_features_grid component
def interactive_features_grid(assigns) do
  ~H"""
  <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
    <%= for feature <- @features do %>
      <div class="group bg-white shadow-lg rounded-lg border border-gray-200 hover:shadow-xl transition-all duration-300 transform hover:-translate-y-1 dark:bg-gray-800 dark:border-gray-700 cursor-pointer" phx-click="demo_feature" phx-value-feature={feature.key}>
        <!-- Feature Header -->
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <div class="flex items-center justify-between">
            <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-indigo-600 text-white">
              <%= Phoenix.HTML.raw(feature.icon) %>
            </div>
            <%= if feature.status do %>
              <span class={[
                "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                case feature.status do
                  "live" -> "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"
                  "beta" -> "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"
                  "coming_soon" -> "bg-amber-100 text-amber-800 dark:bg-amber-900 dark:text-amber-300"
                end
              ]}>
                <%= String.replace(feature.status, "_", " ") |> String.upcase() %>
              </span>
            <% end %>
          </div>
        </div>

        <!-- Feature Content -->
        <div class="p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-3 group-hover:text-indigo-600 dark:group-hover:text-indigo-400 transition-colors">
            <%= feature.title %>
          </h3>
          <p class="text-gray-600 dark:text-gray-300 mb-4">
            <%= feature.description %>
          </p>

          <!-- Feature Metrics -->
          <%= if feature.metrics do %>
            <div class="grid grid-cols-2 gap-4 mb-4">
              <%= for metric <- feature.metrics do %>
                <div class="text-center p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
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

          <!-- Interactive Demo Area -->
          <%= if feature.demo_component do %>
            <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg border border-gray-200 dark:border-gray-600 mb-4">
              <div class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Interactive Demo:</div>
              <%= Phoenix.HTML.raw(feature.demo_component) %>
            </div>
          <% end %>

          <!-- Action Footer -->
          <div class="flex items-center justify-between text-indigo-600 dark:text-indigo-400">
            <span class="text-sm font-medium">
              Click to explore
            </span>
            <svg class="w-4 h-4 group-hover:translate-x-1 transition-transform" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
            </svg>
          </div>
        </div>
      </div>
    <% end %>
  </div>
  """
end

# 3. IMPROVED performance_stats_grid component  
def performance_stats_grid(assigns) do
  ~H"""
  <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
    <!-- Throughput -->
    <div class="text-center group">
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700 hover:shadow-xl transition-all duration-300 transform group-hover:-translate-y-1">
        <div class="p-6">
          <div class="w-16 h-16 mx-auto mb-4 bg-indigo-600 rounded-lg flex items-center justify-center">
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
          <div class="text-sm text-emerald-600 dark:text-emerald-400 font-medium">
            +<%= @stats.throughput_growth %>% vs last month
          </div>
        </div>
      </div>
    </div>

    <!-- Latency -->
    <div class="text-center group">
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700 hover:shadow-xl transition-all duration-300 transform group-hover:-translate-y-1">
        <div class="p-6">
          <div class="w-16 h-16 mx-auto mb-4 bg-emerald-600 rounded-lg flex items-center justify-center">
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
          <div class="text-sm text-emerald-600 dark:text-emerald-400 font-medium">
            -<%= @stats.latency_improvement %>% improvement
          </div>
        </div>
      </div>
    </div>

    <!-- Uptime -->
    <div class="text-center group">
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700 hover:shadow-xl transition-all duration-300 transform group-hover:-translate-y-1">
        <div class="p-6">
          <div class="w-16 h-16 mx-auto mb-4 bg-indigo-600 rounded-lg flex items-center justify-center">
            <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
            </svg>
          </div>
          <div class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
            <%= @stats.uptime %>%
          </div>
          <div class="text-lg text-gray-600 dark:text-gray-400 mb-1">
            Uptime
          </div>
          <div class="text-sm text-emerald-600 dark:text-emerald-400 font-medium">
            <%= @stats.uptime_days %> days continuous
          </div>
        </div>
      </div>
    </div>

    <!-- Active Adapters -->
    <div class="text-center group">
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700 hover:shadow-xl transition-all duration-300 transform group-hover:-translate-y-1">
        <div class="p-6">
          <div class="w-16 h-16 mx-auto mb-4 bg-emerald-600 rounded-lg flex items-center justify-center">
            <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 12h14M5 12a2 2 0 01-2-2V6a2 2 0 012-2h14a2 2 0 012 2v4a2 2 0 01-2 2M5 12a2 2 0 00-2 2v4a2 2 0 002 2h14a2 2 0 002-2v-4a2 2 0 00-2-2" />
            </svg>
          </div>
          <div class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
            <%= @stats.active_adapters %>
          </div>
          <div class="text-lg text-gray-600 dark:text-gray-400 mb-1">
            Active Adapters
          </div>
          <div class="text-sm text-emerald-600 dark:text-emerald-400 font-medium">
            All systems operational
          </div>
        </div>
      </div>
    </div>
  </div>
  """
end

# 4. IMPROVED section background patterns
# Replace this pattern:
# <section class="py-16 bg-white/50 dark:bg-gray-800/50 backdrop-blur-sm">
# With this:
# <section class="py-16 bg-white dark:bg-gray-900">

# 5. IMPROVED adapter status patterns  
# Change status indicator colors:
# "healthy" -> "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"
# "warning" -> "bg-amber-100 text-amber-800 dark:bg-amber-900 dark:text-amber-300"
# "error" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

# These improvements provide:
# 1. Consistent Flowbite card structure (header/content separation)
# 2. Standardized spacing (gap-6, p-6, px-6 py-4)
# 3. Approved color palette (emerald, indigo, amber)
# 4. Professional shadow and border patterns
# 5. Improved accessibility and visual hierarchy