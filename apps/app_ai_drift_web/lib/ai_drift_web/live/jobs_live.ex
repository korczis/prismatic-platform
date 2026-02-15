defmodule AppAiDriftWeb.JobsLive do
  @moduledoc """
  LiveView dashboard for monitoring Oban background jobs.

  Displays:
  - Current job queue status
  - Recent job executions
  - Failed jobs with error details
  - Job scheduling information
  - Performance metrics
  """

  use AppAiDriftWeb, :live_view

  require Logger

  # 5 seconds
  @refresh_interval 5_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to Oban telemetry events
      :telemetry.attach_many(
        "jobs-live-#{inspect(self())}",
        [
          [:oban, :job, :start],
          [:oban, :job, :stop],
          [:oban, :job, :exception],
          [:ai_drift, :jobs, :ttl_cleanup, :completed],
          [:ai_drift, :jobs, :baseline_computer, :completed],
          [:ai_drift, :jobs, :partition_manager, :completed]
        ],
        &handle_telemetry_event/4,
        nil
      )

      # Schedule periodic refresh
      Process.send_after(self(), :refresh, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "Background Jobs")
      |> load_job_stats()
      |> load_recent_jobs()
      |> load_failed_jobs()
      |> load_scheduled_jobs()
      |> assign(:selected_tab, "overview")

    {:ok, socket}
  end

  @impl true
  def terminate(_reason, socket) do
    # Detach telemetry handlers
    :telemetry.detach("jobs-live-#{inspect(self())}")
    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    Process.send_after(self(), :refresh, @refresh_interval)

    socket =
      socket
      |> load_job_stats()
      |> load_recent_jobs()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:job_update, _job}, socket) do
    # Refresh data when a job updates
    socket =
      socket
      |> load_job_stats()
      |> load_recent_jobs()

    {:noreply, socket}
  end

  @impl true
  def handle_event("select_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :selected_tab, tab)}
  end

  @impl true
  def handle_event("retry_job", %{"job_id" => job_id}, socket) do
    job_id = safe_to_integer(job_id)

    case retry_failed_job(job_id) do
      {:ok, _job} ->
        socket =
          socket
          |> put_flash(:info, "Job #{job_id} has been retried")
          |> load_failed_jobs()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to retry job: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("cancel_job", %{"job_id" => job_id}, socket) do
    job_id = safe_to_integer(job_id)

    case cancel_job(job_id) do
      {:ok, _job} ->
        socket =
          socket
          |> put_flash(:info, "Job #{job_id} has been cancelled")
          |> load_scheduled_jobs()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to cancel job: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("run_ttl_cleanup", _params, socket) do
    case AppAiDrift.Jobs.TTLCleanup.cleanup_now() do
      {:ok, _job} ->
        socket = put_flash(socket, :info, "TTL cleanup job has been scheduled")
        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to schedule TTL cleanup: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("run_baseline_recompute", _params, socket) do
    {:ok, count} = AppAiDrift.Jobs.BaselineComputer.schedule_all_systems()
    socket = put_flash(socket, :info, "Scheduled #{count} baseline recomputation jobs")
    {:noreply, socket}
  end

  @impl true
  def handle_event("run_partition_manager", _params, socket) do
    case AppAiDrift.Jobs.PartitionManager.manage_now() do
      {:ok, _job} ->
        socket = put_flash(socket, :info, "Partition management job has been scheduled")
        {:noreply, socket}

      {:error, reason} ->
        socket =
          put_flash(socket, :error, "Failed to schedule partition management: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  # Telemetry event handler
  defp handle_telemetry_event(_event_name, _measurements, _metadata, _config) do
    # Trigger a refresh when job events occur
    send(self(), {:job_update, :telemetry})
  end

  # Data loading functions
  defp load_job_stats(socket) do
    stats = get_queue_stats()

    assign(socket,
      total_jobs: stats.total,
      completed_jobs: stats.completed,
      failed_jobs: stats.failed,
      executing_jobs: stats.executing,
      available_jobs: stats.available,
      scheduled_jobs: stats.scheduled,
      queue_stats: stats.by_queue
    )
  end

  defp load_recent_jobs(socket) do
    recent_jobs = get_recent_jobs(20)
    assign(socket, :recent_jobs, recent_jobs)
  end

  defp load_failed_jobs(socket) do
    failed_jobs = get_failed_jobs(10)
    assign(socket, :failed_jobs, failed_jobs)
  end

  defp load_scheduled_jobs(socket) do
    scheduled_jobs = get_scheduled_jobs(10)
    assign(socket, :scheduled_jobs, scheduled_jobs)
  end

  # Database queries
  defp get_queue_stats do
    query = """
    SELECT
      COUNT(*) as total,
      SUM(CASE WHEN state = 'completed' THEN 1 ELSE 0 END) as completed,
      SUM(CASE WHEN state = 'discarded' THEN 1 ELSE 0 END) as failed,
      SUM(CASE WHEN state = 'executing' THEN 1 ELSE 0 END) as executing,
      SUM(CASE WHEN state = 'available' THEN 1 ELSE 0 END) as available,
      SUM(CASE WHEN state = 'scheduled' THEN 1 ELSE 0 END) as scheduled
    FROM oban_jobs
    WHERE inserted_at > NOW() - INTERVAL '24 hours'
    """

    case AppAiDrift.Repo.query(query) do
      {:ok, %{rows: [[total, completed, failed, executing, available, scheduled]]}} ->
        by_queue = get_queue_breakdown()

        %{
          total: total || 0,
          completed: completed || 0,
          failed: failed || 0,
          executing: executing || 0,
          available: available || 0,
          scheduled: scheduled || 0,
          by_queue: by_queue
        }

      _ ->
        %{
          total: 0,
          completed: 0,
          failed: 0,
          executing: 0,
          available: 0,
          scheduled: 0,
          by_queue: []
        }
    end
  end

  defp get_queue_breakdown do
    query = """
    SELECT
      queue,
      COUNT(*) as count,
      SUM(CASE WHEN state = 'executing' THEN 1 ELSE 0 END) as executing
    FROM oban_jobs
    WHERE state IN ('available', 'executing', 'scheduled')
    GROUP BY queue
    ORDER BY queue
    """

    case AppAiDrift.Repo.query(query) do
      {:ok, %{rows: rows}} ->
        Enum.map(rows, fn [queue, count, executing] ->
          %{
            queue: queue,
            count: count || 0,
            executing: executing || 0
          }
        end)

      _ ->
        []
    end
  end

  defp get_recent_jobs(limit) do
    query = """
    SELECT
      id, worker, queue, state, attempt, max_attempts,
      inserted_at, scheduled_at, attempted_at, completed_at,
      args, errors
    FROM oban_jobs
    ORDER BY inserted_at DESC
    LIMIT $1
    """

    case AppAiDrift.Repo.query(query, [limit]) do
      {:ok, %{rows: rows, columns: columns}} ->
        Enum.map(rows, fn row ->
          Enum.zip(columns, row)
          |> Enum.into(%{})
          |> format_job_record()
        end)

      _ ->
        []
    end
  end

  defp get_failed_jobs(limit) do
    query = """
    SELECT
      id, worker, queue, state, attempt, max_attempts,
      inserted_at, scheduled_at, attempted_at,
      args, errors
    FROM oban_jobs
    WHERE state = 'discarded'
    ORDER BY attempted_at DESC
    LIMIT $1
    """

    case AppAiDrift.Repo.query(query, [limit]) do
      {:ok, %{rows: rows, columns: columns}} ->
        Enum.map(rows, fn row ->
          Enum.zip(columns, row)
          |> Enum.into(%{})
          |> format_job_record()
        end)

      _ ->
        []
    end
  end

  defp get_scheduled_jobs(limit) do
    query = """
    SELECT
      id, worker, queue, state, attempt, max_attempts,
      inserted_at, scheduled_at,
      args
    FROM oban_jobs
    WHERE state = 'scheduled'
    ORDER BY scheduled_at ASC
    LIMIT $1
    """

    case AppAiDrift.Repo.query(query, [limit]) do
      {:ok, %{rows: rows, columns: columns}} ->
        Enum.map(rows, fn row ->
          Enum.zip(columns, row)
          |> Enum.into(%{})
          |> format_job_record()
        end)

      _ ->
        []
    end
  end

  defp format_job_record(job) do
    %{
      id: job["id"],
      worker: job["worker"] |> String.split(".") |> List.last(),
      queue: job["queue"],
      state: job["state"],
      attempt: job["attempt"],
      max_attempts: job["max_attempts"],
      inserted_at: format_timestamp(job["inserted_at"]),
      scheduled_at: format_timestamp(job["scheduled_at"]),
      attempted_at: format_timestamp(job["attempted_at"]),
      completed_at: format_timestamp(job["completed_at"]),
      args: job["args"],
      errors: format_errors(job["errors"]),
      duration: calculate_duration(job)
    }
  end

  defp format_timestamp(nil), do: nil

  defp format_timestamp(timestamp) do
    case timestamp do
      %NaiveDateTime{} = dt ->
        Calendar.strftime(dt, "%m/%d %H:%M:%S")

      _ ->
        nil
    end
  end

  defp format_errors(nil), do: []

  defp format_errors(errors) when is_list(errors) do
    Enum.map(errors, fn error ->
      case error do
        %{"at" => at, "error" => msg} ->
          %{at: at, error: msg}

        _ ->
          %{error: inspect(error)}
      end
    end)
  end

  defp format_errors(_), do: []

  defp calculate_duration(%{"attempted_at" => start, "completed_at" => finish})
       when not is_nil(start) and not is_nil(finish) do
    NaiveDateTime.diff(finish, start, :millisecond)
  end

  defp calculate_duration(_), do: nil

  # Job actions
  defp retry_failed_job(job_id) do
    case AppAiDrift.Repo.get(Oban.Job, job_id) do
      nil ->
        {:error, :not_found}

      job ->
        job
        |> Ecto.Changeset.change(state: "available", attempt: 0, attempted_at: nil)
        |> AppAiDrift.Repo.update()
    end
  end

  defp cancel_job(job_id) do
    case AppAiDrift.Repo.get(Oban.Job, job_id) do
      nil ->
        {:error, :not_found}

      job ->
        job
        |> Ecto.Changeset.change(state: "cancelled")
        |> AppAiDrift.Repo.update()
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Header -->
        <div class="mb-8">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Background Jobs</h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">Monitor and manage Oban background job processing</p>
        </div>

        <!-- Overview Cards -->
        <div class="grid grid-cols-1 md:grid-cols-3 lg:grid-cols-6 gap-4 mb-8">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-500 dark:text-gray-400">Total Jobs</div>
            <div class="text-2xl font-bold text-gray-900 dark:text-white"><%= @total_jobs %></div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-500 dark:text-gray-400">Completed</div>
            <div class="text-2xl font-bold text-green-600"><%= @completed_jobs %></div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-500 dark:text-gray-400">Failed</div>
            <div class="text-2xl font-bold text-red-600"><%= @failed_jobs %></div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-500 dark:text-gray-400">Executing</div>
            <div class="text-2xl font-bold text-blue-600"><%= @executing_jobs %></div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-500 dark:text-gray-400">Available</div>
            <div class="text-2xl font-bold text-yellow-600"><%= @available_jobs %></div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
            <div class="text-sm text-gray-500 dark:text-gray-400">Scheduled</div>
            <div class="text-2xl font-bold text-purple-600"><%= @scheduled_jobs %></div>
          </div>
        </div>

        <!-- Queue Breakdown -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow mb-8 p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Queue Status</h2>
          <div class="space-y-3">
            <%= for queue <- @queue_stats do %>
              <div class="flex items-center justify-between">
                <span class="text-sm font-medium text-gray-700 dark:text-gray-300"><%= queue.queue %></span>
                <div class="flex items-center space-x-4">
                  <span class="text-sm text-gray-500 dark:text-gray-400">
                    <%= queue.executing %> / <%= queue.count %> jobs
                  </span>
                  <div class="w-32 bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div class="bg-blue-600 h-2 rounded-full" style={"width: #{calculate_percentage(queue.executing, queue.count)}%"}></div>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        </div>

        <!-- Manual Job Triggers -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow mb-8 p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Manual Job Triggers</h2>
          <div class="flex flex-wrap gap-3">
            <button
              phx-click="run_ttl_cleanup"
              class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
            >
              Run TTL Cleanup
            </button>

            <button
              phx-click="run_baseline_recompute"
              class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
            >
              Recompute Baselines
            </button>

            <button
              phx-click="run_partition_manager"
              class="px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700 transition-colors"
            >
              Manage Partitions
            </button>
          </div>
        </div>

        <!-- Tabs -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="border-b border-gray-200 dark:border-gray-700">
            <nav class="-mb-px flex">
              <button
                phx-click="select_tab"
                phx-value-tab="recent"
                class={"px-6 py-3 text-sm font-medium #{if @selected_tab == "recent", do: "text-blue-600 border-b-2 border-blue-600", else: "text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"}"}
              >
                Recent Jobs
              </button>

              <button
                phx-click="select_tab"
                phx-value-tab="failed"
                class={"px-6 py-3 text-sm font-medium #{if @selected_tab == "failed", do: "text-blue-600 border-b-2 border-blue-600", else: "text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"}"}
              >
                Failed Jobs
              </button>

              <button
                phx-click="select_tab"
                phx-value-tab="scheduled"
                class={"px-6 py-3 text-sm font-medium #{if @selected_tab == "scheduled", do: "text-blue-600 border-b-2 border-blue-600", else: "text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"}"}
              >
                Scheduled Jobs
              </button>
            </nav>
          </div>

          <!-- Tab Content -->
          <div class="p-6">
            <%= case @selected_tab do %>
              <% "recent" -> %>
                <.recent_jobs_table jobs={@recent_jobs} />

              <% "failed" -> %>
                <.failed_jobs_table jobs={@failed_jobs} />

              <% "scheduled" -> %>
                <.scheduled_jobs_table jobs={@scheduled_jobs} />

              <% _ -> %>
                <.recent_jobs_table jobs={@recent_jobs} />
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Component functions
  defp recent_jobs_table(assigns) do
    ~H"""
    <div class="overflow-x-auto">
      <table class="min-w-full">
        <thead>
          <tr class="border-b border-gray-200 dark:border-gray-700">
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Worker</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Queue</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">State</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Inserted</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Duration</th>
          </tr>
        </thead>
        <tbody>
          <%= for job <- @jobs do %>
            <tr class="border-b border-gray-200 dark:border-gray-700">
              <td class="px-4 py-2 text-sm text-gray-900 dark:text-gray-100"><%= job.worker %></td>
              <td class="px-4 py-2 text-sm text-gray-900 dark:text-gray-100"><%= job.queue %></td>
              <td class="px-4 py-2">
                <span class={"px-2 py-1 text-xs rounded-full #{state_badge_class(job.state)}"}>
                  <%= job.state %>
                </span>
              </td>
              <td class="px-4 py-2 text-sm text-gray-500 dark:text-gray-400"><%= job.inserted_at %></td>
              <td class="px-4 py-2 text-sm text-gray-500 dark:text-gray-400">
                <%= if job.duration, do: "#{job.duration}ms", else: "-" %>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  defp failed_jobs_table(assigns) do
    ~H"""
    <div class="overflow-x-auto">
      <table class="min-w-full">
        <thead>
          <tr class="border-b border-gray-200 dark:border-gray-700">
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Worker</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Queue</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Attempts</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Last Error</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Actions</th>
          </tr>
        </thead>
        <tbody>
          <%= for job <- @jobs do %>
            <tr class="border-b border-gray-200 dark:border-gray-700">
              <td class="px-4 py-2 text-sm text-gray-900 dark:text-gray-100"><%= job.worker %></td>
              <td class="px-4 py-2 text-sm text-gray-900 dark:text-gray-100"><%= job.queue %></td>
              <td class="px-4 py-2 text-sm text-gray-900 dark:text-gray-100">
                <%= job.attempt %> / <%= job.max_attempts %>
              </td>
              <td class="px-4 py-2 text-sm text-red-600 dark:text-red-400">
                <%= case List.first(job.errors) do %>
                  <% nil -> %> No error details
                  <% error -> %> <%= Map.get(error, :error, "Unknown error") %>
                <% end %>
              </td>
              <td class="px-4 py-2">
                <button
                  phx-click="retry_job"
                  phx-value-job_id={job.id}
                  class="text-sm text-blue-600 hover:text-blue-800 dark:text-blue-400 dark:hover:text-blue-300"
                >
                  Retry
                </button>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  defp scheduled_jobs_table(assigns) do
    ~H"""
    <div class="overflow-x-auto">
      <table class="min-w-full">
        <thead>
          <tr class="border-b border-gray-200 dark:border-gray-700">
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Worker</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Queue</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Scheduled At</th>
            <th class="px-4 py-2 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">Actions</th>
          </tr>
        </thead>
        <tbody>
          <%= for job <- @jobs do %>
            <tr class="border-b border-gray-200 dark:border-gray-700">
              <td class="px-4 py-2 text-sm text-gray-900 dark:text-gray-100"><%= job.worker %></td>
              <td class="px-4 py-2 text-sm text-gray-900 dark:text-gray-100"><%= job.queue %></td>
              <td class="px-4 py-2 text-sm text-gray-500 dark:text-gray-400"><%= job.scheduled_at %></td>
              <td class="px-4 py-2">
                <button
                  phx-click="cancel_job"
                  phx-value-job_id={job.id}
                  class="text-sm text-red-600 hover:text-red-800 dark:text-red-400 dark:hover:text-red-300"
                >
                  Cancel
                </button>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  # Helper functions
  defp state_badge_class("completed"),
    do: "bg-green-100 text-green-800 dark:bg-green-800 dark:text-green-100"

  defp state_badge_class("executing"),
    do: "bg-blue-100 text-blue-800 dark:bg-blue-800 dark:text-blue-100"

  defp state_badge_class("available"),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-800 dark:text-yellow-100"

  defp state_badge_class("scheduled"),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-800 dark:text-purple-100"

  defp state_badge_class("discarded"),
    do: "bg-red-100 text-red-800 dark:bg-red-800 dark:text-red-100"

  defp state_badge_class("cancelled"),
    do: "bg-gray-100 text-gray-800 dark:bg-gray-800 dark:text-gray-100"

  defp state_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-800 dark:text-gray-100"

  defp calculate_percentage(0, 0), do: 0

  defp calculate_percentage(part, total) when total > 0 do
    round(part / total * 100)
  end

  defp calculate_percentage(_, _), do: 0

  defp safe_to_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} -> int
      _ -> 0
    end
  end

  defp safe_to_integer(value) when is_integer(value), do: value
  defp safe_to_integer(_), do: 0
end
