defmodule PrismaticWeb.IdeLive do
  @moduledoc """
  Smalltalk-like IDE workspace for Prismatic LLM Hub.

  Three-column layout:
  - **Browser (left)**: Tree view of Societies/Agents/Conversations/Threads/Turns/Prompts
  - **Inspector (center)**: Properties/Prompt/Memory/Relations/Telemetry/History tabs
  - **Transcript (right)**: Live event stream with filters and export

  Features:
  - Alt+Click for multi-pane browser views
  - ⌘K Command Palette
  - ⌘Y "Do it" (run selected prompt/agent)
  - History/Replay/Compare functionality
  - Where used? graph visualization
  - Real-time event streaming
  """

  use PrismaticWeb, :live_view

  # alias PrismaticWeb.IdeLive.{Browser, Inspector, Transcript}  # Unused
  # alias Prismatic.LLM.{Router, MemoryManager}  # Unused

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to IDE events
    PrismaticWeb.Endpoint.subscribe("ide:events")
    PrismaticWeb.Endpoint.subscribe("llm:stream")

    initial_state = %{
      # UI State
      selected_entity: nil,
      selected_type: nil,
      active_thread: nil,
      panes: [%{id: "browser-1", type: :browser, selected: nil}],
      active_pane: "browser-1",

      # IDE Features
      command_palette_open: false,
      compare_mode: false,
      where_used_open: false,
      replay_session: nil,

      # Status
      workspace_name: "Core Development",
      nodes_count: 0,
      edges_count: 0,
      cost_today: 0.0,
      p95_latency: 0,

      # Theme
      theme: "dark"
    }

    {:ok, assign(socket, initial_state)}
  end

  @impl true
  def handle_params(params, _url, socket) do
    pane_param = Map.get(params, "pane")

    socket =
      if pane_param do
        handle_pane_param(socket, pane_param)
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("pane:new", %{"type" => type, "data" => data}, socket) do
    new_pane = %{
      id: "pane-#{System.unique_integer([:positive])}",
      type: String.to_atom(type),
      selected: data
    }

    panes = socket.assigns.panes ++ [new_pane]
    socket = assign(socket, panes: panes, active_pane: new_pane.id)

    {:noreply, socket}
  end

  @impl true
  def handle_event("pane:focus", %{"pane_id" => pane_id}, socket) do
    {:noreply, assign(socket, active_pane: pane_id)}
  end

  @impl true
  def handle_event("pane:close", %{"pane_id" => pane_id}, socket) do
    panes = Enum.reject(socket.assigns.panes, &(&1.id == pane_id))

    # Ensure at least one pane remains
    panes =
      if Enum.empty?(panes) do
        [%{id: "browser-1", type: :browser, selected: nil}]
      else
        panes
      end

    active_pane =
      if socket.assigns.active_pane == pane_id do
        List.first(panes).id
      else
        socket.assigns.active_pane
      end

    socket = assign(socket, panes: panes, active_pane: active_pane)

    {:noreply, socket}
  end

  @impl true
  def handle_event("browser:select", %{"type" => type, "id" => id} = data, socket) do
    # Update active pane selection
    panes =
      Enum.map(socket.assigns.panes, fn pane ->
        if pane.id == socket.assigns.active_pane do
          %{pane | selected: data}
        else
          pane
        end
      end)

    socket =
      assign(socket,
        panes: panes,
        selected_entity: id,
        selected_type: type
      )

    # Broadcast selection to other components
    PrismaticWeb.Endpoint.broadcast("ide:events", "selection:changed", %{
      type: type,
      id: id,
      pane: socket.assigns.active_pane
    })

    {:noreply, socket}
  end

  @impl true
  def handle_event("command:palette", _params, socket) do
    {:noreply, assign(socket, command_palette_open: true)}
  end

  @impl true
  def handle_event("command:close", _params, socket) do
    {:noreply, assign(socket, command_palette_open: false)}
  end

  @impl true
  def handle_event("command:execute", %{"action" => action} = params, socket) do
    socket = execute_command(socket, action, params)
    socket = assign(socket, command_palette_open: false)

    {:noreply, socket}
  end

  @impl true
  def handle_event("do:run", _params, socket) do
    case {socket.assigns.selected_type, socket.assigns.selected_entity} do
      {"agent", agent_id} ->
        handle_run_agent(socket, agent_id)

      {"prompt", prompt_id} ->
        handle_run_prompt(socket, prompt_id)

      {"thread", thread_id} ->
        handle_run_thread(socket, thread_id)

      _ ->
        {:noreply, put_flash(socket, :error, "No runnable entity selected")}
    end
  end

  @impl true
  def handle_event("replay:start", %{"snapshot_id" => snapshot_id}, socket) do
    # TODO: Implement replay functionality
    {:noreply, assign(socket, replay_session: snapshot_id)}
  end

  @impl true
  def handle_event("compare:toggle", _params, socket) do
    {:noreply, assign(socket, compare_mode: not socket.assigns.compare_mode)}
  end

  @impl true
  def handle_event("where_used:show", %{"entity_type" => _type, "entity_id" => _id}, socket) do
    # TODO: Implement where used graph
    socket = assign(socket, where_used_open: true)
    {:noreply, socket}
  end

  @impl true
  def handle_event("where_used:close", _params, socket) do
    {:noreply, assign(socket, where_used_open: false)}
  end

  @impl true
  def handle_event("theme:set", %{"theme" => theme}, socket) do
    {:noreply, assign(socket, theme: theme)}
  end

  @impl true
  def handle_event("search:run", %{"query" => query}, socket) do
    # TODO: Implement search functionality
    Logger.info("Search query: #{query}")
    {:noreply, socket}
  end

  # PubSub event handlers

  @impl true
  def handle_info({:stream_chunk, stream_ref, chunk}, socket) do
    # Forward to transcript
    send_update(Transcript,
      id: "transcript",
      action: :stream_chunk,
      data: %{
        stream_ref: stream_ref,
        chunk: chunk
      }
    )

    {:noreply, socket}
  end

  @impl true
  def handle_info({:stream_done, stream_ref, response}, socket) do
    # Forward to transcript and update inspector
    send_update(Transcript,
      id: "transcript",
      action: :stream_done,
      data: %{
        stream_ref: stream_ref,
        response: response
      }
    )

    send_update(Inspector, id: "inspector", action: :update_response, data: response)

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{topic: "ide:events", event: event, payload: payload}, socket) do
    handle_ide_event(socket, event, payload)
  end

  @impl true
  def handle_info(%{topic: "llm:stream", event: event, payload: payload}, socket) do
    handle_llm_event(socket, event, payload)
  end

  # Private functions

  defp handle_pane_param(socket, pane_param) do
    # Parse pane parameter for deep linking
    case String.split(pane_param, ":") do
      [type, id] ->
        assign(socket,
          selected_entity: id,
          selected_type: type
        )

      _ ->
        socket
    end
  end

  defp execute_command(socket, action, params) do
    case action do
      "open_browser" ->
        handle_open_browser(socket, params)

      "search_prompt" ->
        handle_search_prompt(socket, params)

      "create_agent" ->
        handle_create_agent(socket, params)

      "create_conversation" ->
        handle_create_conversation(socket, params)

      "replay_turn" ->
        handle_replay_turn(socket, params)

      _ ->
        socket
    end
  end

  defp handle_open_browser(socket, _params) do
    # Create new browser pane
    new_pane = %{
      id: "browser-#{System.unique_integer([:positive])}",
      type: :browser,
      selected: nil
    }

    panes = socket.assigns.panes ++ [new_pane]
    assign(socket, panes: panes, active_pane: new_pane.id)
  end

  defp handle_search_prompt(socket, %{"query" => query}) do
    # TODO: Implement prompt search
    Logger.info("Searching prompts: #{query}")
    socket
  end

  defp handle_create_agent(socket, params) do
    # TODO: Implement agent creation
    Logger.info("Creating agent: #{inspect(params)}")
    socket
  end

  defp handle_create_conversation(socket, params) do
    # TODO: Implement conversation creation
    Logger.info("Creating conversation: #{inspect(params)}")
    socket
  end

  defp handle_replay_turn(socket, %{"turn_id" => turn_id}) do
    # TODO: Implement turn replay
    assign(socket, replay_session: turn_id)
  end

  defp handle_run_agent(socket, agent_id) do
    # TODO: Implement agent execution
    Logger.info("Running agent: #{agent_id}")

    # Mock stream for now
    send_update(Transcript,
      id: "transcript",
      action: :add_event,
      data: %{
        type: "agent_run",
        agent_id: agent_id,
        timestamp: DateTime.utc_now(),
        message: "Starting agent execution..."
      }
    )

    {:noreply, socket}
  end

  defp handle_run_prompt(socket, prompt_id) do
    # TODO: Implement prompt execution
    Logger.info("Running prompt: #{prompt_id}")

    send_update(Transcript,
      id: "transcript",
      action: :add_event,
      data: %{
        type: "prompt_run",
        prompt_id: prompt_id,
        timestamp: DateTime.utc_now(),
        message: "Executing prompt..."
      }
    )

    {:noreply, socket}
  end

  defp handle_run_thread(socket, thread_id) do
    # TODO: Implement thread continuation
    Logger.info("Continuing thread: #{thread_id}")

    send_update(Transcript,
      id: "transcript",
      action: :add_event,
      data: %{
        type: "thread_continue",
        thread_id: thread_id,
        timestamp: DateTime.utc_now(),
        message: "Continuing conversation thread..."
      }
    )

    {:noreply, socket}
  end

  defp handle_ide_event(socket, event, payload) do
    case event do
      "selection:changed" ->
        # Update status bar with selection info
        socket = update_status_from_selection(socket, payload)
        {:noreply, socket}

      "cost:updated" ->
        socket = assign(socket, cost_today: payload.total)
        {:noreply, socket}

      "latency:updated" ->
        socket = assign(socket, p95_latency: payload.p95)
        {:noreply, socket}

      _ ->
        {:noreply, socket}
    end
  end

  defp handle_llm_event(socket, event, payload) do
    case event do
      "stream:started" ->
        send_update(Transcript, id: "transcript", action: :stream_started, data: payload)
        {:noreply, socket}

      "turn:completed" ->
        # Update cost and latency stats
        socket = update_stats_from_turn(socket, payload)
        {:noreply, socket}

      _ ->
        {:noreply, socket}
    end
  end

  defp update_status_from_selection(socket, _payload) do
    # TODO: Load entity metadata and update counts
    socket
  end

  defp update_stats_from_turn(socket, _payload) do
    # TODO: Calculate running totals
    socket
  end
end
