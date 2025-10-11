defmodule PrismaticWeb.Telemetry.AuthSecurityPage do
  @moduledoc """
  Custom Phoenix LiveDashboard page for authentication security monitoring.

  Displays real-time metrics for:
  - User cache performance (hit rate, latency, memory)
  - Token cleanup status and history
  - Rate limiting violations and active lockouts
  - Account security events and trends

  ## Usage

  Add to LiveDashboard configuration in `config/config.exs`:

      config :prismatic_web, :live_dashboard,
        additional_pages: [
          auth_security: {PrismaticWeb.Telemetry.AuthSecurityPage, []}
        ]
  """

  use Phoenix.LiveDashboard.PageBuilder

  alias PrismaticWeb.Telemetry.AuthMetrics

  @impl true
  def menu_link(_, _) do
    {:ok, "Auth Security"}
  end

  @impl true
  def render_page(_assigns) do
    # TODO: Fix nav_bar and nav_item functions - they conflict with Phoenix.LiveDashboard.PageBuilder
    # nav_bar([
    #   nav_item("Overview", "overview"),
    #   nav_item("Cache", "cache"),
    #   nav_item("Token Cleanup", "token_cleanup"),
    #   nav_item("Rate Limiting", "rate_limiting"),
    #   nav_item("Account Security", "account_security")
    # ])
    []
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <%= case @page.node do %>
        <% :overview -> %>
          <%= render_overview(assigns) %>
        <% :cache -> %>
          <%= render_cache_details(assigns) %>
        <% :token_cleanup -> %>
          <%= render_token_cleanup(assigns) %>
        <% :rate_limiting -> %>
          <%= render_rate_limiting(assigns) %>
        <% :account_security -> %>
          <%= render_account_security(assigns) %>
      <% end %>
    </div>
    """
  end

  defp render_overview(assigns) do
    stats = AuthMetrics.get_stats()
    health = AuthMetrics.health_status()

    assigns =
      assigns
      |> assign(:stats, stats)
      |> assign(:health, health)

    ~H"""
    <div class="space-y-6">
      <!-- Health Status Card -->
      <.custom_card title="System Health">
        <div class="flex items-center space-x-4">
          <div class={"text-4xl #{health_color(@health.status)}"}>
            <%= health_icon(@health.status) %>
          </div>
          <div>
            <h3 class="text-lg font-semibold"><%= format_status(@health.status) %></h3>
            <p class="text-sm text-gray-600">Last updated: <%= DateTime.utc_now() %></p>
          </div>
        </div>

        <div class="mt-4 grid grid-cols-3 gap-4">
          <div class="text-center">
            <div class="text-2xl font-bold"><%= Float.round(@health.cache_hit_rate * 100, 1) %>%</div>
            <div class="text-sm text-gray-600">Cache Hit Rate</div>
            <div class={"text-xs #{check_color(@health.checks.cache_performance)}"}>
              <%= format_check(@health.checks.cache_performance) %>
            </div>
          </div>

          <div class="text-center">
            <div class="text-2xl font-bold"><%= format_duration(@health.cleanup_delay_seconds) %></div>
            <div class="text-sm text-gray-600">Cleanup Delay</div>
            <div class={"text-xs #{check_color(@health.checks.token_cleanup)}"}>
              <%= format_check(@health.checks.token_cleanup) %>
            </div>
          </div>

          <div class="text-center">
            <div class="text-2xl font-bold"><%= @health.active_lockouts %></div>
            <div class="text-sm text-gray-600">Active Lockouts</div>
            <div class={"text-xs #{check_color(@health.checks.lockout_threshold)}"}>
              <%= format_check(@health.checks.lockout_threshold) %>
            </div>
          </div>
        </div>
      </.custom_card>

      <!-- Quick Stats -->
      <div class="grid grid-cols-4 gap-4">
        <.stat_card
          title="Cache Hits"
          value={@stats.cache.hits}
          subtitle={"#{@stats.cache.hit_rate}% hit rate"}
          trend={:up}
        />

        <.stat_card
          title="Cleanup Runs"
          value={@stats.token_cleanup.total_runs}
          subtitle={"Last: #{format_time(@stats.token_cleanup.last_run_at)}"}
        />

        <.stat_card
          title="Rate Limit Blocks"
          value={@stats.rate_limiting.total_blocks}
          subtitle={"#{@stats.rate_limiting.active_lockouts} active"}
          trend={:down}
        />

        <.stat_card
          title="Account Lockouts"
          value={@stats.account_security.total_lockouts}
          subtitle={"#{@stats.account_security.currently_locked} locked"}
        />
      </div>
    </div>
    """
  end

  defp render_cache_details(assigns) do
    stats = AuthMetrics.get_stats()
    cache_stats = stats.cache

    assigns = assign(assigns, :cache, cache_stats)

    ~H"""
    <div class="space-y-6">
      <.custom_card title="Cache Performance">
        <div class="grid grid-cols-2 gap-6">
          <!-- Hit Rate -->
          <div>
            <h4 class="text-sm font-semibold mb-2">Hit Rate</h4>
            <div class="text-4xl font-bold text-blue-600"><%= @cache.hit_rate %>%</div>
            <div class="text-sm text-gray-600 mt-1">
              <%= @cache.hits %> hits / <%= @cache.total_lookups %> total
            </div>
            <.progress_bar percent={@cache.hit_rate} />
          </div>

          <!-- Memory Usage -->
          <div>
            <h4 class="text-sm font-semibold mb-2">Memory Usage</h4>
            <div class="text-4xl font-bold text-purple-600"><%= @cache.memory_mb %> MB</div>
            <div class="text-sm text-gray-600 mt-1">
              <%= @cache.size %> entries cached
            </div>
          </div>
        </div>

        <div class="mt-6 grid grid-cols-3 gap-4 pt-4 border-t">
          <div class="text-center">
            <div class="text-lg font-semibold"><%= @cache.hits %></div>
            <div class="text-xs text-gray-600">Cache Hits</div>
          </div>

          <div class="text-center">
            <div class="text-lg font-semibold"><%= @cache.misses %></div>
            <div class="text-xs text-gray-600">Cache Misses</div>
          </div>

          <div class="text-center">
            <div class="text-lg font-semibold"><%= @cache.size %></div>
            <div class="text-xs text-gray-600">Total Entries</div>
          </div>
        </div>
      </.custom_card>

      <.custom_card title="Performance Recommendations">
        <%= if @cache.hit_rate < 90 do %>
          <div class="p-4 bg-yellow-50 border border-yellow-200 rounded">
            <h5 class="font-semibold text-yellow-800">⚠️ Low Hit Rate</h5>
            <p class="text-sm text-yellow-700 mt-1">
              Cache hit rate is below 90%. Consider:
            </p>
            <ul class="text-sm text-yellow-700 mt-2 ml-4 list-disc">
              <li>Increasing cache TTL</li>
              <li>Reviewing cache invalidation patterns</li>
              <li>Checking for frequent user updates</li>
            </ul>
          </div>
        <% end %>

        <%= if @cache.memory_mb > 100 do %>
          <div class="p-4 bg-orange-50 border border-orange-200 rounded mt-4">
            <h5 class="font-semibold text-orange-800">⚠️ High Memory Usage</h5>
            <p class="text-sm text-orange-700 mt-1">
              Cache memory exceeds 100MB. Consider:
            </p>
            <ul class="text-sm text-orange-700 mt-2 ml-4 list-disc">
              <li>Reducing cache TTL</li>
              <li>Implementing entry size limits</li>
              <li>Enabling LRU eviction</li>
            </ul>
          </div>
        <% end %>
      </.custom_card>
    </div>
    """
  end

  defp render_token_cleanup(assigns) do
    stats = AuthMetrics.get_stats()
    cleanup = stats.token_cleanup

    assigns = assign(assigns, :cleanup, cleanup)

    ~H"""
    <div class="space-y-6">
      <.custom_card title="Token Cleanup Status">
        <div class="grid grid-cols-2 gap-6">
          <div>
            <h4 class="text-sm font-semibold mb-2">Last Run</h4>
            <div class="text-2xl font-bold">
              <%= format_time(@cleanup.last_run_at) %>
            </div>
            <div class="text-sm text-gray-600 mt-1">
              <%= @cleanup.last_run_deleted %> tokens deleted
            </div>
          </div>

          <div>
            <h4 class="text-sm font-semibold mb-2">Total Statistics</h4>
            <div class="text-2xl font-bold"><%= @cleanup.total_runs %></div>
            <div class="text-sm text-gray-600 mt-1">cleanup runs</div>
          </div>
        </div>

        <div class="mt-6 pt-4 border-t">
          <h4 class="text-sm font-semibold mb-3">Tokens Deleted by Type</h4>
          <div class="grid grid-cols-3 gap-4">
            <%= for {type, count} <- @cleanup.deleted_by_type do %>
              <div class="text-center p-3 bg-gray-50 rounded">
                <div class="text-lg font-semibold"><%= count %></div>
                <div class="text-xs text-gray-600"><%= format_token_type(type) %></div>
              </div>
            <% end %>
          </div>
        </div>
      </.custom_card>

      <.custom_card title="Cleanup Health">
        <%= if cleanup_delay_hours(@cleanup.last_run_at) > 25 do %>
          <div class="p-4 bg-red-50 border border-red-200 rounded">
            <h5 class="font-semibold text-red-800">🚨 Critical: Cleanup Overdue</h5>
            <p class="text-sm text-red-700 mt-1">
              Token cleanup hasn't run in <%= cleanup_delay_hours(@cleanup.last_run_at) %> hours.
            </p>
            <p class="text-sm text-red-700 mt-2">
              <strong>Action:</strong> Check TokenCleanup GenServer status and logs.
            </p>
          </div>
        <% else %>
          <div class="p-4 bg-green-50 border border-green-200 rounded">
            <h5 class="font-semibold text-green-800">✅ Cleanup Running Normally</h5>
            <p class="text-sm text-green-700 mt-1">
              Last cleanup was <%= cleanup_delay_hours(@cleanup.last_run_at) %> hours ago.
            </p>
          </div>
        <% end %>
      </.custom_card>
    </div>
    """
  end

  defp render_rate_limiting(assigns) do
    stats = AuthMetrics.get_stats()
    rate_limit = stats.rate_limiting

    assigns = assign(assigns, :rate_limit, rate_limit)

    ~H"""
    <div class="space-y-6">
      <.custom_card title="Rate Limiting Overview">
        <div class="grid grid-cols-2 gap-6">
          <div>
            <h4 class="text-sm font-semibold mb-2">Total Blocks</h4>
            <div class="text-4xl font-bold text-red-600"><%= @rate_limit.total_blocks %></div>
          </div>

          <div>
            <h4 class="text-sm font-semibold mb-2">Active Lockouts</h4>
            <div class="text-4xl font-bold text-orange-600"><%= @rate_limit.active_lockouts %></div>
          </div>
        </div>
      </.custom_card>

      <.custom_card title="Top Blocked IP Addresses">
        <%= if Enum.empty?(@rate_limit.top_blocked_ips) do %>
          <p class="text-gray-600 text-sm">No blocked IPs</p>
        <% else %>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200">
              <thead class="bg-gray-50">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">
                    IP Prefix
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">
                    Block Count
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">
                    Threat Level
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white divide-y divide-gray-200">
                <%= for {ip_prefix, count} <- @rate_limit.top_blocked_ips do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono">
                      <%= ip_prefix %>.x
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm">
                      <%= count %>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm">
                      <span class={"px-2 py-1 rounded text-xs #{threat_level_color(count)}"}>
                        <%= threat_level(count) %>
                      </span>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      </.custom_card>

      <%= if @rate_limit.total_blocks > 100 do %>
        <.custom_card title="⚠️ Attack Detection">
          <div class="p-4 bg-red-50 border border-red-200 rounded">
            <h5 class="font-semibold text-red-800">Possible Brute-Force Attack</h5>
            <p class="text-sm text-red-700 mt-1">
              High number of rate limit blocks detected (<%= @rate_limit.total_blocks %>).
            </p>
            <p class="text-sm text-red-700 mt-2">
              <strong>Recommended Actions:</strong>
            </p>
            <ul class="text-sm text-red-700 mt-2 ml-4 list-disc">
              <li>Review blocked IP addresses for patterns</li>
              <li>Consider adding top offenders to firewall</li>
              <li>Monitor for distributed attacks</li>
              <li>Check for credential stuffing attempts</li>
            </ul>
          </div>
        </.custom_card>
      <% end %>
    </div>
    """
  end

  defp render_account_security(assigns) do
    stats = AuthMetrics.get_stats()
    account = stats.account_security

    assigns = assign(assigns, :account, account)

    ~H"""
    <div class="space-y-6">
      <.custom_card title="Account Lockout Status">
        <div class="grid grid-cols-3 gap-6">
          <div class="text-center">
            <div class="text-3xl font-bold text-red-600"><%= @account.total_lockouts %></div>
            <div class="text-sm text-gray-600 mt-1">Total Lockouts</div>
          </div>

          <div class="text-center">
            <div class="text-3xl font-bold text-orange-600"><%= @account.currently_locked %></div>
            <div class="text-sm text-gray-600 mt-1">Currently Locked</div>
          </div>

          <div class="text-center">
            <div class="text-3xl font-bold text-green-600"><%= @account.unlocked_count %></div>
            <div class="text-sm text-gray-600 mt-1">Unlocked</div>
          </div>
        </div>
      </.custom_card>

      <%= if @account.currently_locked > 50 do %>
        <.custom_card title="🚨 Mass Lockout Alert">
          <div class="p-4 bg-red-50 border border-red-200 rounded">
            <h5 class="font-semibold text-red-800">High Number of Locked Accounts</h5>
            <p class="text-sm text-red-700 mt-1">
              <%= @account.currently_locked %> accounts are currently locked.
            </p>
            <p class="text-sm text-red-700 mt-2">
              <strong>Possible Causes:</strong>
            </p>
            <ul class="text-sm text-red-700 mt-2 ml-4 list-disc">
              <li>Credential stuffing attack in progress</li>
              <li>Database breach and password reuse</li>
              <li>Automated attack targeting multiple accounts</li>
            </ul>
            <p class="text-sm text-red-700 mt-3">
              <strong>Immediate Actions:</strong>
            </p>
            <ul class="text-sm text-red-700 mt-2 ml-4 list-disc">
              <li>Review attack patterns and source IPs</li>
              <li>Consider forcing password resets</li>
              <li>Implement additional authentication steps</li>
              <li>Contact affected users</li>
            </ul>
          </div>
        </.custom_card>
      <% end %>
    </div>
    """
  end

  # Helper Components

  defp custom_card(assigns) do
    ~H"""
    <div class="bg-white shadow rounded-lg p-6">
      <h3 class="text-lg font-semibold mb-4"><%= @title %></h3>
      <%= render_slot(@inner_block) %>
    </div>
    """
  end

  defp stat_card(assigns) do
    ~H"""
    <div class="bg-white shadow rounded-lg p-4">
      <div class="text-sm text-gray-600"><%= @title %></div>
      <div class="text-2xl font-bold mt-1"><%= @value %></div>
      <%= if assigns[:subtitle] do %>
        <div class="text-xs text-gray-500 mt-1"><%= @subtitle %></div>
      <% end %>
    </div>
    """
  end

  defp progress_bar(assigns) do
    ~H"""
    <div class="w-full bg-gray-200 rounded-full h-2 mt-2">
      <div
        class="bg-blue-600 h-2 rounded-full"
        style={"width: #{@percent}%"}
      >
      </div>
    </div>
    """
  end

  # Helper Functions

  defp health_color(:healthy), do: "text-green-600"
  defp health_color(:degraded), do: "text-yellow-600"
  defp health_color(:warning), do: "text-orange-600"
  defp health_color(:critical), do: "text-red-600"

  defp health_icon(:healthy), do: "✅"
  defp health_icon(:degraded), do: "⚠️"
  defp health_icon(:warning), do: "⚠️"
  defp health_icon(:critical), do: "🚨"

  defp format_status(:healthy), do: "System Healthy"
  defp format_status(:degraded), do: "Performance Degraded"
  defp format_status(:warning), do: "Warning"
  defp format_status(:critical), do: "Critical Issues"

  defp check_color(:pass), do: "text-green-600"
  defp check_color(:warn), do: "text-yellow-600"
  defp check_color(:fail), do: "text-red-600"

  defp format_check(:pass), do: "✓ Pass"
  defp format_check(:warn), do: "⚠ Warning"
  defp format_check(:fail), do: "✗ Fail"

  defp format_duration(seconds) when seconds < 60, do: "#{seconds}s"
  defp format_duration(seconds) when seconds < 3600, do: "#{div(seconds, 60)}m"
  defp format_duration(seconds), do: "#{Float.round(seconds / 3600, 1)}h"

  defp format_time(nil), do: "Never"

  defp format_time(datetime) do
    DateTime.diff(DateTime.utc_now(), datetime, :second)
    |> format_duration()
    |> then(&"#{&1} ago")
  end

  defp format_token_type(:session), do: "Session"
  defp format_token_type(:reset_password), do: "Password Reset"
  defp format_token_type(:confirm), do: "Confirmation"
  defp format_token_type(type), do: type |> to_string() |> String.capitalize()

  defp cleanup_delay_hours(nil), do: 999_999
  defp cleanup_delay_hours(last_run) do
    DateTime.diff(DateTime.utc_now(), last_run, :second)
    |> div(3600)
  end

  defp threat_level(count) when count > 100, do: "Critical"
  defp threat_level(count) when count > 50, do: "High"
  defp threat_level(count) when count > 20, do: "Medium"
  defp threat_level(_), do: "Low"

  defp threat_level_color(count) when count > 100, do: "bg-red-100 text-red-800"
  defp threat_level_color(count) when count > 50, do: "bg-orange-100 text-orange-800"
  defp threat_level_color(count) when count > 20, do: "bg-yellow-100 text-yellow-800"
  defp threat_level_color(_), do: "bg-green-100 text-green-800"
end
