defmodule PrismaticWeb.InvestigationLive do
  @moduledoc """
  Investigation Platform LiveView - Real-time investigation dashboard

  Features:
  - Create new investigations
  - Real-time agent coordination display
  - Findings stream from Blackboard
  - Anomaly detection results
  - Evidence package generation
  - Network graph visualization
  """

  use PrismaticWeb, :live_view

  # TODO(ARCHER-SUPREME-021): Blackboard alias unused - removed
  # alias Prismatic.Blackboard
  alias Prismatic.Societies.Events

  # Valid investigation phases for execution (memory safety)
  @valid_phases ~w(initialization ingest_normalization linkage_analysis anomaly_detection)a

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to global investigation events
    if connected?(socket) do
      Events.subscribe_global()
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:investigations")
    end

    socket =
      socket
      |> assign(:investigations, [])
      |> assign(:active_investigation, nil)
      |> assign(:findings, [])
      |> assign(:anomalies, [])
      |> assign(:agents_status, %{})
      |> assign(:creating, false)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"investigation_id" => investigation_id}, _uri, socket) do
    # Load specific investigation
    findings = InvestigationPlatform.get_findings(investigation_id)
    anomalies = Enum.filter(findings, fn f -> f.type == :anomaly end)

    socket =
      socket
      |> assign(:active_investigation, investigation_id)
      |> assign(:findings, findings)
      |> assign(:anomalies, anomalies)

    {:noreply, socket}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("create_investigation", %{"name" => name, "subject" => subject}, socket) do
    # Create new investigation society
    case InvestigationPlatform.create_investigation_society(name, %{ico: subject}) do
      {:ok, society_id, _config} ->
        socket =
          socket
          |> assign(:creating, false)
          |> push_navigate(to: ~p"/investigations/#{society_id}")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to create investigation: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  def handle_event("toggle_create_form", _params, socket) do
    {:noreply, assign(socket, :creating, not socket.assigns.creating)}
  end

  def handle_event("execute_phase", %{"phase" => phase}, socket) do
    investigation_id = socket.assigns.active_investigation

    with {:ok, phase_atom} <- validate_phase(phase),
         {:ok, task_id} <- InvestigationPlatform.execute_phase(investigation_id, phase_atom) do
      socket = put_flash(socket, :info, "Phase #{phase} started (task: #{task_id})")
      {:noreply, socket}
    else
      {:error, :invalid_phase} ->
        socket = put_flash(socket, :error, "Invalid phase: #{phase}")
        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to execute phase: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  # Memory-safe phase validation
  defp validate_phase(phase)
       when phase in ["initialization", "ingest_normalization", "linkage_analysis", "anomaly_detection"] do
    {:ok, String.to_existing_atom(phase)}
  end

  defp validate_phase(_phase), do: {:error, :invalid_phase}

  def handle_event("create_evidence_package", _params, socket) do
    investigation_id = socket.assigns.active_investigation

    case InvestigationPlatform.create_evidence_package(investigation_id) do
      {:ok, package} ->
        socket = put_flash(socket, :success, "Evidence package created: #{package.package_id}")
        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to create package: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:investigation_started, config}, socket) do
    investigations = [config | socket.assigns.investigations]
    {:noreply, assign(socket, :investigations, investigations)}
  end

  def handle_info({:blackboard_message, _topic, message}, socket) do
    # New finding posted to Blackboard
    if socket.assigns.active_investigation do
      content = message.content

      if Map.get(content, :society_id) == socket.assigns.active_investigation do
        findings = [message | socket.assigns.findings]
        {:noreply, assign(socket, :findings, findings)}
      else
        {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                🔍 Investigation Platform
              </h1>
              <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                Corporate network analysis & anomaly detection
              </p>
            </div>

            <button
              phx-click="toggle_create_form"
              class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
            >
              + New Investigation
            </button>
          </div>
        </div>
      </div>

      <%= if @creating do %>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
              Create New Investigation
            </h2>

            <form phx-submit="create_investigation" class="space-y-4">
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Investigation Name
                </label>
                <input
                  type="text"
                  name="name"
                  required
                  class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                  placeholder="e.g., Shell Company Network Analysis"
                />
              </div>

              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Primary Subject (IČO)
                </label>
                <input
                  type="text"
                  name="subject"
                  required
                  class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                  placeholder="e.g., 12345678"
                />
              </div>

              <div class="flex gap-3">
                <button
                  type="submit"
                  class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700"
                >
                  Create Investigation
                </button>
                <button
                  type="button"
                  phx-click="toggle_create_form"
                  class="px-4 py-2 bg-gray-300 text-gray-700 rounded-lg hover:bg-gray-400"
                >
                  Cancel
                </button>
              </div>
            </form>
          </div>
        </div>
      <% end %>

      <%= if @active_investigation do %>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6 space-y-6">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center justify-between">
              <div>
                <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
                  Investigation: {@active_investigation}
                </h2>
                <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">
                  {length(@findings)} findings | {length(@anomalies)} anomalies detected
                </p>
              </div>

              <button
                phx-click="create_evidence_package"
                class="px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700"
              >
                📦 Create Evidence Package
              </button>
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold mb-4 text-gray-900 dark:text-white">
              Investigation Phases
            </h3>

            <div class="grid grid-cols-2 md:grid-cols-4 gap-3">
              <button
                phx-click="execute_phase"
                phx-value-phase="initialization"
                class="px-4 py-3 bg-blue-100 dark:bg-blue-900 text-blue-700 dark:text-blue-300 rounded-lg hover:bg-blue-200 dark:hover:bg-blue-800 transition-colors text-sm font-medium"
              >
                1️⃣ Initialization
              </button>

              <button
                phx-click="execute_phase"
                phx-value-phase="ingest_normalization"
                class="px-4 py-3 bg-green-100 dark:bg-green-900 text-green-700 dark:text-green-300 rounded-lg hover:bg-green-200 dark:hover:bg-green-800 transition-colors text-sm font-medium"
              >
                2️⃣ Ingest & Normalize
              </button>

              <button
                phx-click="execute_phase"
                phx-value-phase="linkage_analysis"
                class="px-4 py-3 bg-yellow-100 dark:bg-yellow-900 text-yellow-700 dark:text-yellow-300 rounded-lg hover:bg-yellow-200 dark:hover:bg-yellow-800 transition-colors text-sm font-medium"
              >
                3️⃣ Network Analysis
              </button>

              <button
                phx-click="execute_phase"
                phx-value-phase="anomaly_detection"
                class="px-4 py-3 bg-red-100 dark:bg-red-900 text-red-700 dark:text-red-300 rounded-lg hover:bg-red-200 dark:hover:bg-red-800 transition-colors text-sm font-medium"
              >
                4️⃣ Anomaly Detection
              </button>
            </div>
          </div>

          <%= if length(@anomalies) > 0 do %>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <h3 class="text-lg font-semibold mb-4 text-gray-900 dark:text-white">
                🚨 Detected Anomalies
              </h3>

              <div class="space-y-3">
                <%= for finding <- @anomalies do %>
                  <% anomaly = finding.content.anomaly %>
                  <div class="border-l-4 border-red-500 bg-red-50 dark:bg-red-900/20 p-4 rounded-r-lg">
                    <div class="flex items-start justify-between">
                      <div class="flex-1">
                        <div class="flex items-center gap-2 mb-2">
                          <span class={[
                            "px-2 py-1 text-xs font-semibold rounded",
                            severity_class(anomaly.severity)
                          ]}>
                            {anomaly.severity}
                          </span>
                          <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                            {anomaly.type}
                          </span>
                          <span class="text-sm text-gray-500 dark:text-gray-400">
                            Score: {Float.round(anomaly.score, 2)}
                          </span>
                        </div>

                        <p class="text-sm text-gray-900 dark:text-white mb-2">
                          {anomaly.description}
                        </p>

                        <p class="text-xs text-gray-600 dark:text-gray-400 italic">
                          Alternative: {anomaly.alternative_explanation}
                        </p>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold mb-4 text-gray-900 dark:text-white">
              📊 Investigation Findings Stream
            </h3>

            <div class="space-y-2 max-h-96 overflow-y-auto">
              <%= for finding <- Enum.take(@findings, 50) do %>
                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-3 hover:bg-gray-50 dark:hover:bg-gray-750 transition-colors">
                  <div class="flex items-center gap-2 mb-1">
                    <span class={[
                      "px-2 py-1 text-xs font-semibold rounded",
                      frame_type_class(finding.type)
                    ]}>
                      {finding.type}
                    </span>
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      {format_timestamp(finding.created_at)}
                    </span>
                  </div>

                  <p class="text-sm text-gray-900 dark:text-white">
                    {summarize_finding(finding)}
                  </p>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      <% else %>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12 text-center">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-4">No active investigation selected</p>
            <p class="text-sm">Create a new investigation to begin analysis</p>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp severity_class(:critical), do: "bg-red-600 text-white"
  defp severity_class(:high), do: "bg-orange-500 text-white"
  defp severity_class(:medium), do: "bg-yellow-500 text-gray-900"
  defp severity_class(:low), do: "bg-blue-500 text-white"
  defp severity_class(_), do: "bg-gray-500 text-white"

  defp frame_type_class(:anomaly), do: "bg-red-100 dark:bg-red-900 text-red-700 dark:text-red-300"
  defp frame_type_class(:data), do: "bg-blue-100 dark:bg-blue-900 text-blue-700 dark:text-blue-300"
  defp frame_type_class(:result), do: "bg-green-100 dark:bg-green-900 text-green-700 dark:text-green-300"
  defp frame_type_class(_), do: "bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300"

  defp format_timestamp(dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp summarize_finding(finding) do
    case finding.type do
      :data ->
        entity = get_in(finding, [:content, :entity])
        if entity, do: "Data collected for: #{entity.name} (#{entity.ico})", else: "Data collection"

      :anomaly ->
        get_in(finding, [:content, :anomaly, :description]) || "Anomaly detected"

      :result ->
        analysis_type = get_in(finding, [:content, :analysis_type])
        "Analysis complete: #{analysis_type}"

      _ ->
        "Finding: #{finding.id}"
    end
  end
end
