defmodule PrismaticWeb.VoiceTestLive do
  @moduledoc """
  Test page for Voice I/O Gateway functionality.

  Demonstrates:
  - VoiceIO LiveView Hook integration
  - AudioChannel connection
  - PTT recording and waveform visualization
  - Mock transcript display
  - Auto-send functionality

  ## Usage

  Navigate to `/voice-test` to test voice input/output.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Components.VoiceIOComponent

  @impl true
  def mount(_params, _session, socket) do
    # Generate unique voice session ID
    session_id = generate_session_id()

    {:ok,
     socket
     |> assign(:page_title, "Voice I/O Test")
     |> assign(:voice_session_id, session_id)
     |> assign(:current_channel, "#test-channel")
     |> assign(:auto_send, true)
     |> assign(:messages, [])}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900 py-8">
      <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Header -->
        <div class="mb-8">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-2">
            Voice I/O Test
          </h1>
          <p class="text-gray-600 dark:text-gray-400">
            Test voice input and output functionality with mock STT/TTS.
          </p>
        </div>

        <!-- Status Panel -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6 mb-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Status</h2>
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div>
              <p class="text-sm text-gray-500 dark:text-gray-400">Session ID</p>
              <p class="font-mono text-xs text-gray-900 dark:text-white break-all">
                {@voice_session_id}
              </p>
            </div>
            <div>
              <p class="text-sm text-gray-500 dark:text-gray-400">Channel</p>
              <p class="font-medium text-gray-900 dark:text-white">{@current_channel}</p>
            </div>
            <div>
              <p class="text-sm text-gray-500 dark:text-gray-400">Auto-send</p>
              <p class="font-medium text-gray-900 dark:text-white">
                {@auto_send && "Enabled" || "Disabled"}
              </p>
            </div>
          </div>
        </div>

        <!-- Voice I/O Component -->
        <div class="mb-6">
          <VoiceIOComponent.voice_io
            session_id={@voice_session_id}
            current_channel={@current_channel}
            auto_send={@auto_send}
          />
        </div>

        <!-- Instructions -->
        <div class="bg-blue-50 dark:bg-blue-900/20 rounded-lg p-6 mb-6">
          <h2 class="text-lg font-semibold text-blue-900 dark:text-blue-300 mb-3">
            How to Test
          </h2>
          <ol class="space-y-2 text-sm text-blue-800 dark:text-blue-200">
            <li class="flex items-start gap-2">
              <span class="font-bold">1.</span>
              <span>
                <strong>Grant microphone permission</strong>
                when prompted by your browser
              </span>
            </li>
            <li class="flex items-start gap-2">
              <span class="font-bold">2.</span>
              <span>
                <strong>Press and hold</strong>
                the blue microphone button to start recording
              </span>
            </li>
            <li class="flex items-start gap-2">
              <span class="font-bold">3.</span>
              <span>
                <strong>Speak clearly</strong>
                - watch the waveform visualization
              </span>
            </li>
            <li class="flex items-start gap-2">
              <span class="font-bold">4.</span>
              <span>
                <strong>Release the button</strong>
                to stop recording
              </span>
            </li>
            <li class="flex items-start gap-2">
              <span class="font-bold">5.</span>
              <span>
                <strong>Mock transcript</strong>
                will appear in ~500ms (Phase 1: no real STT yet)
              </span>
            </li>
          </ol>
        </div>

        <!-- Messages Log -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Messages Log
          </h2>

          <%= if Enum.empty?(@messages) do %>
            <p class="text-gray-500 dark:text-gray-400 text-sm italic">
              No messages yet. Try recording some audio!
            </p>
          <% else %>
            <div class="space-y-3">
              <%= for msg <- Enum.reverse(@messages) do %>
                <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
                  <div class="flex items-start justify-between mb-2">
                    <span class="text-xs font-medium text-gray-500 dark:text-gray-400">
                      {msg.timestamp}
                    </span>
                    <span class="text-xs px-2 py-1 bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 rounded">
                      {msg.channel}
                    </span>
                  </div>
                  <p class="text-sm text-gray-900 dark:text-white">{msg.text}</p>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>

        <!-- Debug Info (Dev Only) -->
        <%= if Application.get_env(:prismatic_web, :env) == :dev do %>
          <div class="mt-6 bg-gray-100 dark:bg-gray-800 rounded-lg p-4 border border-gray-300 dark:border-gray-600">
            <h3 class="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-2">
              Debug Info (Dev Mode)
            </h3>
            <pre class="text-xs text-gray-600 dark:text-gray-400 overflow-auto"><code><%= inspect(@assigns, pretty: true) %></code></pre>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("voice_send_message", %{"channel" => channel, "text" => text}, socket) do
    # Log the message
    message = %{
      timestamp: DateTime.utc_now() |> DateTime.to_string(),
      channel: channel,
      text: text
    }

    {:noreply, assign(socket, :messages, [message | socket.assigns.messages])}
  end

  @impl true
  def handle_event("voice_error", %{"message" => message}, socket) do
    # Log error as message
    error_msg = %{
      timestamp: DateTime.utc_now() |> DateTime.to_string(),
      channel: "ERROR",
      text: "⚠️ #{message}"
    }

    {:noreply, assign(socket, :messages, [error_msg | socket.assigns.messages])}
  end

  @impl true
  def handle_event("clear_transcript", _params, socket) do
    # No-op - handled client-side
    {:noreply, socket}
  end

  # Private helpers

  defp generate_session_id do
    "voice_test_#{:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)}"
  end
end
