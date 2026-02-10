defmodule PrismaticWeb.Academy.DashboardLive do
  @moduledoc """
  Academy Dashboard - Main landing page for Prismatic Academy.

  Features:
  - Overview stats (total cases, active sessions, completion rate, health)
  - Cases grid with difficulty badges, duration, and tags
  - Quick navigation to case details and learning paths

  Route: /academy
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Prismatic Academy")
      |> load_dashboard_data()

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Breadcrumb -->
      <nav class="flex mb-4" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <span class="inline-flex items-center text-sm font-medium text-gray-700 dark:text-gray-300">
              <svg
                class="w-3 h-3 mr-2.5"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path d="M10.707 2.293a1 1 0 00-1.414 0l-7 7a1 1 0 001.414 1.414L4 10.414V17a1 1 0 001 1h2a1 1 0 001-1v-2a1 1 0 011-1h2a1 1 0 011 1v2a1 1 0 001 1h2a1 1 0 001-1v-6.586l.293.293a1 1 0 001.414-1.414l-7-7z" />
              </svg>
              Academy
            </span>
          </li>
        </ol>
      </nav>
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
          Prismatic Academy
        </h1>
        <p class="mt-2 text-gray-600 dark:text-gray-400">
          Interactive learning platform with evidence-based cases and real-world scenarios
        </p>
      </div>
      <!-- Stats Grid -->
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-8">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Total Cases</div>
          <div class="text-2xl font-bold text-gray-900 dark:text-white mt-1">
            {@stats.total_cases}
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Active Sessions</div>
          <div class="text-2xl font-bold text-blue-600 mt-1">
            {@stats.active_sessions}
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Completion Rate</div>
          <div class="text-2xl font-bold text-green-600 mt-1">
            {@stats.completion_rate}
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="flex items-center justify-between">
            <div class="text-sm text-gray-500 dark:text-gray-400">Health</div>
            <span class={health_indicator_class(@stats.health_status)}>
              {@stats.health_status}
            </span>
          </div>
          <div class="text-2xl font-bold text-gray-900 dark:text-white mt-1">
            {@stats.total_users}
            <span class="text-sm font-normal text-gray-500 dark:text-gray-400">users</span>
          </div>
        </div>
      </div>
      <!-- Cases Grid -->
      <div class="mb-8">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
            Available Cases
          </h2>
          <span class="text-sm text-gray-500 dark:text-gray-400">
            {@stats.total_cases} cases available
          </span>
        </div>

        <%= if Enum.empty?(@cases) do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
              />
            </svg>
            <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">
              No cases available
            </h3>
            <p class="mt-2 text-sm text-gray-500 dark:text-gray-400 max-w-sm mx-auto">
              Academy cases are being prepared. Check back soon for interactive learning scenarios.
            </p>
          </div>
        <% else %>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            <%= for academy_case <- @cases do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow hover:shadow-lg transition-shadow flex flex-col">
                <div class="p-6 flex-1">
                  <!-- Difficulty + Lab Type -->
                  <div class="flex items-center gap-2 mb-3">
                    <span class={difficulty_badge_class(academy_case.difficulty)}>
                      {academy_case.difficulty}
                    </span>
                    <span class="px-2 py-0.5 text-xs font-medium rounded bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300">
                      {academy_case.lab_type}
                    </span>
                  </div>
                  <!-- Title -->
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
                    {academy_case.title}
                  </h3>
                  <!-- Description -->
                  <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
                    {academy_case.description}
                  </p>
                  <!-- Duration -->
                  <div class="flex items-center gap-1.5 text-sm text-gray-500 dark:text-gray-400 mb-3">
                    <svg
                      class="w-4 h-4"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                    <span>{academy_case.estimated_duration} min</span>
                  </div>
                  <!-- Tags -->
                  <div class="flex flex-wrap gap-1.5">
                    <%= for tag <- academy_case.tags do %>
                      <span class="px-2 py-0.5 text-xs rounded-full bg-blue-50 text-blue-700 dark:bg-blue-900/30 dark:text-blue-300">
                        {tag}
                      </span>
                    <% end %>
                  </div>
                </div>
                <!-- Action -->
                <div class="px-6 pb-6">
                  <.link
                    navigate={~p"/academy/cases/#{academy_case.slug}"}
                    class="inline-flex items-center justify-center w-full gap-2 px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 transition-colors"
                  >
                    <svg
                      class="w-4 h-4"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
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
                    Start Case
                  </.link>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
      <!-- Analytics Summary -->
      <%= if @analytics do %>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <!-- Learning Effectiveness -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-4">
              Learning Effectiveness
            </h3>
            <div class="space-y-3">
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-300">Knowledge Retention</span>
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {format_percentage(@analytics.learning_effectiveness.knowledge_retention_rate)}
                </span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                <div
                  class="bg-green-500 h-2 rounded-full"
                  style={"width: #{round(@analytics.learning_effectiveness.knowledge_retention_rate * 100)}%"}
                >
                </div>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-300">Skill Improvement</span>
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {@analytics.learning_effectiveness.skill_improvement_score}/10
                </span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                <div
                  class="bg-blue-500 h-2 rounded-full"
                  style={"width: #{round(@analytics.learning_effectiveness.skill_improvement_score * 10)}%"}
                >
                </div>
              </div>
            </div>
          </div>
          <!-- User Engagement -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-4">
              User Engagement
            </h3>
            <div class="space-y-4">
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-300">Daily Active</span>
                <span class="text-sm font-bold text-gray-900 dark:text-white">
                  {@analytics.user_engagement.daily_active_users}
                </span>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-300">Weekly Active</span>
                <span class="text-sm font-bold text-gray-900 dark:text-white">
                  {@analytics.user_engagement.weekly_active_users}
                </span>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-300">Monthly Active</span>
                <span class="text-sm font-bold text-gray-900 dark:text-white">
                  {@analytics.user_engagement.monthly_active_users}
                </span>
              </div>
            </div>
          </div>
          <!-- Case Completion Rates -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-4">
              Case Completion Rates
            </h3>
            <div class="space-y-3">
              <%= for {case_slug, rate} <- @analytics.cases_by_completion_rate do %>
                <div>
                  <div class="flex items-center justify-between mb-1">
                    <span class="text-xs text-gray-600 dark:text-gray-300 truncate max-w-[160px]">
                      {format_case_slug(case_slug)}
                    </span>
                    <span class="text-xs font-medium text-gray-900 dark:text-white">
                      {format_percentage(rate)}
                    </span>
                  </div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-1.5">
                    <div
                      class={completion_bar_class(rate)}
                      style={"width: #{round(rate * 100)}%"}
                    >
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Data loading

  defp load_dashboard_data(socket) do
    cases = load_cases()
    analytics = load_analytics()
    health = load_health()

    stats = build_stats(cases, analytics, health)

    socket
    |> assign(:cases, cases)
    |> assign(:analytics, analytics)
    |> assign(:stats, stats)
  end

  @spec load_cases() :: [map()]
  defp load_cases do
    case PrismaticAcademy.list_cases() do
      {:ok, cases} -> cases
      {:error, _reason} -> []
    end
  end

  @spec load_analytics() :: map() | nil
  defp load_analytics do
    case PrismaticAcademy.get_analytics() do
      {:ok, analytics} -> analytics
      {:error, _reason} -> nil
    end
  end

  @spec load_health() :: map() | nil
  defp load_health do
    case PrismaticAcademy.health_check() do
      {:ok, health} -> health
      {:error, _reason} -> nil
    end
  end

  @spec build_stats([map()], map() | nil, map() | nil) :: map()
  defp build_stats(cases, analytics, health) do
    %{
      total_cases: length(cases),
      active_sessions: get_in_safe(health, [:active_sessions], 0),
      completion_rate: format_completion_rate(analytics),
      health_status: get_in_safe(health, [:status], :unknown),
      total_users: get_in_safe(analytics, [:total_users], 0)
    }
  end

  # Formatting helpers

  @spec format_completion_rate(map() | nil) :: String.t()
  defp format_completion_rate(nil), do: "N/A"

  defp format_completion_rate(analytics) do
    rate = Map.get(analytics, :completion_rate, 0)
    "#{round(rate * 100)}%"
  end

  @spec format_percentage(number()) :: String.t()
  defp format_percentage(value) when is_number(value) do
    "#{round(value * 100)}%"
  end

  defp format_percentage(_value), do: "N/A"

  @spec format_case_slug(String.t()) :: String.t()
  defp format_case_slug(slug) when is_binary(slug) do
    slug
    |> String.replace("-", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_case_slug(slug), do: to_string(slug)

  # Style helpers

  @spec difficulty_badge_class(atom()) :: String.t()
  defp difficulty_badge_class(difficulty) do
    base = "px-2 py-0.5 text-xs font-medium rounded"

    case difficulty do
      :beginner ->
        "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

      :intermediate ->
        "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

      :advanced ->
        "#{base} bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

      _ ->
        "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  @spec health_indicator_class(atom()) :: String.t()
  defp health_indicator_class(status) do
    base = "px-2 py-0.5 text-xs font-medium rounded"

    case status do
      :healthy ->
        "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

      :degraded ->
        "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

      :unhealthy ->
        "#{base} bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

      _ ->
        "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  @spec completion_bar_class(number()) :: String.t()
  defp completion_bar_class(rate) when is_number(rate) do
    base = "h-1.5 rounded-full"

    cond do
      rate >= 0.8 -> "#{base} bg-green-500"
      rate >= 0.6 -> "#{base} bg-blue-500"
      rate >= 0.4 -> "#{base} bg-yellow-500"
      true -> "#{base} bg-red-500"
    end
  end

  defp completion_bar_class(_rate), do: "h-1.5 rounded-full bg-gray-500"

  @spec get_in_safe(map() | nil, [atom()], term()) :: term()
  defp get_in_safe(nil, _keys, default), do: default

  defp get_in_safe(data, keys, default) when is_map(data) do
    Enum.reduce_while(keys, data, fn key, acc ->
      case acc do
        %{^key => value} -> {:cont, value}
        _ -> {:halt, default}
      end
    end)
  end

  defp get_in_safe(_data, _keys, default), do: default
end
