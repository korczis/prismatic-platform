defmodule PrismaticWeb.Crawler.IdnerCzLive do
  @moduledoc """
  LiveView dashboard for idner.cz crawler monitoring and control.

  Features:
  - Real-time crawl progress with Chart.js visualization
  - Manual job triggering
  - Job history and statistics
  - Queue status monitoring
  - Cancel running jobs
  - Live metrics updates via PubSub
  """

  use PrismaticWeb, :live_view

  import Ecto.Query

  alias Prismatic.Crawler.Idner.Article
  # TODO(PLAT-009): Re-enable when schemas implemented [priority:medium]
  # alias Prismatic.Crawler.Idner.CrawlJob
  # alias Prismatic.Crawler.IdnerCz
  alias Prismatic.Repo

  require Logger

  # TODO(PLAT-009): Implement Prismatic.Crawler.Workers.IdnerCzWorker module [priority:medium]
  # Stubbed module functions below until real implementation exists

  @update_interval 5_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to crawl progress updates for all jobs
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "crawler:idner")

      # Schedule periodic stats updates
      Process.send_after(self(), :update_stats, @update_interval)
    end

    {:ok,
     socket
     |> assign(:page_title, "idner.cz Crawler")
     |> assign(:running_jobs, [])
     |> assign(:recent_jobs, [])
     |> assign(:queue_stats, %{})
     |> assign(:crawler_stats, %{})
     |> assign(:selected_job_id, nil)
     |> assign(:crawl_history, [])
     |> load_initial_data()}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    assign(socket, :page_title, "idner.cz Crawler Dashboard")
  end

  @impl true
  def handle_event("trigger_full_crawl", params, socket) do
    max_pages = String.to_integer(params["max_pages"] || "500")

    # TODO(PLAT-009): Re-enable full case handling when IdnerCzWorker is implemented [priority:medium, feature]
    {:error, :not_implemented} = __MODULE__.IdnerCzWorker.enqueue_full_crawl(max_pages: max_pages)
    {:noreply, put_flash(socket, :info, "Crawler feature coming soon - not yet implemented")}

    # Future: {:ok, _job} -> success and load_recent_jobs()
    # Future: {:error, reason} -> error handling
  end

  @impl true
  def handle_event("trigger_incremental_crawl", _params, socket) do
    # TODO(PLAT-009): Re-enable full case handling when IdnerCzWorker is implemented [priority:medium, feature]
    {:error, :not_implemented} = __MODULE__.IdnerCzWorker.enqueue_incremental_crawl()
    {:noreply, put_flash(socket, :info, "Crawler feature coming soon - not yet implemented")}

    # Future: {:ok, _job} -> success and load_recent_jobs()
    # Future: {:error, reason} -> error handling
  end

  @impl true
  def handle_event("trigger_category_crawl", %{"category" => category}, socket) do
    # enqueue_category_crawl always returns {:error, :not_implemented}
    {:error, reason} = __MODULE__.IdnerCzWorker.enqueue_category_crawl(category)
    {:noreply, put_flash(socket, :error, "Failed to enqueue crawl: #{inspect(reason)}")}
  end

  @impl true
  def handle_event("cancel_job", %{"job_id" => _job_id}, socket) do
    # TODO(PLAT-009): Implement IdnerCz.cancel_crawl/1 [priority:medium]
    # case IdnerCz.cancel_crawl(job_id) do
    #   :ok ->
    #     {:noreply, socket |> put_flash(:info, "Crawl job cancelled") |> load_running_jobs()}
    #   {:error, reason} ->
    #     {:noreply, put_flash(socket, :error, "Failed to cancel: #{inspect(reason)}")}
    # end
    {:noreply,
     socket
     |> put_flash(:info, "Crawl job cancellation not yet implemented")
     |> load_running_jobs()}
  end

  @impl true
  def handle_event("cancel_all_pending", _params, socket) do
    {count, _} = __MODULE__.IdnerCzWorker.cancel_all_pending()

    {:noreply,
     socket
     |> put_flash(:info, "Cancelled #{count} pending jobs")
     |> load_queue_stats()}
  end

  @impl true
  def handle_event("select_job", %{"job_id" => job_id}, socket) do
    {:noreply, assign(socket, :selected_job_id, job_id)}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_stats, socket) do
    # Schedule next update
    Process.send_after(self(), :update_stats, @update_interval)

    {:noreply,
     socket
     |> load_running_jobs()
     |> load_queue_stats()
     |> load_crawler_stats()}
  end

  @impl true
  def handle_info({:crawl_progress, data}, socket) do
    # Update progress for specific job
    {:noreply,
     socket
     |> update_job_progress(data)
     |> push_event("chart-update", %{
       job_id: data.job_id,
       progress: data.progress,
       result: data.result
     })}
  end

  # Private functions

  defp load_initial_data(socket) do
    socket
    |> load_running_jobs()
    |> load_recent_jobs()
    |> load_queue_stats()
    |> load_crawler_stats()
    |> load_crawl_history()
  end

  defp load_running_jobs(socket) do
    # TODO(PLAT-009): Implement CrawlJob schema [priority:medium]
    # running = Repo.all(CrawlJob.running_jobs())
    running = []

    assign(socket, :running_jobs, running)
  end

  defp load_recent_jobs(socket) do
    # TODO(PLAT-009): Implement CrawlJob schema [priority:medium]
    # recent = Repo.all(from(j in CrawlJob, order_by: [desc: j.inserted_at], limit: 20))
    recent = []

    assign(socket, :recent_jobs, recent)
  end

  defp load_queue_stats(socket) do
    stats = __MODULE__.IdnerCzWorker.queue_stats()
    assign(socket, :queue_stats, stats)
  end

  defp load_crawler_stats(socket) do
    stats = %{
      total_articles: Repo.aggregate(Article, :count, :id),
      total_places: Repo.aggregate(Prismatic.Crawler.Idner.Place, :count, :id),
      articles_today: count_articles_today(),
      jobs_completed: count_jobs_by_status("completed"),
      jobs_failed: count_jobs_by_status("failed")
    }

    assign(socket, :crawler_stats, stats)
  end

  defp load_crawl_history(socket) do
    # TODO(PLAT-009): Implement CrawlJob schema [priority:medium]
    # history =
    #   Repo.all(
    #     from(j in CrawlJob,
    #       where: j.status in ["completed", "failed"],
    #       order_by: [desc: j.completed_at],
    #       limit: 50,
    #       select: %{
    #         completed_at: j.completed_at,
    #         articles_created: j.articles_created,
    #         places_created: j.places_created,
    #         duration_seconds: j.duration_seconds,
    #         status: j.status
    #       }
    #     )
    #   )
    history = []

    assign(socket, :crawl_history, history)
  end

  defp update_job_progress(socket, data) do
    running_jobs =
      Enum.map(socket.assigns.running_jobs, fn job ->
        if job.id == data.job_id do
          %{job | progress_percent: data.progress}
        else
          job
        end
      end)

    assign(socket, :running_jobs, running_jobs)
  end

  defp count_articles_today do
    today = DateTime.to_date(DateTime.utc_now())
    tomorrow = Date.add(today, 1)

    Repo.aggregate(from(a in Article, where: a.inserted_at >= ^today and a.inserted_at < ^tomorrow), :count, :id)
  end

  defp count_jobs_by_status(_status) do
    # TODO(PLAT-009): Implement CrawlJob schema [priority:medium]
    # Repo.aggregate(from(j in CrawlJob, where: j.status == ^status), :count, :id)
    0
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <!-- Header -->
      <div class="flex justify-between items-center">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            idner.cz Crawler Dashboard
          </h1>
          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
            Monitor and control crawling of idner.cz content
          </p>
        </div>

        <button
          phx-click="refresh"
          class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 flex items-center gap-2"
        >
          <.icon name="hero-arrow-path" class="w-5 h-5" /> Refresh
        </button>
      </div>
      
    <!-- Stats Overview -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-4">
        <.crawler_stat_card
          title="Total Articles"
          value={@crawler_stats[:total_articles] || 0}
          icon="hero-document-text"
          color="blue"
        />
        <.crawler_stat_card
          title="Total Places"
          value={@crawler_stats[:total_places] || 0}
          icon="hero-map-pin"
          color="green"
        />
        <.crawler_stat_card
          title="Articles Today"
          value={@crawler_stats[:articles_today] || 0}
          icon="hero-calendar"
          color="purple"
        />
        <.crawler_stat_card
          title="Jobs Completed"
          value={@crawler_stats[:jobs_completed] || 0}
          icon="hero-check-circle"
          color="green"
        />
        <.crawler_stat_card
          title="Jobs Failed"
          value={@crawler_stats[:jobs_failed] || 0}
          icon="hero-x-circle"
          color="red"
        />
      </div>
      
    <!-- Quick Actions -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
          Quick Actions
        </h2>

        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <.action_card
            title="Full Site Crawl"
            description="Crawl entire idner.cz website"
            button_text="Start Full Crawl"
            button_event="trigger_full_crawl"
            button_params={%{max_pages: "500"}}
            icon="hero-globe-alt"
          />

          <.action_card
            title="Incremental Crawl"
            description="Crawl only new/updated content"
            button_text="Start Incremental"
            button_event="trigger_incremental_crawl"
            icon="hero-arrow-path"
          />

          <.action_card
            title="Category Crawl"
            description="Crawl specific category"
            button_text="Start Category"
            button_event="trigger_category_crawl"
            button_params={%{category: "news"}}
            icon="hero-folder"
          />
        </div>
      </div>
      
    <!-- Running Jobs -->
      <%= if @running_jobs != [] do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
            Running Jobs ({length(@running_jobs)})
          </h2>

          <div class="space-y-4">
            <%= for job <- @running_jobs do %>
              <.running_job_card job={job} />
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Queue Stats -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <div class="flex justify-between items-center mb-4">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
            Queue Status
          </h2>

          <%= if @queue_stats[:available] > 0 do %>
            <button
              phx-click="cancel_all_pending"
              class="px-3 py-1 bg-red-600 text-white text-sm rounded hover:bg-red-700"
            >
              Cancel All Pending
            </button>
          <% end %>
        </div>

        <div class="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-4">
          <.queue_stat
            label="Available"
            value={@queue_stats[:available] || 0}
            color="blue"
          />
          <.queue_stat
            label="Scheduled"
            value={@queue_stats[:scheduled] || 0}
            color="purple"
          />
          <.queue_stat
            label="Executing"
            value={@queue_stats[:executing] || 0}
            color="yellow"
          />
          <.queue_stat
            label="Completed"
            value={@queue_stats[:completed] || 0}
            color="green"
          />
          <.queue_stat
            label="Retryable"
            value={@queue_stats[:retryable] || 0}
            color="orange"
          />
          <.queue_stat
            label="Discarded"
            value={@queue_stats[:discarded] || 0}
            color="red"
          />
        </div>
      </div>
      
    <!-- Crawl History Chart -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
          Crawl History (Last 50 Jobs)
        </h2>

        <div id="crawl-history-chart" phx-hook="CrawlHistoryChart" phx-update="ignore">
          <canvas id="crawl-history-canvas"></canvas>
        </div>
      </div>
      
    <!-- Recent Jobs Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
        <div class="p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
            Recent Jobs
          </h2>
        </div>

        <div class="overflow-x-auto">
          <table class="w-full">
            <thead class="bg-gray-50 dark:bg-gray-700">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Type
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Status
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Progress
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Articles
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Places
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Started
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Duration
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Actions
                </th>
              </tr>
            </thead>
            <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
              <%= for job <- @recent_jobs do %>
                <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                    {job.job_type}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <.crawler_status_badge status={job.status} />
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <div class="w-24">
                      <.progress_bar progress={job.progress_percent} />
                    </div>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                    {job.articles_created}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                    {job.places_created}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {format_datetime(job.started_at)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {format_duration(job.duration_seconds)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm">
                    <%= if job.status == "running" do %>
                      <button
                        phx-click="cancel_job"
                        phx-value-job_id={job.id}
                        class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300"
                      >
                        Cancel
                      </button>
                    <% end %>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  # Component functions

  defp crawler_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
            {@title}
          </p>
          <p class="mt-2 text-3xl font-semibold text-gray-900 dark:text-white">
            {@value}
          </p>
        </div>
        <div class={"p-3 rounded-full bg-#{@color}-100 dark:bg-#{@color}-900"}>
          <.icon name={@icon} class={"w-6 h-6 text-#{@color}-600 dark:text-#{@color}-300"} />
        </div>
      </div>
    </div>
    """
  end

  defp action_card(assigns) do
    ~H"""
    <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4 hover:border-blue-500 transition">
      <div class="flex items-start gap-3">
        <.icon name={@icon} class="w-6 h-6 text-blue-600 dark:text-blue-400 flex-shrink-0 mt-1" />
        <div class="flex-1">
          <h3 class="font-semibold text-gray-900 dark:text-white">
            {@title}
          </h3>
          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
            {@description}
          </p>
          <button
            phx-click={@button_event}
            phx-value={Map.get(assigns, :button_params, %{})}
            class="mt-3 px-4 py-2 bg-blue-600 text-white text-sm rounded hover:bg-blue-700 w-full"
          >
            {@button_text}
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp running_job_card(assigns) do
    ~H"""
    <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
      <div class="flex justify-between items-start mb-2">
        <div>
          <h3 class="font-semibold text-gray-900 dark:text-white">
            {@job.job_name || @job.job_type}
          </h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Started: {format_datetime(@job.started_at)}
          </p>
        </div>
        <.crawler_status_badge status={@job.status} />
      </div>

      <.progress_bar progress={@job.progress_percent} show_label={true} />

      <div class="mt-3 grid grid-cols-3 gap-4 text-sm">
        <div>
          <span class="text-gray-600 dark:text-gray-400">Pages:</span>
          <span class="ml-1 font-semibold text-gray-900 dark:text-white">
            {@job.pages_crawled}
          </span>
        </div>
        <div>
          <span class="text-gray-600 dark:text-gray-400">Articles:</span>
          <span class="ml-1 font-semibold text-gray-900 dark:text-white">
            {@job.articles_created}
          </span>
        </div>
        <div>
          <span class="text-gray-600 dark:text-gray-400">Places:</span>
          <span class="ml-1 font-semibold text-gray-900 dark:text-white">
            {@job.places_created}
          </span>
        </div>
      </div>
    </div>
    """
  end

  defp queue_stat(assigns) do
    ~H"""
    <div class="text-center">
      <p class="text-sm text-gray-600 dark:text-gray-400">
        {@label}
      </p>
      <p class={"mt-1 text-2xl font-semibold text-#{@color}-600 dark:text-#{@color}-400"}>
        {@value}
      </p>
    </div>
    """
  end

  defp crawler_status_badge(assigns) do
    color =
      case assigns.status do
        "running" -> "yellow"
        "completed" -> "green"
        "failed" -> "red"
        "cancelled" -> "gray"
        "pending" -> "blue"
        _ -> "gray"
      end

    assigns = assign(assigns, :color, color)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-#{@color}-100 text-#{@color}-800 dark:bg-#{@color}-900 dark:text-#{@color}-200"}>
      {String.capitalize(@status)}
    </span>
    """
  end

  defp progress_bar(assigns) do
    assigns = assign_new(assigns, :show_label, fn -> false end)

    ~H"""
    <div class="w-full">
      <div :if={@show_label} class="flex justify-between mb-1">
        <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
          Progress
        </span>
        <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
          {@progress}%
        </span>
      </div>
      <div class="w-full bg-gray-200 rounded-full h-2 dark:bg-gray-700">
        <div
          class="bg-blue-600 h-2 rounded-full transition-all duration-300"
          style={"width: #{@progress}%"}
        >
        </div>
      </div>
    </div>
    """
  end

  defp format_datetime(nil), do: "-"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  defp format_duration(nil), do: "-"
  defp format_duration(seconds) when seconds < 60, do: "#{seconds}s"

  defp format_duration(seconds) do
    minutes = div(seconds, 60)
    remaining_seconds = rem(seconds, 60)
    "#{minutes}m #{remaining_seconds}s"
  end

  # Stub module for Prismatic.Crawler.Workers.IdnerCzWorker until implemented
  defmodule IdnerCzWorker do
    @moduledoc false

    def enqueue_full_crawl(_opts) do
      # TODO(PLAT-009): Implement full crawl job enqueuing [priority:medium]
      {:error, :not_implemented}
    end

    def enqueue_incremental_crawl do
      # TODO(PLAT-009): Implement incremental crawl job enqueuing [priority:medium]
      {:error, :not_implemented}
    end

    def enqueue_category_crawl(_category) do
      # TODO(PLAT-009): Implement category crawl job enqueuing [priority:medium]
      {:error, :not_implemented}
    end

    def cancel_all_pending do
      # TODO(PLAT-009): Implement job cancellation [priority:medium]
      {0, []}
    end

    def queue_stats do
      # TODO(PLAT-009): Implement queue statistics [priority:medium]
      %{pending: 0, running: 0, completed: 0, failed: 0}
    end
  end
end
