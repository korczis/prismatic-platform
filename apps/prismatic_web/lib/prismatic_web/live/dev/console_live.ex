defmodule PrismaticWeb.Dev.ConsoleLive do
  @moduledoc """
  Claude Code-style coding console integrated into Prismatic web interface.

  Provides a real-time chat interface for interacting with multiple LLM providers
  through the unified Prismatic LLM runtime. Supports streaming responses and
  provider switching with a modern Flowbite UI.

  ## Features

  - **Multi-provider support** - OpenAI, Anthropic, Ollama, LM Studio, OpenRouter
  - **Real-time streaming** - Live token streaming via Phoenix LiveView
  - **Provider switching** - Dynamic provider and model selection
  - **Parameter control** - Temperature, max tokens, system prompts
  - **File context** - Paste code snippets for context
  - **Chat history** - Persistent conversation history
  - **Flowbite UI** - Consistent with Prismatic design system

  ## Routes

      live "/dev/console", Dev.ConsoleLive, :show
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.LLM.ProviderManager

  require Logger

  @default_provider "openai"
  @default_model "gpt-4o"
  @default_temperature 0.7
  @default_max_tokens 2000

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to LLM streaming events for this session
      session_id = generate_session_id()
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm_stream:#{session_id}")
    end

    # Load available providers and their models
    providers = ProviderManager.list_available_providers()

    # Initialize default state
    socket =
      socket
      |> assign(:session_id, generate_session_id())
      |> assign(:providers, providers)
      |> assign(:selected_provider, @default_provider)
      |> assign(:selected_model, @default_model)
      |> assign(:temperature, @default_temperature)
      |> assign(:max_tokens, @default_max_tokens)
      |> assign(:system_prompt, "")
      |> assign(:messages, [])
      |> assign(:current_input, "")
      |> assign(:file_context, "")
      |> assign(:streaming, false)
      |> assign(:current_response, "")
      |> assign(:error_message, nil)

    {:ok, socket}
  end

  @impl Phoenix.LiveView
  def handle_event("change_provider", %{"provider" => provider}, socket) do
    # Load models for the selected provider
    case ProviderManager.list_models_for_provider(provider) do
      {:ok, models} ->
        default_model = List.first(models) || @default_model

        socket =
          socket
          |> assign(:selected_provider, provider)
          |> assign(:selected_model, default_model)
          |> assign(:error_message, nil)

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Failed to load models for provider #{provider}: #{inspect(reason)}")

        socket = assign(socket, :error_message, "Failed to load models for #{provider}: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  @impl Phoenix.LiveView
  def handle_event("change_model", %{"model" => model}, socket) do
    {:noreply, assign(socket, :selected_model, model)}
  end

  @impl Phoenix.LiveView
  def handle_event("change_temperature", %{"temperature" => temp_str}, socket) do
    case Float.parse(temp_str) do
      {temperature, _} when temperature >= 0.0 and temperature <= 2.0 ->
        {:noreply, assign(socket, :temperature, temperature)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl Phoenix.LiveView
  def handle_event("change_max_tokens", %{"max_tokens" => tokens_str}, socket) do
    case Integer.parse(tokens_str) do
      {max_tokens, _} when max_tokens > 0 and max_tokens <= 8000 ->
        {:noreply, assign(socket, :max_tokens, max_tokens)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl Phoenix.LiveView
  def handle_event("update_input", %{"message" => content}, socket) do
    {:noreply, assign(socket, :current_input, content)}
  end

  @impl Phoenix.LiveView
  def handle_event("update_system_prompt", %{"system_prompt" => prompt}, socket) do
    {:noreply, assign(socket, :system_prompt, prompt)}
  end

  @impl Phoenix.LiveView
  def handle_event("update_file_context", %{"file_context" => context}, socket) do
    {:noreply, assign(socket, :file_context, context)}
  end

  @impl Phoenix.LiveView
  def handle_event("send_message", _params, socket) do
    if socket.assigns.streaming do
      {:noreply, socket}
    else
      send_chat_message(socket)
    end
  end

  @impl Phoenix.LiveView
  def handle_event("clear_chat", _params, socket) do
    socket =
      socket
      |> assign(:messages, [])
      |> assign(:current_response, "")
      |> assign(:error_message, nil)

    {:noreply, socket}
  end

  # Handle streaming responses
  @impl Phoenix.LiveView
  def handle_info({:llm_stream_chunk, chunk}, socket) do
    current_response = socket.assigns.current_response <> chunk
    {:noreply, assign(socket, :current_response, current_response)}
  end

  @impl Phoenix.LiveView
  def handle_info({:llm_stream_complete, final_response}, socket) do
    # Add the completed assistant response to message history
    assistant_message = %{
      role: :assistant,
      content: final_response,
      timestamp: DateTime.utc_now(),
      provider: socket.assigns.selected_provider,
      model: socket.assigns.selected_model
    }

    messages = socket.assigns.messages ++ [assistant_message]

    socket =
      socket
      |> assign(:messages, messages)
      |> assign(:current_response, "")
      |> assign(:streaming, false)
      |> assign(:current_input, "")
      |> assign(:error_message, nil)

    {:noreply, socket}
  end

  @impl Phoenix.LiveView
  def handle_info({:llm_stream_error, error}, socket) do
    Logger.error("LLM streaming error: #{inspect(error)}")

    socket =
      socket
      |> assign(:streaming, false)
      |> assign(:current_response, "")
      |> assign(:error_message, "Error: #{inspect(error)}")

    {:noreply, socket}
  end

  # Private functions
  defp send_chat_message(socket) do
    user_input = String.trim(socket.assigns.current_input)

    if user_input == "" do
      {:noreply, socket}
    else
      # Build message content with optional file context
      content = build_message_content(user_input, socket.assigns.file_context)

      # Add user message to history
      user_message = %{
        role: :user,
        content: content,
        timestamp: DateTime.utc_now()
      }

      messages = socket.assigns.messages ++ [user_message]

      # Build conversation history for LLM
      conversation = build_conversation(messages, socket.assigns.system_prompt)

      # Start streaming
      socket =
        socket
        |> assign(:messages, messages)
        |> assign(:streaming, true)
        |> assign(:current_response, "")
        |> assign(:error_message, nil)

      # Send to LLM provider asynchronously
      spawn(fn ->
        stream_chat_completion(
          socket.assigns.session_id,
          socket.assigns.selected_provider,
          socket.assigns.selected_model,
          conversation,
          %{
            temperature: socket.assigns.temperature,
            max_tokens: socket.assigns.max_tokens
          }
        )
      end)

      {:noreply, socket}
    end
  end

  defp build_message_content(user_input, file_context) do
    if String.trim(file_context) == "" do
      user_input
    else
      """
      #{user_input}

      ## File Context:
      ```
      #{file_context}
      ```
      """
    end
  end

  defp build_conversation(messages, system_prompt) do
    system_messages =
      if String.trim(system_prompt) == "" do
        []
      else
        [%{role: :system, content: system_prompt}]
      end

    conversation_messages =
      Enum.map(messages, fn message ->
        %{role: message.role, content: message.content}
      end)

    system_messages ++ conversation_messages
  end

  defp stream_chat_completion(session_id, provider, model, messages, params) do
    opts = %{
      stream?: true,
      model: model,
      params: params,
      metadata: %{session_id: session_id}
    }

    case ProviderManager.chat(provider, model, messages, %{}, opts) do
      {:ok, %{stream?: true, chunks: chunks}} ->
        # Stream chunks to LiveView
        Enum.each(chunks, fn chunk ->
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "llm_stream:#{session_id}",
            {:llm_stream_chunk, chunk}
          )
        end)

        # Signal completion
        final_response = Enum.join(chunks, "")

        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "llm_stream:#{session_id}",
          {:llm_stream_complete, final_response}
        )

      {:error, reason} ->
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "llm_stream:#{session_id}",
          {:llm_stream_error, reason}
        )
    end
  end

  defp generate_session_id do
    "console_#{System.unique_integer([:positive])}"
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <!-- Development Console Container -->
    <div class="flex h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Left Sidebar - Controls -->
      <.render_control_sidebar {assigns} />
      
    <!-- Main Chat Area -->
      <.render_chat_area {assigns} />
    </div>
    """
  end

  defp render_control_sidebar(assigns) do
    ~H"""
    <div class="w-80 bg-white dark:bg-gray-800 border-r border-gray-200 dark:border-gray-700 overflow-y-auto">
      <!-- Header -->
      <div class="p-6 border-b border-gray-200 dark:border-gray-700">
        <h1 class="text-xl font-bold text-gray-900 dark:text-white">
          Code Console
        </h1>
        <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
          Claude Code-style interface
        </p>
      </div>
      
    <!-- Provider Selection -->
      <div class="p-6 space-y-6">
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Provider
          </label>
          <select
            phx-change="change_provider"
            name="provider"
            class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:border-blue-500 focus:ring-blue-500"
          >
            <%= for provider <- @providers do %>
              <option value={provider.name} selected={provider.name == @selected_provider}>
                {provider.name |> String.capitalize()}
              </option>
            <% end %>
          </select>
        </div>
        
    <!-- Model Selection -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Model
          </label>
          <input
            type="text"
            phx-change="change_model"
            name="model"
            value={@selected_model}
            placeholder="Model name"
            class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:border-blue-500 focus:ring-blue-500"
          />
        </div>
        
    <!-- Temperature -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Temperature: {Float.round(@temperature, 2)}
          </label>
          <input
            type="range"
            min="0"
            max="2"
            step="0.1"
            phx-change="change_temperature"
            name="temperature"
            value={@temperature}
            class="w-full h-2 bg-gray-200 rounded-lg appearance-none cursor-pointer dark:bg-gray-700 slider"
          />
        </div>
        
    <!-- Max Tokens -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Max Tokens
          </label>
          <input
            type="number"
            phx-change="change_max_tokens"
            name="max_tokens"
            value={@max_tokens}
            min="1"
            max="8000"
            class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:border-blue-500 focus:ring-blue-500"
          />
        </div>
        
    <!-- System Prompt -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            System Prompt
          </label>
          <textarea
            phx-change="update_system_prompt"
            name="system_prompt"
            value={@system_prompt}
            rows="3"
            placeholder="Optional system prompt..."
            class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:border-blue-500 focus:ring-blue-500"
          ></textarea>
        </div>
        
    <!-- File Context -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            File Context
          </label>
          <textarea
            phx-change="update_file_context"
            name="file_context"
            value={@file_context}
            rows="6"
            placeholder="Paste code or file content here..."
            class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:border-blue-500 focus:ring-blue-500 font-mono text-sm"
          ></textarea>
        </div>
        
    <!-- Clear Chat Button -->
        <button
          phx-click="clear_chat"
          class="w-full px-4 py-2 text-sm font-medium text-gray-700 bg-gray-100 border border-gray-300 rounded-lg hover:bg-gray-200 focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 dark:bg-gray-600 dark:text-gray-200 dark:border-gray-500 dark:hover:bg-gray-500"
        >
          Clear Chat
        </button>
      </div>
    </div>
    """
  end

  defp render_chat_area(assigns) do
    ~H"""
    <div class="flex-1 flex flex-col">
      <!-- Chat Header -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700 px-6 py-4">
        <div class="flex items-center justify-between">
          <div>
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
              {@selected_provider |> String.capitalize()} / {@selected_model}
            </h2>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              Temperature: {Float.round(@temperature, 2)} • Max tokens: {@max_tokens}
            </p>
          </div>
          <%= if @streaming do %>
            <div class="flex items-center text-green-600 dark:text-green-400">
              <svg class="w-4 h-4 mr-2 animate-pulse" fill="currentColor" viewBox="0 0 20 20">
                <circle cx="10" cy="10" r="3" />
              </svg>
              <span class="text-sm font-medium">Streaming...</span>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Error Banner -->
      <%= if @error_message do %>
        <div class="bg-red-50 border-b border-red-200 px-6 py-3">
          <div class="flex items-center">
            <svg class="w-5 h-5 text-red-400 mr-2" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                clip-rule="evenodd"
              />
            </svg>
            <span class="text-sm text-red-800">{@error_message}</span>
          </div>
        </div>
      <% end %>
      
    <!-- Messages Area -->
      <div class="flex-1 overflow-y-auto p-6 space-y-4" id="messages" phx-hook="ScrollToBottom">
        <%= for message <- @messages do %>
          <.render_message message={message} />
        <% end %>
        
    <!-- Current Streaming Response -->
        <%= if @streaming and @current_response != "" do %>
          <div class="flex items-start space-x-3">
            <div class="w-8 h-8 bg-blue-100 dark:bg-blue-900 rounded-full flex items-center justify-center">
              <svg class="w-4 h-4 text-blue-600 dark:text-blue-400" fill="currentColor" viewBox="0 0 20 20">
                <path d="M2 5a2 2 0 012-2h7a2 2 0 012 2v4a2 2 0 01-2 2H9l-3 3v-3H4a2 2 0 01-2-2V5z" />
              </svg>
            </div>
            <div class="flex-1 bg-gray-50 dark:bg-gray-800 rounded-lg p-4">
              <div class="flex items-center mb-2">
                <span class="font-medium text-gray-900 dark:text-white">Assistant</span>
                <span class="ml-2 text-xs text-gray-500 dark:text-gray-400">
                  {@selected_provider} • streaming...
                </span>
              </div>
              <div class="prose prose-sm dark:prose-invert max-w-none">
                {@current_response}
                <span class="animate-pulse">▊</span>
              </div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Message Input -->
      <div class="border-t border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800 p-6">
        <form phx-submit="send_message" class="space-y-4">
          <div class="flex space-x-4">
            <div class="flex-1">
              <textarea
                id="message-input"
                name="message"
                phx-change="update_input"
                value={@current_input}
                placeholder="Type your message... (Cmd+Enter to send)"
                rows="3"
                disabled={@streaming}
                class={"w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:border-blue-500 focus:ring-blue-500 #{if @streaming, do: "opacity-50 cursor-not-allowed", else: ""}"}
                phx-hook="SubmitOnCmdEnter"
              ></textarea>
            </div>
            <div class="flex flex-col space-y-2">
              <button
                type="submit"
                disabled={@streaming or String.trim(@current_input) == ""}
                class={"px-6 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 #{if @streaming or String.trim(@current_input) == "", do: "opacity-50 cursor-not-allowed", else: "hover:bg-blue-700"}"}
              >
                <%= if @streaming do %>
                  <svg class="w-4 h-4 animate-spin" fill="none" viewBox="0 0 24 24">
                    <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4" />
                    <path
                      class="opacity-75"
                      fill="currentColor"
                      d="m4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                    />
                  </svg>
                <% else %>
                  Send
                <% end %>
              </button>
            </div>
          </div>
        </form>
      </div>
    </div>
    """
  end

  defp render_message(assigns) do
    ~H"""
    <div class="flex items-start space-x-3">
      <div class={"w-8 h-8 rounded-full flex items-center justify-center #{if @message.role == :user, do: "bg-gray-100 dark:bg-gray-700", else: "bg-blue-100 dark:bg-blue-900"}"}>
        <%= if @message.role == :user do %>
          <svg class="w-4 h-4 text-gray-600 dark:text-gray-400" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z" clip-rule="evenodd" />
          </svg>
        <% else %>
          <svg class="w-4 h-4 text-blue-600 dark:text-blue-400" fill="currentColor" viewBox="0 0 20 20">
            <path d="M2 5a2 2 0 012-2h7a2 2 0 012 2v4a2 2 0 01-2 2H9l-3 3v-3H4a2 2 0 01-2-2V5z" />
          </svg>
        <% end %>
      </div>
      <div class="flex-1">
        <div class="flex items-center mb-2">
          <span class="font-medium text-gray-900 dark:text-white">
            {if @message.role == :user, do: "You", else: "Assistant"}
          </span>
          <span class="ml-2 text-xs text-gray-500 dark:text-gray-400">
            {format_timestamp(@message.timestamp)}
            <%= if @message.role == :assistant do %>
              • {@message.provider} • {@message.model}
            <% end %>
          </span>
        </div>
        <div class={"rounded-lg p-4 #{if @message.role == :user, do: "bg-gray-50 dark:bg-gray-800", else: "bg-blue-50 dark:bg-blue-900/20"}"}>
          <div class="prose prose-sm dark:prose-invert max-w-none whitespace-pre-wrap">
            {@message.content}
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp format_timestamp(timestamp) do
    Calendar.strftime(timestamp, "%H:%M:%S")
  end
end
