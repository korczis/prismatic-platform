defmodule PrismaticWeb.Meta.RegistryLive do
  @moduledoc """
  Unified Meta-Registry Dashboard LiveView at /meta/registry.

  Provides a real-time view of all 700+ registered platform entities across:
  - OSINT Tools (127+)
  - Academy Topics (20)
  - DD Sources (4+)

  Features:
  - Cross-type search
  - Entity type filtering
  - Capability-based filtering
  - Statistics overview
  - Auto-refresh every 30 seconds
  """

  use PrismaticWeb, :live_view

  require Logger

  @refresh_interval 30_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "meta_registry:updates")
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:search_query, "")
      |> assign(:selected_type, :all)
      |> assign(:selected_capability, :all)
      |> assign(:view_mode, :grid)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> load_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    type_filter =
      case Map.get(params, "type") do
        nil -> :all
        t -> String.to_existing_atom(t)
      end

    {:noreply, socket |> assign(:selected_type, type_filter) |> load_data()}
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply, socket |> assign(:search_query, query) |> load_data()}
  end

  @impl true
  def handle_event("filter_type", %{"type" => type}, socket) do
    selected =
      case type do
        "all" -> :all
        t -> String.to_existing_atom(t)
      end

    {:noreply, socket |> assign(:selected_type, selected) |> load_data()}
  end

  @impl true
  def handle_event("filter_capability", %{"capability" => cap}, socket) do
    selected =
      case cap do
        "all" -> :all
        c -> String.to_existing_atom(c)
      end

    {:noreply, socket |> assign(:selected_capability, selected) |> load_data()}
  end

  @impl true
  def handle_event("set_view", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :view_mode, String.to_existing_atom(mode))}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    PrismaticMetaRegistry.refresh()
    {:noreply, socket |> assign(:loading, true) |> load_data()}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()
    {:noreply, load_data(socket)}
  end

  @impl true
  def handle_info({:meta_registry, :updated}, socket) do
    {:noreply, load_data(socket)}
  end

  defp load_data(socket) do
    query = socket.assigns.search_query
    type = socket.assigns.selected_type
    capability = socket.assigns.selected_capability

    entities = fetch_entities(query, type, capability)
    {:ok, stats} = PrismaticMetaRegistry.get_statistics()

    capabilities =
      entities
      |> Enum.flat_map(& &1.capabilities)
      |> Enum.uniq()
      |> Enum.sort()

    socket
    |> assign(:entities, entities)
    |> assign(:statistics, stats)
    |> assign(:capabilities, capabilities)
    |> assign(:loading, false)
  end

  defp fetch_entities(query, type, capability) do
    base_entities =
      if query == "" do
        {:ok, all} = PrismaticMetaRegistry.get_all_entities()
        all
      else
        {:ok, results} = PrismaticMetaRegistry.search(query)
        results
      end

    base_entities
    |> filter_by_type(type)
    |> filter_by_capability(capability)
    |> Enum.sort_by(& &1.name)
  end

  defp filter_by_type(entities, :all), do: entities
  defp filter_by_type(entities, type), do: Enum.filter(entities, &(&1.type == type))

  defp filter_by_capability(entities, :all), do: entities

  defp filter_by_capability(entities, cap), do: Enum.filter(entities, &(cap in &1.capabilities))

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp format_type(type) do
    case type do
      :osint_tool -> "OSINT Tool"
      :academy_topic -> "Academy Topic"
      :dd_source -> "DD Source"
      _ -> String.capitalize(to_string(type))
    end
  end

  defp type_color(type) do
    case type do
      :osint_tool -> "bg-blue-500/10 text-blue-300"
      :academy_topic -> "bg-green-500/10 text-green-300"
      :dd_source -> "bg-purple-500/10 text-purple-300"
      _ -> "bg-gray-500/10 text-gray-300"
    end
  end
end
