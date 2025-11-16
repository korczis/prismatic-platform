defmodule PrismaticWeb.Live.LLM.StreamingResponseComponent do
  @moduledoc """
  A LiveView component for displaying streaming LLM responses.

  Features:
  * Real-time token accumulation as they arrive
  * Typing indicator during streaming
  * Stream completion state
  * Error handling with user-friendly messages
  * Cancel stream option
  * Markdown rendering support

  ## Usage

      <.live_component
        module={PrismaticWeb.Live.LLM.StreamingResponseComponent}
        id="stream-response"
        content={@streaming_content}
        streaming?={@is_streaming}
        error={@stream_error}
      />
  """

  use PrismaticWeb, :live_component

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div id={@id} class="streaming-response-container">
      <div :if={@error} class="alert alert-error mb-4">
        <.icon name="hero-exclamation-triangle" class="w-5 h-5" />
        <span>{@error}</span>
      </div>

      <div :if={!@error} class="response-content prose dark:prose-invert max-w-none">
        <%= if @content && @content != "" do %>
          <div
            class="markdown-content"
            phx-hook="MarkdownRenderer"
            id={"markdown-#{@id}"}
            data-content={@content}
          >
            {@content}
          </div>
        <% end %>

        <div :if={@streaming?} class="typing-indicator">
          <span class="dot"></span>
          <span class="dot"></span>
          <span class="dot"></span>
        </div>
      </div>

      <div :if={@streaming?} class="stream-controls mt-4">
        <button
          type="button"
          phx-click="cancel_stream"
          phx-target={@myself}
          class="inline-flex items-center px-3 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-gray-200 dark:border-gray-600 dark:hover:bg-gray-600"
        >
          <.icon name="hero-x-mark" class="w-4 h-4 mr-1" /> Cancel
        </button>
      </div>

      <div :if={!@streaming? && @content && @content != ""} class="completion-indicator">
        <.icon name="hero-check-circle" class="w-4 h-4 text-green-500" />
        <span class="text-sm text-gray-600 dark:text-gray-400">Complete</span>
      </div>
    </div>
    """
  end

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:content, fn -> "" end)
     |> assign_new(:streaming?, fn -> false end)
     |> assign_new(:error, fn -> nil end)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_stream", _params, socket) do
    # Send cancel event to parent LiveView
    send(self(), {:cancel_stream, socket.assigns.id})
    {:noreply, assign(socket, streaming?: false)}
  end
end
