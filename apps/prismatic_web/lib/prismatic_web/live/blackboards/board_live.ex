defmodule PrismaticWeb.Blackboards.BoardLive do
  @moduledoc """
  `/hub/blackboards/:id` (and `/hub/blackboards/:id/tabs/:tab`,
  `/hub/dd/cases/:case_id/blackboard`) — board detail with tabbed UI.

  Tabs:
    overview     — counts + health + recent activity
    entries      — all entries (filterable by type)
    evidence     — type=evidence
    hypotheses   — type=hypothesis
    decisions    — type=decision
    tasks        — type=task
    conflicts    — type=conflict
    timeline     — append-only event stream
    agents       — entries grouped by provenance.agent_id
    settings     — board metadata + archive action

  Real-time: subscribes to `"blackboard:\#{board_id}"` on connected mount.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.BlackboardComponents
  import PrismaticWeb.Components.PageHeader
  import PrismaticWeb.Components.Tabs, only: [tab_nav: 1]

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.{Board, Entry, Event, PubSub}

  @tabs [
    %{id: "overview", label: "Overview", icon: "hero-rectangle-group"},
    %{id: "entries", label: "Entries", icon: "hero-rectangle-stack"},
    %{id: "evidence", label: "Evidence", icon: "hero-document-magnifying-glass"},
    %{id: "hypotheses", label: "Hypotheses", icon: "hero-light-bulb"},
    %{id: "decisions", label: "Decisions", icon: "hero-check-badge"},
    %{id: "tasks", label: "Tasks", icon: "hero-clipboard-document-check"},
    %{id: "conflicts", label: "Conflicts", icon: "hero-exclamation-triangle"},
    %{id: "timeline", label: "Timeline", icon: "hero-clock"},
    %{id: "agents", label: "Agents", icon: "hero-cpu-chip"},
    %{id: "settings", label: "Settings", icon: "hero-cog-6-tooth"}
  ]

  @impl true
  def mount(params, _session, socket) do
    board_id_or_case = params["id"] || params["case_id"]
    case_bound? = Map.has_key?(params, "case_id")

    socket =
      socket
      |> assign(:tabs, @tabs)
      |> assign(:case_bound?, case_bound?)
      |> assign(:append_form_visible?, false)
      |> assign(:append_error, nil)

    case load_board(board_id_or_case, case_bound?) do
      {:ok, board, snapshot} ->
        if connected?(socket), do: PubSub.subscribe(board.id)

        {:ok,
         socket
         |> assign(:page_title, "Blackboard — #{board.name}")
         |> assign(:board, board)
         |> assign(:snapshot, snapshot)
         |> assign(:active_tab, "overview")
         |> assign(:entries_filter_type, :all)
         |> load_entries()
         |> load_events()}

      {:error, :not_found} ->
        {:ok,
         socket
         |> put_flash(:error, "Blackboard not found.")
         |> push_navigate(to: ~p"/hub/blackboards")}
    end
  end

  @impl true
  def handle_params(%{"tab" => tab} = _params, _uri, socket) when is_binary(tab) do
    if tab in tab_ids() do
      {:noreply, assign(socket, :active_tab, tab)}
    else
      {:noreply, push_patch(socket, to: ~p"/hub/blackboards/#{socket.assigns.board.id}")}
    end
  end

  def handle_params(_params, _uri, socket), do: {:noreply, socket}

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    if tab in tab_ids() do
      socket = assign(socket, :active_tab, tab)

      socket =
        if socket.assigns.case_bound? do
          socket
        else
          push_patch(socket, to: ~p"/hub/blackboards/#{socket.assigns.board.id}/tabs/#{tab}")
        end

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_event("filter_entries", %{"type" => type_str}, socket) do
    type =
      case type_str do
        "all" ->
          :all

        other ->
          case Entry.parse_type(other) do
            {:ok, atom} -> atom
            _ -> :all
          end
      end

    {:noreply,
     socket
     |> assign(:entries_filter_type, type)
     |> load_entries()}
  end

  def handle_event("toggle_append_form", _params, socket) do
    {:noreply, assign(socket, :append_form_visible?, not socket.assigns.append_form_visible?)}
  end

  def handle_event("append_entry", params, socket) do
    type_str = Map.get(params, "type", "human_note")

    body = build_body(type_str, params)
    actor = current_actor(socket)

    case Blackboard.append_entry(
           socket.assigns.board.id,
           %{type: type_str, body: body},
           actor: actor
         ) do
      {:ok, _entry} ->
        {:noreply,
         socket
         |> assign(:append_form_visible?, false)
         |> assign(:append_error, nil)}

      {:error, {:invalid_body, errors}} ->
        {:noreply, assign(socket, :append_error, Enum.join(errors, "; "))}

      {:error, reason} ->
        {:noreply, assign(socket, :append_error, "Could not append: #{inspect(reason)}")}
    end
  end

  def handle_event("resolve_entry", %{"entry_id" => entry_id, "status" => status}, socket) do
    actor = current_actor(socket)

    case Blackboard.resolve_entry(
           socket.assigns.board.id,
           entry_id,
           %{status: status, reason: "manual resolution"},
           actor: actor
         ) do
      {:ok, _entry} -> {:noreply, socket}
      {:error, _} -> {:noreply, put_flash(socket, :error, "Failed to resolve entry")}
    end
  end

  def handle_event("archive_board", _params, socket) do
    actor = current_actor(socket)

    case Blackboard.archive(socket.assigns.board.id, actor: actor) do
      {:ok, board} ->
        {:noreply,
         socket
         |> assign(:board, board)
         |> put_flash(:info, "Board archived")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Archive failed: #{inspect(reason)}")}
    end
  end

  def handle_event("snapshot_now", _params, socket) do
    case Blackboard.snapshot(socket.assigns.board.id) do
      {:ok, snapshot} -> {:noreply, assign(socket, :snapshot, snapshot)}
      {:error, _} -> {:noreply, put_flash(socket, :error, "Snapshot failed")}
    end
  end

  @impl true
  def handle_info({:entry_appended, %Entry{}}, socket),
    do: {:noreply, socket |> load_entries() |> load_events() |> reload_snapshot()}

  def handle_info({:entry_updated, %Entry{}}, socket), do: {:noreply, load_entries(socket)}

  def handle_info({:entry_resolved, %Entry{}}, socket),
    do: {:noreply, socket |> load_entries() |> load_events() |> reload_snapshot()}

  def handle_info({:snapshot_created, snapshot}, socket), do: {:noreply, assign(socket, :snapshot, snapshot)}

  def handle_info({:board_archived, %Board{} = board, _snap}, socket), do: {:noreply, assign(socket, :board, board)}

  def handle_info({:board_attached_to_case, %Board{} = board}, socket), do: {:noreply, assign(socket, :board, board)}

  def handle_info(_other, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-screen-2xl mx-auto p-4 space-y-6">
      <.page_header
        title={@board.name}
        subtitle={board_subtitle(@board)}
        breadcrumb_items={breadcrumbs(@board, @case_bound?)}
      >
        <:actions>
          <.board_health_badge board={@board} snapshot={@snapshot} />
          <button
            :if={@board.status != :archived}
            type="button"
            phx-click="snapshot_now"
            class="inline-flex items-center gap-2 px-3 py-1.5 text-sm text-gray-300 bg-gray-900 border border-white/5 rounded-md hover:bg-gray-800"
          >
            Snapshot
          </button>
          <button
            type="button"
            phx-click="toggle_append_form"
            class="inline-flex items-center gap-2 px-3 py-1.5 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 rounded-md"
          >
            New entry
          </button>
        </:actions>
      </.page_header>

      <div :if={@append_form_visible?} class="p-4 rounded-lg border border-white/5 bg-gray-900">
        <form phx-submit="append_entry" class="grid grid-cols-1 sm:grid-cols-3 gap-3">
          <select
            name="type"
            class="px-3 py-2 text-sm text-white bg-gray-950 border border-white/10 rounded-md"
          >
            <option value="claim">Claim</option>
            <option value="evidence">Evidence</option>
            <option value="hypothesis">Hypothesis</option>
            <option value="task">Task</option>
            <option value="decision">Decision</option>
            <option value="signal">Signal</option>
            <option value="observation">Observation</option>
            <option value="artifact">Artifact</option>
            <option value="human_note" selected>Human note</option>
          </select>
          <input
            type="text"
            name="primary_field"
            required
            placeholder="Primary text (statement / summary / title / etc.)"
            class="col-span-2 px-3 py-2 text-sm text-white bg-gray-950 border border-white/10 rounded-md"
          />
          <p :if={@append_error} class="col-span-3 text-xs text-rose-300">{@append_error}</p>
          <button
            type="submit"
            class="col-span-3 px-3 py-2 text-sm font-medium text-white bg-emerald-600 hover:bg-emerald-700 rounded-md"
          >
            Append entry
          </button>
        </form>
      </div>

      <.tab_nav tabs={@tabs} active_tab={@active_tab} />

      <section class="space-y-4">
        <%= case @active_tab do %>
          <% "overview" -> %>
            <.overview_panel board={@board} snapshot={@snapshot} entries={@entries} events={@events} />
          <% "timeline" -> %>
            <.timeline_panel events={@events} />
          <% "settings" -> %>
            <.settings_panel board={@board} />
          <% "agents" -> %>
            <.agents_panel entries={@entries} />
          <% "conflicts" -> %>
            <.conflicts_panel entries={@entries} />
          <% other -> %>
            <.entries_panel
              tab={other}
              filter={@entries_filter_type}
              entries={@entries}
              show_filter?={other == "entries"}
            />
        <% end %>
      </section>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # internal panels (private function components)
  # ----------------------------------------------------------------------------

  defp overview_panel(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
      <div class="p-4 rounded-lg border border-white/5 bg-gray-900">
        <p class="text-xs uppercase tracking-wide text-gray-500">Sequence</p>
        <p class="text-2xl font-semibold text-white tabular-nums">{@board.last_event_sequence}</p>
      </div>
      <div class="p-4 rounded-lg border border-white/5 bg-gray-900">
        <p class="text-xs uppercase tracking-wide text-gray-500">Active conflicts</p>
        <p class="text-2xl font-semibold text-white tabular-nums">
          {(@snapshot && @snapshot.active_conflicts) || count_conflicts(@entries)}
        </p>
      </div>
      <div class="p-4 rounded-lg border border-white/5 bg-gray-900">
        <p class="text-xs uppercase tracking-wide text-gray-500">Health</p>
        <p class="text-2xl font-semibold text-white tabular-nums">
          {format_health(@snapshot && @snapshot.health_score)}
        </p>
      </div>
    </div>

    <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
      <div class="p-4 rounded-lg border border-white/5 bg-gray-900 space-y-3">
        <h3 class="text-sm font-medium text-white">Entry counts</h3>
        <div class="grid grid-cols-2 gap-2">
          <div
            :for={{type, count} <- entry_count_pairs(@snapshot, @entries)}
            class="flex items-center justify-between text-sm"
          >
            <span class="text-gray-400 capitalize">{type}</span>
            <span class="text-white tabular-nums">{count}</span>
          </div>
        </div>
      </div>

      <div class="p-4 rounded-lg border border-white/5 bg-gray-900 space-y-3">
        <h3 class="text-sm font-medium text-white">Recent activity</h3>
        <ul :if={@events != []} class="space-y-1 text-xs">
          <li
            :for={event <- Enum.take(Enum.reverse(@events), 5)}
            class="flex items-center justify-between gap-3"
          >
            <span class="text-gray-300">{format_event_label(event)}</span>
            <time class="text-gray-500 tabular-nums">
              {Calendar.strftime(event.inserted_at, "%H:%M:%S")}
            </time>
          </li>
        </ul>
        <p :if={@events == []} class="text-xs text-gray-500">No events yet.</p>
      </div>
    </div>
    """
  end

  defp entries_panel(assigns) do
    filtered =
      case assigns.tab do
        "entries" -> filter_by_type(assigns.entries, assigns.filter)
        "evidence" -> Enum.filter(assigns.entries, &(&1.type == :evidence))
        "hypotheses" -> Enum.filter(assigns.entries, &(&1.type == :hypothesis))
        "decisions" -> Enum.filter(assigns.entries, &(&1.type == :decision))
        "tasks" -> Enum.filter(assigns.entries, &(&1.type == :task))
        _ -> assigns.entries
      end

    assigns = assign(assigns, :filtered, filtered)

    ~H"""
    <div class="space-y-3">
      <form :if={@show_filter?} phx-change="filter_entries" class="flex items-center gap-2">
        <label class="text-xs text-gray-500">Filter type:</label>
        <select
          name="type"
          class="px-2 py-1 text-xs text-white bg-gray-950 border border-white/10 rounded-md"
        >
          <option value="all" selected={@filter == :all}>All</option>
          <option :for={t <- entry_types_list()} value={Atom.to_string(t)} selected={@filter == t}>
            {Atom.to_string(t)}
          </option>
        </select>
      </form>

      <%= if @filtered == [] do %>
        <.empty_state title="No entries" description="No entries match this view." />
      <% else %>
        <ul class="grid grid-cols-1 lg:grid-cols-2 gap-3">
          <li :for={entry <- @filtered}>
            <.entry_card entry={entry} />
          </li>
        </ul>
      <% end %>
    </div>
    """
  end

  defp timeline_panel(assigns) do
    ~H"""
    <%= if @events == [] do %>
      <.empty_state title="Timeline empty" description="No events have been recorded yet." />
    <% else %>
      <ul class="space-y-0">
        <.timeline_event :for={event <- Enum.sort_by(@events, & &1.sequence, :desc)} event={event} />
      </ul>
    <% end %>
    """
  end

  defp settings_panel(assigns) do
    ~H"""
    <div class="p-4 rounded-lg border border-white/5 bg-gray-900 space-y-4">
      <dl class="grid grid-cols-1 sm:grid-cols-2 gap-3 text-sm">
        <div>
          <dt class="text-xs text-gray-500">ID</dt>
          <dd class="text-gray-200 font-mono text-xs">{@board.id}</dd>
        </div>
        <div>
          <dt class="text-xs text-gray-500">Workspace</dt>
          <dd class="text-gray-200 capitalize">{Atom.to_string(@board.workspace)}</dd>
        </div>
        <div>
          <dt class="text-xs text-gray-500">Status</dt>
          <dd class="text-gray-200 capitalize">{Atom.to_string(@board.status)}</dd>
        </div>
        <div :if={@board.case_id}>
          <dt class="text-xs text-gray-500">Case</dt>
          <dd class="text-gray-200 font-mono text-xs">{@board.case_id}</dd>
        </div>
        <div>
          <dt class="text-xs text-gray-500">Created</dt>
          <dd class="text-gray-200 tabular-nums">{Calendar.strftime(@board.inserted_at, "%Y-%m-%d %H:%M")}</dd>
        </div>
        <div>
          <dt class="text-xs text-gray-500">Last activity</dt>
          <dd class="text-gray-200 tabular-nums">{format_last_activity(@board.last_activity_at)}</dd>
        </div>
      </dl>

      <div :if={@board.status != :archived} class="pt-3 border-t border-white/5">
        <button
          type="button"
          phx-click="archive_board"
          data-confirm="Archive this board? This cannot be undone."
          class="px-3 py-1.5 text-sm font-medium text-white bg-rose-600 hover:bg-rose-700 rounded-md"
        >
          Archive board
        </button>
      </div>
    </div>
    """
  end

  defp agents_panel(assigns) do
    by_agent =
      assigns.entries
      |> Enum.group_by(fn entry ->
        Map.get(entry.provenance, "agent_id") || Map.get(entry.provenance, :agent_id) || "unattributed"
      end)

    assigns = assign(assigns, :by_agent, by_agent)

    ~H"""
    <%= if map_size(@by_agent) == 0 do %>
      <.empty_state title="No agent activity" description="No entries have agent provenance yet." />
    <% else %>
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div
          :for={{agent_id, entries} <- @by_agent}
          class="p-4 rounded-lg border border-white/5 bg-gray-900 space-y-2"
        >
          <header class="flex items-center justify-between">
            <h3 class="text-sm font-medium text-white truncate" title={agent_id}>{agent_id}</h3>
            <span class="text-xs text-gray-400 tabular-nums">{length(entries)} entries</span>
          </header>
          <ul class="space-y-1 text-xs text-gray-400">
            <li :for={e <- Enum.take(entries, 3)} class="flex items-center gap-2">
              <.entry_type_badge type={e.type} />
              <span class="truncate">{entry_summary_text(e)}</span>
            </li>
          </ul>
        </div>
      </div>
    <% end %>
    """
  end

  defp conflicts_panel(assigns) do
    conflicts = Enum.filter(assigns.entries, &(&1.type == :conflict))
    assigns = assign(assigns, :conflicts, conflicts)

    ~H"""
    <%= if @conflicts == [] do %>
      <.empty_state
        title="No conflicts"
        description="The conflict detector hasn't flagged anything on this board."
        icon="hero-shield-check"
      />
    <% else %>
      <div class="space-y-3">
        <.conflict_panel :for={c <- @conflicts} conflict={c} />
      </div>
    <% end %>
    """
  end

  # ----------------------------------------------------------------------------
  # internal helpers
  # ----------------------------------------------------------------------------

  defp load_board(nil, _), do: {:error, :not_found}

  defp load_board(id_or_case, true) do
    case Blackboard.ensure_board_for_case(id_or_case, actor: %{kind: :system}) do
      {:ok, board} ->
        case Blackboard.get_board(board.id) do
          {:ok, %{board: b, snapshot: s}} -> {:ok, b, s}
          {:error, _} = err -> err
        end

      {:error, _} = err ->
        err
    end
  end

  defp load_board(id, false) do
    case Blackboard.get_board(id) do
      {:ok, %{board: b, snapshot: s}} -> {:ok, b, s}
      {:error, _} = err -> err
    end
  end

  defp load_entries(socket) do
    {:ok, entries, _meta} =
      Blackboard.list_entries(socket.assigns.board.id, %{}, limit: 200)

    assign(socket, :entries, entries)
  end

  defp load_events(socket) do
    {:ok, events, _meta} =
      Blackboard.list_events(socket.assigns.board.id, %{}, limit: 200)

    assign(socket, :events, events)
  end

  defp reload_snapshot(socket) do
    case Blackboard.get_board(socket.assigns.board.id) do
      {:ok, %{board: board, snapshot: snapshot}} ->
        socket
        |> assign(:board, board)
        |> assign(:snapshot, snapshot)

      _ ->
        socket
    end
  end

  defp build_body("claim", %{"primary_field" => statement}), do: %{"statement" => statement}
  defp build_body("evidence", %{"primary_field" => summary}), do: %{"summary" => summary, "direction" => "neutral"}
  defp build_body("hypothesis", %{"primary_field" => statement}), do: %{"statement" => statement}
  defp build_body("task", %{"primary_field" => title}), do: %{"title" => title}
  defp build_body("decision", %{"primary_field" => verdict}), do: %{"verdict" => verdict}
  defp build_body("signal", %{"primary_field" => kind}), do: %{"kind" => kind}
  defp build_body("observation", %{"primary_field" => summary}), do: %{"summary" => summary}
  defp build_body("artifact", %{"primary_field" => ref}), do: %{"ref" => ref, "kind" => "url"}
  defp build_body("human_note", %{"primary_field" => text}), do: %{"text" => text}
  defp build_body(_, %{"primary_field" => text}), do: %{"text" => text}
  defp build_body(_, _), do: %{}

  defp current_actor(socket) do
    user_id = socket.assigns[:current_user_id] || "anonymous"
    role = socket.assigns[:current_user_role] || :analyst
    %{kind: :human, id: user_id, role: role}
  end

  defp tab_ids, do: Enum.map(@tabs, & &1.id)

  defp entry_types_list,
    do: [:claim, :evidence, :hypothesis, :task, :decision, :conflict, :signal, :observation, :artifact, :human_note]

  defp filter_by_type(entries, :all), do: entries
  defp filter_by_type(entries, atom) when is_atom(atom), do: Enum.filter(entries, &(&1.type == atom))

  defp count_conflicts(entries), do: Enum.count(entries, &(&1.type == :conflict and &1.status == :open))

  defp format_health(nil), do: "—"
  defp format_health(score) when is_float(score), do: "#{round(score * 100)}%"

  defp format_last_activity(nil), do: "—"

  defp format_last_activity(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")

  defp board_subtitle(%Board{case_id: nil, workspace: ws}), do: "Workspace: #{Atom.to_string(ws)}"

  defp board_subtitle(%Board{case_id: cid, workspace: ws}), do: "Workspace: #{Atom.to_string(ws)} • Case: #{cid}"

  defp breadcrumbs(%Board{} = board, true) do
    [
      %{label: "Hub", href: ~p"/hub/dashboard"},
      %{label: "DD Cases", href: ~p"/hub/dd/cases"},
      %{label: board.case_id || "case", href: nil},
      %{label: "Blackboard", href: nil}
    ]
  end

  defp breadcrumbs(%Board{} = board, false) do
    [
      %{label: "Hub", href: ~p"/hub/dashboard"},
      %{label: "Blackboards", href: ~p"/hub/blackboards"},
      %{label: board.name, href: nil}
    ]
  end

  defp entry_count_pairs(snapshot, entries) do
    snap_counts =
      if snapshot && is_map(snapshot.entry_counts) do
        Enum.map(snapshot.entry_counts, fn
          {k, v} when is_atom(k) -> {Atom.to_string(k), v}
          {k, v} -> {k, v}
        end)
      else
        entries
        |> Enum.group_by(& &1.type)
        |> Enum.map(fn {k, v} -> {Atom.to_string(k), length(v)} end)
      end

    Enum.sort(snap_counts)
  end

  defp format_event_label(%Event{type: type, payload: payload}) do
    case Map.get(payload, "entry_type") || Map.get(payload, :entry_type) do
      nil -> Atom.to_string(type) |> String.replace("_", " ")
      entry_type -> "#{Atom.to_string(type) |> String.replace("_", " ")} (#{entry_type})"
    end
  end

  defp entry_summary_text(%Entry{type: :claim, body: body}),
    do: Map.get(body, "statement") || Map.get(body, :statement) || "(claim)"

  defp entry_summary_text(%Entry{type: :evidence, body: body}),
    do: Map.get(body, "summary") || Map.get(body, :summary) || "(evidence)"

  defp entry_summary_text(%Entry{type: :hypothesis, body: body}),
    do: Map.get(body, "statement") || Map.get(body, :statement) || "(hypothesis)"

  defp entry_summary_text(%Entry{type: :task, body: body}),
    do: Map.get(body, "title") || Map.get(body, :title) || "(task)"

  defp entry_summary_text(%Entry{type: :decision, body: body}),
    do: Map.get(body, "verdict") || Map.get(body, :verdict) || "(decision)"

  defp entry_summary_text(%Entry{type: type}), do: Atom.to_string(type)
end
