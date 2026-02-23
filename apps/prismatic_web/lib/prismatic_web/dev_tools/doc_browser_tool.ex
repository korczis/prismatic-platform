defmodule PrismaticWeb.DevTools.DocBrowserTool do
  @moduledoc """
  Documentation Browser DevTool for the Prismatic Platform.

  Provides comprehensive documentation browsing, generation, and search capabilities.
  Integrates with the enhanced DevTool system for real-time updates and widgets.
  """

  use PrismaticWeb.DevToolEnhanced

  alias PrismaticWeb.DevTools.DocBrowser

  register_enhanced_tool(%{
    slug: "doc-browser",
    title: "Documentation Browser",
    icon: "hero-book-open",
    description: "Browse, generate, and search platform documentation with real-time updates",
    category: :documentation,
    widgets: [
      %{
        type: :table,
        title: "Apps Documentation",
        size: :large,
        realtime: true,
        data_source: :apps_list
      },
      %{
        type: :metrics,
        title: "Documentation Stats",
        size: :medium,
        realtime: false,
        data_source: :stats
      },
      %{
        type: :terminal,
        title: "Generation Status",
        size: :medium,
        realtime: true,
        data_source: :generation_status
      }
    ],
    shortcuts: [
      %{key: "d", action: :regenerate_all, description: "Regenerate all documentation"},
      %{key: "s", action: :search_docs, description: "Search documentation"},
      %{key: "r", action: :refresh_view, description: "Refresh documentation view"}
    ],
    pubsub_topics: ["doc_browser_updates", "doc_generation_progress"],
    search_indexes: ["documentation_content"],
    performance_critical: false,
    mobile_optimized: true,
    pwa_enabled: false
  })

  @impl true
  def get_enhanced_summary do
    apps = DocBrowser.list_apps()
    status = DocBrowser.get_generation_status()

    stats = %{
      total_apps: length(apps),
      apps_with_docs: Enum.count(apps, &(&1.status == :ready)),
      generation_status: status.status,
      progress: status.progress
    }

    {:ok,
     %{
       status: :healthy,
       message: "Documentation system operational",
       stats: stats,
       last_updated: DateTime.utc_now()
     }}
  rescue
    error ->
      {:error, {:doc_browser_error, inspect(error)}}
  end

  @impl true
  def refresh_enhanced do
    DocBrowser.regenerate_docs()
    :ok
  rescue
    error ->
      {:error, {:refresh_failed, inspect(error)}}
  end

  @impl true
  def get_realtime_data("doc_browser_updates") do
    apps = DocBrowser.list_apps()
    status = DocBrowser.get_generation_status()

    {:ok,
     %{
       apps: apps,
       generation_status: status,
       timestamp: DateTime.utc_now()
     }}
  rescue
    error ->
      {:error, {:realtime_data_error, inspect(error)}}
  end

  @impl true
  def get_realtime_data("doc_generation_progress") do
    status = DocBrowser.get_generation_status()
    {:ok, status}
  rescue
    error ->
      {:error, {:progress_data_error, inspect(error)}}
  end

  @impl true
  def get_realtime_data(_topic), do: {:error, :unknown_topic}

  @impl true
  def handle_shortcut(:regenerate_all) do
    DocBrowser.regenerate_docs()
    :ok
  rescue
    error ->
      {:error, {:regeneration_failed, inspect(error)}}
  end

  @impl true
  def handle_shortcut(:search_docs) do
    # This would trigger a search interface in the UI
    {:ok, %{action: :open_search_interface}}
  end

  @impl true
  def handle_shortcut(:refresh_view) do
    # Trigger view refresh
    {:ok, %{action: :refresh_view}}
  end

  @impl true
  def handle_shortcut(_action), do: {:error, :unknown_shortcut}

  @impl true
  def get_widget_data(:apps_list, _params) do
    apps = DocBrowser.list_apps()

    widget_data = %{
      headers: ["App", "Modules", "Status", "Actions"],
      rows:
        Enum.map(apps, fn app ->
          [
            app.app,
            to_string(length(app.modules)),
            app.status,
            "View | Regenerate"
          ]
        end)
    }

    {:ok, widget_data}
  rescue
    error ->
      {:error, {:widget_data_error, inspect(error)}}
  end

  @impl true
  def get_widget_data(:stats, _params) do
    apps = DocBrowser.list_apps()

    stats = %{
      total_apps: length(apps),
      ready_apps: Enum.count(apps, &(&1.status == :ready)),
      generating_apps: Enum.count(apps, &(&1.status == :generating)),
      total_modules: apps |> Enum.map(& &1.modules) |> List.flatten() |> length()
    }

    {:ok, stats}
  rescue
    error ->
      {:error, {:stats_error, inspect(error)}}
  end

  @impl true
  def get_widget_data(:generation_status, _params) do
    status = DocBrowser.get_generation_status()
    {:ok, status}
  rescue
    error ->
      {:error, {:status_error, inspect(error)}}
  end

  @impl true
  def get_widget_data(_widget_type, _params), do: {:error, :unknown_widget_type}

  @impl true
  def search(query) when is_binary(query) and query != "" do
    results = DocBrowser.search_docs(query)

    formatted_results =
      Enum.map(results, fn entry ->
        %{
          title: entry.title,
          module: inspect(entry.module),
          app: entry.app,
          type: entry.type,
          description: String.slice(entry.doc, 0, 200) <> "...",
          url: "/dev/docs/#{entry.app}/#{inspect(entry.module)}"
        }
      end)

    {:ok, formatted_results}
  rescue
    error ->
      {:error, {:search_error, inspect(error)}}
  end

  @impl true
  def search(_query), do: {:ok, []}

  @impl true
  def get_performance_metrics do
    apps = DocBrowser.list_apps()
    status = DocBrowser.get_generation_status()

    %{
      # Would be tracked by performance monitor
      last_response_time: 0,
      memory_usage: :erlang.memory(:processes),
      apps_count: length(apps),
      generation_active: status.status == :generating,
      # Default value - would be tracked by ETS access patterns
      cache_hit_rate: 95.0
    }
  rescue
    _error ->
      %{last_response_time: 0, memory_usage: 0, error: true}
  end
end
