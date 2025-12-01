defmodule PrismaticWeb.AiAssistantLive do
  @moduledoc """
  Production-ready AI Assistant LiveView with AgentCoordinator integration.

  Provides real-time AI chat with:
  - 4 agent types (conversation, analysis, task_execution, society_delegation)
  - Multi-provider support (Anthropic, OpenAI, Ollama, LMStudio)
  - Real-time streaming responses
  - Session persistence and context management
  - Provider health monitoring
  - Error handling and retry
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.AIAssistant.AgentCoordinator
  alias PrismaticWeb.Mycelial.LLM.OrganicCoordinator

  # ARCHER SUPREME SECURITY: Secure AI provider validation
  alias PrismaticWeb.Security.AIProviderValidator

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Generate or restore session ID
    session_id = generate_session_id()

    # Subscribe to PubSub for real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ai_assistant:#{session_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ai_assistant:provider_health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:network")

      # Schedule periodic health refresh
      :timer.send_interval(30_000, self(), :refresh_provider_health)
    end

    # Get initial provider health
    provider_health = get_provider_health()

    # Get mycelial network health
    mycelial_health = get_mycelial_health()

    {:ok,
     socket
     |> assign(:page_title, "AI Assistant")
     |> assign(:session_id, session_id)
     |> assign(:agent_type, :conversation)
     |> assign(:messages, [])
     |> assign(:input_value, "")
     |> assign(:streaming, false)
     |> assign(:streaming_message_id, nil)
     |> assign(:current_provider, :anthropic)
     |> assign(:provider_health, provider_health)
     |> assign(:error_message, nil)
     |> assign(:stats, get_coordinator_stats())
     |> assign(:show_session_controls, false)
     |> assign(:mycelial_mode, false)
     |> assign(:mycelial_health, mycelial_health)
     |> assign(:show_network_vitality, true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"message" => content}, socket) do
    trimmed = String.trim(content)

    if trimmed == "" do
      {:noreply, socket}
    else
      # Add user message immediately
      user_message = create_message(:user, trimmed)

      socket =
        socket
        |> assign(:messages, socket.assigns.messages ++ [user_message])
        |> assign(:input_value, "")
        |> assign(:streaming, true)
        |> assign(:error_message, nil)

      # Send async request to AgentCoordinator
      send(self(), {:execute_chat, trimmed})

      {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_input", %{"message" => value}, socket) do
    {:noreply, assign(socket, :input_value, value)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_provider", %{"provider" => provider}, socket) do
    # ARCHER SUPREME SECURITY: Validate AI provider before atom conversion
    case AIProviderValidator.validate_provider(provider) do
      {:ok, provider_atom} ->
        {:noreply, assign(socket, :current_provider, provider_atom)}

      {:error, :invalid_provider} ->
        {:noreply, put_flash(socket, :error, "Invalid AI provider: #{provider}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_agent_type", %{"type" => type}, socket) do
    # ARCHER SUPREME SECURITY: Validate agent type before atom conversion
    case AIProviderValidator.validate_agent_type(type) do
      {:ok, agent_type} ->
        {:noreply, assign(socket, :agent_type, agent_type)}

      {:error, :invalid_agent_type} ->
        {:noreply, put_flash(socket, :error, "Invalid agent type: #{type}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_session", _params, socket) do
    :ok = AgentCoordinator.clear_session(socket.assigns.session_id)

    {:noreply,
     socket
     |> assign(:messages, [])
     |> assign(:error_message, nil)
     |> put_flash(:info, "Session cleared successfully")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("retry_last", _params, socket) do
    case List.last(socket.assigns.messages) do
      %{role: :user, content: content} ->
        # Remove last user message and retry
        messages = Enum.drop(socket.assigns.messages, -1)

        socket =
          socket
          |> assign(:messages, messages)
          |> assign(:streaming, true)
          |> assign(:error_message, nil)

        send(self(), {:execute_chat, content})
        {:noreply, socket}

      _ ->
        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_session_controls", _params, socket) do
    {:noreply, assign(socket, :show_session_controls, !socket.assigns.show_session_controls)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_mycelial_mode", _params, socket) do
    {:noreply, assign(socket, :mycelial_mode, !socket.assigns.mycelial_mode)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_network_vitality", _params, socket) do
    {:noreply, assign(socket, :show_network_vitality, !socket.assigns.show_network_vitality)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_session", _params, socket) do
    case AgentCoordinator.get_session(socket.assigns.session_id) do
      {:ok, session} ->
        # Convert session to JSON for download
        session_json = Jason.encode!(session, pretty: true)

        {:noreply,
         push_event(socket, "download_session", %{
           filename: "ai_assistant_session_#{socket.assigns.session_id}.json",
           content: session_json
         })}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to export session")}
    end
  end

  # Handle async chat execution
  @impl true
  def handle_info({:execute_chat, message}, socket) do
    agent_type = socket.assigns.agent_type
    session_id = socket.assigns.session_id
    provider = socket.assigns.current_provider

    # Create streaming assistant message
    streaming_msg = create_message(:assistant, "")

    socket =
      socket
      |> assign(:streaming_message_id, streaming_msg.id)
      |> update(:messages, &(&1 ++ [streaming_msg]))

    # Execute request based on agent type
    case agent_type do
      :conversation ->
        execute_conversation(message, session_id, provider, socket)

      :analysis ->
        execute_analysis(message, session_id, provider, socket)

      :task_execution ->
        execute_task(message, session_id, socket)

      :society_delegation ->
        execute_society_delegation(message, socket)
    end
  end

  def handle_info({:stream_chunk, chunk}, socket) do
    # Update streaming message with new chunk
    msg_id = socket.assigns.streaming_message_id

    updated_messages =
      Enum.map(socket.assigns.messages, fn msg ->
        if msg.id == msg_id do
          %{msg | content: msg.content <> chunk}
        else
          msg
        end
      end)

    {:noreply, assign(socket, :messages, updated_messages)}
  end

  def handle_info({:stream_complete, final_content}, socket) do
    # Finalize streaming message
    msg_id = socket.assigns.streaming_message_id

    updated_messages =
      Enum.map(socket.assigns.messages, fn msg ->
        if msg.id == msg_id do
          %{msg | content: final_content, timestamp: DateTime.truncate(DateTime.utc_now(), :second)}
        else
          msg
        end
      end)

    socket =
      socket
      |> assign(:messages, updated_messages)
      |> assign(:streaming, false)
      |> assign(:streaming_message_id, nil)
      |> assign(:stats, get_coordinator_stats())

    {:noreply, socket}
  end

  def handle_info({:chat_error, error}, socket) do
    error_msg = format_error(error)

    # Remove streaming message if present
    messages =
      if socket.assigns.streaming_message_id do
        Enum.reject(socket.assigns.messages, &(&1.id == socket.assigns.streaming_message_id))
      else
        socket.assigns.messages
      end

    socket =
      socket
      |> assign(:messages, messages)
      |> assign(:streaming, false)
      |> assign(:streaming_message_id, nil)
      |> assign(:error_message, error_msg)

    {:noreply, socket}
  end

  def handle_info(:refresh_provider_health, socket) do
    AgentCoordinator.refresh_provider_health()
    provider_health = get_provider_health()

    {:noreply, assign(socket, :provider_health, provider_health)}
  end

  def handle_info({:provider_health_update, health}, socket) do
    {:noreply, assign(socket, :provider_health, health)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="flex flex-col h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="flex-shrink-0 border-b border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800 px-4 py-3">
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-4">
            <h1 class="text-lg font-semibold text-gray-900 dark:text-white">AI Assistant</h1>
            
    <!-- Agent Type Selector -->
            <div class="flex items-center space-x-2">
              <span class="text-sm text-gray-600 dark:text-gray-400">Mode:</span>
              <select
                phx-change="select_agent_type"
                name="type"
                class="px-3 py-1.5 text-sm border border-gray-300 dark:border-gray-600 rounded-md bg-white dark:bg-gray-700 text-gray-900 dark:text-white"
              >
                <option value="conversation" selected={@agent_type == :conversation}>
                  Conversation
                </option>
                <option value="analysis" selected={@agent_type == :analysis}>Analysis</option>
                <option value="task_execution" selected={@agent_type == :task_execution}>
                  Task Execution
                </option>
                <option value="society_delegation" selected={@agent_type == :society_delegation}>
                  Society Delegation
                </option>
              </select>
            </div>
          </div>

          <div class="flex items-center space-x-3">
            <!-- Mycelial Mode Toggle -->
            <button
              type="button"
              phx-click="toggle_mycelial_mode"
              class={[
                "px-3 py-1.5 text-sm rounded-md transition-colors flex items-center space-x-1",
                if(@mycelial_mode,
                  do: "bg-green-600 text-white",
                  else: "bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300"
                )
              ]}
              title="Toggle mycelial network visualization"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 20l-5.447-2.724A1 1 0 013 16.382V5.618a1 1 0 011.447-.894L9 7m0 13l6-3m-6 3V7m6 10l4.553 2.276A1 1 0 0021 18.382V7.618a1 1 0 00-.553-.894L15 4m0 13V4m0 0L9 7"
                />
              </svg>
              <span>Mycelial</span>
            </button>
            <!-- Provider Selector with Health Indicators -->
            <div class="flex items-center space-x-2">
              <span class="text-sm text-gray-600 dark:text-gray-400">Provider:</span>
              <select
                phx-change="select_provider"
                name="provider"
                class="px-3 py-1.5 text-sm border border-gray-300 dark:border-gray-600 rounded-md bg-white dark:bg-gray-700 text-gray-900 dark:text-white"
              >
                <%= for provider <- [:anthropic, :openai, :ollama, :lmstudio] do %>
                  <option value={provider} selected={@current_provider == provider}>
                    {provider_display_name(provider)} {provider_health_indicator(
                      @provider_health,
                      provider
                    )}
                  </option>
                <% end %>
              </select>
            </div>
            
    <!-- Session Controls Button -->
            <button
              type="button"
              phx-click="toggle_session_controls"
              class="p-2 text-gray-600 dark:text-gray-400 hover:text-gray-900 dark:hover:text-white"
              title="Session controls"
            >
              <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 6V4m0 2a2 2 0 100 4m0-4a2 2 0 110 4m-6 8a2 2 0 100-4m0 4a2 2 0 110-4m0 4v2m0-6V4m6 6v10m6-2a2 2 0 100-4m0 4a2 2 0 110-4m0 4v2m0-6V4"
                />
              </svg>
            </button>
          </div>
        </div>
        
    <!-- Session Controls (Expandable) -->
        <%= if @show_session_controls do %>
          <div class="mt-3 pt-3 border-t border-gray-200 dark:border-gray-700">
            <div class="flex items-center justify-between">
              <div class="text-xs text-gray-500 dark:text-gray-400">
                Session: {String.slice(@session_id, 0..7)}... | Messages: {length(@messages)} | Stats: {format_stats(@stats)}
              </div>
              <div class="flex space-x-2">
                <button
                  type="button"
                  phx-click="export_session"
                  class="px-3 py-1 text-xs bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded hover:bg-gray-300 dark:hover:bg-gray-600"
                >
                  Export
                </button>
                <button
                  type="button"
                  phx-click="clear_session"
                  class="px-3 py-1 text-xs bg-red-100 dark:bg-red-900 text-red-700 dark:text-red-300 rounded hover:bg-red-200 dark:hover:bg-red-800"
                  data-confirm="Are you sure you want to clear this session?"
                >
                  Clear
                </button>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Mycelial Network Vitality Panel -->
        <%= if @mycelial_mode && @show_network_vitality do %>
          <div class="mt-3 pt-3 border-t border-gray-200 dark:border-gray-700">
            <div class="flex items-center justify-between mb-2">
              <h3 class="text-xs font-semibold text-gray-700 dark:text-gray-300">
                Network Vitality
              </h3>
              <a
                href="/mycelial/network"
                target="_blank"
                class="text-xs text-blue-600 dark:text-blue-400 hover:underline"
              >
                Full Dashboard →
              </a>
            </div>
            <div class="grid grid-cols-5 gap-2">
              <div class="bg-gradient-to-br from-green-50 to-green-100 dark:from-green-900 dark:to-green-800 rounded-md p-2">
                <div class="text-[10px] text-green-700 dark:text-green-300 font-medium">
                  Overall Health
                </div>
                <div class="flex items-center space-x-1">
                  <div class={[
                    "w-2 h-2 rounded-full animate-pulse",
                    mycelial_health_color(@mycelial_health.network_health_score)
                  ]}>
                  </div>
                  <div class="text-sm font-bold text-green-900 dark:text-green-100">
                    {round(@mycelial_health.network_health_score * 100)}%
                  </div>
                </div>
              </div>

              <div class="bg-blue-50 dark:bg-blue-900 rounded-md p-2">
                <div class="text-[10px] text-blue-700 dark:text-blue-300 font-medium">
                  Fungal Nodes
                </div>
                <div class="text-sm font-bold text-blue-900 dark:text-blue-100">
                  {map_size(@mycelial_health.fungal_nodes)}
                </div>
              </div>

              <div class="bg-purple-50 dark:bg-purple-900 rounded-md p-2">
                <div class="text-[10px] text-purple-700 dark:text-purple-300 font-medium">
                  Active Threads
                </div>
                <div class="text-sm font-bold text-purple-900 dark:text-purple-100">
                  {@mycelial_health.conversation_threads}
                </div>
              </div>

              <div class="bg-orange-50 dark:bg-orange-900 rounded-md p-2">
                <div class="text-[10px] text-orange-700 dark:text-orange-300 font-medium">
                  Symbioses
                </div>
                <div class="text-sm font-bold text-orange-900 dark:text-orange-100">
                  {@mycelial_health.active_symbioses}
                </div>
              </div>

              <div class="bg-pink-50 dark:bg-pink-900 rounded-md p-2">
                <div class="text-[10px] text-pink-700 dark:text-pink-300 font-medium">
                  Spores
                </div>
                <div class="text-sm font-bold text-pink-900 dark:text-pink-100">
                  {@mycelial_health.context_spores}
                </div>
              </div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Error Message -->
      <%= if @error_message do %>
        <div class="flex-shrink-0 bg-red-50 dark:bg-red-900 border-b border-red-200 dark:border-red-800 px-4 py-3">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-2">
              <svg
                class="w-5 h-5 text-red-600 dark:text-red-400"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-sm text-red-800 dark:text-red-200">{@error_message}</span>
            </div>
            <button
              type="button"
              phx-click="retry_last"
              class="px-3 py-1 text-xs bg-red-600 text-white rounded hover:bg-red-700"
            >
              Retry
            </button>
          </div>
        </div>
      <% end %>
      
    <!-- Messages -->
      <div id="messages-container" class="flex-1 overflow-y-auto px-4 py-6 space-y-4">
        <%= for message <- @messages do %>
          <div
            id={"message-#{message.id}"}
            class={
              if message.role == :user,
                do: "flex justify-end",
                else: "flex justify-start"
            }
          >
            <div class={
              if message.role == :user,
                do: "max-w-3xl px-4 py-3 bg-blue-600 text-white rounded-lg shadow-sm",
                else: "max-w-3xl px-4 py-3 bg-white dark:bg-gray-700 text-gray-900 dark:text-white rounded-lg shadow-sm"
            }>
              <div class="flex items-center justify-between mb-1">
                <div class="text-sm font-semibold">
                  {if message.role == :user, do: "You", else: agent_type_display(@agent_type)}
                </div>
                <%= if message.timestamp do %>
                  <div class="text-xs opacity-60">
                    {format_timestamp(message.timestamp)}
                  </div>
                <% end %>
              </div>
              <div class="prose prose-sm dark:prose-invert max-w-none whitespace-pre-wrap">
                {message.content}
                <%= if @streaming && message.id == @streaming_message_id do %>
                  <span class="inline-block w-2 h-4 ml-1 bg-current animate-pulse"></span>
                <% end %>
              </div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Input -->
      <div class="flex-shrink-0 border-t border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800 p-4">
        <form phx-submit="send_message">
          <div class="flex space-x-3">
            <textarea
              name="message"
              rows="2"
              phx-change="update_input"
              value={@input_value}
              placeholder={input_placeholder(@agent_type)}
              disabled={@streaming}
              class="flex-1 px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-blue-500 focus:border-blue-500 bg-white dark:bg-gray-700 text-gray-900 dark:text-white resize-none disabled:opacity-50 disabled:cursor-not-allowed"
            >
            </textarea>
            <button
              type="submit"
              disabled={@input_value == "" || @streaming}
              class="px-6 py-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed font-medium transition-colors"
            >
              {if @streaming, do: "Sending...", else: "Send"}
            </button>
          </div>
        </form>
      </div>
    </div>
    """
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Chat Execution
  # ----------------------------------------------------------------------------

  defp execute_conversation(message, session_id, provider, socket) do
    parent = self()

    Task.start(fn ->
      # Use streaming for conversation
      callback_fn = fn chunk ->
        send(parent, {:stream_chunk, chunk})
      end

      case AgentCoordinator.stream_chat(
             :conversation,
             session_id,
             message,
             callback_fn,
             provider: provider
           ) do
        {:ok, :streaming} ->
          # Get final session to extract complete response
          case AgentCoordinator.get_session(session_id) do
            {:ok, session} ->
              final_content =
                session.messages
                |> List.last()
                |> Map.get(:content, "")

              send(parent, {:stream_complete, final_content})

            {:error, _} ->
              send(parent, {:stream_complete, ""})
          end

        {:error, reason} ->
          send(parent, {:chat_error, reason})
      end
    end)

    {:noreply, socket}
  end

  defp execute_analysis(message, session_id, provider, socket) do
    parent = self()

    Task.start(fn ->
      case AgentCoordinator.chat(:analysis, session_id, message, provider: provider) do
        {:ok, response} ->
          send(parent, {:stream_complete, response.content || ""})

        {:error, reason} ->
          send(parent, {:chat_error, reason})
      end
    end)

    {:noreply, socket}
  end

  defp execute_task(message, session_id, socket) do
    parent = self()

    Task.start(fn ->
      task_data = %{
        capability: :analysis,
        data: %{query: message, session_id: session_id}
      }

      case AgentCoordinator.execute_task(:task_execution, task_data) do
        {:ok, result} ->
          content = format_task_result(result)
          send(parent, {:stream_complete, content})

        {:error, reason} ->
          send(parent, {:chat_error, reason})
      end
    end)

    {:noreply, socket}
  end

  defp execute_society_delegation(message, socket) do
    parent = self()

    Task.start(fn ->
      task_data = %{
        title: "User request via AI Assistant",
        description: message,
        requirements: []
      }

      case AgentCoordinator.delegate_to_society(:society_delegation, task_data) do
        {:ok, task_id} ->
          content = "Task delegated to society agents. Task ID: #{task_id}"
          send(parent, {:stream_complete, content})

        {:error, reason} ->
          send(parent, {:chat_error, reason})
      end
    end)

    {:noreply, socket}
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Helpers
  # ----------------------------------------------------------------------------

  defp generate_session_id do
    "session_#{System.unique_integer([:positive])}_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end

  defp create_message(role, content) do
    %{
      id: System.unique_integer([:positive]),
      role: role,
      content: content,
      timestamp: if(role == :user, do: DateTime.truncate(DateTime.utc_now(), :second))
    }
  end

  defp get_provider_health do
    case Process.whereis(AgentCoordinator) do
      nil ->
        # Coordinator not started, return default health
        %{
          anthropic: %{status: :unknown, latency_ms: nil},
          openai: %{status: :unknown, latency_ms: nil},
          ollama: %{status: :unknown, latency_ms: nil},
          lmstudio: %{status: :unknown, latency_ms: nil}
        }

      _pid ->
        AgentCoordinator.get_provider_health()
    end
  end

  defp get_coordinator_stats do
    case Process.whereis(AgentCoordinator) do
      nil -> %{total_requests: 0, successful_requests: 0, failed_requests: 0}
      _pid -> AgentCoordinator.get_stats()
    end
  end

  defp get_mycelial_health do
    case Process.whereis(OrganicCoordinator) do
      nil ->
        %{
          network_health_score: 0.0,
          fungal_nodes: %{},
          active_symbioses: 0,
          conversation_threads: 0,
          context_spores: 0,
          stress_factors: []
        }

      _pid ->
        case OrganicCoordinator.network_health() do
          {:ok, health} -> health
          {:error, _} -> %{network_health_score: 0.0, fungal_nodes: %{}}
        end
    end
  end

  defp format_error({:rate_limited, retry_after}) do
    "Rate limit exceeded. Please retry after #{retry_after} seconds."
  end

  defp format_error({:provider_disabled, provider}) do
    "Provider #{provider} is currently disabled."
  end

  defp format_error(:no_healthy_provider) do
    "No healthy providers available. Please check provider status."
  end

  defp format_error({:error, reason}) when is_binary(reason) do
    reason
  end

  defp format_error(reason) do
    "Request failed: #{inspect(reason)}"
  end

  defp format_task_result(result) when is_binary(result), do: result
  defp format_task_result(result) when is_map(result), do: Jason.encode!(result, pretty: true)
  defp format_task_result(result), do: inspect(result, pretty: true)

  defp provider_display_name(:anthropic), do: "Anthropic"
  defp provider_display_name(:openai), do: "OpenAI"
  defp provider_display_name(:ollama), do: "Ollama"
  defp provider_display_name(:lmstudio), do: "LMStudio"

  defp provider_health_indicator(health, provider) do
    case Map.get(health, provider) do
      %{status: :healthy} -> "✓"
      %{status: :degraded} -> "⚠"
      %{status: :unhealthy} -> "✗"
      _ -> "?"
    end
  end

  defp agent_type_display(:conversation), do: "AI Assistant"
  defp agent_type_display(:analysis), do: "Analysis Agent"
  defp agent_type_display(:task_execution), do: "Task Executor"
  defp agent_type_display(:society_delegation), do: "Society Coordinator"

  defp input_placeholder(:conversation), do: "Type your message..."
  defp input_placeholder(:analysis), do: "Enter data or query to analyze..."
  defp input_placeholder(:task_execution), do: "Describe the task to execute..."
  defp input_placeholder(:society_delegation), do: "Describe the task to delegate..."

  defp format_timestamp(nil), do: ""

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%H:%M:%S")
  end

  defp format_stats(%{total_requests: total, successful_requests: success}) do
    "#{success}/#{total}"
  end

  defp format_stats(_), do: "0/0"

  defp mycelial_health_color(score) when score >= 0.9, do: "bg-green-500"
  defp mycelial_health_color(score) when score >= 0.7, do: "bg-blue-500"
  defp mycelial_health_color(score) when score >= 0.5, do: "bg-yellow-500"
  defp mycelial_health_color(score) when score >= 0.3, do: "bg-orange-500"
  defp mycelial_health_color(_score), do: "bg-red-500"
end
