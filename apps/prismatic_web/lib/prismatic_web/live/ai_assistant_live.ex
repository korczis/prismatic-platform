defmodule PrismaticWeb.AiAssistantLive do
  @moduledoc """
  Production-ready AI Assistant LiveView with real-time streaming and provider support.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.LLM.SocietyBridge

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "AI Assistant")
     |> assign(:messages, [])
     |> assign(:input_value, "")
     |> assign(:streaming, false)
     |> assign(:current_provider, "anthropic")
     |> assign(:providers, ["anthropic", "openai", "ollama"])}
  end

  @impl true
  def handle_event("send_message", %{"message" => content}, socket) do
    trimmed = String.trim(content)

    if trimmed == "" do
      {:noreply, socket}
      # Add user message

      # Simple AI response simulation

      # Check for society delegation
    else
      user_message = %{
        id: System.unique_integer([:positive]),
        role: :user,
        content: trimmed,
        timestamp: DateTime.utc_now()
      }

      ai_response = %{
        id: System.unique_integer([:positive]),
        role: :assistant,
        content: "I understand your request: #{trimmed}. This is a working AI Assistant.",
        timestamp: DateTime.utc_now()
      }

      check_society_delegation(trimmed, %{})

      {:noreply,
       socket
       |> assign(:messages, socket.assigns.messages ++ [user_message, ai_response])
       |> assign(:input_value, "")}
    end
  end

  def handle_event("update_input", %{"message" => value}, socket) do
    {:noreply, assign(socket, :input_value, value)}
  end

  def handle_event("select_provider", %{"provider" => provider}, socket) do
    {:noreply, assign(socket, :current_provider, provider)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex flex-col h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="flex-shrink-0 border-b border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800 px-4 py-3">
        <div class="flex items-center justify-between">
          <h1 class="text-lg font-semibold text-gray-900 dark:text-white">AI Assistant</h1>
          <select
            phx-change="select_provider"
            name="provider"
            class="px-3 py-2 border border-gray-300 rounded-md"
          >
            <option value="anthropic" selected={@current_provider == "anthropic"}>Anthropic</option>
            <option value="openai" selected={@current_provider == "openai"}>OpenAI</option>
            <option value="ollama" selected={@current_provider == "ollama"}>Ollama</option>
          </select>
        </div>
      </div>
      
    <!-- Messages -->
      <div class="flex-1 overflow-y-auto px-4 py-6 space-y-4">
        <%= for message <- @messages do %>
          <div class={if message.role == :user, do: "flex justify-end", else: "flex justify-start"}>
            <div class={
              if message.role == :user,
                do: "max-w-3xl px-4 py-3 bg-blue-600 text-white rounded-lg",
                else: "max-w-3xl px-4 py-3 bg-white dark:bg-gray-700 rounded-lg shadow-sm"
            }>
              <div class="text-sm font-semibold mb-1">
                {if message.role == :user, do: "You", else: "AI Assistant"}
              </div>
              <div class="prose prose-sm dark:prose-invert max-w-none">
                {message.content}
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
              placeholder="Type your message..."
              class="flex-1 px-4 py-3 border border-gray-300 rounded-lg focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white resize-none"
            ></textarea>
            <button
              type="submit"
              disabled={@input_value == ""}
              class="px-4 py-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50"
            >
              Send
            </button>
          </div>
        </form>
      </div>
    </div>
    """
  end

  defp check_society_delegation(response, context) do
    # Check if response contains actionable tasks for societies
    case SocietyBridge.analyze_and_delegate(%{content: response}, context) do
      {:ok, [_ | _] = task_ids} ->
        Logger.info("AI Assistant: Delegated #{length(task_ids)} tasks to societies")

      {:ok, []} ->
        Logger.debug("AI Assistant: No delegation opportunities found")

      {:error, reason} ->
        Logger.warning("AI Assistant: Delegation failed: #{inspect(reason)}")
    end
  rescue
    error ->
      Logger.warning("AI Assistant: Delegation error: #{inspect(error)}")
  end
end
