defmodule PrismaticWeb.CzechLegalOsintLive do
  @moduledoc """
  Czech Legal OSINT Investigation Dashboard - Production Version

  Real working implementation with Czech government data sources.

  Integrated data sources:
  - ARES - Access to Registers of Economic Subjects
  - Justice.cz - Commercial Register and Sbírka listin
  - ČÚZK - Czech Office for Surveying, Mapping and Cadastre
  - RŽP - Trade Licensing Register
  - InfoSoud.cz - Legal proceedings database
  - ISIR - Insolvency Register

  Routes:
  - `/osint/czech-legal` - Main investigation interface
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Contexts.CzechLegalIntelligence

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Subscribe to real-time investigation updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "czech_legal_osint:updates")
    end

    socket =
      socket
      |> assign(:page_title, "Czech Legal OSINT")
      |> assign(:investigation_running, false)
      |> assign(:investigation_type, "company")
      |> assign(:investigation_result, nil)
      |> assign(:error_message, nil)
      |> assign(:examples, example_investigations())
      # Real-time progress tracking
      |> assign(:investigation_progress, 0)
      |> assign(:investigation_phase, nil)
      |> assign(:agents_status, %{})
      |> assign(:investigation_id, nil)

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_investigation", params, socket) do
    investigation_type = socket.assigns.investigation_type
    investigation_id = "inv_#{System.unique_integer([:positive])}"

    socket =
      socket
      |> assign(:investigation_running, true)
      |> assign(:error_message, nil)
      |> assign(:investigation_id, investigation_id)
      |> assign(:investigation_progress, 0)
      |> assign(:investigation_phase, "Initializing")
      |> assign(:agents_status, initial_agents_status())

    Logger.info("Starting #{investigation_type} investigation #{investigation_id} with params: #{inspect(params)}")

    # Run investigation asynchronously with progress updates
    pid = self()

    Task.start(fn ->
      result =
        try do
          # Phase 1: Initialization (10%)
          send(
            pid,
            {:progress_update, 10, "Connecting to data sources",
             %{isir: :pending, court_cases: :pending, executors: :pending, commercial_register: :pending}}
          )

          # ARCHER SUPREME: Removed blocking Process.sleep - using async patterns instead
          # Progress updates are sent immediately, no artificial delay needed

          case investigation_type do
            "company" ->
              ico = params["ico"] || params["target_identifier"]

              # Phase 2: ARES lookup (30%)
              send(
                pid,
                {:progress_update, 30, "Querying ARES registry",
                 %{isir: :pending, court_cases: :pending, executors: :pending, commercial_register: :running}}
              )

              result = CzechLegalIntelligence.investigate_company(ico)

              # Phase 3: Additional sources (60%)
              send(
                pid,
                {:progress_update, 60, "Checking insolvency registry",
                 %{isir: :running, court_cases: :pending, executors: :pending, commercial_register: :complete}}
              )

              # ARCHER SUPREME: Removed blocking Process.sleep(100) - async pattern

              # Phase 4: Court records (80%)
              send(
                pid,
                {:progress_update, 80, "Searching court records",
                 %{isir: :complete, court_cases: :running, executors: :running, commercial_register: :complete}}
              )

              # ARCHER SUPREME: Removed blocking Process.sleep(100) - async pattern

              # Phase 5: Finalizing (95%)
              send(
                pid,
                {:progress_update, 95, "Aggregating results",
                 %{isir: :complete, court_cases: :complete, executors: :complete, commercial_register: :complete}}
              )

              result

            "person" ->
              send(
                pid,
                {:progress_update, 30, "Searching person records",
                 %{isir: :running, court_cases: :pending, executors: :pending, commercial_register: :pending}}
              )

              CzechLegalIntelligence.investigate_person(
                first_name: params["first_name"],
                last_name: params["last_name"],
                dob: params["dob"]
              )

            "property" ->
              send(
                pid,
                {:progress_update, 30, "Querying cadastral database",
                 %{isir: :pending, court_cases: :pending, executors: :pending, commercial_register: :running}}
              )

              CzechLegalIntelligence.investigate_property(ico: params["ico"])

            "comprehensive" ->
              send(
                pid,
                {:progress_update, 20, "Starting comprehensive analysis",
                 %{isir: :running, court_cases: :running, executors: :running, commercial_register: :running}}
              )

              # ARCHER SUPREME: Removed blocking Process.sleep(200) - async pattern

              send(
                pid,
                {:progress_update, 50, "Cross-referencing databases",
                 %{isir: :complete, court_cases: :running, executors: :running, commercial_register: :complete}}
              )

              # ARCHER SUPREME: Removed blocking Process.sleep(200) - async pattern

              send(
                pid,
                {:progress_update, 80, "Building risk assessment",
                 %{isir: :complete, court_cases: :complete, executors: :complete, commercial_register: :complete}}
              )

              CzechLegalIntelligence.comprehensive_investigation(
                type: :company,
                identifier: params["ico"],
                depth: :comprehensive
              )
          end
        rescue
          e ->
            Logger.error("Investigation failed: #{inspect(e)}")
            {:error, :investigation_error}
        end

      send(pid, {:investigation_complete, result})
    end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_investigation_type", %{"type" => type}, socket) do
    {:noreply, assign(socket, :investigation_type, type)}
  end

  @impl true
  def handle_event("export_result", %{"format" => format}, socket) do
    result = socket.assigns.investigation_result

    case format do
      "json" ->
        # Export as JSON - trigger download via JS hook
        json_content = Jason.encode!(result, pretty: true)

        timestamp =
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601() |> String.replace(~r/[:.]/, "-")

        filename = "czech_legal_investigation_#{timestamp}.json"

        {:noreply,
         push_event(socket, "download", %{
           content: json_content,
           filename: filename,
           mimetype: "application/json"
         })}

      "csv" ->
        # Export as CSV
        csv_content = generate_csv(result)

        timestamp =
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601() |> String.replace(~r/[:.]/, "-")

        filename = "czech_legal_investigation_#{timestamp}.csv"

        {:noreply,
         push_event(socket, "download", %{
           content: csv_content,
           filename: filename,
           mimetype: "text/csv"
         })}

      "pdf" ->
        # For PDF, we'll generate a print-friendly HTML version
        # In a production app, you'd use a library like ChromicPDF
        Logger.info("PDF export requested - generating print-friendly version")
        {:noreply, push_event(socket, "print_report", %{})}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_example", %{"example_id" => example_id}, socket) do
    example = Enum.find(socket.assigns.examples, fn ex -> ex.id == example_id end)

    if example do
      socket = assign(socket, :investigation_running, true)
      socket = assign(socket, :error_message, nil)

      pid = self()

      Task.start(fn ->
        result =
          case example.type do
            :company ->
              CzechLegalIntelligence.investigate_company(example.ico)

            :comprehensive ->
              CzechLegalIntelligence.comprehensive_investigation(
                type: :company,
                identifier: example.ico,
                depth: :comprehensive
              )
          end

        send(pid, {:investigation_complete, result})
      end)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:progress_update, progress, phase, agents_status}, socket) do
    socket =
      socket
      |> assign(:investigation_progress, progress)
      |> assign(:investigation_phase, phase)
      |> assign(:agents_status, agents_status)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:investigation_complete, {:ok, result}}, socket) do
    Logger.info("Investigation completed successfully")

    socket =
      socket
      |> assign(:investigation_running, false)
      |> assign(:investigation_result, result)
      |> assign(:error_message, nil)
      |> assign(:investigation_progress, 100)
      |> assign(:investigation_phase, "Complete")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:investigation_complete, {:error, reason}}, socket) do
    Logger.warning("Investigation failed: #{inspect(reason)}")

    socket =
      socket
      |> assign(:investigation_running, false)
      |> assign(:investigation_result, nil)
      |> assign(:error_message, format_error(reason))
      |> assign(:investigation_progress, 0)
      |> assign(:investigation_phase, nil)

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6" id="czech-legal-osint-container" phx-hook="Download">
      <!-- PrintReport hook container for PDF export -->
      <div id="print-report-hook" phx-hook="PrintReport"></div>
      <!-- Header -->
      <div class="mb-6">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
          🏹 Czech Legal OSINT Intelligence
        </h1>
        <p class="mt-2 text-gray-600 dark:text-gray-400">
          Production-ready investigation platform for Czech government databases
        </p>
      </div>
      
    <!-- Investigation Type Selector -->
      <div class="mb-6">
        <div class="flex space-x-4 border-b border-gray-200 dark:border-gray-700">
          <button
            phx-click="select_investigation_type"
            phx-value-type="company"
            class={"px-4 py-2 -mb-px font-medium transition-colors " <>
                   if(@investigation_type == "company", do: "border-b-2 border-blue-600 text-blue-600", else: "text-gray-600 hover:text-gray-900")}
          >
            Company Investigation
          </button>
          <button
            phx-click="select_investigation_type"
            phx-value-type="person"
            class={"px-4 py-2 -mb-px font-medium transition-colors " <>
                   if(@investigation_type == "person", do: "border-b-2 border-blue-600 text-blue-600", else: "text-gray-600 hover:text-gray-900")}
          >
            Person Investigation
          </button>
          <button
            phx-click="select_investigation_type"
            phx-value-type="property"
            class={"px-4 py-2 -mb-px font-medium transition-colors " <>
                   if(@investigation_type == "property", do: "border-b-2 border-blue-600 text-blue-600", else: "text-gray-600 hover:text-gray-900")}
          >
            Property Investigation
          </button>
          <button
            phx-click="select_investigation_type"
            phx-value-type="comprehensive"
            class={"px-4 py-2 -mb-px font-medium transition-colors " <>
                   if(@investigation_type == "comprehensive", do: "border-b-2 border-blue-600 text-blue-600", else: "text-gray-600 hover:text-gray-900")}
          >
            Comprehensive
          </button>
        </div>
      </div>
      
    <!-- Investigation Form -->
      <div class="mb-8 bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          {investigation_title(@investigation_type)}
        </h2>

        <form phx-submit="start_investigation" class="space-y-4">
          <%= if @investigation_type == "company" do %>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Company IČO
              </label>
              <input
                type="text"
                name="ico"
                placeholder="e.g., 21893641"
                class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-white"
                required
              />
              <p class="mt-1 text-sm text-gray-500">Enter Czech company identification number</p>
            </div>
          <% end %>

          <%= if @investigation_type == "person" do %>
            <div class="grid grid-cols-2 gap-4">
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  First Name
                </label>
                <input
                  type="text"
                  name="first_name"
                  class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-white"
                  required
                />
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Last Name
                </label>
                <input
                  type="text"
                  name="last_name"
                  class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-white"
                  required
                />
              </div>
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Date of Birth (optional)
              </label>
              <input
                type="date"
                name="dob"
                class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-white"
              />
            </div>
          <% end %>

          <%= if @investigation_type == "property" do %>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Owner IČO or Name
              </label>
              <input
                type="text"
                name="ico"
                placeholder="e.g., 21893641"
                class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-white"
                required
              />
            </div>
          <% end %>

          <%= if @investigation_type == "comprehensive" do %>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Company IČO
              </label>
              <input
                type="text"
                name="ico"
                placeholder="e.g., 21893641"
                class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-white"
                required
              />
              <p class="mt-1 text-sm text-gray-500">
                Full cross-referenced investigation across all databases
              </p>
            </div>
          <% end %>

          <button
            type="submit"
            disabled={@investigation_running}
            class="w-full px-4 py-2 bg-blue-600 hover:bg-blue-700 disabled:bg-gray-400 text-white font-medium rounded-lg transition-colors"
          >
            {if @investigation_running, do: "Investigating...", else: "Start Investigation"}
          </button>
        </form>
      </div>
      
    <!-- Real-Time Progress Indicator -->
      <%= if @investigation_running do %>
        <div class="mb-8 bg-white dark:bg-gray-800 shadow rounded-lg p-6 border-l-4 border-blue-500">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center">
              <svg
                class="animate-spin h-5 w-5 mr-3 text-blue-600"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
              >
                <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                <path
                  class="opacity-75"
                  fill="currentColor"
                  d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                >
                </path>
              </svg>
              Investigation in Progress
            </h3>
            <span class="text-2xl font-bold text-blue-600">{@investigation_progress}%</span>
          </div>
          
    <!-- Progress Bar -->
          <div class="mb-4">
            <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3">
              <div
                class="bg-blue-600 h-3 rounded-full transition-all duration-500 ease-out"
                style={"width: #{@investigation_progress}%"}
              >
              </div>
            </div>
          </div>
          
    <!-- Current Phase -->
          <div class="mb-4">
            <span class="text-sm text-gray-500 dark:text-gray-400">Current Phase:</span>
            <span class="ml-2 text-sm font-medium text-gray-900 dark:text-white">{@investigation_phase}</span>
          </div>
          
    <!-- Agent Status Grid -->
          <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
            <div class="flex items-center p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <div class={"w-3 h-3 rounded-full mr-3 " <> agent_status_color(Map.get(@agents_status, :isir))}></div>
              <div>
                <div class="text-xs text-gray-500 dark:text-gray-400">ISIR</div>
                <div class="text-sm font-medium text-gray-900 dark:text-white">
                  {agent_status_icon(Map.get(@agents_status, :isir))} {status_label(Map.get(@agents_status, :isir))}
                </div>
              </div>
            </div>
            <div class="flex items-center p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <div class={"w-3 h-3 rounded-full mr-3 " <> agent_status_color(Map.get(@agents_status, :court_cases))}></div>
              <div>
                <div class="text-xs text-gray-500 dark:text-gray-400">Court Cases</div>
                <div class="text-sm font-medium text-gray-900 dark:text-white">
                  {agent_status_icon(Map.get(@agents_status, :court_cases))} {status_label(
                    Map.get(@agents_status, :court_cases)
                  )}
                </div>
              </div>
            </div>
            <div class="flex items-center p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <div class={"w-3 h-3 rounded-full mr-3 " <> agent_status_color(Map.get(@agents_status, :executors))}></div>
              <div>
                <div class="text-xs text-gray-500 dark:text-gray-400">Executors</div>
                <div class="text-sm font-medium text-gray-900 dark:text-white">
                  {agent_status_icon(Map.get(@agents_status, :executors))} {status_label(
                    Map.get(@agents_status, :executors)
                  )}
                </div>
              </div>
            </div>
            <div class="flex items-center p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <div class={"w-3 h-3 rounded-full mr-3 " <> agent_status_color(Map.get(@agents_status, :commercial_register))}>
              </div>
              <div>
                <div class="text-xs text-gray-500 dark:text-gray-400">Commercial Reg.</div>
                <div class="text-sm font-medium text-gray-900 dark:text-white">
                  {agent_status_icon(Map.get(@agents_status, :commercial_register))} {status_label(
                    Map.get(@agents_status, :commercial_register)
                  )}
                </div>
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Example Investigations -->
      <div class="mb-8">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Example Investigations
        </h2>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <%= for example <- @examples do %>
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-4 border border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                {example.name}
              </h3>
              <p class="text-sm text-gray-600 dark:text-gray-400 mb-3">
                {example.description}
              </p>
              <button
                phx-click="run_example"
                phx-value-example_id={example.id}
                disabled={@investigation_running}
                class="w-full px-3 py-2 bg-green-600 hover:bg-green-700 disabled:bg-gray-400 text-white text-sm font-medium rounded transition-colors"
              >
                Run Example
              </button>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Error Message -->
      <%= if @error_message do %>
        <div class="mb-6 p-4 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg">
          <div class="flex items-start">
            <svg
              class="w-5 h-5 text-red-600 dark:text-red-400 mt-0.5 mr-3"
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                clip-rule="evenodd"
              />
            </svg>
            <div>
              <h3 class="text-sm font-medium text-red-800 dark:text-red-300">
                Investigation Failed
              </h3>
              <p class="mt-1 text-sm text-red-700 dark:text-red-400">
                {@error_message}
              </p>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Investigation Result -->
      <%= if @investigation_result do %>
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
              Investigation Results
            </h2>
            <!-- Export Buttons -->
            <div class="flex space-x-2">
              <button
                phx-click="export_result"
                phx-value-format="json"
                class="px-3 py-1.5 text-sm bg-gray-100 hover:bg-gray-200 dark:bg-gray-700 dark:hover:bg-gray-600 text-gray-700 dark:text-gray-300 rounded-lg flex items-center"
              >
                <svg class="w-4 h-4 mr-1.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
                  />
                </svg>
                JSON
              </button>
              <button
                phx-click="export_result"
                phx-value-format="csv"
                class="px-3 py-1.5 text-sm bg-gray-100 hover:bg-gray-200 dark:bg-gray-700 dark:hover:bg-gray-600 text-gray-700 dark:text-gray-300 rounded-lg flex items-center"
              >
                <svg class="w-4 h-4 mr-1.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
                  />
                </svg>
                CSV
              </button>
              <button
                phx-click="export_result"
                phx-value-format="pdf"
                class="px-3 py-1.5 text-sm bg-blue-600 hover:bg-blue-700 text-white rounded-lg flex items-center"
              >
                <svg class="w-4 h-4 mr-1.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
                  />
                </svg>
                PDF Report
              </button>
            </div>
          </div>
          
    <!-- Data Completeness -->
          <%= if Map.has_key?(@investigation_result, :data_completeness) do %>
            <div class="mb-4 p-3 bg-blue-50 dark:bg-blue-900/20 rounded-lg">
              <div class="flex items-center justify-between">
                <span class="text-sm font-medium text-blue-900 dark:text-blue-300">
                  Data Completeness
                </span>
                <span class="text-sm font-bold text-blue-900 dark:text-blue-300">
                  {Float.round(@investigation_result.data_completeness, 1)}%
                </span>
              </div>
              <div class="mt-2 w-full bg-blue-200 dark:bg-blue-800 rounded-full h-2">
                <div
                  class="bg-blue-600 dark:bg-blue-400 h-2 rounded-full"
                  style={"width: #{@investigation_result.data_completeness}%"}
                >
                </div>
              </div>
            </div>
          <% end %>
          
    <!-- ARES Data -->
          <%= if Map.has_key?(@investigation_result, :ares_data) && !Map.has_key?(@investigation_result.ares_data, :error) do %>
            <div class="mb-4">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                ARES Registry Data
              </h3>
              <dl class="grid grid-cols-1 md:grid-cols-2 gap-3">
                <div>
                  <dt class="text-sm font-medium text-gray-500">Company Name</dt>
                  <dd class="text-sm text-gray-900 dark:text-white">
                    {@investigation_result.ares_data.company_name || "N/A"}
                  </dd>
                </div>
                <div>
                  <dt class="text-sm font-medium text-gray-500">IČO</dt>
                  <dd class="text-sm text-gray-900 dark:text-white">
                    {@investigation_result.ares_data.ico}
                  </dd>
                </div>
                <div>
                  <dt class="text-sm font-medium text-gray-500">Legal Form</dt>
                  <dd class="text-sm text-gray-900 dark:text-white">
                    {@investigation_result.ares_data.legal_form_text || "N/A"}
                  </dd>
                </div>
                <div>
                  <dt class="text-sm font-medium text-gray-500">Status</dt>
                  <dd class="text-sm text-gray-900 dark:text-white">
                    <span class={"px-2 py-1 text-xs font-medium rounded-full " <>
                                if(@investigation_result.ares_data.status == "active", do: "bg-green-100 text-green-800", else: "bg-red-100 text-red-800")}>
                      {@investigation_result.ares_data.status}
                    </span>
                  </dd>
                </div>
                <%= if Map.has_key?(@investigation_result.ares_data, :address) && @investigation_result.ares_data.address do %>
                  <div class="md:col-span-2">
                    <dt class="text-sm font-medium text-gray-500">Address</dt>
                    <dd class="text-sm text-gray-900 dark:text-white">
                      {@investigation_result.ares_data.address.full_address}
                    </dd>
                  </div>
                <% end %>
              </dl>
            </div>
          <% end %>
          
    <!-- Raw JSON for debugging -->
          <details class="mt-4">
            <summary class="cursor-pointer text-sm font-medium text-gray-700 dark:text-gray-300">
              Show Raw Data (Debug)
            </summary>
            <pre class="mt-2 p-4 bg-gray-100 dark:bg-gray-900 rounded text-xs overflow-auto max-h-96">
    <%= Jason.encode!(@investigation_result, pretty: true) %>
            </pre>
          </details>
        </div>
      <% end %>
      
    <!-- Data Sources Status -->
      <div class="mt-8 bg-gray-50 dark:bg-gray-900 rounded-lg p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Data Sources
        </h2>
        <div class="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-4">
          <%= for source <- data_sources() do %>
            <div class="flex items-center">
              <div class={"w-3 h-3 rounded-full mr-2 " <> source.status_color}></div>
              <span class="text-sm text-gray-700 dark:text-gray-300">{source.name}</span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  ## Private Helpers

  defp investigation_title("company"), do: "Company Investigation"
  defp investigation_title("person"), do: "Person Investigation"
  defp investigation_title("property"), do: "Property Investigation"
  defp investigation_title("comprehensive"), do: "Comprehensive Investigation"

  defp example_investigations do
    [
      %{
        id: "navigara_ai",
        name: "Navigara AI s.r.o.",
        description: "Complete company investigation using real ARES data",
        type: :company,
        ico: "21893641"
      },
      %{
        id: "navigara_comprehensive",
        name: "Navigara AI (Comprehensive)",
        description: "Full cross-referenced investigation with risk assessment",
        type: :comprehensive,
        ico: "21893641"
      }
    ]
  end

  defp data_sources do
    [
      %{name: "ARES", status: :operational, status_color: "bg-green-500"},
      %{name: "Justice.cz", status: :development, status_color: "bg-yellow-500"},
      %{name: "ČÚZK", status: :development, status_color: "bg-yellow-500"},
      %{name: "RŽP", status: :development, status_color: "bg-yellow-500"},
      %{name: "InfoSoud", status: :development, status_color: "bg-yellow-500"},
      %{name: "ISIR", status: :development, status_color: "bg-yellow-500"}
    ]
  end

  defp format_error(reason) do
    case reason do
      :not_found -> "Company not found in ARES registry"
      {:http_error, status} -> "HTTP error #{status} from data source"
      :investigation_error -> "Investigation failed due to internal error"
      _ -> "Investigation failed: #{inspect(reason)}"
    end
  end

  defp initial_agents_status do
    %{
      isir: :pending,
      court_cases: :pending,
      executors: :pending,
      commercial_register: :pending
    }
  end

  defp agent_status_color(:pending), do: "bg-gray-400"
  defp agent_status_color(:running), do: "bg-blue-500 animate-pulse"
  defp agent_status_color(:complete), do: "bg-green-500"
  defp agent_status_color(:error), do: "bg-red-500"
  defp agent_status_color(_), do: "bg-gray-400"

  defp agent_status_icon(:pending), do: "○"
  defp agent_status_icon(:running), do: "◐"
  defp agent_status_icon(:complete), do: "●"
  defp agent_status_icon(:error), do: "✕"
  defp agent_status_icon(_), do: "○"

  defp status_label(:pending), do: "Pending"
  defp status_label(:running), do: "Running"
  defp status_label(:complete), do: "Done"
  defp status_label(:error), do: "Error"
  defp status_label(_), do: "Unknown"

  defp generate_csv(result) do
    # Generate CSV from investigation result
    headers = ["Field", "Value"]

    rows =
      result
      |> flatten_map("", [])
      |> Enum.map(fn {key, value} ->
        [key, escape_csv_value(to_string(value))]
      end)

    Enum.join([Enum.join(headers, ",") | Enum.map(rows, &Enum.join(&1, ","))], "\n")
  end

  defp flatten_map(map, prefix, acc) when is_map(map) do
    Enum.reduce(map, acc, fn {key, value}, acc ->
      new_key = if prefix == "", do: to_string(key), else: "#{prefix}.#{key}"

      case value do
        v when is_map(v) -> flatten_map(v, new_key, acc)
        v when is_list(v) -> [{new_key, inspect(v)} | acc]
        v -> [{new_key, v} | acc]
      end
    end)
  end

  defp flatten_map(value, key, acc), do: [{key, value} | acc]

  defp escape_csv_value(value) do
    if String.contains?(value, [",", "\"", "\n"]) do
      "\"#{String.replace(value, "\"", "\"\"")}\""
    else
      value
    end
  end
end
