defmodule PrismaticWeb.IntelligenceLive.DebtLive do
  @moduledoc """
  Architecture Debt Monitor Dashboard.

  Real-time LiveView dashboard for tracking architecture debt:
  - Debt inventory with categorization (coupling, complexity, duplication, design)
  - Debt velocity tracking (accumulation vs. payoff rate)
  - Impact assessment per application
  - Priority-ordered remediation queue
  - Trend visualization with burndown projections

  Subscribes to `architecture:debt` PubSub topic for live updates.
  Auto-refreshes every 15 seconds.

  Route: /intelligence/debt
  """

  use PrismaticWeb, :live_view

  require Logger

  @pubsub_topic "architecture:debt"
  @refresh_interval 15_000

  @debt_categories ~w(coupling complexity duplication design staleness)a

  # ============================================================================
  # Lifecycle Callbacks
  # ============================================================================

  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)
      Process.send_after(self(), :refresh_data, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "Architecture Debt Monitor")
      |> assign(:loading, false)
      |> assign(:selected_category, nil)
      |> assign(:sort_by, :severity)
      |> assign(:sort_dir, :desc)
      |> load_debt_summary()
      |> load_debt_items()
      |> load_velocity_data()
      |> load_app_impact()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_params(params, _url, socket) do
    category =
      case Map.get(params, "category") do
        nil -> nil
        cat -> safe_to_existing_atom(cat)
      end

    {:noreply, assign(socket, :selected_category, category)}
  end

  # ============================================================================
  # Event Handlers
  # ============================================================================

  @impl true
  @spec handle_event(String.t(), map(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_debt_summary()
      |> load_debt_items()
      |> load_velocity_data()
      |> load_app_impact()
      |> assign(:loading, false)

    {:noreply, socket}
  end

  def handle_event("filter_category", %{"category" => "all"}, socket) do
    {:noreply, assign(socket, :selected_category, nil)}
  end

  def handle_event("filter_category", %{"category" => category}, socket) do
    atom_cat = safe_to_existing_atom(category)
    {:noreply, assign(socket, :selected_category, atom_cat)}
  end

  def handle_event("sort_by", %{"field" => field}, socket) do
    atom_field = safe_to_existing_atom(field)
    current_sort = socket.assigns.sort_by

    {sort_by, sort_dir} =
      if atom_field == current_sort do
        {atom_field, toggle_sort_dir(socket.assigns.sort_dir)}
      else
        {atom_field, :desc}
      end

    socket =
      socket
      |> assign(:sort_by, sort_by)
      |> assign(:sort_dir, sort_dir)
      |> load_debt_items()

    {:noreply, socket}
  end

  # ============================================================================
  # PubSub Handlers
  # ============================================================================

  @impl true
  def handle_info(:refresh_data, socket) do
    Process.send_after(self(), :refresh_data, @refresh_interval)

    socket =
      socket
      |> load_debt_summary()
      |> load_velocity_data()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:debt_update, _data}, socket) do
    socket =
      socket
      |> load_debt_summary()
      |> load_debt_items()

    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # ============================================================================
  # Render
  # ============================================================================

  @impl true
  @spec render(Phoenix.LiveView.Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen" data-test="intelligence-debt-live">
      <!-- Header -->
      <div class="mb-8">
        <div class="flex items-center justify-between flex-wrap gap-4">
          <div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              Architecture Debt Monitor
            </h1>
            <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
              Track, prioritize, and eliminate architecture debt across the platform
            </p>
          </div>
          <button
            phx-click="refresh"
            class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800"
            aria-label="Refresh debt data"
          >
            Refresh
          </button>
        </div>
      </div>

      <!-- Summary Cards -->
      <div class="mb-8 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Total Debt Items</div>
          <div class="text-3xl font-bold text-gray-900 dark:text-white mt-1">{@summary.total_items}</div>
          <div class={"text-xs mt-1 #{velocity_color(@summary.velocity)}"}>
            {velocity_label(@summary.velocity)} velocity
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Critical Items</div>
          <div class="text-3xl font-bold text-red-600 dark:text-red-400 mt-1">{@summary.critical_count}</div>
          <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
            Require immediate attention
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Debt Score</div>
          <div class={"text-3xl font-bold mt-1 #{debt_score_color(@summary.debt_score)}"}>{@summary.debt_score}</div>
          <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
            Lower is better (0 = debt-free)
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Payoff ETA</div>
          <div class="text-3xl font-bold text-gray-900 dark:text-white mt-1">{@summary.payoff_eta}</div>
          <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
            At current payoff rate
          </div>
        </div>
      </div>

      <!-- Velocity Chart -->
      <div class="mb-8">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Debt Velocity Trend
          </h2>
          <div class="h-64">
            <canvas
              id="debt-velocity-chart"
              phx-hook="DebtVelocityChart"
              data-chart-data={Jason.encode!(@velocity_chart_data)}
              phx-update="ignore"
              role="img"
              aria-label="Architecture debt velocity trend showing accumulation vs payoff rate"
            >
            </canvas>
          </div>
        </div>
      </div>

      <!-- Category Breakdown + App Impact -->
      <div class="mb-8 grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Category Breakdown -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Debt by Category
          </h2>
          <div class="space-y-3">
            <button
              phx-click="filter_category"
              phx-value-category="all"
              class={"w-full text-left px-3 py-2 rounded-lg text-sm #{if @selected_category == nil, do: "bg-blue-50 dark:bg-blue-900/20 text-blue-700 dark:text-blue-300", else: "hover:bg-gray-50 dark:hover:bg-gray-700 text-gray-700 dark:text-gray-300"}"}
              aria-label="Show all categories"
            >
              All Categories ({@summary.total_items})
            </button>
            <%= for category <- @debt_categories do %>
              <button
                phx-click="filter_category"
                phx-value-category={category}
                class={"w-full text-left px-3 py-2 rounded-lg text-sm flex items-center justify-between #{if @selected_category == category, do: "bg-blue-50 dark:bg-blue-900/20 text-blue-700 dark:text-blue-300", else: "hover:bg-gray-50 dark:hover:bg-gray-700 text-gray-700 dark:text-gray-300"}"}
                aria-label={"Filter by #{category}"}
              >
                <span class="capitalize">{format_category(category)}</span>
                <span class="text-xs bg-gray-100 dark:bg-gray-700 px-2 py-0.5 rounded-full">
                  {count_by_category(category, @debt_items)}
                </span>
              </button>
            <% end %>
          </div>
        </div>

        <!-- App Impact -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Impact by Application
          </h2>
          <div class="space-y-3">
            <%= for app <- @app_impact do %>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-700 dark:text-gray-300">{app.name}</span>
                <div class="flex items-center gap-2">
                  <div class="w-32 bg-gray-200 rounded-full h-2 dark:bg-gray-700">
                    <div
                      class={"h-2 rounded-full #{impact_bar_color(app.impact_score)}"}
                      style={"width: #{min(100, app.impact_score)}%"}
                      role="progressbar"
                      aria-valuenow={app.impact_score}
                      aria-valuemin="0"
                      aria-valuemax="100"
                    >
                    </div>
                  </div>
                  <span class="text-xs text-gray-500 dark:text-gray-400 w-8 text-right">
                    {app.debt_count}
                  </span>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>

      <!-- Debt Items Table -->
      <div class="mb-8">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Debt Items
            <%= if @selected_category do %>
              <span class="text-sm font-normal text-gray-500 dark:text-gray-400 ml-2">
                (filtered: {format_category(@selected_category)})
              </span>
            <% end %>
          </h2>
          <div class="overflow-x-auto">
            <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400" role="table">
              <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                <tr>
                  <th
                    scope="col"
                    class="px-6 py-3 cursor-pointer hover:text-blue-600"
                    phx-click="sort_by"
                    phx-value-field="category"
                    aria-label="Sort by category"
                  >
                    Category {sort_indicator(:category, @sort_by, @sort_dir)}
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 cursor-pointer hover:text-blue-600"
                    phx-click="sort_by"
                    phx-value-field="severity"
                    aria-label="Sort by severity"
                  >
                    Severity {sort_indicator(:severity, @sort_by, @sort_dir)}
                  </th>
                  <th scope="col" class="px-6 py-3">Description</th>
                  <th scope="col" class="px-6 py-3">Application</th>
                  <th
                    scope="col"
                    class="px-6 py-3 cursor-pointer hover:text-blue-600"
                    phx-click="sort_by"
                    phx-value-field="impact"
                    aria-label="Sort by impact"
                  >
                    Impact {sort_indicator(:impact, @sort_by, @sort_dir)}
                  </th>
                </tr>
              </thead>
              <tbody>
                <%= for item <- filtered_debt_items(@debt_items, @selected_category) do %>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                    <td class="px-6 py-4 capitalize">{format_category(item.category)}</td>
                    <td class="px-6 py-4">
                      <span class={"px-2 py-1 rounded text-xs font-medium #{severity_class(item.severity)}"}>
                        {item.severity}
                      </span>
                    </td>
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      {item.description}
                    </td>
                    <td class="px-6 py-4">{item.application}</td>
                    <td class="px-6 py-4">
                      <span class={"font-medium #{impact_color(item.impact)}"}>
                        {item.impact}
                      </span>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>

      <!-- Navigation Links -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <.link
          navigate="/intelligence/quality"
          class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">Quality Predictions</h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            ML-powered quality score forecasting
          </p>
        </.link>
        <.link
          navigate="/intelligence/integration"
          class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">Integration Health</h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Cross-application integration health map
          </p>
        </.link>
        <.link
          navigate="/intelligence/healing"
          class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">Self-Healing</h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Autonomous healing operations status
          </p>
        </.link>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Private Functions - Data Loading
  # ============================================================================

  defp load_debt_summary(socket) do
    items = generate_debt_inventory()
    critical_count = Enum.count(items, fn i -> i.severity == "critical" end)

    summary = %{
      total_items: length(items),
      critical_count: critical_count,
      debt_score: calculate_debt_score(items),
      payoff_eta: estimate_payoff_eta(items),
      velocity: determine_velocity(items)
    }

    assign(socket, :summary, summary)
  end

  defp load_debt_items(socket) do
    items =
      generate_debt_inventory()
      |> sort_items(socket.assigns[:sort_by] || :severity, socket.assigns[:sort_dir] || :desc)

    socket
    |> assign(:debt_items, items)
    |> assign(:debt_categories, @debt_categories)
  end

  defp load_velocity_data(socket) do
    chart_data = %{
      labels: ~w(W-8 W-7 W-6 W-5 W-4 W-3 W-2 W-1 Now),
      accumulated: [12, 15, 14, 18, 16, 13, 11, 9, 7],
      resolved: [3, 5, 4, 6, 8, 7, 8, 9, 10],
      net: [9, 10, 10, 12, 8, 6, 3, 0, -3]
    }

    assign(socket, :velocity_chart_data, chart_data)
  end

  defp load_app_impact(socket) do
    apps = [
      %{name: "prismatic_web", debt_count: 3, impact_score: 25},
      %{name: "prismatic_api", debt_count: 2, impact_score: 18},
      %{name: "prismatic_agents", debt_count: 4, impact_score: 35},
      %{name: "prismatic_storage_ets", debt_count: 1, impact_score: 10},
      %{name: "prismatic_perimeter", debt_count: 2, impact_score: 20},
      %{name: "prismatic_claude", debt_count: 1, impact_score: 12}
    ]

    assign(socket, :app_impact, Enum.sort_by(apps, & &1.impact_score, :desc))
  end

  # ============================================================================
  # Private Functions - Debt Analysis
  # ============================================================================

  defp generate_debt_inventory do
    [
      %{
        id: "DEBT-001",
        category: :coupling,
        severity: "high",
        description: "Tight coupling between prismatic_agents and prismatic_web event handlers",
        application: "prismatic_agents",
        impact: 8,
        created_at: ~D[2025-12-15]
      },
      %{
        id: "DEBT-002",
        category: :complexity,
        severity: "medium",
        description: "Router module exceeds complexity threshold (cyclomatic: 45)",
        application: "prismatic_web",
        impact: 6,
        created_at: ~D[2026-01-10]
      },
      %{
        id: "DEBT-003",
        category: :duplication,
        severity: "low",
        description: "Duplicate PubSub subscription patterns across LiveView modules",
        application: "prismatic_web",
        impact: 3,
        created_at: ~D[2026-01-20]
      },
      %{
        id: "DEBT-004",
        category: :design,
        severity: "high",
        description: "Missing supervision tree documentation for agent subsystem",
        application: "prismatic_agents",
        impact: 7,
        created_at: ~D[2025-11-30]
      },
      %{
        id: "DEBT-005",
        category: :staleness,
        severity: "medium",
        description: "Deprecated ETS adapter patterns not yet migrated",
        application: "prismatic_storage_ets",
        impact: 5,
        created_at: ~D[2026-01-05]
      },
      %{
        id: "DEBT-006",
        category: :coupling,
        severity: "medium",
        description: "API controller depends on internal web module interfaces",
        application: "prismatic_api",
        impact: 5,
        created_at: ~D[2026-01-15]
      },
      %{
        id: "DEBT-007",
        category: :complexity,
        severity: "critical",
        description: "Intelligence fusion engine has excessive branching (nesting depth: 7)",
        application: "prismatic_agents",
        impact: 9,
        created_at: ~D[2025-12-01]
      }
    ]
  end

  defp calculate_debt_score(items) do
    items
    |> Enum.map(& &1.impact)
    |> Enum.sum()
  end

  defp estimate_payoff_eta(items) do
    total_impact = Enum.sum(Enum.map(items, & &1.impact))

    cond do
      total_impact <= 0 -> "Debt-free"
      total_impact <= 10 -> "< 1 week"
      total_impact <= 30 -> "2-3 weeks"
      total_impact <= 60 -> "1-2 months"
      true -> "3+ months"
    end
  end

  defp determine_velocity(items) do
    total = length(items)

    cond do
      total <= 3 -> :decreasing
      total <= 7 -> :stable
      true -> :increasing
    end
  end

  defp sort_items(items, :severity, dir) do
    severity_order = %{"critical" => 4, "high" => 3, "medium" => 2, "low" => 1}

    Enum.sort_by(items, fn item -> Map.get(severity_order, item.severity, 0) end, dir)
  end

  defp sort_items(items, :impact, dir) do
    Enum.sort_by(items, & &1.impact, dir)
  end

  defp sort_items(items, :category, dir) do
    Enum.sort_by(items, fn item -> to_string(item.category) end, dir)
  end

  defp sort_items(items, _field, _dir), do: items

  defp filtered_debt_items(items, nil), do: items

  defp filtered_debt_items(items, category) do
    Enum.filter(items, fn item -> item.category == category end)
  end

  defp count_by_category(category, items) do
    Enum.count(items, fn item -> item.category == category end)
  end

  defp toggle_sort_dir(:asc), do: :desc
  defp toggle_sort_dir(:desc), do: :asc

  # ============================================================================
  # Private Functions - Formatting
  # ============================================================================

  defp format_category(category) when is_atom(category), do: to_string(category)
  defp format_category(category) when is_binary(category), do: category

  defp velocity_color(:decreasing), do: "text-green-600 dark:text-green-400"
  defp velocity_color(:stable), do: "text-blue-600 dark:text-blue-400"
  defp velocity_color(:increasing), do: "text-red-600 dark:text-red-400"

  defp velocity_label(:decreasing), do: "Decreasing"
  defp velocity_label(:stable), do: "Stable"
  defp velocity_label(:increasing), do: "Increasing"

  defp debt_score_color(score) when score <= 10, do: "text-green-600 dark:text-green-400"
  defp debt_score_color(score) when score <= 30, do: "text-yellow-600 dark:text-yellow-400"
  defp debt_score_color(_), do: "text-red-600 dark:text-red-400"

  defp severity_class("critical"),
    do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp severity_class("high"),
    do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

  defp severity_class("medium"),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp severity_class("low"),
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp severity_class(_),
    do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp impact_color(impact) when impact >= 8, do: "text-red-600 dark:text-red-400"
  defp impact_color(impact) when impact >= 5, do: "text-yellow-600 dark:text-yellow-400"
  defp impact_color(_), do: "text-green-600 dark:text-green-400"

  defp impact_bar_color(score) when score >= 70, do: "bg-red-600"
  defp impact_bar_color(score) when score >= 40, do: "bg-yellow-500"
  defp impact_bar_color(_), do: "bg-green-600"

  defp sort_indicator(field, field, :asc), do: "^"
  defp sort_indicator(field, field, :desc), do: "v"
  defp sort_indicator(_field, _current, _dir), do: ""

  defp safe_to_existing_atom(str) when is_binary(str) do
    String.to_existing_atom(str)
  rescue
    ArgumentError -> nil
  end

  defp safe_to_existing_atom(_), do: nil
end
