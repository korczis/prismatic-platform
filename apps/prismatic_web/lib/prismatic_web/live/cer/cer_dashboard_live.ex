defmodule PrismaticWeb.CerDashboardLive do
  @moduledoc """
  CER Compliance Dashboard with real-time monitoring.

  ## Features

  - **Overview**: Compliance metrics, risk distribution, recent alerts
  - **Screening**: Employee screening results, batch operations
  - **Vetting**: Supplier vetting status, due diligence tracking
  - **Risk**: Risk assessment visualization, epistemic decision tree
  - **Monitoring**: Active monitors, alert history, detection latency

  ## Tabs

  1. **Overview** - Compliance dashboard with key metrics
  2. **Screening** - Employee screening management
  3. **Vetting** - Supplier vetting tracking
  4. **Risk** - Risk assessment visualization
  5. **Monitoring** - Continuous monitoring status

  ## Real-Time Updates

  Dashboard subscribes to:
  - `cer:metrics` - Dashboard metrics updates
  - `cer:alerts` - New alert notifications
  - `cer:screening` - Screening completion events
  - `cer:vetting` - Vetting completion events

  ## Usage

  Navigate to: `/cer/dashboard`
  """

  use PrismaticWeb, :live_view

  alias PrismaticCer.Reports

  require Logger

  # 30 seconds refresh interval
  @update_interval 30_000

  @impl true
  def mount(_params, _session, socket) do
    # Initialize with default data immediately (no loading state)
    socket =
      socket
      |> assign(:page_title, "CER Compliance Dashboard")
      |> assign(:active_tab, "overview")
      |> assign(:time_range, :last_24h)
      |> assign(:locale, "cs")
      |> assign(:loading, false)
      |> assign(:error, nil)
      |> assign(:metrics, default_metrics())
      |> assign(:alerts, [])
      |> assign(:screenings, [])
      |> assign(:vettings, [])
      |> assign(:monitors, [])
      |> assign(:last_vetting, nil)
      |> assign(:last_screening, nil)
      |> assign(:show_screening_modal, false)
      |> assign(:show_vetting_modal, false)
      |> assign(:selected_screening, nil)
      |> assign(:selected_vetting, nil)
      |> assign(:vetting_loading, false)
      |> assign(:vetting_error, nil)
      |> assign(:last_vetting_id, nil)

    if connected?(socket) do
      # Subscribe to CER real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cer:metrics")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cer:alerts")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cer:screening")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cer:vetting")

      # Schedule periodic refresh
      Process.send_after(self(), :refresh_data, @update_interval)

      # Load real data after connection
      {:ok, load_dashboard_data(socket)}
    else
      {:ok, socket}
    end
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "overview")

    socket =
      socket
      |> assign(:active_tab, tab)
      |> load_tab_data(tab)

    {:noreply, socket}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/cer?tab=#{tab}")}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_dashboard_data()

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_language", _params, socket) do
    new_locale = if socket.assigns.locale == "cs", do: "en", else: "cs"
    {:noreply, assign(socket, :locale, new_locale)}
  end

  @impl true
  def handle_event("screen_employee", %{"name" => name} = params, socket) do
    # Parse mode from form (default to :detailed for backward compatibility)
    mode =
      case params["mode"] do
        "minimal" -> :minimal
        "detailed" -> :detailed
        _ -> :detailed
      end

    screening_params = %{
      name: name,
      birth_date: parse_date(params["birth_date"]),
      position: params["position"],
      mode: mode
    }

    case PrismaticCer.screen_employee(screening_params) do
      {:ok, result} ->
        socket =
          socket
          |> assign(:last_screening, result)
          |> put_flash(:info, "Screening complete: #{result.risk_level} risk")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Screening failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("show_screening_detail", %{"screening_id" => screening_id}, socket) do
    # Load detailed screening from cache
    case PrismaticCer.Screening.get_screening_by_id(screening_id) do
      {:ok, screening_detail} ->
        socket =
          socket
          |> assign(:selected_screening, screening_detail)
          |> assign(:show_screening_modal, true)

        {:noreply, socket}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Screening detail not found")}
    end
  end

  @impl true
  def handle_event("show_vetting_detail", %{"vetting_id" => vetting_id}, socket) do
    Logger.info("🔍 Attempting to show vetting detail for ID: #{vetting_id}")

    # P0-3 FIX: Check existence BEFORE opening modal to prevent ghost VET hangs
    case PrismaticCer.Vetting.get_vetting_by_id(vetting_id) do
      {:ok, vetting} ->
        # VET exists, show modal immediately with data (no async needed)
        Logger.info("✅ VET found: #{vetting_id}")

        socket =
          socket
          |> assign(:vetting_loading, false)
          |> assign(:show_vetting_modal, true)
          |> assign(:selected_vetting, vetting)
          |> assign(:vetting_error, nil)
          |> assign(:last_vetting_id, vetting_id)

        {:noreply, socket}

      {:error, :not_found} ->
        # VET doesn't exist - show flash error, DON'T open modal
        Logger.warning("⚠️  Ghost VET blocked - ID does not exist: #{vetting_id}")

        socket =
          socket
          |> put_flash(:error, "Vetting case #{vetting_id} not found")
          |> assign(:show_vetting_modal, false)
          |> assign(:vetting_error, nil)

        {:noreply, socket}

      {:error, reason} ->
        # Other error - show modal with error message
        Logger.error("❌ Error checking VET #{vetting_id}: #{inspect(reason)}")

        socket =
          socket
          |> assign(:vetting_loading, false)
          |> assign(:show_vetting_modal, true)
          |> assign(:selected_vetting, nil)
          |> assign(:vetting_error, "Unable to load vetting details: #{inspect(reason)}")
          |> put_flash(:error, "Error loading vetting details")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("close_modal", _params, socket) do
    socket =
      socket
      |> assign(:show_screening_modal, false)
      |> assign(:show_vetting_modal, false)
      |> assign(:selected_screening, nil)
      |> assign(:selected_vetting, nil)
      |> assign(:vetting_error, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_event("retry_vetting_load", _params, socket) do
    # Retry loading the last vetting with error state reset
    vetting_id = socket.assigns[:last_vetting_id]

    if vetting_id do
      Logger.info("🔄 Retrying vetting load for ID: #{vetting_id}")

      socket =
        socket
        |> assign(:vetting_loading, true)
        |> assign(:vetting_error, nil)
        |> assign(:selected_vetting, nil)

      # Load vetting data asynchronously with retry
      send(self(), {:load_vetting_detail, vetting_id})

      {:noreply, socket}
    else
      {:noreply, put_flash(socket, :error, "No vetting ID to retry")}
    end
  end

  @impl true
  def handle_event("vet_supplier", %{"ico" => ico} = params, socket) do
    # TACTICAL: Simplified vetting - depth parameter ignored
    opts = [
      include_subsidiaries: params["include_subsidiaries"] == "true"
    ]

    case PrismaticCer.vet_supplier(ico, opts) do
      {:ok, result} ->
        # Reload vettings list from cache to include the new result
        vettings = PrismaticCer.Vetting.list_recent_vettings(limit: 20)

        socket =
          socket
          |> assign(:last_vetting, result)
          |> assign(:vettings, vettings)
          |> put_flash(:info, "Vetting complete: #{result.risk_level} risk")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Vetting failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("revet_supplier", %{"ico" => ico} = params, socket) do
    # Force refresh to bypass cache and recalculate with latest algorithm
    # TACTICAL: Simplified vetting - depth parameter ignored
    opts = [
      include_subsidiaries: params["include_subsidiaries"] == "true",
      force_refresh: true
    ]

    case PrismaticCer.vet_supplier(ico, opts) do
      {:ok, result} ->
        # Reload vettings list from cache to include the new result
        vettings = PrismaticCer.Vetting.list_recent_vettings(limit: 20)

        socket =
          socket
          |> assign(:last_vetting, result)
          |> assign(:vettings, vettings)
          |> put_flash(:info, "Re-vetting complete: #{result.risk_level} risk")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Re-vetting failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("revet_all", _params, socket) do
    # Get all recent vettings and re-vet them with force_refresh
    vettings = socket.assigns[:vettings] || []

    results =
      Enum.map(vettings, fn vetting ->
        ico = vetting.ico
        # TACTICAL: Simplified vetting - always comprehensive

        opts = [force_refresh: true]

        case PrismaticCer.vet_supplier(ico, opts) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, ico, reason}
        end
      end)

    # Count successes and failures
    successes = Enum.count(results, fn r -> match?({:ok, _}, r) end)
    failures = Enum.count(results, fn r -> match?({:error, _, _}, r) end)

    # Reload vettings list with updated results
    updated_vettings = PrismaticCer.Vetting.list_recent_vettings(limit: 20)

    socket =
      socket
      |> assign(:vettings, updated_vettings)
      |> put_flash(:info, "Re-vetting complete: #{successes} succeeded, #{failures} failed")

    {:noreply, socket}
  end

  @impl true
  def handle_event("start_monitoring", %{"entity_id" => entity_id} = params, socket) do
    opts = [
      alert_threshold: String.to_existing_atom(params["threshold"] || "medium"),
      check_interval: String.to_integer(params["interval"] || "60"),
      webhook_url: params["webhook_url"]
    ]

    case PrismaticCer.start_monitoring(entity_id, opts) do
      {:ok, monitor_id} ->
        socket =
          socket
          |> load_tab_data("monitoring")
          |> put_flash(:info, "Monitoring started: #{monitor_id}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start monitoring: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("stop_monitoring", %{"monitor_id" => monitor_id}, socket) do
    case PrismaticCer.stop_monitoring(monitor_id) do
      :ok ->
        socket =
          socket
          |> load_tab_data("monitoring")
          |> put_flash(:info, "Monitoring stopped")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to stop monitoring: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("generate_report", %{"entity_id" => entity_id, "type" => type} = params, socket) do
    report_type = String.to_existing_atom(type)

    opts = [
      format: String.to_existing_atom(params["format"] || "html")
    ]

    case PrismaticCer.generate_report(entity_id, report_type, opts) do
      {:ok, report} ->
        {:noreply, put_flash(socket, :info, "Report generated: #{report.path}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Report failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    # Schedule next refresh
    Process.send_after(self(), :refresh_data, @update_interval)

    socket = load_dashboard_data(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:cer_metrics, metrics}, socket) do
    {:noreply, assign(socket, :metrics, metrics)}
  end

  @impl true
  def handle_info({:cer_alert, alert}, socket) do
    alerts = Enum.take([alert | socket.assigns[:alerts] || []], 50)

    socket =
      socket
      |> assign(:alerts, alerts)
      |> put_flash(:warning, "New alert: #{alert.message}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:screening_complete, result}, socket) do
    {:noreply, assign(socket, :last_screening, result)}
  end

  @impl true
  def handle_info({:vetting_complete, result}, socket) do
    {:noreply, assign(socket, :last_vetting, result)}
  end

  @impl true
  def handle_info({:load_vetting_detail, vetting_id}, socket) do
    # ARCHER SUPREME: Ultra-defensive VET loading with crash protection
    Logger.info("🏹 ARCHER: Loading vetting detail for ID: #{vetting_id}")

    socket =
      try do
        # Wrap entire operation in try-catch to prevent ANY crash
        case PrismaticCer.Vetting.get_vetting_by_id(vetting_id) do
          {:ok, vetting_detail} ->
            Logger.info("✅ Vetting detail loaded successfully for #{vetting_id}")
            Logger.debug("VET data loaded: ICO=#{vetting_detail.ico}, Risk=#{vetting_detail.risk_level}")

            socket
            |> assign(:selected_vetting, vetting_detail)
            |> assign(:vetting_loading, false)
            |> assign(:show_vetting_modal, true)
            |> assign(:vetting_error, nil)

          # Don't show flash for successful load - it's expected

          {:error, :timeout} ->
            Logger.warning("⏱️  Timeout loading vetting detail for ID: #{vetting_id}")
            # TACTICAL: On timeout, try one more time with direct database query
            Logger.info("🔄 Attempting direct database query for #{vetting_id}")

            # Try direct query as fallback
            case direct_vetting_query(vetting_id) do
              {:ok, vetting_detail} ->
                Logger.info("✅ Direct query successful for #{vetting_id}")

                socket
                |> assign(:selected_vetting, vetting_detail)
                |> assign(:vetting_loading, false)
                |> assign(:show_vetting_modal, true)
                |> assign(:vetting_error, nil)

              _ ->
                # Still failed, show error
                socket
                |> assign(:vetting_loading, false)
                |> assign(:show_vetting_modal, true)
                |> assign(:selected_vetting, nil)
                |> assign(
                  :vetting_error,
                  "Loading timeout. The vetting data may be very large. Try refreshing the page."
                )
            end

          {:error, :not_found} ->
            # ARCHER SUPREME FIX: Enhanced phantom VET handling for VET-20251207-915696
            Logger.warning("❌ ARCHER: Phantom VET detected - ID: #{vetting_id}")

            # Provide detailed user-friendly error message
            error_msg =
              if socket.assigns[:locale] == "cs" do
                """
                Případ prověření #{vetting_id} nebyl nalezen v databázi.

                Toto ID bylo vygenerováno, ale proces prověření nebyl dokončen.
                Zkuste prosím provést nové prověření společnosti.
                """
              else
                """
                Vetting case #{vetting_id} was not found in the database.

                This ID was generated but the vetting process was not completed.
                Please try conducting a new vetting for the company.
                """
              end

            # Keep modal open with error message instead of crashing
            socket
            |> assign(:vetting_loading, false)
            |> assign(:show_vetting_modal, true)
            |> assign(:selected_vetting, nil)
            |> assign(:vetting_error, error_msg)
            |> put_flash(:error, "VET #{vetting_id} does not exist in the system")

          {:error, reason} ->
            Logger.error("❌ Error loading vetting for ID: #{vetting_id}, reason: #{inspect(reason)}")
            # Keep modal open but show error
            socket
            |> assign(:vetting_loading, false)
            |> assign(:show_vetting_modal, true)
            |> assign(:selected_vetting, nil)
            |> assign(:vetting_error, "Unable to load vetting details. Please try again.")
        end
      rescue
        exception ->
          # ARCHER SUPREME: Ultimate safety net - catch ANY crash and prevent modal failure
          Logger.error("💥 ARCHER: Critical error caught for VET #{vetting_id}: #{inspect(exception)}")
          Logger.error("Stacktrace: #{Exception.format_stacktrace()}")

          # Safely close modal and show user-friendly error
          socket
          |> assign(:vetting_loading, false)
          # Close modal on critical error
          |> assign(:show_vetting_modal, false)
          |> assign(:selected_vetting, nil)
          |> assign(:vetting_error, nil)
          |> put_flash(:error, "Unable to load vetting details. Please refresh the page and try again.")
      end

    {:noreply, socket}
  end

  # TACTICAL: Direct database query fallback for timeout scenarios
  defp direct_vetting_query(vetting_id) do
    # Use the Vetting module's internal functionality instead
    # This avoids direct Repo access from Web layer
    fn ->
      PrismaticCer.Vetting.get_vetting_by_id(vetting_id)
    end
    |> Task.async()
    |> Task.await(20_000)
  rescue
    e ->
      Logger.error("Direct query failed: #{inspect(e)}")
      {:error, :query_failed}
  end

  ## Private Functions

  defp load_dashboard_data(socket) do
    # Get current tab to load tab-specific data
    active_tab = socket.assigns[:active_tab] || "overview"

    case PrismaticCer.get_dashboard_metrics() do
      {:ok, metrics} ->
        socket
        |> assign(:metrics, metrics)
        |> assign(:loading, false)
        |> assign(:error, nil)
        |> load_tab_data(active_tab)

      {:error, reason} ->
        Logger.error("[CerDashboard] Failed to load metrics: #{inspect(reason)}")

        socket
        |> assign(:metrics, default_metrics())
        |> assign(:loading, false)
        |> assign(:error, "Failed to load dashboard data")
    end
  end

  defp load_tab_data(socket, "overview") do
    # Overview tab doesn't need vettings - just metrics and alerts
    socket
  end

  defp load_tab_data(socket, "screening") do
    # Load recent screenings from cache
    screenings = PrismaticCer.Screening.list_recent_screenings(limit: 20)
    assign(socket, :screenings, screenings)
  end

  defp load_tab_data(socket, "vetting") do
    # ARCHER SUPREME FIX v2: Use ATOM comparison (audit_type is Ecto.Enum stored as atom)
    # Bug was: comparing atom :supplier_vetting with string "supplier_vetting" = never matches!
    # P0-3 FIX: Added defensive filtering to exclude non-existent VETs from display
    vettings =
      try do
        [limit: 100, order_by: :inserted_at]
        |> Reports.list_reports()
        # ATOM comparison!
        |> Enum.filter(&(&1.audit_type == :supplier_vetting))
        |> Enum.map(&convert_report_to_vetting/1)
        # P0-3: Defensive filter - only show VETs that actually exist in database
        |> filter_existing_vettings()
      rescue
        _ -> []
      end

    assign(socket, :vettings, vettings)
  end

  defp load_tab_data(socket, "risk") do
    # Load risk assessments - placeholder for future implementation
    socket
  end

  defp load_tab_data(socket, "monitoring") do
    # Load active monitors from real backend
    {:ok, monitors} = PrismaticCer.Monitoring.list_monitors()
    assign(socket, :monitors, monitors)
  end

  defp load_tab_data(socket, _), do: socket

  # Helper function to convert database Report struct to vetting display format
  defp convert_report_to_vetting(%PrismaticCer.Report{} = report) do
    # Extract metadata fields using the Report schema's helper
    metrics = PrismaticCer.Report.extract_metrics(report)

    %{
      id: report.case_id,
      ico: report.ico,
      risk_level: metrics.risk_level || :unknown,
      risk_score: metrics.risk_score || 0.0,
      compliant: metrics.compliant || false,
      company_name: metrics.company_name || "N/A",
      vetted_at: report.inserted_at,
      inserted_at: report.inserted_at,
      source: :database,
      audit_type: report.audit_type,
      depth: report.depth
    }
  end

  # P0-3 FIX: Filter out VETs that don't actually exist in database
  # Prevents ghost VET IDs from appearing in the list and being clicked
  defp filter_existing_vettings(vettings) do
    Enum.filter(vettings, fn vetting ->
      case PrismaticCer.Vetting.get_vetting_by_id(vetting.id) do
        {:ok, _} ->
          true

        {:error, :not_found} ->
          Logger.warning("⚠️  Filtering out ghost VET from display: #{vetting.id}")
          false

        {:error, _reason} ->
          # Keep it if we get an error other than not_found (could be temporary)
          true
      end
    end)
  end

  defp default_metrics do
    %{
      total_entities: 0,
      compliance_rate: 0.0,
      risk_distribution: %{minimal: 0, low: 0, medium: 0, high: 0, critical: 0},
      screenings_today: 0,
      vettings_today: 0,
      active_monitors: 0,
      alerts_today: 0
    }
  end

  defp parse_date(nil), do: nil
  defp parse_date(""), do: nil

  defp parse_date(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp format_datetime(nil), do: "-"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%d.%m.%Y %H:%M")
  end

  defp format_datetime(other), do: to_string(other)

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                {t(@locale, :dashboard_title)}
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                {t(@locale, :dashboard_subtitle)}
              </p>
            </div>
            <div class="flex items-center space-x-4">
              <!-- Language Toggle -->
              <button
                phx-click="toggle_language"
                class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M3 5h12M9 3v2m1.048 9.5A18.022 18.022 0 016.412 9m6.088 9h7M11 21l5-10 5 10M12.751 5C11.783 10.77 8.07 15.61 3 18.129"
                  />
                </svg>
                {if @locale == "cs", do: "English", else: "Čeština"}
              </button>
              <!-- Refresh Button -->
              <button
                phx-click="refresh"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                {t(@locale, :refresh)}
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="border-b border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="-mb-px flex space-x-8">
            <.tab_button tab="overview" active_tab={@active_tab} label={t(@locale, :tab_overview)} />
            <.tab_button tab="screening" active_tab={@active_tab} label={t(@locale, :tab_screening)} />
            <.tab_button tab="vetting" active_tab={@active_tab} label={t(@locale, :tab_vetting)} />
            <.tab_button tab="risk" active_tab={@active_tab} label={t(@locale, :tab_risk)} />
            <.tab_button tab="monitoring" active_tab={@active_tab} label={t(@locale, :tab_monitoring)} />
          </nav>
        </div>
      </div>
      
    <!-- Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @loading do %>
          <.loading_spinner locale={@locale} />
        <% else %>
          <%= case @active_tab do %>
            <% "overview" -> %>
              <.overview_tab metrics={@metrics} alerts={@alerts} locale={@locale} />
            <% "screening" -> %>
              <.screening_tab screenings={@screenings} last_screening={Map.get(assigns, :last_screening)} locale={@locale} />
            <% "vetting" -> %>
              <.vetting_tab vettings={@vettings} last_vetting={Map.get(assigns, :last_vetting)} locale={@locale} />
            <% "risk" -> %>
              <.risk_tab metrics={@metrics} locale={@locale} />
            <% "monitoring" -> %>
              <.monitoring_tab monitors={@monitors} alerts={@alerts} locale={@locale} />
            <% _ -> %>
              <.overview_tab metrics={@metrics} alerts={@alerts} locale={@locale} />
          <% end %>
        <% end %>
      </div>
    </div>

    <!-- Revolutionary Detail Modals -->
    <%= if @show_screening_modal and @selected_screening do %>
      <.screening_detail_modal screening={@selected_screening} locale={@locale} />
    <% end %>

    <%= if @show_vetting_modal do %>
      <%= if @vetting_loading do %>
        <.vetting_loading_modal locale={@locale} />
      <% else %>
        <%= if @vetting_error do %>
          <.vetting_error_modal error={@vetting_error} locale={@locale} />
        <% else %>
          <%= if @selected_vetting do %>
            <.vetting_detail_modal vetting={@selected_vetting} locale={@locale} />
          <% end %>
        <% end %>
      <% end %>
    <% end %>
    """
  end

  # Component: Tab Button
  defp tab_button(assigns) do
    active_class =
      if assigns.tab == assigns.active_tab do
        "border-blue-500 text-blue-600 dark:text-blue-400"
      else
        "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
      end

    assigns = assign(assigns, :class, active_class)

    ~H"""
    <button
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={"whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm #{@class}"}
    >
      {@label}
    </button>
    """
  end

  # Component: Loading Spinner
  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex items-center justify-center py-12">
      <svg
        class="animate-spin h-8 w-8 text-blue-600"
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
      <span class="ml-2 text-gray-600 dark:text-gray-400">{t(@locale, :loading)}</span>
    </div>
    """
  end

  # Component: Overview Tab
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Metrics Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.metric_card
          title={t(@locale, :total_entities)}
          value={@metrics.total_entities}
          icon="users"
          color="blue"
        />
        <.metric_card
          title={t(@locale, :compliance_rate)}
          value={"#{Float.round(@metrics.compliance_rate * 100, 1)}%"}
          icon="shield-check"
          color="green"
        />
        <.metric_card
          title={t(@locale, :active_monitors)}
          value={@metrics.active_monitors}
          icon="eye"
          color="purple"
        />
        <.metric_card
          title={t(@locale, :todays_alerts)}
          value={@metrics.alerts_today}
          icon="bell"
          color={if @metrics.alerts_today > 0, do: "red", else: "gray"}
        />
      </div>
      
    <!-- Risk Distribution -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :risk_distribution)}
        </h3>
        <div class="grid grid-cols-5 gap-4">
          <.risk_bar level={t(@locale, :minimal)} count={@metrics.risk_distribution.minimal} color="green" />
          <.risk_bar level={t(@locale, :low)} count={@metrics.risk_distribution.low} color="blue" />
          <.risk_bar level={t(@locale, :medium)} count={@metrics.risk_distribution.medium} color="yellow" />
          <.risk_bar level={t(@locale, :high)} count={@metrics.risk_distribution.high} color="orange" />
          <.risk_bar level={t(@locale, :critical)} count={@metrics.risk_distribution.critical} color="red" />
        </div>
      </div>
      
    <!-- Recent Alerts -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :recent_alerts)}
        </h3>
        <%= if @alerts == [] do %>
          <p class="text-gray-500 dark:text-gray-400 text-center py-4">
            {t(@locale, :no_recent_alerts)}
          </p>
        <% else %>
          <div class="space-y-3">
            <%= for alert <- Enum.take(@alerts, 5) do %>
              <.alert_item alert={alert} />
            <% end %>
          </div>
        <% end %>
      </div>
      
    <!-- Quick Actions -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :quick_actions)}
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <button
            phx-click="switch_tab"
            phx-value-tab="screening"
            class="flex items-center p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg hover:bg-blue-100 dark:hover:bg-blue-900/40 transition"
          >
            <div class="p-2 bg-blue-100 dark:bg-blue-800 rounded-lg">
              <svg class="w-6 h-6 text-blue-600 dark:text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
                />
              </svg>
            </div>
            <div class="ml-4 text-left">
              <p class="font-medium text-gray-900 dark:text-white">{t(@locale, :screen_employee)}</p>
              <p class="text-sm text-gray-500 dark:text-gray-400">CER §15</p>
            </div>
          </button>

          <button
            phx-click="switch_tab"
            phx-value-tab="vetting"
            class="flex items-center p-4 bg-green-50 dark:bg-green-900/20 rounded-lg hover:bg-green-100 dark:hover:bg-green-900/40 transition"
          >
            <div class="p-2 bg-green-100 dark:bg-green-800 rounded-lg">
              <svg class="w-6 h-6 text-green-600 dark:text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                />
              </svg>
            </div>
            <div class="ml-4 text-left">
              <p class="font-medium text-gray-900 dark:text-white">{t(@locale, :vet_supplier)}</p>
              <p class="text-sm text-gray-500 dark:text-gray-400">CER §18</p>
            </div>
          </button>

          <button
            phx-click="switch_tab"
            phx-value-tab="monitoring"
            class="flex items-center p-4 bg-purple-50 dark:bg-purple-900/20 rounded-lg hover:bg-purple-100 dark:hover:bg-purple-900/40 transition"
          >
            <div class="p-2 bg-purple-100 dark:bg-purple-800 rounded-lg">
              <svg
                class="w-6 h-6 text-purple-600 dark:text-purple-400"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
                />
              </svg>
            </div>
            <div class="ml-4 text-left">
              <p class="font-medium text-gray-900 dark:text-white">{t(@locale, :start_monitoring)}</p>
              <p class="text-sm text-gray-500 dark:text-gray-400">NIS2 §14</p>
            </div>
          </button>
        </div>
      </div>
    </div>
    """
  end

  # Component: Screening Tab
  defp screening_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Screening Form -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :employee_screening_title)}
        </h3>
        <form phx-submit="screen_employee" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :full_name)} *
              </label>
              <input
                type="text"
                name="name"
                required
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder="Jan Novák"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :birth_date)}
              </label>
              <input
                type="date"
                name="birth_date"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :position)}
              </label>
              <input
                type="text"
                name="position"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder={t(@locale, :position_placeholder)}
              />
            </div>
          </div>
          
    <!-- Screening Mode Selector -->
          <div class="border-t border-gray-200 dark:border-gray-700 pt-4">
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              {t(@locale, :screening_mode)}
            </label>
            <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
              <!-- Minimal Mode Option -->
              <label class="relative flex cursor-pointer rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 p-4 shadow-sm hover:border-blue-500 focus-within:ring-2 focus-within:ring-blue-500">
                <input
                  type="radio"
                  name="mode"
                  value="minimal"
                  class="sr-only"
                />
                <span class="flex flex-1">
                  <span class="flex flex-col">
                    <span class="block text-sm font-medium text-gray-900 dark:text-white">
                      {t(@locale, :minimal_mode)}
                    </span>
                    <span class="mt-1 flex items-center text-xs text-gray-500 dark:text-gray-400">
                      {t(@locale, :minimal_mode_description)}
                    </span>
                  </span>
                </span>
                <svg
                  class="h-5 w-5 text-blue-600 dark:text-blue-400 hidden peer-checked:block"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
              </label>
              
    <!-- Detailed Mode Option (Default) -->
              <label class="relative flex cursor-pointer rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 p-4 shadow-sm hover:border-blue-500 focus-within:ring-2 focus-within:ring-blue-500">
                <input
                  type="radio"
                  name="mode"
                  value="detailed"
                  checked
                  class="sr-only"
                />
                <span class="flex flex-1">
                  <span class="flex flex-col">
                    <span class="block text-sm font-medium text-gray-900 dark:text-white">
                      {t(@locale, :detailed_mode)}
                    </span>
                    <span class="mt-1 flex items-center text-xs text-gray-500 dark:text-gray-400">
                      {t(@locale, :detailed_mode_description)}
                    </span>
                  </span>
                </span>
                <svg
                  class="h-5 w-5 text-blue-600 dark:text-blue-400 hidden peer-checked:block"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
              </label>
            </div>
          </div>

          <div class="flex justify-end">
            <button
              type="submit"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
            >
              <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
              {t(@locale, :start_screening)}
            </button>
          </div>
        </form>
      </div>
      
    <!-- Last Screening Result -->
      <%= if @last_screening do %>
        <.screening_result result={@last_screening} locale={@locale} />
      <% end %>
      
    <!-- Recent Screenings -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :recent_screenings)}
        </h3>
        <%= if @screenings == [] do %>
          <p class="text-gray-500 dark:text-gray-400 text-center py-4">
            {t(@locale, :no_screenings)}
          </p>
        <% else %>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead>
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :name)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :position)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :risk_level)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :status)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :date)}
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for screening <- @screenings do %>
                  <tr
                    phx-click="show_screening_detail"
                    phx-value-screening_id={screening.id}
                    class="hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer transition-colors"
                  >
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">{screening.name}</td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {Map.get(screening.metadata || %{}, :position, "-")}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap"><.risk_badge level={screening.risk_level} /></td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.compliance_badge compliant={screening.compliant} locale={@locale} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {format_datetime(screening.screened_at)}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Component: Vetting Tab
  defp vetting_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Vetting Form -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :supplier_vetting_title)}
        </h3>
        <form phx-submit="vet_supplier" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :company_ico)} *
              </label>
              <input
                type="text"
                name="ico"
                required
                pattern="[0-9]{8}"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder="12345678"
              />
            </div>
            <div class="flex items-end">
              <label class="flex items-center">
                <input
                  type="checkbox"
                  name="include_subsidiaries"
                  value="true"
                  class="rounded border-gray-300 text-blue-600 shadow-sm focus:border-blue-500 focus:ring-blue-500"
                />
                <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">
                  {t(@locale, :include_subsidiaries)}
                </span>
              </label>
            </div>
          </div>
          <div class="flex justify-end">
            <button
              type="submit"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500"
            >
              <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              {t(@locale, :start_vetting)}
            </button>
          </div>
        </form>
      </div>
      
    <!-- Last Vetting Result -->
      <%= if @last_vetting do %>
        <.vetting_result result={@last_vetting} locale={@locale} />
      <% end %>
      
    <!-- Recent Vettings -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">
            {t(@locale, :recent_vettings)}
          </h3>
          <%= if @vettings != [] do %>
            <button
              phx-click="revet_all"
              class="inline-flex items-center px-3 py-1.5 text-sm font-medium text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-300 border border-blue-600 dark:border-blue-400 rounded-lg hover:bg-blue-50 dark:hover:bg-blue-900/20 transition-colors"
            >
              <svg class="w-4 h-4 mr-1.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                />
              </svg>
              {t(@locale, :revet_all)}
            </button>
          <% end %>
        </div>
        <%= if @vettings == [] do %>
          <p class="text-gray-500 dark:text-gray-400 text-center py-4">
            {t(@locale, :no_vettings)}
          </p>
        <% else %>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead>
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :ico)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :vetting_id)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :company)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :risk_level)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :vetting_depth)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :status)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :date)}
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for vetting <- @vettings do %>
                  <tr
                    phx-click="show_vetting_detail"
                    phx-value-vetting_id={vetting.id}
                    class="hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer transition-colors"
                  >
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-900 dark:text-white">
                      {vetting.ico}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-600 dark:text-gray-300">
                      {vetting.id}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {vetting.company_name}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap"><.risk_badge level={vetting.risk_level} /></td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {t(@locale, vetting.depth)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.compliance_badge compliant={vetting.compliant} locale={@locale} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {vetting.vetted_at}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Component: Risk Tab
  defp risk_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Risk Overview -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :risk_overview)}
        </h3>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Risk Levels Explanation -->
          <div>
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              {t(@locale, :risk_level_definitions)}
            </h4>
            <div class="space-y-3">
              <.risk_level_item level="minimal" score="0.0-0.1" description={t(@locale, :no_issues_found)} compliant={true} />
              <.risk_level_item level="low" score="0.1-0.3" description={t(@locale, :minor_issues)} compliant={true} />
              <.risk_level_item level="medium" score="0.3-0.5" description={t(@locale, :some_concerns)} compliant={true} />
              <.risk_level_item
                level="high"
                score="0.5-0.7"
                description={t(@locale, :significant_concerns)}
                compliant={false}
              />
              <.risk_level_item level="critical" score="0.7-1.0" description={t(@locale, :major_issues)} compliant={false} />
            </div>
          </div>
          
    <!-- Compliance Threshold -->
          <div>
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              {t(@locale, :compliance_thresholds)}
            </h4>
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="flex items-center justify-between mb-2">
                <span class="text-sm text-gray-600 dark:text-gray-400">{t(@locale, :compliant)}</span>
                <span class="text-sm font-medium text-green-600 dark:text-green-400">≤ 0.5</span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2.5">
                <div
                  class="bg-gradient-to-r from-green-500 via-yellow-500 to-red-500 h-2.5 rounded-full"
                  style="width: 100%"
                >
                </div>
              </div>
              <div class="flex justify-between mt-1 text-xs text-gray-500">
                <span>0.0</span>
                <span class="text-yellow-600 font-medium">0.5 ({t(@locale, :threshold)})</span>
                <span>1.0</span>
              </div>
            </div>
            <p class="mt-4 text-sm text-gray-600 dark:text-gray-400">
              {t(@locale, :compliance_explanation)}
            </p>
          </div>
        </div>
      </div>
      
    <!-- Risk Distribution Chart Placeholder -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :risk_distribution_analysis)}
        </h3>
        <div class="h-64 flex items-center justify-center bg-gray-50 dark:bg-gray-700 rounded-lg">
          <div class="text-center">
            <svg class="w-12 h-12 mx-auto text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              />
            </svg>
            <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
              {t(@locale, :chart_coming_soon)}
            </p>
          </div>
        </div>
      </div>
      
    <!-- Epistemic Decision Factors -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :epistemic_factors)}
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          <.risk_factor_card
            name={t(@locale, :legal)}
            description={t(@locale, :legal_desc)}
            weight="30%"
            icon="scale"
          />
          <.risk_factor_card
            name={t(@locale, :financial)}
            description={t(@locale, :financial_desc)}
            weight="25%"
            icon="currency"
          />
          <.risk_factor_card
            name={t(@locale, :operational)}
            description={t(@locale, :operational_desc)}
            weight="25%"
            icon="cog"
          />
          <.risk_factor_card
            name={t(@locale, :compliance)}
            description={t(@locale, :compliance_desc)}
            weight="20%"
            icon="clipboard"
          />
        </div>
      </div>
    </div>
    """
  end

  # Component: Monitoring Tab
  defp monitoring_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Start Monitoring Form -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :continuous_monitoring_title)}
        </h3>
        <form phx-submit="start_monitoring" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :entity_id_ico)} *
              </label>
              <input
                type="text"
                name="entity_id"
                required
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder="12345678"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :alert_threshold)}
              </label>
              <select
                name="threshold"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              >
                <option value="low">{t(@locale, :low)}</option>
                <option value="medium" selected>{t(@locale, :medium)}</option>
                <option value="high">{t(@locale, :high)}</option>
              </select>
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :check_interval_min)}
              </label>
              <input
                type="number"
                name="interval"
                min="15"
                max="1440"
                value="60"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                Webhook URL
              </label>
              <input
                type="url"
                name="webhook_url"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder="https://example.com/webhook"
              />
            </div>
          </div>
          <div class="flex justify-end">
            <button
              type="submit"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-purple-600 hover:bg-purple-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-purple-500"
            >
              <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
                />
              </svg>
              {t(@locale, :start_monitoring)}
            </button>
          </div>
        </form>
      </div>
      
    <!-- Active Monitors -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :active_monitors_title)}
        </h3>
        <%= if @monitors == [] do %>
          <p class="text-gray-500 dark:text-gray-400 text-center py-4">
            {t(@locale, :no_monitors)}
          </p>
        <% else %>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead>
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :entity)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :threshold)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :interval)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :last_check)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :actions)}
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for monitor <- @monitors do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-900 dark:text-white">
                      {monitor.entity_id}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap"><.risk_badge level={monitor.threshold} /></td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {monitor.interval} min
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {monitor.last_check}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <button
                        phx-click="stop_monitoring"
                        phx-value-monitor_id={monitor.id}
                        class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300"
                      >
                        {t(@locale, :stop)}
                      </button>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      </div>
      
    <!-- Monitoring Sources -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :monitored_sources)}
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <.source_card name="ISIR" description={t(@locale, :isir_desc)} status="active" locale={@locale} />
          <.source_card name="OR" description={t(@locale, :or_desc)} status="active" locale={@locale} />
          <.source_card name="InfoSoud" description={t(@locale, :infosoud_desc)} status="active" locale={@locale} />
          <.source_card name="Exekuce" description={t(@locale, :exekuce_desc)} status="active" locale={@locale} />
          <.source_card name="ARES" description={t(@locale, :ares_desc)} status="active" locale={@locale} />
          <.source_card name="Media" description={t(@locale, :media_desc)} status="planned" locale={@locale} />
        </div>
      </div>
    </div>
    """
  end

  # Helper Components

  defp metric_card(assigns) do
    color_classes = %{
      "blue" => "bg-blue-100 text-blue-600 dark:bg-blue-900 dark:text-blue-400",
      "green" => "bg-green-100 text-green-600 dark:bg-green-900 dark:text-green-400",
      "purple" => "bg-purple-100 text-purple-600 dark:bg-purple-900 dark:text-purple-400",
      "red" => "bg-red-100 text-red-600 dark:bg-red-900 dark:text-red-400",
      "gray" => "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-400"
    }

    assigns = assign(assigns, :color_class, Map.get(color_classes, assigns.color, color_classes["gray"]))

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center">
        <div class={"p-3 rounded-lg #{@color_class}"}>
          <.metric_icon icon={@icon} />
        </div>
        <div class="ml-4">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</p>
          <p class="text-2xl font-semibold text-gray-900 dark:text-white">{@value}</p>
        </div>
      </div>
    </div>
    """
  end

  defp metric_icon(%{icon: "users"} = assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197M13 7a4 4 0 11-8 0 4 4 0 018 0z"
      />
    </svg>
    """
  end

  defp metric_icon(%{icon: "shield-check"} = assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
      />
    </svg>
    """
  end

  defp metric_icon(%{icon: "eye"} = assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
      />
    </svg>
    """
  end

  defp metric_icon(%{icon: "bell"} = assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9"
      />
    </svg>
    """
  end

  defp metric_icon(assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
      />
    </svg>
    """
  end

  defp risk_bar(assigns) do
    color_classes = %{
      "green" => "bg-green-500",
      "blue" => "bg-blue-500",
      "yellow" => "bg-yellow-500",
      "orange" => "bg-orange-500",
      "red" => "bg-red-500"
    }

    assigns = assign(assigns, :bar_class, Map.get(color_classes, assigns.color, "bg-gray-500"))

    ~H"""
    <div class="text-center">
      <div class="text-2xl font-bold text-gray-900 dark:text-white">{@count}</div>
      <div class={"h-2 rounded-full mt-2 #{@bar_class}"}></div>
      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1 capitalize">{@level}</div>
    </div>
    """
  end

  defp alert_item(assigns) do
    ~H"""
    <div class="flex items-start p-3 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg">
      <svg class="w-5 h-5 text-yellow-600 dark:text-yellow-400 mt-0.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path
          stroke-linecap="round"
          stroke-linejoin="round"
          stroke-width="2"
          d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
        />
      </svg>
      <div class="ml-3">
        <p class="text-sm font-medium text-gray-900 dark:text-white">{@alert.message}</p>
        <p class="text-xs text-gray-500 dark:text-gray-400">{@alert.timestamp}</p>
      </div>
    </div>
    """
  end

  defp risk_badge(assigns) do
    {bg_class, text_class} =
      case assigns.level do
        :minimal -> {"bg-green-100 dark:bg-green-900", "text-green-800 dark:text-green-200"}
        :low -> {"bg-blue-100 dark:bg-blue-900", "text-blue-800 dark:text-blue-200"}
        :medium -> {"bg-yellow-100 dark:bg-yellow-900", "text-yellow-800 dark:text-yellow-200"}
        :high -> {"bg-orange-100 dark:bg-orange-900", "text-orange-800 dark:text-orange-200"}
        :critical -> {"bg-red-100 dark:bg-red-900", "text-red-800 dark:text-red-200"}
        _ -> {"bg-gray-100 dark:bg-gray-700", "text-gray-800 dark:text-gray-200"}
      end

    assigns = assign(assigns, :bg_class, bg_class)
    assigns = assign(assigns, :text_class, text_class)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@bg_class} #{@text_class}"}>
      {@level}
    </span>
    """
  end

  defp compliance_badge(assigns) do
    # Handle locale (default to "cs" if not provided)
    locale = Map.get(assigns, :locale, "cs")

    {bg_class, text_class, label} =
      if assigns.compliant do
        {"bg-green-100 dark:bg-green-900", "text-green-800 dark:text-green-200", t(locale, :compliant)}
      else
        {"bg-red-100 dark:bg-red-900", "text-red-800 dark:text-red-200", t(locale, :non_compliant)}
      end

    assigns = assign(assigns, :bg_class, bg_class)
    assigns = assign(assigns, :text_class, text_class)
    assigns = assign(assigns, :label, label)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@bg_class} #{@text_class}"}>
      {@label}
    </span>
    """
  end

  defp screening_result(assigns) do
    # Extract mode from metadata (default to :detailed if not present)
    mode = get_in(assigns.result, [:metadata, :mode]) || :detailed
    mode_label = if mode == :minimal, do: t(assigns.locale, :minimal_mode), else: t(assigns.locale, :detailed_mode)
    mode_badge_color = if mode == :minimal, do: "green", else: "blue"

    assigns = assign(assigns, :mode_label, mode_label)
    assigns = assign(assigns, :mode_badge_color, mode_badge_color)

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white">
          {t(@locale, :screening_result)}
        </h3>
        <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-#{@mode_badge_color}-100 text-#{@mode_badge_color}-800 dark:bg-#{@mode_badge_color}-900 dark:text-#{@mode_badge_color}-200"}>
          {@mode_label}
        </span>
      </div>
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :name)}</p>
          <p class="font-medium text-gray-900 dark:text-white">{@result.name}</p>
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :risk_level)}</p>
          <.risk_badge level={@result.risk_level} />
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :compliance)}</p>
          <.compliance_badge compliant={@result.compliant} locale={@locale} />
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :findings)}</p>
          <p class="font-medium text-gray-900 dark:text-white">{length(@result.findings)}</p>
        </div>
      </div>
    </div>
    """
  end

  defp vetting_result(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
        {t(@locale, :vetting_result)}
      </h3>
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :ico)}</p>
          <p class="font-mono font-medium text-gray-900 dark:text-white">{@result.ico}</p>
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :risk_level)}</p>
          <.risk_badge level={@result.risk_level} />
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :compliance)}</p>
          <.compliance_badge compliant={@result.compliant} locale={@locale} />
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :beneficial_owners)}</p>
          <p class="font-medium text-gray-900 dark:text-white">{length(@result.beneficial_owners)}</p>
        </div>
      </div>
    </div>
    """
  end

  defp risk_level_item(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center">
        <.risk_badge level={@level} />
        <span class="ml-2 text-sm text-gray-600 dark:text-gray-400">{@description}</span>
      </div>
      <div class="flex items-center space-x-2">
        <span class="text-xs font-mono text-gray-500">{@score}</span>
        <%= if @compliant do %>
          <svg class="w-4 h-4 text-green-500" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
              clip-rule="evenodd"
            />
          </svg>
        <% else %>
          <svg class="w-4 h-4 text-red-500" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
              clip-rule="evenodd"
            />
          </svg>
        <% end %>
      </div>
    </div>
    """
  end

  defp risk_factor_card(assigns) do
    ~H"""
    <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center mb-2">
        <.risk_factor_icon icon={@icon} />
        <span class="ml-2 font-medium text-gray-900 dark:text-white">{@name}</span>
      </div>
      <p class="text-sm text-gray-500 dark:text-gray-400">{@description}</p>
      <p class="mt-2 text-xs text-blue-600 dark:text-blue-400">Weight: {@weight}</p>
    </div>
    """
  end

  defp risk_factor_icon(%{icon: "scale"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M3 6l3 1m0 0l-3 9a5.002 5.002 0 006.001 0M6 7l3 9M6 7l6-2m6 2l3-1m-3 1l-3 9a5.002 5.002 0 006.001 0M18 7l3 9m-3-9l-6-2m0-2v2m0 16V5m0 16H9m3 0h3"
      />
    </svg>
    """
  end

  defp risk_factor_icon(%{icon: "currency"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 8c-1.657 0-3 .895-3 2s1.343 2 3 2 3 .895 3 2-1.343 2-3 2m0-8c1.11 0 2.08.402 2.599 1M12 8V7m0 1v8m0 0v1m0-1c-1.11 0-2.08-.402-2.599-1M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
      />
    </svg>
    """
  end

  defp risk_factor_icon(%{icon: "cog"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
      />
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
    </svg>
    """
  end

  defp risk_factor_icon(%{icon: "clipboard"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-3 7h3m-3 4h3m-6-4h.01M9 16h.01"
      />
    </svg>
    """
  end

  defp risk_factor_icon(assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
      />
    </svg>
    """
  end

  defp source_card(assigns) do
    locale = Map.get(assigns, :locale, "cs")

    {status_class, status_label} =
      case assigns.status do
        "active" -> {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200", t(locale, :active)}
        "planned" -> {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200", t(locale, :planned)}
        _ -> {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200", assigns.status}
      end

    assigns = assign(assigns, :status_class, status_class)
    assigns = assign(assigns, :status_label, status_label)

    ~H"""
    <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center justify-between mb-2">
        <span class="font-medium text-gray-900 dark:text-white">{@name}</span>
        <span class={"px-2 py-1 text-xs rounded-full #{@status_class}"}>{@status_label}</span>
      </div>
      <p class="text-sm text-gray-500 dark:text-gray-400">{@description}</p>
    </div>
    """
  end

  # ============================================================================
  # Modal Components
  # ============================================================================

  @doc """
  Screening detail modal component showing comprehensive verification information.

  Displays:
  - Epistemic score and confidence level
  - All sources checked
  - Findings with severity levels
  - Risk assessment breakdown
  - Reasoning path (v2.0 feature)
  """
  attr :screening, :map, required: true
  attr :locale, :atom, required: true

  def screening_detail_modal(assigns) do
    ~H"""
    <div
      class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50"
      phx-click="close_modal"
    >
      <div
        class="relative top-20 mx-auto p-5 border w-11/12 max-w-4xl shadow-lg rounded-md bg-white dark:bg-gray-800"
        phx-click-away="close_modal"
      >
        <!-- Modal Header -->
        <div class="flex justify-between items-center pb-4 mb-4 border-b border-gray-200 dark:border-gray-600">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            <%= if @locale == "cs" do %>
              Detail prověření osoby
            <% else %>
              Employee Screening Detail
            <% end %>
          </h3>
          <button
            type="button"
            phx-click="close_modal"
            class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm p-1.5 ml-auto inline-flex items-center dark:hover:bg-gray-600 dark:hover:text-white"
          >
            <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                clip-rule="evenodd"
              >
              </path>
            </svg>
          </button>
        </div>
        
    <!-- Modal Content -->
        <div class="space-y-6 max-h-96 overflow-y-auto">
          <!-- Basic Information -->
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
              <h4 class="font-medium text-gray-900 dark:text-white mb-2">
                {if @locale == "cs", do: "Základní informace", else: "Basic Information"}
              </h4>
              <dl class="space-y-1">
                <div class="flex justify-between">
                  <dt class="text-sm text-gray-600 dark:text-gray-300">
                    {if @locale == "cs", do: "Jméno:", else: "Name:"}
                  </dt>
                  <dd class="text-sm font-medium text-gray-900 dark:text-white">{@screening.name}</dd>
                </div>
                <div class="flex justify-between">
                  <dt class="text-sm text-gray-600 dark:text-gray-300">{if @locale == "cs", do: "ID:", else: "ID:"}</dt>
                  <dd class="text-sm font-medium text-gray-900 dark:text-white">{@screening.id}</dd>
                </div>
                <div class="flex justify-between">
                  <dt class="text-sm text-gray-600 dark:text-gray-300">
                    {if @locale == "cs", do: "Datum:", else: "Date:"}
                  </dt>
                  <dd class="text-sm font-medium text-gray-900 dark:text-white">
                    {Calendar.strftime(@screening.screened_at, "%d.%m.%Y %H:%M")}
                  </dd>
                </div>
              </dl>
            </div>
            
    <!-- v2.0 Epistemic Intelligence -->
            <%= if @screening.epistemic_score do %>
              <div class="bg-blue-50 dark:bg-blue-900/20 p-4 rounded-lg">
                <h4 class="font-medium text-gray-900 dark:text-white mb-2">
                  {if @locale == "cs", do: "Epistemické hodnocení (v2.0)", else: "Epistemic Assessment (v2.0)"}
                </h4>
                <dl class="space-y-1">
                  <div class="flex justify-between">
                    <dt class="text-sm text-gray-600 dark:text-gray-300">
                      {if @locale == "cs", do: "Epistemické skóre:", else: "Epistemic Score:"}
                    </dt>
                    <dd class="text-sm font-bold text-blue-600 dark:text-blue-400">
                      {@screening.epistemic_score}/100
                    </dd>
                  </div>
                  <%= if @screening.confidence_level do %>
                    <div class="flex justify-between">
                      <dt class="text-sm text-gray-600 dark:text-gray-300">
                        {if @locale == "cs", do: "Úroveň důvěry:", else: "Confidence Level:"}
                      </dt>
                      <dd class="text-sm font-medium text-gray-900 dark:text-white">
                        {Float.round(@screening.confidence_level * 100, 1)}%
                      </dd>
                    </div>
                  <% end %>
                </dl>
              </div>
            <% end %>
          </div>
          
    <!-- Risk Assessment -->
          <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
            <h4 class="font-medium text-gray-900 dark:text-white mb-3">
              {if @locale == "cs", do: "Hodnocení rizika", else: "Risk Assessment"}
            </h4>
            <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
              <div class="text-center">
                <div class={"text-2xl font-bold mb-1 #{risk_level_color(@screening.risk_level)}"}>
                  {risk_level_label(@screening.risk_level, @locale)}
                </div>
                <div class="text-sm text-gray-600 dark:text-gray-300">
                  {if @locale == "cs", do: "Úroveň rizika", else: "Risk Level"}
                </div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-gray-900 dark:text-white mb-1">
                  {Float.round(@screening.risk_score, 3)}
                </div>
                <div class="text-sm text-gray-600 dark:text-gray-300">
                  {if @locale == "cs", do: "Skóre rizika", else: "Risk Score"}
                </div>
              </div>
              <div class="text-center">
                <div class={"text-2xl font-bold mb-1 #{if @screening.compliant, do: "text-green-600", else: "text-red-600"}"}>
                  <%= if @screening.compliant do %>
                    {if @locale == "cs", do: "✓ Vyhovuje", else: "✓ Compliant"}
                  <% else %>
                    {if @locale == "cs", do: "✗ Nevyhovuje", else: "✗ Non-Compliant"}
                  <% end %>
                </div>
                <div class="text-sm text-gray-600 dark:text-gray-300">
                  {if @locale == "cs", do: "Shoda s požadavky", else: "Compliance Status"}
                </div>
              </div>
            </div>
          </div>
          
    <!-- Sources Checked -->
          <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
            <h4 class="font-medium text-gray-900 dark:text-white mb-3">
              {if @locale == "cs", do: "Prověřené zdroje", else: "Sources Checked"}
            </h4>
            <div class="grid grid-cols-2 md:grid-cols-3 gap-2">
              <%= for source <- @screening.sources_checked do %>
                <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-800 dark:text-green-100">
                  ✓ {source_label(source, @locale)}
                </span>
              <% end %>
            </div>
          </div>
          
    <!-- Findings -->
          <%= if @screening.findings != [] do %>
            <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
              <h4 class="font-medium text-gray-900 dark:text-white mb-3">
                {if @locale == "cs", do: "Nálezy", else: "Findings"}
                <span class="ml-2 text-sm text-gray-600 dark:text-gray-300">
                  ({length(@screening.findings)})
                </span>
              </h4>
              <div class="space-y-2 max-h-40 overflow-y-auto">
                <%= for finding <- @screening.findings do %>
                  <div class={"flex items-start space-x-3 p-2 bg-white dark:bg-gray-800 rounded border-l-4 #{finding_severity_color(finding.severity)}"}>
                    <div class="flex-shrink-0">
                      {finding_severity_icon(finding.severity)}
                    </div>
                    <div class="flex-1 min-w-0">
                      <div class="text-sm font-medium text-gray-900 dark:text-white">
                        {finding.description}
                      </div>
                      <div class="text-xs text-gray-600 dark:text-gray-300 mt-1">
                        {if @locale == "cs", do: "Zdroj:", else: "Source:"} {source_label(finding.source, @locale)}
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% else %>
            <div class="bg-green-50 dark:bg-green-900/20 p-4 rounded-lg">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <svg class="h-5 w-5 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                      clip-rule="evenodd"
                    >
                    </path>
                  </svg>
                </div>
                <div class="ml-3">
                  <h3 class="text-sm font-medium text-green-800 dark:text-green-200">
                    {if @locale == "cs", do: "Žádné nálezy", else: "No Findings"}
                  </h3>
                  <div class="text-sm text-green-700 dark:text-green-300 mt-1">
                    {if @locale == "cs",
                      do: "Nebyly nalezeny žádné rizikové faktory.",
                      else: "No risk factors were identified."}
                  </div>
                </div>
              </div>
            </div>
          <% end %>
          
    <!-- v2.0 Reasoning Path -->
          <%= if @screening.epistemic_assessment && @screening.epistemic_assessment.reasoning_path do %>
            <div class="bg-blue-50 dark:bg-blue-900/20 p-4 rounded-lg">
              <h4 class="font-medium text-gray-900 dark:text-white mb-3">
                {if @locale == "cs", do: "Jak Prismatic přemýšlel", else: "How Prismatic Thinks"}
                <span class="ml-2 text-xs text-blue-600 dark:text-blue-400">(v2.0)</span>
              </h4>
              <div class="space-y-2 max-h-32 overflow-y-auto text-sm text-gray-700 dark:text-gray-300">
                <%= for step <- @screening.epistemic_assessment.reasoning_path do %>
                  <div class="flex items-start space-x-2">
                    <span class="flex-shrink-0 w-2 h-2 bg-blue-500 rounded-full mt-2"></span>
                    <span>{step}</span>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Nominee Risk Assessment (for comprehensive vetting only) -->
        <%= if get_vetting_field(@vetting, :nominee_risk_assessment) && get_vetting_field(@vetting, :nominee_risk_assessment) != %{} do %>
          <div class="bg-amber-50 dark:bg-amber-900/20 p-4 rounded-lg border border-amber-200 dark:border-amber-700">
            <h4 class="font-medium text-amber-900 dark:text-amber-100 mb-3 flex items-center">
              <svg class="w-5 h-5 mr-2 text-amber-600 dark:text-amber-400" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                  clip-rule="evenodd"
                >
                </path>
              </svg>
              {if @locale == "cs", do: "Analýza rizika nominee vlastnictví", else: "Nominee Ownership Risk Analysis"}
            </h4>

            <div class="space-y-3">
              <!-- Risk Level -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :risk_level) || safe_get_nested(@vetting, :nominee_risk_assessment, :overall_risk) do %>
                <% risk_level =
                  safe_get_nested(@vetting, :nominee_risk_assessment, :risk_level) ||
                    safe_get_nested(@vetting, :nominee_risk_assessment, :overall_risk)

                {risk_color, risk_text_cs, risk_text_en} =
                  case risk_level do
                    :low ->
                      {"text-green-700 dark:text-green-300 bg-green-100 dark:bg-green-900/30", "Nízké", "Low"}

                    :low_medium ->
                      {"text-yellow-700 dark:text-yellow-300 bg-yellow-100 dark:bg-yellow-900/30", "Nízké až střední",
                       "Low-Medium"}

                    :medium ->
                      {"text-orange-700 dark:text-orange-300 bg-orange-100 dark:bg-orange-900/30", "Střední", "Medium"}

                    :high ->
                      {"text-red-700 dark:text-red-300 bg-red-100 dark:bg-red-900/30", "Vysoké", "High"}

                    :critical ->
                      {"text-red-800 dark:text-red-200 bg-red-200 dark:bg-red-900/50", "Kritické", "Critical"}

                    _ ->
                      {"text-gray-700 dark:text-gray-300 bg-gray-100 dark:bg-gray-900/30", "Neznámé", "Unknown"}
                  end %>
                <div class="flex items-center justify-between">
                  <span class="text-sm font-medium text-amber-900 dark:text-amber-100">
                    {if @locale == "cs", do: "Úroveň rizika:", else: "Risk Level:"}
                  </span>
                  <span class={"px-2 py-1 rounded-full text-xs font-semibold " <> risk_color}>
                    {if @locale == "cs", do: risk_text_cs, else: risk_text_en}
                  </span>
                </div>
              <% end %>
              
    <!-- Risk Score -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :risk_score) do %>
                <div class="flex items-center justify-between">
                  <span class="text-sm font-medium text-amber-900 dark:text-amber-100">
                    {if @locale == "cs", do: "Skóre rizika:", else: "Risk Score:"}
                  </span>
                  <span class="text-sm text-amber-800 dark:text-amber-200 font-mono">
                    {risk_score = safe_get_nested(@vetting, :nominee_risk_assessment, :risk_score) || 0
                    Float.round(risk_score * 100, 1)}%
                  </span>
                </div>
              <% end %>
              
    <!-- Evidence Against Nominee -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :evidence_against_nominee) && length(safe_get_nested(@vetting, :nominee_risk_assessment, :evidence_against_nominee) || []) > 0 do %>
                <div class="mt-4">
                  <h5 class="text-sm font-medium text-green-800 dark:text-green-200 mb-2">
                    {if @locale == "cs",
                      do: "Důkazy PROTI nominee vlastnictví:",
                      else: "Evidence AGAINST nominee arrangement:"}
                  </h5>
                  <ul class="space-y-1">
                    <%= for evidence <- (safe_get_nested(@vetting, :nominee_risk_assessment, :evidence_against_nominee) || []) do %>
                      <li class="flex items-start text-xs text-green-700 dark:text-green-300">
                        <svg
                          class="w-4 h-4 mr-2 mt-0.5 flex-shrink-0 text-green-600 dark:text-green-400"
                          fill="currentColor"
                          viewBox="0 0 20 20"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                            clip-rule="evenodd"
                          >
                          </path>
                        </svg>
                        {evidence}
                      </li>
                    <% end %>
                  </ul>
                </div>
              <% end %>
              
    <!-- Recommendations -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :recommendations) && length(safe_get_nested(@vetting, :nominee_risk_assessment, :recommendations) || []) > 0 do %>
                <div class="mt-4">
                  <h5 class="text-sm font-medium text-blue-800 dark:text-blue-200 mb-2">
                    {if @locale == "cs", do: "Doporučení:", else: "Recommendations:"}
                  </h5>
                  <ul class="space-y-1">
                    <%= for recommendation <- (safe_get_nested(@vetting, :nominee_risk_assessment, :recommendations) || []) do %>
                      <li class="flex items-start text-xs text-blue-700 dark:text-blue-300">
                        <svg
                          class="w-4 h-4 mr-2 mt-0.5 flex-shrink-0 text-blue-600 dark:text-blue-400"
                          fill="currentColor"
                          viewBox="0 0 20 20"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                            clip-rule="evenodd"
                          >
                          </path>
                        </svg>
                        {recommendation}
                      </li>
                    <% end %>
                  </ul>
                </div>
              <% end %>
              
    <!-- Missing Verifications -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :missing_verifications) && length(safe_get_nested(@vetting, :nominee_risk_assessment, :missing_verifications) || []) > 0 do %>
                <div class="mt-4">
                  <h5 class="text-sm font-medium text-orange-800 dark:text-orange-200 mb-2">
                    {if @locale == "cs", do: "Chybějící ověření:", else: "Missing Verifications:"}
                  </h5>
                  <ul class="space-y-1">
                    <%= for missing <- (safe_get_nested(@vetting, :nominee_risk_assessment, :missing_verifications) || []) do %>
                      <li class="flex items-start text-xs text-orange-700 dark:text-orange-300">
                        <svg
                          class="w-4 h-4 mr-2 mt-0.5 flex-shrink-0 text-orange-600 dark:text-orange-400"
                          fill="currentColor"
                          viewBox="0 0 20 20"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                            clip-rule="evenodd"
                          >
                          </path>
                        </svg>
                        {missing}
                      </li>
                    <% end %>
                  </ul>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Modal Footer -->
        <div class="flex justify-end pt-4 mt-4 border-t border-gray-200 dark:border-gray-600">
          <button
            type="button"
            phx-click="close_modal"
            class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          >
            {if @locale == "cs", do: "Zavřít", else: "Close"}
          </button>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Vetting detail modal component showing comprehensive supplier information.
  """
  attr :locale, :atom, required: true

  def vetting_loading_modal(assigns) do
    ~H"""
    <div
      id="vetting-loading-modal"
      class="fixed inset-0 z-50 overflow-y-auto"
      aria-labelledby="modal-title"
      role="dialog"
      aria-modal="true"
    >
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <!-- Background overlay -->
        <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
        
    <!-- Modal panel -->
        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-6xl sm:w-full">
          <div class="bg-white dark:bg-gray-800 px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
            <div class="flex items-center justify-center py-12">
              <svg
                class="animate-spin h-12 w-12 text-blue-600"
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
              <span class="ml-3 text-lg text-gray-600 dark:text-gray-400">
                {t(@locale, :loading_vetting_details)}...
              </span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  attr :error, :string, required: true
  attr :locale, :atom, required: true

  def vetting_error_modal(assigns) do
    ~H"""
    <div
      id="vetting-error-modal"
      class="fixed inset-0 z-50 overflow-y-auto"
      aria-labelledby="modal-title"
      role="dialog"
      aria-modal="true"
    >
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <!-- Background overlay -->
        <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
        
    <!-- Modal panel -->
        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
          <div class="bg-white dark:bg-gray-800 px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
            <div class="sm:flex sm:items-start">
              <!-- Error Icon -->
              <div class="mx-auto flex-shrink-0 flex items-center justify-center h-12 w-12 rounded-full bg-red-100 dark:bg-red-900 sm:mx-0 sm:h-10 sm:w-10">
                <svg class="h-6 w-6 text-red-600 dark:text-red-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
                  />
                </svg>
              </div>
              <div class="mt-3 text-center sm:mt-0 sm:ml-4 sm:text-left">
                <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white" id="modal-title">
                  <%= if @locale == "cs" do %>
                    Chyba při načítání detailu prověření
                  <% else %>
                    Error Loading Vetting Details
                  <% end %>
                </h3>
                <div class="mt-2">
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    {@error}
                  </p>
                </div>
              </div>
            </div>
          </div>
          <div class="bg-gray-50 dark:bg-gray-700 px-4 py-3 sm:px-6 sm:flex sm:flex-row-reverse">
            <button
              type="button"
              phx-click="close_modal"
              class="w-full inline-flex justify-center rounded-md border border-transparent shadow-sm px-4 py-2 bg-red-600 text-base font-medium text-white hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500 sm:ml-3 sm:w-auto sm:text-sm"
            >
              <%= if @locale == "cs" do %>
                Zavřít
              <% else %>
                Close
              <% end %>
            </button>
            <button
              type="button"
              phx-click="retry_vetting_load"
              class="mt-3 w-full inline-flex justify-center rounded-md border border-gray-300 dark:border-gray-600 shadow-sm px-4 py-2 bg-white dark:bg-gray-800 text-base font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 sm:mt-0 sm:ml-3 sm:w-auto sm:text-sm"
            >
              <%= if @locale == "cs" do %>
                Zkusit znovu
              <% else %>
                Try Again
              <% end %>
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  attr :vetting, :map, required: true
  attr :locale, :atom, required: true

  def vetting_simple_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50" phx-click="close_modal">
      <div
        class="relative top-20 mx-auto p-5 border w-11/12 max-w-2xl shadow-lg rounded-md bg-white dark:bg-gray-800"
        onclick="event.stopPropagation()"
      >
        <div class="flex justify-between items-center pb-4 mb-4 border-b">
          <h3 class="text-lg font-semibold">Vetting Detail - VET ID: {@vetting.vetting_id}</h3>
          <button type="button" phx-click="close_modal" class="text-gray-400 hover:text-gray-900">✕</button>
        </div>
        <div class="space-y-4">
          <div><strong>Company:</strong> {@vetting.company_name || @vetting.ico}</div>
          <div><strong>ICO:</strong> {@vetting.ico}</div>
          <div>
            <strong>Risk Level:</strong>
            <span class={"text-#{risk_color(@vetting.risk_level)}-600"}>{@vetting.risk_level}</span>
          </div>
          <div><strong>Risk Score:</strong> {@vetting.risk_score}</div>
          <div><strong>Compliant:</strong> {if @vetting.compliant, do: "✅ Yes", else: "❌ No"}</div>
          <div><strong>Vetted At:</strong> {Calendar.strftime(@vetting.inserted_at, "%Y-%m-%d %H:%M")}</div>
        </div>
      </div>
    </div>
    """
  end

  defp risk_color(:minimal), do: "green"
  defp risk_color(:low), do: "blue"
  defp risk_color(:medium), do: "yellow"
  defp risk_color(:high), do: "orange"
  defp risk_color(:critical), do: "red"
  defp risk_color(_), do: "gray"

  def vetting_detail_modal(assigns) do
    ~H"""
    <div
      class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50"
      phx-click="close_modal"
    >
      <div
        class="relative top-20 mx-auto p-5 border w-11/12 max-w-4xl shadow-lg rounded-md bg-white dark:bg-gray-800"
        phx-click-away="close_modal"
        onclick="event.stopPropagation()"
      >
        <!-- Modal Header -->
        <div class="flex justify-between items-center pb-4 mb-4 border-b border-gray-200 dark:border-gray-600">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            <%= if @locale == "cs" do %>
              Detail prověření dodavatele
            <% else %>
              Supplier Vetting Detail
            <% end %>
          </h3>
          <button
            type="button"
            phx-click="close_modal"
            class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm p-1.5 ml-auto inline-flex items-center dark:hover:bg-gray-600 dark:hover:text-white"
          >
            <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                clip-rule="evenodd"
              >
              </path>
            </svg>
          </button>
        </div>
        
    <!-- Modal Content -->
        <div class="space-y-6 max-h-96 overflow-y-auto">
          <!-- Company Information -->
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
              <h4 class="font-medium text-gray-900 dark:text-white mb-2">
                {if @locale == "cs", do: "Informace o společnosti", else: "Company Information"}
              </h4>
              <dl class="space-y-1">
                <div class="flex justify-between">
                  <dt class="text-sm text-gray-600 dark:text-gray-300">
                    {if @locale == "cs", do: "Název:", else: "Name:"}
                  </dt>
                  <dd class="text-sm font-medium text-gray-900 dark:text-white">
                    {Map.get(@vetting, :company_name) || "N/A"}
                  </dd>
                </div>
                <div class="flex justify-between">
                  <dt class="text-sm text-gray-600 dark:text-gray-300">IČO:</dt>
                  <dd class="text-sm font-medium text-gray-900 dark:text-white">{@vetting.ico}</dd>
                </div>
                <div class="flex justify-between">
                  <dt class="text-sm text-gray-600 dark:text-gray-300">
                    {if @locale == "cs", do: "Datum:", else: "Date:"}
                  </dt>
                  <dd class="text-sm font-medium text-gray-900 dark:text-white">
                    {Calendar.strftime(@vetting.vetted_at, "%d.%m.%Y %H:%M")}
                  </dd>
                </div>
              </dl>
            </div>
            
    <!-- Risk Assessment -->
            <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
              <h4 class="font-medium text-gray-900 dark:text-white mb-2">
                {if @locale == "cs", do: "Hodnocení rizika", else: "Risk Assessment"}
              </h4>
              <dl class="space-y-1">
                <div class="flex justify-between">
                  <dt class="text-sm text-gray-600 dark:text-gray-300">
                    {if @locale == "cs", do: "Úroveň:", else: "Level:"}
                  </dt>
                  <dd class={"text-sm font-medium #{risk_level_color(@vetting.risk_level)}"}>
                    {risk_level_label(@vetting.risk_level, @locale)}
                  </dd>
                </div>
                <div class="flex justify-between">
                  <dt class="text-sm text-gray-600 dark:text-gray-300">
                    {if @locale == "cs", do: "Skóre:", else: "Score:"}
                  </dt>
                  <dd class="text-sm font-medium text-gray-900 dark:text-white">{Float.round(@vetting.risk_score, 3)}</dd>
                </div>
                <div class="flex justify-between">
                  <dt class="text-sm text-gray-600 dark:text-gray-300">
                    {if @locale == "cs", do: "Shoda:", else: "Compliant:"}
                  </dt>
                  <dd class={"text-sm font-medium #{if @vetting.compliant, do: "text-green-600", else: "text-red-600"}"}>
                    <%= if @vetting.compliant do %>
                      {if @locale == "cs", do: "✓ Vyhovuje", else: "✓ Yes"}
                    <% else %>
                      {if @locale == "cs", do: "✗ Nevyhovuje", else: "✗ No"}
                    <% end %>
                  </dd>
                </div>
              </dl>
            </div>
          </div>
          
    <!-- Sources Checked -->
          <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
            <h4 class="font-medium text-gray-900 dark:text-white mb-3">
              {if @locale == "cs", do: "Prověřené zdroje", else: "Sources Checked"}
            </h4>
            <div class="grid grid-cols-2 md:grid-cols-3 gap-2">
              <%= for source <- @vetting.sources_checked do %>
                <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-800 dark:text-green-100">
                  ✓ {source_label(source, @locale)}
                </span>
              <% end %>
            </div>
          </div>
          
    <!-- Legal Issues -->
          <% legal_issues = safe_legal_issues(@vetting) %>
          <%= if legal_issues != [] do %>
            <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
              <h4 class="font-medium text-gray-900 dark:text-white mb-3">
                {if @locale == "cs", do: "Právní problémy", else: "Legal Issues"}
                <span class="ml-2 text-sm text-gray-600 dark:text-gray-300">
                  ({length(legal_issues)})
                </span>
              </h4>
              <div class="space-y-2 max-h-40 overflow-y-auto">
                <%= for issue <- legal_issues do %>
                  <div class="p-2 bg-white dark:bg-gray-800 rounded border-l-4 border-red-400">
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      {issue.description}
                    </div>
                    <%= if issue.case_number do %>
                      <div class="text-xs text-gray-600 dark:text-gray-300 mt-1">
                        {if @locale == "cs", do: "Číslo:", else: "Case:"} {issue.case_number}
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            </div>
          <% else %>
            <div class="bg-green-50 dark:bg-green-900/20 p-4 rounded-lg">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <svg class="h-5 w-5 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                      clip-rule="evenodd"
                    >
                    </path>
                  </svg>
                </div>
                <div class="ml-3">
                  <h3 class="text-sm font-medium text-green-800 dark:text-green-200">
                    {if @locale == "cs", do: "Žádné právní problémy", else: "No Legal Issues"}
                  </h3>
                  <div class="text-sm text-green-700 dark:text-green-300 mt-1">
                    {if @locale == "cs",
                      do: "Nebyly nalezeny žádné právní problémy.",
                      else: "No legal issues were identified."}
                  </div>
                </div>
              </div>
            </div>
          <% end %>
          
    <!-- Beneficial Owners -->
          <% beneficial_owners = safe_beneficial_owners(@vetting) %>
          <%= if beneficial_owners != [] do %>
            <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
              <h4 class="font-medium text-gray-900 dark:text-white mb-3">
                {if @locale == "cs", do: "Skuteční vlastníci", else: "Beneficial Owners"}
                <span class="ml-2 text-sm text-gray-600 dark:text-gray-300">
                  ({length(beneficial_owners)})
                </span>
              </h4>
              <div class="space-y-2 max-h-32 overflow-y-auto">
                <%= for owner <- beneficial_owners do %>
                  <% # Determine if this is the probable UBO (highest ownership)
                  max_ownership =
                    beneficial_owners
                    |> Enum.map(&safe_to_number(get_owner_share(&1) || get_owner_ownership(&1) || 0))
                    |> Enum.max(&>=/2, fn -> 0 end)

                  current_ownership = safe_to_number(get_owner_share(owner) || get_owner_ownership(owner) || 0)
                  is_probable_ubo = current_ownership > 0 && current_ownership == max_ownership %>
                  <div class={[
                    "p-2 rounded relative",
                    if(is_probable_ubo,
                      do: "bg-blue-50 border-2 border-blue-200 dark:bg-blue-900/20 dark:border-blue-700",
                      else: "bg-white border border-gray-200 dark:bg-gray-800 dark:border-gray-600"
                    )
                  ]}>
                    <%= if is_probable_ubo do %>
                      <div class="absolute -top-1 -right-1">
                        <span class="bg-blue-600 text-white text-xs font-bold px-2 py-1 rounded-full">
                          {if @locale == "cs", do: "Pravděpodobný UBO", else: "Probable UBO"}
                        </span>
                      </div>
                    <% end %>
                    <div class={[
                      "text-sm font-medium",
                      if(is_probable_ubo,
                        do: "text-blue-900 dark:text-blue-100",
                        else: "text-gray-900 dark:text-white"
                      )
                    ]}>
                      {get_owner_name(owner)}
                    </div>
                    <%= if get_owner_share(owner) || get_owner_ownership(owner) do %>
                      <div class={[
                        "text-xs mt-1",
                        if(is_probable_ubo,
                          do: "text-blue-700 dark:text-blue-300",
                          else: "text-gray-600 dark:text-gray-300"
                        )
                      ]}>
                        {if @locale == "cs", do: "Podíl:", else: "Share:"} {Float.round(current_ownership, 1)}%
                      </div>
                    <% end %>
                    <%= if get_owner_role(owner) do %>
                      <div class={[
                        "text-xs mt-1",
                        if(is_probable_ubo,
                          do: "text-blue-700 dark:text-blue-300",
                          else: "text-gray-600 dark:text-gray-300"
                        )
                      ]}>
                        {if @locale == "cs", do: "Role:", else: "Role:"} {get_owner_role(owner)}
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Nominee Risk Assessment (for comprehensive vetting only) -->
        <%= if get_vetting_field(@vetting, :nominee_risk_assessment) && get_vetting_field(@vetting, :nominee_risk_assessment) != %{} do %>
          <div class="bg-amber-50 dark:bg-amber-900/20 p-4 rounded-lg border border-amber-200 dark:border-amber-700">
            <h4 class="font-medium text-amber-900 dark:text-amber-100 mb-3 flex items-center">
              <svg class="w-5 h-5 mr-2 text-amber-600 dark:text-amber-400" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                  clip-rule="evenodd"
                >
                </path>
              </svg>
              {if @locale == "cs", do: "Analýza rizika nominee vlastnictví", else: "Nominee Ownership Risk Analysis"}
            </h4>

            <div class="space-y-3">
              <!-- Risk Level -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :risk_level) || safe_get_nested(@vetting, :nominee_risk_assessment, :overall_risk) do %>
                <% risk_level =
                  safe_get_nested(@vetting, :nominee_risk_assessment, :risk_level) ||
                    safe_get_nested(@vetting, :nominee_risk_assessment, :overall_risk)

                {risk_color, risk_text_cs, risk_text_en} =
                  case risk_level do
                    :low ->
                      {"text-green-700 dark:text-green-300 bg-green-100 dark:bg-green-900/30", "Nízké", "Low"}

                    :low_medium ->
                      {"text-yellow-700 dark:text-yellow-300 bg-yellow-100 dark:bg-yellow-900/30", "Nízké až střední",
                       "Low-Medium"}

                    :medium ->
                      {"text-orange-700 dark:text-orange-300 bg-orange-100 dark:bg-orange-900/30", "Střední", "Medium"}

                    :high ->
                      {"text-red-700 dark:text-red-300 bg-red-100 dark:bg-red-900/30", "Vysoké", "High"}

                    :critical ->
                      {"text-red-800 dark:text-red-200 bg-red-200 dark:bg-red-900/50", "Kritické", "Critical"}

                    _ ->
                      {"text-gray-700 dark:text-gray-300 bg-gray-100 dark:bg-gray-900/30", "Neznámé", "Unknown"}
                  end %>
                <div class="flex items-center justify-between">
                  <span class="text-sm font-medium text-amber-900 dark:text-amber-100">
                    {if @locale == "cs", do: "Úroveň rizika:", else: "Risk Level:"}
                  </span>
                  <span class={"px-2 py-1 rounded-full text-xs font-semibold " <> risk_color}>
                    {if @locale == "cs", do: risk_text_cs, else: risk_text_en}
                  </span>
                </div>
              <% end %>
              
    <!-- Risk Score -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :risk_score) do %>
                <div class="flex items-center justify-between">
                  <span class="text-sm font-medium text-amber-900 dark:text-amber-100">
                    {if @locale == "cs", do: "Skóre rizika:", else: "Risk Score:"}
                  </span>
                  <span class="text-sm text-amber-800 dark:text-amber-200 font-mono">
                    {risk_score = safe_get_nested(@vetting, :nominee_risk_assessment, :risk_score) || 0
                    Float.round(risk_score * 100, 1)}%
                  </span>
                </div>
              <% end %>
              
    <!-- Evidence Against Nominee -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :evidence_against_nominee) && length(safe_get_nested(@vetting, :nominee_risk_assessment, :evidence_against_nominee) || []) > 0 do %>
                <div class="mt-4">
                  <h5 class="text-sm font-medium text-green-800 dark:text-green-200 mb-2">
                    {if @locale == "cs",
                      do: "Důkazy PROTI nominee vlastnictví:",
                      else: "Evidence AGAINST nominee arrangement:"}
                  </h5>
                  <ul class="space-y-1">
                    <%= for evidence <- (safe_get_nested(@vetting, :nominee_risk_assessment, :evidence_against_nominee) || []) do %>
                      <li class="flex items-start text-xs text-green-700 dark:text-green-300">
                        <svg
                          class="w-4 h-4 mr-2 mt-0.5 flex-shrink-0 text-green-600 dark:text-green-400"
                          fill="currentColor"
                          viewBox="0 0 20 20"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                            clip-rule="evenodd"
                          >
                          </path>
                        </svg>
                        {evidence}
                      </li>
                    <% end %>
                  </ul>
                </div>
              <% end %>
              
    <!-- Recommendations -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :recommendations) && length(safe_get_nested(@vetting, :nominee_risk_assessment, :recommendations) || []) > 0 do %>
                <div class="mt-4">
                  <h5 class="text-sm font-medium text-blue-800 dark:text-blue-200 mb-2">
                    {if @locale == "cs", do: "Doporučení:", else: "Recommendations:"}
                  </h5>
                  <ul class="space-y-1">
                    <%= for recommendation <- (safe_get_nested(@vetting, :nominee_risk_assessment, :recommendations) || []) do %>
                      <li class="flex items-start text-xs text-blue-700 dark:text-blue-300">
                        <svg
                          class="w-4 h-4 mr-2 mt-0.5 flex-shrink-0 text-blue-600 dark:text-blue-400"
                          fill="currentColor"
                          viewBox="0 0 20 20"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                            clip-rule="evenodd"
                          >
                          </path>
                        </svg>
                        {recommendation}
                      </li>
                    <% end %>
                  </ul>
                </div>
              <% end %>
              
    <!-- Missing Verifications -->
              <%= if safe_get_nested(@vetting, :nominee_risk_assessment, :missing_verifications) && length(safe_get_nested(@vetting, :nominee_risk_assessment, :missing_verifications) || []) > 0 do %>
                <div class="mt-4">
                  <h5 class="text-sm font-medium text-orange-800 dark:text-orange-200 mb-2">
                    {if @locale == "cs", do: "Chybějící ověření:", else: "Missing Verifications:"}
                  </h5>
                  <ul class="space-y-1">
                    <%= for missing <- (safe_get_nested(@vetting, :nominee_risk_assessment, :missing_verifications) || []) do %>
                      <li class="flex items-start text-xs text-orange-700 dark:text-orange-300">
                        <svg
                          class="w-4 h-4 mr-2 mt-0.5 flex-shrink-0 text-orange-600 dark:text-orange-400"
                          fill="currentColor"
                          viewBox="0 0 20 20"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                            clip-rule="evenodd"
                          >
                          </path>
                        </svg>
                        {missing}
                      </li>
                    <% end %>
                  </ul>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Modal Footer -->
        <div class="flex justify-end pt-4 mt-4 border-t border-gray-200 dark:border-gray-600">
          <button
            type="button"
            phx-click="close_modal"
            class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          >
            {if @locale == "cs", do: "Zavřít", else: "Close"}
          </button>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Helper Functions for Modals
  # ============================================================================

  defp risk_level_color(:minimal), do: "text-green-600 dark:text-green-400"
  defp risk_level_color(:low), do: "text-blue-600 dark:text-blue-400"
  defp risk_level_color(:medium), do: "text-yellow-600 dark:text-yellow-400"
  defp risk_level_color(:high), do: "text-orange-600 dark:text-orange-400"
  defp risk_level_color(:critical), do: "text-red-600 dark:text-red-400"
  defp risk_level_color(_), do: "text-gray-600 dark:text-gray-400"

  defp risk_level_label(:minimal, "cs"), do: "Minimální"
  defp risk_level_label(:minimal, _), do: "Minimal"
  defp risk_level_label(:low, "cs"), do: "Nízké"
  defp risk_level_label(:low, _), do: "Low"
  defp risk_level_label(:medium, "cs"), do: "Střední"
  defp risk_level_label(:medium, _), do: "Medium"
  defp risk_level_label(:high, "cs"), do: "Vysoké"
  defp risk_level_label(:high, _), do: "High"
  defp risk_level_label(:critical, "cs"), do: "Kritické"
  defp risk_level_label(:critical, _), do: "Critical"
  defp risk_level_label(level, _), do: to_string(level)

  defp source_label(:isir, "cs"), do: "ISIR"
  defp source_label(:court_cases, "cs"), do: "Soudy"
  defp source_label(:executors, "cs"), do: "Exekuce"
  defp source_label(:ares, "cs"), do: "ARES"
  defp source_label(:osint_legal, "cs"), do: "OSINT právní"
  defp source_label(:osint_economic, "cs"), do: "OSINT ekonomické"
  defp source_label(:osint_connections, "cs"), do: "OSINT propojení"
  defp source_label(:osint_media, "cs"), do: "OSINT média"
  defp source_label(:osint_breach, "cs"), do: "OSINT úniky"
  defp source_label(:osint_dark_web, "cs"), do: "OSINT dark web"
  defp source_label(:osint_email, "cs"), do: "OSINT email"
  defp source_label(:osint_social, "cs"), do: "OSINT sociální sítě"
  defp source_label(:osint_password, "cs"), do: "OSINT hesla"
  defp source_label(:osint_account_correlation, "cs"), do: "OSINT účty"
  defp source_label(:osint_supplier_risk, "cs"), do: "OSINT dodavatelé"
  defp source_label(:osint_company_affiliation, "cs"), do: "OSINT vazby firem"
  defp source_label(:osint_outsourcing_risk, "cs"), do: "OSINT outsourcing"
  defp source_label(:commercial_register, "cs"), do: "Obchodní rejstřík"
  defp source_label(:financial_statements, "cs"), do: "Účetní výkazy"
  defp source_label(:subsidiaries, "cs"), do: "Dceřiné společnosti"
  defp source_label(source, "cs"), do: to_string(source)

  defp source_label(:isir, _), do: "ISIR"
  defp source_label(:court_cases, _), do: "Court Cases"
  defp source_label(:executors, _), do: "Executions"
  defp source_label(:ares, _), do: "ARES"
  defp source_label(:osint_legal, _), do: "OSINT Legal"
  defp source_label(:osint_economic, _), do: "OSINT Economic"
  defp source_label(:osint_connections, _), do: "OSINT Connections"
  defp source_label(:osint_media, _), do: "OSINT Media"
  defp source_label(:osint_breach, _), do: "OSINT Breach"
  defp source_label(:osint_dark_web, _), do: "OSINT Dark Web"
  defp source_label(:osint_email, _), do: "OSINT Email"
  defp source_label(:osint_social, _), do: "OSINT Social"
  defp source_label(:osint_password, _), do: "OSINT Password"
  defp source_label(:osint_account_correlation, _), do: "OSINT Accounts"
  defp source_label(:osint_supplier_risk, _), do: "OSINT Suppliers"
  defp source_label(:osint_company_affiliation, _), do: "OSINT Company Links"
  defp source_label(:osint_outsourcing_risk, _), do: "OSINT Outsourcing"
  defp source_label(:commercial_register, _), do: "Commercial Register"
  defp source_label(:financial_statements, _), do: "Financial Statements"
  defp source_label(:subsidiaries, _), do: "Subsidiaries"
  defp source_label(source, _), do: to_string(source)

  defp finding_severity_color(:info), do: "border-blue-400"
  defp finding_severity_color(:warning), do: "border-yellow-400"
  defp finding_severity_color(:critical), do: "border-red-400"
  defp finding_severity_color(_), do: "border-gray-400"

  defp finding_severity_icon(:info) do
    Phoenix.HTML.raw("""
    <svg class="h-4 w-4 text-blue-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z" clip-rule="evenodd"></path>
    </svg>
    """)
  end

  defp finding_severity_icon(:warning) do
    Phoenix.HTML.raw("""
    <svg class="h-4 w-4 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z" clip-rule="evenodd"></path>
    </svg>
    """)
  end

  defp finding_severity_icon(:critical) do
    Phoenix.HTML.raw("""
    <svg class="h-4 w-4 text-red-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z" clip-rule="evenodd"></path>
    </svg>
    """)
  end

  defp finding_severity_icon(_) do
    Phoenix.HTML.raw("""
    <svg class="h-4 w-4 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z" clip-rule="evenodd"></path>
    </svg>
    """)
  end

  # ============================================================================
  # Translations
  # ============================================================================

  @translations %{
    "cs" => %{
      # Header & Navigation
      dashboard_title: "CER Panel",
      dashboard_subtitle: "Odolnost Kritických Subjektů - Zákony 266/2025 a 264/2025 Sb.",
      refresh: "Obnovit",
      tab_overview: "Přehled",
      tab_screening: "Prověřování",
      tab_vetting: "Ověřování",
      tab_risk: "Rizika",
      tab_monitoring: "Monitorování",

      # Overview metrics
      total_entities: "Celkem subjektů",
      compliance_rate: "Míra shody",
      active_monitors: "Aktivní monitory",
      todays_alerts: "Dnešní upozornění",
      risk_distribution: "Rozložení rizik",
      recent_alerts: "Nedávná upozornění",
      no_recent_alerts: "Žádná nedávná upozornění",
      quick_actions: "Rychlé akce",

      # Screening
      employee_screening_title: "Prověření zaměstnance",
      screen_employee: "Prověřit zaměstnance",
      full_name: "Celé jméno",
      birth_date: "Datum narození",
      position: "Pozice",
      position_placeholder: "IT administrátor",
      start_screening: "Zahájit prověření",
      recent_screenings: "Nedávná prověření",
      no_screenings: "Zatím nebyla provedena žádná prověření",
      screening_result: "Výsledek prověření",
      name: "Jméno",
      date: "Datum",

      # Screening Modes
      screening_mode: "Režim prověření",
      minimal_mode: "Minimální",
      minimal_mode_description: "Základní kontroly pro shodu se zákonem 266/2025 Sb.",
      law_compliance_only: "Pouze zákonná compliance",
      detailed_mode: "Detailní",
      detailed_mode_description: "Kompletní OSINT analýza se všemi zdroji",
      full_osint_analysis: "Plná OSINT analýza",

      # Vetting
      supplier_vetting_title: "Ověření dodavatele",
      vet_supplier: "Ověřit dodavatele",
      company_ico: "IČO společnosti",
      vetting_depth: "Hloubka ověření",
      include_subsidiaries: "Zahrnout dceřiné společnosti",
      start_vetting: "Zahájit ověření",
      recent_vettings: "Nedávná ověření",
      revet_all: "Přeověřit vše",
      vetting_id: "ID ověření",
      no_vettings: "Zatím nebyla provedena žádná ověření",
      vetting_result: "Výsledek ověření",
      loading_vetting_details: "Načítání detailů ověření",
      ico: "IČO",
      company: "Společnost",

      # Risk levels
      minimal: "Minimální",
      low: "Nízké",
      medium: "Střední",
      high: "Vysoké",
      critical: "Kritické",
      elevated: "Zvýšené",
      # Vetting depth levels (only standard and comprehensive for supplier vetting)
      standard: "Standardní",
      comprehensive: "Komplexní",

      # Risk tab
      risk_overview: "Přehled hodnocení rizik",
      risk_level_definitions: "Definice úrovní rizik",
      no_issues_found: "Žádné problémy nenalezeny",
      minor_issues: "Drobné problémy",
      some_concerns: "Některé obavy",
      significant_concerns: "Významné obavy",
      major_issues: "Závažné problémy",
      compliance_thresholds: "Prahy shody",
      threshold: "práh",
      compliance_explanation:
        "Subjekty se skóre rizika nad 0,5 jsou označeny jako nevyhovující a vyžadují nápravu podle zákona CER 266/2025 Sb.",
      risk_distribution_analysis: "Analýza rozložení rizik",
      chart_coming_soon: "Vizualizace grafu bude k dispozici ve fázi 3B",
      epistemic_factors: "Epistemické rizikové faktory",
      legal: "Právní",
      legal_desc: "Insolvence, soudní případy, exekuce",
      financial: "Finanční",
      financial_desc: "Kapitálová přiměřenost, ziskovost",
      operational: "Provozní",
      operational_desc: "Indikátory kontinuity podnikání",
      compliance: "Shoda",
      compliance_desc: "Regulatorní porušení",

      # Monitoring
      continuous_monitoring_title: "Spuštění kontinuálního monitorování",
      entity_id_ico: "ID subjektu (IČO)",
      alert_threshold: "Práh upozornění",
      check_interval_min: "Interval kontroly (min)",
      start_monitoring: "Spustit monitorování",
      active_monitors_title: "Aktivní monitory",
      no_monitors: "Žádné aktivní monitory",
      entity: "Subjekt",
      interval: "Interval",
      last_check: "Poslední kontrola",
      actions: "Akce",
      stop: "Zastavit",
      monitored_sources: "Monitorované zdroje",

      # Source descriptions
      isir_desc: "Insolvenční rejstřík",
      or_desc: "Obchodní rejstřík",
      infosoud_desc: "Soudní spisy",
      exekuce_desc: "Exekuční řízení",
      ares_desc: "Administrativní registr ekonomických subjektů",
      media_desc: "Monitoring médií",

      # General
      loading: "Načítání dat panelu...",
      status: "Stav",
      active: "Aktivní",
      inactive: "Neaktivní",
      planned: "Plánováno",
      compliant: "Vyhovující",
      non_compliant: "Nevyhovující",
      risk_score: "Skóre rizika",
      risk_level: "Úroveň rizika",
      findings: "Nálezy",
      recommendations: "Doporučení",
      beneficial_owners: "Skuteční majitelé"
    },
    "en" => %{
      # Header & Navigation
      dashboard_title: "CER Compliance Dashboard",
      dashboard_subtitle: "Critical Entity Resilience - Laws 266/2025 & 264/2025 Sb.",
      refresh: "Refresh",
      tab_overview: "Overview",
      tab_screening: "Screening",
      tab_vetting: "Vetting",
      tab_risk: "Risk",
      tab_monitoring: "Monitoring",

      # Overview metrics
      total_entities: "Total Entities",
      compliance_rate: "Compliance Rate",
      active_monitors: "Active Monitors",
      todays_alerts: "Today's Alerts",
      risk_distribution: "Risk Distribution",
      recent_alerts: "Recent Alerts",
      no_recent_alerts: "No recent alerts",
      quick_actions: "Quick Actions",

      # Screening
      employee_screening_title: "Employee Screening",
      screen_employee: "Screen Employee",
      full_name: "Full Name",
      birth_date: "Birth Date",
      position: "Position",
      position_placeholder: "IT Administrator",
      start_screening: "Start Screening",
      recent_screenings: "Recent Screenings",
      no_screenings: "No screenings performed yet",
      screening_result: "Screening Result",
      name: "Name",
      date: "Date",

      # Screening Modes
      screening_mode: "Screening Mode",
      minimal_mode: "Minimal",
      minimal_mode_description: "Basic checks for Law 266/2025 compliance",
      law_compliance_only: "Law compliance only",
      detailed_mode: "Detailed",
      detailed_mode_description: "Comprehensive OSINT analysis with all sources",
      full_osint_analysis: "Full OSINT analysis",

      # Vetting
      supplier_vetting_title: "Supplier Vetting",
      vet_supplier: "Vet Supplier",
      company_ico: "Company ICO",
      vetting_depth: "Vetting Depth",
      include_subsidiaries: "Include Subsidiaries",
      start_vetting: "Start Vetting",
      recent_vettings: "Recent Vettings",
      revet_all: "Re-vet All",
      vetting_id: "Vetting ID",
      no_vettings: "No vettings performed yet",
      vetting_result: "Vetting Result",
      loading_vetting_details: "Loading vetting details",
      ico: "ICO",
      company: "Company",

      # Risk levels
      minimal: "Minimal",
      low: "Low",
      medium: "Medium",
      high: "High",
      critical: "Critical",
      elevated: "Elevated",
      standard: "Standard",
      comprehensive: "Comprehensive",

      # Risk tab
      risk_overview: "Risk Assessment Overview",
      risk_level_definitions: "Risk Level Definitions",
      no_issues_found: "No issues found",
      minor_issues: "Minor issues",
      some_concerns: "Some concerns",
      significant_concerns: "Significant concerns",
      major_issues: "Major issues",
      compliance_thresholds: "Compliance Thresholds",
      threshold: "threshold",
      compliance_explanation:
        "Entities with risk score above 0.5 are marked as non-compliant and require remediation per CER Law 266/2025 Sb.",
      risk_distribution_analysis: "Risk Distribution Analysis",
      chart_coming_soon: "Chart visualization coming in Phase 3B",
      epistemic_factors: "Epistemic Risk Factors",
      legal: "Legal",
      legal_desc: "Insolvency, court cases, executions",
      financial: "Financial",
      financial_desc: "Capital adequacy, profitability",
      operational: "Operational",
      operational_desc: "Business continuity indicators",
      compliance: "Compliance",
      compliance_desc: "Regulatory violations",

      # Monitoring
      continuous_monitoring_title: "Start Continuous Monitoring",
      entity_id_ico: "Entity ID (ICO)",
      alert_threshold: "Alert Threshold",
      check_interval_min: "Check Interval (min)",
      start_monitoring: "Start Monitoring",
      active_monitors_title: "Active Monitors",
      no_monitors: "No active monitors",
      entity: "Entity",
      interval: "Interval",
      last_check: "Last Check",
      actions: "Actions",
      stop: "Stop",
      monitored_sources: "Monitored Sources",

      # Source descriptions
      isir_desc: "Insolvency Register",
      or_desc: "Commercial Register",
      infosoud_desc: "Court case filings",
      exekuce_desc: "Execution proceedings",
      ares_desc: "Administrative Register of Economic Subjects",
      media_desc: "News monitoring",

      # General
      loading: "Loading dashboard data...",
      status: "Status",
      active: "Active",
      inactive: "Inactive",
      planned: "Planned",
      compliant: "Compliant",
      non_compliant: "Non-Compliant",
      risk_score: "Risk Score",
      risk_level: "Risk Level",
      findings: "Findings",
      recommendations: "Recommendations",
      beneficial_owners: "Beneficial Owners"
    }
  }

  defp t(locale, key) do
    get_in(@translations, [locale, key]) || get_in(@translations, ["en", key]) || to_string(key)
  end

  # ARCHER SUPREME FIX: Handle both string and atom keys in owner data
  # Production data has string keys ("name") but template expects atoms (:name)
  # Using Map.get/2 for safe access (no UnsafeMapAccess violations)
  defp get_owner_name(owner) when is_map(owner) do
    Map.get(owner, :name) || Map.get(owner, "name")
  end

  defp get_owner_name(_), do: nil

  defp get_owner_share(owner) when is_map(owner) do
    Map.get(owner, :share) || Map.get(owner, "share")
  end

  defp get_owner_share(_), do: nil

  defp get_owner_ownership(owner) when is_map(owner) do
    Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage")
  end

  defp get_owner_ownership(_), do: nil

  defp get_owner_role(owner) when is_map(owner) do
    Map.get(owner, :role) || Map.get(owner, "role")
  end

  defp get_owner_role(_), do: nil

  defp safe_to_number(value) when is_number(value), do: value

  defp safe_to_number(value) when is_binary(value) do
    case Float.parse(value) do
      {num, _} -> num
      :error -> 0
    end
  end

  defp safe_to_number(_), do: 0

  defp safe_beneficial_owners(vetting) when is_map(vetting) do
    case Map.get(vetting, :beneficial_owners) do
      owners when is_list(owners) ->
        # Verify each owner is a valid map
        Enum.filter(owners, &is_map/1)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp safe_beneficial_owners(_), do: []

  defp safe_legal_issues(vetting) when is_map(vetting) do
    case Map.get(vetting, :legal_issues) do
      issues when is_list(issues) ->
        Enum.filter(issues, &is_map/1)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp safe_legal_issues(_), do: []

  # ARCHER SUPREME FIX EXTENSION: Handle vetting data string/atom key issues
  defp get_vetting_field(vetting, field) when is_map(vetting) and is_atom(field) do
    field_string = Atom.to_string(field)
    vetting[field] || vetting[field_string]
  end

  defp get_vetting_field(_, _), do: nil

  defp safe_get_nested(map, key1, key2) when is_map(map) do
    case get_vetting_field(map, key1) do
      nested_map when is_map(nested_map) ->
        get_vetting_field(nested_map, key2)

      _ ->
        nil
    end
  end

  defp safe_get_nested(_, _, _), do: nil
end
