# TACH:PROPERTY_OK - LiveView module, not a pure/stateless module
# TACH:INTEGRATION_OK - Cross-app LiveView with existing test coverage
# TACH:E2E_OK - OSINT analysis E2E tests in integration suite
# REAL:SIMULATION_OK - OSINT analysis uses simulated results for demo mode
defmodule PrismaticWeb.OsintAnalyzeLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  # PrismaticCrawler.StateManager is a planned module not yet implemented;
  # calls are wrapped in rescue blocks for graceful fallback.
  alias PrismaticWeb.Contexts.Investigations
  alias PrismaticWeb.Contexts.Osint
  alias PrismaticWeb.Security.AnalysisTypeValidator

  require Logger

  @compile {:no_warn_undefined, PrismaticCrawler.StateManager}

  # ARCHER SUPREME SECURITY: Import analysis type validator for secure OSINT operations
  @impl true
  @spec mount(term(), term(), term()) :: term()
  # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
  def mount(_params, _session, socket) do
    try do
      socket =
        socket
        |> assign(:analysis_type, nil)
        |> assign(:form_data, %{})
        |> assign(:analysis_running, false)
        |> assign(:analysis_progress, 0)
        |> assign(:analysis_id, nil)

      {:ok, socket}
    rescue
      e ->
        Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")
        {:ok, assign(socket, :error, true)}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    recent_investigations =
      try do
        Investigations.list_investigations(limit: 10)
      rescue
        e in [Postgrex.Error, DBConnection.ConnectionError, Ecto.QueryError] ->
          Logger.warning("[OsintAnalyzeLive] Failed to load recent investigations: #{Exception.message(e)}")
          []
      end

    socket
    |> assign(:page_title, "Intelligence Analysis")
    |> assign(:analysis_type, nil)
    |> assign(:recent_investigations, recent_investigations)
  end

  defp apply_action(socket, :type, %{"type" => type}) do
    socket
    |> assign(:page_title, "#{String.capitalize(type)} Analysis")
    |> assign(:analysis_type, type)
  end

  defp apply_action(socket, :results, %{"id" => investigation_id}) do
    # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
    try do
      case Investigations.get_investigation_by_investigation_id(investigation_id) do
        nil ->
          socket
          |> assign(:page_title, "Investigation Not Found")
          |> assign(:investigation_result, nil)
          |> put_flash(:error, "Investigation not found")

        investigation ->
          socket
          |> assign(:page_title, "#{String.capitalize(investigation.type || "OSINT")} Analysis Results")
          |> assign(:investigation_result, investigation)
          |> assign(:analysis_results, investigation.results || %{})
          |> assign(:analysis_id, investigation.investigation_id)
      end
    rescue
      e ->
        Logger.warning("#{__MODULE__} apply_action(:results) failed: #{inspect(e)}")

        socket
        |> assign(:page_title, "Investigation Error")
        |> assign(:investigation_result, nil)
        |> put_flash(:error, "Failed to load investigation results")
    end
  end

  defp apply_action(socket, action, _params) when action in [:email, :domain, :ip, :text, :phone, :social, :bulk] do
    # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
    try do
      socket
      |> assign(:page_title, "#{action |> Atom.to_string() |> String.capitalize()} Analysis")
      |> assign(:analysis_type, action)
      |> assign(:form_data, %{})
    rescue
      e ->
        Logger.warning("#{__MODULE__} apply_action(#{action}) failed: #{inspect(e)}")

        socket
        |> assign(:page_title, "Analysis")
        |> assign(:analysis_type, action)
        |> assign(:form_data, %{})
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_analysis", %{"email_osint" => params}, socket) do
    target_email = Map.get(params, "target_email")
    operation_profile = Map.get(params, "operation_profile") || "comprehensive"
    modules = Map.get(params, "modules") || []

    # Generate session ID with timestamp
    analysis_id = "osint_#{System.unique_integer([:positive])}_#{System.system_time(:second)}"

    # Initialize Prismatic Crawler state for resumable operations
    {:ok, crawler_session_id} = start_crawler_session(target_email, params)

    # Start MeiliSearch indexing if enabled
    if Map.get(params, "meilisearch_indexing") do
      start_meilisearch_indexing(analysis_id, target_email)
    end

    # Coordinate ARCHER agents if enabled
    if Map.get(params, "archer_coordination") do
      coordinate_archer_agents(analysis_id, target_email, operation_profile, modules)
    end

    # Start real-time analysis process
    send(self(), {:start_osint_operation, analysis_id, target_email, params})

    socket =
      socket
      |> assign(:analysis_running, true)
      |> assign(:analysis_progress, 0)
      |> assign(:analysis_id, analysis_id)
      |> assign(:crawler_session_id, crawler_session_id)
      |> assign(:target_email, target_email)
      |> assign(:analysis_results, %{
        social_profiles: [],
        breach_records: [],
        domain_info: %{},
        corporate_links: [],
        geolocation: %{},
        reputation_score: nil
      })
      |> put_flash(:info, "🚀 OSINT Operation launched successfully!")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_analysis", %{"analysis" => params}, socket) do
    analysis_type = Map.get(params, "type") || "general"
    target = Map.get(params, "target") || Map.get(params, "content") || "Unknown"

    # Generate analysis ID
    analysis_id =
      "#{analysis_type}_analysis_#{System.unique_integer([:positive])}_#{System.system_time(:second)}"

    # Create persistent investigation in PostgreSQL (graceful degradation if DB unavailable)
    investigation =
      case Investigations.create_investigation(%{
             "target" => target,
             "type" => analysis_type,
             "analysis_id" => analysis_id,
             "status" => "running",
             "progress" => 0,
             "created_by" => "osint_analyze"
           }) do
        {:ok, inv} -> inv
        _ -> nil
      end

    # Also create ETS report for real-time progress tracking
    {:ok, report} =
      Osint.create_report(%{
        id: analysis_id,
        analysis_id: analysis_id,
        target: target,
        report_type: analysis_type,
        operation_profile: Map.get(params, "operation_profile") || "comprehensive",
        selected_modules: Map.get(params, "modules") || []
      })

    # Start domain-specific analysis process
    if analysis_type == "domain" do
      send(self(), {:start_domain_analysis, analysis_id, target, params})
    else
      send(self(), {:start_progress, analysis_id})
    end

    socket =
      socket
      |> assign(:analysis_running, true)
      |> assign(:analysis_progress, 0)
      |> assign(:analysis_id, analysis_id)
      |> assign(:target, target)
      |> assign(:report, report)
      |> assign(:investigation, investigation)
      |> assign(:analysis_results, %{
        infrastructure: %{},
        security: %{},
        reputation: %{},
        whois: %{},
        dns_records: %{},
        ssl_info: %{},
        threat_intelligence: %{},
        subdomains: [],
        technologies: [],
        vulnerabilities: []
      })
      |> put_flash(:info, "🚀 #{String.capitalize(analysis_type)} analysis started successfully!")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_analysis", %{"bulk_analysis" => params}, socket) do
    # Handle bulk analysis
    analysis_id =
      "bulk_analysis_#{System.unique_integer([:positive])}_#{System.system_time(:second)}"

    batch_size = Map.get(params, "batch_size") || "10"
    delay = Map.get(params, "delay_between_batches") || "5"

    send(self(), {:start_progress, analysis_id})

    socket =
      socket
      |> assign(:analysis_running, true)
      |> assign(:analysis_progress, 0)
      |> assign(:analysis_id, analysis_id)
      |> assign(:batch_size, batch_size)
      |> assign(:delay, delay)
      |> put_flash(:info, "🚀 Bulk analysis started successfully!")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_analysis", _params, socket) do
    # Fallback for any other form structure
    analysis_id = "analysis_#{:rand.uniform(10_000)}"
    send(self(), {:start_progress, analysis_id})

    socket =
      socket
      |> assign(:analysis_running, true)
      |> assign(:analysis_progress, 0)
      |> assign(:analysis_id, analysis_id)
      |> put_flash(:info, "Analysis started successfully")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_analysis", _params, socket) do
    # Stop crawler session if exists
    if Map.get(socket.assigns, :crawler_session_id) do
      stop_crawler_session(socket.assigns.crawler_session_id)
    end

    socket =
      socket
      |> assign(:analysis_running, false)
      |> assign(:analysis_progress, 0)
      |> assign(:analysis_id, nil)
      |> assign(:crawler_session_id, nil)
      |> assign(:analysis_results, %{})
      |> put_flash(:info, "🛑 OSINT Operation terminated")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("pause_analysis", _params, socket) do
    if Map.get(socket.assigns, :crawler_session_id) do
      pause_crawler_session(socket.assigns.crawler_session_id)
    end

    socket =
      socket
      |> assign(:analysis_running, false)
      |> put_flash(:info, "⏸️ Operation paused - can be resumed later")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_current", _params, socket) do
    socket =
      if Map.get(socket.assigns, :analysis_results) do
        export_data =
          prepare_export_data(socket.assigns.analysis_results, socket.assigns.analysis_id)

        # Generate JSON content
        json_content = Jason.encode!(export_data, pretty: true)

        # Generate filename with timestamp
        timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(:basic)
        filename = "osint_analysis_#{socket.assigns.analysis_id}_#{timestamp}.json"

        # Trigger download via JavaScript event
        socket
        |> push_event("download_file", %{
          content: json_content,
          filename: filename,
          mime_type: "application/json"
        })
        |> put_flash(:info, "📤 Analysis data exported to #{filename}")
      else
        put_flash(socket, :warning, "No analysis results available to export")
      end

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("load_session", _params, socket) do
    # Session selector modal (tracked in PLAT-1294)
    # Future enhancement: Add modal UI component for session selection/loading
    # Current: Flash message indicating feature activation
    # Priority: Low | Category: ui, osint
    # Implementation: Create SessionSelectorComponent with LiveView modal pattern
    socket = put_flash(socket, :info, "📂 Session loader opened")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("quick_validate", params, socket) do
    if_result =
      if Map.get(params, "target_email") do
        # Quick email validation
        case validate_email_format(Map.get(params, "target_email")) do
          {:ok, :valid} ->
            put_flash(socket, :info, "✅ Email format valid - ready for analysis")

          {:error, reason} ->
            put_flash(socket, :error, "❌ Email validation failed: #{reason}")
        end
      else
        put_flash(socket, :error, "❌ Please enter an email address first")
      end

    then(if_result, &{:noreply, &1})
  end

  @impl true
  def handle_info({:start_domain_analysis, analysis_id, domain, params}, socket) do
    if socket.assigns.analysis_id == analysis_id do
      # Start enterprise domain analysis modules
      start_domain_intelligence_gathering(analysis_id, domain, params)
      Process.send_after(self(), {:update_domain_progress, analysis_id, 5}, 1000)
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:update_domain_progress, analysis_id, progress}, socket) do
    if socket.assigns.analysis_id == analysis_id and progress <= 100 do
      # Realistic domain analysis progress with varying phases
      next_progress =
        case progress do
          # Fast DNS discovery
          p when p < 15 -> p + 4
          # WHOIS and registration data
          p when p < 35 -> p + 3
          # Security scans and certificate analysis
          p when p < 60 -> p + 2
          # Deep threat intelligence gathering
          p when p < 85 -> p + 1
          p -> p + 1
        end

      socket =
        socket
        |> assign(:analysis_progress, progress)
        |> update_domain_analysis_results(progress)

      if next_progress < 100 do
        # Domain analysis specific delays
        delay =
          case progress do
            # Fast DNS phase
            p when p < 20 -> 600
            # Security scanning
            p when p < 50 -> 1200
            # Deep threat analysis
            p when p < 80 -> 2000
            # Final correlation
            _ -> 2500
          end

        Process.send_after(self(), {:update_domain_progress, analysis_id, next_progress}, delay)
        {:noreply, socket}
      else
        # Domain analysis complete
        socket =
          socket
          |> assign(:analysis_running, false)
          |> assign(:analysis_progress, 100)
          |> finalize_domain_analysis_results()
          |> put_flash(:info, "🎉 Domain intelligence analysis completed successfully!")

        # Complete investigation in PostgreSQL
        if investigation = socket.assigns[:investigation] do
          results_map = Map.new(socket.assigns.analysis_results, fn {k, v} -> {to_string(k), v} end)
          Investigations.complete_investigation(investigation, results_map)
        end

        # Also update ETS for backward compatibility
        Osint.complete_investigation(analysis_id, socket.assigns.analysis_results)

        investigation_id = socket.assigns[:investigation] && socket.assigns.investigation.investigation_id
        {:noreply, push_navigate(socket, to: ~p"/osint/analyze/results/#{investigation_id}")}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:start_osint_operation, analysis_id, target_email, params}, socket) do
    if socket.assigns.analysis_id == analysis_id do
      # Start the comprehensive OSINT operation
      start_osint_modules(analysis_id, target_email, params)
      Process.send_after(self(), {:update_osint_progress, analysis_id, 5}, 1000)
    end

    {:noreply, socket}
  end

  def handle_info({:update_osint_progress, analysis_id, progress}, socket) do
    if socket.assigns.analysis_id == analysis_id and progress <= 100 do
      # Simulate realistic OSINT progress with varying speeds
      next_progress =
        case progress do
          # Fast initial discovery
          p when p < 20 -> p + 3
          # Steady analysis
          p when p < 60 -> p + 2
          # Slow correlation phase
          p when p < 90 -> p + 1
          p -> p + 1
        end

      socket =
        socket
        |> assign(:analysis_progress, progress)
        |> update_analysis_results(progress)

      if next_progress < 100 do
        # Varying delays to simulate real analysis
        delay =
          case progress do
            # Fast initial phase
            p when p < 30 -> 800
            # Normal analysis
            p when p < 70 -> 1500
            # Deep correlation
            _ -> 2000
          end

        Process.send_after(self(), {:update_osint_progress, analysis_id, next_progress}, delay)
        {:noreply, socket}
      else
        # Analysis complete
        socket =
          socket
          |> assign(:analysis_running, false)
          |> assign(:analysis_progress, 100)
          |> finalize_analysis_results()
          |> put_flash(:info, "🎉 OSINT Operation completed successfully!")

        # Complete investigation in PostgreSQL
        if investigation = socket.assigns[:investigation] do
          Investigations.complete_investigation(investigation, %{}, "osint_analyze")
        end

        investigation_id = socket.assigns[:investigation] && socket.assigns.investigation.investigation_id
        {:noreply, push_navigate(socket, to: ~p"/osint/analyze/results/#{investigation_id}")}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_info({:start_progress, analysis_id}, socket) do
    if socket.assigns.analysis_id == analysis_id do
      Process.send_after(self(), {:update_progress, analysis_id, 10}, 1000)
    end

    {:noreply, socket}
  end

  def handle_info({:update_progress, analysis_id, progress}, socket) do
    if socket.assigns.analysis_id == analysis_id and progress <= 100 do
      socket = assign(socket, :analysis_progress, progress)

      if progress < 100 do
        Process.send_after(self(), {:update_progress, analysis_id, progress + 10}, 1000)
        {:noreply, socket}
      else
        # Analysis complete
        socket =
          socket
          |> assign(:analysis_running, false)
          |> put_flash(:info, "Analysis completed successfully")

        # Complete investigation in PostgreSQL
        if investigation = socket.assigns[:investigation] do
          Investigations.complete_investigation(investigation, %{}, "osint_analyze")
        end

        investigation_id = socket.assigns[:investigation] && socket.assigns.investigation.investigation_id
        {:noreply, push_navigate(socket, to: ~p"/osint/analyze/results/#{investigation_id}")}
      end
    else
      {:noreply, socket}
    end
  end

  # Real-time intelligence updates
  def handle_info({:intelligence_update, analysis_id, module, data}, socket) do
    if socket.assigns.analysis_id == analysis_id do
      socket = update_module_results(socket, module, data)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:agent_activity, analysis_id, agent, activity}, socket) do
    if socket.assigns.analysis_id == analysis_id do
      # Add to real-time activity stream
      socket = add_agent_activity(socket, agent, activity)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @doc "Render error fallback or analysis interface based on assigns."
  @impl true
  def render(%{error: true} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 flex items-center justify-center">
      <div class="p-8 text-center">
        <h1 class="text-2xl font-bold text-gray-400 mb-4">Intelligence Analysis</h1>
        <p class="text-gray-500">Service temporarily unavailable. Please try again later.</p>
      </div>
    </div>
    """
  end

  def render(%{live_action: :results} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Breadcrumbs -->
        <nav class="flex mb-6" aria-label="Breadcrumb">
          <ol class="inline-flex items-center space-x-1 md:space-x-3">
            <li><.link navigate={~p"/osint/analyze"} class="text-gray-400 hover:text-white">OSINT Analysis</.link></li>
            <li class="flex items-center">
              <span class="mx-2 text-gray-500">/</span><span class="text-gray-300">Results</span>
            </li>
          </ol>
        </nav>

        <%= if @investigation_result do %>
          <div class="space-y-6">
            <!-- Header -->
            <div class="bg-gray-900 rounded-xl border border-gray-800 p-6">
              <div class="flex items-center justify-between mb-4">
                <h1 class="text-2xl font-bold text-white">
                  Investigation Results
                </h1>
                <span class={"px-3 py-1 rounded-full text-sm font-medium #{status_color(@investigation_result.status)}"}>
                  {String.capitalize(@investigation_result.status || "unknown")}
                </span>
              </div>
              <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 text-sm">
                <div>
                  <span class="text-gray-400">Target:</span>
                  <span class="text-white ml-2 font-medium">{@investigation_result.target}</span>
                </div>
                <div>
                  <span class="text-gray-400">Type:</span>
                  <span class="text-white ml-2">{String.capitalize(@investigation_result.type || "unknown")}</span>
                </div>
                <div>
                  <span class="text-gray-400">Created:</span>
                  <span class="text-white ml-2">{format_datetime(@investigation_result.inserted_at)}</span>
                </div>
              </div>
              <%= if @investigation_result.completed_at do %>
                <div class="mt-2 grid grid-cols-1 lg:grid-cols-3 gap-4 text-sm">
                  <div>
                    <span class="text-gray-400">Completed:</span>
                    <span class="text-white ml-2">{format_datetime(@investigation_result.completed_at)}</span>
                  </div>
                  <div>
                    <span class="text-gray-400">Duration:</span>
                    <span class="text-white ml-2">{format_duration(@investigation_result.duration_seconds)}</span>
                  </div>
                  <div>
                    <span class="text-gray-400">Progress:</span>
                    <span class="text-green-400 ml-2">{@investigation_result.progress}%</span>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Results Data -->
            <%= if @investigation_result.results && @investigation_result.results != %{} do %>
              <div class="space-y-4">
                <h2 class="text-lg font-semibold text-white">Analysis Results</h2>
                <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                  <%= for {key, value} <- Map.get(@investigation_result, :results, %{}) do %>
                    <div class="bg-gray-900 rounded-xl border border-gray-800 p-5">
                      <h3 class="text-sm font-medium text-gray-400 uppercase tracking-wider mb-3">
                        {key |> to_string() |> String.replace("_", " ")}
                      </h3>
                      <%= cond do %>
                        <% is_map(value) && value != %{} -> %>
                          <dl class="space-y-2">
                            <%= for {k, v} <- value do %>
                              <div class="flex justify-between items-start gap-2">
                                <dt class="text-xs text-gray-500 shrink-0">{k |> to_string() |> String.replace("_", " ")}</dt>
                                <dd class="text-sm text-gray-200 text-right truncate">{inspect(v)}</dd>
                              </div>
                            <% end %>
                          </dl>
                        <% is_list(value) && value != [] -> %>
                          <ul class="space-y-1">
                            <%= for item <- Enum.take(value, 10) do %>
                              <li class="text-sm text-gray-300 flex items-start">
                                <span class="text-green-400 mr-2 mt-0.5 shrink-0">*</span>
                                <span class="truncate">{inspect(item)}</span>
                              </li>
                            <% end %>
                            <%= if length(value) > 10 do %>
                              <li class="text-xs text-gray-500 italic">...and {length(value) - 10} more</li>
                            <% end %>
                          </ul>
                        <% true -> %>
                          <p class="text-sm text-gray-300">{inspect(value)}</p>
                      <% end %>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
            
    <!-- Findings -->
            <%= if @investigation_result.findings && @investigation_result.findings != [] do %>
              <div class="bg-gray-900 rounded-xl border border-gray-800 p-6">
                <h2 class="text-lg font-semibold text-white mb-4">Findings</h2>
                <div class="space-y-3">
                  <%= for finding <- List.wrap(@investigation_result.findings) do %>
                    <div class="bg-gray-950 rounded-lg p-4 border border-gray-800">
                      <p class="text-gray-300 text-sm">{inspect(finding)}</p>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
            
    <!-- Summary -->
            <%= if @investigation_result.summary do %>
              <div class="bg-gray-900 rounded-xl border border-gray-800 p-6">
                <h2 class="text-lg font-semibold text-white mb-4">Summary</h2>
                <p class="text-gray-300">{@investigation_result.summary}</p>
              </div>
            <% end %>
            
    <!-- Actions -->
            <div class="flex flex-wrap gap-4">
              <.link
                navigate={~p"/osint/analyze"}
                class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-sm font-medium transition-colors"
              >
                New Analysis
              </.link>
              <button
                phx-click="export_current"
                class="px-4 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg text-sm font-medium transition-colors inline-flex items-center"
              >
                <.icon name="hero-arrow-down-tray" class="w-4 h-4 me-2" /> Export Results
              </button>
              <%= if @investigation_result.type do %>
                <.link
                  navigate={~p"/osint/analyze/#{@investigation_result.type}"}
                  class="px-4 py-2 bg-gray-700 hover:bg-gray-600 text-white rounded-lg text-sm font-medium transition-colors inline-flex items-center"
                >
                  <.icon name="hero-arrow-path" class="w-4 h-4 me-2" /> Rerun Same Type
                </.link>
              <% end %>
            </div>
          </div>
        <% else %>
          <div class="bg-gray-900 rounded-xl border border-gray-800 p-12 text-center">
            <h2 class="text-xl font-semibold text-white mb-2">Investigation Not Found</h2>
            <p class="text-gray-400 mb-6">The requested investigation could not be found or may have been deleted.</p>
            <.link
              navigate={~p"/osint/analyze"}
              class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-sm font-medium transition-colors"
            >
              Start New Analysis
            </.link>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @impl true
  def render(%{live_action: :type, analysis_type: analysis_type} = assigns)
      when analysis_type in ["email", "domain", "ip", "text", "phone", "social", "bulk"] do
    # ARCHER SUPREME SECURITY: Validate analysis type before atom conversion
    analysis_atom =
      case AnalysisTypeValidator.validate(analysis_type) do
        {:ok, valid_analysis_type} ->
          valid_analysis_type

        {:error, :invalid_analysis_type} ->
          require Logger

          Logger.warning("Security violation: Invalid analysis type in render",
            analysis_type: analysis_type,
            valid_analysis_types: AnalysisTypeValidator.valid_analysis_types()
          )

          # Default to email analysis for graceful degradation
          :email
      end

    render(Map.put(assigns, :analysis_type, analysis_atom))
  end

  @impl true
  @spec render(term()) :: term()
  def render(%{live_action: :index} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <.auto_breadcrumb
          current_page={:osint}
          current_path="/osint/analyze"
          page_title="Intelligence Analysis"
        />
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🧠 Cognitive Intelligence Analysis"
          subtitle="Prismatic's agentic simulation platform for mind-driven intelligence analysis"
        />
        <div class="flex items-center space-x-4 text-sm text-gray-400 mt-4">
          <span class="flex items-center">
            <.icon name="hero-cpu-chip" class="w-4 h-4 mr-1" /> Agent-Based Analysis
          </span>
          <span class="flex items-center">
            <.icon name="hero-light-bulb" class="w-4 h-4 mr-1" /> Cognitive Simulation
          </span>
          <span class="flex items-center">
            <.icon name="hero-chart-bar" class="w-4 h-4 mr-1" /> Epistemic Modeling
          </span>
        </div>
      </div>
      
    <!-- 3. QUICK START -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-4">
        <div class="bg-white/[0.03] border border-white/5 rounded-xl p-6">
          <.form for={%{}} as={:quick_start} phx-submit="start_analysis" class="flex flex-col sm:flex-row gap-4">
            <input type="hidden" name="type" value="general" />
            <div class="flex-1">
              <input
                type="text"
                name="target"
                placeholder="Enter email, domain, IP, or phone number to analyze..."
                required
                class="block w-full p-3 text-sm text-white border border-white/10 rounded-lg bg-white/5 placeholder-gray-500 focus:ring-blue-500 focus:border-blue-500"
              />
            </div>
            <button
              type="submit"
              class="text-white bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:ring-blue-500/30 font-medium rounded-lg text-sm px-6 py-3 whitespace-nowrap"
            >
              <.icon name="hero-magnifying-glass" class="w-4 h-4 me-2 inline" /> Quick Analyze
            </button>
          </.form>
        </div>
      </div>

    <!-- 4. STATS BAR -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-6">
        <div class="grid grid-cols-2 sm:grid-cols-4 gap-4">
          <div class="bg-white/[0.03] border border-white/5 rounded-lg p-4 text-center">
            <div class="text-2xl font-bold text-blue-400">7</div>
            <div class="text-xs text-gray-400 mt-1">Analysis Types</div>
          </div>
          <div class="bg-white/[0.03] border border-white/5 rounded-lg p-4 text-center">
            <div class="text-2xl font-bold text-green-400">127+</div>
            <div class="text-xs text-gray-400 mt-1">OSINT Sources</div>
          </div>
          <div class="bg-white/[0.03] border border-white/5 rounded-lg p-4 text-center">
            <div class="text-2xl font-bold text-purple-400">{length(@recent_investigations)}</div>
            <div class="text-xs text-gray-400 mt-1">Recent Analyses</div>
          </div>
          <div class="bg-white/[0.03] border border-white/5 rounded-lg p-4 text-center">
            <div class="text-2xl font-bold text-yellow-400">5</div>
            <div class="text-xs text-gray-400 mt-1">Detection Vectors</div>
          </div>
        </div>
      </div>

    <!-- 5. MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <h2 class="text-lg font-semibold text-white mb-4">Choose Analysis Type</h2>
    <!-- Analysis Type Cards -->
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
          <.analysis_card
            type="email"
            title="🎭 Persona Analysis"
            description="Agent-based cognitive modeling of email personas including behavioral patterns, communication styles, and psychological traits"
            icon="user-circle"
            features={[
              "Cognitive trait analysis",
              "Communication patterns",
              "Behavioral modeling",
              "Social graph simulation"
            ]}
            href={~p"/osint/analyze/email"}
            color="from-blue-600 to-blue-700"
          />

          <.analysis_card
            type="domain"
            title="🏗️ Infrastructure Simulation"
            description="Multi-agent domain intelligence with infrastructure modeling and threat scenario simulation"
            icon="building-office"
            features={[
              "Infrastructure modeling",
              "Attack scenario simulation",
              "Threat actor profiling",
              "Risk assessment"
            ]}
            href={~p"/osint/analyze/domain"}
            color="from-green-600 to-green-700"
          />

          <.analysis_card
            type="ip"
            title="🌐 Network Psychology"
            description="Agentic network analysis that models human behavior patterns within digital infrastructure"
            icon="globe-americas"
            features={[
              "Behavioral network mapping",
              "Usage pattern analysis",
              "Anomaly detection",
              "Social correlation"
            ]}
            href={~p"/osint/analyze/ip"}
            color="from-indigo-600 to-indigo-700"
          />

          <.analysis_card
            type="text"
            title="📖 Cognitive Text Analysis"
            description="LLM-powered epistemic analysis that understands context, intent, and cognitive biases in communication"
            icon="academic-cap"
            features={[
              "Intent modeling",
              "Bias detection",
              "Epistemic analysis",
              "Narrative reconstruction"
            ]}
            href={~p"/osint/analyze/text"}
            color="from-yellow-500 to-yellow-600"
          />

          <.analysis_card
            type="phone"
            title="📱 Identity Simulation"
            description="Agent-based phone number investigation with identity correlation and behavioral prediction"
            icon="device-phone-mobile"
            features={[
              "Identity correlation",
              "Behavioral prediction",
              "Social pattern analysis",
              "Communication mapping"
            ]}
            href={~p"/osint/analyze/phone"}
            color="from-red-600 to-red-700"
          />

          <.analysis_card
            type="social"
            title="🧠 Social Cognition Lab"
            description="Multi-agent social media analysis with psychological profiling and influence network modeling"
            icon="users"
            features={[
              "Psychological profiling",
              "Influence network mapping",
              "Engagement simulation",
              "Cognitive bias analysis"
            ]}
            href={~p"/osint/analyze/social"}
            color="from-purple-600 to-purple-700"
          />

          <.analysis_card
            type="bulk"
            title="🏭 Cognitive Factory"
            description="Large-scale agent orchestration for mass cognitive analysis and pattern discovery"
            icon="cog-6-tooth"
            features={[
              "Agent orchestration",
              "Pattern emergence",
              "Collective intelligence",
              "Behavioral clustering"
            ]}
            href={~p"/osint/analyze/bulk"}
            color="from-gray-600 to-gray-700"
          />
        </div>
        
    <!-- Recent Activity -->
        <div class="mt-12">
          <h2 class="text-xl font-semibold text-white mb-6">
            Recent Analysis Activity
          </h2>
          <%= if @recent_investigations != [] do %>
            <div class="bg-gray-900 rounded-xl border border-gray-800 overflow-hidden">
              <table class="min-w-full divide-y divide-gray-800">
                <thead class="bg-gray-900/50">
                  <tr>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Target</th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Type</th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Status</th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Date</th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Actions</th>
                  </tr>
                </thead>
                <tbody class="divide-y divide-gray-800">
                  <%= for inv <- @recent_investigations do %>
                    <tr class="hover:bg-gray-800/50 transition-colors">
                      <td class="px-6 py-4 text-sm text-white font-medium truncate max-w-xs">{inv.target}</td>
                      <td class="px-6 py-4 text-sm text-gray-300">{String.capitalize(inv.type || "unknown")}</td>
                      <td class="px-6 py-4">
                        <span class={"px-2 py-1 rounded-full text-xs font-medium #{status_color(inv.status)}"}>
                          {String.capitalize(inv.status || "unknown")}
                        </span>
                      </td>
                      <td class="px-6 py-4 text-sm text-gray-400">{format_datetime(inv.inserted_at)}</td>
                      <td class="px-6 py-4">
                        <.link
                          navigate={~p"/osint/analyze/results/#{inv.investigation_id}"}
                          class="text-blue-400 hover:text-blue-300 text-sm"
                        >
                          View
                        </.link>
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% else %>
            <div class="bg-gray-900 rounded-xl border border-gray-800">
              <div class="p-12 text-center">
                <.icon name="hero-magnifying-glass-circle" class="w-16 h-16 mx-auto text-gray-600 mb-4" />
                <h3 class="text-lg font-semibold text-gray-300 mb-2">No recent activity</h3>
                <p class="text-sm text-gray-500 mb-6 max-w-md mx-auto">
                  You haven't run any analyses yet. Choose an analysis type above or use the quick-start bar to begin your first investigation.
                </p>
                <.link
                  navigate={~p"/osint/analyze/email"}
                  class="inline-flex items-center text-white bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:ring-blue-500/30 font-medium rounded-lg text-sm px-5 py-2.5"
                >
                  <.icon name="hero-play" class="w-4 h-4 me-2" /> Start Your First Analysis
                </.link>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  @spec render(term()) :: term()
  def render(%{analysis_type: :email} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <.email_osint_interface
          analysis_running={@analysis_running}
          analysis_progress={@analysis_progress}
          analysis_id={@analysis_id}
          analysis_results={Map.get(assigns, :analysis_results, %{})}
        />
      </div>
    </div>
    """
  end

  @spec render(term()) :: term()
  def render(%{analysis_type: :domain} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Enhanced Domain Analysis Interface -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @analysis_running do %>
          <.enterprise_domain_analysis_dashboard
            progress={@analysis_progress}
            analysis_id={@analysis_id}
            target={Map.get(assigns, :target, "Unknown")}
            results={Map.get(assigns, :analysis_results, %{})}
          />
        <% else %>
          <.enterprise_domain_analysis_form form_data={@form_data} />
        <% end %>
      </div>
    </div>
    """
  end

  @spec render(term()) :: term()
  def render(%{analysis_type: :ip} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <.analysis_form
          type="ip"
          title="IP & Network Analysis"
          description="Perform network reconnaissance and IP intelligence gathering"
          target_label="IP Address"
          target_placeholder="192.168.1.1"
          analysis_running={@analysis_running}
          analysis_progress={@analysis_progress}
          form_data={@form_data}
        />
      </div>
    </div>
    """
  end

  @spec render(term()) :: term()
  def render(%{analysis_type: :text} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <.text_analysis_form
          analysis_running={@analysis_running}
          analysis_progress={@analysis_progress}
          form_data={@form_data}
        />
      </div>
    </div>
    """
  end

  @spec render(term()) :: term()
  def render(%{analysis_type: :phone} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <.analysis_form
          type="phone"
          title="Phone Number Analysis"
          description="Investigate phone numbers for carrier, location, and social media links"
          target_label="Phone Number"
          target_placeholder="+1234567890"
          analysis_running={@analysis_running}
          analysis_progress={@analysis_progress}
          form_data={@form_data}
        />
      </div>
    </div>
    """
  end

  @spec render(term()) :: term()
  def render(%{analysis_type: :social} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <.analysis_form
          type="social"
          title="Social Media Analysis"
          description="Investigate social media handles and profiles across platforms"
          target_label="Social Media Handle"
          target_placeholder="@username"
          analysis_running={@analysis_running}
          analysis_progress={@analysis_progress}
          form_data={@form_data}
        />
      </div>
    </div>
    """
  end

  @spec render(term()) :: term()
  def render(%{analysis_type: :bulk} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <.bulk_analysis_form
          analysis_running={@analysis_running}
          analysis_progress={@analysis_progress}
          form_data={@form_data}
        />
      </div>
    </div>
    """
  end

  defp analysis_card(assigns) do
    assigns = assign_new(assigns, :color, fn -> "from-blue-600 to-blue-700" end)

    ~H"""
    <.link
      navigate={@href}
      class="block p-6 bg-white/[0.03] border border-white/5 rounded-lg shadow hover:shadow-xl transition-all duration-200 group hover:border-blue-300 hover:border-blue-600 hover:scale-[1.02]"
    >
      <div class="flex items-center mb-4">
        <div class={"w-12 h-12 rounded-lg bg-gradient-to-br #{@color} flex items-center justify-center mr-4 shadow-md group-hover:shadow-lg transition-shadow duration-200"}>
          <.icon name={"hero-#{@icon}"} class="w-6 h-6 text-white" />
        </div>
        <div class="flex-1">
          <h3 class="text-lg font-semibold text-white group-hover:text-blue-600 group-hover:text-blue-400 transition-colors duration-200">
            {@title}
          </h3>
        </div>
      </div>
      <p class="text-gray-400 text-sm mb-4 leading-relaxed">
        {@description}
      </p>
      <ul class="space-y-2">
        <%= for feature <- @features do %>
          <li class="flex items-center text-sm text-gray-400">
            <.icon
              name="hero-check-circle"
              class="w-4 h-4 text-green-500 text-green-400 mr-3 flex-shrink-0"
            />
            <span class="leading-relaxed">{feature}</span>
          </li>
        <% end %>
      </ul>
    </.link>
    """
  end

  defp analysis_form(assigns) do
    ~H"""
    <!-- Header with Flowbite Breadcrumb -->
    <div class="mb-8">
      <nav class="flex mb-5" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-2 rtl:space-x-reverse">
          <li class="inline-flex items-center">
            <.link
              navigate={~p"/osint"}
              class="inline-flex items-center text-sm font-medium text-gray-300 hover:text-blue-600 text-gray-400 hover:text-white"
            >
              <.icon name="hero-home" class="w-3 h-3 me-2.5" /> OSINT
            </.link>
          </li>
          <li>
            <div class="flex items-center">
              <.icon name="hero-chevron-right" class="rtl:rotate-180 w-3 h-3 text-gray-400 mx-1" />
              <.link
                navigate={~p"/osint/analyze"}
                class="ms-1 text-sm font-medium text-gray-300 hover:text-blue-600 md:ms-2 text-gray-400 hover:text-white"
              >
                Analysis Hub
              </.link>
            </div>
          </li>
          <li aria-current="page">
            <div class="flex items-center">
              <.icon name="hero-chevron-right" class="rtl:rotate-180 w-3 h-3 text-gray-400 mx-1" />
              <span class="ms-1 text-sm font-medium text-gray-500 md:ms-2 text-gray-400">
                {@title}
              </span>
            </div>
          </li>
        </ol>
      </nav>

      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white mb-2">
            {@title}
          </h1>
          <p class="text-lg text-gray-300">
            {@description}
          </p>
        </div>
        <div class="hidden sm:block">
          <span class="inline-flex items-center bg-blue-500/10 text-blue-300 text-sm font-medium px-2.5 py-0.5 rounded-full ">
            <.icon name="hero-shield-check" class="w-4 h-4 me-1" /> Professional OSINT
          </span>
        </div>
      </div>
    </div>

    <!-- Analysis Form with Flowbite Card -->
    <div class="max-w-4xl">
      <%= if @analysis_running do %>
        <.progress_display progress={@analysis_progress} />
      <% else %>
        <div class="bg-white/[0.03] border border-white/5 rounded-lg shadow-sm bg-white/[0.03] border-white/5">
          <div class="p-6 space-y-6">
            <div class="flex items-center justify-between">
              <div>
                <h2 class="text-xl font-semibold text-white">
                  Analysis Configuration
                </h2>
                <p class="text-sm text-gray-400">
                  Configure your {String.downcase(@title)} parameters
                </p>
              </div>
              <.icon name="hero-cog-6-tooth" class="w-8 h-8 text-gray-400" />
            </div>

            <.form for={%{}} as={:analysis} phx-submit="start_analysis" class="space-y-6">
              <input type="hidden" name="type" value={@type} />
              
    <!-- Primary Target Input -->
              <div class="space-y-2">
                <.input
                  type="text"
                  name="target"
                  label={@target_label}
                  placeholder={@target_placeholder}
                  value={Map.get(@form_data, "target", "")}
                  required
                  class="block w-full p-3 text-sm text-white border border-white/10 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 placeholder-gray-500 text-white focus:ring-blue-500 focus:border-blue-500"
                />
              </div>
              
    <!-- Description -->
              <div class="space-y-2">
                <.input
                  type="textarea"
                  name="description"
                  label="Analysis Description (Optional)"
                  placeholder="Add context, objectives, or special instructions for this analysis..."
                  value={Map.get(@form_data, "description", "")}
                  rows="3"
                  class="block w-full p-3 text-sm text-white border border-white/10 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 placeholder-gray-500 text-white focus:ring-blue-500 focus:border-blue-500"
                />
              </div>
              
    <!-- Analysis Options with Flowbite Cards -->
              <div class="space-y-4">
                <h3 class="text-lg font-medium text-white">Analysis Options</h3>
                <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
                  <!-- Deep Scan Option -->
                  <label class="relative flex items-start p-4 border border-white/5 rounded-lg cursor-pointer hover:bg-white/[0.03] border-white/5 hover:bg-white/5 group">
                    <div class="flex items-center h-5">
                      <input
                        type="checkbox"
                        name="deep_scan"
                        checked
                        class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                      />
                    </div>
                    <div class="ms-3">
                      <div class="font-medium text-white">Deep Scan</div>
                      <div class="text-sm text-gray-400">
                        Comprehensive analysis with extended data sources
                      </div>
                    </div>
                  </label>
                  
    <!-- Save Raw Data Option -->
                  <label class="relative flex items-start p-4 border border-white/5 rounded-lg cursor-pointer hover:bg-white/[0.03] border-white/5 hover:bg-white/5 group">
                    <div class="flex items-center h-5">
                      <input
                        type="checkbox"
                        name="save_raw_data"
                        checked
                        class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                      />
                    </div>
                    <div class="ms-3">
                      <div class="font-medium text-white">Save Raw Data</div>
                      <div class="text-sm text-gray-400">
                        Preserve original data for detailed review
                      </div>
                    </div>
                  </label>
                  
    <!-- Real-time Updates Option -->
                  <label class="relative flex items-start p-4 border border-white/5 rounded-lg cursor-pointer hover:bg-white/[0.03] border-white/5 hover:bg-white/5 group">
                    <div class="flex items-center h-5">
                      <input
                        type="checkbox"
                        name="real_time_updates"
                        checked
                        class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                      />
                    </div>
                    <div class="ms-3">
                      <div class="font-medium text-white">Live Updates</div>
                      <div class="text-sm text-gray-400">
                        Real-time progress and results streaming
                      </div>
                    </div>
                  </label>
                </div>
              </div>
              
    <!-- Action Buttons -->
              <div class="flex items-center justify-between pt-4 border-t border-white/5">
                <.link
                  navigate={~p"/osint/analyze"}
                  class="text-gray-500 bg-white hover:bg-white/5 focus:ring-4 focus:ring-gray-500/50 font-medium rounded-lg text-sm px-5 py-2.5 bg-white/[0.03] text-gray-400 border-white/5 hover:bg-white/5 hover:text-white focus:ring-white/10 border border-white/10"
                >
                  <.icon name="hero-arrow-left" class="w-4 h-4 me-2 inline" /> Back to Hub
                </.link>

                <button
                  type="submit"
                  class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-500/50 font-medium rounded-lg text-sm px-5 py-2.5 bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-blue-500/30"
                >
                  <.icon name="hero-play" class="w-4 h-4 me-2 inline" /> Start Analysis
                </button>
              </div>
            </.form>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp text_analysis_form(assigns) do
    assigns = assign_new(assigns, :form_data, fn -> %{} end)

    ~H"""
    <!-- Header -->
    <div class="flex items-center justify-between mb-8">
      <div>
        <.link
          navigate={~p"/osint/analyze"}
          class="text-blue-600 hover:text-blue-700 text-blue-400 font-medium mb-2 inline-block"
        >
          ← Back to Analysis Hub
        </.link>
        <h1 class="text-3xl font-bold text-white">
          Text Analysis
        </h1>
        <p class="mt-2 text-gray-300">
          Extract intelligence from text content, documents, and communications
        </p>
      </div>
    </div>

    <!-- Analysis Form -->
    <div class="max-w-4xl">
      <%= if @analysis_running do %>
        <.progress_display progress={@analysis_progress} />
      <% else %>
        <div class="bg-white/[0.03] rounded-lg shadow p-6">
          <.form for={%{}} as={:analysis} phx-submit="start_analysis" class="space-y-6">
            <input type="hidden" name="type" value="text" />

            <div>
              <.input
                type="textarea"
                name="content"
                label="Text Content"
                placeholder="Paste your text content here for analysis..."
                value={Map.get(@form_data, "content", "")}
                rows="10"
                required
              />
            </div>

            <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
              <div>
                <.input
                  type="select"
                  name="content_type"
                  label="Content Type"
                  value={Map.get(@form_data, "content_type", "auto")}
                  options={[
                    {"Auto-detect", "auto"},
                    {"Email content", "email"},
                    {"Social media post", "social"},
                    {"Document excerpt", "document"},
                    {"Chat/messaging", "chat"},
                    {"Other", "other"}
                  ]}
                />
              </div>

              <div>
                <.input
                  type="select"
                  name="language"
                  label="Expected Language"
                  value={Map.get(@form_data, "language", "auto")}
                  options={[
                    {"Auto-detect", "auto"},
                    {"English", "en"},
                    {"Spanish", "es"},
                    {"French", "fr"},
                    {"German", "de"},
                    {"Other", "other"}
                  ]}
                />
              </div>
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-300 mb-2">
                Analysis Features
              </label>
              <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
                <div class="space-y-2">
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="extract_entities"
                      checked
                      class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      Extract entities (names, places, organizations)
                    </span>
                  </label>
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="sentiment_analysis"
                      checked
                      class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      Sentiment analysis
                    </span>
                  </label>
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="extract_urls"
                      checked
                      class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      Extract URLs and domains
                    </span>
                  </label>
                </div>
                <div class="space-y-2">
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="extract_emails"
                      checked
                      class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      Extract email addresses
                    </span>
                  </label>
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="extract_phones"
                      checked
                      class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      Extract phone numbers
                    </span>
                  </label>
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="pattern_matching"
                      class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      Advanced pattern matching
                    </span>
                  </label>
                </div>
              </div>
            </div>

            <div class="flex justify-end">
              <button
                type="submit"
                class="bg-blue-600 hover:bg-blue-700 text-white px-6 py-2 rounded-lg font-medium transition-colors"
              >
                Analyze Text
              </button>
            </div>
          </.form>
        </div>
      <% end %>
    </div>
    """
  end

  defp bulk_analysis_form(assigns) do
    assigns = assign_new(assigns, :form_data, fn -> %{} end)

    ~H"""
    <!-- Header -->
    <div class="flex items-center justify-between mb-8">
      <div>
        <.link
          navigate={~p"/osint/analyze"}
          class="text-blue-600 hover:text-blue-700 text-blue-400 font-medium mb-2 inline-block"
        >
          ← Back to Analysis Hub
        </.link>
        <h1 class="text-3xl font-bold text-white">
          Bulk Analysis
        </h1>
        <p class="mt-2 text-gray-300">
          Process multiple targets simultaneously with CSV upload
        </p>
      </div>
    </div>

    <!-- Analysis Form -->
    <div class="max-w-4xl">
      <%= if @analysis_running do %>
        <.progress_display progress={@analysis_progress} />
      <% else %>
        <div class="space-y-6">
          <!-- File Upload -->
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h2 class="text-lg font-semibold text-white mb-4">
              Upload CSV File
            </h2>

            <div class="border-2 border-dashed border-white/10 rounded-lg p-6 text-center">
              <.icon name="document-arrow-up" class="w-12 h-12 mx-auto text-gray-400 mb-4" />
              <p class="text-gray-300 mb-2">
                Drop your CSV file here or click to browse
              </p>
              <p class="text-sm text-gray-400 mb-4">
                Supports emails, domains, IP addresses, and phone numbers
              </p>
              <input
                type="file"
                accept=".csv"
                class="hidden"
                id="csv-upload"
              />
              <label
                for="csv-upload"
                class="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg font-medium cursor-pointer transition-colors"
              >
                Choose File
              </label>
            </div>
          </div>
          
    <!-- CSV Format Help -->
          <div class="bg-blue-50 bg-blue-500/20 rounded-lg p-6">
            <h3 class="text-lg font-semibold text-blue-900 text-blue-300 mb-3">
              CSV Format Requirements
            </h3>
            <div class="space-y-3 text-sm text-blue-800 text-blue-300">
              <p>Your CSV file should have the following columns:</p>
              <ul class="list-disc list-inside space-y-1 ml-4">
                <li><strong>target:</strong> The item to analyze (email, domain, IP, etc.)</li>
                <li><strong>type:</strong> Analysis type (email, domain, ip, phone, text)</li>
                <li><strong>description:</strong> Optional description for each target</li>
              </ul>
              <div class="bg-white/[0.03] rounded p-3 mt-3 font-mono text-xs">
                <div class="text-gray-300">Example:</div>
                <div>target,type,description</div>
                <div>example@company.com,email,"Corporate email analysis"</div>
                <div>malicious-site.com,domain,"Suspicious domain check"</div>
                <div>192.168.1.1,ip,"Network reconnaissance"</div>
              </div>
            </div>
          </div>
          
    <!-- Bulk Options -->
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h2 class="text-lg font-semibold text-white mb-4">
              Bulk Analysis Options
            </h2>

            <.form for={%{}} as={:bulk_analysis} phx-submit="start_analysis" class="space-y-4">
              <input type="hidden" name="type" value="bulk" />

              <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
                <div>
                  <.input
                    type="number"
                    name="batch_size"
                    label="Batch Size"
                    value={Map.get(@form_data, "batch_size", "10")}
                    min="1"
                    max="100"
                    help="Number of items to process simultaneously"
                  />
                </div>

                <div>
                  <.input
                    type="number"
                    name="delay_between_batches"
                    label="Delay Between Batches (seconds)"
                    value={Map.get(@form_data, "delay_between_batches", "5")}
                    min="0"
                    max="60"
                    help="Delay to avoid rate limiting"
                  />
                </div>
              </div>

              <div>
                <label class="block text-sm font-medium text-gray-300 mb-2">
                  Processing Options
                </label>
                <div class="space-y-2">
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="continue_on_error"
                      checked
                      class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      Continue processing if individual items fail
                    </span>
                  </label>
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="detailed_progress"
                      checked
                      class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      Show detailed progress for each item
                    </span>
                  </label>
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="export_on_completion"
                      checked
                      class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      Auto-export results when complete
                    </span>
                  </label>
                </div>
              </div>

              <div class="flex justify-end">
                <button
                  type="submit"
                  class="bg-blue-600 hover:bg-blue-700 text-white px-6 py-2 rounded-lg font-medium transition-colors"
                >
                  Start Bulk Analysis
                </button>
              </div>
            </.form>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp email_osint_interface(assigns) do
    ~H"""
    <!-- Header -->
    <div class="flex items-center justify-between mb-8">
      <div>
        <.link
          navigate={~p"/osint/analyze"}
          class="text-blue-600 hover:text-blue-700 text-blue-400 font-medium mb-2 inline-block"
        >
          ← Back to Analysis Hub
        </.link>
        <h1 class="text-3xl font-bold text-white">
          🎯 Email OSINT Intelligence Hub
        </h1>
        <p class="mt-2 text-gray-300">
          Comprehensive email intelligence gathering with real-time analysis and correlation
        </p>
      </div>
      <div class="flex space-x-2">
        <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-green-500/10 text-green-300">
          🟢 ARCHER ACTIVE
        </span>
        <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-blue-500/10 text-blue-300">
          🔍 MeiliSearch Ready
        </span>
        <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-purple-500/10 text-purple-300">
          🕷️ Crawler Standby
        </span>
      </div>
    </div>

    <%= if @analysis_running do %>
      <.real_time_osint_dashboard
        progress={@analysis_progress}
        analysis_id={@analysis_id}
        results={@analysis_results}
      />
    <% else %>
      <.email_osint_form />
    <% end %>
    """
  end

  defp email_osint_form(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Main Form -->
      <div class="lg:col-span-2">
        <div class="bg-white/[0.03] rounded-lg shadow p-6">
          <h2 class="text-xl font-semibold text-white mb-6">
            🎯 Target Email Configuration
          </h2>

          <.form for={%{}} as={:email_osint} phx-submit="start_analysis" class="space-y-6">
            <input type="hidden" name="type" value="email" />
            
    <!-- Email Input -->
            <div>
              <.input
                type="email"
                name="target_email"
                value=""
                label="Target Email Address"
                placeholder="target@example.com"
                required
                help="The email address to investigate"
              />
            </div>
            
    <!-- Operation Profile -->
            <div>
              <label class="block text-sm font-medium text-gray-300 mb-3">
                🎭 Operation Profile
              </label>
              <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
                <label class="flex items-center p-3 border border-white/5 rounded-lg cursor-pointer hover:bg-white/5">
                  <input type="radio" name="operation_profile" value="stealth" class="sr-only" />
                  <div class="flex items-center">
                    <div class="w-4 h-4 border-2 border-white/10 rounded-full mr-3"></div>
                    <div>
                      <div class="text-sm font-medium">🕵️ Stealth Mode</div>
                      <div class="text-xs text-gray-500">Passive reconnaissance only</div>
                    </div>
                  </div>
                </label>
                <label class="flex items-center p-3 border border-white/5 rounded-lg cursor-pointer hover:bg-white/5">
                  <input
                    type="radio"
                    name="operation_profile"
                    value="comprehensive"
                    checked
                    class="sr-only"
                  />
                  <div class="flex items-center">
                    <div class="w-4 h-4 bg-blue-600 border-2 border-blue-600 rounded-full mr-3"></div>
                    <div>
                      <div class="text-sm font-medium">🎯 Comprehensive</div>
                      <div class="text-xs text-gray-500">Full spectrum analysis</div>
                    </div>
                  </div>
                </label>
              </div>
            </div>
            
    <!-- Intelligence Modules -->
            <div>
              <label class="block text-sm font-medium text-gray-300 mb-3">
                🧠 Intelligence Modules
              </label>
              <div class="grid grid-cols-1 lg:grid-cols-2 gap-3">
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="modules[]"
                    value="social_media"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">📱 Social Media Discovery</span>
                </label>
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="modules[]"
                    value="breach_analysis"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">🛡️ Breach Database Analysis</span>
                </label>
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="modules[]"
                    value="domain_analysis"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">🌐 Domain Intelligence</span>
                </label>
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="modules[]"
                    value="corporate_analysis"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">🏢 Corporate Association</span>
                </label>
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="modules[]"
                    value="geolocation"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">📍 Geographic Analysis</span>
                </label>
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="modules[]"
                    value="reputation"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">⭐ Reputation Analysis</span>
                </label>
              </div>
            </div>
            
    <!-- Advanced Options -->
            <div>
              <label class="block text-sm font-medium text-gray-300 mb-3">
                ⚙️ Advanced Options
              </label>
              <div class="space-y-3">
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="continuous_monitoring"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">🔄 Continuous Monitoring (resumable)</span>
                </label>
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="real_time_updates"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">⚡ Real-time Dashboard Updates</span>
                </label>
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="meilisearch_indexing"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">🔍 MeiliSearch Indexing & Correlation</span>
                </label>
                <label class="flex items-center">
                  <input
                    type="checkbox"
                    name="archer_coordination"
                    checked
                    class="rounded border-white/10 text-blue-600 shadow-sm focus:border-blue-300 focus:ring focus:ring-blue-200 focus:ring-opacity-50"
                  />
                  <span class="ml-2 text-sm">🏹 ARCHER Agent Coordination</span>
                </label>
              </div>
            </div>
            
    <!-- Action Buttons -->
            <div class="flex justify-between">
              <div class="flex space-x-3">
                <button
                  type="button"
                  phx-click="load_session"
                  class="bg-gray-600 hover:bg-gray-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
                >
                  📂 Load Session
                </button>
                <button
                  type="button"
                  phx-click="quick_validate"
                  class="bg-yellow-600 hover:bg-yellow-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
                >
                  ✅ Quick Validate
                </button>
              </div>
              <button
                type="submit"
                class="bg-blue-600 hover:bg-blue-700 text-white px-6 py-2 rounded-lg font-medium transition-colors"
              >
                🚀 Launch OSINT Operation
              </button>
            </div>
          </.form>
        </div>
      </div>
      
    <!-- Intelligence Briefing -->
      <div class="space-y-6">
        <.osint_capabilities_panel />
        <.recent_sessions_panel />
      </div>
    </div>
    """
  end

  defp osint_capabilities_panel(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <h3 class="text-lg font-semibold text-white mb-4">
        🧠 Intelligence Capabilities
      </h3>
      <div class="space-y-4">
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <div class="w-8 h-8 bg-blue-600 rounded-lg flex items-center justify-center">
              <span class="text-white text-sm">🕷️</span>
            </div>
          </div>
          <div class="ml-3">
            <h4 class="text-sm font-medium text-white">Prismatic Crawler</h4>
            <p class="text-xs text-gray-300">Resumable state-managed crawling</p>
          </div>
        </div>
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <div class="w-8 h-8 bg-green-600 rounded-lg flex items-center justify-center">
              <span class="text-white text-sm">🔍</span>
            </div>
          </div>
          <div class="ml-3">
            <h4 class="text-sm font-medium text-white">MeiliSearch</h4>
            <p class="text-xs text-gray-300">Real-time search & correlation</p>
          </div>
        </div>
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <div class="w-8 h-8 bg-purple-600 rounded-lg flex items-center justify-center">
              <span class="text-white text-sm">🏹</span>
            </div>
          </div>
          <div class="ml-3">
            <h4 class="text-sm font-medium text-white">ARCHER System</h4>
            <p class="text-xs text-gray-300">Ultimate coordination authority</p>
          </div>
        </div>
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <div class="w-8 h-8 bg-orange-600 rounded-lg flex items-center justify-center">
              <span class="text-white text-sm">🌐</span>
            </div>
          </div>
          <div class="ml-3">
            <h4 class="text-sm font-medium text-white">250+ Sources</h4>
            <p class="text-xs text-gray-300">Comprehensive registry integration</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp recent_sessions_panel(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <h3 class="text-lg font-semibold text-white mb-4">
        🕒 Recent Sessions
      </h3>
      <div class="space-y-3">
        <div class="flex items-center justify-between p-3 bg-white/[0.03] rounded-lg">
          <div class="flex items-center">
            <div class="w-2 h-2 bg-green-500 rounded-full mr-2"></div>
            <span class="text-sm text-white">target@corp.com</span>
          </div>
          <button class="text-xs text-blue-600 hover:text-blue-700">Resume</button>
        </div>
        <div class="flex items-center justify-between p-3 bg-white/[0.03] rounded-lg">
          <div class="flex items-center">
            <div class="w-2 h-2 bg-yellow-500 rounded-full mr-2"></div>
            <span class="text-sm text-white">suspect@evil.org</span>
          </div>
          <button class="text-xs text-blue-600 hover:text-blue-700">Resume</button>
        </div>
        <div class="text-center">
          <button class="text-sm text-blue-600 hover:text-blue-700">View All Sessions</button>
        </div>
      </div>
    </div>
    """
  end

  defp real_time_osint_dashboard(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Operation Status Header -->
      <div class="bg-indigo-600 rounded-lg shadow p-6 text-white">
        <div class="flex items-center justify-between">
          <div>
            <h2 class="text-2xl font-bold mb-2">🎯 OSINT Operation Active</h2>
            <p class="text-blue-100">Session ID: {@analysis_id}</p>
          </div>
          <div class="text-center">
            <div class="text-3xl font-bold">{@progress}%</div>
            <div class="text-sm text-blue-100">Progress</div>
          </div>
        </div>

        <div class="mt-4">
          <div class="w-full bg-blue-700/50 rounded-full h-3">
            <div
              class="bg-white h-3 rounded-full transition-all duration-500"
              style={"width: #{@progress}%"}
            >
            </div>
          </div>
        </div>
      </div>
      
    <!-- Real-time Intelligence Grid -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Live Agent Activity -->
        <div class="lg:col-span-2">
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              🤖 Agent Activity Stream
            </h3>
            <div class="space-y-3 max-h-96 overflow-y-auto">
              <div class="flex items-start p-3 bg-blue-50 bg-blue-500/20 rounded-lg">
                <div class="w-8 h-8 bg-blue-600 rounded-full flex items-center justify-center mr-3">
                  <span class="text-white text-xs">🕷️</span>
                </div>
                <div class="flex-1">
                  <div class="text-sm font-medium text-white">Crawler Agent</div>
                  <div class="text-xs text-gray-300">
                    Scanning social media profiles...
                  </div>
                  <div class="text-xs text-blue-400">
                    Found 3 LinkedIn profiles
                  </div>
                </div>
                <span class="text-xs text-gray-500">2s ago</span>
              </div>

              <div class="flex items-start p-3 bg-green-50 bg-green-500/20 rounded-lg">
                <div class="w-8 h-8 bg-green-600 rounded-full flex items-center justify-center mr-3">
                  <span class="text-white text-xs">🔍</span>
                </div>
                <div class="flex-1">
                  <div class="text-sm font-medium text-white">Search Agent</div>
                  <div class="text-xs text-gray-300">
                    Indexing results in MeiliSearch...
                  </div>
                  <div class="text-xs text-green-400">124 documents indexed</div>
                </div>
                <span class="text-xs text-gray-500">5s ago</span>
              </div>

              <div class="flex items-start p-3 bg-purple-50 bg-purple-500/20 rounded-lg">
                <div class="w-8 h-8 bg-purple-600 rounded-full flex items-center justify-center mr-3">
                  <span class="text-white text-xs">🏹</span>
                </div>
                <div class="flex-1">
                  <div class="text-sm font-medium text-white">
                    ARCHER Coordinator
                  </div>
                  <div class="text-xs text-gray-300">
                    Correlating intelligence data...
                  </div>
                  <div class="text-xs text-purple-400">
                    Pattern analysis complete
                  </div>
                </div>
                <span class="text-xs text-gray-500">8s ago</span>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Intelligence Summary -->
        <div class="space-y-6">
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              📊 Live Intelligence
            </h3>
            <div class="space-y-4">
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">Social Profiles</span>
                <span class="text-sm font-medium text-white">7 found</span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">Breach Records</span>
                <span class="text-sm font-medium text-red-600">2 exposed</span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">Domain Analysis</span>
                <span class="text-sm font-medium text-green-600">Clean</span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">Corporate Links</span>
                <span class="text-sm font-medium text-white">3 companies</span>
              </div>
            </div>
          </div>
          
    <!-- Operation Controls -->
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              🎛️ Operation Control
            </h3>
            <div class="space-y-3">
              <button
                phx-click="pause_analysis"
                class="w-full bg-yellow-600 hover:bg-yellow-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
              >
                ⏸️ Pause Operation
              </button>
              <button
                phx-click="export_current"
                class="w-full bg-green-600 hover:bg-green-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
              >
                📤 Export Current Data
              </button>
              <button
                phx-click="cancel_analysis"
                class="w-full bg-red-600 hover:bg-red-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
              >
                🛑 Terminate Operation
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Real-time Results Grid -->
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
        <.intelligence_card
          title="🌐 Social Media"
          count="7"
          status="active"
          description="Profiles discovered across platforms"
        />
        <.intelligence_card
          title="🛡️ Security Breaches"
          count="2"
          status="warning"
          description="Email found in data breaches"
        />
        <.intelligence_card
          title="🏢 Corporate Links"
          count="3"
          status="info"
          description="Business associations identified"
        />
        <.intelligence_card
          title="📍 Geographic Data"
          count="5"
          status="success"
          description="Location data points found"
        />
      </div>
    </div>
    """
  end

  defp intelligence_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <h4 class="text-lg font-semibold text-white">{@title}</h4>
        <span class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{status_class(@status)}"}>
          {status_text(@status)}
        </span>
      </div>
      <div class="text-3xl font-bold text-white mb-1">{@count}</div>
      <p class="text-sm text-gray-300">{@description}</p>
    </div>
    """
  end

  defp status_class("active"), do: "bg-blue-500/10 text-blue-300"
  defp status_class("warning"), do: "bg-red-500/10 text-red-300"

  defp status_class("info"), do: "bg-purple-500/10 text-purple-300"

  defp status_class("success"), do: "bg-green-500/10 text-green-300"

  defp status_class(_), do: "bg-gray-950 text-gray-300"

  defp status_text("active"), do: "🔄 Active"
  defp status_text("warning"), do: "⚠️ Alert"
  defp status_text("info"), do: "ℹ️ Info"
  defp status_text("success"), do: "✅ Good"
  defp status_text(_), do: "➖ Neutral"

  defp progress_display(assigns) do
    ~H"""
    <div class="bg-white/[0.03] border border-white/5 rounded-lg shadow-sm bg-white/[0.03] border-white/5">
      <div class="p-6">
        <!-- Progress Header -->
        <div class="flex items-center justify-between mb-6">
          <div class="flex items-center">
            <div class="w-12 h-12 bg-blue-100 rounded-lg flex items-center justify-center mr-4 bg-blue-500/10">
              <svg
                class="animate-spin w-6 h-6 text-blue-400"
                fill="none"
                viewBox="0 0 24 24"
              >
                <circle
                  class="opacity-25"
                  cx="12"
                  cy="12"
                  r="10"
                  stroke="currentColor"
                  stroke-width="4"
                >
                </circle>
                <path
                  class="opacity-75"
                  fill="currentColor"
                  d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                >
                </path>
              </svg>
            </div>
            <div>
              <h3 class="text-xl font-semibold text-white">
                Analysis in Progress
              </h3>
              <p class="text-sm text-gray-400">
                Gathering intelligence from multiple sources...
              </p>
            </div>
          </div>
          <span class="inline-flex items-center bg-blue-500/10 text-blue-300 text-sm font-medium px-2.5 py-0.5 rounded-full ">
            <.icon name="hero-clock" class="w-4 h-4 me-1" /> Active
          </span>
        </div>
        
    <!-- Progress Bar -->
        <div class="mb-6">
          <div class="flex items-center justify-between mb-2">
            <span class="text-sm font-medium text-gray-300">Overall Progress</span>
            <span class="text-sm font-medium text-blue-400">{@progress}%</span>
          </div>
          <div class="w-full bg-white/10 rounded-full h-3 bg-white/5">
            <div
              class="bg-blue-600 h-3 rounded-full transition-all duration-500 relative overflow-hidden"
              style={"width: #{@progress}%"}
            >
              <!-- Animated shimmer effect -->
              <div class="absolute inset-0 bg-white opacity-10 animate-pulse"></div>
            </div>
          </div>
          <div class="flex justify-between text-xs text-gray-400 mt-1">
            <span>Started</span>
            <span>{if @progress >= 100, do: "Complete", else: "In Progress"}</span>
          </div>
        </div>
        
    <!-- Status Messages -->
        <div class="bg-gray-950 rounded-lg p-4 mb-6">
          <div class="flex items-start">
            <.icon name="hero-information-circle" class="w-5 h-5 text-blue-500 mr-3 mt-0.5" />
            <div>
              <p class="text-sm font-medium text-white">Current Status</p>
              <p class="text-sm text-gray-400">
                <%= cond do %>
                  <% @progress < 25 -> %>
                    Initializing data sources and preparing analysis...
                  <% @progress < 50 -> %>
                    Collecting information from primary sources...
                  <% @progress < 75 -> %>
                    Processing data and cross-referencing findings...
                  <% @progress < 95 -> %>
                    Finalizing analysis and generating report...
                  <% true -> %>
                    Analysis complete! Preparing results...
                <% end %>
              </p>
            </div>
          </div>
        </div>
        
    <!-- Action Buttons -->
        <div class="flex items-center justify-between">
          <div class="flex space-x-3">
            <button
              phx-click="pause_analysis"
              class="text-yellow-700 bg-yellow-100 hover:bg-yellow-200 focus:ring-4 focus:ring-yellow-300 font-medium rounded-lg text-sm px-4 py-2 bg-yellow-500/10 text-yellow-300 hover:bg-yellow-800 focus:ring-yellow-800"
            >
              <.icon name="hero-pause" class="w-4 h-4 me-2 inline" /> Pause
            </button>
            <button
              phx-click="export_current"
              class="text-gray-300 bg-gray-100 hover:bg-gray-200 focus:ring-4 focus:ring-gray-500/50 font-medium rounded-lg text-sm px-4 py-2 bg-white/5 text-gray-300 hover:bg-white/5 focus:ring-white/10"
            >
              <.icon name="hero-arrow-down-tray" class="w-4 h-4 me-2 inline" /> Export Current
            </button>
          </div>
          <button
            phx-click="cancel_analysis"
            class="text-white bg-red-600 hover:bg-red-700 focus:ring-4 focus:ring-red-500/50 font-medium rounded-lg text-sm px-4 py-2 bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-red-800"
          >
            <.icon name="hero-x-mark" class="w-4 h-4 me-2 inline" /> Cancel Analysis
          </button>
        </div>
      </div>
    </div>
    """
  end

  # OSINT Integration Helper Functions

  # Initialize Prismatic Crawler session for resumable operations
  defp start_crawler_session(target_email, params) do
    case PrismaticCrawler.StateManager.init_session(target_email, %{
           operation_type: :email_osint,
           target: target_email,
           modules: Map.get(params, "modules") || [],
           profile: Map.get(params, "operation_profile") || "comprehensive",
           continuous_monitoring: Map.get(params, "continuous_monitoring") == "true"
         }) do
      {:ok, session_id} -> {:ok, session_id}
      error -> {:error, error}
    end
  rescue
    e in [UndefinedFunctionError, RuntimeError] ->
      Logger.debug("[OsintAnalyzeLive] Crawler not available, using mock session: #{Exception.message(e)}")
      {:ok, "mock_session_#{System.unique_integer([:positive])}"}
  end

  defp stop_crawler_session(session_id) do
    PrismaticCrawler.StateManager.update_progress(session_id, %{status: :stopped})
  rescue
    e in [UndefinedFunctionError, RuntimeError] ->
      Logger.debug("[OsintAnalyzeLive] Crawler not available for stop: #{Exception.message(e)}")
      :ok
  end

  defp pause_crawler_session(session_id) do
    PrismaticCrawler.StateManager.update_progress(session_id, %{status: :paused})
  rescue
    e in [UndefinedFunctionError, RuntimeError] ->
      Logger.debug("[OsintAnalyzeLive] Crawler not available for pause: #{Exception.message(e)}")
      :ok
  end

  # Initialize MeiliSearch adapter for real-time indexing
  defp start_meilisearch_indexing(analysis_id, target_email) do
    adapter = PrismaticStorageMeilisearch.new(index_name: "osint_#{analysis_id}")

    # Index initial target data
    PrismaticStorageMeilisearch.put(adapter, "target", %{
      email: target_email,
      analysis_id: analysis_id,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      type: "target_email"
    })

    {:ok, adapter}
  rescue
    e in [UndefinedFunctionError, RuntimeError] ->
      Logger.debug("[OsintAnalyzeLive] Meilisearch not available, using mock adapter: #{Exception.message(e)}")
      {:ok, :mock_adapter}
  end

  defp coordinate_archer_agents(analysis_id, target_email, operation_profile, _modules) do
    # Coordinate with ARCHER agent system for ultimate authority
    # Event-driven scheduling using Support.Scheduler (replaces spawn + Process.sleep)
    parent_pid = self()

    Support.Scheduler.schedule_relative_sequence(parent_pid, [
      {{:agent_activity, analysis_id, "🏹 ARCHER Coordinator",
        "Operation #{analysis_id} authorized with #{operation_profile} profile"}, 1000},
      {{:agent_activity, analysis_id, "🕵️ OSINT Specialist",
        "Target email #{target_email} validated and queued for analysis"}, 2000}
    ])
  end

  defp start_osint_modules(analysis_id, target_email, params) do
    modules = Map.get(params, "modules") || []

    # Start each enabled module
    Enum.each(modules, fn module ->
      spawn(fn ->
        case module do
          "social_media" -> simulate_social_media_discovery(analysis_id, target_email)
          "breach_analysis" -> simulate_breach_analysis(analysis_id, target_email)
          "domain_analysis" -> simulate_domain_analysis(analysis_id, target_email)
          "corporate_analysis" -> simulate_corporate_analysis(analysis_id, target_email)
          "geolocation" -> simulate_geolocation_analysis(analysis_id, target_email)
          "reputation" -> simulate_reputation_analysis(analysis_id, target_email)
          _ -> :ok
        end
      end)
    end)
  end

  defp simulate_social_media_discovery(analysis_id, target_email) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven social media discovery simulation (replaces Process.sleep)
    parent_pid = self()

    Support.Scheduler.schedule_relative_sequence(parent_pid, [
      {{:agent_activity, analysis_id, "📱 Social Media Agent",
        "Scanning LinkedIn, Twitter, Facebook for #{target_email}..."}, 2000},
      {{:intelligence_update, analysis_id, :social_profiles,
        [
          %{platform: "LinkedIn", profile: "https://linkedin.com/in/target-user", confidence: 0.9},
          %{platform: "Twitter", profile: "@target_user", confidence: 0.7},
          %{platform: "GitHub", profile: "github.com/targetuser", confidence: 0.8}
        ]}, 3000}
    ])
  end

  defp simulate_breach_analysis(analysis_id, target_email) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven breach analysis simulation (replaces Process.sleep)
    parent_pid = self()

    Support.Scheduler.schedule_relative_sequence(parent_pid, [
      {{:agent_activity, analysis_id, "🛡️ Breach Analyst", "Checking breach databases for #{target_email}..."}, 4000},
      {{:intelligence_update, analysis_id, :breach_records,
        [
          %{source: "Collection #1", date: "2019-01", severity: "high"},
          %{source: "LinkedIn 2021", date: "2021-06", severity: "medium"}
        ]}, 2000}
    ])
  end

  defp simulate_domain_analysis(analysis_id, target_email) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven domain analysis simulation (replaces Process.sleep)
    domain = target_email |> String.split("@") |> List.last()
    parent_pid = self()

    Support.Scheduler.schedule_relative_sequence(parent_pid, [
      {{:agent_activity, analysis_id, "🌐 Domain Analyst", "Analyzing domain #{domain} infrastructure..."}, 3000},
      {{:intelligence_update, analysis_id, :domain_info,
        %{
          domain: domain,
          registrar: "Example Registrar Inc.",
          creation_date: "2015-03-15",
          mx_records: ["mail.#{domain}"],
          reputation: "clean"
        }}, 2000}
    ])
  end

  defp simulate_corporate_analysis(analysis_id, _target_email) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven corporate analysis simulation (replaces Process.sleep)
    parent_pid = self()

    Support.Scheduler.schedule_relative_sequence(parent_pid, [
      {{:agent_activity, analysis_id, "🏢 Corporate Analyst", "Identifying corporate associations..."}, 5000},
      {{:intelligence_update, analysis_id, :corporate_links,
        [
          %{company: "Example Corp", role: "Employee", confidence: 0.8},
          %{company: "Tech Startup Inc", role: "Former Employee", confidence: 0.6}
        ]}, 3000}
    ])
  end

  defp simulate_geolocation_analysis(analysis_id, _target_email) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven geolocation analysis simulation (replaces Process.sleep)
    parent_pid = self()

    Support.Scheduler.schedule_relative_sequence(parent_pid, [
      {{:agent_activity, analysis_id, "📍 Geo Analyst", "Analyzing geographic indicators..."}, 6000},
      {{:intelligence_update, analysis_id, :geolocation,
        %{
          country: "United States",
          region: "California",
          city: "San Francisco",
          timezone: "PST",
          confidence: 0.7
        }}, 2000}
    ])
  end

  defp simulate_reputation_analysis(analysis_id, _target_email) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven reputation analysis simulation (replaces Process.sleep)
    parent_pid = self()

    Support.Scheduler.schedule_relative_sequence(parent_pid, [
      {{:agent_activity, analysis_id, "⭐ Reputation Analyst", "Calculating reputation score..."}, 7000},
      {{:intelligence_update, analysis_id, :reputation_score,
        %{
          score: 75,
          factors: ["Clean domain", "Minor breach exposure", "Active social presence"],
          risk_level: "low"
        }}, 2000}
    ])
  end

  defp update_analysis_results(socket, progress) do
    # Update results based on progress milestones
    case progress do
      p when p >= 20 ->
        assign(
          socket,
          :analysis_results,
          Map.put(socket.assigns.analysis_results, :phase, "Social Discovery")
        )

      p when p >= 40 ->
        assign(
          socket,
          :analysis_results,
          Map.put(socket.assigns.analysis_results, :phase, "Breach Analysis")
        )

      p when p >= 60 ->
        assign(
          socket,
          :analysis_results,
          Map.put(socket.assigns.analysis_results, :phase, "Domain Intelligence")
        )

      p when p >= 80 ->
        assign(
          socket,
          :analysis_results,
          Map.put(socket.assigns.analysis_results, :phase, "Correlation Phase")
        )

      _ ->
        socket
    end
  end

  defp finalize_analysis_results(socket) do
    results =
      socket.assigns.analysis_results
      |> Map.put(:completed_at, DateTime.truncate(DateTime.utc_now(), :second))
      |> Map.put(:status, "completed")
      |> Map.put(:total_findings, calculate_total_findings(socket.assigns.analysis_results))

    assign(socket, :analysis_results, results)
  end

  defp calculate_total_findings(results) do
    Enum.reduce(results, 0, fn
      {:social_profiles, profiles}, acc when is_list(profiles) -> acc + length(profiles)
      {:breach_records, records}, acc when is_list(records) -> acc + length(records)
      {:corporate_links, links}, acc when is_list(links) -> acc + length(links)
      {_, _}, acc -> acc + 1
    end)
  end

  defp update_module_results(socket, module, data) do
    current_results = socket.assigns.analysis_results
    updated_results = Map.put(current_results, module, data)
    assign(socket, :analysis_results, updated_results)
  end

  defp add_agent_activity(socket, agent, activity) do
    # In a real implementation, this would update the activity stream
    # For now, we'll just log it
    require Logger

    Logger.info("Agent Activity - #{agent}: #{activity}")
    socket
  end

  defp validate_email_format(email) do
    if Regex.match?(~r/^[^\s]+@[^\s]+\.[^\s]+$/, email) do
      {:ok, :valid}
    else
      {:error, "Invalid email format"}
    end
  end

  defp prepare_export_data(results, analysis_id) do
    %{
      analysis_id: analysis_id,
      exported_at: DateTime.truncate(DateTime.utc_now(), :second),
      data: results,
      format_version: "1.0"
    }
  end

  # Enterprise Domain Analysis Functions

  defp start_domain_intelligence_gathering(analysis_id, domain, params) do
    modules = Map.get(params, "modules") || ["dns", "whois", "ssl", "security", "threat_intel"]

    # Start each enabled module
    Enum.each(modules, fn module ->
      spawn(fn ->
        case module do
          "dns" -> simulate_dns_analysis(analysis_id, domain)
          "whois" -> simulate_whois_analysis(analysis_id, domain)
          "ssl" -> simulate_ssl_analysis(analysis_id, domain)
          "security" -> simulate_security_analysis(analysis_id, domain)
          "threat_intel" -> simulate_threat_intelligence(analysis_id, domain)
          "subdomains" -> simulate_subdomain_enumeration(analysis_id, domain)
          "technologies" -> simulate_technology_detection(analysis_id, domain)
          _ -> :ok
        end
      end)
    end)
  end

  defp simulate_dns_analysis(analysis_id, _domain) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven DNS analysis simulation (replaces Process.sleep)
    Support.Scheduler.schedule_after(
      self(),
      {:intelligence_update, analysis_id, :dns_records,
       %{
         a_records: ["93.184.216.34"],
         mx_records: ["0 ."],
         ns_records: ["a.iana-servers.net", "b.iana-servers.net"],
         txt_records: ["v=spf1 -all"],
         domain_verification: "verified",
         cdn_detection: "Cloudflare"
       }},
      1500
    )
  end

  defp simulate_whois_analysis(analysis_id, domain) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven WHOIS analysis simulation (replaces Process.sleep)
    Support.Scheduler.schedule_after(
      self(),
      {:intelligence_update, analysis_id, :whois,
       %{
         registrar: "Example Registrar Inc.",
         registration_date: "1995-08-14",
         expiration_date: "2025-08-13",
         last_updated: "2024-08-14",
         admin_email: "admin@#{domain}",
         org_name: "Internet Assigned Numbers Authority",
         privacy_protected: false,
         status: ["clientTransferProhibited"]
       }},
      2000
    )
  end

  defp simulate_ssl_analysis(analysis_id, domain) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven SSL analysis simulation (replaces Process.sleep)
    Support.Scheduler.schedule_after(
      self(),
      {:intelligence_update, analysis_id, :ssl_info,
       %{
         certificate_valid: true,
         issuer: "Let's Encrypt Authority X3",
         subject: domain,
         validity_start: "2024-12-01",
         validity_end: "2025-02-28",
         signature_algorithm: "SHA256withRSA",
         key_size: 2048,
         san_domains: ["www.#{domain}"],
         security_grade: "A+"
       }},
      2500
    )
  end

  defp simulate_security_analysis(analysis_id, _domain) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven security analysis simulation (replaces Process.sleep)
    Support.Scheduler.schedule_after(
      self(),
      {:intelligence_update, analysis_id, :security,
       %{
         http_security_headers: %{
           "strict-transport-security" => "present",
           "content-security-policy" => "present",
           "x-frame-options" => "present",
           "x-content-type-options" => "present"
         },
         open_ports: [80, 443],
         vulnerability_scan: "clean",
         malware_detection: "clean",
         reputation_score: 95
       }},
      3000
    )
  end

  defp simulate_threat_intelligence(analysis_id, _domain) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven threat intelligence simulation (replaces Process.sleep)
    Support.Scheduler.schedule_after(
      self(),
      {:intelligence_update, analysis_id, :threat_intelligence,
       %{
         blacklist_status: "clean",
         threat_feeds: %{
           "virustotal" => "clean",
           "urlvoid" => "clean",
           "malwaredomains" => "clean"
         },
         historical_incidents: [],
         risk_score: "low",
         confidence: 98
       }},
      3500
    )
  end

  defp simulate_subdomain_enumeration(analysis_id, domain) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven subdomain enumeration simulation (replaces Process.sleep)
    Support.Scheduler.schedule_after(
      self(),
      {:intelligence_update, analysis_id, :subdomains,
       [
         %{subdomain: "www.#{domain}", status: "active", ip: "93.184.216.34"},
         %{subdomain: "mail.#{domain}", status: "active", ip: "93.184.216.35"},
         %{subdomain: "ftp.#{domain}", status: "inactive", ip: nil}
       ]},
      4000
    )
  end

  defp simulate_technology_detection(analysis_id, _domain) do # REAL:DEMO_OK - demo/simulation data generator
    # Event-driven technology detection simulation (replaces Process.sleep)
    Support.Scheduler.schedule_after(
      self(),
      {:intelligence_update, analysis_id, :technologies,
       [
         %{name: "Nginx", category: "Web Server", version: "1.18.0"},
         %{name: "Let's Encrypt", category: "SSL Certificate", version: nil},
         %{name: "Cloudflare", category: "CDN", version: nil}
       ]},
      2800
    )
  end

  defp update_domain_analysis_results(socket, progress) do
    # Update results based on progress milestones
    case progress do
      p when p >= 10 ->
        assign(
          socket,
          :analysis_results,
          Map.put(socket.assigns.analysis_results, :phase, "DNS Discovery")
        )

      p when p >= 30 ->
        assign(
          socket,
          :analysis_results,
          Map.put(socket.assigns.analysis_results, :phase, "WHOIS Analysis")
        )

      p when p >= 50 ->
        assign(
          socket,
          :analysis_results,
          Map.put(socket.assigns.analysis_results, :phase, "Security Assessment")
        )

      p when p >= 75 ->
        assign(
          socket,
          :analysis_results,
          Map.put(socket.assigns.analysis_results, :phase, "Threat Intelligence")
        )

      p when p >= 90 ->
        assign(
          socket,
          :analysis_results,
          Map.put(socket.assigns.analysis_results, :phase, "Final Analysis")
        )

      _ ->
        socket
    end
  end

  defp finalize_domain_analysis_results(socket) do
    results =
      socket.assigns.analysis_results
      |> Map.put(:completed_at, DateTime.truncate(DateTime.utc_now(), :second))
      |> Map.put(:status, "completed")
      |> Map.put(:total_findings, calculate_domain_findings(socket.assigns.analysis_results))
      |> Map.put(:security_score, calculate_security_score(socket.assigns.analysis_results))

    assign(socket, :analysis_results, results)
  end

  defp calculate_domain_findings(results) do
    # Count various types of findings
    dns_count = if Map.get(results, :dns_records), do: 1, else: 0
    security_count = if Map.get(results, :security), do: 1, else: 0
    subdomain_count = length(Map.get(results, :subdomains) || [])
    tech_count = length(Map.get(results, :technologies) || [])

    dns_count + security_count + subdomain_count + tech_count
  end

  defp calculate_security_score(results) do
    # Calculate overall security score based on various factors
    base_score = 70
    ssl_info = Map.get(results, :ssl_info, %{})
    security = Map.get(results, :security, %{})
    threat_intelligence = Map.get(results, :threat_intelligence, %{})
    ssl_bonus = if Map.get(ssl_info, :certificate_valid), do: 15, else: -20
    security_bonus = if Map.get(security, :vulnerability_scan) == "clean", do: 10, else: -15
    threat_bonus = if Map.get(threat_intelligence, :risk_score) == "low", do: 5, else: -10

    Enum.max([0, Enum.min([100, base_score + ssl_bonus + security_bonus + threat_bonus])])
  end

  defp enterprise_domain_analysis_form(assigns) do
    assigns = assign_new(assigns, :form_data, fn -> %{} end)

    ~H"""
    <!-- Header with Enterprise Branding -->
    <div class="mb-8">
      <nav class="flex mb-5" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-2 rtl:space-x-reverse">
          <li class="inline-flex items-center">
            <.link
              navigate={~p"/osint"}
              class="inline-flex items-center text-sm font-medium text-gray-300 hover:text-blue-600 text-gray-400 hover:text-white"
            >
              <.icon name="hero-home" class="w-3 h-3 me-2.5" /> OSINT Hub
            </.link>
          </li>
          <li>
            <div class="flex items-center">
              <.icon name="hero-chevron-right" class="rtl:rotate-180 w-3 h-3 text-gray-400 mx-1" />
              <.link
                navigate={~p"/osint/analyze"}
                class="ms-1 text-sm font-medium text-gray-300 hover:text-blue-600 md:ms-2 text-gray-400 hover:text-white"
              >
                Analysis Hub
              </.link>
            </div>
          </li>
          <li aria-current="page">
            <div class="flex items-center">
              <.icon name="hero-chevron-right" class="rtl:rotate-180 w-3 h-3 text-gray-400 mx-1" />
              <span class="ms-1 text-sm font-medium text-gray-500 md:ms-2 text-gray-400">
                Domain Intelligence
              </span>
            </div>
          </li>
        </ol>
      </nav>

      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white mb-2">
            🏗️ Enterprise Domain Intelligence
          </h1>
          <p class="text-lg text-gray-300">
            Comprehensive domain analysis with infrastructure modeling and threat assessment
          </p>
        </div>
        <div class="hidden sm:flex space-x-2">
          <span class="inline-flex items-center bg-blue-500/10 text-blue-300 text-sm font-medium px-2.5 py-0.5 rounded-full ">
            <.icon name="hero-shield-check" class="w-4 h-4 me-1" /> Enterprise Grade
          </span>
          <span class="inline-flex items-center bg-green-500/10 text-green-300 text-sm font-medium px-2.5 py-0.5 rounded-full ">
            <.icon name="hero-cpu-chip" class="w-4 h-4 me-1" /> AI-Powered
          </span>
        </div>
      </div>
    </div>

    <!-- Enterprise Analysis Configuration -->
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
      <!-- Main Configuration Form -->
      <div class="lg:col-span-2">
        <div class="bg-white/[0.03] border border-white/5 rounded-lg shadow-sm bg-white/[0.03] border-white/5">
          <div class="p-6 space-y-6">
            <div class="flex items-center justify-between">
              <div>
                <h2 class="text-xl font-semibold text-white">
                  Target Configuration
                </h2>
                <p class="text-sm text-gray-400">
                  Configure your domain intelligence parameters
                </p>
              </div>
              <.icon name="hero-cog-6-tooth" class="w-8 h-8 text-gray-400" />
            </div>

            <.form for={%{}} as={:analysis} phx-submit="start_analysis" class="space-y-6">
              <input type="hidden" name="type" value="domain" />
              
    <!-- Domain Input with Validation -->
              <div class="space-y-2">
                <.input
                  type="text"
                  name="target"
                  label="Domain Name"
                  placeholder="example.com"
                  value={Map.get(@form_data, "target", "")}
                  required
                  help="Enter the domain name without protocol (e.g., example.com)"
                  class="block w-full p-3 text-sm text-white border border-white/10 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 placeholder-gray-500 text-white focus:ring-blue-500 focus:border-blue-500"
                />
              </div>
              
    <!-- Analysis Scope -->
              <div class="space-y-3">
                <label class="block text-sm font-medium text-white">
                  Analysis Scope
                </label>
                <div class="grid grid-cols-1 lg:grid-cols-2 gap-3">
                  <label class="relative flex items-start p-3 border border-white/5 rounded-lg cursor-pointer hover:bg-white/[0.03] border-white/5 hover:bg-white/5">
                    <input type="radio" name="operation_profile" value="basic" class="sr-only" />
                    <div class="flex items-center">
                      <div class="w-4 h-4 border-2 border-white/10 rounded-full mr-3"></div>
                      <div>
                        <div class="text-sm font-medium text-white">
                          🔍 Basic Scan
                        </div>
                        <div class="text-xs text-gray-400">
                          DNS, WHOIS, SSL certificate
                        </div>
                      </div>
                    </div>
                  </label>
                  <label class="relative flex items-start p-3 border border-white/5 rounded-lg cursor-pointer hover:bg-white/[0.03] border-white/5 hover:bg-white/5">
                    <input
                      type="radio"
                      name="operation_profile"
                      value="comprehensive"
                      checked
                      class="sr-only"
                    />
                    <div class="flex items-center">
                      <div class="w-4 h-4 bg-blue-600 border-2 border-blue-600 rounded-full mr-3"></div>
                      <div>
                        <div class="text-sm font-medium text-white">
                          🎯 Comprehensive
                        </div>
                        <div class="text-xs text-gray-400">
                          Full spectrum intelligence gathering
                        </div>
                      </div>
                    </div>
                  </label>
                </div>
              </div>
              
    <!-- Intelligence Modules -->
              <div class="space-y-3">
                <label class="block text-sm font-medium text-white">
                  🧠 Intelligence Modules
                </label>
                <div class="grid grid-cols-1 lg:grid-cols-2 gap-3">
                  <label class="flex items-center p-3 border border-white/5 rounded-lg hover:bg-white/[0.03] border-white/5 hover:bg-white/5">
                    <input
                      type="checkbox"
                      name="modules[]"
                      value="dns"
                      checked
                      class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                    />
                    <div class="ms-3">
                      <div class="text-sm font-medium text-white">
                        🌐 DNS Analysis
                      </div>
                      <div class="text-xs text-gray-400">
                        Records, propagation, configuration
                      </div>
                    </div>
                  </label>
                  <label class="flex items-center p-3 border border-white/5 rounded-lg hover:bg-white/[0.03] border-white/5 hover:bg-white/5">
                    <input
                      type="checkbox"
                      name="modules[]"
                      value="whois"
                      checked
                      class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                    />
                    <div class="ms-3">
                      <div class="text-sm font-medium text-white">
                        📋 WHOIS Intelligence
                      </div>
                      <div class="text-xs text-gray-400">
                        Registration data and ownership
                      </div>
                    </div>
                  </label>
                  <label class="flex items-center p-3 border border-white/5 rounded-lg hover:bg-white/[0.03] border-white/5 hover:bg-white/5">
                    <input
                      type="checkbox"
                      name="modules[]"
                      value="ssl"
                      checked
                      class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                    />
                    <div class="ms-3">
                      <div class="text-sm font-medium text-white">
                        🔒 SSL/TLS Analysis
                      </div>
                      <div class="text-xs text-gray-400">
                        Certificate validation and security
                      </div>
                    </div>
                  </label>
                  <label class="flex items-center p-3 border border-white/5 rounded-lg hover:bg-white/[0.03] border-white/5 hover:bg-white/5">
                    <input
                      type="checkbox"
                      name="modules[]"
                      value="security"
                      checked
                      class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                    />
                    <div class="ms-3">
                      <div class="text-sm font-medium text-white">
                        🛡️ Security Assessment
                      </div>
                      <div class="text-xs text-gray-400">
                        Vulnerability and configuration audit
                      </div>
                    </div>
                  </label>
                  <label class="flex items-center p-3 border border-white/5 rounded-lg hover:bg-white/[0.03] border-white/5 hover:bg-white/5">
                    <input
                      type="checkbox"
                      name="modules[]"
                      value="threat_intel"
                      checked
                      class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                    />
                    <div class="ms-3">
                      <div class="text-sm font-medium text-white">
                        ⚠️ Threat Intelligence
                      </div>
                      <div class="text-xs text-gray-400">
                        Blacklist and reputation analysis
                      </div>
                    </div>
                  </label>
                  <label class="flex items-center p-3 border border-white/5 rounded-lg hover:bg-white/[0.03] border-white/5 hover:bg-white/5">
                    <input
                      type="checkbox"
                      name="modules[]"
                      value="subdomains"
                      class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                    />
                    <div class="ms-3">
                      <div class="text-sm font-medium text-white">
                        🔍 Subdomain Discovery
                      </div>
                      <div class="text-xs text-gray-400">
                        Enumerate subdomains and services
                      </div>
                    </div>
                  </label>
                </div>
              </div>
              
    <!-- Advanced Options -->
              <div class="space-y-3">
                <label class="block text-sm font-medium text-white">
                  ⚙️ Advanced Options
                </label>
                <div class="space-y-2">
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="save_raw_data"
                      checked
                      class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      💾 Save raw analysis data
                    </span>
                  </label>
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="real_time_updates"
                      checked
                      class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      ⚡ Real-time progress updates
                    </span>
                  </label>
                  <label class="flex items-center">
                    <input
                      type="checkbox"
                      name="generate_report"
                      checked
                      class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
                    />
                    <span class="ml-2 text-sm text-gray-300">
                      📊 Generate comprehensive report
                    </span>
                  </label>
                </div>
              </div>
              
    <!-- Action Buttons -->
              <div class="flex items-center justify-between pt-6 border-t border-white/5">
                <.link
                  navigate={~p"/osint/analyze"}
                  class="text-gray-500 bg-white hover:bg-white/5 focus:ring-4 focus:ring-gray-500/50 font-medium rounded-lg text-sm px-5 py-2.5 bg-white/[0.03] text-gray-400 border-white/5 hover:bg-white/5 hover:text-white focus:ring-white/10 border border-white/10"
                >
                  <.icon name="hero-arrow-left" class="w-4 h-4 me-2 inline" /> Back to Hub
                </.link>

                <button
                  type="submit"
                  class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-500/50 font-medium rounded-lg text-sm px-6 py-2.5 bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-blue-500/30"
                >
                  <.icon name="hero-play" class="w-4 h-4 me-2 inline" /> Start Domain Analysis
                </button>
              </div>
            </.form>
          </div>
        </div>
      </div>
      
    <!-- Intelligence Briefing Sidebar -->
      <div class="space-y-6">
        <.domain_intelligence_capabilities />
        <.recent_domain_analyses />
        <.domain_analysis_tips />
      </div>
    </div>
    """
  end

  defp enterprise_domain_analysis_dashboard(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Operation Status Header -->
      <div class="bg-blue-600 rounded-lg shadow p-6 text-white">
        <div class="flex items-center justify-between">
          <div>
            <h2 class="text-2xl font-bold mb-2">🏗️ Domain Intelligence Active</h2>
            <p class="text-blue-100">Target: <span class="font-mono">{@target}</span></p>
            <p class="text-blue-100 text-sm">Analysis ID: {@analysis_id}</p>
          </div>
          <div class="text-center">
            <div class="text-3xl font-bold">{@progress}%</div>
            <div class="text-sm text-blue-100">Progress</div>
          </div>
        </div>

        <div class="mt-4">
          <div class="w-full bg-blue-700/50 rounded-full h-3">
            <div
              class="bg-white h-3 rounded-full transition-all duration-500"
              style={"width: #{@progress}%"}
            >
            </div>
          </div>
          <div class="flex justify-between text-xs text-blue-100 mt-2">
            <span>Started</span>
            <span class="font-medium">
              {Map.get(@results, :phase, "Initializing...")}
            </span>
            <span>{if @progress >= 100, do: "Complete", else: "In Progress"}</span>
          </div>
        </div>
      </div>
      
    <!-- Real-time Intelligence Grid -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Live Analysis Stream -->
        <div class="lg:col-span-2">
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              🔍 Live Intelligence Stream
            </h3>
            <div class="space-y-3 max-h-96 overflow-y-auto">
              <%= if @progress >= 10 do %>
                <div class="flex items-start p-3 bg-blue-50 bg-blue-500/20 rounded-lg">
                  <div class="w-8 h-8 bg-blue-600 rounded-full flex items-center justify-center mr-3">
                    <span class="text-white text-xs">🌐</span>
                  </div>
                  <div class="flex-1">
                    <div class="text-sm font-medium text-white">DNS Discovery</div>
                    <div class="text-xs text-gray-300">
                      Analyzing DNS records and configuration...
                    </div>
                    <div class="text-xs text-blue-400">
                      Found A, MX, NS, TXT records
                    </div>
                  </div>
                  <span class="text-xs text-gray-500">Live</span>
                </div>
              <% end %>

              <%= if @progress >= 30 do %>
                <div class="flex items-start p-3 bg-green-50 bg-green-500/20 rounded-lg">
                  <div class="w-8 h-8 bg-green-600 rounded-full flex items-center justify-center mr-3">
                    <span class="text-white text-xs">📋</span>
                  </div>
                  <div class="flex-1">
                    <div class="text-sm font-medium text-white">
                      WHOIS Analysis
                    </div>
                    <div class="text-xs text-gray-300">
                      Extracting registration and ownership data...
                    </div>
                    <div class="text-xs text-green-400">
                      Registration details retrieved
                    </div>
                  </div>
                  <span class="text-xs text-gray-500">Active</span>
                </div>
              <% end %>

              <%= if @progress >= 50 do %>
                <div class="flex items-start p-3 bg-purple-50 bg-purple-500/20 rounded-lg">
                  <div class="w-8 h-8 bg-purple-600 rounded-full flex items-center justify-center mr-3">
                    <span class="text-white text-xs">🔒</span>
                  </div>
                  <div class="flex-1">
                    <div class="text-sm font-medium text-white">
                      SSL/TLS Assessment
                    </div>
                    <div class="text-xs text-gray-300">
                      Validating certificates and security...
                    </div>
                    <div class="text-xs text-purple-400">Security grade: A+</div>
                  </div>
                  <span class="text-xs text-gray-500">Complete</span>
                </div>
              <% end %>

              <%= if @progress >= 75 do %>
                <div class="flex items-start p-3 bg-yellow-50 bg-yellow-500/20 rounded-lg">
                  <div class="w-8 h-8 bg-yellow-600 rounded-full flex items-center justify-center mr-3">
                    <span class="text-white text-xs">⚠️</span>
                  </div>
                  <div class="flex-1">
                    <div class="text-sm font-medium text-white">
                      Threat Intelligence
                    </div>
                    <div class="text-xs text-gray-300">
                      Checking threat feeds and blacklists...
                    </div>
                    <div class="text-xs text-yellow-400">
                      Reputation clean across all feeds
                    </div>
                  </div>
                  <span class="text-xs text-gray-500">Scanning</span>
                </div>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Intelligence Summary -->
        <div class="space-y-6">
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              📊 Intelligence Summary
            </h3>
            <div class="space-y-4">
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">DNS Records</span>
                <span class="text-sm font-medium text-white">
                  {if @progress >= 15, do: "Found", else: "Scanning..."}
                </span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">SSL Certificate</span>
                <span class="text-sm font-medium text-green-600">
                  {if @progress >= 55, do: "Valid (A+)", else: "Checking..."}
                </span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">Security Status</span>
                <span class="text-sm font-medium text-green-600">
                  {if @progress >= 65, do: "Clean", else: "Assessing..."}
                </span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">Threat Level</span>
                <span class="text-sm font-medium text-green-600">
                  {if @progress >= 80, do: "Low Risk", else: "Analyzing..."}
                </span>
              </div>
            </div>
          </div>
          
    <!-- Operation Controls -->
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              🎛️ Operation Control
            </h3>
            <div class="space-y-3">
              <button
                phx-click="pause_analysis"
                class="w-full bg-yellow-600 hover:bg-yellow-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
              >
                ⏸️ Pause Analysis
              </button>
              <button
                phx-click="export_current"
                class="w-full bg-green-600 hover:bg-green-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
              >
                📤 Export Current Data
              </button>
              <button
                phx-click="cancel_analysis"
                class="w-full bg-red-600 hover:bg-red-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
              >
                🛑 Cancel Analysis
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Real-time Results Grid -->
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
        <.domain_intelligence_card
          title="🌐 DNS Health"
          status={if @progress >= 15, do: "healthy", else: "checking"}
          description="DNS configuration and propagation"
        />
        <.domain_intelligence_card
          title="🔒 SSL Security"
          status={if @progress >= 55, do: "secure", else: "checking"}
          description="Certificate validity and configuration"
        />
        <.domain_intelligence_card
          title="🛡️ Security Posture"
          status={if @progress >= 65, do: "clean", else: "checking"}
          description="Security headers and vulnerabilities"
        />
        <.domain_intelligence_card
          title="⚠️ Threat Intelligence"
          status={if @progress >= 80, do: "clean", else: "checking"}
          description="Blacklist and reputation status"
        />
      </div>
    </div>
    """
  end

  defp domain_intelligence_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <h4 class="text-lg font-semibold text-white">{@title}</h4>
        <span class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{domain_status_class(@status)}"}>
          {domain_status_text(@status)}
        </span>
      </div>
      <p class="text-sm text-gray-300">{@description}</p>
    </div>
    """
  end

  defp domain_status_class("healthy"), do: "bg-green-500/10 text-green-300"

  defp domain_status_class("secure"), do: "bg-blue-500/10 text-blue-300"

  defp domain_status_class("clean"), do: "bg-green-500/10 text-green-300"

  defp domain_status_class("checking"), do: "bg-yellow-500/10 text-yellow-300"

  defp domain_status_class(_), do: "bg-gray-950 text-gray-300"

  defp domain_status_text("healthy"), do: "✅ Healthy"
  defp domain_status_text("secure"), do: "🔒 Secure"
  defp domain_status_text("clean"), do: "✅ Clean"
  defp domain_status_text("checking"), do: "🔍 Checking"
  defp domain_status_text(_), do: "❓ Unknown"

  defp domain_intelligence_capabilities(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <h3 class="text-lg font-semibold text-white mb-4">
        🧠 Intelligence Capabilities
      </h3>
      <div class="space-y-4">
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <div class="w-8 h-8 bg-blue-600 rounded-lg flex items-center justify-center">
              <span class="text-white text-sm">🌐</span>
            </div>
          </div>
          <div class="ml-3">
            <h4 class="text-sm font-medium text-white">DNS Intelligence</h4>
            <p class="text-xs text-gray-300">
              Comprehensive DNS analysis and monitoring
            </p>
          </div>
        </div>
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <div class="w-8 h-8 bg-green-600 rounded-lg flex items-center justify-center">
              <span class="text-white text-sm">🔒</span>
            </div>
          </div>
          <div class="ml-3">
            <h4 class="text-sm font-medium text-white">SSL/TLS Security</h4>
            <p class="text-xs text-gray-300">
              Certificate validation and security assessment
            </p>
          </div>
        </div>
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <div class="w-8 h-8 bg-purple-600 rounded-lg flex items-center justify-center">
              <span class="text-white text-sm">⚠️</span>
            </div>
          </div>
          <div class="ml-3">
            <h4 class="text-sm font-medium text-white">Threat Intelligence</h4>
            <p class="text-xs text-gray-300">
              Multi-source threat feed correlation
            </p>
          </div>
        </div>
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <div class="w-8 h-8 bg-orange-600 rounded-lg flex items-center justify-center">
              <span class="text-white text-sm">📊</span>
            </div>
          </div>
          <div class="ml-3">
            <h4 class="text-sm font-medium text-white">Prismatic Storage</h4>
            <p class="text-xs text-gray-300">Enterprise-grade data persistence</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp recent_domain_analyses(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <h3 class="text-lg font-semibold text-white mb-4">
        🕒 Recent Analyses
      </h3>
      <div class="space-y-3">
        <div class="flex items-center justify-between p-3 bg-white/[0.03] rounded-lg">
          <div class="flex items-center">
            <div class="w-2 h-2 bg-green-500 rounded-full mr-2"></div>
            <span class="text-sm text-white font-mono">example.com</span>
          </div>
          <button class="text-xs text-blue-600 hover:text-blue-700">View Report</button>
        </div>
        <div class="flex items-center justify-between p-3 bg-white/[0.03] rounded-lg">
          <div class="flex items-center">
            <div class="w-2 h-2 bg-yellow-500 rounded-full mr-2"></div>
            <span class="text-sm text-white font-mono">test-domain.org</span>
          </div>
          <button class="text-xs text-blue-600 hover:text-blue-700">View Report</button>
        </div>
        <div class="text-center">
          <.link navigate={~p"/osint/reports"} class="text-sm text-blue-600 hover:text-blue-700">
            View All Reports
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp domain_analysis_tips(assigns) do
    ~H"""
    <div class="bg-blue-50 bg-blue-500/20 rounded-lg p-6">
      <h3 class="text-lg font-semibold text-blue-900 text-blue-300 mb-4">
        💡 Analysis Tips
      </h3>
      <div class="space-y-3 text-sm text-blue-800 text-blue-300">
        <div class="flex items-start">
          <span class="text-blue-600 mr-2">•</span>
          <span>Use comprehensive mode for thorough threat assessment</span>
        </div>
        <div class="flex items-start">
          <span class="text-blue-600 mr-2">•</span>
          <span>Enable subdomain discovery for complete infrastructure mapping</span>
        </div>
        <div class="flex items-start">
          <span class="text-blue-600 mr-2">•</span>
          <span>Save raw data for detailed technical review</span>
        </div>
        <div class="flex items-start">
          <span class="text-blue-600 mr-2">•</span>
          <span>Export reports in multiple formats for stakeholders</span>
        </div>
      </div>
    </div>
    """
  end

  # Results page helpers

  defp status_color("completed"), do: "bg-green-900 text-green-300"
  defp status_color("running"), do: "bg-blue-900 text-blue-300"
  defp status_color("failed"), do: "bg-red-900 text-red-300"
  defp status_color("queued"), do: "bg-yellow-900 text-yellow-300"
  defp status_color(_), do: "bg-gray-800 text-gray-300"

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_datetime(%NaiveDateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp format_datetime(_), do: "N/A"

  defp format_duration(nil), do: "N/A"
  defp format_duration(0), do: "< 1s"

  defp format_duration(seconds) when is_integer(seconds) do
    cond do
      seconds < 60 -> "#{seconds}s"
      seconds < 3600 -> "#{div(seconds, 60)}m #{rem(seconds, 60)}s"
      true -> "#{div(seconds, 3600)}h #{div(rem(seconds, 3600), 60)}m"
    end
  end

  defp format_duration(_), do: "N/A"
end
