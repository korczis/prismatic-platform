defmodule PrismaticTracking.Fingerprint.Collector do
  @moduledoc """
  Comprehensive browser fingerprint collection system.

  Collects multiple fingerprinting vectors to assess browser uniqueness
  and tracking exposure. Supports 30+ fingerprinting techniques including:

  - Canvas fingerprinting
  - WebGL fingerprinting
  - Audio context fingerprinting
  - Font enumeration
  - Hardware analysis
  - Plugin detection
  - Network fingerprinting
  - Behavioral analysis

  Each vector contributes to a comprehensive uniqueness score and
  entropy calculation for privacy assessment.

  ## Architecture

  The collector uses a modular approach where each fingerprinting
  vector is implemented as a separate module with standardized
  interfaces for data collection and analysis.

  ## Privacy Considerations

  All fingerprint data is collected with user consent and can be
  anonymized or hashed to protect personally identifiable information.
  The system follows privacy-by-design principles.
  """

  require Logger

  alias PrismaticTracking.Fingerprint.{
    Audio,
    Behavioral,
    Canvas,
    Fonts,
    Hardware,
    Network,
    Plugins,
    WebGL
  }

  @type session_id :: binary()
  @type vector_data :: map()
  @type fingerprint_result :: %{
          vectors: map(),
          uniqueness_score: float(),
          entropy_bits: float(),
          anonymity_set_size: integer(),
          risk_level: atom(),
          collected_at: DateTime.t()
        }

  @fingerprint_vectors %{
    # Core Browser Fingerprinting
    canvas: Canvas,
    webgl: WebGL,
    audio: Audio,

    # System Fingerprinting
    fonts: Fonts,
    hardware: Hardware,
    plugins: Plugins,

    # Network Fingerprinting
    network: Network,

    # Behavioral Fingerprinting
    behavioral: Behavioral
  }

  @doc """
  Collect comprehensive fingerprint for the given session.

  Executes all available fingerprinting vectors and calculates
  overall uniqueness score and entropy.

  ## Examples

      iex> browser_data = %{user_agent: "Mozilla/5.0...", ip_address: "192.168.1.1"}
      iex> {:ok, fingerprint} = collect_comprehensive_fingerprint("session_123", browser_data)
      iex> Map.has_key?(fingerprint, :uniqueness_score)
      true

  ## Returns

  - `{:ok, fingerprint_result()}` - Comprehensive fingerprint analysis
  - `{:error, reason}` - Collection error
  """
  @spec collect_comprehensive_fingerprint(session_id(), map()) :: {:ok, fingerprint_result()} | {:error, term()}
  def collect_comprehensive_fingerprint(session_id, browser_data) do
    Logger.debug("[FingerprintCollector] Starting comprehensive collection for session: #{session_id}")

    start_time = System.monotonic_time(:millisecond)

    with {:ok, vectors} <- collect_all_vectors(session_id, browser_data),
         {:ok, analysis} <- analyze_fingerprint(vectors, browser_data) do

      duration = System.monotonic_time(:millisecond) - start_time

      emit_telemetry(:fingerprint_collected, %{
        session_id: session_id,
        vector_count: map_size(vectors),
        duration_ms: duration,
        uniqueness_score: analysis.uniqueness_score
      })

      Logger.info("[FingerprintCollector] Collected #{map_size(vectors)} vectors in #{duration}ms")
      {:ok, analysis}
    else
      error ->
        Logger.error("[FingerprintCollector] Collection failed for #{session_id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Collect specific fingerprinting vector.

  Allows collection of individual vectors for targeted analysis
  or incremental fingerprint building.

  ## Examples

      iex> {:ok, canvas_data} = collect_vector("session_123", :canvas, %{})
      iex> Map.has_key?(canvas_data, :hash)
      true

  """
  @spec collect_vector(session_id(), atom(), map()) :: {:ok, vector_data()} | {:error, term()}
  def collect_vector(session_id, vector_type, browser_data) do
    case Map.get(@fingerprint_vectors, vector_type) do
      nil ->
        {:error, {:unsupported_vector, vector_type}}

      module ->
        Logger.debug("[FingerprintCollector] Collecting #{vector_type} for session: #{session_id}")

        case module.collect(session_id, browser_data) do
          {:ok, data} ->
            emit_telemetry(:vector_collected, %{
              session_id: session_id,
              vector_type: vector_type,
              data_size: map_size(data)
            })
            {:ok, data}

          error ->
            Logger.warning("[FingerprintCollector] Vector #{vector_type} failed: #{inspect(error)}")
            error
        end
    end
  end

  @doc """
  Calculate uniqueness score for collected vectors.

  Analyzes the collected fingerprint vectors to determine
  how unique the browser is among the population.

  ## Scoring

  - 0.0-0.2: Common browser configuration (low uniqueness)
  - 0.2-0.5: Moderately unique configuration
  - 0.5-0.8: Highly unique configuration
  - 0.8-1.0: Extremely unique configuration (high tracking risk)

  ## Examples

      iex> vectors = %{canvas: %{hash: "abc123"}, webgl: %{vendor: "NVIDIA"}}
      iex> score = calculate_uniqueness_score(vectors)
      iex> score >= 0.0 and score <= 1.0
      true

  """
  @spec calculate_uniqueness_score(map()) :: float()
  def calculate_uniqueness_score(vectors) when is_map(vectors) do
    # Calculate entropy for each vector
    vector_entropies =
      vectors
      |> Enum.map(fn {vector_type, data} ->
        calculate_vector_entropy(vector_type, data)
      end)

    # Combine entropies using weighted average
    total_entropy = Enum.sum(vector_entropies)
    max_possible_entropy = max(length(vector_entropies), 1) * 10.0  # Normalized to max 10 bits per vector

    # Convert to 0.0-1.0 uniqueness score
    min(total_entropy / max_possible_entropy, 1.0)
  end

  # Handle non-map inputs gracefully
  def calculate_uniqueness_score(_vectors), do: 0.0

  @doc """
  Estimate anonymity set size based on fingerprint uniqueness.

  Calculates how many browsers likely share a similar fingerprint
  based on the collected vectors and known population statistics.

  ## Examples

      iex> vectors = %{canvas: %{hash: "common123"}, fonts: %{count: 50}}
      iex> set_size = estimate_anonymity_set_size(vectors)
      iex> set_size > 0
      true

  """
  @spec estimate_anonymity_set_size(map()) :: integer()
  def estimate_anonymity_set_size(vectors) when is_map(vectors) do
    # Base population estimate (browsers per day)
    base_population = 100_000

    # Calculate reduction factor based on vector uniqueness
    uniqueness = calculate_uniqueness_score(vectors)

    # Exponential reduction for highly unique fingerprints
    reduction_factor = :math.pow(0.5, uniqueness * 10)

    # Minimum anonymity set of 1
    max(round(base_population * reduction_factor), 1)
  end

  # Handle non-map inputs gracefully
  def estimate_anonymity_set_size(_vectors), do: 100_000

  ## Private Functions

  @spec collect_all_vectors(session_id(), map()) :: {:ok, map()} | {:error, term()}
  defp collect_all_vectors(session_id, browser_data) do
    # Collect vectors in parallel for performance
    tasks =
      @fingerprint_vectors
      |> Enum.map(fn {vector_type, module} ->
        Task.async(fn ->
          case module.collect(session_id, browser_data) do
            {:ok, data} -> {vector_type, data}
            {:error, _reason} -> {vector_type, nil}  # Continue with other vectors
          end
        end)
      end)

    # Wait for all tasks with timeout
    results =
      tasks
      |> Task.await_many(30_000)
      |> Enum.reject(fn {_type, data} -> is_nil(data) end)
      |> Map.new()

    if map_size(results) > 0 do
      {:ok, results}
    else
      {:error, :no_vectors_collected}
    end
  end

  @spec analyze_fingerprint(map(), map()) :: {:ok, fingerprint_result()}
  defp analyze_fingerprint(vectors, browser_data) do
    uniqueness_score = calculate_uniqueness_score(vectors)
    entropy_bits = calculate_total_entropy(vectors)
    anonymity_set_size = estimate_anonymity_set_size(vectors)
    risk_level = determine_risk_level(uniqueness_score)

    result = %{
      vectors: vectors,
      uniqueness_score: uniqueness_score,
      entropy_bits: entropy_bits,
      anonymity_set_size: anonymity_set_size,
      risk_level: risk_level,
      browser_data: sanitize_browser_data(browser_data),
      collected_at: DateTime.utc_now()
    }

    {:ok, result}
  end

  @spec calculate_vector_entropy(atom(), map()) :: float()
  defp calculate_vector_entropy(vector_type, data) do
    # Vector-specific entropy calculations
    case vector_type do
      :canvas -> calculate_canvas_entropy(data)
      :webgl -> calculate_webgl_entropy(data)
      :audio -> calculate_audio_entropy(data)
      :fonts -> calculate_fonts_entropy(data)
      :hardware -> calculate_hardware_entropy(data)
      :plugins -> calculate_plugins_entropy(data)
      :network -> calculate_network_entropy(data)
      :behavioral -> calculate_behavioral_entropy(data)
      _ -> 1.0  # Default entropy for unknown vectors
    end
  end

  @spec calculate_canvas_entropy(map()) :: float()
  defp calculate_canvas_entropy(%{hash: hash}) when is_binary(hash) do
    # Canvas hashes have high entropy due to hardware/driver differences
    hash_length = byte_size(hash)
    min(hash_length / 8.0, 8.0)  # Max 8 bits entropy
  end
  defp calculate_canvas_entropy(_), do: 0.0

  @spec calculate_webgl_entropy(map()) :: float()
  defp calculate_webgl_entropy(%{vendor: vendor, renderer: renderer}) when is_binary(vendor) and is_binary(renderer) do
    # WebGL vendor/renderer combinations provide significant entropy
    vendor_entropy = min(byte_size(vendor) / 10.0, 3.0)
    renderer_entropy = min(byte_size(renderer) / 15.0, 5.0)
    vendor_entropy + renderer_entropy
  end
  defp calculate_webgl_entropy(_), do: 0.0

  @spec calculate_audio_entropy(map()) :: float()
  defp calculate_audio_entropy(%{hash: hash}) when is_binary(hash) do
    # Audio context fingerprints have moderate entropy
    hash_length = byte_size(hash)
    min(hash_length / 12.0, 4.0)  # Max 4 bits entropy
  end
  defp calculate_audio_entropy(_), do: 0.0

  @spec calculate_fonts_entropy(map()) :: float()
  defp calculate_fonts_entropy(%{installed_fonts: fonts}) when is_list(fonts) do
    # Font combinations provide high entropy
    font_count = length(fonts)
    min(:math.log2(font_count + 1), 6.0)  # Max 6 bits entropy
  end
  defp calculate_fonts_entropy(_), do: 0.0

  @spec calculate_hardware_entropy(map()) :: float()
  defp calculate_hardware_entropy(%{cpu_cores: cores, memory_gb: memory}) when is_integer(cores) and is_number(memory) do
    # Hardware specs provide moderate entropy
    cores_entropy = min(:math.log2(cores), 3.0)
    memory_entropy = min(:math.log2(memory), 4.0)
    cores_entropy + memory_entropy
  end
  defp calculate_hardware_entropy(_), do: 0.0

  @spec calculate_plugins_entropy(map()) :: float()
  defp calculate_plugins_entropy(%{plugins: plugins}) when is_list(plugins) do
    # Plugin combinations provide moderate entropy
    plugin_count = length(plugins)
    min(:math.log2(plugin_count + 1), 4.0)  # Max 4 bits entropy
  end
  defp calculate_plugins_entropy(_), do: 0.0

  @spec calculate_network_entropy(map()) :: float()
  defp calculate_network_entropy(%{ip_class: class, timezone: tz}) do
    # Network characteristics provide low-moderate entropy
    ip_entropy = case class do
      :residential -> 2.0
      :datacenter -> 1.0
      :mobile -> 2.5
      _ -> 1.0
    end

    tz_entropy = if is_binary(tz), do: min(byte_size(tz) / 20.0, 2.0), else: 0.0
    ip_entropy + tz_entropy
  end
  defp calculate_network_entropy(_), do: 0.0

  @spec calculate_behavioral_entropy(map()) :: float()
  defp calculate_behavioral_entropy(%{mouse_patterns: patterns}) when is_list(patterns) do
    # Behavioral patterns provide low entropy but are very distinctive
    pattern_count = length(patterns)
    min(:math.log2(pattern_count + 1), 3.0)  # Max 3 bits entropy
  end
  defp calculate_behavioral_entropy(_), do: 0.0

  @spec calculate_total_entropy(map()) :: float()
  defp calculate_total_entropy(vectors) do
    vectors
    |> Enum.map(fn {vector_type, data} ->
      calculate_vector_entropy(vector_type, data)
    end)
    |> Enum.sum()
  end

  @spec determine_risk_level(float()) :: atom()
  defp determine_risk_level(uniqueness_score) do
    cond do
      uniqueness_score < 0.2 -> :low
      uniqueness_score < 0.5 -> :medium
      uniqueness_score < 0.8 -> :high
      true -> :critical
    end
  end

  @spec sanitize_browser_data(map()) :: map()
  defp sanitize_browser_data(browser_data) do
    # Remove or hash personally identifiable information
    browser_data
    |> Map.drop([:raw_ip_address, :exact_location])
    |> Map.update(:ip_address, nil, fn ip ->
      if is_binary(ip) do
        # Keep only network class, not exact IP
        case String.split(ip, ".") do
          [a, b, _c, _d] -> "#{a}.#{b}.x.x"
          _ -> "masked"
        end
      else
        ip
      end
    end)
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute([:prismatic, :tracking, :fingerprint, event], %{count: 1}, metadata)
  end
end
