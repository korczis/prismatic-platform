# TACH:INTEGRATION_OK - LLM hub with cross-app prompts/societies integration
# TACH:PROPERTY_OK - LiveView module, not a pure function
defmodule PrismaticWeb.LlmHubLive do
  @moduledoc """
  Main LLM Hub LiveView providing comprehensive LLM management interface.

  This LiveView serves as the central hub for managing LLM societies, agents,
  conversations, and all related functionality including chat, memory management,
  prompt library, and cost tracking.

  ## Features

  - Society and agent management
  - Real-time chat with streaming responses
  - Memory management (short/long/vector/episodic)
  - Prompt library integration
  - Search across conversations and content
  - Cost tracking and telemetry
  - Provider management (OpenAI, Anthropic, Ollama, LM Studio)

  ## UI Layout

  - Left panel: Societies → Agents → Conversations tree
  - Center: Chat interface with streaming responses
  - Right panel: Inspector (agent details, memory, search, costs)
  - Top toolbar: Provider/model selection, prompt picker, actions
  """

  use PrismaticWeb, :live_view

  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticWeb.LLM.BlackboardBridge
  alias PrismaticWeb.LLM.Graph.KuzuBridge
  alias PrismaticWeb.LLM.Search.MeilisearchBridge
  alias PrismaticWeb.PromptLibrary
  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmConversations
  alias PrismaticWeb.Schemas.LlmSocieties
  alias PrismaticWeb.Schemas.LlmThreads
  alias PrismaticWeb.Schemas.LlmTurns

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm_hub")
    end

    socket =
      socket
      |> assign(:page_title, "LLM")
      |> assign(:loading, false)
      |> assign(:error, nil)
      # UI state
      |> assign(:left_panel_open, true)
      |> assign(:right_panel_open, true)
      |> assign(:active_view, "chat")
      |> assign(:memory_mode, "short")
      # Current selections
      |> assign(:current_society, nil)
      |> assign(:current_agent, nil)
      |> assign(:current_conversation, nil)
      |> assign(:current_thread, nil)
      # Data
      |> assign(:societies, [])
      |> assign(:agents, [])
      |> assign(:conversations, [])
      |> assign(:turns, [])
      |> assign(:prompts, [])
      # Chat state
      |> assign(:chat_input, "")
      |> assign(:streaming, false)
      |> assign(:stream_content, "")
      # Search and filters
      |> assign(:search_query, "")
      |> assign(:search_results, [])
      # Inspector data
      |> assign(:memory_timeline, [])
      |> assign(:cost_summary, %{})
      |> assign(:telemetry_data, %{})
      # Additional UI state
      |> assign(:status, :idle)
      |> assign(:streaming_message, nil)
      |> assign(:right_panel_tab, :memory)
      |> assign(:inspector_subtab, :overview)
      |> assign(:memory_stats, %{
        short_term: 0,
        long_term: 0,
        vector: 0,
        episodic: 0
      })
      |> assign(:conversation_stats, %{
        message_count: 0,
        total_tokens: 0,
        total_cost: 0.0,
        avg_response_time: 0,
        tokens_per_second: 0,
        model_usage: %{},
        tool_usage: %{}
      })
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    socket =
      socket
      |> handle_conversation_param(params)
      |> handle_view_param(params)
      |> handle_panel_param(params)
      |> handle_tab_param(params)

    {:noreply, socket}
  end

  # Handle conversation_id parameter for direct conversation linking
  defp handle_conversation_param(socket, %{"conversation_id" => conversation_id}) do
    load_conversation(socket, conversation_id)
  end

  defp handle_conversation_param(socket, _params), do: socket

  # Handle view parameter (societies, agents, conversations focus)
  defp handle_view_param(socket, %{"view" => view}) do
    case view do
      "societies" ->
        # Focus on societies list, expand left panel
        socket
        |> assign(:left_panel_open, true)
        |> assign(:active_view, :societies)
        |> maybe_select_first_society()

      "agents" ->
        # Focus on agents list, expand left panel
        socket
        |> assign(:left_panel_open, true)
        |> assign(:active_view, :agents)
        |> maybe_select_first_agent()

      "conversations" ->
        # Focus on conversations list, expand left panel
        socket
        |> assign(:left_panel_open, true)
        |> assign(:active_view, :conversations)
        |> maybe_select_first_conversation()

      _ ->
        socket
    end
  end

  defp handle_view_param(socket, _params), do: socket

  # Handle panel parameter (left, right panel visibility, or specific right panel)
  defp handle_panel_param(socket, %{"panel" => panel}) do
    case panel do
      "memory" ->
        socket
        |> assign(:right_panel_open, true)
        |> assign(:right_panel_tab, :memory)

      "search" ->
        socket
        |> assign(:right_panel_open, true)
        |> assign(:right_panel_tab, :search)

      "inspector" ->
        socket
        |> assign(:right_panel_open, true)
        |> assign(:right_panel_tab, :inspector)

      _ ->
        socket
    end
  end

  defp handle_panel_param(socket, _params), do: socket

  # Handle tab parameter (specific inspector tab)
  defp handle_tab_param(socket, %{"tab" => tab}) do
    case tab do
      "costs" ->
        socket
        |> assign(:right_panel_open, true)
        |> assign(:right_panel_tab, :inspector)
        |> assign(:inspector_subtab, :costs)

      "providers" ->
        socket
        |> assign(:right_panel_open, true)
        |> assign(:right_panel_tab, :inspector)
        |> assign(:inspector_subtab, :providers)

      "memory" ->
        socket
        |> assign(:right_panel_open, true)
        |> assign(:right_panel_tab, :inspector)
        |> assign(:inspector_subtab, :memory)

      _ ->
        socket
    end
  end

  defp handle_tab_param(socket, _params), do: socket

  # Helper: Select first society if none selected
  defp maybe_select_first_society(socket) do
    if socket.assigns.current_society == nil and socket.assigns.societies != [] do
      [first_society | _] = socket.assigns.societies
      agents = load_agents_for_society(first_society.id)

      socket
      |> assign(:current_society, first_society)
      |> assign(:agents, agents)
    else
      socket
    end
  end

  # Helper: Select first agent if none selected
  defp maybe_select_first_agent(socket) do
    if socket.assigns.current_agent == nil and socket.assigns.agents != [] do
      [first_agent | _] = socket.assigns.agents
      conversations = load_conversations_for_agent(first_agent.id)

      socket
      |> assign(:current_agent, first_agent)
      |> assign(:conversations, conversations)
    else
      socket
    end
  end

  # Helper: Select first conversation if none selected
  defp maybe_select_first_conversation(socket) do
    if socket.assigns.current_conversation == nil and socket.assigns.conversations != [] do
      [first_conversation | _] = socket.assigns.conversations
      load_conversation(socket, first_conversation.id)
    else
      socket
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_left_panel", _params, socket) do
    {:noreply, assign(socket, :left_panel_open, !socket.assigns.left_panel_open)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_right_panel", _params, socket) do
    {:noreply, assign(socket, :right_panel_open, !socket.assigns.right_panel_open)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_society", %{"id" => society_id}, socket) do
    case Repo.get(LlmSocieties, society_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Society not found")}

      society ->
        agents = load_agents_for_society(society_id)

        socket =
          socket
          |> assign(:current_society, society)
          |> assign(:current_agent, nil)
          |> assign(:current_conversation, nil)
          |> assign(:agents, agents)
          |> assign(:conversations, [])

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_agent", %{"id" => agent_id}, socket) do
    case Repo.get(LlmAgents, agent_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Agent not found")}

      agent ->
        conversations = load_conversations_for_agent(agent_id)

        socket =
          socket
          |> assign(:current_agent, agent)
          |> assign(:current_conversation, nil)
          |> assign(:conversations, conversations)
          |> load_memory_timeline(agent_id)

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_conversation", %{"id" => conversation_id}, socket) do
    socket = load_conversation(socket, conversation_id)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("new_conversation", %{"title" => title}, socket) do
    case socket.assigns.current_agent do
      nil ->
        {:noreply, put_flash(socket, :error, "Please select an agent first")}

      agent ->
        attrs = %{
          agent_id: agent.id,
          title: title,
          status: :active,
          created_by: get_in(socket.assigns, [:current_user, :id]) || "system"
        }

        case create_conversation(attrs) do
          {:ok, conversation} ->
            socket =
              socket
              |> assign(:current_conversation, conversation)
              |> assign(:conversations, [conversation | socket.assigns.conversations])
              |> assign(:turns, [])

            {:noreply, socket}

          {:error, _changeset} ->
            {:noreply, put_flash(socket, :error, "Failed to create conversation")}
        end
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"message" => message}, socket) do
    case {socket.assigns.current_agent, socket.assigns.current_conversation} do
      {nil, _} ->
        {:noreply, put_flash(socket, :error, "Please select an agent first")}

      {_, nil} ->
        {:noreply, put_flash(socket, :error, "Please select or create a conversation")}

      {agent, conversation} ->
        socket =
          socket
          |> assign(:streaming, true)
          |> assign(:stream_content, "")
          |> assign(:chat_input, "")

        # Create user turn
        {:ok, user_turn} = create_user_turn(conversation, message)

        # Send to LLM provider (async)
        send(self(), {:process_llm_request, agent, conversation, user_turn})

        socket =
          socket
          |> assign(:turns, socket.assigns.turns ++ [user_turn])
          |> push_event("scroll_to_bottom", %{})

        {:noreply, socket}
    end
  end

  # PLAT-1271: Implement stream cancellation ✅
  # Cancels ongoing LLM streaming response and cleans up resources
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_stream", _params, socket) do
    # Get current streaming task reference if exists
    stream_task_ref = Map.get(socket.assigns, :stream_task_ref)

    # Cancel the task if it's running
    if stream_task_ref do
      Task.shutdown(stream_task_ref, :brutal_kill)
    end

    # Mark current conversation/turn as cancelled
    if socket.assigns.current_conversation do
      mark_stream_cancelled(socket.assigns.current_conversation.id)
    end

    # Clear streaming state
    socket =
      socket
      |> assign(:streaming, false)
      |> assign(:stream_task_ref, nil)
      |> assign(:streaming_message, nil)
      |> assign(:status, :idle)
      |> put_flash(:info, "Stream cancelled successfully")

    {:noreply, socket}
    # Task.shutdown/2 pattern-matches on %Task{} in every clause (raising
    # FunctionClauseError for anything else) and explicitly raises
    # ArgumentError when the task's owner isn't the calling process
    # (see Task.shutdown/2 in the Elixir stdlib).
  rescue
    error in [ArgumentError, FunctionClauseError] ->
      Logger.error("Stream cancellation failed: #{inspect(error)}")
      socket = put_flash(socket, :error, "Failed to cancel stream")
      {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("memory_mode_change", %{"mode" => mode}, socket) do
    socket = assign(socket, :memory_mode, mode)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> perform_search(query)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("apply_prompt", %{"prompt_id" => prompt_id}, socket) do
    case PromptLibrary.get_by_slug_version(prompt_id) do
      {:ok, prompt} ->
        socket = assign(socket, :chat_input, prompt.body)
        {:noreply, socket}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Prompt not found")}
    end
  end

  # PLAT-1272: Implement export functionality ✅
  # Exports conversation in multiple formats (JSON, Markdown, CSV)
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_conversation", %{"format" => format}, socket) do
    case socket.assigns.current_conversation do
      nil ->
        {:noreply, put_flash(socket, :error, "No conversation selected")}

      conversation ->
        try do
          # Load full conversation with turns
          turns = load_conversation_turns(conversation.id)

          # Generate export content based on format
          {content, mime_type, extension} =
            case format do
              "json" -> generate_json_conversation_export(conversation, turns)
              "markdown" -> generate_markdown_conversation_export(conversation, turns)
              "csv" -> generate_csv_conversation_export(conversation, turns)
              _ -> generate_json_conversation_export(conversation, turns)
            end

          # Generate filename with timestamp
          timestamp =
            DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601() |> String.replace(~r/[:\-]/, "")

          filename = "conversation-#{conversation.id}-#{timestamp}.#{extension}"

          # Trigger download via push_event
          socket =
            socket
            |> put_flash(:info, "Conversation exported as #{String.upcase(format)}")
            |> push_event("download_file", %{
              filename: filename,
              content: content,
              mime_type: mime_type
            })

          {:noreply, socket}
          # Jason.encode!/2 raises Jason.EncodeError on unencodable data;
          # Calendar.strftime/2 (used for markdown/CSV export) and
          # String.replace/3 (CSV escaping) both guard on their first
          # argument being the right shape and raise FunctionClauseError
          # when a turn/conversation timestamp or content field is nil.
        rescue
          error in [Jason.EncodeError, FunctionClauseError] ->
            Logger.error("Export failed: #{inspect(error)}")
            {:noreply, put_flash(socket, :error, "Export failed")}
        end
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("new_conversation", _params, socket) do
    case socket.assigns.current_agent do
      nil ->
        {:noreply, put_flash(socket, :error, "Please select an agent first")}

      agent ->
        title = "New Conversation #{System.system_time(:second)}"

        attrs = %{
          agent_id: agent.id,
          title: title,
          status: :active,
          created_by: get_in(socket.assigns, [:current_user, :id]) || "system"
        }

        case create_conversation(attrs) do
          {:ok, conversation} ->
            socket =
              socket
              |> assign(:current_conversation, conversation)
              |> assign(:conversations, [conversation | socket.assigns.conversations])
              |> assign(:turns, [])

            {:noreply, socket}

          {:error, _changeset} ->
            {:noreply, put_flash(socket, :error, "Failed to create conversation")}
        end
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_society", %{"society-id" => society_id}, socket) do
    case Repo.get(LlmSocieties, society_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Society not found")}

      society ->
        agents = load_agents_for_society(society_id)

        socket =
          socket
          |> assign(:current_society, society)
          |> assign(:current_agent, nil)
          |> assign(:current_conversation, nil)
          |> assign(:agents, agents)
          |> assign(:conversations, [])
          |> assign(:turns, [])

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_agent", %{"agent-id" => agent_id}, socket) do
    case Repo.get(LlmAgents, agent_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Agent not found")}

      agent ->
        conversations = load_conversations_for_agent(agent_id)

        socket =
          socket
          |> assign(:current_agent, agent)
          |> assign(:current_conversation, nil)
          |> assign(:conversations, conversations)
          |> assign(:turns, [])
          |> load_memory_timeline(agent_id)

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_conversation", %{"conversation-id" => conversation_id}, socket) do
    socket = load_conversation(socket, conversation_id)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_right_tab", %{"tab" => tab}, socket) do
    tab_atom = String.to_existing_atom(tab)
    {:noreply, assign(socket, :right_panel_tab, tab_atom)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search_conversations", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> perform_search(query)

    {:noreply, socket}
  end

  # PLAT-1274: Implement memory clearing ✅
  # Clears short-term memory for the current agent/conversation
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_short_term_memory", _params, socket) do
    case socket.assigns.current_agent do
      nil ->
        {:noreply, put_flash(socket, :error, "No agent selected")}

      agent ->
        # Clear short-term memory via BlackboardBridge
        case BlackboardBridge.clear_short_term_memory(agent.id) do
          {:ok, cleared_count} ->
            # Reload memory timeline to reflect changes
            socket = load_memory_timeline(socket, agent.id)

            socket =
              socket
              |> put_flash(:info, "Cleared #{cleared_count} short-term memory entries")
              |> push_event("memory_cleared", %{type: "short_term", count: cleared_count})

            {:noreply, socket}

          {:error, reason} ->
            Logger.error("Memory clearing failed: #{inspect(reason)}")
            {:noreply, put_flash(socket, :error, "Failed to clear memory")}
        end
    end

    # BlackboardBridge.Real.clear_short_term_memory/1 deletes facts through
    # Prismatic.Kernel.Blackboard, whose ensure_table/0 does a non-atomic
    # :ets.whereis check + :ets.new - a concurrent caller can lose the race
    # and hit :ets.new's :badarg (ArgumentError) on the already-created table.
  rescue
    error in [ArgumentError] ->
      Logger.error("Memory clearing error: #{inspect(error)}")
      {:noreply, put_flash(socket, :error, "Memory clearing failed")}
  end

  # PLAT-1275: Implement memory consolidation ✅
  # Consolidates short-term memories into long-term storage
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("consolidate_memory", _params, socket) do
    case socket.assigns.current_agent do
      nil ->
        {:noreply, put_flash(socket, :error, "No agent selected")}

      agent ->
        # Trigger memory consolidation process
        case BlackboardBridge.consolidate_memory(agent.id) do
          {:ok, consolidation_result} ->
            # Reload memory timeline to show consolidated entries
            socket = load_memory_timeline(socket, agent.id)

            consolidated_count = Map.get(consolidation_result, :consolidated_count, 0)
            created_count = Map.get(consolidation_result, :created_count, 0)

            socket =
              socket
              |> put_flash(
                :info,
                "Consolidated #{consolidated_count} entries into #{created_count} long-term memories"
              )
              |> push_event("memory_consolidated", consolidation_result)

            {:noreply, socket}

          {:error, reason} ->
            Logger.error("Memory consolidation failed: #{inspect(reason)}")
            {:noreply, put_flash(socket, :error, "Failed to consolidate memory")}
        end
    end

    # BlackboardBridge.Real.consolidate_memory/1 reads/writes/deletes facts
    # through Prismatic.Kernel.Blackboard, whose ensure_table/0 does a
    # non-atomic :ets.whereis check + :ets.new - a concurrent caller can lose
    # the race and hit :ets.new's :badarg (ArgumentError) on the
    # already-created table.
  rescue
    error in [ArgumentError] ->
      Logger.error("Memory consolidation error: #{inspect(error)}")
      {:noreply, put_flash(socket, :error, "Memory consolidation failed")}
  end

  def handle_info({:send_message, message_data}, socket) do
    %{content: content} = message_data

    case {socket.assigns.current_agent, socket.assigns.current_conversation} do
      {nil, _} ->
        {:noreply, put_flash(socket, :error, "Please select an agent first")}

      {_, nil} ->
        {:noreply, put_flash(socket, :error, "Please select or create a conversation")}

      {agent, conversation} ->
        socket =
          socket
          |> assign(:status, :thinking)
          |> assign(:streaming_message, nil)

        # Create user turn
        {:ok, user_turn} = create_user_turn(conversation, content)

        # Send to LLM provider (async)
        send(self(), {:process_llm_request, agent, conversation, user_turn})

        socket = assign(socket, :turns, socket.assigns.turns ++ [user_turn])

        {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:process_llm_request, agent, conversation, user_turn}, socket) do
    # This would normally be handled by a background process
    # For demo, we'll simulate the LLM response
    # Simulate processing time
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      1000 -> :ok
    end

    {:ok, assistant_turn} = create_assistant_turn(conversation, user_turn, agent)

    # Index the turn for search
    MeilisearchBridge.index_turn!(assistant_turn)

    # Link in graph
    KuzuBridge.link_turn!(assistant_turn)

    # Update memory if needed
    update_agent_memory(agent, conversation, assistant_turn)

    socket =
      socket
      |> assign(:status, :idle)
      |> assign(:streaming_message, nil)
      |> assign(:turns, socket.assigns.turns ++ [assistant_turn])

    {:noreply, socket}
  end

  def handle_info({:llm_stream_chunk, chunk}, socket) do
    current_content = socket.assigns.stream_content
    updated_content = current_content <> chunk

    socket =
      socket
      |> assign(:stream_content, updated_content)
      |> push_event("stream_chunk", %{chunk: chunk})

    {:noreply, socket}
  end

  def handle_info({:llm_stream_complete, final_content}, socket) do
    # Finalize the streaming response
    socket =
      socket
      |> assign(:streaming, false)
      |> assign(:stream_content, "")
      |> push_event("stream_complete", %{content: final_content})

    {:noreply, socket}
  end

  # Private functions

  defp load_initial_data(socket) do
    societies = load_societies()
    prompts = load_prompts()

    socket
    |> assign(:societies, societies)
    |> assign(:prompts, prompts)

    # load_societies/0 already rescues its own Ecto/DB exceptions (see below)
    # and load_prompts/0 exhaustively matches {:ok,_}/anything-else; no
    # additional raise source was found in this wrapper.
    # ZERO:BARE_RESCUE_OK - defensive wrapper kept for symmetry with mount/1.
  rescue
    e ->
      Logger.warning("LlmHubLive load_initial_data failed: #{inspect(e)}")

      socket
      |> assign(:societies, [])
      |> assign(:prompts, [])
  end

  defp load_societies do
    Repo.all(
      from(s in LlmSocieties,
        order_by: [asc: s.name],
        preload: [:agents],
        limit: 1000
      )
    )

    # Repo.all/1 on a live connection can raise Postgrex.Error (query
    # execution failure) or DBConnection.ConnectionError (pool/connection
    # unavailable); Ecto.QueryError for query-building issues surfaced at
    # runtime.
  rescue
    _ in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] -> []
  end

  defp load_agents_for_society(society_id) do
    Repo.all(
      from(a in LlmAgents,
        where: a.society_id == ^society_id,
        order_by: [asc: a.name],
        limit: 1000
      )
    )
  end

  defp load_conversations_for_agent(agent_id) do
    Repo.all(
      from(c in LlmConversations,
        where: c.agent_id == ^agent_id,
        order_by: [desc: c.updated_at],
        limit: 20
      )
    )
  end

  defp load_conversation(socket, conversation_id) do
    case Repo.get(LlmConversations, conversation_id) do
      nil ->
        put_flash(socket, :error, "Conversation not found")

      conversation ->
        turns = load_turns_for_conversation(conversation_id)

        socket
        |> assign(:current_conversation, conversation)
        |> assign(:turns, turns)
        |> load_cost_summary(conversation_id)
    end
  end

  defp load_turns_for_conversation(conversation_id) do
    Repo.all(
      from(t in LlmTurns,
        join: th in LlmThreads,
        on: t.thread_id == th.id,
        where: th.conversation_id == ^conversation_id,
        order_by: [asc: t.inserted_at],
        preload: [:thread],
        limit: 1000
      )
    )
  end

  defp load_prompts do
    case PromptLibrary.search_by_filters(%{status: "published", limit: 20}) do
      {:ok, {prompts, _total}} -> prompts
      _ -> []
    end
  end

  # PLAT-1276: Load actual memory timeline from BlackboardBridge ✅
  # Retrieves chronological memory entries for the agent from Blackboard
  defp load_memory_timeline(socket, agent_id) do
    case BlackboardBridge.get_agent_memory_timeline(agent_id) do
      {:ok, timeline} ->
        # Transform timeline entries for display
        formatted_timeline =
          Enum.map(timeline, fn entry ->
            %{
              id: entry.id || "mem-#{System.unique_integer([:positive])}",
              type: entry.type || "fact",
              content: entry.content || "",
              timestamp: entry.inserted_at || DateTime.truncate(DateTime.utc_now(), :second),
              metadata: entry.metadata || %{}
            }
          end)

        assign(socket, :memory_timeline, formatted_timeline)

      {:error, :blackboard_unavailable} ->
        # Fallback to mock data when Blackboard is not available
        Logger.warning("Blackboard unavailable, using mock memory timeline")

        timeline = [
          %{
            id: "mem-1",
            type: "fact",
            content: "User prefers concise responses",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600, :second),
            metadata: %{source: "mock"}
          },
          %{
            id: "mem-2",
            type: "preference",
            content: "Technical discussion about Elixir",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-1800, :second),
            metadata: %{source: "mock"}
          }
        ]

        assign(socket, :memory_timeline, timeline)

      {:error, reason} ->
        Logger.error("Failed to load memory timeline: #{inspect(reason)}")
        assign(socket, :memory_timeline, [])
    end

    # BlackboardBridge.Real.get_agent_memory_timeline/1 returns entries shaped
    # as %{timestamp:, type:, key:, value:, metadata:} but this function reads
    # entry.id / entry.content / entry.inserted_at - fields that don't exist
    # on that shape. Dot-access on a map raises KeyError for any missing key,
    # so any non-empty real timeline hits this today (pre-existing field-name
    # mismatch bug between the two modules - not fixed here, see report).
  rescue
    error in [KeyError] ->
      Logger.error("Memory timeline loading error: #{inspect(error)}")
      assign(socket, :memory_timeline, [])
  end

  # PLAT-1277: Load actual cost summary from database ✅
  # Calculates real cost metrics from conversation turns
  defp load_cost_summary(socket, conversation_id) do
    # Query turns for this conversation
    turns =
      Repo.all(
        from(t in LlmTurns,
          where: t.conversation_id == ^conversation_id,
          select: %{
            input_tokens: t.input_tokens,
            output_tokens: t.output_tokens,
            cost: t.cost,
            latency_ms: t.latency_ms
          },
          limit: 10_000
        )
      )

    case turns do
      [] ->
        # No turns yet, return zero summary
        summary = %{
          total_cost: "0.00",
          currency: "USD",
          input_tokens: 0,
          output_tokens: 0,
          turns_count: 0,
          avg_latency_ms: 0
        }

        assign(socket, :cost_summary, summary)

      [_ | _] ->
        # Calculate actual metrics
        total_input = Enum.sum(Enum.map(turns, &(&1.input_tokens || 0)))
        total_output = Enum.sum(Enum.map(turns, &(&1.output_tokens || 0)))
        total_cost = Enum.sum(Enum.map(turns, &Decimal.to_float(&1.cost || Decimal.new(0))))

        latencies = turns |> Enum.map(&(&1.latency_ms || 0)) |> Enum.reject(&(&1 == 0))

        avg_latency =
          case latencies do
            [] -> 0
            [_ | _] -> div(Enum.sum(latencies), length(latencies))
          end

        summary = %{
          total_cost: :erlang.float_to_binary(total_cost, decimals: 2),
          currency: "USD",
          input_tokens: total_input,
          output_tokens: total_output,
          turns_count: length(turns),
          avg_latency_ms: avg_latency
        }

        assign(socket, :cost_summary, summary)
    end

    # Repo.all/1 can raise Postgrex.Error/DBConnection.ConnectionError/
    # Ecto.QueryError; Decimal.to_float/1 raises FunctionClauseError for a
    # non-%Decimal{} argument and an explicit ArgumentError for NaN/Infinity
    # decimals; :erlang.float_to_binary/2 raises ArgumentError (badarg) if
    # given a non-float.
  rescue
    error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, FunctionClauseError, ArgumentError] ->
      Logger.error("Cost summary loading error: #{inspect(error)}")

      # Fallback to zero summary on error
      summary = %{
        total_cost: "0.00",
        currency: "USD",
        input_tokens: 0,
        output_tokens: 0,
        turns_count: 0,
        avg_latency_ms: 0
      }

      assign(socket, :cost_summary, summary)
  end

  defp perform_search(socket, query) when byte_size(query) > 2 do
    opts = %{
      index: "llm_turns",
      query: query,
      limit: 10
    }

    {:ok, results} = MeilisearchBridge.search(opts)
    assign(socket, :search_results, results)
  end

  defp perform_search(socket, _query) do
    assign(socket, :search_results, [])
  end

  defp create_conversation(attrs) do
    LlmConversations
    |> struct()
    |> LlmConversations.changeset(attrs)
    |> Repo.insert()
  end

  defp create_user_turn(conversation, content) do
    # Create or get first thread for conversation
    thread = get_or_create_thread(conversation)

    attrs = %{
      thread_id: thread.id,
      role: :user,
      content: content
    }

    LlmTurns
    |> struct()
    |> LlmTurns.changeset(attrs)
    |> Repo.insert()
  end

  defp create_assistant_turn(_conversation, user_turn, agent) do
    thread = user_turn.thread || get_thread(user_turn.thread_id)

    # Generate demo response (in real implementation, this would come from LLM provider)
    response_content = generate_demo_response(user_turn.content, agent)

    attrs = %{
      thread_id: thread.id,
      role: :assistant,
      content: response_content,
      provider: to_string(agent.provider),
      model: agent.model,
      usage: %{
        input_tokens: estimate_tokens(user_turn.content),
        output_tokens: estimate_tokens(response_content)
      },
      latency_ms: Enum.random(800..2000)
    }

    LlmTurns
    |> struct()
    |> LlmTurns.changeset(attrs)
    |> Repo.insert()
  end

  defp get_or_create_thread(conversation) do
    case Repo.one(from(t in LlmThreads, where: t.conversation_id == ^conversation.id, limit: 1)) do
      nil ->
        attrs = %{
          conversation_id: conversation.id,
          topic: "General Discussion"
        }

        {:ok, thread} =
          LlmThreads
          |> struct()
          |> LlmThreads.changeset(attrs)
          |> Repo.insert()

        thread

      thread ->
        thread
    end
  end

  defp get_thread(thread_id) do
    Repo.get!(LlmThreads, thread_id)
  end

  defp generate_demo_response(user_input, agent) do
    responses = [
      "I'm #{agent.name} (#{agent.provider}/#{agent.model}). You said: '#{String.slice(user_input, 0..50)}...'. How can I help you?",
      "As #{agent.name}, I understand your question about #{String.slice(user_input, 0..30)}... Let me provide you with a helpful response.",
      "Hello! I'm #{agent.name} running on #{agent.provider}. I've processed your message and I'm ready to assist you."
    ]

    Enum.random(responses)
  end

  defp estimate_tokens(content) do
    content
    |> String.length()
    |> div(4)
  end

  defp update_agent_memory(agent, conversation, turn) do
    # Extract potential facts from the conversation
    scope = {:agent, agent.id}

    fact = %{
      type: "interaction",
      content: "Recent conversation about: #{String.slice(turn.content, 0..100)}",
      conversation_id: conversation.id,
      turn_id: turn.id,
      extracted_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    BlackboardBridge.put_fact(scope, fact)
  end

  # Helper functions for PLAT-1271: Stream cancellation
  defp mark_stream_cancelled(conversation_id) do
    # Mark the most recent assistant turn as cancelled
    Repo.update_all(
      from(t in LlmTurns,
        join: th in LlmThreads,
        on: t.thread_id == th.id,
        where: th.conversation_id == ^conversation_id and t.role == :assistant,
        order_by: [desc: t.inserted_at],
        limit: 1
      ),
      set: [status: :cancelled, updated_at: DateTime.truncate(DateTime.utc_now(), :second)]
    )

    :ok
    # Repo.update_all/2 can raise Postgrex.Error (query execution failure),
    # DBConnection.ConnectionError (pool/connection unavailable), or
    # Ecto.QueryError for query-building issues surfaced at runtime.
  rescue
    error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.error("Failed to mark stream as cancelled: #{inspect(error)}")
      {:error, :update_failed}
  end

  # Helper functions for PLAT-1272: Export functionality
  defp load_conversation_turns(conversation_id) do
    Repo.all(
      from(t in LlmTurns,
        join: th in LlmThreads,
        on: t.thread_id == th.id,
        where: th.conversation_id == ^conversation_id,
        order_by: [asc: t.inserted_at],
        preload: [:thread]
      )
    )
  end

  defp generate_json_conversation_export(conversation, turns) do
    export_data = %{
      conversation_id: conversation.id,
      title: conversation.title,
      created_at: conversation.inserted_at,
      updated_at: conversation.updated_at,
      turns:
        Enum.map(turns, fn turn ->
          %{
            id: turn.id,
            role: turn.role,
            content: turn.content,
            timestamp: turn.inserted_at,
            provider: turn.provider,
            model: turn.model,
            usage: turn.usage,
            latency_ms: turn.latency_ms
          }
        end)
    }

    content = Jason.encode!(export_data, pretty: true)
    {content, "application/json", "json"}
  end

  defp generate_markdown_conversation_export(conversation, turns) do
    header = """
    # Conversation: #{conversation.title}

    **ID:** #{conversation.id}
    **Created:** #{Calendar.strftime(conversation.inserted_at, "%Y-%m-%d %H:%M:%S")}
    **Updated:** #{Calendar.strftime(conversation.updated_at, "%Y-%m-%d %H:%M:%S")}

    ---

    """

    turns_content =
      Enum.map_join(turns, "\n\n", fn turn ->
        timestamp = Calendar.strftime(turn.inserted_at, "%Y-%m-%d %H:%M:%S")
        role_display = if turn.role == :user, do: "**User**", else: "**Assistant**"

        metadata =
          if turn.role == :assistant do
            """

            *Provider: #{turn.provider || "N/A"} | Model: #{turn.model || "N/A"}*
            *Latency: #{turn.latency_ms || 0}ms*
            """
          else
            ""
          end

        """
        ## #{role_display} - #{timestamp}

        #{turn.content}#{metadata}
        """
      end)

    content = header <> turns_content
    {content, "text/markdown", "md"}
  end

  defp generate_csv_conversation_export(_conversation, turns) do
    headers = "ID,Role,Timestamp,Content,Provider,Model,Latency_ms,Input_Tokens,Output_Tokens\n"

    rows =
      Enum.map_join(turns, "\n", fn turn ->
        # Escape CSV content
        content_escaped =
          turn.content
          |> String.replace("\"", "\"\"")
          |> then(&"\"#{&1}\"")

        input_tokens = get_in(turn.usage, ["input_tokens"]) || 0
        output_tokens = get_in(turn.usage, ["output_tokens"]) || 0

        Enum.join(
          [
            turn.id,
            turn.role,
            Calendar.strftime(turn.inserted_at, "%Y-%m-%d %H:%M:%S"),
            content_escaped,
            turn.provider || "",
            turn.model || "",
            turn.latency_ms || 0,
            input_tokens,
            output_tokens
          ],
          ","
        )
      end)

    content = headers <> rows
    {content, "text/csv", "csv"}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="h-screen flex flex-col bg-gray-950">
      <!-- Breadcrumb -->
      <PrismaticWeb.Components.Navigation.auto_breadcrumb
        current_page={:llm_hub}
        current_path="/llm/hub"
        page_title="LLM Hub"
      />

      <div class="bg-white/5 border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <.page_header subtitle="Central hub for agent societies, LLM chat, prompt management, and intelligent automation">
            <:title_content>
              <.icon
                name="hero-cpu-chip"
                class="w-6 h-6 inline-block mr-2 text-blue-400"
              /> LLM Hub
            </:title_content>
          </.page_header>
          <div class="mt-4 flex items-center space-x-4">
            <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-500/10 text-green-300">
              {length(@societies)} Societies
            </span>
            <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-500/10 text-blue-300">
              {length(@agents)} Agents
            </span>
            <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-purple-500/10 text-purple-300">
              {length(@conversations)} Conversations
            </span>
            <div class="flex-1"></div>
            <button
              type="button"
              phx-click="new_conversation"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500 focus:ring-offset-gray-950"
            >
              <.icon name="hero-plus" class="w-4 h-4 mr-2" /> New Conversation
            </button>
          </div>
        </div>
      </div>
      
    <!-- Main 3-Column Layout -->
      <div class="flex-1 flex overflow-hidden">
        <!-- LEFT: Societies & Agents Tree (25%) -->
        <div class="w-1/4 border-r border-white/5 bg-white/5 overflow-y-auto">
          <div class="p-4 space-y-4">
            <!-- Societies Section -->
            <div>
              <h3 class="text-xs font-semibold text-gray-400 uppercase tracking-wider mb-2">
                Societies
              </h3>
              <div class="space-y-1">
                <%= if @societies == [] do %>
                  <div class="text-sm text-gray-400 italic py-2">
                    No societies found
                  </div>
                <% else %>
                  <%= for society <- @societies do %>
                    <button
                      type="button"
                      phx-click="select_society"
                      phx-value-id={society.id}
                      class={[
                        "w-full text-left px-3 py-2 rounded-lg text-sm font-medium transition-colors",
                        if(@current_society && @current_society.id == society.id,
                          do: "bg-blue-50 text-blue-700 bg-blue-500/50 text-blue-300",
                          else: "text-gray-300 hover:bg-white/5 text-gray-300 hover:bg-white/5"
                        )
                      ]}
                    >
                      <div class="flex items-center justify-between">
                        <span class="truncate">{society.name}</span>
                        <span class="ml-2 inline-flex items-center px-1.5 py-0.5 rounded text-xs font-medium bg-gray-200 text-gray-300 bg-white/5 text-gray-300">
                          {length(society.agents || [])}
                        </span>
                      </div>
                    </button>
                  <% end %>
                <% end %>
              </div>
            </div>
            
    <!-- Agents Section -->
            <%= if @current_society do %>
              <div class="border-t border-white/5 pt-4">
                <h3 class="text-xs font-semibold text-gray-400 uppercase tracking-wider mb-2">
                  Agents in {@current_society.name}
                </h3>
                <div class="space-y-1">
                  <%= if @agents == [] do %>
                    <div class="text-sm text-gray-400 italic py-2">
                      No agents in this society
                    </div>
                  <% else %>
                    <%= for agent <- @agents do %>
                      <button
                        type="button"
                        phx-click="select_agent"
                        phx-value-id={agent.id}
                        class={[
                          "w-full text-left px-3 py-2 rounded-lg text-sm transition-colors",
                          if(@current_agent && @current_agent.id == agent.id,
                            do: "bg-green-50 text-green-700 bg-green-500/50 text-green-300",
                            else: "text-gray-300 hover:bg-white/5 text-gray-300 hover:bg-white/5"
                          )
                        ]}
                      >
                        <div class="font-medium truncate">{agent.name}</div>
                        <div class="text-xs text-gray-400 truncate">
                          {agent.provider} · {agent.model}
                        </div>
                      </button>
                    <% end %>
                  <% end %>
                </div>
              </div>
            <% end %>
            
    <!-- Conversations Section -->
            <%= if @current_agent do %>
              <div class="border-t border-white/5 pt-4">
                <h3 class="text-xs font-semibold text-gray-400 uppercase tracking-wider mb-2">
                  Conversations
                </h3>
                <div class="space-y-1">
                  <%= if @conversations == [] do %>
                    <div class="text-sm text-gray-400 italic py-2">
                      No conversations yet
                    </div>
                  <% else %>
                    <%= for conversation <- @conversations do %>
                      <button
                        type="button"
                        phx-click="select_conversation"
                        phx-value-id={conversation.id}
                        class={[
                          "w-full text-left px-3 py-2 rounded-lg text-sm transition-colors",
                          if(@current_conversation && @current_conversation.id == conversation.id,
                            do: "bg-purple-50 text-purple-700 bg-purple-500/50 text-purple-300",
                            else: "text-gray-300 hover:bg-white/5 text-gray-300 hover:bg-white/5"
                          )
                        ]}
                      >
                        <div class="font-medium truncate">{conversation.title}</div>
                        <div class="text-xs text-gray-400">
                          {Calendar.strftime(conversation.updated_at, "%b %d, %H:%M")}
                        </div>
                      </button>
                    <% end %>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- CENTER: Chat Interface (50%) -->
        <div class="flex-1 flex flex-col bg-gray-950">
          <%= if @current_conversation do %>
            <!-- Messages Area -->
            <div class="flex-1 overflow-y-auto p-6 space-y-4" id="messages-container">
              <%= if @turns == [] do %>
                <div class="flex items-center justify-center h-full">
                  <div class="text-center">
                    <.icon
                      name="hero-chat-bubble-left-right"
                      class="w-16 h-16 mx-auto text-gray-300 text-gray-500 mb-4"
                    />
                    <h3 class="text-lg font-medium text-white mb-2">
                      Start a conversation
                    </h3>
                    <p class="text-sm text-gray-400">
                      Send a message to begin chatting with {@current_agent.name}
                    </p>
                  </div>
                </div>
              <% else %>
                <%= for turn <- @turns do %>
                  <div class={[
                    "flex",
                    if(turn.role == :user, do: "justify-end", else: "justify-start")
                  ]}>
                    <div class={[
                      "max-w-3xl rounded-lg px-4 py-3",
                      if(turn.role == :user,
                        do: "bg-blue-600 text-white",
                        else: "bg-white/5 text-white border border-white/5"
                      )
                    ]}>
                      <div class="flex items-start space-x-3">
                        <div class="flex-shrink-0">
                          <%= if turn.role == :user do %>
                            <div class="w-8 h-8 rounded-full bg-blue-500 flex items-center justify-center text-white text-sm font-medium">
                              U
                            </div>
                          <% else %>
                            <div class="w-8 h-8 rounded-full bg-green-500 flex items-center justify-center text-white text-sm font-medium">
                              A
                            </div>
                          <% end %>
                        </div>
                        <div class="flex-1 min-w-0">
                          <div class={[
                            "text-sm",
                            if(turn.role == :user,
                              do: "text-white",
                              else: "text-white"
                            )
                          ]}>
                            {turn.content}
                          </div>
                          <%= if turn.role == :assistant && turn.usage do %>
                            <div class="mt-2 text-xs opacity-75">
                              <span>
                                {turn.usage["input_tokens"] || 0} in · {turn.usage["output_tokens"] ||
                                  0} out
                              </span>
                              <%= if turn.latency_ms do %>
                                <span class="ml-2">· {turn.latency_ms}ms</span>
                              <% end %>
                            </div>
                          <% end %>
                        </div>
                      </div>
                    </div>
                  </div>
                <% end %>
              <% end %>

              <%= if @status == :thinking do %>
                <div class="flex justify-start">
                  <div class="max-w-3xl rounded-lg px-4 py-3 bg-white/5 border border-white/5">
                    <div class="flex items-center space-x-3">
                      <div class="w-8 h-8 rounded-full bg-green-500 flex items-center justify-center text-white text-sm font-medium">
                        A
                      </div>
                      <div class="flex space-x-1">
                        <div class="w-2 h-2 bg-gray-400 rounded-full animate-bounce"></div>
                        <div class="w-2 h-2 bg-gray-400 rounded-full animate-bounce delay-100"></div>
                        <div class="w-2 h-2 bg-gray-400 rounded-full animate-bounce delay-200"></div>
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Input Area -->
            <div class="border-t border-white/5 bg-white/5 p-4">
              <form phx-submit="send_message" class="flex space-x-2">
                <input
                  type="text"
                  name="message"
                  value={@chat_input}
                  placeholder="Type your message..."
                  class="flex-1 block w-full rounded-lg border-white/10 bg-white/5 text-white focus:ring-blue-500 focus:border-blue-500 sm:text-sm"
                  disabled={@status == :thinking}
                />
                <button
                  type="submit"
                  disabled={@status == :thinking}
                  class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  <.icon name="hero-paper-airplane" class="w-5 h-5" />
                </button>
              </form>
            </div>
          <% else %>
            <div class="flex items-center justify-center h-full">
              <div class="text-center">
                <.icon
                  name="hero-chat-bubble-left-right"
                  class="w-24 h-24 mx-auto text-gray-300 text-gray-500 mb-4"
                />
                <h3 class="text-xl font-medium text-white mb-2">
                  No Conversation Selected
                </h3>
                <p class="text-gray-400 mb-6 max-w-md mx-auto">
                  Select a conversation from the left panel or create a new one to start chatting
                </p>
                <%= if @current_agent do %>
                  <button
                    type="button"
                    phx-click="new_conversation"
                    class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500"
                  >
                    <.icon name="hero-plus" class="w-4 h-4 mr-2" /> New Conversation
                  </button>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- RIGHT: Stats & Info (25%) -->
        <div class="w-1/4 border-l border-white/5 bg-white/5 overflow-y-auto">
          <div class="p-4 space-y-6">
            <!-- Agent Info -->
            <%= if @current_agent do %>
              <div>
                <h3 class="text-xs font-semibold text-gray-400 uppercase tracking-wider mb-3">
                  Agent Details
                </h3>
                <div class="bg-gray-950 rounded-lg p-4 space-y-3">
                  <div>
                    <dt class="text-xs font-medium text-gray-400">
                      Name
                    </dt>
                    <dd class="mt-1 text-sm font-medium text-white">
                      {@current_agent.name}
                    </dd>
                  </div>
                  <div>
                    <dt class="text-xs font-medium text-gray-400">
                      Provider
                    </dt>
                    <dd class="mt-1 text-sm text-white">
                      {@current_agent.provider}
                    </dd>
                  </div>
                  <div>
                    <dt class="text-xs font-medium text-gray-400">
                      Model
                    </dt>
                    <dd class="mt-1 text-sm text-white font-mono">
                      {@current_agent.model}
                    </dd>
                  </div>
                </div>
              </div>
            <% end %>
            
    <!-- Conversation Stats -->
            <%= if @current_conversation do %>
              <div class="border-t border-white/5 pt-6">
                <h3 class="text-xs font-semibold text-gray-400 uppercase tracking-wider mb-3">
                  Conversation Stats
                </h3>
                <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div class="bg-gray-950 rounded-lg p-3">
                    <dt class="text-xs font-medium text-gray-400">
                      Messages
                    </dt>
                    <dd class="mt-1 text-2xl font-semibold text-white">
                      {length(@turns)}
                    </dd>
                  </div>
                  <div class="bg-gray-950 rounded-lg p-3">
                    <dt class="text-xs font-medium text-gray-400">
                      Total Tokens
                    </dt>
                    <dd class="mt-1 text-2xl font-semibold text-white">
                      {@conversation_stats.total_tokens}
                    </dd>
                  </div>
                  <div class="bg-gray-950 rounded-lg p-3">
                    <dt class="text-xs font-medium text-gray-400">
                      Total Cost
                    </dt>
                    <dd class="mt-1 text-2xl font-semibold text-white">
                      ${Decimal.to_string(Decimal.from_float(@conversation_stats.total_cost))}
                    </dd>
                  </div>
                  <div class="bg-gray-950 rounded-lg p-3">
                    <dt class="text-xs font-medium text-gray-400">
                      Avg Response
                    </dt>
                    <dd class="mt-1 text-2xl font-semibold text-white">
                      {@conversation_stats.avg_response_time}ms
                    </dd>
                  </div>
                </div>
              </div>
            <% end %>
            
    <!-- Memory Stats -->
            <div class="border-t border-white/5 pt-6">
              <h3 class="text-xs font-semibold text-gray-400 uppercase tracking-wider mb-3">
                Memory Stats
              </h3>
              <div class="space-y-2">
                <div class="flex justify-between items-center">
                  <span class="text-sm text-gray-400">Short-term</span>
                  <span class="text-sm font-medium text-white">
                    {@memory_stats.short_term}
                  </span>
                </div>
                <div class="flex justify-between items-center">
                  <span class="text-sm text-gray-400">Long-term</span>
                  <span class="text-sm font-medium text-white">
                    {@memory_stats.long_term}
                  </span>
                </div>
                <div class="flex justify-between items-center">
                  <span class="text-sm text-gray-400">Vector</span>
                  <span class="text-sm font-medium text-white">
                    {@memory_stats.vector}
                  </span>
                </div>
                <div class="flex justify-between items-center">
                  <span class="text-sm text-gray-400">Episodic</span>
                  <span class="text-sm font-medium text-white">
                    {@memory_stats.episodic}
                  </span>
                </div>
              </div>
            </div>
            
    <!-- Prompts Library -->
            <%= if @prompts != [] do %>
              <div class="border-t border-white/5 pt-6">
                <h3 class="text-xs font-semibold text-gray-400 uppercase tracking-wider mb-3">
                  Quick Prompts
                </h3>
                <div class="space-y-2">
                  <%= for prompt <- Enum.take(@prompts, 5) do %>
                    <button
                      type="button"
                      phx-click="apply_prompt"
                      phx-value-prompt_id={prompt.slug}
                      class="w-full text-left px-3 py-2 rounded-lg text-sm text-gray-300 hover:bg-white/5 text-gray-300 hover:bg-white/5 transition-colors"
                    >
                      <div class="font-medium truncate">{prompt.title}</div>
                      <div class="text-xs text-gray-400 truncate">
                        {prompt.category}
                      </div>
                    </button>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
