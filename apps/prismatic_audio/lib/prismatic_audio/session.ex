defmodule PrismaticAudio.Session do
  @moduledoc """
  Manages audio streaming sessions.

  Each session represents an active audio stream from a client.
  Sessions buffer incoming audio and coordinate transcription.

  ## Session Lifecycle
  1. Client connects via Phoenix Channel
  2. Session created with unique ID
  3. Audio chunks buffered (512ms)
  4. Chunks sent to STT Router
  5. Transcriptions sent back to client
  6. Session cleanup on disconnect
  """
  use GenServer
  require Logger

  alias PrismaticAudio.STT.Router

  @chunk_duration_ms 512
  # 30s
  @idle_timeout 30_000

  defstruct [
    :session_id,
    :user_id,
    :channel_pid,
    :buffer,
    :config,
    :started_at,
    :last_activity,
    :total_chunks,
    :total_transcriptions
  ]

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

iex> PrismaticAudio.Session.start_link([])
    result

iex> PrismaticAudio.Session.start_link([])
    result

iex> PrismaticAudio.Session.start_link([])
    result
  """
  def start_link(opts) do
    session_id = Keyword.fetch!(opts, :session_id)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(session_id))
  end

  @doc """
  Processes incoming audio chunk.
  """
  @spec process_audio(term(), term()) :: term()
  @doc """
  Processes audio given session id and given audio data.

iex> PrismaticAudio.Session.process_audio("id_1", arg_1)
    result

iex> PrismaticAudio.Session.process_audio("id_2", arg_2)
    result

