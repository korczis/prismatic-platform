defmodule PrismaticWeb.DD.InvestigateLive do
  @moduledoc """
  Interactive OSINT investigation page for DD cases.

  Allows selecting entities and OSINT sources, running investigations,
  and viewing findings in real-time. When all investigations complete,
  produces a Decision via `Prismatic.DecisionBridge.from_dd/3`.

  Route: /dd/cases/:case_id/investigate
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticDd.Case
  alias PrismaticDd.Investigation
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @compile {:no_warn_undefined, [Finding]}

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "OSINT Investigation")
      |> assign(:case_data, nil)
      |> assign(:case_entities, [])
      |> assign(:all_sources, Investigation.all_sources())
      |> assign(:selected_entity_ids, MapSet.new())
      |> assign(:selected_source_ids, MapSet.new())
      |> assign(:running, false)
      |> assign(:progress, %{})
      |> assign(:findings, %{})
      |> assign(:total_findings, 0)
      |> assign(:decision, nil)
      |> assign(:decision_error, nil)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"case_id" => case_id} = params, _uri, socket) do
    case PrismaticDd.get_case(case_id) do
      {:ok, case_data} ->
        {:ok, entities} = PrismaticDd.case_entities(case_id)

        # Check for preselected entity from query params
        preselect = params["preselect"]

        entity_ids =
          if preselect do
            # Pre-select only the specified entity
            if Enum.any?(entities, &(&1.id == preselect)) do
              MapSet.new([preselect])
            else
              MapSet.new(entities, & &1.id)
            end
          else
            # Pre-select all entities
            MapSet.new(entities, & &1.id)
          end

        # Get entity types for selected entities only
        selected_entities = Enum.filter(entities, &MapSet.member?(entity_ids, &1.id))
        entity_types = selected_entities |> Enum.map(& &1.type) |> Enum.uniq()

        # Get recommended source modules for these entity types
        recommended_modules =
          entity_types
          |> Enum.flat_map(&Investigation.available_sources/1)
          |> Enum.uniq()

        # Map modules to source IDs
        all_sources = Investigation.all_sources()

        recommended_ids =
          all_sources
          |> Enum.filter(fn s -> s.module in recommended_modules end)
          |> MapSet.new(& &1.id)

        socket =
          socket
          |> assign(:page_title, "Investigate: #{case_data.name}")
          |> assign(:case_data, case_data)
          |> assign(:case_entities, entities)
          |> assign(:selected_entity_ids, entity_ids)
          |> assign(:selected_source_ids, recommended_ids)

        {:noreply, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "Case not found")
          |> push_navigate(to: ~p"/hub/dd/cases")

        {:noreply, socket}
    end
  end

  # Event: Toggle entity selection
  @impl true
  def handle_event("toggle_entity", %{"id" => entity_id}, socket) do
    selected = socket.assigns.selected_entity_ids

    updated =
      if MapSet.member?(selected, entity_id) do
        MapSet.delete(selected, entity_id)
      else
        MapSet.put(selected, entity_id)
      end

    {:noreply, assign(socket, :selected_entity_ids, updated)}
  end

  # Event: Select all entities
  def handle_event("select_all_entities", _params, socket) do
    all_ids = MapSet.new(socket.assigns.case_entities, & &1.id)
    {:noreply, assign(socket, :selected_entity_ids, all_ids)}
  end

  # Event: Deselect all entities
  def handle_event("deselect_all_entities", _params, socket) do
    {:noreply, assign(socket, :selected_entity_ids, MapSet.new())}
  end

  # Event: Toggle source selection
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

  # Event: Select recommended sources for selected entity types
  def handle_event("select_recommended", _params, socket) do
    entities = socket.assigns.case_entities
    selected_ids = socket.assigns.selected_entity_ids

    selected_entities = Enum.filter(entities, &MapSet.member?(selected_ids, &1.id))
    entity_types = selected_entities |> Enum.map(& &1.type) |> Enum.uniq()

    recommended_modules =
      entity_types
      |> Enum.flat_map(&Investigation.available_sources/1)
      |> Enum.uniq()

    all_sources = socket.assigns.all_sources

    recommended_ids =
      all_sources
      |> Enum.filter(fn s -> s.module in recommended_modules end)
      |> MapSet.new(& &1.id)

    {:noreply, assign(socket, :selected_source_ids, recommended_ids)}
  end

  # Event: Run investigation
  def handle_event("run_investigation", _params, socket) do
    entities = socket.assigns.case_entities
    selected_entity_ids = socket.assigns.selected_entity_ids
    selected_source_ids = socket.assigns.selected_source_ids
    all_sources = socket.assigns.all_sources

    # Get selected entities
    selected_entities = Enum.filter(entities, &MapSet.member?(selected_entity_ids, &1.id))

    # Map source IDs to modules
    source_modules =
      all_sources
      |> Enum.filter(fn s -> MapSet.member?(selected_source_ids, s.id) end)
      |> Enum.map(& &1.module)

    # Initialize progress
    progress =
      Map.new(selected_entities, fn e -> {e.id, :pending} end)

    socket =
      socket
      |> assign(:running, true)
      |> assign(:progress, progress)
      |> assign(:findings, %{})
      |> assign(:total_findings, 0)
      |> assign(:decision, nil)
      |> assign(:decision_error, nil)

    # Launch async investigations
    pid = self()

    Enum.each(selected_entities, fn entity ->
      Task.start(fn ->
        send(pid, {:investigation_started, entity.id})

        result = Investigation.run_for_entity(entity.id, source_modules)

        send(pid, {:investigation_result, entity.id, result})
      end)
    end)

    {:noreply, socket}
  end

  # Handle async investigation started
  @impl true
  def handle_info({:investigation_started, entity_id}, socket) do
    progress = Map.put(socket.assigns.progress, entity_id, :running)
    {:noreply, assign(socket, :progress, progress)}
  end

  # Handle async investigation result
  def handle_info({:investigation_result, entity_id, {:ok, result}}, socket) do
    progress = Map.put(socket.assigns.progress, entity_id, {:done, result})
    findings = Map.put(socket.assigns.findings, entity_id, result.findings)

    total = findings |> Enum.flat_map(fn {_id, f} -> f end) |> length()

    # Check if all done
    all_done =
      Enum.all?(progress, fn {_id, status} ->
        match?({:done, _}, status) or match?({:error, _}, status)
      end)

    socket =
      socket
      |> assign(:progress, progress)
      |> assign(:findings, findings)
      |> assign(:total_findings, total)
      |> assign(:running, !all_done)

    # When all investigations complete, produce a decision via DecisionBridge
    socket = if all_done, do: produce_decision(socket), else: socket

    {:noreply, socket}
  end

  # Handle DecisionBridge result (async)
  def handle_info({:decision_result, {:ok, decision}}, socket) do
    Logger.info("[InvestigateLive] Decision produced",
      case_id: socket.assigns.case_data && socket.assigns.case_data.id,
      selected: decision |> Map.get(:selected, %{}) |> Map.get(:label, "unknown"),
      confidence: Map.get(decision, :confidence, 0.0)
    )

    {:noreply, assign(socket, decision: decision, decision_error: nil)}
  end

  def handle_info({:decision_result, {:error, reason}}, socket) do
    Logger.warning("[InvestigateLive] Decision failed, continuing without decision",
      case_id: socket.assigns.case_data && socket.assigns.case_data.id,
      error: inspect(reason)
    )

    {:noreply, assign(socket, decision: nil, decision_error: inspect(reason))}
  end

  def handle_info({:investigation_result, entity_id, {:error, reason}}, socket) do
    progress = Map.put(socket.assigns.progress, entity_id, {:error, reason})

    all_done =
      Enum.all?(progress, fn {_id, status} ->
        match?({:done, _}, status) or match?({:error, _}, status)
      end)

    socket =
      socket
      |> assign(:progress, progress)
      |> assign(:running, !all_done)

    {:noreply, socket}
  end

  # Catch-all for other messages
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 px-3 py-4 sm:px-4 md:p-6">
      <!-- Back link -->
      <.link
        navigate={~p"/hub/dd/cases/#{@case_data.id}"}
        class="inline-flex items-center gap-1.5 text-sm text-gray-400 hover:text-white mb-3 sm:mb-4"
      >
        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
        </svg>
        Back to Case
      </.link>
      
    <!-- Case Header -->
      <div class="mb-4 sm:mb-6">
        <h1 class="text-xl sm:text-2xl font-bold text-white break-words">{@case_data.name}</h1>
        <div class="flex items-center gap-2 sm:gap-3 mt-2 flex-wrap">
          <span class="px-2.5 py-0.5 text-xs font-medium rounded-full bg-blue-500/10 text-blue-400 border border-blue-500/20">
            {Case.status_label(@case_data.status)}
          </span>
          <span class={[
            "px-2.5 py-0.5 text-xs font-medium rounded-full border",
            risk_badge_class(@case_data.risk_level)
          ]}>
            Risk: {Case.risk_label(@case_data.risk_level)}
          </span>
          <span class="text-sm text-gray-400">
            {length(@case_entities)} entities
          </span>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 sm:gap-6">
        <!-- Left Column: Selection -->
        <div class="lg:col-span-1 space-y-6">
          <!-- Entity Selection -->
          <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
            <div class="flex items-center justify-between mb-3">
              <h2 class="text-sm font-semibold text-white">Entities</h2>
              <div class="flex gap-2">
                <button phx-click="select_all_entities" class="text-xs text-blue-400 hover:text-blue-300">
                  All
                </button>
                <button phx-click="deselect_all_entities" class="text-xs text-gray-500 hover:text-gray-400">
                  None
                </button>
              </div>
            </div>
            <div class="space-y-2">
              <%= for entity <- @case_entities do %>
                <label class="flex items-center gap-3 p-2 rounded-lg hover:bg-white/5 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={MapSet.member?(@selected_entity_ids, entity.id)}
                    phx-click="toggle_entity"
                    phx-value-id={entity.id}
                    class="rounded border-gray-600 bg-gray-800 text-blue-500 focus:ring-blue-500/20"
                  />
                  <div>
                    <span class="text-sm text-white">{entity.name}</span>
                    <span class="ml-1.5 text-xs text-gray-500">{entity.type}</span>
                    <%= if ico = entity.identifiers["ico"] do %>
                      <span class="ml-1 text-xs text-gray-600">ICO: {ico}</span>
                    <% end %>
                  </div>
                </label>
              <% end %>
              <%= if @case_entities == [] do %>
                <p class="text-sm text-gray-500 py-2">No entities in this case. Add entities first.</p>
              <% end %>
            </div>
          </div>
          
    <!-- Source Selection -->
          <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
            <div class="flex items-center justify-between mb-3">
              <h2 class="text-sm font-semibold text-white">OSINT Sources</h2>
              <button phx-click="select_recommended" class="text-xs text-blue-400 hover:text-blue-300">
                Recommended
              </button>
            </div>
            <% grouped = Enum.group_by(@all_sources, & &1.category) %>
            <div class="space-y-4">
              <%= for {category, sources} <- grouped do %>
                <div>
                  <h3 class="text-xs font-medium text-gray-500 uppercase tracking-wider mb-1.5">
                    {category}
                  </h3>
                  <div class="space-y-1">
                    <%= for source <- sources do %>
                      <label class="flex items-center gap-2.5 p-1.5 rounded hover:bg-white/5 cursor-pointer">
                        <input
                          type="checkbox"
                          checked={MapSet.member?(@selected_source_ids, source.id)}
                          phx-click="toggle_source"
                          phx-value-id={source.id}
                          class="rounded border-gray-600 bg-gray-800 text-blue-500 focus:ring-blue-500/20"
                        />
                        <span class="text-sm text-gray-300">{source.name}</span>
                      </label>
                    <% end %>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Run Button -->
          <button
            phx-click="run_investigation"
            disabled={
              @running or MapSet.size(@selected_entity_ids) == 0 or
                MapSet.size(@selected_source_ids) == 0
            }
            class={[
              "w-full py-3 px-4 rounded-xl font-semibold text-sm transition-all",
              if(
                @running or MapSet.size(@selected_entity_ids) == 0 or
                  MapSet.size(@selected_source_ids) == 0,
                do: "bg-gray-800 text-gray-500 cursor-not-allowed",
                else: "bg-blue-600 text-white hover:bg-blue-500 shadow-lg shadow-blue-500/20"
              )
            ]}
          >
            <%= if @running do %>
              Running Investigation...
            <% else %>
              Run Investigation ({MapSet.size(@selected_entity_ids)} entities, {MapSet.size(@selected_source_ids)} sources)
            <% end %>
          </button>
        </div>
        
    <!-- Right Column: Progress + Findings -->
        <div class="lg:col-span-2 space-y-6">
          <!-- Progress -->
          <%= if @progress != %{} do %>
            <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
              <h2 class="text-sm font-semibold text-white mb-3">Progress</h2>
              <div class="space-y-2">
                <%= for entity <- @case_entities, Map.has_key?(@progress, entity.id) do %>
                  <div class="flex items-center justify-between p-2 rounded-lg bg-white/[0.02]">
                    <span class="text-sm text-gray-300">{entity.name}</span>
                    <span class={progress_badge_class(@progress[entity.id])}>
                      {progress_label(@progress[entity.id])}
                    </span>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Findings -->
          <%= if @total_findings > 0 do %>
            <div class="bg-gray-900 rounded-xl border border-white/10 p-4">
              <h2 class="text-sm font-semibold text-white mb-1">
                Findings
                <span class="ml-2 text-xs font-normal text-gray-500">
                  {@total_findings} total
                </span>
              </h2>

              <%= for {entity_id, entity_findings} <- @findings, entity_findings != [] do %>
                <% entity = Enum.find(@case_entities, &(&1.id == entity_id)) %>
                <div class="mt-4">
                  <h3 class="text-xs font-medium text-gray-400 uppercase tracking-wider mb-2">
                    {if entity, do: entity.name, else: entity_id}
                    <span class="text-gray-600">({length(entity_findings)})</span>
                  </h3>
                  <div class="space-y-2">
                    <%= for finding <- entity_findings do %>
                      <div class="p-3 rounded-lg bg-white/[0.02] border border-white/5">
                        <div class="flex items-start justify-between gap-3">
                          <div class="flex-1 min-w-0">
                            <div class="flex items-center gap-2">
                              <span class={[
                                "inline-block w-2 h-2 rounded-full",
                                finding_dot_class(finding.risk_level)
                              ]}>
                              </span>
                              <span class="text-sm font-medium text-white truncate">
                                {finding.title}
                              </span>
                            </div>
                            <%= if finding.snippet do %>
                              <p class="mt-1 text-xs text-gray-400 line-clamp-2">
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
                        <div class="mt-2 flex items-center gap-3 text-xs text-gray-500">
                          <span>{Finding.category_label(finding.category)}</span>
                          <%= if finding.source_ref do %>
                            <a
                              href={finding.source_ref}
                              target="_blank"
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
            </div>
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
                <div class="flex items-center justify-between p-3 rounded-lg bg-white/[0.02] border border-white/5">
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
          
    <!-- Empty state -->
          <%= if @progress == %{} && @total_findings == 0 do %>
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
              <h3 class="text-sm font-medium text-gray-400">No investigation run yet</h3>
              <p class="text-xs text-gray-600 mt-1">
                Select entities and sources, then click Run Investigation
              </p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private: Decision Bridge integration
  # ---------------------------------------------------------------------------

  @spec produce_decision(Socket.t()) :: Socket.t()
  defp produce_decision(socket) do
    case_data = socket.assigns.case_data
    findings_map = socket.assigns.findings
    case_entities = socket.assigns.case_entities

    all_findings =
      Enum.flat_map(findings_map, fn {_entity_id, entity_findings} -> entity_findings end)

    if all_findings == [] do
      assign(socket, :decision, nil)
    else
      subject_name = case_data.name

      entity_types =
        case_entities
        |> Enum.map(& &1.type)
        |> Enum.uniq()

      entity_type =
        case entity_types do
          [single] -> single
          _multiple -> :mixed
        end

      sources_used =
        all_findings
        |> Enum.map(fn finding -> Map.get(finding, :source_id) || Map.get(finding, :source) end)
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()

      pid = self()
      case_id = case_data.id

      Task.start(fn ->
        result =
          Prismatic.DecisionBridge.from_dd(case_id, all_findings,
            subject_name: subject_name,
            entity_type: entity_type,
            sources_used: sources_used
          )

        send(pid, {:decision_result, result})
      end)

      socket
    end
  end

  # ---------------------------------------------------------------------------
  # Helper functions
  # ---------------------------------------------------------------------------

  defp decision_status_class(%{status: :decided}), do: "bg-green-500/10 text-green-400"
  defp decision_status_class(%{status: :no_evidence}), do: "bg-gray-500/10 text-gray-400"
  defp decision_status_class(_), do: "bg-blue-500/10 text-blue-400"

  defp confidence_color(c) when c >= 0.7, do: "text-green-400"
  defp confidence_color(c) when c >= 0.4, do: "text-yellow-400"
  defp confidence_color(_), do: "text-red-400"

  defp risk_badge_class(:critical), do: "bg-red-500/10 text-red-400 border-red-500/20"
  defp risk_badge_class(:high), do: "bg-orange-500/10 text-orange-400 border-orange-500/20"
  defp risk_badge_class(:medium), do: "bg-yellow-500/10 text-yellow-400 border-yellow-500/20"
  defp risk_badge_class(:low), do: "bg-green-500/10 text-green-400 border-green-500/20"
  defp risk_badge_class(_), do: "bg-gray-500/10 text-gray-400 border-gray-500/20"

  defp progress_badge_class(:pending), do: "text-xs px-2 py-0.5 rounded-full bg-gray-700 text-gray-400"

  defp progress_badge_class(:running), do: "text-xs px-2 py-0.5 rounded-full bg-blue-500/10 text-blue-400 animate-pulse"

  defp progress_badge_class({:done, _}), do: "text-xs px-2 py-0.5 rounded-full bg-green-500/10 text-green-400"

  defp progress_badge_class({:error, _}), do: "text-xs px-2 py-0.5 rounded-full bg-red-500/10 text-red-400"

  defp progress_label(:pending), do: "Pending"
  defp progress_label(:running), do: "Running..."
  defp progress_label({:done, result}), do: "Done (#{length(result.findings)} findings)"
  defp progress_label({:error, _}), do: "Failed"

  defp finding_dot_class(:critical), do: "bg-red-500"
  defp finding_dot_class(:high), do: "bg-orange-500"
  defp finding_dot_class(:medium), do: "bg-yellow-500"
  defp finding_dot_class(:low), do: "bg-green-500"
  defp finding_dot_class(_), do: "bg-gray-500"

  defp risk_pill_class(:critical), do: "bg-red-500/10 text-red-400"
  defp risk_pill_class(:high), do: "bg-orange-500/10 text-orange-400"
  defp risk_pill_class(:medium), do: "bg-yellow-500/10 text-yellow-400"
  defp risk_pill_class(:low), do: "bg-green-500/10 text-green-400"
  defp risk_pill_class(_), do: "bg-gray-500/10 text-gray-400"
end
