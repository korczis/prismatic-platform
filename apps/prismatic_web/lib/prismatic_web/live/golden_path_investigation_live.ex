defmodule PrismaticWeb.GoldenPathInvestigationLive do
  @moduledoc """
  Golden Path Investigation - Premium Intelligence Investigation Interface.

  This is the core product demo flow for enterprise clients:
  1. User inputs email, domain, or IČO
  2. System processes via REAL AIAD/IR pipeline (Prismatic.Investigations)
  3. Generates single A4 Intelligence Report
  4. Shows results with PDF export

  ALPINE REGIME: Zero complexity, maximum focus on customer value.
  Premium UI: Professional branding, smooth animations, enterprise-ready design.
  Real integration: Creates Case -> starts EpistemicRun -> subscribes to PubSub -> displays real results.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]

  # CSRF token available via Phoenix.Component.csrf_token/0 in templates

  alias Phoenix.PubSub
  alias Prismatic.Investigations
  alias Prismatic.Investigations.ProvenanceManifests
  alias PrismaticWeb.Analytics.GoldenPathAnalytics
  alias PrismaticWeb.Components.UnifiedTable

  # Sample investigation targets for demo purposes
  @sample_investigations [
    %{input: "demo@prismatic.ai", type: "email", label: "Sample Email"},
    %{input: "prismatic.ai", type: "domain", label: "Sample Domain"},
    %{input: "12345678", type: "ico", label: "Sample ICO"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    # Generate unique session ID for analytics tracking
    session_id = "gp_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"

    # Track page view
    if connected?(socket) do
      GoldenPathAnalytics.track_page_view(session_id, "/investigate", %{})
      GoldenPathAnalytics.track_session_activity(session_id, %{source: "direct"})
    end

    socket =
      socket
      |> assign(
        UnifiedTable.unified_seo(
          page_title: "Free Investigation — Email, Domain, ICO Lookup",
          description:
            "Free OSINT investigation tool: email, domain, IČO lookup. AI-powered research with PDF report. No signup required.",
          image: "/images/og/investigate.png",
          type: "website",
          current_url: PrismaticWeb.Endpoint.url() <> "/investigate"
        )
      )
      |> assign(:current_page, :investigate)
      |> assign(:session_id, session_id)
      |> assign(:investigation_start_time, nil)
      |> assign(:investigation_input, "")
      |> assign(:investigation_type, "")
      |> assign(:processing, false)
      |> assign(:progress, 0)
      |> assign(:progress_stage, "")
      |> assign(:current_agent, nil)
      |> assign(:agents_completed, 0)
      |> assign(:total_agents, 5)
      |> assign(:result, nil)
      |> assign(:show_result, false)
      |> assign(:error, nil)
      |> assign(:case_id, nil)
      |> assign(:run_id, nil)
      |> assign(:ir_results, [])
      |> assign(:input_valid, false)
      |> assign(:detected_type, nil)
      |> assign(:sample_investigations, @sample_investigations)

    {:ok, socket}
  end

  @impl true
  def handle_event("validate_input", %{"value" => value}, socket) do
    {valid, detected_type} = detect_and_validate_input(value)

    socket =
      socket
      |> assign(:investigation_input, value)
      |> assign(:input_valid, valid)
      |> assign(:detected_type, detected_type)

    {:noreply, socket}
  end

  @impl true
  def handle_event("select_type", %{"type" => type}, socket) do
    {:noreply, assign(socket, :investigation_type, type)}
  end

  @impl true
  def handle_event("use_sample", %{"input" => input, "type" => type}, socket) do
    {valid, _detected_type} = detect_and_validate_input(input)

    socket =
      socket
      |> assign(:investigation_input, input)
      |> assign(:investigation_type, type)
      |> assign(:input_valid, valid)
      |> assign(:detected_type, type)

    {:noreply, socket}
  end

  @impl true
  def handle_event("start_investigation", %{"input" => input, "type" => type}, socket) do
    session_id = socket.assigns.session_id
    investigation_type = String.to_existing_atom(type)

    # Validate input
    case validate_input(input, type) do
      {:ok, _} ->
        # Track investigation started
        GoldenPathAnalytics.track_investigation_started(session_id, investigation_type, input, %{
          case_id: nil
        })

        # Create real Investigation Case
        case create_investigation_case(input, type) do
          {:ok, case_record, run} ->
            # Subscribe to real-time PubSub updates for this run
            PubSub.subscribe(Prismatic.PubSub, "investigations:run:#{run.id}")
            PubSub.subscribe(Prismatic.PubSub, "osint_collection:#{run.id}")
            PubSub.subscribe(Prismatic.PubSub, "report_synthesis:#{run.id}")

            socket =
              socket
              |> assign(:investigation_input, input)
              |> assign(:investigation_type, type)
              |> assign(:investigation_start_time, System.monotonic_time(:millisecond))
              |> assign(:processing, true)
              |> assign(:progress, 5)
              |> assign(:progress_stage, "Initializing intelligence pipeline...")
              |> assign(:current_agent, "System")
              |> assign(:agents_completed, 0)
              |> assign(:case_id, case_record.id)
              |> assign(:run_id, run.id)
              |> assign(:error, nil)

            {:noreply, socket}

          {:error, reason} ->
            # Track investigation failed at creation
            GoldenPathAnalytics.track_investigation_failed(
              session_id,
              investigation_type,
              "case_creation_failed",
              %{reason: inspect(reason)}
            )

            {:noreply, assign(socket, :error, format_error_message(reason))}
        end

      {:error, message} ->
        {:noreply, assign(socket, :error, message)}
    end
  end

  @impl true
  def handle_event("export_pdf", _params, socket) do
    # PDF export is now handled via form submission to controller
    # This event handler is kept for backwards compatibility
    case socket.assigns.result do
      nil ->
        {:noreply, put_flash(socket, :error, "No investigation results to export")}

      _result ->
        # Redirect to the PDF export endpoint with result data
        # The actual PDF generation happens in GoldenPathExportController
        {:noreply, put_flash(socket, :info, "Use the Export PDF button to download the report")}
    end
  end

  @impl true
  def handle_event("new_investigation", _params, socket) do
    # Reset form for new investigation
    socket =
      socket
      |> assign(:investigation_input, "")
      |> assign(:investigation_type, "")
      |> assign(:processing, false)
      |> assign(:progress, 0)
      |> assign(:progress_stage, "")
      |> assign(:current_agent, nil)
      |> assign(:agents_completed, 0)
      |> assign(:result, nil)
      |> assign(:show_result, false)
      |> assign(:error, nil)
      |> assign(:ir_results, [])
      |> assign(:input_valid, false)
      |> assign(:detected_type, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_event("dismiss_error", _params, socket) do
    {:noreply, assign(socket, :error, nil)}
  end

  # Real PubSub message handlers

  @impl true
  def handle_info({:osint_collection, %{event: :collection_started, agents: agents}}, socket) do
    total_agents = length(agents)

    socket =
      socket
      |> assign(:progress, 15)
      |> assign(:progress_stage, "Deploying #{total_agents} intelligence agents...")
      |> assign(:total_agents, total_agents)
      |> assign(:current_agent, "Coordinator")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:osint_collection, %{event: :agent_started, agent_id: agent_id}}, socket) do
    agent_name = format_agent_name(agent_id)

    socket =
      socket
      |> assign(:progress_stage, "#{agent_name} analyzing target...")
      |> assign(:current_agent, agent_name)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:osint_collection, %{event: :agent_completed, agent_id: agent_id, result: result}}, socket) do
    # Add this IR result to our list
    ir_results = [result | socket.assigns.ir_results]
    agents_completed = socket.assigns.agents_completed + 1
    total_agents = socket.assigns.total_agents
    progress = min(20 + div(agents_completed * 60, max(total_agents, 1)), 80)
    agent_name = format_agent_name(agent_id)

    socket =
      socket
      |> assign(:ir_results, ir_results)
      |> assign(:progress, progress)
      |> assign(:agents_completed, agents_completed)
      |> assign(:progress_stage, "#{agent_name} completed (#{agents_completed}/#{total_agents})")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:osint_collection, %{event: :collection_completed, results_count: count}}, socket) do
    socket =
      socket
      |> assign(:progress, 85)
      |> assign(:progress_stage, "Intelligence gathering complete - synthesizing #{count} data points...")
      |> assign(:current_agent, "Report Generator")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:synthesis_complete, %{_run_id: _run_id, report_id: report_id}}, socket) do
    # Investigation complete - load the real report
    session_id = socket.assigns.session_id
    investigation_type = String.to_existing_atom(socket.assigns.investigation_type)

    try do
      report = Investigations.get_report!(report_id)
      result = format_report_for_display(report, socket.assigns.ir_results)

      # Calculate duration
      duration_ms =
        case socket.assigns.investigation_start_time do
          nil -> 0
          start_time -> System.monotonic_time(:millisecond) - start_time
        end

      # Track investigation completed
      GoldenPathAnalytics.track_investigation_completed(
        session_id,
        investigation_type,
        duration_ms,
        %{
          case_id: socket.assigns.case_id,
          run_id: socket.assigns.run_id,
          report_id: report_id,
          agents_used: socket.assigns.total_agents
        }
      )

      socket =
        socket
        |> assign(:result, result)
        |> assign(:progress, 100)
        |> assign(:progress_stage, "Investigation complete!")
        |> assign(:processing, false)
        |> assign(:show_result, true)

      {:noreply, socket}
    rescue
      e ->
        # Track investigation failed
        GoldenPathAnalytics.track_investigation_failed(
          session_id,
          investigation_type,
          "report_load_failed",
          %{error: inspect(e)}
        )

        socket =
          socket
          |> assign(:error, "Failed to load report: #{inspect(e)}")
          |> assign(:processing, false)

        {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:synthesis_failed, %{_run_id: _run_id, reason: reason}}, socket) do
    session_id = socket.assigns.session_id
    investigation_type = String.to_existing_atom(socket.assigns.investigation_type)

    # Track investigation failed
    GoldenPathAnalytics.track_investigation_failed(
      session_id,
      investigation_type,
      "synthesis_failed",
      %{
        reason: reason,
        case_id: socket.assigns.case_id,
        run_id: socket.assigns.run_id
      }
    )

    socket =
      socket
      |> assign(:error, "Investigation failed: #{reason}")
      |> assign(:processing, false)

    {:noreply, socket}
  end

  # Catch-all for other PubSub messages
  @impl true
  def handle_info(msg, socket) do
    # Log unhandled messages for debugging
    require Logger

    Logger.debug("Unhandled PubSub message in Golden Path Investigation: #{inspect(msg)}")
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-slate-50 via-indigo-50 to-purple-50 from-gray-950 via-indigo-950 to-purple-950">
      <.inner_container variant={:marketing_full}>
        <!-- Decorative Background Elements -->
        <div class="absolute inset-0 overflow-hidden pointer-events-none">
          <div class="absolute -top-40 -right-40 w-80 h-80 bg-gradient-to-br from-indigo-400/20 to-purple-400/20 rounded-full blur-3xl">
          </div>
          <div class="absolute -bottom-40 -left-40 w-80 h-80 bg-gradient-to-tr from-blue-400/20 to-indigo-400/20 rounded-full blur-3xl">
          </div>
        </div>

        <div class="relative max-w-5xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
          <!-- Premium Header with Branding -->
          <div class="text-center mb-12 animate-fade-in-up">
            <div class="inline-flex items-center justify-center w-16 h-16 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-2xl shadow-lg shadow-indigo-500/30 mb-6">
              <svg class="w-8 h-8 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
            </div>
            <h1 class="text-4xl sm:text-5xl font-bold text-white mb-4">
              Intelligence
              <span class="bg-gradient-to-r from-indigo-600 to-purple-600 bg-clip-text text-transparent">
                Investigation
              </span>
            </h1>
            <p class="text-xl text-gray-300 max-w-2xl mx-auto">
              Enterprise-grade OSINT analysis powered by multi-source intelligence
            </p>
          </div>
          
    <!-- Trust Badges -->
          <div class="flex flex-wrap justify-center gap-4 mb-10">
            <div class="inline-flex items-center px-4 py-2 bg-white/80 bg-white/5/80 backdrop-blur-sm rounded-full shadow-sm border border-white/5">
              <svg class="w-5 h-5 text-green-500 mr-2" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M2.166 4.999A11.954 11.954 0 0010 1.944 11.954 11.954 0 0017.834 5c.11.65.166 1.32.166 2.001 0 5.225-3.34 9.67-8 11.317C5.34 16.67 2 12.225 2 7c0-.682.057-1.35.166-2.001zm11.541 3.708a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-sm font-medium text-gray-300">Secure & Encrypted</span>
            </div>
            <div class="inline-flex items-center px-4 py-2 bg-white/80 bg-white/5/80 backdrop-blur-sm rounded-full shadow-sm border border-white/5">
              <svg class="w-5 h-5 text-blue-500 mr-2" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M6.267 3.455a3.066 3.066 0 001.745-.723 3.066 3.066 0 013.976 0 3.066 3.066 0 001.745.723 3.066 3.066 0 012.812 2.812c.051.643.304 1.254.723 1.745a3.066 3.066 0 010 3.976 3.066 3.066 0 00-.723 1.745 3.066 3.066 0 01-2.812 2.812 3.066 3.066 0 00-1.745.723 3.066 3.066 0 01-3.976 0 3.066 3.066 0 00-1.745-.723 3.066 3.066 0 01-2.812-2.812 3.066 3.066 0 00-.723-1.745 3.066 3.066 0 010-3.976 3.066 3.066 0 00.723-1.745 3.066 3.066 0 012.812-2.812zm7.44 5.252a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-sm font-medium text-gray-300">GDPR Compliant</span>
            </div>
            <div class="inline-flex items-center px-4 py-2 bg-white/80 bg-white/5/80 backdrop-blur-sm rounded-full shadow-sm border border-white/5">
              <svg class="w-5 h-5 text-purple-500 mr-2" fill="currentColor" viewBox="0 0 20 20">
                <path d="M9 4.804A7.968 7.968 0 005.5 4c-1.255 0-2.443.29-3.5.804v10A7.969 7.969 0 015.5 14c1.669 0 3.218.51 4.5 1.385A7.962 7.962 0 0114.5 14c1.255 0 2.443.29 3.5.804v-10A7.968 7.968 0 0014.5 4c-1.255 0-2.443.29-3.5.804V12a1 1 0 11-2 0V4.804z" />
              </svg>
              <span class="text-sm font-medium text-gray-300">Multi-Source Intelligence</span>
            </div>
          </div>
          
    <!-- Error Banner with Dismiss -->
          <%= if @error do %>
            <div class="mb-8 animate-fade-in-up">
              <div class="bg-red-50 bg-red-500/30 border border-red-500/20 rounded-xl p-4">
                <div class="flex items-start">
                  <div class="flex-shrink-0">
                    <svg class="h-5 w-5 text-red-500" viewBox="0 0 20 20" fill="currentColor">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  </div>
                  <div class="ml-3 flex-1">
                    <p class="text-sm font-medium text-red-800 text-red-300">{@error}</p>
                  </div>
                  <button
                    phx-click="dismiss_error"
                    class="ml-3 text-red-500 hover:text-red-700 hover:text-red-300 transition-colors"
                  >
                    <svg class="h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  </button>
                </div>
              </div>
            </div>
          <% end %>

          <%= if not @processing && not @show_result do %>
            <!-- Premium Investigation Form -->
            <div class="bg-white/5 rounded-2xl shadow-xl border border-white/5 overflow-hidden animate-fade-in-up">
              <!-- Form Header -->
              <div class="bg-gradient-to-r from-indigo-600 to-purple-600 px-8 py-6">
                <h2 class="text-2xl font-bold text-white">Start New Investigation</h2>
                <p class="text-indigo-100 mt-1">Enter a target to begin comprehensive intelligence analysis</p>
              </div>

              <form phx-submit="start_investigation" class="p-8 space-y-8">
                <!-- Smart Input with Auto-Detection -->
                <div class="space-y-2">
                  <label for="input" class="block text-sm font-semibold text-gray-300">
                    Investigation Target
                  </label>
                  <div class="relative">
                    <input
                      type="text"
                      id="input"
                      name="input"
                      value={@investigation_input}
                      phx-keyup="validate_input"
                      phx-debounce="300"
                      placeholder="Enter email, domain, or company ID (ICO)..."
                      class={"w-full px-5 py-4 text-lg border-2 rounded-xl transition-all duration-200 bg-white/5 text-white placeholder-gray-500 focus:outline-none focus:ring-0 " <>
                      cond do
                        @input_valid -> "border-green-500 focus:border-green-600 bg-green-50 bg-green-500/20"
                        @investigation_input != "" and not @input_valid -> "border-amber-500 focus:border-amber-600 bg-amber-50 bg-amber-500/20"
                        true -> "border-white/10 focus:border-indigo-500"
                      end}
                      required
                    />
                    <!-- Validation Indicator -->
                    <div class="absolute right-4 top-1/2 -translate-y-1/2">
                      <%= cond do %>
                        <% @input_valid -> %>
                          <div class="flex items-center text-green-400">
                            <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                clip-rule="evenodd"
                              />
                            </svg>
                            <span class="ml-2 text-sm font-medium">{type_label(@detected_type)}</span>
                          </div>
                        <% @investigation_input != "" and not @input_valid -> %>
                          <div class="flex items-center text-amber-600 text-amber-400">
                            <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                                clip-rule="evenodd"
                              />
                            </svg>
                            <span class="ml-2 text-sm font-medium">Invalid format</span>
                          </div>
                        <% true -> %>
                          <span></span>
                      <% end %>
                    </div>
                  </div>
                  <p class="text-sm text-gray-400">
                    Auto-detects: email addresses, domains, and 8-digit company IDs
                  </p>
                </div>
                
    <!-- Visual Type Selection Cards -->
                <div class="space-y-3">
                  <label class="block text-sm font-semibold text-gray-300">
                    Target Type
                    <%= if @detected_type do %>
                      <span class="ml-2 text-indigo-400 font-normal">
                        (auto-detected: {type_label(@detected_type)})
                      </span>
                    <% end %>
                  </label>
                  <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
                    <%= for {type, icon_path, label} <- type_cards() do %>
                      <button
                        type="button"
                        phx-click="select_type"
                        phx-value-type={type}
                        class={"relative flex flex-col items-center p-6 rounded-xl border-2 transition-all duration-200 " <>
                        if (@investigation_type == type) or (@investigation_type == "" and @detected_type == type) do
                          "border-indigo-500 bg-indigo-50 bg-indigo-500/30 shadow-lg shadow-indigo-500/20"
                        else
                          "border-white/5 hover:border-indigo-300 hover:border-indigo-700 hover:bg-white/5/50"
                        end}
                      >
                        <div class={"w-12 h-12 rounded-full flex items-center justify-center mb-3 " <>
                        if (@investigation_type == type) or (@investigation_type == "" and @detected_type == type) do
                          "bg-indigo-600 text-white"
                        else
                          "bg-white/5 text-gray-400"
                        end}>
                          <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d={icon_path} />
                          </svg>
                        </div>
                        <span class={"font-medium " <>
                        if (@investigation_type == type) or (@investigation_type == "" and @detected_type == type) do
                          "text-indigo-300"
                        else
                          "text-gray-300"
                        end}>
                          {label}
                        </span>
                        <%= if (@investigation_type == type) or (@investigation_type == "" && @detected_type == type) do %>
                          <div class="absolute top-2 right-2">
                            <svg class="w-5 h-5 text-indigo-400" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                clip-rule="evenodd"
                              />
                            </svg>
                          </div>
                        <% end %>
                      </button>
                    <% end %>
                  </div>
                  <!-- Hidden select for form submission -->
                  <input
                    type="hidden"
                    name="type"
                    value={if @investigation_type != "", do: @investigation_type, else: @detected_type || ""}
                  />
                </div>
                
    <!-- Sample Investigations for Demo -->
                <div class="border-t border-white/5 pt-6">
                  <p class="text-sm font-medium text-gray-400 mb-3">Quick Demo Targets:</p>
                  <div class="flex flex-wrap gap-2">
                    <%= for sample <- @sample_investigations do %>
                      <button
                        type="button"
                        phx-click="use_sample"
                        phx-value-input={sample.input}
                        phx-value-type={sample.type}
                        class="inline-flex items-center px-3 py-1.5 bg-white/5 hover:bg-indigo-100 hover:bg-indigo-900/30 text-gray-300 hover:text-indigo-700 hover:text-indigo-300 rounded-lg text-sm font-medium transition-colors"
                      >
                        <svg class="w-4 h-4 mr-1.5 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M13 10V3L4 14h7v7l9-11h-7z"
                          />
                        </svg>
                        {sample.label}
                      </button>
                    <% end %>
                  </div>
                </div>
                
    <!-- Submit Button -->
                <button
                  type="submit"
                  disabled={not can_submit?(assigns)}
                  class={"w-full py-4 px-6 rounded-xl font-semibold text-lg transition-all duration-200 flex items-center justify-center " <>
                  if can_submit?(assigns) do
                    "bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-700 hover:to-purple-700 text-white shadow-lg shadow-indigo-500/30 hover:shadow-xl hover:shadow-indigo-500/40 transform hover:-translate-y-0.5"
                  else
                    "bg-white/10 text-gray-400 cursor-not-allowed"
                  end}
                >
                  <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                    />
                  </svg>
                  Start Intelligence Investigation
                </button>
              </form>
            </div>
          <% end %>

          <%= if @processing do %>
            <!-- Premium Progress Section -->
            <div class="bg-white/5 rounded-2xl shadow-xl border border-white/5 overflow-hidden animate-fade-in-up">
              <!-- Progress Header -->
              <div class="bg-gradient-to-r from-indigo-600 to-purple-600 px-8 py-6">
                <div class="flex items-center justify-between">
                  <div>
                    <h2 class="text-2xl font-bold text-white">Investigation in Progress</h2>
                    <p class="text-indigo-100 mt-1">Target: {truncate_input(@investigation_input, 40)}</p>
                  </div>
                  <div class="text-right">
                    <span class="text-4xl font-bold text-white">{@progress}%</span>
                  </div>
                </div>
              </div>

              <div class="p-8">
                <!-- Premium Progress Bar -->
                <div class="mb-8">
                  <div class="h-4 bg-white/10 rounded-full overflow-hidden">
                    <div
                      class="h-full bg-gradient-to-r from-indigo-500 via-purple-500 to-indigo-600 rounded-full transition-all duration-700 ease-out relative"
                      style={"width: #{@progress}%"}
                    >
                      <div class="absolute inset-0 bg-gradient-to-r from-transparent via-white/30 to-transparent animate-shimmer">
                      </div>
                    </div>
                  </div>
                </div>
                
    <!-- Agent Activity Display -->
                <div class="bg-white/5/50 rounded-xl p-6 mb-6">
                  <div class="flex items-center mb-4">
                    <div class="w-3 h-3 bg-green-500 rounded-full animate-pulse mr-3"></div>
                    <span class="text-sm font-medium text-gray-300">Active Agent</span>
                  </div>
                  <div class="flex items-center">
                    <div class="w-12 h-12 bg-gradient-to-br from-indigo-500 to-purple-500 rounded-xl flex items-center justify-center mr-4">
                      <svg class="w-6 h-6 text-white animate-pulse" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M9.663 17h4.673M12 3v1m6.364 1.636l-.707.707M21 12h-1M4 12H3m3.343-5.657l-.707-.707m2.828 9.9a5 5 0 117.072 0l-.548.547A3.374 3.374 0 0014 18.469V19a2 2 0 11-4 0v-.531c0-.895-.356-1.754-.988-2.386l-.548-.547z"
                        />
                      </svg>
                    </div>
                    <div>
                      <p class="text-lg font-semibold text-white">{@current_agent || "Initializing..."}</p>
                      <p class="text-sm text-gray-400">{@progress_stage}</p>
                    </div>
                  </div>
                </div>
                
    <!-- Agent Progress Grid -->
                <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5 gap-3">
                  <%= for i <- 1..@total_agents do %>
                    <div class={"flex flex-col items-center p-3 rounded-lg transition-all duration-300 " <>
                    cond do
                      i <= @agents_completed -> "bg-green-500/30"
                      i == @agents_completed + 1 -> "bg-indigo-500/30 animate-pulse"
                      true -> "bg-white/5"
                    end}>
                      <div class={"w-8 h-8 rounded-full flex items-center justify-center text-sm font-bold " <>
                      cond do
                        i <= @agents_completed -> "bg-green-500 text-white"
                        i == @agents_completed + 1 -> "bg-indigo-500 text-white"
                        true -> "bg-white/10 text-gray-400"
                      end}>
                        <%= if i <= @agents_completed do %>
                          <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
                            <path
                              fill-rule="evenodd"
                              d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                              clip-rule="evenodd"
                            />
                          </svg>
                        <% else %>
                          {i}
                        <% end %>
                      </div>
                      <span class="text-xs mt-1 text-gray-400">Agent {i}</span>
                    </div>
                  <% end %>
                </div>
                
    <!-- Processing Animation -->
                <div class="flex items-center justify-center mt-8">
                  <div class="flex items-center space-x-2 text-indigo-400">
                    <svg class="animate-spin h-5 w-5" fill="none" viewBox="0 0 24 24">
                      <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                      <path
                        class="opacity-75"
                        fill="currentColor"
                        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                      >
                      </path>
                    </svg>
                    <span class="text-sm font-medium">Analyzing intelligence data...</span>
                  </div>
                </div>
              </div>
            </div>
          <% end %>

          <%= if @show_result do %>
            <!-- Premium Results Section -->
            <div class="space-y-6 animate-fade-in-up">
              <!-- Success Banner -->
              <div class="bg-gradient-to-r from-green-500 to-emerald-500 rounded-2xl p-6 text-white shadow-lg shadow-green-500/30">
                <div class="flex items-center">
                  <div class="w-12 h-12 bg-white/20 rounded-xl flex items-center justify-center mr-4">
                    <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  </div>
                  <div>
                    <h3 class="text-xl font-bold">Investigation Complete</h3>
                    <p class="text-green-100">Intelligence report generated successfully</p>
                  </div>
                </div>
              </div>
              
    <!-- Report Card -->
              <div class="bg-white/5 rounded-2xl shadow-xl border border-white/5 overflow-hidden">
                <!-- Report Header -->
                <div class="bg-gradient-to-r from-indigo-600 to-purple-600 px-8 py-6">
                  <div class="flex items-center justify-between">
                    <div>
                      <h2 class="text-2xl font-bold text-white">Intelligence Report</h2>
                      <p class="text-indigo-100 mt-1">Target: {@result.target}</p>
                    </div>
                    <div class="flex items-center gap-3">
                      <!-- PDF Export Form -->
                      <.form
                        :let={_f}
                        for={%{}}
                        action="/investigate/export/pdf"
                        method="post"
                        target="_blank"
                        class="inline"
                      >
                        <input type="hidden" name="result" value={Jason.encode!(@result)} />
                        <button
                          type="submit"
                          class="inline-flex items-center px-4 py-2 bg-white/20 hover:bg-white/30 text-white font-medium rounded-xl backdrop-blur-sm transition-colors"
                        >
                          <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                            />
                          </svg>
                          Export PDF
                        </button>
                      </.form>
                      <button
                        phx-click="new_investigation"
                        class="inline-flex items-center px-4 py-2 bg-white text-indigo-600 font-medium rounded-xl hover:bg-indigo-50 transition-colors"
                      >
                        <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4v16m8-8H4" />
                        </svg>
                        New Investigation
                      </button>
                    </div>
                  </div>
                </div>

                <div class="p-8">
                  <!-- Summary Cards -->
                  <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 mb-8">
                    <div class="bg-white/5/50 rounded-xl p-4">
                      <p class="text-sm text-gray-400 mb-1">Target Type</p>
                      <p class="text-lg font-semibold text-white capitalize">{@result.type}</p>
                    </div>
                    <div class="bg-white/5/50 rounded-xl p-4">
                      <p class="text-sm text-gray-400 mb-1">Status</p>
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-500/10 text-green-300">
                        {String.capitalize(@result.status)}
                      </span>
                    </div>
                    <div class="bg-white/5/50 rounded-xl p-4">
                      <p class="text-sm text-gray-400 mb-1">Risk Level</p>
                      <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium " <> risk_level_classes(@result.risk_level)}>
                        <span class={"w-2 h-2 rounded-full mr-1.5 " <> risk_dot_class(@result.risk_level)}></span>
                        {String.capitalize(@result.risk_level)}
                      </span>
                    </div>
                  </div>
                  
    <!-- Key Findings -->
                  <div class="mb-8">
                    <h3 class="text-lg font-semibold text-white mb-4 flex items-center">
                      <svg class="w-5 h-5 mr-2 text-indigo-400" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                          clip-rule="evenodd"
                        />
                      </svg>
                      Key Findings
                    </h3>
                    <ul class="space-y-3">
                      <%= for finding <- @result.key_findings do %>
                        <li class="flex items-start bg-white/5 rounded-lg p-4">
                          <svg
                            class="h-5 w-5 text-green-500 mr-3 mt-0.5 flex-shrink-0"
                            fill="currentColor"
                            viewBox="0 0 20 20"
                          >
                            <path
                              fill-rule="evenodd"
                              d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                              clip-rule="evenodd"
                            />
                          </svg>
                          <span class="text-gray-300">{finding}</span>
                        </li>
                      <% end %>
                    </ul>
                  </div>
                  
    <!-- Data Sources -->
                  <div class="mb-8">
                    <h3 class="text-lg font-semibold text-white mb-4 flex items-center">
                      <svg class="w-5 h-5 mr-2 text-indigo-400" fill="currentColor" viewBox="0 0 20 20">
                        <path d="M3 12v3c0 1.657 3.134 3 7 3s7-1.343 7-3v-3c0 1.657-3.134 3-7 3s-7-1.343-7-3z" />
                        <path d="M3 7v3c0 1.657 3.134 3 7 3s7-1.343 7-3V7c0 1.657-3.134 3-7 3S3 8.657 3 7z" />
                        <path d="M17 5c0 1.657-3.134 3-7 3S3 6.657 3 5s3.134-3 7-3 7 1.343 7 3z" />
                      </svg>
                      Intelligence Sources
                    </h3>
                    <div class="grid grid-cols-2 lg:grid-cols-3 gap-4">
                      <%= for source <- @result.data_sources do %>
                        <div class="bg-gradient-to-br from-gray-50 to-gray-100 from-gray-700/50 to-gray-700/30 rounded-xl p-4 border border-white/5">
                          <div class="flex items-center mb-2">
                            <div class="w-8 h-8 bg-indigo-500/50 rounded-lg flex items-center justify-center mr-3">
                              <svg
                                class="w-4 h-4 text-indigo-400"
                                fill="currentColor"
                                viewBox="0 0 20 20"
                              >
                                <path
                                  fill-rule="evenodd"
                                  d="M3 5a2 2 0 012-2h10a2 2 0 012 2v8a2 2 0 01-2 2h-2.22l.123.489.804.804A1 1 0 0113 18H7a1 1 0 01-.707-1.707l.804-.804L7.22 15H5a2 2 0 01-2-2V5zm5.771 7H5V5h10v7H8.771z"
                                  clip-rule="evenodd"
                                />
                              </svg>
                            </div>
                            <p class="text-sm font-semibold text-white">{source.name}</p>
                          </div>
                          <p class="text-xs text-gray-400">{source.records} records collected</p>
                        </div>
                      <% end %>
                    </div>
                  </div>
                  
    <!-- Sources & Citations -->
                  <div :if={@result.citations != []} class="mb-8">
                    <h3 class="text-lg font-semibold text-white mb-4 flex items-center">
                      <svg class="w-5 h-5 mr-2 text-indigo-400" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M6 2a2 2 0 00-2 2v12a2 2 0 002 2h8a2 2 0 002-2V7.414A2 2 0 0015.414 6L12 2.586A2 2 0 0010.586 2H6zm2 10a1 1 0 100 2h4a1 1 0 100-2H8zm0-4a1 1 0 100 2h4a1 1 0 100-2H8z"
                          clip-rule="evenodd"
                        />
                      </svg>
                      Sources &amp; Citations
                      <span
                        :if={@result.manifest_status == :verified}
                        class="ml-2 inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-green-500/20 text-green-300"
                      >
                        Custody chain verified
                      </span>
                      <span
                        :if={@result.manifest_status == :invalid}
                        class="ml-2 inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-red-500/20 text-red-300"
                      >
                        Manifest verification failed
                      </span>
                    </h3>
                    <ul class="space-y-2">
                      <%= for citation <- @result.citations do %>
                        <li class="flex items-start justify-between bg-white/5 rounded-lg p-4 gap-4">
                          <span class="text-gray-300 text-sm">{citation.text}</span>
                          <.link
                            :if={citation.artifact_hash}
                            navigate={~p"/investigate/artifact/#{citation.artifact_hash}"}
                            class="shrink-0 text-xs font-medium text-indigo-400 hover:text-indigo-300 whitespace-nowrap"
                          >
                            View source →
                          </.link>
                        </li>
                      <% end %>
                    </ul>
                  </div>
                  
    <!-- Report Footer -->
                  <div class="border-t border-white/5 pt-6">
                    <div class="flex flex-col sm:flex-row items-center justify-between text-sm text-gray-400 gap-2">
                      <p class="flex items-center">
                        <svg class="w-4 h-4 mr-1.5" fill="currentColor" viewBox="0 0 20 20">
                          <path
                            fill-rule="evenodd"
                            d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"
                            clip-rule="evenodd"
                          />
                        </svg>
                        Generated: {DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M UTC")}
                      </p>
                      <p class="flex items-center">
                        <svg class="w-4 h-4 mr-1.5" fill="currentColor" viewBox="0 0 20 20">
                          <path
                            fill-rule="evenodd"
                            d="M4 4a2 2 0 012-2h4.586A2 2 0 0112 2.586L15.414 6A2 2 0 0116 7.414V16a2 2 0 01-2 2H6a2 2 0 01-2-2V4z"
                            clip-rule="evenodd"
                          />
                        </svg>
                        Report ID: #{generate_report_id()}
                      </p>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </.inner_container>
    </div>
    """
  end

  # ============================================================================
  # Private Functions - UI Helpers
  # ============================================================================

  defp type_label("email"), do: "Email"
  defp type_label("domain"), do: "Domain"
  defp type_label("ico"), do: "Company ID"
  defp type_label(_), do: ""

  defp type_cards do
    [
      {"email", "M3 8l7.89 5.26a2 2 0 002.22 0L21 8M5 19h14a2 2 0 002-2V7a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z",
       "Email"},
      {"domain",
       "M21 12a9 9 0 01-9 9m9-9a9 9 0 00-9-9m9 9H3m9 9a9 9 0 01-9-9m9 9c1.657 0 3-4.03 3-9s-1.343-9-3-9m0 18c-1.657 0-3-4.03-3-9s1.343-9 3-9m-9 9a9 9 0 019-9",
       "Domain"},
      {"ico",
       "M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4",
       "Company ID"}
    ]
  end

  defp truncate_input(input, max_length) when is_binary(input) do
    if String.length(input) > max_length do
      String.slice(input, 0, max_length) <> "..."
    else
      input
    end
  end

  defp truncate_input(_, _), do: ""

  defp can_submit?(assigns) do
    (assigns.input_valid or assigns.investigation_input != "") and
      (assigns.investigation_type != "" or assigns.detected_type != nil)
  end

  defp risk_level_classes("low"), do: "bg-green-500/50 text-green-300"
  defp risk_level_classes("medium"), do: "bg-yellow-500/50 text-yellow-300"
  defp risk_level_classes("high"), do: "bg-orange-500/50 text-orange-300"
  defp risk_level_classes("critical"), do: "bg-red-500/50 text-red-300"
  defp risk_level_classes(_), do: "bg-gray-950/50 text-gray-300"

  defp risk_dot_class("low"), do: "bg-green-500"
  defp risk_dot_class("medium"), do: "bg-yellow-500"
  defp risk_dot_class("high"), do: "bg-orange-500"
  defp risk_dot_class("critical"), do: "bg-red-500"
  defp risk_dot_class(_), do: "bg-gray-500"

  defp generate_report_id do
    6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end

  # ============================================================================
  # Private Functions - Validation
  # ============================================================================

  defp validate_input("", _type), do: {:error, "Please enter a target for investigation"}
  defp validate_input(_input, ""), do: {:error, "Please select investigation type"}

  defp validate_input(input, "email") do
    if String.contains?(input, "@") do
      {:ok, input}
    else
      {:error, "Invalid email format"}
    end
  end

  defp validate_input(input, "domain") do
    if String.contains?(input, ".") and not String.contains?(input, "@") do
      {:ok, input}
    else
      {:error, "Invalid domain format"}
    end
  end

  defp validate_input(input, "ico") do
    if String.match?(input, ~r/^\d{8}$/) do
      {:ok, input}
    else
      {:error, "IČO must be 8 digits"}
    end
  end

  defp validate_input(_input, _type), do: {:error, "Unknown investigation type"}

  defp create_investigation_case(input, type) do
    # Map UI types to Investigation identifier types
    identifier_type =
      case type do
        "email" -> :email
        "domain" -> :domain
        "ico" -> :ico
        _ -> :unknown
      end

    # Create case using real Investigations API
    case_attrs = %{
      identifier: input,
      identifier_type: identifier_type,
      priority: :normal,
      tags: ["golden_path", "ui_investigation"]
    }

    with {:ok, case_record} <- Investigations.create_case(case_attrs),
         {:ok, run} <- Investigations.start_epistemic_run(case_record) do
      {:ok, case_record, run}
    end
  end

  defp format_report_for_display(report, ir_results) do
    # Format the real EpistemicReport for UI display
    %{
      target: extract_target_from_report(report),
      type: "comprehensive",
      status: "completed",
      risk_level: extract_risk_level(report),
      key_findings: extract_key_findings(report),
      data_sources: format_ir_results_as_sources(ir_results),
      citations: format_claims_for_display(report),
      manifest_status: manifest_status(report),
      full_report: report,
      generated_at: report.generated_at
    }
  end

  # ADR-028: surface each custody-linked claim with a drill-down link to its
  # raw provenance artifact, so a dossier reader can verify every citation
  # against the actual source response rather than trusting narrative text.
  # Not `defp`: exposed so a deterministic test can call the citation
  # rendering logic directly, instead of only through the :live_network-
  # gated Playwright test (per AI review gate finding, P1/tests — this was
  # the primary Golden Path UI surface this commit ships, with zero
  # default-CI coverage). `@doc false` since it's still an internal
  # implementation detail, not part of this LiveView's public callback API.
  @doc false
  def format_claims_for_display(%{claims: claims}) when is_list(claims) do
    Enum.map(claims, fn claim ->
      %{
        text: Map.get(claim, "text") || Map.get(claim, :text) || "Unlabeled claim",
        artifact_hash: Map.get(claim, "artifact_hash") || Map.get(claim, :artifact_hash)
      }
    end)
  end

  def format_claims_for_display(_report), do: []

  # Best-effort: verifies the signed custody manifest for this report, if
  # one was created. Returns nil (not rendered) when the identifier type's
  # agents don't yet emit custody-linked claims (grandfathered).
  #
  # Not `defp`: same reasoning as format_claims_for_display/1 above.
  @doc false
  def manifest_status(%{id: report_id}) do
    case ProvenanceManifests.get_by_report_id(report_id) do
      nil ->
        nil

      manifest ->
        case ProvenanceManifests.verify(manifest) do
          {:ok, :valid} -> :verified
          {:error, _reason} -> :invalid
        end
    end
  end

  def manifest_status(_report), do: nil

  defp extract_target_from_report(report) do
    # Extract target identifier from the report's summary or case data
    case report.summary do
      summary when is_binary(summary) ->
        # Try to extract identifier from summary text
        extract_identifier_from_text(summary)

      _ ->
        "Unknown target"
    end
  end

  defp extract_identifier_from_text(text) do
    # Simple regex to find email, domain, or IČO in text
    cond do
      String.match?(text, ~r/[\w._%+-]+@[\w.-]+\.[A-Z]{2,}/i) ->
        ~r/([\w._%+-]+@[\w.-]+\.[A-Z]{2,})/i |> Regex.run(text, capture: :first) |> List.first()

      String.match?(text, ~r/\d{8}/) ->
        ~r/(\d{8})/ |> Regex.run(text, capture: :first) |> List.first()

      String.match?(text, ~r/[\w.-]+\.[A-Z]{2,}/i) ->
        ~r/([\w.-]+\.[A-Z]{2,})/i |> Regex.run(text, capture: :first) |> List.first()

      true ->
        "Unknown"
    end
  end

  defp extract_risk_level(report) do
    case report.risk_assessment do
      %{level: level} when level in [:low, :medium, :high, :critical] ->
        Atom.to_string(level)

      %{"level" => level} when is_binary(level) ->
        level

      _ ->
        "unknown"
    end
  end

  defp extract_key_findings(report) do
    findings = []

    # Extract from summary
    findings =
      if report.summary && String.length(report.summary) > 10 do
        [report.summary | findings]
      else
        findings
      end

    # Extract from evidence
    evidence_findings =
      case report.evidence do
        evidence when is_list(evidence) ->
          Enum.map(evidence, fn
            %{type: type, source: source} -> "#{String.capitalize(type)} evidence from #{source}"
            %{"type" => type, "source" => source} -> "#{String.capitalize(type)} evidence from #{source}"
            _ -> "Additional evidence found"
          end)

        _ ->
          []
      end

    # Extract from recommendations
    rec_findings =
      case report.recommendations do
        recs when is_list(recs) ->
          Enum.map(recs, fn
            %{action: action} -> "Recommendation: #{action}"
            %{"action" => action} -> "Recommendation: #{action}"
            _ -> "Additional recommendation available"
          end)

        _ ->
          []
      end

    (findings ++ evidence_findings ++ rec_findings)
    # Limit to 4 findings for UI
    |> Enum.take(4)
    |> case do
      [] -> ["Investigation completed", "Report generated successfully", "No significant issues found"]
      findings -> findings
    end
  end

  defp format_ir_results_as_sources(ir_results) when is_list(ir_results) do
    ir_results
    |> Enum.map(fn result ->
      agent_name =
        case result do
          %{agent_id: agent_id} -> format_agent_name(agent_id)
          _ -> "Unknown Agent"
        end

      record_count =
        case result do
          %{osint_data: data} when is_map(data) -> map_size(data)
          %{analysis: analysis} when is_map(analysis) -> map_size(analysis)
          _ -> 1
        end

      %{name: agent_name, records: record_count}
    end)
    # Limit to 6 sources for UI
    |> Enum.take(6)
    |> case do
      [] ->
        [
          %{name: "Investigation System", records: 1},
          %{name: "Public Sources", records: 0}
        ]

      sources ->
        sources
    end
  end

  defp format_ir_results_as_sources(_), do: []

  defp format_agent_name(agent_id) when is_binary(agent_id) do
    agent_id
    |> String.replace(~r/[-_]/, " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_agent_name(_), do: "Unknown Agent"

  # Missing helper functions for enhanced UI
  defp detect_and_validate_input(input) when is_binary(input) do
    input = String.trim(input)

    cond do
      input == "" ->
        {false, nil}

      String.contains?(input, "@") and String.contains?(input, ".") ->
        {validate_email_format(input), "email"}

      String.match?(input, ~r/^\d{8}$/) ->
        {true, "ico"}

      String.contains?(input, ".") and not String.contains?(input, "@") ->
        {validate_domain_format(input), "domain"}

      true ->
        {false, nil}
    end
  end

  defp detect_and_validate_input(_), do: {false, nil}

  defp validate_email_format(email) do
    String.match?(email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  defp validate_domain_format(domain) do
    String.match?(
      domain,
      ~r/^[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?)*$/
    )
  end

  defp format_error_message(reason) when is_binary(reason) do
    "Investigation failed: #{reason}"
  end

  defp format_error_message(reason) when is_atom(reason) do
    "Investigation failed: #{Atom.to_string(reason)}"
  end

  defp format_error_message(%{message: message}) do
    "Investigation failed: #{message}"
  end

  defp format_error_message(_) do
    "Investigation failed: Unknown error occurred"
  end
end
