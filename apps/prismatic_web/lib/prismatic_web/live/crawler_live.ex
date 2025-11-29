defmodule PrismaticWeb.CrawlerLive do
  @moduledoc """
  Real-time Crawler Dashboard.

  Displays live crawler progress with:
  - Current crawl status
  - Real-time article/place statistics
  - Crawl history
  - Manual trigger controls
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Crawler.Worker

  @topic "crawler:progress"

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to crawler progress events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @topic)
    end

    {:ok,
     socket
     |> assign(:page_title, "Crawler Dashboard")
     |> assign(:loading, false)
     |> assign_crawler_status()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("trigger_crawl", _params, socket) do
    case Worker.trigger_crawl() do
      {:ok, :crawling} ->
        socket = put_flash(socket, :info, "Crawl started successfully")
        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to start crawl: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_enabled", _params, socket) do
    current_enabled = socket.assigns.status.enabled
    Worker.set_enabled(!current_enabled)

    {:noreply,
     socket
     |> put_flash(:info, if(current_enabled, do: "Automatic crawling disabled", else: "Automatic crawling enabled"))
     |> assign_crawler_status()}
  end

  @impl true
  def handle_info({:crawler_progress, progress}, socket) do
    socket = update_progress(socket, progress)

    # Push chart updates when crawl completes
    socket =
      if Map.get(progress, :status) == :completed && Map.get(progress, :result) do
        push_event(socket, "update_crawler_chart", %{
          success: Map.get(progress.result, :success, 0),
          failed: Map.get(progress.result, :failed, 0),
          # Would need to track places separately
          places: 0,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_status, socket) do
    {:noreply, assign_crawler_status(socket)}
  end

  defp assign_crawler_status(socket) do
    case Worker.get_status() do
      {:ok, status} ->
        socket
        |> assign(:status, status)
        |> assign(:progress, get_progress_from_status(status))

      {:error, _reason} ->
        socket
        |> assign(:status, %{enabled: false, crawl_interval: 0, stats: %{}})
        |> assign(:progress, nil)
    end
  end

  defp get_progress_from_status(status) do
    case status.current_crawl do
      nil -> nil
      crawl -> %{status: :crawling, started_at: crawl.started_at}
    end
  end

  defp update_progress(socket, progress) do
    socket
    |> assign(:progress, progress)
    |> maybe_refresh_status(progress)
  end

  defp maybe_refresh_status(socket, %{status: status}) when status in [:completed, :failed] do
    # Refresh status after a short delay
    Process.send_after(self(), :refresh_status, 1000)
    socket
  end

  defp maybe_refresh_status(socket, _progress), do: socket

  defp format_interval(ms) when ms >= 3_600_000 do
    hours = div(ms, 3_600_000)
    "#{hours}h"
  end

  defp format_interval(ms) when ms >= 60_000 do
    minutes = div(ms, 60_000)
    "#{minutes}m"
  end

  defp format_interval(ms) do
    seconds = div(ms, 1000)
    "#{seconds}s"
  end

  defp format_datetime(nil), do: "Never"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp status_color(:started), do: "text-blue-600 bg-blue-100"
  defp status_color(:fetching_links), do: "text-blue-600 bg-blue-100"
  defp status_color(:crawling_articles), do: "text-yellow-600 bg-yellow-100"
  defp status_color(:completed), do: "text-green-600 bg-green-100"
  defp status_color(:failed), do: "text-red-600 bg-red-100"
  defp status_color(_), do: "text-gray-600 bg-gray-100"

  defp status_icon(:started), do: "⟳"
  defp status_icon(:fetching_links), do: "🔍"
  defp status_icon(:crawling_articles), do: "📄"
  defp status_icon(:completed), do: "✓"
  defp status_icon(:failed), do: "✗"
  defp status_icon(_), do: "•"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <!-- Header -->
      <div class="mb-6 flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Crawler Dashboard
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">
            Real-time monitoring of idner.cz crawler
          </p>
        </div>

        <div class="flex gap-2">
          <button
            phx-click="toggle_enabled"
            class={"px-4 py-2 rounded-lg transition-colors " <>
              if @status.enabled do
                "bg-red-600 text-white hover:bg-red-700"
              else
                "bg-green-600 text-white hover:bg-green-700"
              end}
          >
            {if @status.enabled, do: "Disable Auto-Crawl", else: "Enable Auto-Crawl"}
          </button>

          <button
            phx-click="trigger_crawl"
            class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
            disabled={@progress != nil}
          >
            {if @progress, do: "Crawling...", else: "Trigger Crawl"}
          </button>
        </div>
      </div>
      
    <!-- Status Cards -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-6">
        <!-- Current Status Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Current Status</h3>

          <%= if @progress do %>
            <div class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium mb-4 #{status_color(@progress.status)}"}>
              {status_icon(@progress.status)} {@progress.status}
            </div>

            <%= if Map.has_key?(@progress, :total) do %>
              <div class="mt-4">
                <div class="flex justify-between text-sm text-gray-600 dark:text-gray-400 mb-2">
                  <span>Progress</span>
                  <span>{@progress.current || 0} / {@progress.total}</span>
                </div>
                <div class="w-full bg-gray-200 rounded-full h-2">
                  <div
                    class="bg-blue-600 h-2 rounded-full transition-all"
                    style={"width: #{min(100, div((Map.get(@progress, :current, 0) * 100), max(@progress.total, 1)))}%"}
                  >
                  </div>
                </div>
              </div>
            <% end %>
          <% else %>
            <p class="text-gray-600 dark:text-gray-400">Idle</p>
          <% end %>
        </div>
        
    <!-- Statistics Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Statistics</h3>

          <div class="space-y-2">
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Total Crawls:</span>
              <span class="font-semibold text-gray-900 dark:text-white">
                {Map.get(@status.stats, :total_crawls, 0)}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Total Articles:</span>
              <span class="font-semibold text-gray-900 dark:text-white">
                {Map.get(@status.stats, :total_articles, 0)}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Total Places:</span>
              <span class="font-semibold text-gray-900 dark:text-white">
                {Map.get(@status.stats, :total_places, 0)}
              </span>
            </div>
          </div>
        </div>
        
    <!-- Configuration Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Configuration</h3>

          <div class="space-y-2">
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Auto-Crawl:</span>
              <span class={"font-semibold " <> if @status.enabled, do: "text-green-600", else: "text-red-600"}>
                {if @status.enabled, do: "Enabled", else: "Disabled"}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Interval:</span>
              <span class="font-semibold text-gray-900 dark:text-white">
                {format_interval(@status.crawl_interval)}
              </span>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Crawl History Charts -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <!-- Articles Chart -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Articles Crawled (Last 20)
          </h3>
          <div class="h-64">
            <canvas
              id="articles-chart"
              phx-hook="CrawlerChart"
              phx-update="ignore"
              data-chart-type="articles"
              class="w-full h-full"
            >
            </canvas>
          </div>
        </div>
        
    <!-- Success Rate Chart -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Success Rate (Last 20)
          </h3>
          <div class="h-64">
            <canvas
              id="success-chart"
              phx-hook="CrawlerChart"
              phx-update="ignore"
              data-chart-type="success"
              class="w-full h-full"
            >
            </canvas>
          </div>
        </div>
      </div>
      
    <!-- Last Crawl Result -->
      <%= if @status.last_crawl do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Last Crawl Result</h3>

          <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
            <div>
              <span class="text-sm text-gray-600 dark:text-gray-400">Completed At</span>
              <p class="font-semibold text-gray-900 dark:text-white">
                {format_datetime(Map.get(@status.last_crawl, :completed_at))}
              </p>
            </div>

            <%= if is_map(@status.last_crawl.result) && match?({:ok, _}, {:ok, @status.last_crawl.result}) do %>
              <div>
                <span class="text-sm text-gray-600 dark:text-gray-400">Success</span>
                <p class="font-semibold text-green-600">
                  {Map.get(@status.last_crawl.result, :success, 0)}
                </p>
              </div>
              <div>
                <span class="text-sm text-gray-600 dark:text-gray-400">Failed</span>
                <p class="font-semibold text-red-600">
                  {Map.get(@status.last_crawl.result, :failed, 0)}
                </p>
              </div>
              <div>
                <span class="text-sm text-gray-600 dark:text-gray-400">Skipped</span>
                <p class="font-semibold text-yellow-600">
                  {Map.get(@status.last_crawl.result, :skipped, 0)}
                </p>
              </div>
            <% else %>
              <div class="col-span-3">
                <span class="text-sm text-gray-600 dark:text-gray-400">Status</span>
                <p class="font-semibold text-red-600">Failed</p>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end
end
