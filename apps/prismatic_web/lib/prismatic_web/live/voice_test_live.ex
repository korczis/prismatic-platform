defmodule PrismaticWeb.VoiceTestLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to session events if needed
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "audio_sessions")
    end

    socket =
      socket
      |> assign(:recording, false)
      |> assign(:transcriptions, [])
      |> assign(:session_stats, nil)
      |> assign(:error, nil)
      |> assign(:user_id, get_user_id(socket))
      |> assign(:audio_level, 0.0)
      |> assign(:is_speaking, false)

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_recording", _params, socket) do
    Logger.info("Starting voice recording for user: #{socket.assigns.user_id}")

    socket =
      socket
      |> assign(:recording, true)
      |> assign(:error, nil)
      |> push_event("start_audio_stream", %{user_id: socket.assigns.user_id})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_recording", _params, socket) do
    Logger.info("Stopping voice recording for user: #{socket.assigns.user_id}")

    socket =
      socket
      |> assign(:recording, false)
      |> push_event("stop_audio_stream", %{})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_transcriptions", _params, socket) do
    {:noreply, assign(socket, :transcriptions, [])}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("transcription_received", transcription, socket) do
    Logger.info("Transcription received: #{Map.get(transcription, "text")}")

    new_transcription = %{
      id: System.unique_integer([:positive]),
      text: Map.get(transcription, "text"),
      confidence: Map.get(transcription, "confidence"),
      provider: Map.get(transcription, "provider"),
      latency_ms: Map.get(transcription, "latency_ms"),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    transcriptions = [new_transcription | socket.assigns.transcriptions]

    {:noreply, assign(socket, :transcriptions, transcriptions)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("audio_error", %{"error" => error}, socket) do
    Logger.error("Audio error: #{inspect(error)}")

    socket =
      socket
      |> assign(:recording, false)
      |> assign(:error, error)
      |> push_event("stop_audio_stream", %{})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("session_stats", stats, socket) do
    {:noreply, assign(socket, :session_stats, stats)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("audio_level", %{"level" => level}, socket) do
    {:noreply, assign(socket, :audio_level, level)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("speaking_start", _params, socket) do
    {:noreply, assign(socket, :is_speaking, true)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("speaking_stop", _params, socket) do
    {:noreply, assign(socket, :is_speaking, false)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8 max-w-6xl" phx-hook="VoiceTest" id="voice-test-container">
      <div class="mb-8">
        <h1 class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
          Voice to Text Demo
        </h1>
        <p class="text-gray-600 dark:text-gray-400">
          Real-time speech-to-text transcription using AI providers
        </p>
      </div>

      <%= if @error do %>
        <div class="mb-6 p-4 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg">
          <div class="flex items-center">
            <svg
              class="w-5 h-5 text-red-600 dark:text-red-400 mr-2"
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                clip-rule="evenodd"
              />
            </svg>
            <span class="text-red-800 dark:text-red-200 font-medium">
              Error: {@error}
            </span>
          </div>
        </div>
      <% end %>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <%!-- Control Panel --%>
        <div class="lg:col-span-1">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Controls
            </h2>

            <%!-- Recording Button --%>
            <div class="mb-6">
              <%= if @recording do %>
                <button
                  phx-click="stop_recording"
                  class="w-full px-6 py-4 bg-red-600 hover:bg-red-700 text-white font-semibold rounded-lg transition-colors duration-200 flex items-center justify-center"
                >
                  <svg class="w-6 h-6 mr-2 animate-pulse" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 18a8 8 0 100-16 8 8 0 000 16zM8 7a1 1 0 00-1 1v4a1 1 0 001 1h4a1 1 0 001-1V8a1 1 0 00-1-1H8z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Stop Recording
                </button>
                <p class="mt-2 text-sm text-gray-600 dark:text-gray-400 text-center">
                  Recording in progress...
                </p>
              <% else %>
                <button
                  phx-click="start_recording"
                  class="w-full px-6 py-4 bg-blue-600 hover:bg-blue-700 text-white font-semibold rounded-lg transition-colors duration-200 flex items-center justify-center"
                >
                  <svg class="w-6 h-6 mr-2" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M7 4a3 3 0 016 0v4a3 3 0 11-6 0V4zm4 10.93A7.001 7.001 0 0017 8a1 1 0 10-2 0A5 5 0 015 8a1 1 0 00-2 0 7.001 7.001 0 006 6.93V17H6a1 1 0 100 2h8a1 1 0 100-2h-3v-2.07z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Start Recording
                </button>
                <p class="mt-2 text-sm text-gray-600 dark:text-gray-400 text-center">
                  Click to start voice recording
                </p>
              <% end %>
            </div>

            <%= if length(@transcriptions) > 0 do %>
              <button
                phx-click="clear_transcriptions"
                class="w-full px-4 py-2 bg-gray-200 hover:bg-gray-300 dark:bg-gray-700 dark:hover:bg-gray-600 text-gray-800 dark:text-gray-200 font-medium rounded-lg transition-colors duration-200"
              >
                Clear Transcriptions
              </button>
            <% end %>

            <%= if @session_stats do %>
              <div class="mt-6 pt-6 border-t border-gray-200 dark:border-gray-700">
                <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-3">
                  Session Statistics
                </h3>
                <div class="space-y-2 text-sm">
                  <div class="flex justify-between">
                    <span class="text-gray-600 dark:text-gray-400">Uptime:</span>
                    <span class="font-medium text-gray-900 dark:text-white">
                      {format_duration(Map.get(@session_stats, "uptime_ms"))}
                    </span>
                  </div>
                  <div class="flex justify-between">
                    <span class="text-gray-600 dark:text-gray-400">Chunks processed:</span>
                    <span class="font-medium text-gray-900 dark:text-white">
                      {Map.get(@session_stats, "total_chunks")}
                    </span>
                  </div>
                  <div class="flex justify-between">
                    <span class="text-gray-600 dark:text-gray-400">Buffer size:</span>
                    <span class="font-medium text-gray-900 dark:text-white">
                      {format_bytes(Map.get(@session_stats, "buffer_size"))}
                    </span>
                  </div>
                </div>
              </div>
            <% end %>

            <%!-- Audio Visualization --%>
            <%= if @recording do %>
              <div class="mt-6 pt-6 border-t border-gray-200 dark:border-gray-700">
                <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-2">
                  Audio Levels
                </h3>

                <%!-- Waveform Canvas --%>
                <div
                  class="bg-gray-900 dark:bg-gray-950 rounded-lg overflow-hidden mb-3"
                  style="height: 120px;"
                >
                  <canvas id="waveform-canvas" phx-update="ignore"></canvas>
                </div>

                <%!-- Level Meter --%>
                <div class="space-y-2">
                  <div class="flex items-center justify-between text-xs text-gray-600 dark:text-gray-400">
                    <span>Volume</span>
                    <span>{round(@audio_level * 100)}%</span>
                  </div>
                  <div class="h-2 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden">
                    <div
                      class={[
                        "h-full transition-all duration-100 rounded-full",
                        if(@is_speaking, do: "bg-green-500", else: "bg-blue-500")
                      ]}
                      style={"width: #{@audio_level * 100}%"}
                    >
                    </div>
                  </div>

                  <%!-- Speaking Indicator --%>
                  <div class="flex items-center justify-center">
                    <%= if @is_speaking do %>
                      <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                        <span class="w-2 h-2 mr-2 bg-green-500 rounded-full animate-pulse"></span> Speaking
                      </span>
                    <% else %>
                      <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-gray-100 text-gray-600 dark:bg-gray-800 dark:text-gray-400">
                        <span class="w-2 h-2 mr-2 bg-gray-400 rounded-full"></span> Listening
                      </span>
                    <% end %>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        </div>

        <%!-- Transcriptions Panel --%>
        <div class="lg:col-span-2">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Transcriptions
              <%= if length(@transcriptions) > 0 do %>
                <span class="ml-2 text-sm font-normal text-gray-500 dark:text-gray-400">
                  ({length(@transcriptions)} results)
                </span>
              <% end %>
            </h2>

            <%= if length(@transcriptions) == 0 do %>
              <div class="text-center py-12">
                <svg
                  class="w-16 h-16 mx-auto text-gray-400 dark:text-gray-600 mb-4"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 11a7 7 0 01-7 7m0 0a7 7 0 01-7-7m7 7v4m0 0H8m4 0h4m-4-8a3 3 0 01-3-3V5a3 3 0 116 0v6a3 3 0 01-3 3z"
                  />
                </svg>
                <p class="text-gray-500 dark:text-gray-400">
                  No transcriptions yet. Start recording to see results.
                </p>
              </div>
            <% else %>
              <div class="space-y-4 max-h-[600px] overflow-y-auto">
                <%= for transcription <- @transcriptions do %>
                  <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4 hover:bg-gray-50 dark:hover:bg-gray-700/50 transition-colors">
                    <div class="flex items-start justify-between mb-2">
                      <div class="flex items-center space-x-2">
                        <span class={[
                          "px-2 py-1 text-xs font-medium rounded",
                          provider_badge_class(transcription.provider)
                        ]}>
                          {provider_name(transcription.provider)}
                        </span>
                        <span class="text-xs text-gray-500 dark:text-gray-400">
                          {Calendar.strftime(transcription.timestamp, "%H:%M:%S")}
                        </span>
                      </div>
                      <div class="flex items-center space-x-3 text-xs text-gray-500 dark:text-gray-400">
                        <span title="Confidence">
                          {round(transcription.confidence * 100)}%
                        </span>
                        <span title="Latency">
                          {transcription.latency_ms}ms
                        </span>
                      </div>
                    </div>
                    <p class="text-gray-900 dark:text-white">
                      {transcription.text}
                    </p>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp get_user_id(socket) do
    case Map.get(socket.assigns, :current_user) do
      %{id: id} -> to_string(id)
      _ -> "anonymous_#{:rand.uniform(1000)}"
    end
  end

  defp format_duration(ms) when is_integer(ms) do
    seconds = div(ms, 1000)
    minutes = div(seconds, 60)
    remaining_seconds = rem(seconds, 60)

    if minutes > 0 do
      "#{minutes}m #{remaining_seconds}s"
    else
      "#{seconds}s"
    end
  end

  defp format_duration(_), do: "0s"

  defp format_bytes(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_000_000 -> "#{Float.round(bytes / 1_000_000, 2)} MB"
      bytes >= 1_000 -> "#{Float.round(bytes / 1_000, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_bytes(_), do: "0 B"

  defp provider_name(:deepgram), do: "Deepgram"
  defp provider_name(:assembly_ai), do: "AssemblyAI"
  defp provider_name(:whisper_local), do: "Whisper"
  defp provider_name(provider) when is_binary(provider), do: provider
  defp provider_name(provider), do: to_string(provider)

  defp provider_badge_class(:deepgram), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
  defp provider_badge_class(:assembly_ai), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp provider_badge_class(:whisper_local), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200"
  defp provider_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
end