iex> PrismaticAudio.Session.process_audio("id_3", arg_3)
    result
  """
  def process_audio(session_id, audio_data) do
    GenServer.cast(via_tuple(session_id), {:process_audio, audio_data})
  end

  @doc """
  Updates session configuration.
  """
  @spec update_config(term(), term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Updates config given session id and given config.

iex> PrismaticAudio.Session.update_config("id_1", %{})
    {:ok, updated}

iex> PrismaticAudio.Session.update_config("id_2", %{})
    {:ok, updated}

iex> PrismaticAudio.Session.update_config("id_3", %{})
    {:ok, updated}
  """
  def update_config(session_id, config) do
    GenServer.call(via_tuple(session_id), {:update_config, config})
  end

  @doc """
  Gets session statistics.
  """
  @spec get_stats(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets stats given session id.

iex> PrismaticAudio.Session.get_stats("id_1")
    {:ok, result}

iex> PrismaticAudio.Session.get_stats("id_2")
    {:ok, result}

iex> PrismaticAudio.Session.get_stats("id_3")
    {:ok, result}
  """
  def get_stats(session_id) do
    GenServer.call(via_tuple(session_id), :get_stats)
  end

  @doc """
  Stops the session.
  """
  @spec stop(term()) :: term()
  @doc """
  Executes stop.

iex> PrismaticAudio.Session.stop("id_1")
    result

iex> PrismaticAudio.Session.stop("id_2")
    result

iex> PrismaticAudio.Session.stop("id_3")
    result
  """
  def stop(session_id) do
    GenServer.stop(via_tuple(session_id))
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    session_id = Keyword.fetch!(opts, :session_id)
    user_id = Keyword.get(opts, :user_id)
    channel_pid = Keyword.fetch!(opts, :channel_pid)

    config = %{
      sample_rate: 16000,
      encoding: :opus,
      # Czech by default
      language: "cs"
    }

    state = %__MODULE__{
      session_id: session_id,
      user_id: user_id,
      channel_pid: channel_pid,
      buffer: <<>>,
      config: config,
      started_at: System.monotonic_time(:millisecond),
      last_activity: System.monotonic_time(:millisecond),
      total_chunks: 0,
      total_transcriptions: 0
    }

    # Schedule idle timeout check
    Process.send_after(self(), :check_idle, @idle_timeout)

    Logger.info("Audio session started: #{session_id}")

    :telemetry.execute(
      [:prismatic_audio, :session, :started],
      %{timestamp: System.monotonic_time(:millisecond)},
      %{session_id: session_id, user_id: user_id}
    )

    {:ok, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast({:process_audio, audio_data}, state) do
    new_buffer = state.buffer <> audio_data

    # Check if we have enough data for transcription
    if byte_size(new_buffer) >= chunk_size(state.config) do
      # Split buffer into chunk and remainder
      chunk_size = chunk_size(state.config)
      <<chunk::binary-size(chunk_size), remainder::binary>> = new_buffer

      # Send chunk for transcription
      spawn(fn -> transcribe_chunk(chunk, state) end)

      new_state = %{
        state
        | buffer: remainder,
          last_activity: System.monotonic_time(:millisecond),
          total_chunks: state.total_chunks + 1
      }

      {:noreply, new_state}
    else
      # Keep buffering
      {:noreply,
       %{state | buffer: new_buffer, last_activity: System.monotonic_time(:millisecond)}}
    end
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:update_config, config}, _from, state) do
    new_config = Map.merge(state.config, config)
    {:reply, :ok, %{state | config: new_config}}
  end

  @impl true
  @doc """
  Handles call given  from and given state.

iex> PrismaticAudio.Session.handle_call(arg_1, arg_1, %{})
    result

iex> PrismaticAudio.Session.handle_call(arg_2, arg_2, %{})
    result

iex> PrismaticAudio.Session.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    uptime_ms = System.monotonic_time(:millisecond) - state.started_at
    idle_ms = System.monotonic_time(:millisecond) - state.last_activity

    stats = %{
      session_id: state.session_id,
      user_id: state.user_id,
      uptime_ms: uptime_ms,
      idle_ms: idle_ms,
      buffer_size: byte_size(state.buffer),
      total_chunks: state.total_chunks,
      total_transcriptions: state.total_transcriptions,
      config: state.config
    }

    {:reply, stats, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @doc """
  Handles info given state.

iex> PrismaticAudio.Session.handle_info(:value, %{})
    result

iex> PrismaticAudio.Session.handle_info(:value, %{})
    result

iex> PrismaticAudio.Session.handle_info(:value, %{})
    result
  """
  def handle_info(:check_idle, state) do
    idle_ms = System.monotonic_time(:millisecond) - state.last_activity

    if idle_ms > @idle_timeout do
      Logger.info("Session #{state.session_id} idle timeout, stopping")
      {:stop, :normal, state}
    else
      Process.send_after(self(), :check_idle, @idle_timeout)
      {:noreply, state}
    end
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  @doc """
  Executes terminate.

iex> PrismaticAudio.Session.terminate(arg_1, %{})
    result

iex> PrismaticAudio.Session.terminate(arg_2, %{})
    result

iex> PrismaticAudio.Session.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("Audio session stopped: #{state.session_id}, reason: #{inspect(reason)}")

    :telemetry.execute(
      [:prismatic_audio, :session, :stopped],
      %{
        duration_ms: System.monotonic_time(:millisecond) - state.started_at,
        total_chunks: state.total_chunks,
        total_transcriptions: state.total_transcriptions
      },
      %{session_id: state.session_id, reason: reason}
    )

    :ok
  end

  # Private Functions

  defp transcribe_chunk(audio_data, state) do
    start_time = System.monotonic_time(:millisecond)

    case Router.transcribe(audio_data, state.config) do
      {:ok, transcription} ->
        latency = System.monotonic_time(:millisecond) - start_time

        # Send result back to channel
        send(state.channel_pid, {:transcription, transcription})

        :telemetry.execute(
          [:prismatic_audio, :transcription, :success],
          %{latency_ms: latency},
          %{
            session_id: state.session_id,
            provider: Map.get(transcription, :provider),
            confidence: Map.get(transcription, :confidence)
          }
        )

      {:error, reason} ->
        Logger.warning("Transcription failed for session #{state.session_id}: #{inspect(reason)}")

        :telemetry.execute(
          [:prismatic_audio, :transcription, :error],
          %{},
          %{session_id: state.session_id, reason: reason}
        )
    end
  end

  defp chunk_size(config) do
    # Calculate chunk size based on sample rate and chunk duration
    # Opus frame size is typically 20ms at 48kHz = 960 samples
    # For 512ms at 16kHz: 8192 samples * 2 bytes/sample = 16384 bytes
    sample_rate = Map.get(config, :sample_rate, 16000)
    div(sample_rate * @chunk_duration_ms * 2, 1000)
  end

  defp via_tuple(session_id) do
    {:via, Registry, {PrismaticAudio.Session.Registry, session_id}}
  end
end
