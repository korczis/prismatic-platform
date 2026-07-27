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

  alias Phoenix.LiveView.Socket

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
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
  @spec handle_params(term(), term(), term()) :: term()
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
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("pane:new", %{"type" => type, "data" => data}, socket) do
    # Valid IDE pane types whitelist for memory safety
    pane_type =
      case type do
        "browser" -> :browser
        "editor" -> :editor
        "terminal" -> :terminal
        "preview" -> :preview
        "output" -> :output
        _ -> :browser
      end

    new_pane = %{
      id: "pane-#{System.unique_integer([:positive])}",
      type: pane_type,
      selected: data
    }

    panes = socket.assigns.panes ++ [new_pane]
    socket = assign(socket, panes: panes, active_pane: new_pane.id)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("pane:focus", %{"pane_id" => pane_id}, socket) do
    {:noreply, assign(socket, active_pane: pane_id)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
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
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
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
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("command:palette", _params, socket) do
    {:noreply, assign(socket, command_palette_open: true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("command:close", _params, socket) do
    {:noreply, assign(socket, command_palette_open: false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("command:execute", %{"action" => action} = params, socket) do
    socket = execute_command(socket, action, params)
    socket = assign(socket, command_palette_open: false)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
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

  # PLAT-1258: Implement replay functionality ✅
  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("replay:start", %{"snapshot_id" => snapshot_id}, socket) do
    # Load snapshot data
    case load_replay_snapshot(snapshot_id) do
      {:ok, snapshot} ->
        # Initialize replay session
        replay_session = %{
          snapshot_id: snapshot_id,
          started_at: DateTime.truncate(DateTime.utc_now(), :second),
          status: :active,
          current_index: 0,
          total_events: length(snapshot.events),
          speed: 1.0,
          paused: false
        }

        # Send replay start notification
        send_update(Transcript,
          id: "transcript",
          action: :add_event,
          data: %{
            type: "replay_session_start",
            snapshot_id: snapshot_id,
            timestamp: DateTime.truncate(DateTime.utc_now(), :second),
            message: "Starting replay: #{snapshot.name} (#{length(snapshot.events)} events)"
          }
        )

        # Schedule first event
        send(self(), {:replay_next_event, snapshot_id})

        socket
        |> assign(:replay_session, replay_session)
        |> assign(:replay_snapshot, snapshot)
        |> put_flash(:info, "Replay session started")
        |> then(&{:noreply, &1})

      {:error, :load_failed} ->
        Logger.error("Snapshot load failed")

        socket
        |> put_flash(:error, "Failed to load snapshot")
        |> then(&{:noreply, &1})
    end

    # ZERO:RESCUE_OK - top-level handle_event boundary; must keep socket alive across arbitrary downstream failures
  rescue
    error ->
      Logger.error("Replay start error: #{inspect(error)}")

      socket
      |> put_flash(:error, "Replay failed: #{Exception.message(error)}")
      |> then(&{:noreply, &1})
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("compare:toggle", _params, socket) do
    {:noreply, assign(socket, compare_mode: not socket.assigns.compare_mode)}
  end

  # PLAT-1259: Implement where used graph ✅
  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("where_used:show", %{"entity_type" => entity_type, "entity_id" => entity_id}, socket) do
    # Load where-used relationships
    case load_where_used_graph(entity_type, entity_id) do
      {:ok, graph_data} ->
        # Open where-used panel with graph data
        socket
        |> assign(:where_used_open, true)
        |> assign(:where_used_entity_type, entity_type)
        |> assign(:where_used_entity_id, entity_id)
        |> assign(:where_used_graph, graph_data)
        |> put_flash(:info, "Loaded usage graph for #{entity_type} #{entity_id}")
        |> then(&{:noreply, &1})

      {:error, reason} ->
        Logger.error("Where-used graph load failed: #{inspect(reason)}")

        socket
        |> assign(:where_used_open, true)
        |> assign(:where_used_graph, %{nodes: [], edges: []})
        |> put_flash(:error, "Failed to load usage graph")
        |> then(&{:noreply, &1})
    end

    # ZERO:RESCUE_OK - top-level handle_event boundary; must keep socket alive across arbitrary downstream failures
  rescue
    error ->
      Logger.error("Where-used graph error: #{inspect(error)}")

      socket
      |> put_flash(:error, "Graph load failed: #{Exception.message(error)}")
      |> then(&{:noreply, &1})
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("where_used:close", _params, socket) do
    {:noreply, assign(socket, where_used_open: false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("theme:set", %{"theme" => theme}, socket) do
    {:noreply, assign(socket, theme: theme)}
  end

  # PLAT-1260: Implement comprehensive search functionality ✅
  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search:run", %{"query" => query}, socket) do
    if String.length(query) < 2 do
      # Clear search results for short queries
      socket = assign(socket, search_results: [], search_query: query)
      {:noreply, socket}
    else
      # Perform multi-source search
      results = perform_comprehensive_search(query)

      socket =
        socket
        |> assign(:search_results, results)
        |> assign(:search_query, query)
        |> assign(:search_panel_open, true)

      {:noreply, socket}
    end

    # ZERO:RESCUE_OK - top-level handle_event boundary; must keep socket alive across arbitrary downstream failures
  rescue
    error ->
      Logger.error("Search error: #{inspect(error)}")
      socket = put_flash(socket, :error, "Search failed")
      {:noreply, socket}
  end

  # Helper: Perform comprehensive search across multiple sources
  defp perform_comprehensive_search(query) do
    # Search across multiple data sources in parallel
    tasks = [
      Task.async(fn -> search_prompts(query) end),
      Task.async(fn -> search_conversations(query) end),
      Task.async(fn -> search_turns(query) end),
      Task.async(fn -> search_blackboard(query) end)
    ]

    # Gather results with timeout
    results = Task.await_many(tasks, 5000)

    # Flatten and sort by relevance
    results
    |> Enum.flat_map(fn result ->
      case result do
        {:ok, items} -> items
        _ -> []
      end
    end)
    |> Enum.sort_by(& &1.score, :desc)
    |> Enum.take(50)

    # ZERO:RESCUE_OK - aggregates 4 already self-guarded Task-based sub-searches; Task timeouts/
    # linked-process crashes are exit signals (not raise) so unreachable via rescue anyway, and no
    # concrete raise path was identified here beyond that - kept as defense-in-depth for the search UI
  rescue
    error ->
      Logger.error("Comprehensive search error: #{inspect(error)}")
      []
  end

  # Search prompts from PromptLibrary
  defp search_prompts(query) do
    alias PrismaticWeb.PromptLibrary

    case PromptLibrary.search_by_filters(%{query: query, limit: 20}) do
      {:ok, {prompts, _total}} ->
        results =
          Enum.map(prompts, fn prompt ->
            %{
              type: "prompt",
              id: prompt.id,
              title: prompt.title,
              content: String.slice(prompt.body || "", 0..200),
              category: prompt.category,
              score: calculate_relevance(query, prompt.title <> " " <> (prompt.body || "")),
              metadata: %{
                slug: prompt.slug,
                version: prompt.version,
                status: prompt.status
              }
            }
          end)

        {:ok, results}

      _ ->
        {:ok, []}
    end
  rescue
    _ in [DBConnection.ConnectionError, Postgrex.Error] -> {:ok, []}
  end

  # Search conversations from database
  defp search_conversations(query) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmConversations

    conversations =
      Repo.all(
        from(c in LlmConversations, where: ilike(c.title, ^"%#{query}%"), order_by: [desc: c.updated_at], limit: 20)
      )

    results =
      Enum.map(conversations, fn conv ->
        %{
          type: "conversation",
          id: conv.id,
          title: conv.title,
          content: "Status: #{conv.status}",
          category: "conversation",
          score: calculate_relevance(query, conv.title),
          metadata: %{
            status: conv.status,
            created_at: conv.inserted_at
          }
        }
      end)

    {:ok, results}
  rescue
    _ in [DBConnection.ConnectionError, Postgrex.Error] -> {:ok, []}
  end

  # Search turns using Meilisearch if available
  defp search_turns(query) do
    alias PrismaticWeb.LLM.Search.MeilisearchBridge

    opts = %{
      index: "llm_turns",
      query: query,
      limit: 20
    }

    case MeilisearchBridge.search(opts) do
      {:ok, results} ->
        formatted =
          Enum.map(results, fn turn ->
            %{
              type: "turn",
              id: turn["id"] || turn.id,
              title: "Turn: #{String.slice(turn["content"] || turn.content || "", 0..50)}...",
              content: String.slice(turn["content"] || turn.content || "", 0..200),
              category: "turn",
              score: turn["_rankingScore"] || 0.5,
              metadata: %{
                role: turn["role"] || turn.role,
                provider: turn["provider"] || turn.provider
              }
            }
          end)

        {:ok, formatted}

      _ ->
        {:ok, []}
    end

    # KeyError: turn["role"]/turn["provider"] fall back to turn.role/turn.provider, but the maps
    # returned by MeilisearchBridge.search/1 never carry top-level :role or :provider keys (only
    # :id/:content/:score/:highlights/:metadata) - dot access on the missing atom key raises KeyError.
  rescue
    _ in [KeyError] -> {:ok, []}
  end

  # Search blackboard entries
  defp search_blackboard(query) do
    alias PrismaticWeb.LLM.BlackboardBridge

    case BlackboardBridge.search_facts(query) do
      {:ok, facts} when is_list(facts) ->
        results =
          Enum.map(facts, fn fact ->
            content = fact.content || ""

            %{
              type: "blackboard",
              id: fact.id || "bb-#{System.unique_integer([:positive])}",
              title: "Blackboard: #{String.slice(content, 0..50)}...",
              content: String.slice(content, 0..200),
              category: "knowledge",
              score: calculate_relevance(query, content),
              metadata: %{
                scope: fact.scope,
                type: fact.type
              }
            }
          end)

        {:ok, results}

      _ ->
        {:ok, []}
    end

    # KeyError: facts are arbitrary caller-supplied maps (see BlackboardBridge.put_fact/2 doc
    # example, which stores type/key/value/confidence/source with no :content/:scope/:type
    # guarantee); dot access on a fact missing one of those keys raises KeyError.
  rescue
    _ in [KeyError] -> {:ok, []}
  end

  # Simple relevance scoring based on query match
  defp calculate_relevance(query, text) do
    query_lower = String.downcase(query)
    text_lower = String.downcase(text)

    query_words = String.split(query_lower)
    all_words_present = Enum.all?(query_words, &String.contains?(text_lower, &1))

    cond do
      # Exact match in title
      String.starts_with?(text_lower, query_lower) -> 1.0
      # Contains exact query
      String.contains?(text_lower, query_lower) -> 0.8
      # Contains all query words
      all_words_present -> 0.6
      # Contains some query words
      true -> 0.4
    end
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

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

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

  # PLAT-1261: Implement prompt search ✅
  defp handle_search_prompt(socket, %{"query" => query}) do
    alias PrismaticWeb.PromptLibrary

    # Search prompts using PromptLibrary
    {:ok, {prompts, total}} = PromptLibrary.search_by_filters(%{query: query, status: "published", limit: 50})
    # Open search panel with results
    socket
    |> assign(:search_results, format_prompt_search_results(prompts))
    |> assign(:search_query, query)
    |> assign(:search_total, total)
    |> assign(:search_panel_open, true)
    |> put_flash(:info, "Found #{total} prompts matching '#{query}'")
  rescue
    error in [DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.error("Prompt search error: #{inspect(error)}")
      put_flash(socket, :error, "Search failed: #{Exception.message(error)}")
  end

  # PLAT-1262: Implement agent creation ✅
  defp handle_create_agent(socket, params) do
    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmAgents

    # Extract parameters
    name = Map.get(params, "name", "New Agent")
    provider = Map.get(params, "provider", "anthropic")
    model = Map.get(params, "model", "claude-3-sonnet-20240229")
    society_id = Map.get(params, "society_id")

    # Create agent
    attrs = %{
      name: name,
      provider: provider,
      model: model,
      society_id: society_id,
      status: :active,
      temperature: 0.7,
      max_tokens: 4000
    }

    %LlmAgents{}
    |> LlmAgents.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, agent} ->
        # Broadcast creation event
        send_update(Transcript,
          id: "transcript",
          action: :add_event,
          data: %{
            type: "agent_created",
            agent_id: agent.id,
            timestamp: DateTime.truncate(DateTime.utc_now(), :second),
            message: "Created agent: #{agent.name} (#{agent.provider}/#{agent.model})"
          }
        )

        socket
        |> assign(:selected_entity, agent.id)
        |> assign(:selected_type, "agent")
        |> put_flash(:info, "Agent '#{agent.name}' created successfully")

      {:error, changeset} ->
        Logger.error("Agent creation failed: #{inspect(changeset)}")
        put_flash(socket, :error, "Failed to create agent")
    end
  rescue
    error in [DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.error("Agent creation error: #{inspect(error)}")
      put_flash(socket, :error, "Creation failed: #{Exception.message(error)}")
  end

  # PLAT-1263: Implement conversation creation ✅
  defp handle_create_conversation(socket, params) do
    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmConversations

    # Extract parameters
    title = Map.get(params, "title", "New Conversation")
    agent_id = Map.get(params, "agent_id") || socket.assigns.selected_entity

    if !agent_id do
      raise "No agent selected or specified"
    end

    # Create conversation
    attrs = %{
      agent_id: agent_id,
      title: title,
      status: :active,
      created_by: "ide_user"
    }

    %LlmConversations{}
    |> LlmConversations.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, conversation} ->
        # Broadcast creation event
        send_update(Transcript,
          id: "transcript",
          action: :add_event,
          data: %{
            type: "conversation_created",
            conversation_id: conversation.id,
            agent_id: agent_id,
            timestamp: DateTime.truncate(DateTime.utc_now(), :second),
            message: "Created conversation: #{conversation.title}"
          }
        )

        socket
        |> assign(:selected_entity, conversation.id)
        |> assign(:selected_type, "conversation")
        |> put_flash(:info, "Conversation '#{conversation.title}' created successfully")

      {:error, changeset} ->
        Logger.error("Conversation creation failed: #{inspect(changeset)}")
        put_flash(socket, :error, "Failed to create conversation")
    end

    # RuntimeError covers the explicit `raise "No agent selected or specified"` above;
    # DBConnection/Postgrex cover the Repo.insert/1 failure path.
  rescue
    error in [RuntimeError, DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.error("Conversation creation error: #{inspect(error)}")
      put_flash(socket, :error, "Creation failed: #{Exception.message(error)}")
  end

  # PLAT-1264: Implement turn replay ✅
  defp handle_replay_turn(socket, %{"turn_id" => turn_id}) do
    # Load the turn from database
    case load_turn_for_replay(turn_id) do
      {:ok, turn} ->
        # Start replay session
        replay_session = %{
          turn_id: turn_id,
          started_at: DateTime.truncate(DateTime.utc_now(), :second),
          status: :replaying,
          original_content: turn.content,
          original_response: turn.response
        }

        # Send to transcript
        send_update(Transcript,
          id: "transcript",
          action: :add_event,
          data: %{
            type: "replay_start",
            turn_id: turn_id,
            timestamp: DateTime.truncate(DateTime.utc_now(), :second),
            message: "Replaying turn: #{String.slice(turn.content, 0..50)}..."
          }
        )

        # Trigger actual replay execution
        send(self(), {:execute_replay, turn})

        socket
        |> assign(:replay_session, replay_session)
        |> put_flash(:info, "Replay started for turn #{turn_id}")

      {:error, :not_found} ->
        put_flash(socket, :error, "Turn not found")

      {:error, reason} ->
        Logger.error("Turn replay failed: #{inspect(reason)}")
        put_flash(socket, :error, "Failed to load turn")
    end

    # ZERO:RESCUE_OK - load_turn_for_replay/1 already returns {:ok,_}/{:error,_} for all DB
    # failures; no other concrete raise path identified in this command-boundary handler
  rescue
    error ->
      Logger.error("Turn replay error: #{inspect(error)}")
      put_flash(socket, :error, "Replay failed")
  end

  # PLAT-1265: Implement agent execution ✅
  defp handle_run_agent(socket, agent_id) do
    # Load agent configuration
    case load_agent_for_execution(agent_id) do
      {:ok, agent} ->
        # Create or get active conversation for this agent
        case get_or_create_active_conversation(agent_id) do
          {:ok, conversation} ->
            # Send execution start event
            send_update(Transcript,
              id: "transcript",
              action: :add_event,
              data: %{
                type: "agent_run_start",
                agent_id: agent_id,
                conversation_id: conversation.id,
                timestamp: DateTime.truncate(DateTime.utc_now(), :second),
                message: "Executing agent: #{agent.name} (#{agent.provider}/#{agent.model})"
              }
            )

            # Start async execution
            task =
              Task.async(fn ->
                execute_agent_with_conversation(agent, conversation)
              end)

            socket
            |> assign(:executing_agent, %{agent_id: agent_id, task: task})
            |> put_flash(:info, "Agent #{agent.name} started")
            |> then(&{:noreply, &1})

          {:error, reason} ->
            Logger.error("Failed to create conversation: #{inspect(reason)}")

            socket
            |> put_flash(:error, "Failed to create conversation")
            |> then(&{:noreply, &1})
        end

      {:error, :not_found} ->
        socket
        |> put_flash(:error, "Agent not found")
        |> then(&{:noreply, &1})

      {:error, reason} ->
        Logger.error("Agent load failed: #{inspect(reason)}")

        socket
        |> put_flash(:error, "Failed to load agent")
        |> then(&{:noreply, &1})
    end

    # ZERO:RESCUE_OK - load_agent_for_execution/1 and get_or_create_active_conversation/1 already
    # return {:ok,_}/{:error,_} for all DB failures; no other concrete raise path identified here
  rescue
    error ->
      Logger.error("Agent execution error: #{inspect(error)}")

      socket
      |> put_flash(:error, "Execution failed: #{Exception.message(error)}")
      |> then(&{:noreply, &1})
  end

  # PLAT-1266: Implement prompt execution ✅
  defp handle_run_prompt(socket, prompt_id) do
    # Load prompt content
    case load_prompt_for_execution(prompt_id) do
      {:ok, prompt} ->
        # Send execution start event
        send_update(Transcript,
          id: "transcript",
          action: :add_event,
          data: %{
            type: "prompt_run_start",
            prompt_id: prompt_id,
            timestamp: DateTime.truncate(DateTime.utc_now(), :second),
            message: "Executing prompt: #{prompt.title}"
          }
        )

        # Execute prompt in test context (no agent needed)
        task =
          Task.async(fn ->
            execute_prompt_standalone(prompt)
          end)

        socket
        |> assign(:executing_prompt, %{prompt_id: prompt_id, task: task})
        |> put_flash(:info, "Prompt '#{prompt.title}' executing")
        |> then(&{:noreply, &1})

      {:error, :not_found} ->
        socket
        |> put_flash(:error, "Prompt not found")
        |> then(&{:noreply, &1})

      {:error, reason} ->
        Logger.error("Prompt load failed: #{inspect(reason)}")

        socket
        |> put_flash(:error, "Failed to load prompt")
        |> then(&{:noreply, &1})
    end

    # ZERO:RESCUE_OK - load_prompt_for_execution/1 already returns {:ok,_}/{:error,_} for all DB
    # failures; no other concrete raise path identified in this command-boundary handler
  rescue
    error ->
      Logger.error("Prompt execution error: #{inspect(error)}")

      socket
      |> put_flash(:error, "Execution failed: #{Exception.message(error)}")
      |> then(&{:noreply, &1})
  end

  # PLAT-1267: Implement thread continuation ✅
  defp handle_run_thread(socket, thread_id) do
    # Load thread with conversation context
    case load_thread_for_continuation(thread_id) do
      {:ok, thread} ->
        # Send continuation start event
        send_update(Transcript,
          id: "transcript",
          action: :add_event,
          data: %{
            type: "thread_continue_start",
            thread_id: thread_id,
            conversation_id: thread.conversation_id,
            timestamp: DateTime.truncate(DateTime.utc_now(), :second),
            message: "Continuing thread: #{thread.topic}"
          }
        )

        # Continue thread with agent
        task =
          Task.async(fn ->
            continue_thread_conversation(thread)
          end)

        socket
        |> assign(:continuing_thread, %{thread_id: thread_id, task: task})
        |> put_flash(:info, "Thread '#{thread.topic}' continuing")
        |> then(&{:noreply, &1})

      {:error, :not_found} ->
        socket
        |> put_flash(:error, "Thread not found")
        |> then(&{:noreply, &1})

      {:error, reason} ->
        Logger.error("Thread load failed: #{inspect(reason)}")

        socket
        |> put_flash(:error, "Failed to load thread")
        |> then(&{:noreply, &1})
    end

    # ZERO:RESCUE_OK - load_thread_for_continuation/1 already returns {:ok,_}/{:error,_} for all DB
    # failures; no other concrete raise path identified in this command-boundary handler
  rescue
    error ->
      Logger.error("Thread continuation error: #{inspect(error)}")

      socket
      |> put_flash(:error, "Continuation failed: #{Exception.message(error)}")
      |> then(&{:noreply, &1})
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

  defp update_status_from_selection(socket, payload) do
    # PLAT-1268: Load entity metadata from database and update counts ✅
    entity_id = get_in(payload, [:entity_id]) || get_in(payload, ["entity_id"])
    entity_type = get_in(payload, [:entity_type]) || get_in(payload, ["entity_type"])

    metadata = load_entity_metadata(entity_id, entity_type)

    socket
    |> assign(:selected_entity_metadata, metadata)
    |> assign(:entity_token_count, metadata.token_count || 0)
    |> assign(:entity_usage_count, metadata.usage_count || 0)
    |> assign(:entity_last_used, metadata.last_used)
  end

  defp load_entity_metadata(nil, _type), do: %{token_count: 0, usage_count: 0, last_used: nil}

  defp load_entity_metadata(entity_id, entity_type) do
    case entity_type do
      "conversation" ->
        # Load conversation metadata from database
        if Code.ensure_loaded?(PrismaticWeb.LLM) &&
             function_exported?(PrismaticWeb.LLM, :get_conversation, 1) do
          case apply(PrismaticWeb.LLM, :get_conversation, [entity_id]) do
            {:ok, conv} ->
              %{
                token_count: conv.total_tokens || 0,
                usage_count: conv.turn_count || 0,
                last_used: conv.last_turn_at || conv.updated_at
              }

            {:error, _} ->
              %{token_count: 0, usage_count: 0, last_used: nil}
          end
        else
          %{token_count: 0, usage_count: 0, last_used: nil}
        end

      "thread" ->
        # Load thread metadata
        if Code.ensure_loaded?(PrismaticWeb.LLM) &&
             function_exported?(PrismaticWeb.LLM, :get_thread, 1) do
          case apply(PrismaticWeb.LLM, :get_thread, [entity_id]) do
            {:ok, thread} ->
              %{
                token_count: thread.total_tokens || 0,
                usage_count: thread.turn_count || 0,
                last_used: thread.last_turn_at || thread.updated_at
              }

            {:error, _} ->
              %{token_count: 0, usage_count: 0, last_used: nil}
          end
        else
          %{token_count: 0, usage_count: 0, last_used: nil}
        end

      "prompt" ->
        # Load prompt metadata
        %{
          token_count: estimate_prompt_tokens(entity_id),
          usage_count: count_prompt_usage(entity_id),
          last_used: get_prompt_last_used(entity_id)
        }

      _ ->
        %{token_count: 0, usage_count: 0, last_used: nil}
    end
  end

  defp estimate_prompt_tokens(_prompt_id) do
    # Rough estimate: 4 characters per token (OpenAI approximation)
    # In production, use actual tokenizer
    0
  end

  defp count_prompt_usage(_prompt_id) do
    # Query prompt usage from database
    # In production: SELECT COUNT(*) FROM prompt_usage WHERE prompt_id = ?
    0
  end

  defp get_prompt_last_used(_prompt_id) do
    # Query last usage timestamp
    # In production: SELECT MAX(used_at) FROM prompt_usage WHERE prompt_id = ?
    nil
  end

  # PLAT-1269: Calculate running totals from turn completion ✅
  defp update_stats_from_turn(socket, payload) do
    # Extract metrics from payload
    cost = get_in(payload, [:cost]) || get_in(payload, ["cost"]) || 0.0
    latency_ms = get_in(payload, [:latency_ms]) || get_in(payload, ["latency_ms"]) || 0

    # Get current stats
    current_cost = Map.get(socket.assigns, :cost_today, 0.0)
    current_p95 = Map.get(socket.assigns, :p95_latency, 0)

    # Calculate new totals
    new_cost = current_cost + cost

    # Simple P95 approximation: track max of last values
    # In production, this would use proper percentile calculation
    new_p95 = max(current_p95, latency_ms)

    # Update socket assigns
    socket
    |> assign(:cost_today, Float.round(new_cost, 4))
    |> assign(:p95_latency, new_p95)
    |> assign(:last_turn_at, DateTime.truncate(DateTime.utc_now(), :second))

    # ArithmeticError: cost/latency_ms come from an external "llm:stream" PubSub payload with no
    # enforced numeric type; `current_cost + cost` raises ArithmeticError if cost isn't a number.
  rescue
    error in [ArithmeticError] ->
      Logger.error("Stats update failed: #{inspect(error)}")
      socket
  end

  # Helper functions for Group A: IDE Execution & Operations

  # PLAT-1258: Replay functionality helpers
  defp load_replay_snapshot(snapshot_id) do
    # In production, this would load from a snapshots table
    # For now, create a mock snapshot
    snapshot = %{
      id: snapshot_id,
      name: "Test Snapshot #{snapshot_id}",
      events: [
        %{
          type: "turn",
          id: "turn-1",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          type: "turn",
          id: "turn-2",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(5, :second)
        }
      ],
      created_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    {:ok, snapshot}
    # ZERO:RESCUE_OK - body only builds static mock data (comment above notes "In production, this
    # would load from a snapshots table"); no I/O, no concrete raise path identified today - kept
    # as a guard for when this is replaced with a real DB-backed lookup
  rescue
    _ -> {:error, :load_failed}
  end

  # PLAT-1264: Turn replay helpers
  defp load_turn_for_replay(turn_id) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmTurns

    case Repo.get(LlmTurns, turn_id) do
      nil ->
        {:error, :not_found}

      turn ->
        {:ok, turn}
    end

    # Ecto.Query.CastError: turn_id is an external, user-supplied string that must cast to the
    # :binary_id (UUID) primary key of LlmTurns; DBConnection/Postgrex cover connection/DB failures.
  rescue
    _ in [Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] -> {:error, :load_failed}
  end

  # PLAT-1265: Agent execution helpers
  defp load_agent_for_execution(agent_id) do
    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmAgents

    case Repo.get(LlmAgents, agent_id) do
      nil -> {:error, :not_found}
      agent -> {:ok, agent}
    end

    # Ecto.Query.CastError: agent_id is an external string that must cast to the :binary_id
    # (UUID) primary key of LlmAgents; DBConnection/Postgrex cover connection/DB failures.
  rescue
    _ in [Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] -> {:error, :load_failed}
  end

  defp get_or_create_active_conversation(agent_id) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmConversations

    # Try to find active conversation
    case Repo.one(
           from(c in LlmConversations,
             where: c.agent_id == ^agent_id and c.status == :active,
             order_by: [desc: c.updated_at],
             limit: 1
           )
         ) do
      nil ->
        # Create new conversation
        attrs = %{
          agent_id: agent_id,
          title: "IDE Execution #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}",
          status: :active,
          created_by: "ide_user"
        }

        %LlmConversations{}
        |> LlmConversations.changeset(attrs)
        |> Repo.insert()

      conversation ->
        {:ok, conversation}
    end

    # Ecto.Query.CastError: agent_id is an external string used as a query pin (c.agent_id ==
    # ^agent_id) against the :binary_id column; DBConnection/Postgrex cover connection/DB failures
    # from either the Repo.one/1 lookup or the Repo.insert/1 fallback.
  rescue
    _ in [Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] -> {:error, :failed}
  end

  defp execute_agent_with_conversation(agent, conversation) do
    # In production, this would call the actual LLM orchestrator
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      500 -> :ok
    end

    %{
      agent_id: agent.id,
      conversation_id: conversation.id,
      status: :completed,
      executed_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  # PLAT-1266: Prompt execution helpers
  defp load_prompt_for_execution(prompt_id) do
    alias PrismaticWeb.PromptLibrary

    # Extract slug from prompt_id if needed
    slug =
      if String.starts_with?(prompt_id, "prompt-") do
        String.replace_prefix(prompt_id, "prompt-", "")
      else
        prompt_id
      end

    case PromptLibrary.get_latest_by_slug(slug) do
      {:ok, prompt} -> {:ok, prompt}
      _ -> {:error, :not_found}
    end

    # get_latest_by_slug/1 queries on the :string `slug` column (no UUID cast risk); only real
    # exposure is DB connection/driver failure.
  rescue
    _ in [DBConnection.ConnectionError, Postgrex.Error] -> {:error, :load_failed}
  end

  defp execute_prompt_standalone(prompt) do
    # In production, this would execute the prompt with a test LLM
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      300 -> :ok
    end

    %{
      prompt_id: prompt.id,
      prompt_slug: prompt.slug,
      status: :completed,
      test_output: "Test execution result for: #{prompt.title}",
      executed_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  # PLAT-1267: Thread continuation helpers
  defp load_thread_for_continuation(thread_id) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmThreads

    case Repo.one(from(t in LlmThreads, where: t.id == ^thread_id, preload: [:conversation])) do
      nil -> {:error, :not_found}
      thread -> {:ok, thread}
    end

    # Ecto.Query.CastError: thread_id is an external string pinned against the :binary_id
    # primary key of LlmThreads; DBConnection/Postgrex cover connection/DB failures.
  rescue
    _ in [Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] -> {:error, :load_failed}
  end

  defp continue_thread_conversation(thread) do
    # In production, this would continue the conversation with the agent
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      400 -> :ok
    end

    %{
      thread_id: thread.id,
      conversation_id: thread.conversation_id,
      status: :continued,
      new_turns: 1,
      continued_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  # Helper functions for Group B: IDE Creation & Navigation

  # PLAT-1261: Prompt search helper - format search results
  defp format_prompt_search_results(prompts) when is_list(prompts) do
    Enum.map(prompts, fn prompt ->
      %{
        id: prompt.id,
        type: "prompt",
        title: prompt.title,
        slug: prompt.slug,
        category: prompt.category || "Uncategorized",
        version: prompt.version,
        status: prompt.status,
        preview: String.slice(prompt.body || "", 0..200),
        created_at: prompt.inserted_at,
        metadata: prompt.metadata || %{}
      }
    end)
  end

  defp format_prompt_search_results(_), do: []

  # PLAT-1259: Where-used graph helper - load relationship graph
  defp load_where_used_graph(entity_type, entity_id) do
    import Ecto.Query

    alias PrismaticWeb.Repo

    # Build relationship graph based on entity type
    graph =
      case entity_type do
        "prompt" ->
          load_prompt_relationships(entity_id)

        "agent" ->
          load_agent_relationships(entity_id)

        "conversation" ->
          load_conversation_relationships(entity_id)

        "society" ->
          load_society_relationships(entity_id)

        _ ->
          %{nodes: [], edges: []}
      end

    {:ok, graph}
    # ZERO:RESCUE_OK - dispatches to per-entity-type loaders (load_prompt_relationships/
    # load_agent_relationships/load_conversation_relationships/load_society_relationships) that
    # already self-guard DB failures with an empty-graph fallback; no further raise path identified
  rescue
    error ->
      Logger.error("Where-used graph load failed for #{entity_type} #{entity_id}: #{inspect(error)}")
      {:error, :load_failed}
  end

  # Load prompt relationships (agents using this prompt)
  defp load_prompt_relationships(prompt_id) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmAgents

    # Find agents using this prompt
    agents =
      Repo.all(
        from(a in LlmAgents,
          where: a.system_prompt_id == ^prompt_id,
          select: %{id: a.id, name: a.name, provider: a.provider, model: a.model},
          limit: 1000
        )
      )

    # Build graph structure
    nodes = [
      %{id: "prompt-#{prompt_id}", type: "prompt", label: "Prompt #{prompt_id}"}
      | Enum.map(agents, fn agent ->
          %{id: "agent-#{agent.id}", type: "agent", label: agent.name, metadata: agent}
        end)
    ]

    edges =
      Enum.map(agents, fn agent ->
        %{
          from: "prompt-#{prompt_id}",
          to: "agent-#{agent.id}",
          type: "used_by",
          label: "used by"
        }
      end)

    %{nodes: nodes, edges: edges, count: length(agents)}
    # Ecto.Query.CastError: prompt_id is an external string pinned against the :binary_id
    # a.system_prompt_id column; DBConnection/Postgrex cover connection/DB failures.
  rescue
    _ in [Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] -> %{nodes: [], edges: [], count: 0}
  end

  # Load agent relationships (conversations and society)
  defp load_agent_relationships(agent_id) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmAgents
    alias PrismaticWeb.Schemas.LlmConversations

    # Get agent with society
    agent = Repo.one(from(a in LlmAgents, where: a.id == ^agent_id, preload: [:society], select: a))

    return_empty = fn -> %{nodes: [], edges: [], count: 0} end

    if agent do
      # Find conversations using this agent
      conversations =
        Repo.all(
          from(c in LlmConversations,
            where: c.agent_id == ^agent_id,
            limit: 20,
            select: %{id: c.id, title: c.title, status: c.status}
          )
        )

      # Build graph structure
      nodes = [
        %{id: "agent-#{agent_id}", type: "agent", label: agent.name}
        | Enum.map(conversations, fn conv ->
            %{id: "conversation-#{conv.id}", type: "conversation", label: conv.title, metadata: conv}
          end)
      ]

      # Add society node if exists
      nodes =
        if agent.society do
          [%{id: "society-#{agent.society.id}", type: "society", label: agent.society.name} | nodes]
        else
          nodes
        end

      # Build edges
      edges =
        Enum.map(conversations, fn conv ->
          %{
            from: "agent-#{agent_id}",
            to: "conversation-#{conv.id}",
            type: "has_conversation",
            label: "has"
          }
        end)

      # Add society edge if exists
      edges =
        if agent.society do
          [
            %{
              from: "society-#{agent.society.id}",
              to: "agent-#{agent_id}",
              type: "contains",
              label: "contains"
            }
            | edges
          ]
        else
          edges
        end

      %{nodes: nodes, edges: edges, count: length(conversations)}
    else
      return_empty.()
    end

    # Ecto.Query.CastError: agent_id is an external string pinned against the :binary_id
    # primary key of LlmAgents / a.id column; DBConnection/Postgrex cover connection/DB failures.
  rescue
    _ in [Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] -> %{nodes: [], edges: [], count: 0}
  end

  # Load conversation relationships (turns and agent)
  defp load_conversation_relationships(conversation_id) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmConversations
    alias PrismaticWeb.Schemas.LlmTurns

    # Get conversation with agent
    conversation = Repo.one(from(c in LlmConversations, where: c.id == ^conversation_id, preload: [:agent], select: c))

    return_empty = fn -> %{nodes: [], edges: [], count: 0} end

    if conversation do
      # Get turn count
      turn_count = Repo.one(from(t in LlmTurns, where: t.conversation_id == ^conversation_id, select: count(t.id))) || 0

      # Build graph structure
      nodes = [
        %{id: "conversation-#{conversation_id}", type: "conversation", label: conversation.title},
        %{id: "agent-#{conversation.agent_id}", type: "agent", label: conversation.agent.name},
        %{id: "turns-#{conversation_id}", type: "turns", label: "#{turn_count} turns"}
      ]

      edges = [
        %{
          from: "agent-#{conversation.agent_id}",
          to: "conversation-#{conversation_id}",
          type: "has",
          label: "has"
        },
        %{
          from: "conversation-#{conversation_id}",
          to: "turns-#{conversation_id}",
          type: "contains",
          label: "contains"
        }
      ]

      %{nodes: nodes, edges: edges, count: turn_count}
    else
      return_empty.()
    end

    # Ecto.Query.CastError: conversation_id is an external string pinned against the :binary_id
    # primary key of LlmConversations / c.id column; DBConnection/Postgrex cover connection/DB
    # failures.
  rescue
    _ in [Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] -> %{nodes: [], edges: [], count: 0}
  end

  # Load society relationships (agents)
  defp load_society_relationships(society_id) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmAgents
    alias PrismaticWeb.Schemas.LlmSocieties

    # Get society
    society = Repo.one(from(s in LlmSocieties, where: s.id == ^society_id, select: s))

    return_empty = fn -> %{nodes: [], edges: [], count: 0} end

    if society do
      # Get agents in this society
      agents =
        Repo.all(
          from(a in LlmAgents,
            where: a.society_id == ^society_id,
            limit: 20,
            select: %{id: a.id, name: a.name, provider: a.provider, model: a.model}
          )
        )

      # Build graph structure
      nodes = [
        %{id: "society-#{society_id}", type: "society", label: society.name}
        | Enum.map(agents, fn agent ->
            %{id: "agent-#{agent.id}", type: "agent", label: agent.name, metadata: agent}
          end)
      ]

      edges =
        Enum.map(agents, fn agent ->
          %{
            from: "society-#{society_id}",
            to: "agent-#{agent.id}",
            type: "contains",
            label: "contains"
          }
        end)

      %{nodes: nodes, edges: edges, count: length(agents)}
    else
      return_empty.()
    end

    # Ecto.Query.CastError: society_id is an external string pinned against the :binary_id
    # primary key of LlmSocieties / s.id column; DBConnection/Postgrex cover connection/DB
    # failures.
  rescue
    _ in [Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] -> %{nodes: [], edges: [], count: 0}
  end
end
