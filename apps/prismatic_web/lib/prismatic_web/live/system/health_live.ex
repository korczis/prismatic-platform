defmodule PrismaticWeb.System.HealthLive do
  @moduledoc """
  LiveView for system health monitoring and self-test execution.

  Displays traffic lights for health status, recent self-test results,
  and provides a button to trigger self-tests on demand.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.AsyncResult
  alias Phoenix.LiveView.Socket
  alias Prismatic.System.SelfAwareness
  alias Prismatic.System.SelfTest

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to telemetry events
      :telemetry.attach(
        "#{__MODULE__}-self-test",
        [:prismatic, :system, :self_test, :completed],
        &__MODULE__.handle_telemetry/4,
        socket.id
      )

      # Schedule periodic updates
      :timer.send_interval(5_000, self(), :refresh_status)
    end

    socket =
      socket
      |> assign(:page_title, "System Health")
      |> assign(:self_test_running, false)
      |> assign(:current_test, %AsyncResult{})
      |> assign_health_data()

    {:ok, socket}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  def terminate(_reason, _socket) do
    :telemetry.detach("#{__MODULE__}-self-test")
    :ok
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_self_test", _params, socket) do
    socket =
      socket
      |> assign(:self_test_running, true)
      |> assign(:current_test, AsyncResult.loading())
      |> start_async(:run_self_test, fn -> SelfTest.run() end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_async(atom(), {:ok, term()} | {:exit, term()}, Socket.t()) :: {:noreply, Socket.t()}
  def handle_async(:run_self_test, {:ok, result}, socket) do
    socket =
      socket
      |> assign(:self_test_running, false)
      |> assign(:current_test, AsyncResult.ok(result))
      |> assign_health_data()

    {:noreply, socket}
  end

  @spec handle_async(atom(), {:ok, term()} | {:exit, term()}, Socket.t()) :: {:noreply, Socket.t()}
  def handle_async(:run_self_test, {:exit, reason}, socket) do
    Logger.error("Self-test failed: #{inspect(reason)}")

    socket =
      socket
      |> assign(:self_test_running, false)
      |> assign(:current_test, AsyncResult.failed(AsyncResult.loading(), "Self-test failed"))
      |> put_flash(:error, "Self-test failed: #{inspect(reason)}")

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_status, socket) do
    {:noreply, assign_health_data(socket)}
  end

  def handle_info({:self_test_completed, result}, socket) do
    socket =
      socket
      |> assign(:self_test_running, false)
      |> assign_health_data()
      |> put_flash(:info, "Self-test completed with verdict: #{result.verdict}")

    {:noreply, socket}
  end

  def handle_info(msg, socket) do
    Logger.debug("Unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  # Telemetry handler
  @spec handle_telemetry(term(), term(), term(), term()) :: term()
  def handle_telemetry(_event_name, _measurements, metadata, socket_id) do
    send_update(PrismaticWeb.System.HealthLive, id: socket_id, verdict: metadata.verdict)
  end

  # Private functions

  defp assign_health_data(socket) do
    summary = SelfAwareness.health_summary()
    history = SelfAwareness.history(10)

    socket
    |> assign(:health_summary, summary)
    |> assign(:self_aware?, summary.self_aware?)
    |> assign(:test_history, history)
    |> assign(:last_test, List.first(history))
  end

  defp verdict_color(:green), do: "green"
  defp verdict_color(:yellow), do: "yellow"
  defp verdict_color(:red), do: "red"
  defp verdict_color(_), do: "gray"

  defp verdict_icon(:green), do: "hero-check-circle"
  defp verdict_icon(:yellow), do: "hero-exclamation-triangle"
  defp verdict_icon(:red), do: "hero-x-circle"
  defp verdict_icon(_), do: "hero-question-mark-circle"

  defp format_duration(nil), do: "N/A"
  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms), do: "#{Float.round(ms / 1000, 1)}s"

  defp format_timestamp(nil), do: "Never"

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Header with self-awareness status -->
      <div class="bg-white dark:bg-gray-900 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <div class="flex items-center justify-between">
            <h2 class="text-xl font-semibold text-gray-800 dark:text-gray-200">
              System Health Monitor
            </h2>

            <div class="flex items-center space-x-4">
              <div class="flex items-center space-x-2">
                <span class="text-sm text-gray-600 dark:text-gray-400">Self-Aware:</span>
                <span class={"px-2 py-1 text-xs font-medium rounded-full #{if @self_aware?, do: "bg-green-100 text-green-800", else: "bg-red-100 text-red-800"}"}>
                  {if @self_aware?, do: "YES", else: "NO"}
                </span>
              </div>

              <button
                phx-click="run_self_test"
                disabled={@self_test_running}
                class={"px-4 py-2 text-sm font-medium text-white rounded-lg #{if @self_test_running, do: "bg-gray-400 cursor-not-allowed", else: "bg-blue-600 hover:bg-blue-700"} focus:ring-4 focus:ring-blue-300"}
              >
                <span class="flex items-center space-x-2">
                  <.icon :if={@self_test_running} name="hero-arrow-path" class="w-4 h-4 animate-spin" />
                  <.icon :if={!@self_test_running} name="hero-play" class="w-4 h-4" />
                  <span>{if @self_test_running, do: "Running...", else: "Run Self-Test Now"}</span>
                </span>
              </button>
            </div>
          </div>
        </div>
        
    <!-- Health Summary -->
        <div class="p-6">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
            <!-- Left: Traffic Lights -->
            <div>
              <h3 class="text-lg font-medium text-gray-800 dark:text-gray-200 mb-4">
                Health Checks
              </h3>

              <div :if={@last_test} class="space-y-3">
                <div
                  :for={check <- @last_test.checks}
                  class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-800 rounded-lg"
                >
                  <div class="flex items-center space-x-3">
                    <div class={"w-3 h-3 rounded-full #{if check.ok?, do: "bg-green-500", else: "bg-red-500"}"} />
                    <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                      {String.replace(check.name, "_", " ") |> String.capitalize()}
                    </span>
                  </div>

                  <div class="flex items-center space-x-2">
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      {format_duration(check.duration_ms)}
                    </span>
                    <.icon
                      name={if check.ok?, do: "hero-check", else: "hero-x-mark"}
                      class={"w-4 h-4 #{if check.ok?, do: "text-green-500", else: "text-red-500"}"}
                    />
                  </div>
                </div>
              </div>

              <div :if={!@last_test} class="text-center py-8 text-gray-500 dark:text-gray-400">
                No health checks have been run yet.
              </div>
              
    <!-- Overall Status -->
              <div
                :if={@health_summary.status != :unknown}
                class="mt-4 p-4 bg-gray-50 dark:bg-gray-800 rounded-lg"
              >
                <div class="flex items-center justify-between">
                  <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                    Overall Status
                  </span>
                  <div class="flex items-center space-x-2">
                    <.icon
                      name={verdict_icon(@health_summary.status)}
                      class={"w-6 h-6 text-#{verdict_color(@health_summary.status)}-500"}
                    />
                    <span class={"text-sm font-semibold text-#{verdict_color(@health_summary.status)}-600"}>
                      {String.upcase(to_string(@health_summary.status))}
                    </span>
                  </div>
                </div>
                <p class="mt-2 text-xs text-gray-600 dark:text-gray-400">
                  {@health_summary.message}
                </p>
              </div>
            </div>
            
    <!-- Right: Test Details -->
            <div>
              <h3 class="text-lg font-medium text-gray-800 dark:text-gray-200 mb-4">
                Last Test Details
              </h3>

              <div :if={@last_test} class="space-y-2">
                <div class="flex justify-between py-2 border-b border-gray-200 dark:border-gray-700">
                  <span class="text-sm text-gray-600 dark:text-gray-400">Timestamp</span>
                  <span class="text-sm font-medium text-gray-800 dark:text-gray-200">
                    {format_timestamp(@last_test.timestamp)}
                  </span>
                </div>

                <div class="flex justify-between py-2 border-b border-gray-200 dark:border-gray-700">
                  <span class="text-sm text-gray-600 dark:text-gray-400">Duration</span>
                  <span class="text-sm font-medium text-gray-800 dark:text-gray-200">
                    {format_duration(@last_test.duration_ms)}
                  </span>
                </div>

                <div class="flex justify-between py-2 border-b border-gray-200 dark:border-gray-700">
                  <span class="text-sm text-gray-600 dark:text-gray-400">Total Checks</span>
                  <span class="text-sm font-medium text-gray-800 dark:text-gray-200">
                    {length(@last_test.checks)}
                  </span>
                </div>

                <div class="flex justify-between py-2">
                  <span class="text-sm text-gray-600 dark:text-gray-400">Failed Checks</span>
                  <span class="text-sm font-medium text-gray-800 dark:text-gray-200">
                    {Enum.count(@last_test.checks, &(not &1.ok?))}
                  </span>
                </div>
              </div>

              <div :if={!@last_test} class="text-center py-8 text-gray-500 dark:text-gray-400">
                No test details available.
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Recent Self-Tests Table -->
      <div class="bg-white dark:bg-gray-900 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-medium text-gray-800 dark:text-gray-200">
            Recent Self-Tests
          </h3>
        </div>

        <div class="overflow-x-auto">
          <table class="w-full">
            <thead class="bg-gray-50 dark:bg-gray-800">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Timestamp
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Duration
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Verdict
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Failed Checks
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Details
                </th>
              </tr>
            </thead>
            <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
              <tr :for={test <- @test_history} class="hover:bg-gray-50 dark:hover:bg-gray-800">
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                  {format_timestamp(test.timestamp)}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                  {format_duration(test.duration_ms)}
                </td>
                <td class="px-6 py-4 whitespace-nowrap">
                  <span class={"px-2 py-1 text-xs font-medium rounded-full bg-#{verdict_color(test.verdict)}-100 text-#{verdict_color(test.verdict)}-800"}>
                    {String.upcase(to_string(test.verdict))}
                  </span>
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                  {Enum.count(test.checks, &(not &1.ok?))} / {length(test.checks)}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm">
                  <button
                    phx-click={JS.toggle(to: "#test-details-#{test.timestamp |> DateTime.to_unix()}")}
                    class="text-blue-600 hover:text-blue-800 dark:text-blue-400 dark:hover:text-blue-300"
                  >
                    <.icon name="hero-eye" class="w-4 h-4" />
                  </button>
                </td>
              </tr>
              <tr
                :for={test <- @test_history}
                id={"test-details-#{test.timestamp |> DateTime.to_unix()}"}
                class="hidden bg-gray-50 dark:bg-gray-800"
              >
                <td colspan="5" class="px-6 py-4">
                  <div class="space-y-2">
                    <div :for={check <- test.checks} class="flex items-center space-x-2 text-sm">
                      <div class={"w-2 h-2 rounded-full #{if check.ok?, do: "bg-green-500", else: "bg-red-500"}"} />
                      <span class="font-medium">{check.name}:</span>
                      <span :if={check.ok?} class="text-green-600 dark:text-green-400">OK</span>
                      <span :if={!check.ok?} class="text-red-600 dark:text-red-400">
                        {inspect(check.details)}
                      </span>
                      <span class="text-gray-500 dark:text-gray-400">
                        ({format_duration(check.duration_ms)})
                      </span>
                    </div>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>

          <div :if={@test_history == []} class="text-center py-8 text-gray-500 dark:text-gray-400">
            No test history available yet.
          </div>
        </div>
      </div>
    </div>
    """
  end
end
