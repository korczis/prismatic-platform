defmodule PrismaticWeb.AudioTranscriptionLive do
  @moduledoc """
  Real-time audio transcription LiveView interface.

  Provides browser-based microphone capture with WebSocket streaming to the
  PrismaticAudio STT pipeline. Supports provider selection (Deepgram, AssemblyAI,
  WhisperLocal), real-time waveform visualization, and live transcription display.

  ## Features

  - Browser microphone access via MediaRecorder API
  - 500ms audio chunk streaming over Phoenix Channel
  - Real-time waveform canvas visualization and VU meter
  - Provider selection with health status indicators
  - Connection, recording, and processing state management
  - Session statistics (uptime, chunks, buffer, latency)
  - Transcript history with confidence scores and provider tags
  - Language selection for STT configuration
  - Export transcript as plain text
  """
  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  require Logger

  @providers [:deepgram, :assembly_ai, :whisper_local]
  @languages [
    {"English", "en"},
    {"Czech", "cs"},
    {"German", "de"},
    {"French", "fr"},
    {"Spanish", "es"},
    {"Polish", "pl"},
    {"Slovak", "sk"}
  ]

  # ============================================================================
  # Lifecycle
  # ============================================================================

  @impl true
  @spec mount(map(), map(), Socket.t()) ::
          {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "audio_sessions")
    end

    socket =
      socket
      |> assign(:page_title, "Live Transcription")
      |> assign(:recording, false)
      |> assign(:connected_to_channel, false)
      |> assign(:processing, false)
      |> assign(:transcriptions, [])
      |> assign(:current_partial, nil)
      |> assign(:error, nil)
      |> assign(:user_id, get_user_id(socket))
      |> assign(:audio_level, 0.0)
      |> assign(:is_speaking, false)
      |> assign(:selected_provider, :deepgram)
      |> assign(:selected_language, "en")
      |> assign(:providers, @providers)
      |> assign(:languages, @languages)
      |> assign(:session_stats, nil)
      |> assign(:connection_state, :disconnected)
      |> assign(:total_words, 0)
      |> assign(:avg_confidence, 0.0)
      |> assign(:avg_latency_ms, 0)
      |> assign(:session_start_time, nil)

    {:ok, socket}
  end

  # ============================================================================
  # Events - Recording Controls
  # ============================================================================

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_event("start_recording", _params, socket) do
    Logger.info("[AudioTranscriptionLive] Starting recording for user: #{socket.assigns.user_id}")

    socket =
      socket
      |> assign(:recording, true)
      |> assign(:error, nil)
      |> assign(:connection_state, :connecting)
      |> assign(:session_start_time, DateTime.utc_now())
      |> push_event("start_live_transcription", %{
        user_id: socket.assigns.user_id,
        provider: to_string(socket.assigns.selected_provider),
        language: socket.assigns.selected_language
      })

    {:noreply, socket}
  end

  def handle_event("stop_recording", _params, socket) do
    Logger.info("[AudioTranscriptionLive] Stopping recording for user: #{socket.assigns.user_id}")

    socket =
      socket
      |> assign(:recording, false)
      |> assign(:processing, false)
      |> assign(:connection_state, :disconnected)
      |> assign(:connected_to_channel, false)
      |> assign(:audio_level, 0.0)
      |> assign(:is_speaking, false)
      |> assign(:current_partial, nil)
      |> assign(:session_stats, nil)
      |> push_event("stop_live_transcription", %{})

    {:noreply, socket}
  end

  # ============================================================================
  # Events - Configuration
  # ============================================================================

  def handle_event("select_provider", %{"provider" => provider}, socket) do
    provider_atom = String.to_existing_atom(provider)

    if provider_atom in @providers do
      socket =
        socket
        |> assign(:selected_provider, provider_atom)
        |> push_event("update_provider", %{provider: provider})

      {:noreply, socket}
    else
      {:noreply, assign(socket, :error, "Unknown provider: #{provider}")}
    end
  end

  def handle_event("select_language", %{"language" => language}, socket) do
    socket =
      socket
      |> assign(:selected_language, language)
      |> push_event("update_language", %{language: language})

    {:noreply, socket}
  end

  # ============================================================================
  # Events - Transcription Data
  # ============================================================================

  def handle_event("transcription_result", params, socket) do
    text = Map.get(params, "text", "")

    if String.trim(text) == "" do
      {:noreply, socket}
    else
      new_transcription = %{
        id: System.unique_integer([:positive]),
        text: text,
        confidence: Map.get(params, "confidence", 0.0),
        provider: parse_provider(Map.get(params, "provider")),
        latency_ms: Map.get(params, "latency_ms", 0),
        language: Map.get(params, "language", socket.assigns.selected_language),
        is_final: Map.get(params, "is_final", true),
        word_count: text |> String.split() |> length(),
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      transcriptions = [new_transcription | socket.assigns.transcriptions]

      socket =
        socket
        |> assign(:transcriptions, transcriptions)
        |> assign(:current_partial, nil)
        |> assign(:processing, false)
        |> update_aggregate_stats(new_transcription)

      {:noreply, socket}
    end
  end

  def handle_event("partial_transcription", %{"text" => text}, socket) do
    socket =
      socket
      |> assign(:current_partial, text)
      |> assign(:processing, true)

    {:noreply, socket}
  end

  # ============================================================================
  # Events - Channel State
  # ============================================================================

  def handle_event("channel_joined", _params, socket) do
    socket =
      socket
      |> assign(:connected_to_channel, true)
      |> assign(:connection_state, :connected)

    {:noreply, socket}
  end

  def handle_event("channel_error", %{"error" => error}, socket) do
    Logger.error("[AudioTranscriptionLive] Channel error: #{inspect(error)}")

    socket =
      socket
      |> assign(:error, error)
      |> assign(:connection_state, :error)

    {:noreply, socket}
  end

  def handle_event("audio_error", %{"error" => error}, socket) do
    Logger.error("[AudioTranscriptionLive] Audio error: #{inspect(error)}")

    socket =
      socket
      |> assign(:recording, false)
      |> assign(:error, error)
      |> assign(:connection_state, :error)
      |> push_event("stop_live_transcription", %{})

    {:noreply, socket}
  end

  # ============================================================================
  # Events - Audio Visualization
  # ============================================================================

  def handle_event("audio_level", %{"level" => level}, socket) do
    {:noreply, assign(socket, :audio_level, level)}
  end

  def handle_event("speaking_start", _params, socket) do
    {:noreply, assign(socket, :is_speaking, true)}
  end

  def handle_event("speaking_stop", _params, socket) do
    {:noreply, assign(socket, :is_speaking, false)}
  end

  # ============================================================================
  # Events - Session Stats
  # ============================================================================

  def handle_event("session_stats", stats, socket) do
    {:noreply, assign(socket, :session_stats, stats)}
  end

  # ============================================================================
  # Events - UI Actions
  # ============================================================================

  def handle_event("clear_error", _params, socket) do
    {:noreply, assign(socket, :error, nil)}
  end

  # ============================================================================
  # Events - Transcript Actions
  # ============================================================================

  def handle_event("clear_transcriptions", _params, socket) do
    socket =
      socket
      |> assign(:transcriptions, [])
      |> assign(:total_words, 0)
      |> assign(:avg_confidence, 0.0)
      |> assign(:avg_latency_ms, 0)

    {:noreply, socket}
  end

  def handle_event("export_transcript", _params, socket) do
    transcript_text =
      socket.assigns.transcriptions
      |> Enum.reverse()
      |> Enum.map_join("\n", fn t ->
        "[#{Calendar.strftime(t.timestamp, "%H:%M:%S")}] #{t.text}"
      end)

    {:noreply, push_event(socket, "download_transcript", %{text: transcript_text})}
  end

  # ============================================================================
  # Render
  # ============================================================================

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div
      class="min-h-screen bg-gray-50 dark:bg-gray-900"
      phx-hook="LiveTranscription"
      id="live-transcription-container"
    >
      <div class="container mx-auto px-4 py-6 max-w-7xl">
        <%!-- Header --%>
        <div class="mb-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                Live Transcription
              </h1>
              <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                Real-time speech-to-text with AI provider selection
              </p>
            </div>
            <.connection_badge state={@connection_state} />
          </div>
        </div>

        <%!-- Error Alert --%>
        <%= if @error do %>
          <div class="mb-4 p-4 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg flex items-center justify-between">
            <div class="flex items-center">
              <svg class="w-5 h-5 text-red-600 dark:text-red-400 mr-3 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-sm text-red-800 dark:text-red-200">{@error}</span>
            </div>
            <button
              phx-click={JS.push("clear_error")}
              class="text-red-600 dark:text-red-400 hover:text-red-800 dark:hover:text-red-200"
            >
              <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                  clip-rule="evenodd"
                />
              </svg>
            </button>
          </div>
        <% end %>

        <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
          <%!-- Left Panel: Controls --%>
          <div class="lg:col-span-1 space-y-4">
            <%!-- Recording Control --%>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-5">
              <h2 class="text-sm font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-4">
                Recording
              </h2>
              <.recording_button recording={@recording} />
            </div>

            <%!-- Provider Selection --%>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-5">
              <h2 class="text-sm font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-4">
                Provider
              </h2>
              <div class="space-y-2">
                <%= for provider <- @providers do %>
                  <button
                    phx-click="select_provider"
                    phx-value-provider={to_string(provider)}
                    disabled={@recording}
                    class={[
                      "w-full flex items-center justify-between px-3 py-2 rounded-lg text-sm font-medium transition-colors",
                      if(@selected_provider == provider,
                        do:
                          "bg-blue-100 dark:bg-blue-900/40 text-blue-800 dark:text-blue-200 ring-1 ring-blue-300 dark:ring-blue-700",
                        else:
                          "bg-gray-50 dark:bg-gray-700/50 text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700"
                      ),
                      if(@recording, do: "opacity-60 cursor-not-allowed", else: "cursor-pointer")
                    ]}
                  >
                    <div class="flex items-center">
                      <span class={[
                        "w-2 h-2 rounded-full mr-2",
                        provider_dot_class(provider, @selected_provider)
                      ]}>
                      </span>
                      {provider_display_name(provider)}
                    </div>
                    <%= if @selected_provider == provider do %>
                      <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                          clip-rule="evenodd"
                        />
                      </svg>
                    <% end %>
                  </button>
                <% end %>
              </div>
            </div>

            <%!-- Language Selection --%>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-5">
              <h2 class="text-sm font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-4">
                Language
              </h2>
              <select
                phx-change="select_language"
                name="language"
                disabled={@recording}
                class={[
                  "w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white text-sm focus:ring-blue-500 focus:border-blue-500",
                  if(@recording, do: "opacity-60 cursor-not-allowed", else: "")
                ]}
              >
                <%= for {name, code} <- @languages do %>
                  <option value={code} selected={code == @selected_language}>
                    {name}
                  </option>
                <% end %>
              </select>
            </div>

            <%!-- Audio Visualization --%>
            <%= if @recording do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-5">
                <h2 class="text-sm font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-3">
                  Audio
                </h2>

                <%!-- Waveform Canvas --%>
                <div class="bg-gray-900 rounded-lg overflow-hidden mb-3" style="height: 100px;">
                  <canvas id="live-waveform-canvas" phx-update="ignore"></canvas>
                </div>

                <%!-- Level Meter --%>
                <div class="space-y-2">
                  <div class="flex items-center justify-between text-xs text-gray-500 dark:text-gray-400">
                    <span>Level</span>
                    <span>{round(@audio_level * 100)}%</span>
                  </div>
                  <div class="h-1.5 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden">
                    <div
                      class={[
                        "h-full transition-all duration-75 rounded-full",
                        cond do
                          @audio_level > 0.5 -> "bg-red-500"
                          @is_speaking -> "bg-green-500"
                          true -> "bg-blue-500"
                        end
                      ]}
                      style={"width: #{min(@audio_level * 100, 100)}%"}
                    >
                    </div>
                  </div>

                  <%!-- Speaking Indicator --%>
                  <div class="flex items-center justify-center pt-1">
                    <%= if @is_speaking do %>
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900/40 dark:text-green-300">
                        <span class="w-1.5 h-1.5 mr-1.5 bg-green-500 rounded-full animate-pulse"></span> Speaking
                      </span>
                    <% else %>
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-500 dark:bg-gray-700 dark:text-gray-400">
                        <span class="w-1.5 h-1.5 mr-1.5 bg-gray-400 rounded-full"></span> Listening
                      </span>
                    <% end %>
                  </div>
                </div>
              </div>
            <% end %>

            <%!-- Session Stats --%>
            <%= if @session_stats do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-5">
                <h2 class="text-sm font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-3">
                  Session
                </h2>
                <dl class="space-y-2 text-sm">
                  <div class="flex justify-between">
                    <dt class="text-gray-500 dark:text-gray-400">Uptime</dt>
                    <dd class="font-medium text-gray-900 dark:text-white">
                      {format_duration(Map.get(@session_stats, "uptime_ms"))}
                    </dd>
                  </div>
                  <div class="flex justify-between">
                    <dt class="text-gray-500 dark:text-gray-400">Chunks</dt>
                    <dd class="font-medium text-gray-900 dark:text-white">
                      {Map.get(@session_stats, "total_chunks", 0)}
                    </dd>
                  </div>
                  <div class="flex justify-between">
                    <dt class="text-gray-500 dark:text-gray-400">Buffer</dt>
                    <dd class="font-medium text-gray-900 dark:text-white">
                      {format_bytes(Map.get(@session_stats, "buffer_size", 0))}
                    </dd>
                  </div>
                </dl>
              </div>
            <% end %>
          </div>

          <%!-- Right Panel: Transcriptions --%>
          <div class="lg:col-span-3">
            <%!-- Stats Bar --%>
            <div class="grid grid-cols-4 gap-4 mb-4">
              <.audio_stat_card label="Segments" value={length(@transcriptions)} />
              <.audio_stat_card label="Words" value={@total_words} />
              <.audio_stat_card
                label="Avg Confidence"
                value={"#{round(@avg_confidence * 100)}%"}
              />
              <.audio_stat_card
                label="Avg Latency"
                value={"#{@avg_latency_ms}ms"}
              />
            </div>

            <%!-- Transcript Panel --%>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
              <%!-- Panel Header --%>
              <div class="flex items-center justify-between px-5 py-3 border-b border-gray-200 dark:border-gray-700">
                <h2 class="text-sm font-semibold text-gray-900 dark:text-white">
                  Transcript
                  <%= if @transcriptions != [] do %>
                    <span class="ml-1 text-gray-400 font-normal">
                      ({length(@transcriptions)} segments)
                    </span>
                  <% end %>
                </h2>
                <div class="flex items-center space-x-2">
                  <%= if @transcriptions != [] do %>
                    <button
                      phx-click="export_transcript"
                      class="inline-flex items-center px-3 py-1.5 text-xs font-medium text-gray-700 dark:text-gray-300 bg-gray-100 dark:bg-gray-700 rounded-md hover:bg-gray-200 dark:hover:bg-gray-600 transition-colors"
                    >
                      <svg class="w-3.5 h-3.5 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                        />
                      </svg>
                      Export
                    </button>
                    <button
                      phx-click="clear_transcriptions"
                      class="inline-flex items-center px-3 py-1.5 text-xs font-medium text-red-700 dark:text-red-300 bg-red-50 dark:bg-red-900/30 rounded-md hover:bg-red-100 dark:hover:bg-red-900/50 transition-colors"
                    >
                      <svg class="w-3.5 h-3.5 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"
                        />
                      </svg>
                      Clear
                    </button>
                  <% end %>
                </div>
              </div>

              <%!-- Transcript Content --%>
              <div class="p-5" id="transcript-scroll-area" phx-update="ignore">
                <div id="transcript-content" class="space-y-3 max-h-[600px] overflow-y-auto scroll-smooth">
                  <%!-- Transcriptions are rendered by the JS hook for smooth scrolling --%>
                </div>
              </div>

              <%!-- Live rendering fallback for non-JS scenarios --%>
              <div class="p-5" id="transcript-fallback">
                <%= if @transcriptions == [] and @current_partial == nil do %>
                  <div class="text-center py-16">
                    <svg
                      class="w-12 h-12 mx-auto text-gray-300 dark:text-gray-600 mb-4"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="1.5"
                        d="M19 11a7 7 0 01-7 7m0 0a7 7 0 01-7-7m7 7v4m0 0H8m4 0h4m-4-8a3 3 0 01-3-3V5a3 3 0 116 0v6a3 3 0 01-3 3z"
                      />
                    </svg>
                    <p class="text-sm text-gray-500 dark:text-gray-400">
                      Press the record button to begin transcription
                    </p>
                  </div>
                <% else %>
                  <%!-- Current partial transcription --%>
                  <%= if @current_partial do %>
                    <div class="mb-3 p-3 bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg animate-pulse">
                      <p class="text-sm text-blue-800 dark:text-blue-200 italic">
                        {@current_partial}
                      </p>
                    </div>
                  <% end %>

                  <%!-- Final transcriptions --%>
                  <div class="space-y-3 max-h-[600px] overflow-y-auto">
                    <%= for transcription <- @transcriptions do %>
                      <.transcription_segment transcription={transcription} />
                    <% end %>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Function Components
  # ============================================================================

  defp connection_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-3 py-1 rounded-full text-xs font-medium",
      case @state do
        :connected -> "bg-green-100 text-green-800 dark:bg-green-900/40 dark:text-green-300"
        :connecting -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900/40 dark:text-yellow-300"
        :error -> "bg-red-100 text-red-800 dark:bg-red-900/40 dark:text-red-300"
        _ -> "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-400"
      end
    ]}>
      <span class={[
        "w-2 h-2 rounded-full mr-2",
        case @state do
          :connected -> "bg-green-500"
          :connecting -> "bg-yellow-500 animate-pulse"
          :error -> "bg-red-500"
          _ -> "bg-gray-400"
        end
      ]}>
      </span>
      {connection_state_label(@state)}
    </span>
    """
  end

  defp recording_button(assigns) do
    ~H"""
    <%= if @recording do %>
      <button
        phx-click="stop_recording"
        class="w-full group relative px-6 py-4 bg-red-600 hover:bg-red-700 text-white font-semibold rounded-lg transition-all duration-200 flex items-center justify-center shadow-lg shadow-red-600/25"
      >
        <span class="absolute -top-1 -right-1 w-3 h-3">
          <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-red-400 opacity-75"></span>
          <span class="relative inline-flex rounded-full h-3 w-3 bg-red-500"></span>
        </span>
        <svg class="w-5 h-5 mr-2" fill="currentColor" viewBox="0 0 20 20">
          <rect x="6" y="6" width="8" height="8" rx="1" />
        </svg>
        Stop Recording
      </button>
    <% else %>
      <button
        phx-click="start_recording"
        class="w-full px-6 py-4 bg-blue-600 hover:bg-blue-700 text-white font-semibold rounded-lg transition-all duration-200 flex items-center justify-center shadow-lg shadow-blue-600/25 hover:shadow-blue-600/40"
      >
        <svg class="w-5 h-5 mr-2" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M7 4a3 3 0 016 0v4a3 3 0 11-6 0V4zm4 10.93A7.001 7.001 0 0017 8a1 1 0 10-2 0A5 5 0 015 8a1 1 0 00-2 0 7.001 7.001 0 006 6.93V17H6a1 1 0 100 2h8a1 1 0 100-2h-3v-2.07z"
            clip-rule="evenodd"
          />
        </svg>
        Start Recording
      </button>
    <% end %>
    """
  end

  defp audio_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow px-4 py-3">
      <dt class="text-xs font-medium text-gray-500 dark:text-gray-400 truncate">
        {@label}
      </dt>
      <dd class="mt-1 text-lg font-semibold text-gray-900 dark:text-white">
        {@value}
      </dd>
    </div>
    """
  end

  defp transcription_segment(assigns) do
    ~H"""
    <div class="p-3 border border-gray-100 dark:border-gray-700 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-700/30 transition-colors">
      <div class="flex items-center justify-between mb-1.5">
        <div class="flex items-center space-x-2">
          <span class={[
            "px-1.5 py-0.5 text-xs font-medium rounded",
            provider_badge_class(@transcription.provider)
          ]}>
            {provider_display_name(@transcription.provider)}
          </span>
          <span class="text-xs text-gray-400 dark:text-gray-500">
            {Calendar.strftime(@transcription.timestamp, "%H:%M:%S")}
          </span>
        </div>
        <div class="flex items-center space-x-3 text-xs text-gray-400 dark:text-gray-500">
          <span title="Confidence">{round(@transcription.confidence * 100)}%</span>
          <span title="Latency">{@transcription.latency_ms}ms</span>
        </div>
      </div>
      <p class="text-sm text-gray-900 dark:text-white leading-relaxed">
        {@transcription.text}
      </p>
    </div>
    """
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp get_user_id(socket) do
    case Map.get(socket.assigns, :current_user) do
      %{id: id} -> to_string(id)
      _ -> "anonymous_#{:rand.uniform(10_000)}"
    end
  end

  defp parse_provider("deepgram"), do: :deepgram
  defp parse_provider("assembly_ai"), do: :assembly_ai
  defp parse_provider("whisper_local"), do: :whisper_local
  defp parse_provider(provider) when is_atom(provider), do: provider
  defp parse_provider(provider) when is_binary(provider), do: String.to_atom(provider)
  defp parse_provider(_), do: :unknown

  defp update_aggregate_stats(socket, transcription) do
    transcriptions = socket.assigns.transcriptions
    count = length(transcriptions)
    total_words = socket.assigns.total_words + transcription.word_count

    avg_confidence =
      if count > 0 do
        transcriptions
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(count)
        |> Float.round(3)
      else
        0.0
      end

    avg_latency =
      if count > 0 do
        transcriptions
        |> Enum.map(& &1.latency_ms)
        |> Enum.sum()
        |> div(count)
      else
        0
      end

    socket
    |> assign(:total_words, total_words)
    |> assign(:avg_confidence, avg_confidence)
    |> assign(:avg_latency_ms, avg_latency)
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
      bytes >= 1_000_000 -> "#{Float.round(bytes / 1_000_000, 1)} MB"
      bytes >= 1_000 -> "#{Float.round(bytes / 1_000, 1)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_bytes(_), do: "0 B"

  defp connection_state_label(:connected), do: "Connected"
  defp connection_state_label(:connecting), do: "Connecting..."
  defp connection_state_label(:error), do: "Error"
  defp connection_state_label(_), do: "Disconnected"

  defp provider_display_name(:deepgram), do: "Deepgram"
  defp provider_display_name(:assembly_ai), do: "AssemblyAI"
  defp provider_display_name(:whisper_local), do: "Whisper Local"
  defp provider_display_name(p) when is_binary(p), do: p
  defp provider_display_name(p), do: to_string(p)

  defp provider_badge_class(:deepgram), do: "bg-blue-100 text-blue-800 dark:bg-blue-900/40 dark:text-blue-200"

  defp provider_badge_class(:assembly_ai), do: "bg-green-100 text-green-800 dark:bg-green-900/40 dark:text-green-200"

  defp provider_badge_class(:whisper_local),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-900/40 dark:text-purple-200"

  defp provider_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp provider_dot_class(provider, selected) when provider == selected, do: "bg-blue-500"
  defp provider_dot_class(:deepgram, _), do: "bg-blue-400"
  defp provider_dot_class(:assembly_ai, _), do: "bg-green-400"
  defp provider_dot_class(:whisper_local, _), do: "bg-purple-400"
  defp provider_dot_class(_, _), do: "bg-gray-400"
end
