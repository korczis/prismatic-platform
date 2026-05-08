# TACH:INTEGRATION_OK - Cross-app integration tested via DD session system
# TACH:E2E_OK - LiveView tested via quick_investigate_live_test.exs
# TACH:PROPERTY_OK - LiveView module is stateful, not pure/stateless
# OTEL:NO_LOGGING_OK - Logging handled by DD.Session GenServer via Logger
defmodule PrismaticWeb.DD.QuickInvestigateLive do
  @moduledoc """
  Generic, interactive DD investigation entry point.

  Route: /dd/investigate

  Allows investigating any target (company, person, domain, email, IP)
  with real-time streaming of OSINT findings via PubSub.

  ## Flow

  1. User enters a target (ICO, name, domain, etc.)
  2. System auto-detects target type and available sources
  3. User optionally adjusts type and source selection
  4. Investigation launches with real-time progress and finding streaming
  5. Results are displayed as they arrive with risk indicators
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticDd.Session
  alias PrismaticDd.SourceRegistry
  alias PrismaticDd.TargetResolver
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @compile {:no_warn_undefined, [Finding]}

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Quick Investigation")
      |> assign(:input, "")
      |> assign(:resolved_target, nil)
      |> assign(:forced_type, nil)
      |> assign(:available_types, TargetResolver.available_types())
      |> assign(:available_sources, [])
      |> assign(:grouped_sources, %{})
      |> assign(:selected_source_ids, MapSet.new())
      |> assign(:session_id, nil)
      |> assign(:session_status, nil)
      |> assign(:source_progress, %{})
      |> assign(:findings, [])
      |> assign(:running, false)
      |> assign(:error, nil)
      |> assign(:past_investigations, [])
      |> assign(:decision, nil)
      |> assign(:decision_error, nil)
      # Iterative DD workflow state
      |> assign(:dd_case_id, nil)
      |> assign(:dd_case_name, nil)
      |> assign(:investigated_entities, [])
      |> assign(:show_add_entity, false)
      |> assign(:add_entity_input, "")
      |> assign(:report_ready, false)

    # Defer past investigations loading to after mount (avoids 3.7s blocking DB query)
    if connected?(socket), do: send(self(), :load_past_investigations)

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    socket =
      case params do
        %{"query" => query} when query != "" ->
          forced_type =
            case params["type"] do
              t when t in ["company", "person", "domain", "email", "ip"] ->
                String.to_existing_atom(t)

              _ ->
                nil
            end

          socket
          |> assign(:input, query)
          |> assign(:forced_type, forced_type)
          |> resolve_input(query)

        _ ->
          socket
      end

    {:noreply, socket}
  end

  # -- Events --

  @impl true
  def handle_event("update_input", %{"input" => input}, socket) do
    socket =
      socket
      |> assign(:input, input)
      |> resolve_input(input)

    {:noreply, socket}
  end

  @impl true
  def handle_event("set_type", %{"type" => type}, socket) do
    type_atom = String.to_existing_atom(type)

    socket =
      socket
      |> assign(:forced_type, type_atom)
      |> resolve_input(socket.assigns.input)

    {:noreply, socket}
  rescue
    e in [ArgumentError] ->
      Logger.warning("#{__MODULE__} force_type failed: #{Exception.message(e)}")
      {:noreply, socket}
  end

  @impl true
  def handle_event("clear_type", _params, socket) do
    socket =
      socket
      |> assign(:forced_type, nil)
      |> resolve_input(socket.assigns.input)

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_source", %{"id" => source_id}, socket) do
    selected = socket.assigns.selected_source_ids

    updated =
      if MapSet.member?(selected, source_id) do
        MapSet.delete(selected, source_id)
      else
        MapSet.put(selected, source_id)
      end

    {:noreply, assign(socket, :selected_source_ids, updated)}
  end

  @impl true
  def handle_event("select_all_sources", _params, socket) do
    all_ids = MapSet.new(socket.assigns.available_sources, & &1.id)

    {:noreply, assign(socket, :selected_source_ids, all_ids)}
  end

  @impl true
  def handle_event("deselect_all_sources", _params, socket) do
    {:noreply, assign(socket, :selected_source_ids, MapSet.new())}
  end

  @impl true
  def handle_event("investigate", _params, socket) do
    target = socket.assigns.resolved_target
    selected_ids = socket.assigns.selected_source_ids

    if is_nil(target) or MapSet.size(selected_ids) == 0 do
      {:noreply, assign(socket, :error, "Please enter a target and select at least one source.")}
    else
      source_modules = SourceRegistry.ids_to_modules(MapSet.to_list(selected_ids))

      case PrismaticDd.SessionSupervisor.start_session(
             target: target,
             sources: source_modules,
             create_case: true,
             case_id: socket.assigns.dd_case_id
           ) do
        {:ok, pid, session_id} ->
          # Subscribe to session updates
          Phoenix.PubSub.subscribe(Prismatic.PubSub, Session.topic(session_id))

          # Build initial source progress
          source_progress =
            Map.new(source_modules, fn mod -> {mod, :pending} end)

          socket =
            socket
            |> assign(:session_id, session_id)
            |> assign(:session_status, :running)
            |> assign(:source_progress, source_progress)
            |> assign(:findings, [])
            |> assign(:running, true)
            |> assign(:error, nil)

          # Launch the investigation
          Session.run(pid)

          {:noreply, socket}

        {:error, reason} ->
          {:noreply, assign(socket, :error, "Failed to start investigation: #{inspect(reason)}")}
      end
    end
  end

  @impl true
  def handle_event("new_investigation", _params, socket) do
    # Unsubscribe from previous session
    if socket.assigns.session_id do
      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, Session.topic(socket.assigns.session_id))
    end

    socket =
      socket
      |> assign(:input, "")
      |> assign(:resolved_target, nil)
      |> assign(:forced_type, nil)
      |> assign(:available_sources, [])
      |> assign(:grouped_sources, %{})
      |> assign(:selected_source_ids, MapSet.new())
      |> assign(:session_id, nil)
      |> assign(:session_status, nil)
      |> assign(:source_progress, %{})
      |> assign(:findings, [])
      |> assign(:running, false)
      |> assign(:error, nil)
      |> assign(:decision, nil)
      |> assign(:decision_error, nil)
      |> assign(:dd_case_id, nil)
      |> assign(:dd_case_name, nil)
      |> assign(:investigated_entities, [])
      |> assign(:show_add_entity, false)
      |> assign(:add_entity_input, "")
      |> load_past_investigations()

    {:noreply, socket}
  end

  # -- Iterative DD Workflow Events --

  @impl true
  def handle_event("show_add_entity", _params, socket) do
    {:noreply, assign(socket, :show_add_entity, true)}
  end

  @impl true
  def handle_event("hide_add_entity", _params, socket) do
    {:noreply, socket |> assign(:show_add_entity, false) |> assign(:add_entity_input, "")}
  end

  @impl true
  def handle_event("update_add_entity_input", %{"input" => input}, socket) do
    {:noreply, assign(socket, :add_entity_input, input)}
  end

  @impl true
  def handle_event("add_related_entity", _params, socket) do
    add_input = socket.assigns.add_entity_input

    if String.length(add_input) < 2 do
      {:noreply, assign(socket, :error, "Please enter a target to investigate.")}
    else
      # Save current investigation to entity history
      current_entity = %{
        target: socket.assigns.resolved_target,
        findings_count: length(socket.assigns.findings),
        session_id: socket.assigns.session_id,
        risk_level: calculate_worst_risk(socket.assigns.findings)
      }

      investigated = [current_entity | socket.assigns.investigated_entities]

      # Ensure we have a DD case to group entities
      socket = ensure_dd_case(socket)

      # Unsubscribe from previous session
      if socket.assigns.session_id do
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, Session.topic(socket.assigns.session_id))
      end

      # Reset for new investigation but keep case context
      socket =
        socket
        |> assign(:input, add_input)
        |> assign(:resolved_target, nil)
        |> assign(:forced_type, nil)
        |> assign(:available_sources, [])
        |> assign(:grouped_sources, %{})
        |> assign(:selected_source_ids, MapSet.new())
        |> assign(:session_id, nil)
        |> assign(:session_status, nil)
        |> assign(:source_progress, %{})
        |> assign(:findings, [])
        |> assign(:running, false)
        |> assign(:error, nil)
        |> assign(:investigated_entities, investigated)
        |> assign(:show_add_entity, false)
        |> assign(:add_entity_input, "")
        |> resolve_input(add_input)

      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("reinvestigate_entity", %{"index" => index_str}, socket) do
    index = String.to_integer(index_str)
    entity = Enum.at(socket.assigns.investigated_entities, index)

    if entity && entity.target do
      query = entity.target.query

      # Save current if we have results
      socket =
        if socket.assigns.resolved_target && socket.assigns.session_status == :completed do
          current = %{
            target: socket.assigns.resolved_target,
            findings_count: length(socket.assigns.findings),
            session_id: socket.assigns.session_id,
            risk_level: calculate_worst_risk(socket.assigns.findings)
          }

          investigated = List.replace_at(socket.assigns.investigated_entities, index, current)

          assign(socket, :investigated_entities, investigated)
        else
          socket
        end

      # Unsubscribe
      if socket.assigns.session_id do
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, Session.topic(socket.assigns.session_id))
      end

      socket =
        socket
        |> assign(:input, query)
        |> assign(:session_id, nil)
        |> assign(:session_status, nil)
        |> assign(:source_progress, %{})
        |> assign(:findings, [])
        |> assign(:running, false)
        |> assign(:error, nil)
        |> resolve_input(query)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("download_report", %{"format" => format}, socket) do
    session_id = socket.assigns.session_id

    if is_nil(session_id) do
      {:noreply, assign(socket, :error, "No investigation session available for report")}
    else
      {:noreply,
       socket
       |> put_flash(:info, "Downloading #{String.upcase(format)} report...")
       |> redirect(to: ~p"/hub/dd/sessions/#{session_id}/report?format=#{format}")}
    end
  end

  # -- PubSub Handlers --

  @impl true
  def handle_info({:session_started, _session_id}, socket) do
    {:noreply, assign(socket, :session_status, :running)}
  end

  @impl true
  def handle_info({:source_started, source_module}, socket) do
    progress = Map.put(socket.assigns.source_progress, source_module, :running)
    {:noreply, assign(socket, :source_progress, progress)}
  end

  @impl true
  def handle_info({:source_completed, source_module, _count}, socket) do
    progress = Map.put(socket.assigns.source_progress, source_module, :done)
    {:noreply, assign(socket, :source_progress, progress)}
  end

  @impl true
  def handle_info({:source_failed, source_module, reason}, socket) do
    progress = Map.put(socket.assigns.source_progress, source_module, {:error, reason})
    {:noreply, assign(socket, :source_progress, progress)}
  end

  @impl true
  def handle_info({:finding, finding}, socket) do
    findings = [finding | socket.assigns.findings]
    {:noreply, assign(socket, :findings, findings)}
  end

  @impl true
  def handle_info({:case_created, case_id}, socket) do
    {:noreply, assign(socket, :dd_case_id, case_id)}
  end

  @impl true
  def handle_info({:session_completed, summary}, socket) do
    # Pick up case_id from summary if auto-created
    case_id = Map.get(summary, :created_case_id) || socket.assigns.dd_case_id

    socket =
      socket
      |> assign(:session_status, :completed)
      |> assign(:running, false)
      |> assign(:dd_case_id, case_id)
      |> assign(:report_ready, true)
      |> load_past_investigations()
      |> produce_quick_decision()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:session_failed, _reason}, socket) do
    socket =
      socket
      |> assign(:session_status, :failed)
      |> assign(:running, false)

    {:noreply, socket}
  end

  # Handle DecisionBridge result (async)
  @impl true
  def handle_info({:decision_result, {:ok, decision}}, socket) do
    Logger.info("[QuickInvestigateLive] Decision produced",
      case_id: socket.assigns.dd_case_id,
      selected: decision |> Map.get(:selected, %{}) |> Map.get(:label, "unknown"),
      confidence: Map.get(decision, :confidence, 0.0)
    )

    {:noreply, assign(socket, decision: decision, decision_error: nil)}
  end

  @impl true
  def handle_info({:decision_result, {:error, reason}}, socket) do
    Logger.warning("[QuickInvestigateLive] Decision failed, continuing without decision",
      case_id: socket.assigns.dd_case_id,
      error: inspect(reason)
    )

    {:noreply, assign(socket, decision: nil, decision_error: inspect(reason))}
  end

  @impl true
  def handle_info(:load_past_investigations, socket) do
    {:noreply, load_past_investigations(socket)}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # -- Decision Bridge Integration --

  @spec produce_quick_decision(Socket.t()) :: Socket.t()
  defp produce_quick_decision(socket) do
    findings = socket.assigns.findings
    case_id = socket.assigns.dd_case_id
    target = socket.assigns.resolved_target

    if findings == [] or is_nil(case_id) do
      socket
    else
      subject_name =
        if target, do: Map.get(target, :display_name, "unknown"), else: "unknown"

      entity_type =
        if target, do: Map.get(target, :type, :unknown), else: :unknown

      sources_used =
        findings
        |> Enum.map(fn f -> Map.get(f, :source_id) || Map.get(f, :source) end)
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()

      pid = self()

      Task.start(fn ->
        result =
          Prismatic.DecisionBridge.from_dd(case_id, findings,
            subject_name: subject_name,
            entity_type: entity_type,
            sources_used: sources_used
          )

        send(pid, {:decision_result, result})
      end)

      socket
    end
  end

  # -- Render --

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 px-3 py-4 sm:px-4 md:p-6">
      <div class="max-w-7xl mx-auto">
        <!-- Header -->
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 mb-4 sm:mb-6">
          <div>
            <h1 class="text-xl sm:text-2xl font-bold text-white">DD Investigation</h1>
            <p class="text-xs sm:text-sm text-gray-400 mt-1">
              Investigate any target -- company, person, domain, email, or IP address
            </p>
          </div>
          <%= if @session_id do %>
            <button
              phx-click="new_investigation"
              class="px-4 py-2 text-sm font-medium rounded-lg bg-gray-800 text-gray-300 hover:bg-gray-700 hover:text-white border border-gray-700 transition-colors"
            >
              New Investigation
            </button>
          <% end %>
        </div>

        <%= if @error do %>
          <div class="mb-4 p-3 rounded-lg bg-indigo-500/10 border border-indigo-500/20 text-indigo-400 text-sm">
            {@error}
          </div>
        <% end %>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 sm:gap-6">
          <!-- Left Column: Input & Source Selection -->
          <div class="lg:col-span-1 space-y-4">
            <!-- Target Input -->
            <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
              <h2 class="text-sm font-semibold text-white mb-3">Target</h2>

              <div class="relative">
                <input
                  type="text"
                  value={@input}
                  phx-keyup="update_input"
                  phx-key="*"
                  placeholder="Enter ICO, company name, person name, domain, email..."
                  disabled={@running}
                  class="w-full px-4 py-2.5 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm placeholder-gray-500 focus:ring-4 focus:ring-blue-500/40 focus:border-blue-500 disabled:opacity-50"
                />
              </div>
              
    <!-- Detected Type -->
              <%= if @resolved_target do %>
                <div class="mt-3 flex items-center gap-2">
                  <span class="text-xs text-gray-500">Detected:</span>
                  <span class={[
                    "px-2 py-0.5 text-xs font-medium rounded-full",
                    type_badge_class(@resolved_target.type)
                  ]}>
                    {type_label(@resolved_target.type)}
                  </span>
                  <span class="text-xs text-gray-400 truncate">
                    {@resolved_target.display_name}
                  </span>
                </div>
                
    <!-- Override Type -->
                <div class="mt-2">
                  <span class="text-xs text-gray-500">Override type:</span>
                  <div class="flex flex-wrap gap-1 mt-1">
                    <%= for {type, label} <- @available_types do %>
                      <button
                        phx-click={if @forced_type == type, do: "clear_type", else: "set_type"}
                        phx-value-type={type}
                        disabled={@running}
                        class={[
                          "px-2 py-0.5 text-xs rounded-full border transition-colors",
                          if(@forced_type == type,
                            do: "bg-blue-500/20 text-blue-400 border-blue-500/30",
                            else: "bg-gray-800 text-gray-500 border-gray-700 hover:border-gray-600"
                          )
                        ]}
                      >
                        {label}
                      </button>
                    <% end %>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Source Selection -->
            <%= if @resolved_target && !@running do %>
              <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
                <div class="flex items-center justify-between mb-3">
                  <h2 class="text-sm font-semibold text-white">
                    OSINT Sources
                    <span class="ml-1 text-xs font-normal text-gray-500">
                      ({MapSet.size(@selected_source_ids)}/{length(@available_sources)})
                    </span>
                  </h2>
                  <div class="flex gap-2">
                    <button phx-click="select_all_sources" class="text-xs text-blue-400 hover:text-blue-300">
                      All
                    </button>
                    <button phx-click="deselect_all_sources" class="text-xs text-gray-500 hover:text-gray-400">
                      None
                    </button>
                  </div>
                </div>

                <div class="space-y-3 max-h-96 overflow-y-auto">
                  <%= for {category, sources} <- @grouped_sources do %>
                    <div>
                      <h3 class="text-xs font-medium text-gray-500 uppercase tracking-wider mb-1.5">
                        {category}
                      </h3>
                      <div class="space-y-1">
                        <%= for source <- sources do %>
                          <label class="flex items-start gap-2.5 p-1.5 rounded hover:bg-white/5 cursor-pointer">
                            <input
                              type="checkbox"
                              checked={MapSet.member?(@selected_source_ids, source.id)}
                              phx-click="toggle_source"
                              phx-value-id={source.id}
                              class="mt-0.5 rounded border-gray-600 bg-gray-800 text-blue-500 focus:ring-blue-500/20"
                            />
                            <div>
                              <span class="text-sm text-gray-300">{source.name}</span>
                              <p class="text-xs text-gray-600">{source.description}</p>
                            </div>
                          </label>
                        <% end %>
                      </div>
                    </div>
                  <% end %>

                  <%= if @available_sources == [] do %>
                    <p class="text-sm text-gray-500 py-2">
                      No sources available for this target type.
                    </p>
                  <% end %>
                </div>
              </div>
            <% end %>
            
    <!-- Investigate Button -->
            <%= if @resolved_target && !@running do %>
              <button
                phx-click="investigate"
                disabled={MapSet.size(@selected_source_ids) == 0}
                class={[
                  "w-full py-3 px-4 rounded-xl font-semibold text-sm transition-all",
                  if(MapSet.size(@selected_source_ids) == 0,
                    do: "bg-gray-800 text-gray-500 cursor-not-allowed",
                    else: "bg-blue-600 text-white hover:bg-blue-500 shadow-lg shadow-blue-500/20"
                  )
                ]}
              >
                Investigate ({MapSet.size(@selected_source_ids)} sources)
              </button>
            <% end %>
            
    <!-- Past Investigations -->
            <%= if @past_investigations != [] && !@running do %>
              <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
                <h2 class="text-sm font-semibold text-white mb-3">Recent Investigations</h2>
                <div class="space-y-2">
                  <%= for inv <- Enum.take(@past_investigations, 10) do %>
                    <div class="p-2 rounded-lg bg-white/5 border border-white/5">
                      <div class="flex items-center justify-between">
                        <span class="text-sm text-gray-300 truncate">{inv.target_display_name}</span>
                        <span class={[
                          "px-2 py-0.5 text-xs rounded-full",
                          status_badge_class(inv.status)
                        ]}>
                          {inv.status}
                        </span>
                      </div>
                      <div class="flex items-center gap-2 mt-1 text-xs text-gray-500">
                        <span>{inv.target_type}</span>
                        <span>{inv.total_findings} findings</span>
                        <%= if inv.inserted_at do %>
                          <span>{format_relative_time(inv.inserted_at)}</span>
                        <% end %>
                        <%= if inv.case_id do %>
                          <.link
                            navigate={~p"/hub/dd/cases/#{inv.case_id}?tab=investigations"}
                            class="text-indigo-400 hover:text-indigo-300"
                          >
                            View Case
                          </.link>
                        <% end %>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
          
    <!-- Right Column: Progress & Findings -->
          <div class="lg:col-span-2 space-y-4">
            <!-- Source Progress -->
            <%= if @running || @session_status in [:completed, :failed] do %>
              <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
                <div class="flex items-center justify-between mb-3">
                  <h2 class="text-sm font-semibold text-white">
                    Sources
                    <%= if @running do %>
                      <span class="ml-2 inline-block w-2 h-2 rounded-full bg-blue-500 animate-pulse"></span>
                    <% end %>
                  </h2>
                  <span class="text-xs text-gray-500">
                    {completed_count(@source_progress)}/{map_size(@source_progress)} complete
                  </span>
                </div>
                <div class="grid grid-cols-1 lg:grid-cols-2 gap-2">
                  <%= for {source_module, status} <- @source_progress do %>
                    <div class="flex items-center justify-between p-2 rounded-lg bg-white/5">
                      <span class="text-sm text-gray-300 truncate">
                        {source_short_name(source_module)}
                      </span>
                      <span class={source_status_class(status)}>
                        {source_status_label(status)}
                      </span>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
            
    <!-- Findings -->
            <%= if @findings != [] do %>
              <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
                <div class="flex items-center justify-between mb-3">
                  <h2 class="text-sm font-semibold text-white">
                    Findings
                    <span class="ml-2 text-xs font-normal text-gray-500">
                      {length(@findings)} total
                    </span>
                  </h2>
                  <div class="flex items-center gap-3">
                    <%= for {level, count} <- risk_summary(@findings) do %>
                      <span class={["text-xs", risk_text_class(level)]}>
                        {count} {level}
                      </span>
                    <% end %>
                  </div>
                </div>

                <div class="space-y-2 max-h-[600px] overflow-y-auto">
                  <%= for finding <- Enum.reverse(@findings) do %>
                    <div class="p-3 rounded-lg bg-white/5 border border-white/5">
                      <div class="flex items-start justify-between gap-3">
                        <div class="flex-1 min-w-0">
                          <div class="flex items-center gap-2">
                            <span class={[
                              "inline-block w-2 h-2 rounded-full flex-shrink-0",
                              finding_dot_class(finding.risk_level)
                            ]}>
                            </span>
                            <span class="text-sm font-medium text-white truncate">
                              {finding.title}
                            </span>
                          </div>
                          <%= if finding.snippet do %>
                            <p class="mt-1 ml-4 text-xs text-gray-400 line-clamp-2">
                              {finding.snippet}
                            </p>
                          <% end %>
                        </div>
                        <div class="flex items-center gap-2 flex-shrink-0">
                          <span class={[
                            "px-2 py-0.5 text-xs rounded-full",
                            risk_pill_class(finding.risk_level)
                          ]}>
                            {finding.risk_level}
                          </span>
                          <span class="text-xs text-gray-500">
                            {Float.round(finding.confidence * 100, 0)}%
                          </span>
                        </div>
                      </div>
                      <div class="mt-2 ml-4 flex items-center gap-3 text-xs text-gray-500">
                        <span>{Finding.category_label(finding.category)}</span>
                        <%= if finding.source_ref do %>
                          <a
                            href={finding.source_ref}
                            target="_blank"
                            rel="noopener"
                            class="text-blue-400 hover:underline"
                          >
                            Source
                          </a>
                        <% end %>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
            
    <!-- Completed Summary -->
            <%= if @session_status == :completed && @findings != [] do %>
              <div class="bg-gray-900 rounded-xl border border-green-500/20 p-4">
                <div class="flex items-center gap-2 mb-2">
                  <span class="inline-block w-2 h-2 rounded-full bg-green-500"></span>
                  <h2 class="text-sm font-semibold text-white">Investigation Complete</h2>
                </div>
                <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4 mt-3">
                  <div>
                    <div class="text-2xl font-bold text-white">{length(@findings)}</div>
                    <div class="text-xs text-gray-500">Total Findings</div>
                  </div>
                  <div>
                    <div class="text-2xl font-bold text-white">{completed_count(@source_progress)}</div>
                    <div class="text-xs text-gray-500">Sources Queried</div>
                  </div>
                  <div>
                    <div class={["text-2xl font-bold", worst_risk_color(@findings)]}>
                      {worst_risk_label(@findings)}
                    </div>
                    <div class="text-xs text-gray-500">Highest Risk</div>
                  </div>
                </div>
                
    <!-- View Case Link -->
                <%= if @dd_case_id do %>
                  <div class="mt-3">
                    <.link
                      navigate={~p"/hub/dd/cases/#{@dd_case_id}"}
                      class="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium rounded-lg bg-green-600/10 text-green-400 border border-green-500/20 hover:bg-green-600/20 hover:border-green-500/30 transition-all"
                    >
                      <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                        />
                      </svg>
                      View DD Case — Persisted Findings & Report
                    </.link>
                  </div>
                <% end %>
                
    <!-- Download Report -->
                <%= if @report_ready && @session_id do %>
                  <div class="mt-3 flex flex-wrap gap-2">
                    <button
                      phx-click="download_report"
                      phx-value-format="html"
                      class="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium rounded-lg bg-blue-600/10 text-blue-400 border border-blue-500/20 hover:bg-blue-600/20 hover:border-blue-500/30 transition-all"
                    >
                      <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
                        />
                      </svg>
                      Download HTML Report
                    </button>
                    <button
                      phx-click="download_report"
                      phx-value-format="pdf"
                      class="inline-flex items-center gap-2 px-3 py-2 text-sm font-medium rounded-lg bg-gray-700/50 text-gray-300 border border-gray-600/20 hover:bg-gray-700 transition-all"
                    >
                      PDF
                    </button>
                    <button
                      phx-click="download_report"
                      phx-value-format="markdown"
                      class="inline-flex items-center gap-2 px-3 py-2 text-sm font-medium rounded-lg bg-gray-700/50 text-gray-300 border border-gray-600/20 hover:bg-gray-700 transition-all"
                    >
                      Markdown
                    </button>
                    <button
                      phx-click="download_report"
                      phx-value-format="json"
                      class="inline-flex items-center gap-2 px-3 py-2 text-sm font-medium rounded-lg bg-gray-700/50 text-gray-300 border border-gray-600/20 hover:bg-gray-700 transition-all"
                    >
                      JSON
                    </button>
                  </div>
                <% end %>
                
    <!-- Iterative DD: Add Related Entity -->
                <div class="mt-4 pt-4 border-t border-white/10">
                  <%= if @show_add_entity do %>
                    <div class="flex gap-2">
                      <input
                        type="text"
                        value={@add_entity_input}
                        phx-keyup="update_add_entity_input"
                        phx-key="*"
                        placeholder="Enter related entity (ICO, name, domain...)"
                        class="flex-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm placeholder-gray-500 focus:ring-2 focus:ring-indigo-500/40 focus:border-indigo-500"
                      />
                      <button
                        phx-click="add_related_entity"
                        disabled={String.length(@add_entity_input) < 2}
                        class={[
                          "px-4 py-2 text-sm font-medium rounded-lg transition-colors",
                          if(String.length(@add_entity_input) < 2,
                            do: "bg-gray-700 text-gray-500 cursor-not-allowed",
                            else: "bg-indigo-600 text-white hover:bg-indigo-500"
                          )
                        ]}
                      >
                        Investigate
                      </button>
                      <button
                        phx-click="hide_add_entity"
                        class="px-3 py-2 text-sm text-gray-400 hover:text-white rounded-lg hover:bg-gray-800 transition-colors"
                      >
                        Cancel
                      </button>
                    </div>
                  <% else %>
                    <button
                      phx-click="show_add_entity"
                      class="w-full py-2.5 px-4 rounded-lg font-medium text-sm bg-indigo-600/10 text-indigo-400 border border-indigo-500/20 hover:bg-indigo-600/20 hover:border-indigo-500/30 transition-all"
                    >
                      + Add Related Entity
                    </button>
                  <% end %>
                </div>
              </div>
              
    <!-- Investigated Entities Timeline -->
              <%= if @investigated_entities != [] do %>
                <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
                  <h2 class="text-sm font-semibold text-white mb-3">
                    Investigation Trail
                    <span class="ml-1 text-xs font-normal text-gray-500">
                      ({length(@investigated_entities) + 1} entities)
                    </span>
                  </h2>
                  <div class="space-y-2">
                    <!-- Previously investigated entities -->
                    <%= for {entity, index} <- Enum.with_index(@investigated_entities) do %>
                      <button
                        phx-click="reinvestigate_entity"
                        phx-value-index={index}
                        class="w-full text-left p-3 rounded-lg bg-white/5 border border-white/5 hover:bg-white/5 hover:border-white/10 transition-all group"
                      >
                        <div class="flex items-center justify-between">
                          <div class="flex items-center gap-2 min-w-0">
                            <span class={[
                              "inline-block w-2 h-2 rounded-full flex-shrink-0",
                              risk_dot_for_level(entity.risk_level)
                            ]}>
                            </span>
                            <span class="text-sm text-gray-300 truncate">
                              {entity.target && entity.target.display_name}
                            </span>
                          </div>
                          <div class="flex items-center gap-2 flex-shrink-0">
                            <span class="text-xs text-gray-500">
                              {entity.findings_count} findings
                            </span>
                            <span class="text-xs text-gray-600 opacity-0 group-hover:opacity-100 transition-opacity">
                              Re-investigate
                            </span>
                          </div>
                        </div>
                        <%= if entity.target do %>
                          <div class="mt-1 ml-4 flex items-center gap-2">
                            <span class={[
                              "px-1.5 py-0.5 text-xs rounded",
                              type_badge_class(entity.target.type)
                            ]}>
                              {type_label(entity.target.type)}
                            </span>
                            <span class="text-xs text-gray-600 truncate">
                              {entity.target.query}
                            </span>
                          </div>
                        <% end %>
                      </button>
                    <% end %>
                    <!-- Current entity (active) -->
                    <div class="p-3 rounded-lg bg-indigo-500/5 border border-indigo-500/20">
                      <div class="flex items-center gap-2">
                        <span class="inline-block w-2 h-2 rounded-full bg-indigo-500 animate-pulse"></span>
                        <span class="text-sm font-medium text-indigo-300">
                          {@resolved_target && @resolved_target.display_name}
                        </span>
                        <span class="text-xs text-indigo-400/60">current</span>
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            <% end %>
            
    <!-- Decision Summary -->
            <%= if @decision do %>
              <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
                <h2 class="text-sm font-semibold text-white mb-3">
                  Decision Engine
                  <span class={[
                    "ml-2 px-2 py-0.5 text-xs font-medium rounded-full",
                    decision_status_class(@decision)
                  ]}>
                    {Map.get(@decision, :status, :unknown)}
                  </span>
                </h2>
                <div class="space-y-3">
                  <div class="flex items-center justify-between p-3 rounded-lg bg-white/5 border border-white/5">
                    <div>
                      <span class="text-xs text-gray-500 uppercase tracking-wider">Selected Hypothesis</span>
                      <p class="text-sm font-medium text-white mt-0.5">
                        {get_in(@decision, [:selected, :label]) || "N/A"}
                      </p>
                    </div>
                    <div class="text-right">
                      <span class="text-xs text-gray-500 uppercase tracking-wider">Confidence</span>
                      <p class={[
                        "text-lg font-bold",
                        confidence_color(Map.get(@decision, :confidence, 0.0))
                      ]}>
                        {Float.round(Map.get(@decision, :confidence, 0.0) * 100, 1)}%
                      </p>
                    </div>
                  </div>
                  <%= if evidence_summary = Map.get(@decision, :evidence_summary) do %>
                    <div class="text-xs text-gray-400">
                      Evidence items: {Map.get(evidence_summary, :total_items, 0)}
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>

            <%= if @decision_error do %>
              <div class="bg-gray-900 rounded-xl border border-yellow-500/20 p-4">
                <p class="text-xs text-yellow-400">
                  Decision Engine unavailable: {@decision_error}
                </p>
              </div>
            <% end %>
            
    <!-- Empty State -->
            <%= if @findings == [] && !@running && @session_status != :completed do %>
              <div class="bg-gray-900 rounded-xl border border-white/10 p-12 text-center">
                <svg
                  class="w-12 h-12 mx-auto text-gray-700 mb-3"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="1.5"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                  />
                </svg>
                <h3 class="text-sm font-medium text-gray-400">Enter a target to investigate</h3>
                <p class="text-xs text-gray-600 mt-1">
                  Type a company ICO, name, domain, email, or IP address
                </p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # -- Decision UI Helpers --

  defp decision_status_class(%{status: :decided}), do: "bg-green-500/10 text-green-400"
  defp decision_status_class(%{status: :no_evidence}), do: "bg-gray-500/10 text-gray-400"
  defp decision_status_class(_), do: "bg-blue-500/10 text-blue-400"

  defp confidence_color(c) when c >= 0.7, do: "text-green-400"
  defp confidence_color(c) when c >= 0.4, do: "text-yellow-400"
  defp confidence_color(_), do: "text-indigo-400"

  # -- Public Test Helpers --
  # Exposed for unit testing without LiveView context (pattern: graph_live_test.exs)

  @doc false
  @spec type_label_for_test(atom()) :: String.t()
  def type_label_for_test(type), do: type_label(type)

  @doc false
  @spec type_badge_class_for_test(atom()) :: String.t()
  def type_badge_class_for_test(type), do: type_badge_class(type)

  @doc false
  @spec status_badge_class_for_test(String.t()) :: String.t()
  def status_badge_class_for_test(status), do: status_badge_class(status)

  @doc false
  @spec source_status_class_for_test(atom() | {:error, term()}) :: String.t()
  def source_status_class_for_test(status), do: source_status_class(status)

  @doc false
  @spec source_status_label_for_test(atom() | {:error, term()}) :: String.t()
  def source_status_label_for_test(status), do: source_status_label(status)

  @doc false
  @spec completed_count_for_test(map()) :: non_neg_integer()
  def completed_count_for_test(progress), do: completed_count(progress)

  @doc false
  @spec risk_summary_for_test([map()]) :: [{atom(), non_neg_integer()}]
  def risk_summary_for_test(findings), do: risk_summary(findings)

  @doc false
  @spec worst_risk_label_for_test([map()]) :: String.t()
  def worst_risk_label_for_test(findings), do: worst_risk_label(findings)

  @doc false
  @spec worst_risk_color_for_test([map()]) :: String.t()
  def worst_risk_color_for_test(findings), do: worst_risk_color(findings)

  @doc false
  @spec format_relative_time_for_test(term()) :: String.t()
  def format_relative_time_for_test(dt), do: format_relative_time(dt)

  @doc false
  @spec finding_dot_class_for_test(atom()) :: String.t()
  def finding_dot_class_for_test(level), do: finding_dot_class(level)

  @doc false
  @spec risk_pill_class_for_test(atom()) :: String.t()
  def risk_pill_class_for_test(level), do: risk_pill_class(level)

  @doc false
  @spec risk_text_class_for_test(atom()) :: String.t()
  def risk_text_class_for_test(level), do: risk_text_class(level)

  @doc false
  @spec source_short_name_for_test(atom()) :: String.t()
  def source_short_name_for_test(module), do: source_short_name(module)

  @doc false
  @spec calculate_worst_risk_for_test([map()]) :: atom()
  def calculate_worst_risk_for_test(findings), do: calculate_worst_risk(findings)

  @doc false
  @spec risk_dot_for_level_for_test(atom()) :: String.t()
  def risk_dot_for_level_for_test(level), do: risk_dot_for_level(level)

  # -- Private Helpers --

  @spec resolve_input(Socket.t(), String.t()) :: Socket.t()
  defp resolve_input(socket, input) when byte_size(input) < 2 do
    socket
    |> assign(:resolved_target, nil)
    |> assign(:available_sources, [])
    |> assign(:grouped_sources, %{})
    |> assign(:selected_source_ids, MapSet.new())
  end

  defp resolve_input(socket, input) do
    opts =
      case socket.assigns.forced_type do
        nil -> []
        type -> [type: type]
      end

    case TargetResolver.resolve(input, opts) do
      {:ok, target} ->
        sources = SourceRegistry.sources_for(target.type)
        grouped = SourceRegistry.sources_grouped_by_category(target.type)
        all_ids = MapSet.new(sources, & &1.id)

        socket
        |> assign(:resolved_target, target)
        |> assign(:available_sources, sources)
        |> assign(:grouped_sources, grouped)
        |> assign(:selected_source_ids, all_ids)
        |> assign(:error, nil)

      {:error, _reason} ->
        socket
        |> assign(:resolved_target, nil)
        |> assign(:available_sources, [])
        |> assign(:grouped_sources, %{})
        |> assign(:selected_source_ids, MapSet.new())
    end
  end

  @spec load_past_investigations(Socket.t()) :: Socket.t()
  defp load_past_investigations(socket) do
    investigations =
      try do
        PrismaticDd.Persistence.list_investigations(limit: 10)
      rescue
        e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
          Logger.warning("[DD.QuickInvestigate] Failed to load past investigations: #{inspect(e)}")
          []
      end

    assign(socket, :past_investigations, investigations)
  end

  # -- UI Helper Functions --

  defp type_label(:company), do: "Company"
  defp type_label(:person), do: "Person"
  defp type_label(:domain), do: "Domain"
  defp type_label(:email), do: "Email"
  defp type_label(:ip), do: "IP"
  defp type_label(:query), do: "Query"
  defp type_label(_), do: "Unknown"

  defp type_badge_class(:company), do: "bg-purple-500/10 text-purple-400"
  defp type_badge_class(:person), do: "bg-blue-500/10 text-blue-400"
  defp type_badge_class(:domain), do: "bg-green-500/10 text-green-400"
  defp type_badge_class(:email), do: "bg-yellow-500/10 text-yellow-400"
  defp type_badge_class(:ip), do: "bg-orange-500/10 text-orange-400"
  defp type_badge_class(_), do: "bg-gray-500/10 text-gray-400"

  # CDUP_OK: DD-investigation domain badge palette differs from CaseBadges
  defp status_badge_class("completed"), do: "bg-green-500/10 text-green-400"
  # CDUP_OK: DD-investigation domain badge palette differs from CaseBadges
  defp status_badge_class("running"), do: "bg-blue-500/10 text-blue-400"
  # CDUP_OK: DD-investigation domain badge palette differs from CaseBadges
  defp status_badge_class("failed"), do: "bg-indigo-500/10 text-indigo-400"
  # CDUP_OK: DD-investigation domain badge palette differs from CaseBadges
  defp status_badge_class(_), do: "bg-gray-500/10 text-gray-400"

  defp source_short_name(module) when is_atom(module) do
    module
    |> Module.split()
    |> List.last()
  end

  defp source_status_class(:pending), do: "text-xs px-2 py-0.5 rounded-full bg-gray-700 text-gray-400"

  defp source_status_class(:running), do: "text-xs px-2 py-0.5 rounded-full bg-blue-500/10 text-blue-400 animate-pulse"

  defp source_status_class(:done), do: "text-xs px-2 py-0.5 rounded-full bg-green-500/10 text-green-400"

  defp source_status_class({:error, _}), do: "text-xs px-2 py-0.5 rounded-full bg-indigo-500/10 text-indigo-400"

  defp source_status_label(:pending), do: "Pending"
  defp source_status_label(:running), do: "Running..."
  defp source_status_label(:done), do: "Done"
  defp source_status_label({:error, _}), do: "Failed"

  defp completed_count(progress) do
    Enum.count(progress, fn {_mod, status} ->
      status == :done or match?({:error, _}, status)
    end)
  end

  defp finding_dot_class(:critical), do: "bg-indigo-500"
  defp finding_dot_class(:high), do: "bg-orange-500"
  defp finding_dot_class(:medium), do: "bg-yellow-500"
  defp finding_dot_class(:low), do: "bg-green-500"
  defp finding_dot_class(_), do: "bg-gray-500"

  defp risk_pill_class(:critical), do: "bg-indigo-500/10 text-indigo-400"
  defp risk_pill_class(:high), do: "bg-orange-500/10 text-orange-400"
  defp risk_pill_class(:medium), do: "bg-yellow-500/10 text-yellow-400"
  defp risk_pill_class(:low), do: "bg-green-500/10 text-green-400"
  defp risk_pill_class(_), do: "bg-gray-500/10 text-gray-400"

  defp risk_text_class(:critical), do: "text-indigo-400"
  defp risk_text_class(:high), do: "text-orange-400"
  defp risk_text_class(:medium), do: "text-yellow-400"
  defp risk_text_class(:low), do: "text-green-400"
  defp risk_text_class(_), do: "text-gray-400"

  @risk_order [:low, :medium, :high, :critical]

  defp risk_summary(findings) do
    findings
    |> Enum.group_by(& &1.risk_level)
    |> Enum.map(fn {level, items} -> {level, length(items)} end)
    |> Enum.sort_by(
      fn {level, _} ->
        Enum.find_index(@risk_order, &(&1 == level)) || -1
      end,
      :desc
    )
  end

  defp worst_risk_label([]), do: "None"

  defp worst_risk_label(findings) do
    findings
    |> Enum.map(& &1.risk_level)
    |> Enum.max_by(fn level -> Enum.find_index(@risk_order, &(&1 == level)) || -1 end)
    |> to_string()
    |> String.capitalize()
  end

  defp worst_risk_color([]), do: "text-gray-400"

  defp worst_risk_color(findings) do
    worst =
      findings
      |> Enum.map(& &1.risk_level)
      |> Enum.max_by(fn level -> Enum.find_index(@risk_order, &(&1 == level)) || -1 end)

    risk_text_class(worst)
  end

  defp format_relative_time(nil), do: ""

  defp format_relative_time(%DateTime{} = dt) do
    diff = DateTime.diff(DateTime.utc_now(), dt, :second)

    cond do
      diff < 60 -> "just now"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end

  defp format_relative_time(%NaiveDateTime{} = ndt) do
    case DateTime.from_naive(ndt, "Etc/UTC") do
      {:ok, dt} -> format_relative_time(dt)
      _ -> ""
    end
  end

  defp format_relative_time(_), do: ""

  # -- Iterative DD Helpers --

  @spec ensure_dd_case(Socket.t()) :: Socket.t()
  defp ensure_dd_case(%{assigns: %{dd_case_id: id}} = socket) when is_binary(id), do: socket

  defp ensure_dd_case(socket) do
    target = socket.assigns.resolved_target
    case_name = "DD: #{(target && target.display_name) || "Investigation"} (#{Date.to_string(Date.utc_today())})"

    case PrismaticDd.create_case(case_name, %{
           status: :active,
           risk_level: :low,
           tags: ["iterative-dd", "quick-investigate"],
           metadata: %{"created_from" => "quick_investigate_live"}
         }) do
      {:ok, case_data} ->
        socket
        |> assign(:dd_case_id, case_data.id)
        |> assign(:dd_case_name, case_name)

      {:error, _reason} ->
        socket
    end
  end

  @spec calculate_worst_risk([map()]) :: atom()
  defp calculate_worst_risk([]), do: :low

  defp calculate_worst_risk(findings) do
    findings
    |> Enum.map(& &1.risk_level)
    |> Enum.max_by(fn level -> Enum.find_index(@risk_order, &(&1 == level)) || -1 end)
  end

  defp risk_dot_for_level(:critical), do: "bg-indigo-500"
  defp risk_dot_for_level(:high), do: "bg-orange-500"
  defp risk_dot_for_level(:medium), do: "bg-yellow-500"
  defp risk_dot_for_level(:low), do: "bg-green-500"
  defp risk_dot_for_level(_), do: "bg-gray-500"
end
