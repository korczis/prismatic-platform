defmodule PrismaticWeb.DD.BulkLive do
  @moduledoc """
  DD Bulk Seeding Dashboard - Overview of all entity group seeding status.

  Displays a grid of 10 entity groups with counts, status indicators,
  and links to filtered entity views. Auto-refreshes every 5 seconds.

  Route: /dd/bulk
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Persistence.WriteThrough

  @refresh_interval_ms 5_000

  @groups [
    %{key: "forbes", label: "Forbes CZ", icon: "hero-currency-dollar", description: "Top 100 wealthiest Czechs"},
    %{key: "parliament", label: "Parliament", icon: "hero-building-library", description: "Members of Parliament"},
    %{key: "senate", label: "Senate", icon: "hero-academic-cap", description: "Senators of Czech Republic"},
    %{key: "local_gov", label: "Local Gov", icon: "hero-map", description: "Regional and city officials"},
    %{key: "sanctions", label: "Sanctions", icon: "hero-shield-exclamation", description: "EU, OFAC, UN sanctions"},
    %{key: "pep", label: "PEP", icon: "hero-identification", description: "Politically Exposed Persons"},
    %{key: "top_firms", label: "Top Firms", icon: "hero-building-office-2", description: "Major Czech contractors"},
    %{key: "ares_sweep", label: "ARES", icon: "hero-magnifying-glass", description: "Czech business registry sweep"},
    %{key: "isir", label: "ISIR", icon: "hero-document-text", description: "Insolvency registry entities"},
    %{key: "court_parties", label: "Court Parties", icon: "hero-scale", description: "Justice system parties"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@refresh_interval_ms, :refresh)
    end

    socket =
      socket
      |> assign(:page_title, "Bulk Seeding Dashboard")
      |> assign(:groups, @groups)
      |> load_stats()

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    {:noreply, load_stats(socket)}
  end

  defp load_stats(socket) do
    {group_counts, total_entities, total_relationships, type_counts, postgres_enabled} =
      fetch_stats()

    group_data =
      Enum.map(@groups, fn group ->
        count = Map.get(group_counts, group.key, 0)
        status = group_status(count)

        Map.merge(group, %{
          count: count,
          status: status
        })
      end)

    socket
    |> assign(:group_data, group_data)
    |> assign(:total_entities, total_entities)
    |> assign(:total_relationships, total_relationships)
    |> assign(:type_counts, type_counts)
    |> assign(:postgres_enabled, postgres_enabled)
    |> assign(:last_refreshed, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  defp fetch_stats do
    postgres_enabled = write_through_enabled?()

    if postgres_enabled do
      group_counts = safe_call(fn -> WriteThrough.group_entity_counts() end, %{})
      total_entities = safe_call(fn -> WriteThrough.total_entity_count() end, 0)
      total_relationships = safe_call(fn -> WriteThrough.total_relationship_count() end, 0)
      type_counts = safe_call(fn -> WriteThrough.entity_type_counts() end, %{})

      {group_counts, total_entities, total_relationships, type_counts, true}
    else
      entities = safe_call(fn -> PrismaticDd.Entity.Store.list() end, [])

      group_counts =
        entities
        |> Enum.map(fn entity ->
          get_in(entity.attributes, ["group"]) ||
            get_in(entity.metadata, ["group"]) ||
            Map.get(entity.attributes, :group) ||
            Map.get(entity.metadata, :group)
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(&to_string/1)
        |> Enum.frequencies()

      type_counts =
        entities
        |> Enum.group_by(& &1.type)
        |> Map.new(fn {type, list} -> {to_string(type), length(list)} end)

      {group_counts, length(entities), 0, type_counts, false}
    end
  end

  defp write_through_enabled? do
    WriteThrough.enabled?()
  rescue
    _ -> false
  end

  defp safe_call(fun, default) do
    fun.()
  rescue
    _ -> default
  end

  defp group_status(count) when count > 0, do: :completed
  defp group_status(_count), do: :pending

  defp status_color(:completed), do: "bg-green-500/20 text-green-400 border-green-500/30"
  defp status_color(:in_progress), do: "bg-yellow-500/20 text-yellow-400 border-yellow-500/30"
  defp status_color(:pending), do: "bg-gray-500/20 text-gray-400 border-gray-500/30"

  defp status_label(:completed), do: "Completed"
  defp status_label(:in_progress), do: "In Progress"
  defp status_label(:pending), do: "Pending"

  defp status_dot_color(:completed), do: "bg-green-400"
  defp status_dot_color(:in_progress), do: "bg-yellow-400"
  defp status_dot_color(:pending), do: "bg-gray-500"

  defp format_number(n) when n >= 1_000_000 do
    "#{Float.round(n / 1_000_000, 1)}M"
  end

  defp format_number(n) when n >= 1_000 do
    "#{Float.round(n / 1_000, 1)}K"
  end

  defp format_number(n), do: to_string(n)

  defp format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  defp format_time(_), do: "--:--:--"

  @impl true
  def render(assigns) do
    ~H"""
    <div class="px-3 py-4 sm:px-4 md:p-6 bg-gray-950 min-h-screen">
      <!-- Breadcrumb -->
      <nav class="flex mb-3 sm:mb-4" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <.link
              navigate={~p"/"}
              class="inline-flex items-center text-sm font-medium text-gray-400 hover:text-blue-400"
            >
              <svg class="w-3 h-3 mr-2" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10.707 2.293a1 1 0 00-1.414 0l-7 7a1 1 0 001.414 1.414L4 10.414V17a1 1 0 001 1h2a1 1 0 001-1v-2a1 1 0 011-1h2a1 1 0 011 1v2a1 1 0 001 1h2a1 1 0 001-1v-6.586l.293.293a1 1 0 001.414-1.414l-7-7z" />
              </svg>
              Home
            </.link>
          </li>
          <li>
            <div class="flex items-center">
              <svg class="w-3 h-3 mx-1 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
              <.link
                navigate={~p"/dd"}
                class="ml-1 text-sm font-medium text-gray-400 hover:text-blue-400"
              >
                Due Diligence
              </.link>
            </div>
          </li>
          <li>
            <div class="flex items-center">
              <svg class="w-3 h-3 mx-1 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
              <span class="ml-1 text-sm font-medium text-gray-200">Bulk Seeding</span>
            </div>
          </li>
        </ol>
      </nav>

      <!-- Header -->
      <div class="mb-6">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-2xl sm:text-3xl font-bold text-white">Bulk Seeding Dashboard</h1>
            <p class="mt-1 text-sm text-gray-400">
              Entity group seeding status and progress across all DD data sources
            </p>
          </div>
          <div class="flex items-center gap-3">
            <div class="flex items-center gap-2 text-xs text-gray-500">
              <span class={"inline-block w-2 h-2 rounded-full #{if @postgres_enabled, do: "bg-green-400", else: "bg-yellow-400"}"}>
              </span>
              <span>{if @postgres_enabled, do: "PostgreSQL", else: "ETS Only"}</span>
            </div>
            <div class="text-xs text-gray-500">
              Updated {format_time(@last_refreshed)}
            </div>
          </div>
        </div>
      </div>

      <!-- Summary Stats -->
      <div class="grid grid-cols-2 sm:grid-cols-4 gap-3 sm:gap-4 mb-6">
        <div class="bg-white/[0.03] border border-white/5 rounded-lg p-4">
          <div class="text-sm text-gray-400">Total Entities</div>
          <div class="text-2xl font-bold text-white mt-1">{format_number(@total_entities)}</div>
        </div>
        <div class="bg-white/[0.03] border border-white/5 rounded-lg p-4">
          <div class="text-sm text-gray-400">Relationships</div>
          <div class="text-2xl font-bold text-white mt-1">{format_number(@total_relationships)}</div>
        </div>
        <div class="bg-white/[0.03] border border-white/5 rounded-lg p-4">
          <div class="text-sm text-gray-400">Groups Seeded</div>
          <div class="text-2xl font-bold text-white mt-1">
            {Enum.count(@group_data, & &1.status == :completed)} / {length(@groups)}
          </div>
        </div>
        <div class="bg-white/[0.03] border border-white/5 rounded-lg p-4">
          <div class="text-sm text-gray-400">Entity Types</div>
          <div class="text-2xl font-bold text-white mt-1">{map_size(@type_counts)}</div>
        </div>
      </div>

      <!-- Type Breakdown (if any data) -->
      <%= if map_size(@type_counts) > 0 do %>
        <div class="bg-white/[0.03] border border-white/5 rounded-lg p-4 mb-6">
          <h3 class="text-sm font-medium text-gray-300 mb-3">Entity Type Distribution</h3>
          <div class="flex flex-wrap gap-3">
            <%= for {type, count} <- Enum.sort_by(@type_counts, fn {_k, v} -> -v end) do %>
              <div class="flex items-center gap-2 bg-white/[0.03] rounded-md px-3 py-1.5">
                <span class="text-sm text-gray-400 capitalize">{type}</span>
                <span class="text-sm font-semibold text-white">{format_number(count)}</span>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>

      <!-- Group Cards Grid -->
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5 gap-3 sm:gap-4">
        <%= for group <- @group_data do %>
          <.link
            navigate={~p"/dd/entities?group=#{group.key}"}
            class="bg-white/[0.03] border border-white/5 rounded-lg p-4 hover:bg-white/[0.05] hover:border-white/10 transition-all group block"
          >
            <!-- Group Header -->
            <div class="flex items-start justify-between mb-3">
              <div class="flex items-center gap-2">
                <div class={"w-8 h-8 rounded-lg flex items-center justify-center #{status_icon_bg(group.status)}"}>
                  <.icon name={group.icon} class="w-4 h-4" />
                </div>
                <div>
                  <h3 class="text-sm font-semibold text-white group-hover:text-blue-400 transition-colors">
                    {group.label}
                  </h3>
                </div>
              </div>
              <!-- Status Badge -->
              <span class={"inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium border #{status_color(group.status)}"}>
                <span class={"w-1.5 h-1.5 rounded-full #{status_dot_color(group.status)}"}></span>
                {status_label(group.status)}
              </span>
            </div>

            <!-- Description -->
            <p class="text-xs text-gray-500 mb-3">{group.description}</p>

            <!-- Count -->
            <div class="flex items-end justify-between">
              <div>
                <div class="text-xs text-gray-500">Entities</div>
                <div class="text-xl font-bold text-white">{format_number(group.count)}</div>
              </div>
              <svg
                class="w-4 h-4 text-gray-600 group-hover:text-gray-400 transition-colors"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
            </div>
          </.link>
        <% end %>
      </div>

      <!-- Footer Info -->
      <div class="mt-6 text-center text-xs text-gray-600">
        Auto-refreshes every {div(@refresh_interval_ms, 1_000)} seconds.
        Data source: {if @postgres_enabled, do: "PostgreSQL (write-through)", else: "ETS (in-memory)"}.
      </div>
    </div>
    """
  end

  defp status_icon_bg(:completed), do: "bg-green-500/20 text-green-400"
  defp status_icon_bg(:in_progress), do: "bg-yellow-500/20 text-yellow-400"
  defp status_icon_bg(:pending), do: "bg-gray-500/20 text-gray-500"
end
