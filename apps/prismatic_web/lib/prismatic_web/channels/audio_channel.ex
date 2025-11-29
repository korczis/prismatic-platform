# NOTE: This module is disabled when :prismatic_audio is not available
# The prismatic_audio app requires Rust toolchain (rustler) which is not
# available in the Fly.io deployment environment
if Code.ensure_loaded?(PrismaticAudio.Session) do
  defmodule PrismaticWeb.AudioChannel do
    @moduledoc """
    Phoenix Channel for real-time audio streaming.

    Handles WebSocket connections from browser clients for audio transcription.

    ## Client Messages
    - `"audio_chunk"` - Incoming audio data (Opus encoded)
    - `"config_update"` - Update session configuration
    - `"ping"` - Connection keepalive

    ## Server Messages
    - `"transcription"` - Transcription result
    - `"error"` - Error notification
    - `"session_started"` - Session initialized
    """
    use PrismaticWeb, :channel

    alias PrismaticAudio.Session

    require Logger

    # ============================================================================
    # Channel Join
    # ============================================================================

    @impl true
    @spec join(term(), term(), term()) :: term()
    def join("audio:" <> user_id, _params, socket) do
      # Verify user authorization
      if authorized?(socket, user_id) do
        session_id = generate_session_id()

        # Start audio session
        case start_session(session_id, user_id, self()) do
          {:ok, _pid} ->
            socket = assign(socket, :session_id, session_id)
            socket = assign(socket, :user_id, user_id)

            send(self(), :session_started)

            {:ok, socket}

          {:error, reason} ->
            {:error, %{reason: "Failed to start session: #{inspect(reason)}"}}
        end
      else
        {:error, %{reason: "unauthorized"}}
      end
    end

    # ============================================================================
    # Incoming Events (Client → Server)
    # ============================================================================

    @impl true
    @spec handle_in(term(), term(), term()) :: term()
    def handle_in("audio_chunk", %{"data" => audio_data}, socket) do
      session_id = socket.assigns.session_id

      # Decode base64 audio data
      case Base.decode64(audio_data) do
        {:ok, decoded_audio} ->
          Session.process_audio(session_id, decoded_audio)
          {:noreply, socket}

        :error ->
          {:reply, {:error, %{reason: "Invalid audio data"}}, socket}
      end
    end

    @spec handle_in(term(), term(), term()) :: term()
    def handle_in("config_update", config, socket) do
      session_id = socket.assigns.session_id

      case Session.update_config(session_id, config) do
        :ok ->
          {:reply, {:ok, %{message: "Config updated"}}, socket}

        {:error, reason} ->
          {:reply, {:error, %{reason: inspect(reason)}}, socket}
      end
    end

    @spec handle_in(term(), term(), term()) :: term()
    def handle_in("ping", _payload, socket) do
      {:reply, {:ok, %{pong: true}}, socket}
    end

    @spec handle_in(term(), term(), term()) :: term()
    def handle_in("get_stats", _payload, socket) do
      session_id = socket.assigns.session_id

      case Session.get_stats(session_id) do
        stats when is_map(stats) ->
          {:reply, {:ok, stats}, socket}

        _ ->
          {:reply, {:error, %{reason: "Session not found"}}, socket}
      end
    end

    # ============================================================================
    # Internal Messages
    # ============================================================================

    @impl true
    def handle_info(:session_started, socket) do
      push(socket, "session_started", %{
        session_id: socket.assigns.session_id,
        timestamp: System.system_time(:millisecond)
      })

      {:noreply, socket}
    end

    @impl true
    def handle_info({:transcription, transcription}, socket) do
      push(socket, "transcription", %{
        text: transcription.text,
        confidence: transcription.confidence,
        language: transcription.language,
        provider: transcription.provider,
        latency_ms: transcription.latency_ms,
        timestamp: System.system_time(:millisecond)
      })

      {:noreply, socket}
    end

    # ============================================================================
    # Termination & Cleanup
    # ============================================================================

    @impl true
    @spec terminate(term(), term()) :: term()
    def terminate(_reason, socket) do
      session_id = Map.get(socket.assigns, :session_id)

      if session_id do
        Logger.info("Audio channel terminating, stopping session: #{session_id}")
        Session.stop(session_id)
      end

      :ok
    end

    # ============================================================================
    # Private Functions
    # ============================================================================

    defp authorized?(socket, user_id) do
      # Check if socket's current_user matches the requested user_id
      # In production, this should validate against the session/token
      current_user = Map.get(socket.assigns, :current_user)

      case current_user do
        %{id: ^user_id} -> true
        _ -> false
      end
    end

    defp start_session(session_id, user_id, channel_pid) do
      DynamicSupervisor.start_child(
        PrismaticAudio.Session.Supervisor,
        {Session, session_id: session_id, user_id: user_id, channel_pid: channel_pid}
      )
    end

    defp generate_session_id do
      16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    end
  end
else
  defmodule PrismaticWeb.AudioChannel do
    @moduledoc """
    Audio channel is disabled - prismatic_audio dependency not available.

    This module requires the :prismatic_audio app which has Rust dependencies
    (rustler) that are not available in all deployment environments.
    """
    use PrismaticWeb, :channel

    require Logger

    @impl true
    @spec join(term(), term(), term()) :: term()
    def join("audio:" <> _user_id, _params, _socket) do
      Logger.warning("Audio channel is disabled - prismatic_audio not available")
      {:error, %{reason: "Audio transcription is not available in this deployment"}}
    end

    @impl true
    @spec handle_in(term(), term(), term()) :: term()
    def handle_in(_event, _payload, socket) do
      {:noreply, socket}
    end

    @impl true
    def handle_info(_msg, socket) do
      {:noreply, socket}
    end
  end
end
