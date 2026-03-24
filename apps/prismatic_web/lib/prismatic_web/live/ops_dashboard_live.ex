# TACH:PROPERTY_OK - LiveView module
# TACH:INTEGRATION_OK
defmodule PrismaticWeb.OpsDashboardLive do
  @moduledoc """
  Main Operations Dashboard displaying all 10 ops categories.

  Provides centralized access to all operational domains, their societies,
  applications, and real-time status monitoring.
  """

  use PrismaticWeb, :live_view

  require Logger

  alias Prismatic.Societies.BlackOpsSociety
  alias Prismatic.Societies.CognitiveOpsSociety
  alias Prismatic.Societies.DefensiveOpsSociety
  alias Prismatic.Societies.GrayOpsSociety
  alias Prismatic.Societies.PsychologicalOpsSociety
  alias Prismatic.Societies.ReconOpsSociety
  alias Prismatic.Societies.StrategicOpsSociety
  alias Prismatic.Societies.SynthesisOpsSociety
  alias Prismatic.Societies.TacticalOpsSociety
  alias Prismatic.Societies.WhiteOpsSociety

  @ops_categories [
    %{
      id: :white_ops,
      name: "White Ops",
      icon: "hero-sun",
      color: "white",
      description: "Transparent and ethical operations within legal frameworks",
      society: WhiteOpsSociety,
      route: "/ops/white"
    },
    %{
      id: :black_ops,
      name: "Black Ops",
      icon: "hero-moon",
      color: "black",
      description: "Classified and deniable operations with maximum secrecy",
      society: BlackOpsSociety,
      route: "/ops/black"
    },
    %{
      id: :gray_ops,
      name: "Gray Ops",
      icon: "hero-cloud",
      color: "gray",
      description: "Operations in ethical gray areas with calculated risks",
      society: GrayOpsSociety,
      route: "/ops/gray"
    },
    %{
      id: :tactical_ops,
      name: "Tactical Ops",
      icon: "hero-cursor-arrow-rays",
      color: "orange",
      description: "Short-term tactical operations with immediate objectives",
      society: TacticalOpsSociety,
      route: "/ops/tactical"
    },
    %{
      id: :strategic_ops,
      name: "Strategic Ops",
      icon: "hero-chart-pie",
      color: "blue",
      description: "Long-term strategic operations with broad impact",
      society: StrategicOpsSociety,
      route: "/ops/strategic"
    },
    %{
      id: :psychological_ops,
      name: "Psychological Ops",
      icon: "hero-light-bulb",
      color: "purple",
      description: "Operations targeting perception and psychological states",
      society: PsychologicalOpsSociety,
      route: "/ops/psychological"
    },
    %{
      id: :cognitive_ops,
      name: "Cognitive Ops",
      icon: "hero-cpu-chip",
      color: "indigo",
      description: "Operations leveraging cognitive science and AI",
      society: CognitiveOpsSociety,
      route: "/ops/cognitive"
    },
    %{
      id: :defensive_ops,
      name: "Defensive Ops",
      icon: "hero-shield-check",
      color: "green",
      description: "Protective and counter-intelligence operations",
      society: DefensiveOpsSociety,
      route: "/ops/defensive"
    },
    %{
      id: :recon_ops,
      name: "Recon Ops",
      icon: "hero-magnifying-glass",
      color: "cyan",
      description: "Reconnaissance and intelligence gathering operations",
      society: ReconOpsSociety,
      route: "/ops/recon"
    },
    %{
      id: :synthesis_ops,
      name: "Synthesis Ops",
      icon: "hero-beaker",
      color: "pink",
      description: "Multi-domain synthesis and fusion operations",
      society: SynthesisOpsSociety,
      route: "/ops/synthesis"
    }
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
  def mount(_params, _session, socket) do
    try do
      if connected?(socket) do
        # Subscribe to all society updates
        Enum.each(@ops_categories, fn ops ->
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "society:#{ops.id}")
        end)

        # Start periodic status updates
        :timer.send_interval(5000, self(), :update_status)
      end

      {:ok,
       socket
       |> assign(:ops_categories, @ops_categories)
       |> assign(:search_query, "")
       |> assign(:selected_filter, "all")
       |> assign(:society_statuses, %{})
       |> assign(:view_mode, "grid")
       |> load_society_statuses()}
    rescue
      e ->
        Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")
        {:ok, assign(socket, :error, true)}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
  def handle_params(params, _url, socket) do
    try do
      view_mode = params["view"] || "grid"
      filter = params["filter"] || "all"

      {:noreply,
       socket
       |> assign(:view_mode, view_mode)
       |> assign(:selected_filter, filter)
       |> apply_filters()}
    rescue
      e ->
        Logger.warning("#{__MODULE__} handle_params failed: #{inspect(e)}")
        {:noreply, assign(socket, :error, true)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply,
     socket
     |> assign(:search_query, query)
     |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter", %{"filter" => filter}, socket) do
    {:noreply,
     socket
     |> assign(:selected_filter, filter)
     |> push_patch(to: ~p"/ops?filter=#{filter}&view=#{socket.assigns.view_mode}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_view", %{"mode" => mode}, socket) do
    {:noreply,
     socket
     |> assign(:view_mode, mode)
     |> push_patch(to: ~p"/ops?filter=#{socket.assigns.selected_filter}&view=#{mode}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("launch_ops", %{"ops_id" => ops_id}, socket) do
    ops = Enum.find(@ops_categories, &(to_string(&1.id) == ops_id))

    if ops do
      {:noreply, push_navigate(socket, to: ops.route)}
    else
      {:noreply, put_flash(socket, :error, "Unknown ops category")}
    end
  end

  @impl true
  def handle_info(:update_status, socket) do
    {:noreply, load_society_statuses(socket)}
  end

  @impl true
  def handle_info({:society_broadcast, message}, socket) do
    # Update relevant society status based on broadcast
    society_id = Map.get(message, :society)

    new_statuses =
      Map.update(
        socket.assigns.society_statuses,
        society_id,
        %{last_activity: DateTime.truncate(DateTime.utc_now(), :second)},
        fn status -> Map.put(status, :last_activity, DateTime.truncate(DateTime.utc_now(), :second)) end
      )

    {:noreply, assign(socket, :society_statuses, new_statuses)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Header -->
      <div class="bg-white/[0.03] shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-white flex items-center space-x-3">
                <.icon name="hero-rocket-launch" class="h-8 w-8" />
                <span>Operations Command Center</span>
              </h1>
              <p class="mt-2 text-sm text-gray-300">
                Central hub for all operational domains and societies
              </p>
            </div>

            <div class="flex items-center space-x-4">
              <!-- View Toggle -->
              <div class="flex rounded-lg shadow-sm">
                <button
                  phx-click="toggle_view"
                  phx-value-mode="grid"
                  class={[
                    "px-3 py-2 text-sm font-medium rounded-l-lg",
                    if(@view_mode == "grid",
                      do: "bg-blue-600 text-white",
                      else: "bg-white text-gray-300 hover:bg-white/[0.03] text-gray-200"
                    )
                  ]}
                >
                  <.icon name="hero-squares-2x2" class="h-4 w-4" />
                </button>
                <button
                  phx-click="toggle_view"
                  phx-value-mode="list"
                  class={[
                    "px-3 py-2 text-sm font-medium rounded-r-lg",
                    if(@view_mode == "list",
                      do: "bg-blue-600 text-white",
                      else: "bg-white text-gray-300 hover:bg-white/[0.03] text-gray-200"
                    )
                  ]}
                >
                  <.icon name="hero-bars-3" class="h-4 w-4" />
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Filters and Search -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white/[0.03] rounded-lg shadow p-4">
          <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
            <!-- Search -->
            <div>
              <label class="block text-sm font-medium text-gray-300 mb-2">
                Search Operations
              </label>
              <form phx-change="search">
                <input
                  type="text"
                  name="query"
                  value={@search_query}
                  placeholder="Search by name or description..."
                  class="w-full rounded-lg border-white/10 bg-white/5 text-white focus:ring-blue-500 focus:border-blue-500"
                />
              </form>
            </div>
            
    <!-- Filter -->
            <div>
              <label class="block text-sm font-medium text-gray-300 mb-2">
                Filter by Status
              </label>
              <select
                phx-change="filter"
                name="filter"
                class="w-full rounded-lg border-white/10 bg-white/5 text-white"
              >
                <option value="all" selected={@selected_filter == "all"}>All Operations</option>
                <option value="active" selected={@selected_filter == "active"}>Active Only</option>
                <option value="classified" selected={@selected_filter == "classified"}>
                  Classified
                </option>
                <option value="tactical" selected={@selected_filter == "tactical"}>Tactical</option>
                <option value="strategic" selected={@selected_filter == "strategic"}>
                  Strategic
                </option>
              </select>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Ops Categories Display -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <%= if @view_mode == "grid" do %>
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
            <%= for ops <- filter_ops(@ops_categories, @search_query, @selected_filter) do %>
              <.ops_card ops={ops} status={@society_statuses[ops.id]} />
            <% end %>
          </div>
        <% else %>
          <div class="space-y-4">
            <%= for ops <- filter_ops(@ops_categories, @search_query, @selected_filter) do %>
              <.ops_list_item ops={ops} status={@society_statuses[ops.id]} />
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Component for ops card (grid view)
  defp ops_card(assigns) do
    ~H"""
    <div
      class="bg-white/[0.03] rounded-lg shadow-lg hover:shadow-xl transition-shadow cursor-pointer group"
      phx-click="launch_ops"
      phx-value-ops_id={@ops.id}
    >
      <div class={"bg-gradient-to-r #{gradient_colors(@ops.color)} p-6 rounded-t-lg"}>
        <div class="flex items-center justify-between">
          <.icon name={@ops.icon} class="h-12 w-12 text-white opacity-90" />
          <span class={status_badge_class(@status)}>
            {status_text(@status)}
          </span>
        </div>
      </div>

      <div class="p-6">
        <h3 class="text-xl font-bold text-white mb-2">
          {@ops.name}
        </h3>
        <p class="text-sm text-gray-300 mb-4">
          {@ops.description}
        </p>

        <div class="flex items-center justify-between">
          <div class="text-xs text-gray-400">
            <%= if @status do %>
              <span>Agents: {@status.agents_online || 0}</span>
            <% else %>
              <span>Initializing...</span>
            <% end %>
          </div>

          <button class="text-blue-400 text-sm font-medium group-hover:underline">
            Enter →
          </button>
        </div>
      </div>
    </div>
    """
  end

  # Component for ops list item (list view)
  defp ops_list_item(assigns) do
    ~H"""
    <div
      class="bg-white/[0.03] rounded-lg shadow hover:shadow-lg transition-shadow cursor-pointer"
      phx-click="launch_ops"
      phx-value-ops_id={@ops.id}
    >
      <div class="p-6 flex items-center justify-between">
        <div class="flex items-center space-x-4">
          <div class={"p-4 rounded-lg #{background_color(@ops.color)}"}>
            <.icon name={@ops.icon} class="h-8 w-8 text-white" />
          </div>

          <div>
            <h3 class="text-lg font-bold text-white">
              {@ops.name}
            </h3>
            <p class="text-sm text-gray-300 mt-1">
              {@ops.description}
            </p>
          </div>
        </div>

        <div class="flex items-center space-x-4">
          <div class="text-right">
            <%= if @status do %>
              <div class="text-sm font-medium text-white">
                {@status.agents_online || 0} agents
              </div>
              <div class="text-xs text-gray-400">
                {format_last_activity(@status.last_activity)}
              </div>
            <% end %>
          </div>

          <span class={status_badge_class(@status)}>
            {status_text(@status)}
          </span>

          <.icon name="hero-chevron-right" class="h-5 w-5 text-gray-400" />
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp load_society_statuses(socket) do
    statuses =
      Enum.reduce(@ops_categories, %{}, fn ops, acc ->
        status =
          try do
            case GenServer.call(ops.society, :health_check, 5000) do
              %{status: status, agents_online: agents, last_activity: activity} ->
                %{
                  status: status,
                  agents_online: agents,
                  last_activity: activity,
                  operational: true
                }

              _ ->
                %{status: :unknown, operational: false}
            end
          catch
            :exit, _ -> %{status: :offline, operational: false}
          end

        Map.put(acc, ops.id, status)
      end)

    assign(socket, :society_statuses, statuses)
  end

  defp apply_filters(socket) do
    socket
  end

  defp filter_ops(ops_list, search_query, filter) do
    ops_list
    |> filter_by_search(search_query)
    |> filter_by_status(filter)
  end

  defp filter_by_search(ops_list, "") do
    ops_list
  end

  defp filter_by_search(ops_list, query) do
    query = String.downcase(query)

    Enum.filter(ops_list, fn ops ->
      String.contains?(String.downcase(ops.name), query) or
        String.contains?(String.downcase(ops.description), query)
    end)
  end

  defp filter_by_status(ops_list, "all") do
    ops_list
  end

  defp filter_by_status(ops_list, "classified") do
    Enum.filter(ops_list, &(&1.id in [:black_ops, :gray_ops]))
  end

  defp filter_by_status(ops_list, "tactical") do
    Enum.filter(ops_list, &(&1.id in [:tactical_ops, :recon_ops]))
  end

  defp filter_by_status(ops_list, "strategic") do
    Enum.filter(ops_list, &(&1.id in [:strategic_ops, :synthesis_ops]))
  end

  defp filter_by_status(ops_list, _filter) do
    ops_list
  end

  defp gradient_colors("white"), do: "from-gray-300 to-gray-400"
  defp gradient_colors("black"), do: "from-gray-800 to-black"
  defp gradient_colors("gray"), do: "from-gray-500 to-gray-700"
  defp gradient_colors("orange"), do: "from-orange-500 to-orange-700"
  defp gradient_colors("blue"), do: "from-blue-500 to-blue-700"
  defp gradient_colors("purple"), do: "from-purple-500 to-purple-700"
  defp gradient_colors("indigo"), do: "from-indigo-500 to-indigo-700"
  defp gradient_colors("green"), do: "from-green-500 to-green-700"
  defp gradient_colors("cyan"), do: "from-cyan-500 to-cyan-700"
  defp gradient_colors("pink"), do: "from-pink-500 to-pink-700"
  defp gradient_colors(_), do: "from-gray-500 to-gray-700"

  defp background_color("white"), do: "bg-gray-400"
  defp background_color("black"), do: "bg-gray-900"
  defp background_color("gray"), do: "bg-gray-600"
  defp background_color("orange"), do: "bg-orange-600"
  defp background_color("blue"), do: "bg-blue-600"
  defp background_color("purple"), do: "bg-purple-600"
  defp background_color("indigo"), do: "bg-indigo-600"
  defp background_color("green"), do: "bg-green-600"
  defp background_color("cyan"), do: "bg-cyan-600"
  defp background_color("pink"), do: "bg-pink-600"
  defp background_color(_), do: "bg-gray-600"

  defp status_badge_class(%{status: :healthy}), do: "px-2 py-1 text-xs rounded-full bg-green-500/10 text-green-300"

  defp status_badge_class(%{status: :degraded}), do: "px-2 py-1 text-xs rounded-full bg-yellow-500/10 text-yellow-300"

  defp status_badge_class(%{status: :critical}), do: "px-2 py-1 text-xs rounded-full bg-red-500/10 text-red-300"

  defp status_badge_class(%{status: :offline}), do: "px-2 py-1 text-xs rounded-full bg-white/5 text-gray-300"

  defp status_badge_class(_), do: "px-2 py-1 text-xs rounded-full bg-gray-500/10 text-gray-400 bg-white/5 text-gray-400"

  defp status_text(%{status: :healthy}), do: "Operational"
  defp status_text(%{status: :degraded}), do: "Degraded"
  defp status_text(%{status: :critical}), do: "Critical"
  defp status_text(%{status: :offline}), do: "Offline"
  defp status_text(_), do: "Unknown"

  defp format_last_activity(nil), do: "Never"

  defp format_last_activity(datetime) do
    diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end
end
