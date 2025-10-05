defmodule PrismaticWeb.AudioChannel do
  @moduledoc """
  Phoenix Channel for real-time audio streaming (Voice I/O Gateway).

  Handles bidirectional audio streaming for voice chat:
  - Mic audio chunks (client → server) → STT processing
  - TTS audio chunks (server → client) for AI responses
  - Real-time transcript delivery

  ## Architecture

  ```
  Client (WebAudio)
      ↓ mic chunks (binary)
  AudioChannel
      ↓ process audio
  STT Service → Transcript
      ↓
  IRC Chat Pipeline → LLM Response
      ↓
  TTS Service → Audio chunks
      ↓
  AudioChannel → Client (playback)
  ```

  ## Events

  ### Client → Server
  - `mic:start` - Start recording session
  - `mic:chunk` - Binary audio chunk (streaming)
  - `mic:stop` - Finalize recording

  ### Server → Client
  - `mic:started` - Recording session acknowledged
  - `mic:stopped` - Recording finalized
  - `transcript` - STT result (text, confidence, final flag)
  - `tts:chunk` - Audio binary for playback
  - `error` - Error notifications

  ## Usage

  ```javascript
  // Client-side (VoiceIO Hook)
  const channel = socket.channel(`audio:${sessionId}`, {
    client_type: "web",
    capabilities: ["opus", "pcm_s16le"]
  });

  channel.join()
    .receive("ok", resp => console.log("Connected", resp))
    .receive("error", resp => console.error("Failed", resp));

  // Send audio chunk
  channel.push("mic:chunk", {
    audio: arrayBuffer,
    timestamp: Date.now(),
    sequence: 1
  });

  // Receive transcript
  channel.on("transcript", payload => {
    console.log("Transcript:", payload.text);
  });
  ```
  """

  use PrismaticWeb, :channel

  require Logger

  # ============================================================================
  # Channel Join
  # ============================================================================

  @doc """
  Joins the audio channel for a specific session.

  ## Parameters
  - `session_id` - Unique voice session identifier
  - `payload` - Client capabilities and metadata

  ## Response
  - `{:ok, response, socket}` - Successful join with server capabilities
  - `{:error, reason}` - Join rejected
  """
  @impl true
  def join("audio:" <> session_id, payload, socket) do
    Logger.info("[AudioChannel] Join request",
      session_id: session_id,
      client_type: payload["client_type"],
      capabilities: payload["capabilities"]
    )

    # TODO: Validate session (Phase 2)
    # case validate_session(session_id) do
    #   {:ok, session} -> ...
    #   {:error, reason} -> {:error, %{reason: reason}}
    # end

    # Phase 1: Mock validation - always succeed
    socket =
      socket
      |> assign(:session_id, session_id)
      |> assign(:client_capabilities, payload["capabilities"] || [])
      |> assign(:audio_buffer, [])
      |> assign(:recording, false)
      |> assign(:recording_started_at, nil)

    {:ok,
     %{
       status: "connected",
       server_capabilities: ["stt_mock", "tts_mock"],
       session_id: session_id,
       timestamp: System.system_time(:millisecond)
     }, socket}
  end

  # ============================================================================
  # Incoming Events (Client → Server)
  # ============================================================================

  @doc """
  Handle recording start event.
  """
  @impl true
  def handle_in("mic:start", payload, socket) do
    Logger.info("[AudioChannel] Recording started",
      session_id: socket.assigns.session_id,
      codec: payload["codec"],
      sample_rate: payload["sample_rate"]
    )

    socket =
      socket
      |> assign(:recording, true)
      |> assign(:recording_started_at, System.system_time(:millisecond))
      |> assign(:codec, payload["codec"])
      |> assign(:sample_rate, payload["sample_rate"])

    # Acknowledge start
    push(socket, "mic:started", %{
      timestamp: System.system_time(:millisecond),
      session_id: socket.assigns.session_id
    })

    {:noreply, socket}
  end

  @impl true
  def handle_in("mic:chunk", %{"audio" => audio_data} = payload, socket) do
    Logger.debug("[AudioChannel] Audio chunk received",
      session_id: socket.assigns.session_id,
      size: byte_size(audio_data),
      sequence: payload["sequence"]
    )

    # Buffer chunk
    buffer = socket.assigns.audio_buffer ++ [audio_data]
    socket = assign(socket, :audio_buffer, buffer)

    # TODO Phase 2: Stream to STT
    # Task.start(fn ->
    #   Prismatic.Audio.STT.process_chunk(socket.assigns.session_id, audio_data)
    # end)

    {:noreply, socket}
  end

  @impl true
  def handle_in("mic:stop", payload, socket) do
    duration = payload["duration"] || 0
    buffer_size = length(socket.assigns.audio_buffer)
    total_bytes = Enum.reduce(socket.assigns.audio_buffer, 0, fn chunk, acc -> acc + byte_size(chunk) end)

    Logger.info("[AudioChannel] Recording stopped",
      session_id: socket.assigns.session_id,
      duration_ms: duration,
      chunks: buffer_size,
      total_bytes: total_bytes
    )

    # Combine audio chunks
    audio_blob =
      socket.assigns.audio_buffer
      |> IO.iodata_to_binary()

    # TODO Phase 2: Process with real STT
    # Task.start(fn ->
    #   process_audio_for_transcript(socket.assigns.session_id, audio_blob, self())
    # end)

    # Phase 1: Send mock transcript immediately
    Process.send_after(self(), {:mock_transcript, audio_blob}, 500)

    # Update state
    socket =
      socket
      |> assign(:recording, false)
      |> assign(:audio_buffer, [])

    # Acknowledge stop
    push(socket, "mic:stopped", %{
      timestamp: System.system_time(:millisecond),
      duration: duration,
      chunks_received: buffer_size,
      total_bytes: total_bytes
    })

    {:noreply, socket}
  end

  @impl true
  def handle_in("ping", _payload, socket) do
    {:reply, {:ok, %{pong: true, timestamp: System.system_time(:millisecond)}}, socket}
  end

  # ============================================================================
  # Internal Messages
  # ============================================================================

  @doc """
  Handle STT transcription (using real Audio.transcribe with Mock adapter).
  """
  @impl true
  def handle_info({:mock_transcript, audio_blob}, socket) do
    Logger.debug("[AudioChannel] Processing audio for transcription",
      session_id: socket.assigns.session_id,
      audio_size: byte_size(audio_blob)
    )

    # Call real STT service (Mock adapter in Phase 1)
    case Prismatic.Audio.transcribe(audio_blob, adapter: :mock, timestamps: false) do
      {:ok, transcript} ->
        Logger.info("[AudioChannel] Transcript ready",
          session_id: socket.assigns.session_id,
          text_length: String.length(transcript.text),
          confidence: transcript.confidence
        )

        push(socket, "transcript", %{
          text: transcript.text,
          confidence: transcript.confidence,
          language: transcript.language,
          final: true,
          timestamp: System.system_time(:millisecond),
          source: "stt_mock"
        })

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("[AudioChannel] STT failed",
          session_id: socket.assigns.session_id,
          reason: inspect(reason)
        )

        push(socket, "error", %{
          type: "stt_error",
          message: "Failed to transcribe audio: #{inspect(reason)}",
          timestamp: System.system_time(:millisecond)
        })

        {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:transcript, result}, socket) do
    Logger.info("[AudioChannel] Transcript ready",
      session_id: socket.assigns.session_id,
      text_length: String.length(result.text),
      confidence: result.confidence
    )

    push(socket, "transcript", %{
      text: result.text,
      confidence: result.confidence,
      final: true,
      timestamp: System.system_time(:millisecond),
      language: result[:language],
      source: "stt"
    })

    {:noreply, socket}
  end

  @impl true
  def handle_info({:tts_chunk, audio_data, opts}, socket) do
    Logger.debug("[AudioChannel] TTS chunk ready",
      session_id: socket.assigns.session_id,
      size: byte_size(audio_data),
      final: opts[:final]
    )

    push(socket, "tts:chunk", %{
      audio: audio_data,
      final: opts[:final] || false,
      sequence: opts[:sequence] || 0,
      timestamp: System.system_time(:millisecond)
    })

    {:noreply, socket}
  end

  @impl true
  def handle_info({:error, type, reason}, socket) do
    Logger.error("[AudioChannel] Service error",
      session_id: socket.assigns.session_id,
      type: type,
      reason: inspect(reason)
    )

    push(socket, "error", %{
      type: to_string(type),
      message: format_error_message(type, reason),
      timestamp: System.system_time(:millisecond)
    })

    {:noreply, socket}
  end

  # ============================================================================
  # Termination & Cleanup
  # ============================================================================

  @doc """
  Handle channel termination - cleanup resources.
  """
  @impl true
  def terminate(reason, socket) do
    Logger.info("[AudioChannel] Channel terminated",
      session_id: socket.assigns.session_id,
      reason: inspect(reason),
      was_recording: socket.assigns.recording
    )

    # TODO Phase 2: Cleanup STT/TTS resources
    # if socket.assigns.recording do
    #   Prismatic.Audio.STT.cancel_session(socket.assigns.session_id)
    # end

    :ok
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  # TODO Phase 2: Implement session validation
  # defp validate_session(session_id) do
  #   case Prismatic.Auth.get_voice_session(session_id) do
  #     {:ok, session} -> {:ok, session}
  #     {:error, :not_found} -> {:error, "Invalid session"}
  #     {:error, :expired} -> {:error, "Session expired"}
  #   end
  # end

  # TODO Phase 2: Process audio with real STT
  # defp process_audio_for_transcript(session_id, audio_data, channel_pid) do
  #   case Prismatic.Audio.STT.transcribe(audio_data) do
  #     {:ok, result} ->
  #       send(channel_pid, {:transcript, result})
  #
  #     {:error, reason} ->
  #       Logger.error("[AudioChannel] STT failed",
  #         session_id: session_id,
  #         reason: inspect(reason)
  #       )
  #       send(channel_pid, {:error, :stt_error, reason})
  #   end
  # end

  defp format_error_message(:stt_error, _reason),
    do: "Speech recognition failed. Please try again."

  defp format_error_message(:tts_error, _reason),
    do: "Audio generation failed. Please try again."

  defp format_error_message(:session_invalid, _reason),
    do: "Session expired. Please reload and try again."

  defp format_error_message(_type, reason),
    do: "An error occurred: #{inspect(reason)}"
end
