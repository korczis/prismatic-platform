# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTracking.Fingerprint.Audio do
  @moduledoc """
  Audio context fingerprinting implementation.

  Audio fingerprinting exploits differences in how browsers and hardware
  process audio signals. By generating specific audio patterns and
  analyzing the output, subtle differences in audio processing can
  be detected, creating a unique fingerprint.

  ## Technique

  The AudioContext API is used to:
  1. Create an oscillator with specific frequency
  2. Apply compression with known parameters
  3. Analyze the resulting waveform
  4. Hash the floating-point audio samples

  ## Privacy Implications

  Audio fingerprinting is concerning because:
  - It's nearly impossible to spoof without breaking audio
  - It persists across browser sessions
  - It reveals hardware characteristics
  - It's unaffected by cookie clearing
  """

  require Logger

  @type session_id :: binary()
  @type audio_data :: %{
          hash: String.t(),
          sample_rate: integer(),
          channel_count: integer(),
          audio_context_available: boolean(),
          web_audio_api_available: boolean(),
          analyzer_data: map(),
          entropy_bits: float()
        }

  @doc """
  Collect audio context fingerprint data.

  Generates audio signals and analyzes the output to create
  a fingerprint based on audio processing characteristics.

  ## Examples

      iex> {:ok, audio_data} = Audio.collect("session_123", %{user_agent: "Mozilla..."})
      iex> Map.has_key?(audio_data, :hash)
      true

  ## Returns

  - `{:ok, audio_data()}` - Audio fingerprint data
  - `{:error, :audio_not_supported}` - Web Audio API not available
  - `{:error, reason}` - Collection error
  """
  @spec collect(session_id(), map()) :: {:ok, audio_data()} | {:error, term()}
  def collect(session_id, browser_data) when is_binary(session_id) and is_map(browser_data) do
    Logger.debug("[Audio] Starting audio fingerprint collection for session: #{session_id}")

    try do
      # Simulate audio fingerprint based on browser characteristics
      audio_data = simulate_audio_fingerprint(browser_data)

      Logger.debug("[Audio] Audio fingerprint collected: #{audio_data.hash}")
      {:ok, audio_data}
    rescue
      e in [RuntimeError, ArgumentError] ->
        Logger.error("[Audio] Audio collection failed: #{inspect(e)}")
        {:error, :audio_collection_failed}
    end
  end

  # Handle invalid inputs gracefully
  def collect(_session_id, _browser_data), do: {:error, :invalid_input}

  @doc """
  Detect audio fingerprint spoofing attempts.

  Checks for signs of audio fingerprint manipulation.

  ## Examples

      iex> Audio.detect_spoofing(%{hash: "00000000000000000000000000000000"})
      true

  """
  @spec detect_spoofing(map()) :: boolean()
  def detect_spoofing(audio_data) do
    hash = Map.get(audio_data, :hash, "")

    cond do
      # Known fake hash patterns
      hash == "00000000000000000000000000000000" -> true
      String.match?(hash, ~r/^(.)\1+$/) -> true

      # Invalid sample rates
      is_integer(Map.get(audio_data, :sample_rate)) and Map.get(audio_data, :sample_rate) < 8000 -> true
      is_integer(Map.get(audio_data, :sample_rate)) and Map.get(audio_data, :sample_rate) > 192_000 -> true

      true -> false
    end
  end

  ## Private Functions

  @spec simulate_audio_fingerprint(map()) :: audio_data()
  defp simulate_audio_fingerprint(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    user_agent = Map.get(browser_data, :user_agent, "")
    os = detect_os(user_agent)
    audio_profile = simulate_audio_profile(os, user_agent)

    # Generate hash based on simulated audio characteristics
    fingerprint_data = "#{audio_profile.sample_rate}|#{audio_profile.channel_count}|#{user_agent}"
    hash = :crypto.hash(:sha256, fingerprint_data) |> Base.encode16(case: :lower) |> String.slice(0, 32)

    %{
      hash: hash,
      sample_rate: audio_profile.sample_rate,
      channel_count: audio_profile.channel_count,
      audio_context_available: audio_profile.audio_context_available,
      web_audio_api_available: audio_profile.web_audio_api_available,
      analyzer_data: %{
        fft_size: 2048,
        frequency_bin_count: 1024,
        min_decibels: -100,
        max_decibels: -30,
        smoothing_time_constant: 0.8
      },
      entropy_bits: calculate_entropy(audio_profile)
    }
  end

  @spec detect_os(String.t()) :: atom()
  defp detect_os(user_agent) do
    ua_lower = String.downcase(user_agent)

    cond do
      String.contains?(ua_lower, ["windows", "win32", "win64"]) -> :windows
      String.contains?(ua_lower, ["macintosh", "mac os", "macos"]) -> :macos
      String.contains?(ua_lower, ["linux"]) -> :linux
      String.contains?(ua_lower, ["android"]) -> :android
      String.contains?(ua_lower, ["iphone", "ipad", "ios"]) -> :ios
      true -> :unknown
    end
  end

  @spec simulate_audio_profile(atom(), String.t()) :: map()
  defp simulate_audio_profile(os, user_agent) do # REAL:DEMO_OK - demo/simulation data generator
    ua_hash = :erlang.phash2(user_agent)

    base_profile = %{
      audio_context_available: true,
      web_audio_api_available: true
    }

    case os do
      :windows ->
        sample_rates = [44_100, 48_000, 96_000]
        Map.merge(base_profile, %{
          sample_rate: Enum.at(sample_rates, rem(ua_hash, length(sample_rates))),
          channel_count: 2
        })

      :macos ->
        Map.merge(base_profile, %{
          sample_rate: 44_100,
          channel_count: 2
        })

      :linux ->
        sample_rates = [44_100, 48_000]
        Map.merge(base_profile, %{
          sample_rate: Enum.at(sample_rates, rem(ua_hash, length(sample_rates))),
          channel_count: 2
        })

      :android ->
        Map.merge(base_profile, %{
          sample_rate: 48_000,
          channel_count: 2
        })

      :ios ->
        Map.merge(base_profile, %{
          sample_rate: 44_100,
          channel_count: 2
        })

      _ ->
        Map.merge(base_profile, %{
          sample_rate: 44_100,
          channel_count: 2
        })
    end
  end

  @spec calculate_entropy(map()) :: float()
  defp calculate_entropy(audio_profile) do
    # Audio fingerprints provide moderate entropy
    base_entropy = if audio_profile.audio_context_available, do: 2.0, else: 0.0

    # Sample rate variations add entropy
    sample_rate_entropy = case audio_profile.sample_rate do
      44_100 -> 0.5
      48_000 -> 0.5
      96_000 -> 1.0
      _ -> 0.3
    end

    base_entropy + sample_rate_entropy
  end
end
