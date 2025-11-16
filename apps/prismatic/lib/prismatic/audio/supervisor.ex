defmodule Prismatic.Audio.Supervisor do
  @moduledoc """
  Supervisor for Audio processing (STT and TTS adapters).

  Manages lifecycle of Speech-to-Text and Text-to-Speech adapter processes,
  providing fault tolerance and graceful restarts.

  ## Supervision Strategy

  - **Strategy**: `:one_for_one` - Individual adapter failures don't affect others
  - **Max restarts**: 3 per 5 seconds
  - **Shutdown**: 5 seconds for graceful cleanup

  ## Child Processes

  ### STT Adapters (configurable):
  - `Prismatic.Audio.STT.Mock` - Always available for testing
  - `Prismatic.Audio.STT.WhisperLocal` - If configured
  - `Prismatic.Audio.STT.WhisperAPI` - If configured

  ### TTS Adapters (configurable):
  - `Prismatic.Audio.TTS.Mock` - Always available for testing
  - `Prismatic.Audio.TTS.PiperLocal` - If configured
  - `Prismatic.Audio.TTS.PiperAPI` - If configured

  ## Configuration

  Configure which adapters to start in `config/config.exs`:

      config :prismatic, Prismatic.Audio.Supervisor,
        stt_adapters: [
          :mock,  # Always start mock for testing
          :whisper_local  # Start Whisper local if configured
        ],
        tts_adapters: [
          :mock,  # Always start mock for testing
          :piper_local  # Start Piper local if configured
        ]

  ## Example

      # Supervisor started automatically by Prismatic.Application
      children = [
        Prismatic.Audio.Supervisor
      ]

      opts = [strategy: :one_for_one, name: Prismatic.Supervisor]
      Supervisor.start_link(children, opts)
  """

  use Supervisor
  require Logger

  @doc """
  Start the Audio supervisor.

  ## Options

  - `:name` - Registered name for the supervisor (default: `__MODULE__`)
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting Audio Supervisor with configured adapters")

    # Get adapter configuration
    config = Application.get_env(:prismatic, __MODULE__, [])
    stt_adapters = Keyword.get(config, :stt_adapters, [:mock])
    tts_adapters = Keyword.get(config, :tts_adapters, [:mock])

    # Build child specifications for STT adapters
    stt_children =
      stt_adapters
      |> Enum.map(&build_stt_adapter_spec/1)
      |> Enum.reject(&is_nil/1)

    # Build child specifications for TTS adapters
    tts_children =
      tts_adapters
      |> Enum.map(&build_tts_adapter_spec/1)
      |> Enum.reject(&is_nil/1)

    # Combine all children
    children = stt_children ++ tts_children

    Logger.info("Audio Supervisor starting #{length(children)} adapter(s)")

    # One-for-one: individual adapter failures don't affect others
    Supervisor.init(children, strategy: :one_for_one, max_restarts: 3, max_seconds: 5)
  end

  # Build child spec for STT adapters
  defp build_stt_adapter_spec(:mock) do
    # Mock adapter doesn't need a process - it's stateless
    # We'll just verify it's available
    if Code.ensure_loaded?(Prismatic.Audio.STT.Mock) do
      Logger.info("  ✓ STT.Mock adapter available (stateless)")
      nil
    else
      Logger.warning("  ✗ STT.Mock adapter not found")
      nil
    end
  end

  defp build_stt_adapter_spec(:whisper_local) do
    # Whisper local would be a GenServer managing the NIF/Port
    if Code.ensure_loaded?(Prismatic.Audio.STT.WhisperLocal) do
      Logger.info("  ✓ STT.WhisperLocal adapter configured")

      %{
        id: Prismatic.Audio.STT.WhisperLocal,
        start: {Prismatic.Audio.STT.WhisperLocal, :start_link, []},
        shutdown: 5_000
      }
    else
      Logger.warning("  ✗ STT.WhisperLocal adapter not available (not implemented yet)")
      nil
    end
  end

  defp build_stt_adapter_spec(:whisper_api) do
    if Code.ensure_loaded?(Prismatic.Audio.STT.WhisperAPI) do
      Logger.info("  ✓ STT.WhisperAPI adapter configured")

      %{
        id: Prismatic.Audio.STT.WhisperAPI,
        start: {Prismatic.Audio.STT.WhisperAPI, :start_link, []},
        shutdown: 5_000
      }
    else
      Logger.warning("  ✗ STT.WhisperAPI adapter not available (not implemented yet)")
      nil
    end
  end

  defp build_stt_adapter_spec(:google_stt) do
    if Code.ensure_loaded?(Prismatic.Audio.STT.GoogleSTT) do
      Logger.info("  ✓ STT.GoogleSTT adapter configured")

      %{
        id: Prismatic.Audio.STT.GoogleSTT,
        start: {Prismatic.Audio.STT.GoogleSTT, :start_link, []},
        shutdown: 5_000
      }
    else
      Logger.warning("  ✗ STT.GoogleSTT adapter not available (not implemented yet)")
      nil
    end
  end

  defp build_stt_adapter_spec(:azure_stt) do
    if Code.ensure_loaded?(Prismatic.Audio.STT.AzureSTT) do
      Logger.info("  ✓ STT.AzureSTT adapter configured")

      %{
        id: Prismatic.Audio.STT.AzureSTT,
        start: {Prismatic.Audio.STT.AzureSTT, :start_link, []},
        shutdown: 5_000
      }
    else
      Logger.warning("  ✗ STT.AzureSTT adapter not available (not implemented yet)")
      nil
    end
  end

  defp build_stt_adapter_spec(unknown) do
    Logger.warning("  ✗ Unknown STT adapter: #{inspect(unknown)}")
    nil
  end

  # Build child spec for TTS adapters
  defp build_tts_adapter_spec(:mock) do
    # Mock adapter doesn't need a process - it's stateless
    if Code.ensure_loaded?(Prismatic.Audio.TTS.Mock) do
      Logger.info("  ✓ TTS.Mock adapter available (stateless)")
      nil
    else
      Logger.warning("  ✗ TTS.Mock adapter not found")
      nil
    end
  end

  defp build_tts_adapter_spec(:piper_local) do
    if Code.ensure_loaded?(Prismatic.Audio.TTS.PiperLocal) do
      Logger.info("  ✓ TTS.PiperLocal adapter configured")

      %{
        id: Prismatic.Audio.TTS.PiperLocal,
        start: {Prismatic.Audio.TTS.PiperLocal, :start_link, []},
        shutdown: 5_000
      }
    else
      Logger.warning("  ✗ TTS.PiperLocal adapter not available (not implemented yet)")
      nil
    end
  end

  defp build_tts_adapter_spec(:piper_api) do
    if Code.ensure_loaded?(Prismatic.Audio.TTS.PiperAPI) do
      Logger.info("  ✓ TTS.PiperAPI adapter configured")

      %{
        id: Prismatic.Audio.TTS.PiperAPI,
        start: {Prismatic.Audio.TTS.PiperAPI, :start_link, []},
        shutdown: 5_000
      }
    else
      Logger.warning("  ✗ TTS.PiperAPI adapter not available (not implemented yet)")
      nil
    end
  end

  defp build_tts_adapter_spec(:google_tts) do
    if Code.ensure_loaded?(Prismatic.Audio.TTS.GoogleTTS) do
      Logger.info("  ✓ TTS.GoogleTTS adapter configured")

      %{
        id: Prismatic.Audio.TTS.GoogleTTS,
        start: {Prismatic.Audio.TTS.GoogleTTS, :start_link, []},
        shutdown: 5_000
      }
    else
      Logger.warning("  ✗ TTS.GoogleTTS adapter not available (not implemented yet)")
      nil
    end
  end

  defp build_tts_adapter_spec(:azure_tts) do
    if Code.ensure_loaded?(Prismatic.Audio.TTS.AzureTTS) do
      Logger.info("  ✓ TTS.AzureTTS adapter configured")

      %{
        id: Prismatic.Audio.TTS.AzureTTS,
        start: {Prismatic.Audio.TTS.AzureTTS, :start_link, []},
        shutdown: 5_000
      }
    else
      Logger.warning("  ✗ TTS.AzureTTS adapter not available (not implemented yet)")
      nil
    end
  end

  defp build_tts_adapter_spec(:elevenlabs) do
    if Code.ensure_loaded?(Prismatic.Audio.TTS.ElevenLabs) do
      Logger.info("  ✓ TTS.ElevenLabs adapter configured")

      %{
        id: Prismatic.Audio.TTS.ElevenLabs,
        start: {Prismatic.Audio.TTS.ElevenLabs, :start_link, []},
        shutdown: 5_000
      }
    else
      Logger.warning("  ✗ TTS.ElevenLabs adapter not available (not implemented yet)")
      nil
    end
  end

  defp build_tts_adapter_spec(unknown) do
    Logger.warning("  ✗ Unknown TTS adapter: #{inspect(unknown)}")
    nil
  end
end
