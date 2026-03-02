defmodule AppIdeWeb.AIADLive do
  @moduledoc """
  AIAD Command Center LiveView.

  Provides a comprehensive dashboard for the AIAD ecosystem with:
  - Resource browser with search and filtering (agents, commands, policies, etc.)
  - Quality DNA status monitor
  - Session context viewer
  - Command palette integration
  - Real-time updates via PubSub

  ## Routes

  - `/ide/aiad` - Main AIAD dashboard
  - `/ide/aiad/:type` - Filtered by resource type
  - `/ide/aiad/:type/:id` - Resource detail view
  """

  use AppIdeWeb, :live_view

  alias AppIde.AIAD.{Registry, QualityDNA, SessionContext}

  require Logger

  @resource_types ~w(agent command policy pipeline pattern workflow protocol session_context)a

  @type_labels %{
    agent: "Agents",
    command: "Commands",
    policy: "Policies",
    pipeline: "Pipelines",
    pattern: "Patterns",
    workflow: "Workflows",
    protocol: "Protocols",
    session_context: "Sessions"
  }

  defp type_icon(:agent), do: "A"
  defp type_icon(:command), do: "/"
  defp type_icon(:policy), do: "P"
  defp type_icon(:pipeline), do: ">"
  defp type_icon(:pattern), do: "#"
  defp type_icon(:workflow), do: "W"
  defp type_icon(:protocol), do: "!"
  defp type_icon(:session_context), do: "S"
  defp type_icon(_), do: "?"

  defp type_color(:agent), do: "text-violet-400"
  defp type_color(:command), do: "text-blue-400"
  defp type_color(:policy), do: "text-amber-400"
  defp type_color(:pipeline), do: "text-emerald-400"
  defp type_color(:pattern), do: "text-cyan-400"
  defp type_color(:workflow), do: "text-orange-400"
  defp type_color(:protocol), do: "text-red-400"
  defp type_color(:session_context), do: "text-slate-400"
  defp type_color(_), do: "text-ide-text-dim"

  # ---------------------------------------------------------------------------
  # Mount & Params
  # ---------------------------------------------------------------------------

  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(AppIde.PubSub, "aiad:registry")
      Phoenix.PubSub.subscribe(AppIde.PubSub, "aiad:quality")
    end

    stats = Registry.stats()
    quality = safe_quality_state()

    socket =
      socket
      |> assign(:page_title, "AIAD Command Center")
      |> assign(:stats, stats)
      |> assign(:quality, quality)
      |> assign(:connected, connected?(socket))
      |> assign(:active_type, nil)
      |> assign(:resources, [])
      |> assign(:selected_resource, nil)
      |> assign(:search_query, "")
      |> assign(:command_palette_open, false)
      |> assign(:palette_query, "")
      |> assign(:palette_results, [])
      |> assign(:recent_sessions, [])
      |> assign(:detail_content, nil)
      |> assign(:type_labels, @type_labels)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_params(%{"type" => type_str, "id" => id}, _uri, socket) do
    type = safe_to_atom(type_str)

    if type in @resource_types do
      resources = Registry.list(type)

      case Registry.get(type, id) do
        {:ok, resource} ->
          detail_content = load_detail_content(resource)

          {:noreply,
           socket
           |> assign(:active_type, type)
           |> assign(:resources, resources)
           |> assign(:selected_resource, resource)
           |> assign(:detail_content, detail_content)
           |> assign(:page_title, "#{resource.name} - AIAD")}

        {:error, :not_found} ->
          {:noreply,
           socket
           |> assign(:active_type, type)
           |> assign(:resources, resources)
           |> assign(:selected_resource, nil)
           |> assign(:detail_content, nil)
           |> put_flash(:error, "Resource not found: #{id}")}
      end
    else
      {:noreply, push_navigate(socket, to: ~p"/ide/aiad")}
    end
  end

  def handle_params(%{"type" => type_str}, _uri, socket) do
    type = safe_to_atom(type_str)

    if type in @resource_types do
      resources = Registry.list(type)

      {:noreply,
       socket
       |> assign(:active_type, type)
       |> assign(:resources, resources)
       |> assign(:selected_resource, nil)
       |> assign(:detail_content, nil)
       |> assign(:page_title, "#{Map.get(@type_labels, type, type)} - AIAD")}
    else
      {:noreply, push_navigate(socket, to: ~p"/ide/aiad")}
    end
  end

  def handle_params(_params, _uri, socket) do
    recent_sessions = SessionContext.list_recent(5)

    {:noreply,
     socket
     |> assign(:active_type, nil)
     |> assign(:resources, [])
     |> assign(:selected_resource, nil)
     |> assign(:detail_content, nil)
     |> assign(:recent_sessions, recent_sessions)
     |> assign(:page_title, "AIAD Command Center")}
  end

  # ---------------------------------------------------------------------------
  # Event Handlers
  # ---------------------------------------------------------------------------

  @impl true
  def handle_event("select_type", %{"type" => type_str}, socket) do
    {:noreply, push_patch(socket, to: ~p"/ide/aiad/#{type_str}")}
  end

  @impl true
  def handle_event("select_resource", %{"type" => type_str, "id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/ide/aiad/#{type_str}/#{id}")}
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    results =
      if String.length(query) >= 2 do
        Registry.search(query, limit: 50)
      else
        []
      end

    {:noreply,
     socket
     |> assign(:search_query, query)
     |> assign(:resources, results)}
  end

  @impl true
  def handle_event("clear_search", _params, socket) do
    resources =
      case socket.assigns.active_type do
        nil -> []
        type -> Registry.list(type)
      end

    {:noreply,
     socket
     |> assign(:search_query, "")
     |> assign(:resources, resources)}
  end

  @impl true
  def handle_event("toggle_command_palette", _params, socket) do
    {:noreply,
     socket
     |> update(:command_palette_open, &(!&1))
     |> assign(:palette_query, "")
     |> assign(:palette_results, [])}
  end

  @impl true
  def handle_event("palette_search", %{"query" => query}, socket) do
    results =
      if String.length(query) >= 1 do
        Registry.search(query, limit: 20)
      else
        # Show recent commands/agents when palette is empty
        Registry.list(:command)
        |> Enum.take(10)
      end

    {:noreply,
     socket
     |> assign(:palette_query, query)
     |> assign(:palette_results, results)}
  end

  @impl true
  def handle_event("palette_select", %{"type" => type_str, "id" => id}, socket) do
    {:noreply,
     socket
     |> assign(:command_palette_open, false)
     |> assign(:palette_query, "")
     |> assign(:palette_results, [])
     |> push_patch(to: ~p"/ide/aiad/#{type_str}/#{id}")}
  end

  @impl true
  def handle_event("rescan", _params, socket) do
    Registry.rescan()

    {:noreply,
     socket
     |> put_flash(:info, "AIAD rescan triggered")}
  end

  @impl true
  def handle_event("back_to_dashboard", _params, socket) do
    {:noreply, push_patch(socket, to: ~p"/ide/aiad")}
  end

  @impl true
  def handle_event("back_to_list", _params, socket) do
    type = socket.assigns.active_type

    if type do
      {:noreply, push_patch(socket, to: ~p"/ide/aiad/#{type}")}
    else
      {:noreply, push_patch(socket, to: ~p"/ide/aiad")}
    end
  end

  # ---------------------------------------------------------------------------
  # Info Handlers
  # ---------------------------------------------------------------------------

  @impl true
  def handle_info({:aiad_registry_updated, _type, stats}, socket) do
    resources =
      case socket.assigns.active_type do
        nil -> socket.assigns.resources
        type -> Registry.list(type)
      end

    {:noreply,
     socket
     |> assign(:stats, stats)
     |> assign(:resources, resources)}
  end

  @impl true
  def handle_info({:quality_dna_updated, quality}, socket) do
    {:noreply, assign(socket, :quality, quality)}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # ---------------------------------------------------------------------------
  # Render
  # ---------------------------------------------------------------------------

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex flex-col h-screen bg-ide-bg text-ide-text">
      <%!-- Header --%>
      <header class="flex items-center justify-between px-4 h-12 bg-ide-bg border-b border-ide-border shrink-0">
        <div class="flex items-center gap-3">
          <a href={~p"/ide"} class="text-ide-text-muted hover:text-ide-text transition-colors">
            <svg
              xmlns="http://www.w3.org/2000/svg"
              class="h-4 w-4"
              viewBox="0 0 20 20"
              fill="currentColor"
            >
              <path
                fill-rule="evenodd"
                d="M9.707 14.707a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414l4-4a1 1 0 011.414 1.414L7.414 9H15a1 1 0 110 2H7.414l2.293 2.293a1 1 0 010 1.414z"
                clip-rule="evenodd"
              />
            </svg>
          </a>
          <h1 class="text-sm font-bold tracking-tight">AIAD Command Center</h1>
          <span class="text-[10px] text-ide-text-dim font-mono">
            {Map.get(@stats, :total, 0)} resources
          </span>
        </div>

        <div class="flex items-center gap-2">
          <%!-- Quality DNA Badge --%>
          <div class={[
            "flex items-center gap-1.5 px-2 py-1 rounded-md text-xs font-medium border",
            quality_badge_class(@quality)
          ]}>
            <span class={["w-2 h-2 rounded-full", quality_dot_class(@quality)]}></span>
            Q: {@quality.quality_score}/100
          </div>

          <%!-- Command Palette Trigger --%>
          <button
            phx-click="toggle_command_palette"
            class="flex items-center gap-1.5 px-2 py-1 rounded-md text-xs bg-ide-surface border border-ide-border text-ide-text-muted hover:text-ide-text hover:border-indigo-500/30 transition-colors"
          >
            <svg
              xmlns="http://www.w3.org/2000/svg"
              class="h-3.5 w-3.5"
              viewBox="0 0 20 20"
              fill="currentColor"
            >
              <path
                fill-rule="evenodd"
                d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z"
                clip-rule="evenodd"
              />
            </svg>
            <span class="hidden sm:inline">Search</span>
            <kbd class="hidden sm:inline-flex items-center justify-center min-w-[1.25rem] h-[1.125rem] px-1 rounded text-2xs font-mono bg-ide-bg border border-ide-border">
              /
            </kbd>
          </button>

          <%!-- Rescan Button --%>
          <button
            phx-click="rescan"
            class="p-1.5 rounded-md text-ide-text-dim hover:text-ide-text hover:bg-ide-surface transition-colors"
            title="Rescan AIAD resources"
          >
            <svg
              xmlns="http://www.w3.org/2000/svg"
              class="h-4 w-4"
              viewBox="0 0 20 20"
              fill="currentColor"
            >
              <path
                fill-rule="evenodd"
                d="M4 2a1 1 0 011 1v2.101a7.002 7.002 0 0111.601 2.566 1 1 0 11-1.885.666A5.002 5.002 0 005.999 7H9a1 1 0 010 2H4a1 1 0 01-1-1V3a1 1 0 011-1zm.008 9.057a1 1 0 011.276.61A5.002 5.002 0 0014.001 13H11a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0v-2.101a7.002 7.002 0 01-11.601-2.566 1 1 0 01.61-1.276z"
                clip-rule="evenodd"
              />
            </svg>
          </button>
        </div>
      </header>

      <%!-- Main Content --%>
      <div class="flex-1 flex overflow-hidden min-h-0">
        <%!-- Sidebar: Resource Type Navigation --%>
        <nav class="w-48 lg:w-56 border-r border-ide-border bg-ide-bg overflow-y-auto shrink-0">
          <div class="p-2 space-y-0.5">
            <button
              phx-click="back_to_dashboard"
              class={[
                  "w-full flex items-center gap-2 px-3 py-2 rounded-md text-xs transition-colors",
                  if(!@active_type,
                    do: "bg-indigo-500/15 text-indigo-200",
                    else: "text-ide-text-muted hover:bg-ide-surface hover:text-ide-text"
                  )
                ]}
            >
              <span class="text-xs font-semibold text-indigo-400 w-4 text-center">*</span>
              <span>Dashboard</span>
            </button>

            <div class="pt-2 pb-1 px-3">
              <span class="text-[10px] font-semibold text-ide-text-dim uppercase tracking-wider">
                AIAD
              </span>
            </div>

            <button
              :for={type <- [:agent, :command, :policy, :pipeline, :pattern]}
              phx-click="select_type"
              phx-value-type={type}
              class={[
                  "w-full flex items-center justify-between gap-2 px-3 py-1.5 rounded-md text-xs transition-colors",
                  if(@active_type == type,
                    do: "bg-indigo-500/15 text-indigo-200",
                    else: "text-ide-text-secondary hover:bg-ide-surface hover:text-ide-text"
                  )
                ]}
            >
              <div class="flex items-center gap-2">
                <span class={"text-xs font-bold w-4 text-center #{type_color(type)}"}>
                  {type_icon(type)}
                </span>
                <span>{Map.get(@type_labels, type, to_string(type))}</span>
              </div>
              <span class="text-[10px] text-ide-text-dim font-mono">
                {Map.get(@stats.by_type, type, 0)}
              </span>
            </button>

            <div class="pt-2 pb-1 px-3">
              <span class="text-[10px] font-semibold text-ide-text-dim uppercase tracking-wider">
                Claude
              </span>
            </div>

            <button
              :for={type <- [:workflow, :protocol, :session_context]}
              phx-click="select_type"
              phx-value-type={type}
              class={[
                  "w-full flex items-center justify-between gap-2 px-3 py-1.5 rounded-md text-xs transition-colors",
                  if(@active_type == type,
                    do: "bg-indigo-500/15 text-indigo-200",
                    else: "text-ide-text-secondary hover:bg-ide-surface hover:text-ide-text"
                  )
                ]}
            >
              <div class="flex items-center gap-2">
                <span class={"text-xs font-bold w-4 text-center #{type_color(type)}"}>
                  {type_icon(type)}
                </span>
                <span>{Map.get(@type_labels, type, to_string(type))}</span>
              </div>
              <span class="text-[10px] text-ide-text-dim font-mono">
                {Map.get(@stats.by_type, type, 0)}
              </span>
            </button>
          </div>
        </nav>

        <%!-- Content Area --%>
        <div class="flex-1 flex flex-col overflow-hidden min-w-0">
          <%!-- Search Bar --%>
          <div class="px-4 py-2 border-b border-ide-border shrink-0">
            <div class="relative">
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="absolute left-3 top-1/2 -translate-y-1/2 h-3.5 w-3.5 text-ide-text-dim"
                viewBox="0 0 20 20"
                fill="currentColor"
              >
                <path
                  fill-rule="evenodd"
                  d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z"
                  clip-rule="evenodd"
                />
              </svg>
              <input
                type="text"
                value={@search_query}
                phx-keyup="search"
                phx-value-query={@search_query}
                placeholder={"Search #{if @active_type, do: Map.get(@type_labels, @active_type, ""), else: "all resources"}..."}
                class="w-full bg-ide-surface border border-ide-border rounded-md pl-9 pr-8 py-1.5 text-xs text-ide-text placeholder-ide-text-dim focus:border-indigo-500/50 focus:ring-1 focus:ring-indigo-500/30 focus:outline-none transition-colors"
                autocomplete="off"
              />
              <button
                :if={@search_query != ""}
                phx-click="clear_search"
                class="absolute right-2 top-1/2 -translate-y-1/2 text-ide-text-dim hover:text-ide-text"
              >
                <svg
                  xmlns="http://www.w3.org/2000/svg"
                  class="h-3.5 w-3.5"
                  viewBox="0 0 20 20"
                  fill="currentColor"
                >
                  <path
                    fill-rule="evenodd"
                    d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                    clip-rule="evenodd"
                  />
                </svg>
              </button>
            </div>
          </div>

          <%!-- Main Content --%>
          <div class="flex-1 overflow-y-auto">
            <%!-- Dashboard View --%>
            <div :if={!@active_type && !@selected_resource} class="p-4 space-y-4">
              <%!-- Stats Cards --%>
              <div class="grid grid-cols-2 lg:grid-cols-4 gap-3">
                <div
                  :for={{type, label} <- Enum.take(Map.to_list(@type_labels), 8)}
                  phx-click="select_type"
                  phx-value-type={type}
                  class="bg-ide-surface rounded-lg border border-ide-border p-3 cursor-pointer hover:border-indigo-500/30 transition-colors group"
                >
                  <div class="flex items-center gap-2 mb-1">
                    <span class={"text-sm font-bold #{type_color(type)}"}>
                      {type_icon(type)}
                    </span>
                    <span class="text-xs text-ide-text-muted group-hover:text-ide-text-secondary transition-colors">
                      {label}
                    </span>
                  </div>
                  <span class="text-lg font-bold text-ide-text font-mono">
                    {Map.get(@stats.by_type, type, 0)}
                  </span>
                </div>
              </div>

              <%!-- Quality DNA Panel --%>
              <div class="bg-ide-surface rounded-lg border border-ide-border p-4">
                <h3 class="text-xs font-semibold text-ide-text-secondary uppercase tracking-wider mb-3">
                  Quality DNA
                </h3>
                <div class="flex items-center gap-6">
                  <div>
                    <span class="text-3xl font-bold text-ide-text font-mono">
                      {@quality.quality_score}
                    </span>
                    <span class="text-xs text-ide-text-dim">/100</span>
                  </div>
                  <div class="flex-1 space-y-1">
                    <div class="flex justify-between text-xs">
                      <span class="text-ide-text-muted">Enforcement</span>
                      <span class="text-ide-text-secondary font-mono">
                        {@quality.enforcement_level}
                      </span>
                    </div>
                    <div class="flex justify-between text-xs">
                      <span class="text-ide-text-muted">Checks</span>
                      <span class="text-ide-text-secondary font-mono">{@quality.check_count}</span>
                    </div>
                    <div class="flex justify-between text-xs">
                      <span class="text-ide-text-muted">Emergency</span>
                      <span class={
                        if @quality.emergency_blocks_active,
                          do: "text-red-400 font-bold",
                          else: "text-emerald-400"
                      }>
                        {if @quality.emergency_blocks_active, do: "ACTIVE", else: "None"}
                      </span>
                    </div>
                  </div>
                  <div
                    class="w-20 h-20 rounded-full border-4 flex items-center justify-center"
                    style={"border-color: #{quality_ring_color(@quality.quality_score)}"}
                  >
                    <span class="text-sm font-bold text-ide-text">
                      {quality_grade(@quality.quality_score)}
                    </span>
                  </div>
                </div>
              </div>

              <%!-- Recent Sessions --%>
              <div
                :if={@recent_sessions != []}
                class="bg-ide-surface rounded-lg border border-ide-border"
              >
                <div class="flex items-center justify-between px-4 py-2 border-b border-ide-border">
                  <h3 class="text-xs font-semibold text-ide-text-secondary uppercase tracking-wider">
                    Recent Sessions
                  </h3>
                  <button
                    phx-click="select_type"
                    phx-value-type="session_context"
                    class="text-[10px] text-indigo-400 hover:text-indigo-300"
                  >
                    View all
                  </button>
                </div>
                <div class="divide-y divide-ide-border">
                  <div
                    :for={session <- @recent_sessions}
                    class="px-4 py-2 hover:bg-ide-bg/50 transition-colors"
                  >
                    <div class="text-xs text-ide-text-secondary font-mono truncate">
                      {session.name}
                    </div>
                    <div class="text-[10px] text-ide-text-dim mt-0.5">
                      {format_file_size(session.size)} - {format_datetime(session.modified_at)}
                    </div>
                  </div>
                </div>
              </div>

              <%!-- Scan Info --%>
              <div :if={@stats.last_scan} class="text-[10px] text-ide-text-dim text-center">
                Last scan: {format_datetime(@stats.last_scan)} ({@stats.scan_duration_ms}ms)
              </div>
            </div>

            <%!-- Resource List View --%>
            <div :if={@active_type && !@selected_resource} class="divide-y divide-ide-border">
              <div
                :for={resource <- @resources}
                phx-click="select_resource"
                phx-value-type={resource.type}
                phx-value-id={resource.id}
                class="px-4 py-2.5 cursor-pointer hover:bg-ide-surface/50 transition-colors group"
              >
                <div class="flex items-center gap-2">
                  <span class={"text-xs font-bold shrink-0 #{type_color(resource.type)}"}>
                    {type_icon(resource.type)}
                  </span>
                  <div class="min-w-0 flex-1">
                    <div class="flex items-center gap-2">
                      <span class="text-sm text-ide-text-secondary font-medium truncate group-hover:text-ide-text transition-colors">
                        {resource.name}
                      </span>
                      <span
                        :if={Map.get(resource.metadata, :version)}
                        class="text-[10px] text-ide-text-dim font-mono"
                      >
                        v{Map.get(resource.metadata, :version)}
                      </span>
                      <span
                        :if={Map.get(resource.metadata, :status)}
                        class="text-[10px] px-1.5 py-0.5 rounded-full bg-emerald-500/10 text-emerald-300 border border-emerald-500/20"
                      >
                        {Map.get(resource.metadata, :status)}
                      </span>
                    </div>
                    <p
                      :if={resource.description != ""}
                      class="text-xs text-ide-text-dim mt-0.5 truncate max-w-lg"
                    >
                      {String.slice(resource.description, 0, 120)}
                    </p>
                  </div>
                  <span class="text-[10px] text-ide-text-dim font-mono shrink-0">{resource.id}</span>
                </div>
              </div>

              <div :if={@resources == []} class="p-12 text-center">
                <p class="text-sm text-ide-text-muted">No resources found</p>
                <p :if={@search_query != ""} class="text-xs text-ide-text-dim mt-1">
                  Try a different search term
                </p>
              </div>
            </div>

            <%!-- Resource Detail View --%>
            <div :if={@selected_resource} class="p-4">
              <button
                phx-click="back_to_list"
                class="flex items-center gap-1 text-xs text-ide-text-muted hover:text-ide-text mb-3 transition-colors"
              >
                <svg
                  xmlns="http://www.w3.org/2000/svg"
                  class="h-3.5 w-3.5"
                  viewBox="0 0 20 20"
                  fill="currentColor"
                >
                  <path
                    fill-rule="evenodd"
                    d="M9.707 14.707a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414l4-4a1 1 0 011.414 1.414L7.414 9H15a1 1 0 110 2H7.414l2.293 2.293a1 1 0 010 1.414z"
                    clip-rule="evenodd"
                  />
                </svg>
                Back to {Map.get(@type_labels, @selected_resource.type, "list")}
              </button>

              <%!-- Resource Header --%>
              <div class="bg-ide-surface rounded-lg border border-ide-border p-4 mb-4">
                <div class="flex items-start gap-3">
                  <div class={"w-10 h-10 rounded-lg flex items-center justify-center text-lg font-bold #{type_badge_bg(@selected_resource.type)}"}>
                    {type_icon(@selected_resource.type)}
                  </div>
                  <div class="flex-1 min-w-0">
                    <h2 class="text-lg font-bold text-ide-text">{@selected_resource.name}</h2>
                    <div class="flex items-center gap-2 mt-1 flex-wrap">
                      <span class="text-[10px] font-mono text-ide-text-dim">
                        {@selected_resource.id}
                      </span>
                      <span class={"text-[10px] px-1.5 py-0.5 rounded-full border #{type_badge_class(@selected_resource.type)}"}>
                        {Map.get(@type_labels, @selected_resource.type, "")}
                      </span>
                      <span
                        :if={Map.get(@selected_resource.metadata, :version)}
                        class="text-[10px] text-ide-text-dim font-mono"
                      >
                        v{Map.get(@selected_resource.metadata, :version)}
                      </span>
                      <span
                        :if={Map.get(@selected_resource.metadata, :hierarchy_level)}
                        class="text-[10px] px-1.5 py-0.5 rounded-full bg-amber-500/10 text-amber-300 border border-amber-500/20"
                      >
                        {Map.get(@selected_resource.metadata, :hierarchy_level)}
                      </span>
                    </div>
                    <p
                      :if={@selected_resource.description != ""}
                      class="text-xs text-ide-text-muted mt-2"
                    >
                      {@selected_resource.description}
                    </p>
                  </div>
                </div>

                <%!-- Metadata Grid --%>
                <div
                  :if={map_size(@selected_resource.metadata) > 0}
                  class="mt-4 grid grid-cols-2 lg:grid-cols-3 gap-2"
                >
                  <div
                    :for={{key, value} <- @selected_resource.metadata}
                    :if={displayable_metadata?(key, value)}
                    class="bg-ide-bg rounded-md px-3 py-2"
                  >
                    <span class="text-[10px] text-ide-text-dim uppercase tracking-wider block">
                      {format_key(key)}
                    </span>
                    <span class="text-xs text-ide-text-secondary font-mono mt-0.5 block truncate">
                      {format_value(value)}
                    </span>
                  </div>
                </div>
              </div>

              <%!-- Resource Content --%>
              <div
                :if={@detail_content}
                class="bg-ide-surface rounded-lg border border-ide-border overflow-hidden"
              >
                <div class="px-4 py-2 border-b border-ide-border flex items-center justify-between">
                  <span class="text-xs font-semibold text-ide-text-secondary uppercase tracking-wider">
                    Content
                  </span>
                  <span class="text-[10px] text-ide-text-dim font-mono">
                    {Path.basename(@selected_resource.path)}
                  </span>
                </div>
                <div class="p-4 font-mono text-[13px] text-ide-text-secondary leading-6 overflow-x-auto max-h-[60vh] overflow-y-auto whitespace-pre-wrap">
                  {@detail_content}
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      <%!-- Command Palette Overlay --%>
      <div
        :if={@command_palette_open}
        class="fixed inset-0 z-50 flex items-start justify-center pt-[15vh] bg-black/60 backdrop-blur-sm"
        phx-click="toggle_command_palette"
      >
        <div
          class="bg-ide-surface border border-ide-border rounded-xl shadow-2xl w-full max-w-lg mx-4 overflow-hidden"
          phx-click-away="toggle_command_palette"
        >
          <div class="p-3 border-b border-ide-border">
            <input
              type="text"
              value={@palette_query}
              phx-keyup="palette_search"
              phx-value-query={@palette_query}
              placeholder="Search agents, commands, workflows..."
              class="w-full bg-ide-bg border border-ide-border rounded-md px-3 py-2 text-sm text-ide-text placeholder-ide-text-dim focus:border-indigo-500/50 focus:ring-1 focus:ring-indigo-500/30 focus:outline-none"
              autofocus
              autocomplete="off"
            />
          </div>
          <div class="max-h-64 overflow-y-auto divide-y divide-ide-border">
            <button
              :for={result <- @palette_results}
              phx-click="palette_select"
              phx-value-type={result.type}
              phx-value-id={result.id}
              class="w-full text-left px-4 py-2 hover:bg-ide-bg/50 transition-colors flex items-center gap-3"
            >
              <span class={"text-xs font-bold w-4 text-center #{type_color(result.type)}"}>
                {type_icon(result.type)}
              </span>
              <div class="min-w-0 flex-1">
                <div class="text-sm text-ide-text-secondary truncate">{result.name}</div>
                <div class="text-[10px] text-ide-text-dim truncate">
                  {result.id} - {Map.get(@type_labels, result.type, "")}
                </div>
              </div>
            </button>
            <div :if={@palette_results == []} class="px-4 py-6 text-center">
              <p class="text-xs text-ide-text-dim">
                {if @palette_query == "", do: "Type to search...", else: "No results found"}
              </p>
            </div>
          </div>
        </div>
      </div>

      <%!-- Status Bar --%>
      <footer class="flex items-center justify-between px-3 h-6 bg-indigo-600/5 border-t border-ide-border shrink-0">
        <div class="flex items-center gap-3">
          <div class="flex items-center gap-1.5">
            <span class={[
              "w-1.5 h-1.5 rounded-full",
              if(@connected, do: "bg-emerald-400", else: "bg-red-400")
            ]}>
            </span>
            <span class="text-[10px] text-ide-text-dim">
              {if @connected, do: "Connected", else: "Reconnecting"}
            </span>
          </div>
          <span
            :if={@active_type && is_list(@resources)}
            class="text-[10px] text-ide-text-dim font-mono"
          >
            {Map.get(@type_labels, @active_type, to_string(@active_type))} ({length(@resources)})
          </span>
        </div>
        <div class="flex items-center gap-3">
          <span class="text-[10px] text-ide-text-dim hidden sm:inline">
            Ctrl+Shift+P for command palette
          </span>
        </div>
      </footer>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private Helpers
  # ---------------------------------------------------------------------------

  defp safe_quality_state do
    try do
      QualityDNA.current_state()
    rescue
      _ ->
        %{
          quality_score: 0,
          enforcement_level: "unknown",
          emergency_blocks_active: false,
          check_count: 0,
          auto_evolution_count: 0,
          last_check: nil,
          generated_at: nil,
          guardian_version: nil,
          platform_state: %{}
        }
    catch
      :exit, _ ->
        %{
          quality_score: 0,
          enforcement_level: "unknown",
          emergency_blocks_active: false,
          check_count: 0,
          auto_evolution_count: 0,
          last_check: nil,
          generated_at: nil,
          guardian_version: nil,
          platform_state: %{}
        }
    end
  end

  defp safe_to_atom(str) when is_binary(str) do
    String.to_existing_atom(str)
  rescue
    ArgumentError -> nil
  end

  defp load_detail_content(resource) do
    case File.read(resource.path) do
      {:ok, content} -> String.slice(content, 0, 50_000)
      {:error, _reason} -> nil
    end
  end

  defp quality_badge_class(quality) do
    score = Map.get(quality, :quality_score, 0)

    cond do
      score >= 98 -> "bg-emerald-500/10 text-emerald-300 border-emerald-500/20"
      score >= 95 -> "bg-amber-500/10 text-amber-300 border-amber-500/20"
      true -> "bg-red-500/10 text-red-300 border-red-500/20"
    end
  end

  defp quality_dot_class(quality) do
    score = Map.get(quality, :quality_score, 0)

    cond do
      score >= 98 -> "bg-emerald-400"
      score >= 95 -> "bg-amber-400 animate-pulse"
      true -> "bg-red-400 animate-pulse"
    end
  end

  defp quality_ring_color(score) when score >= 98, do: "#34d399"
  defp quality_ring_color(score) when score >= 95, do: "#fbbf24"
  defp quality_ring_color(_score), do: "#f87171"

  defp quality_grade(score) when score >= 98, do: "A+"
  defp quality_grade(score) when score >= 95, do: "A"
  defp quality_grade(score) when score >= 90, do: "B"
  defp quality_grade(score) when score >= 80, do: "C"
  defp quality_grade(_score), do: "D"

  defp type_badge_bg(:agent), do: "bg-violet-600/20 text-violet-400"
  defp type_badge_bg(:command), do: "bg-blue-600/20 text-blue-400"
  defp type_badge_bg(:policy), do: "bg-amber-600/20 text-amber-400"
  defp type_badge_bg(:pipeline), do: "bg-emerald-600/20 text-emerald-400"
  defp type_badge_bg(:pattern), do: "bg-cyan-600/20 text-cyan-400"
  defp type_badge_bg(:workflow), do: "bg-orange-600/20 text-orange-400"
  defp type_badge_bg(:protocol), do: "bg-red-600/20 text-red-400"
  defp type_badge_bg(:session_context), do: "bg-slate-600/20 text-slate-400"
  defp type_badge_bg(_), do: "bg-slate-600/20 text-slate-400"

  defp type_badge_class(:agent), do: "bg-violet-500/10 text-violet-300 border-violet-500/20"
  defp type_badge_class(:command), do: "bg-blue-500/10 text-blue-300 border-blue-500/20"
  defp type_badge_class(:policy), do: "bg-amber-500/10 text-amber-300 border-amber-500/20"
  defp type_badge_class(:pipeline), do: "bg-emerald-500/10 text-emerald-300 border-emerald-500/20"
  defp type_badge_class(:pattern), do: "bg-cyan-500/10 text-cyan-300 border-cyan-500/20"
  defp type_badge_class(:workflow), do: "bg-orange-500/10 text-orange-300 border-orange-500/20"
  defp type_badge_class(:protocol), do: "bg-red-500/10 text-red-300 border-red-500/20"

  defp type_badge_class(:session_context),
    do: "bg-slate-500/10 text-slate-300 border-slate-500/20"

  defp type_badge_class(_), do: "bg-slate-500/10 text-slate-300 border-slate-500/20"

  defp displayable_metadata?(key, value) do
    key not in [:tools, :domains] and
      not is_nil(value) and
      value != "" and
      not is_list(value)
  end

  defp format_key(key) when is_atom(key) do
    key
    |> Atom.to_string()
    |> String.replace("_", " ")
  end

  defp format_key(key), do: to_string(key)

  defp format_value(value) when is_list(value), do: Enum.join(value, ", ")
  defp format_value(value), do: to_string(value)

  defp format_file_size(bytes) when bytes < 1024, do: "#{bytes}B"
  defp format_file_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)}KB"
  defp format_file_size(bytes), do: "#{Float.round(bytes / 1_048_576, 1)}MB"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  end

  defp format_datetime(%NaiveDateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  end

  defp format_datetime(_), do: "N/A"
end
