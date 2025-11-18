defmodule PrismaticWeb.Components.ChatInput do
  @moduledoc """
  Live component for chat input with support for:
  - Multi-line text input with auto-resize
  - File attachments and drag-and-drop
  - Tool selection and parameters
  - Send button with keyboard shortcuts
  - Input validation and real-time feedback
  """

  use PrismaticWeb, :live_component

  alias Phoenix.LiveView.Socket

  @impl true
  @spec mount(term()) :: term()
  def mount(socket) do
    {:ok,
     socket
     |> assign(:message, "")
     |> assign(:files, [])
     |> assign(:tools, [])
     |> assign(:show_advanced, false)
     |> assign(:temperature, 0.7)
     |> assign(:max_tokens, nil)
     |> assign(:sending, false)}
  end

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_message", %{"message" => message}, socket) do
    {:noreply, assign(socket, :message, message)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", params, socket) do
    message = String.trim(params["message"] || socket.assigns.message)

    if message != "" && socket.assigns.current_agent do
      # Send message to parent LiveView
      send(
        self(),
        {:send_message,
         %{
           content: message,
           files: socket.assigns.files,
           tools: socket.assigns.tools,
           temperature: socket.assigns.temperature,
           max_tokens: socket.assigns.max_tokens
         }}
      )

      {:noreply,
       socket
       |> assign(:message, "")
       |> assign(:files, [])
       |> assign(:sending, true)}
    else
      {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_advanced", _params, socket) do
    {:noreply, assign(socket, :show_advanced, !socket.assigns.show_advanced)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_temperature", %{"temperature" => temp}, socket) do
    case Float.parse(temp) do
      {value, ""} when value >= 0.0 and value <= 2.0 ->
        {:noreply, assign(socket, :temperature, value)}

      _ ->
        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_max_tokens", %{"max_tokens" => tokens}, socket) do
    case Integer.parse(tokens) do
      {value, ""} when value > 0 ->
        {:noreply, assign(socket, :max_tokens, value)}

      _ ->
        {:noreply, assign(socket, :max_tokens, nil)}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("remove_file", %{"file_id" => file_id}, socket) do
    files = Enum.reject(socket.assigns.files, &(&1.id == file_id))
    {:noreply, assign(socket, :files, files)}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("key_down", %{"key" => "Enter", "shiftKey" => false}, socket) do
    if socket.assigns.message && String.trim(socket.assigns.message) != "" do
      handle_event("send_message", %{}, socket)
    else
      {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("key_down", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="space-y-3">
      <!-- Advanced options (collapsible) -->
      <%= if @show_advanced do %>
        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3 space-y-3">
          <div class="flex items-center justify-between">
            <h4 class="text-sm font-medium text-gray-900 dark:text-white">Advanced Options</h4>
            <button
              type="button"
              phx-click="toggle_advanced"
              phx-target={@myself}
              class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
            >
              <.icon name="hero-chevron-up" class="w-4 h-4" />
            </button>
          </div>

          <div class="grid grid-cols-2 gap-3">
            <!-- Temperature -->
            <div>
              <label class="block text-xs font-medium text-gray-700 dark:text-gray-300 mb-1">
                Temperature
              </label>
              <input
                type="range"
                min="0"
                max="2"
                step="0.1"
                value={@temperature}
                phx-change="update_temperature"
                phx-target={@myself}
                class="w-full h-2 bg-gray-200 rounded-lg appearance-none cursor-pointer dark:bg-gray-600"
              />
              <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                {@temperature}
              </div>
            </div>
            
    <!-- Max Tokens -->
            <div>
              <label class="block text-xs font-medium text-gray-700 dark:text-gray-300 mb-1">
                Max Tokens
              </label>
              <input
                type="number"
                min="1"
                max="32000"
                value={@max_tokens}
                placeholder="Auto"
                phx-change="update_max_tokens"
                phx-target={@myself}
                class="w-full px-2 py-1 text-xs border border-gray-300 rounded focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-600 dark:border-gray-500 dark:placeholder-gray-400 dark:text-white"
              />
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- File attachments -->
      <%= if length(@files) > 0 do %>
        <div class="flex flex-wrap gap-2">
          <%= for file <- @files do %>
            <div class="flex items-center space-x-2 bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 px-3 py-1 rounded-full text-sm">
              <.icon name="hero-document" class="w-4 h-4" />
              <span>{file.name}</span>
              <button
                type="button"
                phx-click="remove_file"
                phx-value-file-id={file.id}
                phx-target={@myself}
                class="text-blue-600 hover:text-blue-800 dark:text-blue-300 dark:hover:text-blue-100"
              >
                <.icon name="hero-x-mark" class="w-3 h-3" />
              </button>
            </div>
          <% end %>
        </div>
      <% end %>
      
    <!-- Main input area -->
      <div class="relative">
        <form phx-submit="send_message" phx-target={@myself}>
          <div class="flex items-end space-x-3">
            <!-- Text input -->
            <div class="flex-1 relative">
              <textarea
                id="chat-input-textarea"
                name="message"
                value={@message}
                phx-change="update_message"
                phx-keydown="key_down"
                phx-target={@myself}
                placeholder={
                  if @current_agent do
                    "Message #{@current_agent.name}..."
                  else
                    "Select an agent to start chatting..."
                  end
                }
                disabled={!@current_agent || @sending}
                rows="1"
                class="w-full px-4 py-3 pr-12 border border-gray-300 rounded-lg resize-none focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white disabled:opacity-50 disabled:cursor-not-allowed"
                style="min-height: 48px; max-height: 200px;"
                phx-hook="AutoResize"
              ></textarea>
              
    <!-- Advanced options toggle -->
              <button
                type="button"
                phx-click="toggle_advanced"
                phx-target={@myself}
                class="absolute right-2 top-2 p-1 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
                title="Advanced options"
              >
                <%= if @show_advanced do %>
                  <.icon name="hero-chevron-up" class="w-4 h-4" />
                <% else %>
                  <.icon name="hero-cog-6-tooth" class="w-4 h-4" />
                <% end %>
              </button>
            </div>
            
    <!-- Send button -->
            <button
              type="submit"
              disabled={!@current_agent || @sending || String.trim(@message) == ""}
              class="flex-shrink-0 inline-flex items-center px-4 py-3 border border-transparent text-sm font-medium rounded-lg text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed"
            >
              <%= if @sending do %>
                <.icon name="hero-arrow-path" class="w-4 h-4 animate-spin" />
              <% else %>
                <.icon name="hero-paper-airplane" class="w-4 h-4" />
              <% end %>
            </button>
          </div>
        </form>
        
    <!-- Drag and drop area overlay -->
        <div
          class="absolute inset-0 border-2 border-dashed border-blue-300 bg-blue-50 bg-opacity-50 rounded-lg flex items-center justify-center opacity-0 pointer-events-none transition-opacity"
          phx-hook="FileDropZone"
          phx-target={@myself}
          id="file-drop-zone"
        >
          <div class="text-center">
            <.icon name="hero-cloud-arrow-up" class="w-8 h-8 text-blue-400 mx-auto mb-2" />
            <p class="text-sm text-blue-600 font-medium">Drop files to attach</p>
          </div>
        </div>
      </div>
      
    <!-- Input hints -->
      <div class="text-xs text-gray-500 dark:text-gray-400 space-y-1">
        <p>
          Press <kbd class="px-2 py-0.5 bg-gray-100 dark:bg-gray-700 rounded border">Enter</kbd>
          to send, <kbd class="px-2 py-0.5 bg-gray-100 dark:bg-gray-700 rounded border">Shift+Enter</kbd>
          for new line
        </p>
        <%= if !@current_agent do %>
          <p class="text-yellow-600 dark:text-yellow-400">
            Select an agent from the sidebar to start chatting
          </p>
        <% end %>
      </div>
    </div>
    """
  end
end
