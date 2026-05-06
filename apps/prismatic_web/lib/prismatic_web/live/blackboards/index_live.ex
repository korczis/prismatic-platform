defmodule PrismaticWeb.Blackboards.IndexLive do
  @moduledoc """
  `/hub/blackboards` — list of all event-sourced Blackboard boards.

  Filters: workspace, status, case_id (string match), name prefix.
  Real-time: subscribes to `"blackboard:lobby"` to render new boards as
  they are created.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.BlackboardComponents
  import PrismaticWeb.Components.PageHeader

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.{Board, PubSub}

  @page_size 25

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: PubSub.subscribe_lobby()

    {:ok,
     socket
     |> assign(:page_title, "Blackboards")
     |> assign(:filter, %{workspace: :all, status: :open, name_prefix: nil, case_id: nil})
     |> assign(:offset, 0)
     |> assign(:has_more, false)
     |> stream_configure(:boards, dom_id: &("board-" <> &1.id))
     |> stream(:boards, [])
     |> load_boards()}
  end

  @impl true
  def handle_params(_params, _uri, socket), do: {:noreply, socket}

  @impl true
  def handle_event("filter", params, socket) do
    workspace = parse_workspace_filter(Map.get(params, "workspace"))
    status = parse_status_filter(Map.get(params, "status"))
    name_prefix = empty_to_nil(Map.get(params, "name_prefix"))
    case_id = empty_to_nil(Map.get(params, "case_id"))

    socket =
      socket
      |> assign(:filter, %{workspace: workspace, status: status, name_prefix: name_prefix, case_id: case_id})
      |> assign(:offset, 0)
      |> stream(:boards, [], reset: true)
      |> load_boards()

    {:noreply, socket}
  end

  def handle_event("create_board", %{"name" => name} = params, socket) when is_binary(name) and name != "" do
    workspace_str = Map.get(params, "workspace", "general")

    actor = %{
      kind: :human,
      role: socket.assigns[:current_user_role] || :analyst,
      id: socket.assigns[:current_user_id] || "anonymous"
    }

    attrs = %{name: String.trim(name), workspace: workspace_str}

    case Blackboard.create_board(attrs, actor: actor) do
      {:ok, %Board{} = board} ->
        {:noreply, push_navigate(socket, to: ~p"/hub/blackboards/#{board.id}")}

      {:error, %Ecto.Changeset{} = cs} ->
        {:noreply, put_flash(socket, :error, "Validation failed: #{inspect(cs.errors)}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Could not create board: #{inspect(reason)}")}
    end
  end

  def handle_event("create_board", _params, socket) do
    {:noreply, put_flash(socket, :error, "Board name is required")}
  end

  def handle_event("load_more", _params, socket) do
    socket =
      socket
      |> update(:offset, &(&1 + @page_size))
      |> load_boards()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:board_created, %Board{} = board}, socket) do
    if matches_filter?(board, socket.assigns.filter) do
      {:noreply, stream_insert(socket, :boards, board, at: 0)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:board_archived, %Board{} = board}, socket) do
    {:noreply, stream_insert(socket, :boards, board)}
  end

  def handle_info(_other, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-screen-2xl mx-auto p-4 space-y-6">
      <.page_header
        title="Blackboards"
        subtitle="Event-sourced coordination boards for DD cases, agent reasoning, and decisions."
        breadcrumb_items={[
          %{label: "Hub", href: ~p"/hub/dashboard"},
          %{label: "Blackboards", href: nil}
        ]}
      >
        <:actions>
          <button
            type="button"
            phx-click={Phoenix.LiveView.JS.toggle(to: "#new-board-form")}
            class="inline-flex items-center gap-2 px-3 py-1.5 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 rounded-md"
          >
            New board
          </button>
        </:actions>
      </.page_header>

      <div id="new-board-form" class="hidden p-4 rounded-lg border border-white/5 bg-gray-900">
        <form phx-submit="create_board" class="grid grid-cols-1 sm:grid-cols-3 gap-3">
          <input
            type="text"
            name="name"
            required
            placeholder="Board name (e.g. Acquisition X DD)"
            class="col-span-2 px-3 py-2 text-sm text-white bg-gray-950 border border-white/10 rounded-md focus:outline-none focus:border-indigo-500"
          />
          <select
            name="workspace"
            class="px-3 py-2 text-sm text-white bg-gray-950 border border-white/10 rounded-md focus:outline-none focus:border-indigo-500"
          >
            <option value="general">General</option>
            <option value="dd">DD</option>
            <option value="osint">OSINT</option>
            <option value="decision">Decision</option>
          </select>
          <button
            type="submit"
            class="col-span-3 px-3 py-2 text-sm font-medium text-white bg-emerald-600 hover:bg-emerald-700 rounded-md"
          >
            Create board
          </button>
        </form>
      </div>

      <form phx-change="filter" class="grid grid-cols-1 sm:grid-cols-4 gap-3">
        <select name="workspace" class="px-3 py-2 text-sm text-white bg-gray-950 border border-white/10 rounded-md">
          <option value="all" selected={@filter.workspace == :all}>All workspaces</option>
          <option value="dd" selected={@filter.workspace == :dd}>DD</option>
          <option value="osint" selected={@filter.workspace == :osint}>OSINT</option>
          <option value="decision" selected={@filter.workspace == :decision}>Decision</option>
          <option value="general" selected={@filter.workspace == :general}>General</option>
        </select>
        <select name="status" class="px-3 py-2 text-sm text-white bg-gray-950 border border-white/10 rounded-md">
          <option value="open" selected={@filter.status == :open}>Open</option>
          <option value="resolved" selected={@filter.status == :resolved}>Resolved</option>
          <option value="archived" selected={@filter.status == :archived}>Archived</option>
          <option value="all" selected={@filter.status == :all}>All</option>
        </select>
        <input
          type="text"
          name="case_id"
          value={@filter.case_id}
          placeholder="case_id"
          class="px-3 py-2 text-sm text-white bg-gray-950 border border-white/10 rounded-md"
        />
        <input
          type="text"
          name="name_prefix"
          value={@filter.name_prefix}
          placeholder="name starts with..."
          class="px-3 py-2 text-sm text-white bg-gray-950 border border-white/10 rounded-md"
        />
      </form>

      <div id="boards-grid" phx-update="stream" class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3">
        <article
          :for={{dom_id, board} <- @streams.boards}
          id={dom_id}
          class="p-4 rounded-lg border border-white/5 bg-gray-900/60 hover:border-indigo-500/40 transition-colors"
        >
          <header class="flex items-start justify-between gap-3 mb-2">
            <a
              navigate={~p"/hub/blackboards/#{board.id}"}
              class="text-sm font-medium text-white hover:text-indigo-300 truncate"
            >
              {board.name}
            </a>
            <.board_health_badge board={board} />
          </header>

          <dl class="grid grid-cols-2 gap-2 text-xs text-gray-400">
            <div>
              <dt class="text-gray-500">Workspace</dt>
              <dd class="text-gray-200 capitalize">{Atom.to_string(board.workspace)}</dd>
            </div>
            <div :if={board.case_id}>
              <dt class="text-gray-500">Case</dt>
              <dd class="text-gray-200 truncate" title={board.case_id}>{board.case_id}</dd>
            </div>
            <div>
              <dt class="text-gray-500">Events</dt>
              <dd class="text-gray-200 tabular-nums">{board.last_event_sequence}</dd>
            </div>
            <div :if={board.last_activity_at}>
              <dt class="text-gray-500">Last</dt>
              <dd class="text-gray-200 tabular-nums">
                {Calendar.strftime(board.last_activity_at, "%Y-%m-%d %H:%M")}
              </dd>
            </div>
          </dl>
        </article>
      </div>

      <%= if @streams.boards.inserts == [] and not @has_more do %>
        <.empty_state
          title="No boards yet"
          description="Create the first board for your DD case, OSINT investigation, or decision pipeline."
          icon="hero-square-3-stack-3d"
        >
          <:action>
            <button
              type="button"
              phx-click={Phoenix.LiveView.JS.show(to: "#new-board-form")}
              class="px-3 py-1.5 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 rounded-md"
            >
              New board
            </button>
          </:action>
        </.empty_state>
      <% end %>

      <div :if={@has_more} class="flex justify-center">
        <button
          type="button"
          phx-click="load_more"
          class="px-3 py-1.5 text-sm text-gray-300 bg-gray-900 hover:bg-gray-800 rounded-md border border-white/5"
        >
          Load more
        </button>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # internal helpers
  # ----------------------------------------------------------------------------

  defp load_boards(socket) do
    filters = filter_to_store(socket.assigns.filter)

    case Blackboard.list_boards(filters, limit: @page_size, offset: socket.assigns.offset) do
      {:ok, boards, %{has_more: has_more}} ->
        socket
        |> stream(:boards, boards)
        |> assign(:has_more, has_more)

      _ ->
        socket
    end
  end

  defp filter_to_store(filter) do
    Enum.reduce(filter, %{}, fn
      {_, nil}, acc -> acc
      {:workspace, :all}, acc -> acc
      {:status, :all}, acc -> acc
      {:workspace, ws}, acc -> Map.put(acc, :workspace, ws)
      {:status, st}, acc -> Map.put(acc, :status, st)
      {:case_id, val}, acc when is_binary(val) and val != "" -> Map.put(acc, :case_id, val)
      {:name_prefix, val}, acc when is_binary(val) and val != "" -> Map.put(acc, :name_prefix, val)
      _, acc -> acc
    end)
  end

  defp parse_workspace_filter(nil), do: :all
  defp parse_workspace_filter("all"), do: :all

  defp parse_workspace_filter(val) do
    case Board.parse_workspace(val) do
      {:ok, atom} -> atom
      _ -> :all
    end
  end

  defp parse_status_filter(nil), do: :open
  defp parse_status_filter("all"), do: :all

  defp parse_status_filter(val) do
    case Board.parse_status(val) do
      {:ok, atom} -> atom
      _ -> :open
    end
  end

  defp empty_to_nil(nil), do: nil
  defp empty_to_nil(""), do: nil
  defp empty_to_nil(val) when is_binary(val), do: String.trim(val)

  defp matches_filter?(%Board{}, %{workspace: :all, status: :all}), do: true
  defp matches_filter?(%Board{} = board, %{workspace: :all, status: status}), do: board.status == status
  defp matches_filter?(%Board{} = board, %{workspace: ws, status: :all}), do: board.workspace == ws

  defp matches_filter?(%Board{} = board, %{workspace: ws, status: status}),
    do: board.workspace == ws and board.status == status

  defp matches_filter?(_, _), do: false
end
