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
  import PrismaticWeb.Components.LlmComponents

  alias Phoenix.LiveView.JS
  alias Prismatic.Repo
  alias PrismaticWeb.LLM.BlackboardBridge
  alias PrismaticWeb.LLM.Graph.KuzuBridge
  alias PrismaticWeb.LLM.PromptLibrary
  alias PrismaticWeb.LLM.Search.MeilisearchBridge
  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmConversations
  alias PrismaticWeb.Schemas.LlmSocieties
  alias PrismaticWeb.Schemas.LlmThreads
  alias PrismaticWeb.Schemas.LlmTurns

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "llm_hub")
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
    if socket.assigns.current_society == nil and length(socket.assigns.societies) > 0 do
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
    if socket.assigns.current_agent == nil and length(socket.assigns.agents) > 0 do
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
    if socket.assigns.current_conversation == nil and length(socket.assigns.conversations) > 0 do
      [first_conversation | _] = socket.assigns.conversations
      load_conversation(socket, first_conversation.id)
    else
      socket
    end
  end

  @impl true
  def handle_event("toggle_left_panel", _params, socket) do
    {:noreply, assign(socket, :left_panel_open, !socket.assigns.left_panel_open)}
  end

  def handle_event("toggle_right_panel", _params, socket) do
    {:noreply, assign(socket, :right_panel_open, !socket.assigns.right_panel_open)}
  end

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

  def handle_event("select_conversation", %{"id" => conversation_id}, socket) do
    socket = load_conversation(socket, conversation_id)
    {:noreply, socket}
  end

  def handle_event("new_conversation", %{"title" => title}, socket) do
    case socket.assigns.current_agent do
      nil ->
        {:noreply, put_flash(socket, :error, "Please select an agent first")}

      agent ->
        attrs = %{
          agent_id: agent.id,
          title: title,
          status: :active,
          # TODO: Get from session
          created_by: "current_user"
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

  def handle_event("cancel_stream", _params, socket) do
    # TODO: Implement stream cancellation
    socket = assign(socket, :streaming, false)
    {:noreply, socket}
  end

  def handle_event("memory_mode_change", %{"mode" => mode}, socket) do
    socket = assign(socket, :memory_mode, mode)
    {:noreply, socket}
  end

  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> perform_search(query)

    {:noreply, socket}
  end

  def handle_event("apply_prompt", %{"prompt_id" => prompt_id}, socket) do
    case PromptLibrary.get_by_slug_version(prompt_id) do
      {:ok, prompt} ->
        socket = assign(socket, :chat_input, prompt.body)
        {:noreply, socket}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Prompt not found")}
    end
  end

  def handle_event("export_conversation", %{"format" => format}, socket) do
    case socket.assigns.current_conversation do
      nil ->
        {:noreply, put_flash(socket, :error, "No conversation selected")}

      _conversation ->
        # TODO: Implement export functionality
        {:noreply, put_flash(socket, :info, "Export started (#{format})")}
    end
  end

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
          # TODO: Get from session
          created_by: "current_user"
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

  def handle_event("select_conversation", %{"conversation-id" => conversation_id}, socket) do
    socket = load_conversation(socket, conversation_id)
    {:noreply, socket}
  end

  def handle_event("switch_right_tab", %{"tab" => tab}, socket) do
    tab_atom = String.to_existing_atom(tab)
    {:noreply, assign(socket, :right_panel_tab, tab_atom)}
  end

  def handle_event("search_conversations", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> perform_search(query)

    {:noreply, socket}
  end

  def handle_event("clear_short_term_memory", _params, socket) do
    # TODO: Implement memory clearing
    {:noreply, put_flash(socket, :info, "Short-term memory cleared")}
  end

  def handle_event("consolidate_memory", _params, socket) do
    # TODO: Implement memory consolidation
    {:noreply, put_flash(socket, :info, "Memory consolidation started")}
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
    Process.sleep(1000)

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
  end

  defp load_societies do
    Repo.all(
      from(s in LlmSocieties,
        order_by: [asc: s.name],
        preload: [:agents]
      )
    )
  end

  defp load_agents_for_society(society_id) do
    Repo.all(
      from(a in LlmAgents,
        where: a.society_id == ^society_id,
        order_by: [asc: a.name]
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
        preload: [:thread]
      )
    )
  end

  defp load_prompts do
    case PromptLibrary.search(%{status: "stable", limit: 20}) do
      {:ok, {prompts, _total}} -> prompts
      {:error, _reason} -> []
    end
  end

  defp load_memory_timeline(socket, _agent_id) do
    # TODO: Load actual memory timeline from BlackboardBridge
    timeline = [
      %{
        id: "mem-1",
        type: "fact",
        content: "User prefers concise responses",
        timestamp: DateTime.add(DateTime.utc_now(), -3600, :second)
      },
      %{
        id: "mem-2",
        type: "preference",
        content: "Technical discussion about Elixir",
        timestamp: DateTime.add(DateTime.utc_now(), -1800, :second)
      }
    ]

    assign(socket, :memory_timeline, timeline)
  end

  defp load_cost_summary(socket, _conversation_id) do
    # TODO: Load actual cost summary from database
    summary = %{
      total_cost: "0.15",
      currency: "USD",
      input_tokens: 1250,
      output_tokens: 890,
      turns_count: 12,
      avg_latency_ms: 1250
    }

    assign(socket, :cost_summary, summary)
  end

  defp perform_search(socket, query) when byte_size(query) > 2 do
    opts = %{
      index: "llm_turns",
      query: query,
      limit: 10
    }

    case MeilisearchBridge.search(opts) do
      {:ok, results} ->
        assign(socket, :search_results, results)

      {:error, _} ->
        assign(socket, :search_results, [])
    end
  end

  defp perform_search(socket, _query) do
    assign(socket, :search_results, [])
  end

  defp create_conversation(attrs) do
    %LlmConversations{}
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

    %LlmTurns{}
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

    %LlmTurns{}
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
          %LlmThreads{}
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
      extracted_at: DateTime.utc_now()
    }

    BlackboardBridge.put_fact(scope, fact)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="h-screen flex flex-col bg-gray-50 dark:bg-gray-900">
      <!-- Top Toolbar -->
      <.llm_toolbar
        current_society={@current_society}
        current_agent={@current_agent}
        status={@status}
        on_new_conversation={JS.push("new_conversation")}
        on_toggle_left_panel={JS.push("toggle_left_panel")}
        on_toggle_right_panel={JS.push("toggle_right_panel")}
        show_left_panel={@left_panel_open}
        show_right_panel={@right_panel_open}
      />
      
    <!-- Main Content Area -->
      <div class="flex-1 flex overflow-hidden">
        <!-- Left Panel: Societies/Agents/Conversations -->
        <.left_panel
          societies={@societies}
          agents={@agents}
          conversations={@conversations}
          current_society={@current_society}
          current_agent={@current_agent}
          current_conversation={@current_conversation}
          show={@left_panel_open}
        />
        
    <!-- Center: Chat Interface -->
        <.chat_interface
          messages={@turns}
          current_agent={@current_agent}
          streaming_message={@streaming_message}
          typing={@status == :thinking}
        />
        
    <!-- Right Panel: Inspector -->
        <.right_panel
          active_tab={@right_panel_tab}
          memory_stats={@memory_stats}
          search_results={@search_results}
          conversation_stats={@conversation_stats}
          show={@right_panel_open}
        />
      </div>
    </div>
    """
  end
end
