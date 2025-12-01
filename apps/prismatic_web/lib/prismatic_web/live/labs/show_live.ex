defmodule PrismaticWeb.Labs.ShowLive do
  @moduledoc """
  Labs Detail LiveView.

  Provides comprehensive interface for managing individual concept labs including:
  - Lab status and configuration monitoring
  - Experiment execution and control
  - Real-time metrics and performance tracking
  - Resource utilization monitoring
  - Result analysis and visualization
  - Lab environment management
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => lab_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to lab-specific events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "labs:#{lab_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "labs:experiments:#{lab_id}")

      # Start periodic updates
      :timer.send_interval(3000, self(), :update_lab_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Lab: #{lab_id}")
      |> assign(:current_page, :labs)
      |> assign(:lab_id, lab_id)
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:show_experiment_modal, false)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "overview"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_experiment", %{"experiment" => experiment_params}, socket) do
    experiment_id = "exp_#{System.unique_integer()}"

    # Mock experiment start
    new_experiment = %{
      id: experiment_id,
      name: experiment_params["name"],
      type: experiment_params["type"],
      status: :running,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      progress: 0,
      estimated_duration: 3600
    }

    socket =
      socket
      |> put_flash(:info, "Experiment started: #{experiment_id}")
      |> assign(:show_experiment_modal, false)
      |> update(:running_experiments, fn experiments -> [new_experiment | experiments] end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_lab_metrics, socket) do
    socket =
      socket
      |> update_lab_metrics()
      |> update_experiment_progress()

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:labs}
          current_path={"/labs/#{@lab_id}"}
          page_title={"Lab: #{@lab_id}"}
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={"🧪 Lab: #{@lab_data.name}"}
          subtitle={"#{@lab_data.domain} • #{@lab_data.status |> to_string() |> String.capitalize()}"}
        />
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <.overview_content {assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  # Content Components

  defp overview_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Lab Information -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Lab Information
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
          <.lab_stat_card
            title="Status"
            value={@lab_data.status |> to_string() |> String.capitalize()}
            icon="🟢"
            color="green"
          />
          <.lab_stat_card
            title="Running Experiments"
            value={@running_experiments_count}
            icon="🔬"
            color="blue"
          />
          <.lab_stat_card
            title="Total Experiments"
            value={@total_experiments}
            icon="📊"
            color="purple"
          />
          <.lab_stat_card
            title="Success Rate"
            value={"#{@success_rate}%"}
            icon="✅"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Resource Utilization -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Resource Utilization
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@resource_usage.cpu}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">CPU Usage</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@resource_usage.memory}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Memory Usage</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {@resource_usage.storage}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Storage Usage</div>
          </div>
        </div>
      </div>
      
    <!-- Running Experiments -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Running Experiments
        </h3>
        <%= if Enum.empty?(@running_experiments) do %>
          <div class="text-center py-8">
            <div class="text-gray-500 dark:text-gray-400">
              <p class="text-lg mb-2">No running experiments</p>
              <p class="text-sm">Start a new experiment to begin cognitive model development</p>
            </div>
          </div>
        <% else %>
          <div class="space-y-4">
            <%= for experiment <- @running_experiments do %>
              <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                <div class="flex items-center justify-between">
                  <div>
                    <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                      {experiment.name}
                    </h5>
                    <p class="text-xs text-gray-500 dark:text-gray-400">
                      Type: {experiment.type} • Progress: {experiment.progress}%
                    </p>
                  </div>
                  <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                    {experiment.status |> to_string() |> String.upcase()}
                  </span>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    socket
    |> assign(:loading, false)
    |> assign(:error, nil)
    |> load_lab_data()
    |> load_experiments()
    |> load_resource_usage()
  end

  defp load_lab_data(socket) do
    # Mock lab data
    lab_data = %{
      id: socket.assigns.lab_id,
      name: "Advanced OSINT Cognitive Model",
      description: "Experimental lab for developing advanced OSINT analysis capabilities",
      domain: "osint",
      model_type: "transformer",
      priority: "high",
      status: :active,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-86_400 * 3, :second)
    }

    assign(socket, :lab_data, lab_data)
  end

  defp load_experiments(socket) do
    running_experiments = [
      %{
        id: "exp_001",
        name: "OSINT Entity Recognition Training",
        type: "training",
        status: :running,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600, :second),
        progress: 45,
        estimated_duration: 7200
      }
    ]

    socket
    |> assign(:running_experiments, running_experiments)
    |> assign(:running_experiments_count, length(running_experiments))
    |> assign(:total_experiments, 12)
    |> assign(:completed_experiments, 8)
    |> assign(:failed_experiments, 3)
    |> assign(:success_rate, 72.7)
  end

  defp load_resource_usage(socket) do
    resource_usage = %{
      cpu: 67,
      memory: 45,
      storage: 23
    }

    assign(socket, :resource_usage, resource_usage)
  end

  defp update_lab_metrics(socket), do: socket

  defp update_experiment_progress(socket) do
    # Update progress for running experiments
    updated_experiments =
      Enum.map(socket.assigns.running_experiments, fn experiment ->
        if experiment.status == :running do
          new_progress = min(100, experiment.progress + :rand.uniform(5))
          %{experiment | progress: new_progress}
        else
          experiment
        end
      end)

    assign(socket, :running_experiments, updated_experiments)
  end

  # Component Functions

  defp lab_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <span class="text-2xl">{@icon}</span>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                {@title}
              </dt>
              <dd class={[
                "text-lg font-medium",
                case @color do
                  "green" -> "text-green-600 dark:text-green-400"
                  "blue" -> "text-blue-600 dark:text-blue-400"
                  "purple" -> "text-purple-600 dark:text-purple-400"
                  "yellow" -> "text-yellow-600 dark:text-yellow-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Loading Spinner
  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
    </div>
    """
  end
end
