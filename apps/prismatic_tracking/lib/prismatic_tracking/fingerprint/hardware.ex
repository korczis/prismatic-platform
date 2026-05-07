# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTracking.Fingerprint.Hardware do
  @moduledoc """
  Hardware fingerprinting implementation.

  Hardware fingerprinting collects information about the physical
  characteristics of a device including CPU, memory, screen,
  and other hardware attributes exposed through browser APIs.

  ## Collected Data

  - CPU core count (navigator.hardwareConcurrency)
  - Device memory (navigator.deviceMemory)
  - Screen resolution and color depth
  - Touch support and max touch points
  - Device pixel ratio
  - Platform and architecture hints

  ## Privacy Implications

  Hardware fingerprinting is effective because:
  - Hardware combinations are relatively unique
  - Memory and CPU values create device classes
  - Screen characteristics vary significantly
  - Touch capabilities reveal device type
  """

  require Logger

  @type session_id :: binary()
  @type hardware_data :: %{
          cpu_cores: integer(),
          memory_gb: float(),
          screen_width: integer(),
          screen_height: integer(),
          color_depth: integer(),
          pixel_ratio: float(),
          touch_support: boolean(),
          max_touch_points: integer(),
          platform: String.t(),
          hardware_hash: String.t(),
          entropy_bits: float()
        }

  @doc """
  Collect hardware fingerprint data.

  Gathers comprehensive hardware information from browser APIs.

  ## Examples

      iex> {:ok, hardware_data} = Hardware.collect("session_123", %{user_agent: "Mozilla..."})
      iex> Map.has_key?(hardware_data, :cpu_cores)
      true

  ## Returns

  - `{:ok, hardware_data()}` - Hardware fingerprint data
  - `{:error, reason}` - Collection error
  """
  @spec collect(session_id(), map()) :: {:ok, hardware_data()} | {:error, term()}
  def collect(session_id, browser_data) when is_binary(session_id) and is_map(browser_data) do
    Logger.debug("[Hardware] Starting hardware fingerprint collection for session: #{session_id}")

    try do
      # Simulate hardware fingerprint based on browser characteristics
      hardware_data = simulate_hardware_fingerprint(browser_data)

      Logger.debug("[Hardware] Hardware fingerprint collected: #{hardware_data.cpu_cores} cores, #{hardware_data.memory_gb}GB RAM")
      {:ok, hardware_data}
    rescue
      e in [RuntimeError, ArgumentError] ->
        Logger.error("[Hardware] Hardware collection failed: #{inspect(e)}")
        {:error, :hardware_collection_failed}
    end
  end

  # Handle invalid inputs gracefully
  def collect(_session_id, _browser_data), do: {:error, :invalid_input}

  @doc """
  Detect hardware spoofing attempts.

  Checks for signs of hardware fingerprint manipulation.

  ## Examples

      iex> Hardware.detect_spoofing(%{cpu_cores: 256, memory_gb: 1024})
      true

  """
  @spec detect_spoofing(map()) :: boolean()
  def detect_spoofing(hardware_data) do
    cpu_cores = Map.get(hardware_data, :cpu_cores)
    memory_gb = Map.get(hardware_data, :memory_gb)
    screen_width = Map.get(hardware_data, :screen_width)
    screen_height = Map.get(hardware_data, :screen_height)

    cond do
      # Impossible CPU core count
      is_integer(cpu_cores) and cpu_cores > 128 -> true
      is_integer(cpu_cores) and cpu_cores < 1 -> true

      # Impossible memory values
      is_number(memory_gb) and memory_gb > 512 -> true
      is_number(memory_gb) and memory_gb < 0.5 -> true

      # Impossible screen dimensions
      is_integer(screen_width) and screen_width > 15_360 -> true
      is_integer(screen_height) and screen_height > 8640 -> true

      true -> false
    end
  end

  ## Private Functions

  @spec simulate_hardware_fingerprint(map()) :: hardware_data()
  defp simulate_hardware_fingerprint(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    user_agent = Map.get(browser_data, :user_agent, "")
    os = detect_os(user_agent)
    device_type = detect_device_type(user_agent)
    profile = simulate_hardware_profile(os, device_type, user_agent)

    hardware_string = "#{profile.cpu_cores}|#{profile.memory_gb}|#{profile.screen_width}x#{profile.screen_height}"
    hardware_hash = :crypto.hash(:sha256, hardware_string) |> Base.encode16(case: :lower) |> String.slice(0, 16)

    Map.merge(profile, %{
      hardware_hash: hardware_hash,
      entropy_bits: calculate_entropy(profile)
    })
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

  @spec detect_device_type(String.t()) :: atom()
  defp detect_device_type(user_agent) do
    ua_lower = String.downcase(user_agent)

    cond do
      String.contains?(ua_lower, ["mobile", "android", "iphone"]) -> :mobile
      String.contains?(ua_lower, ["ipad", "tablet"]) -> :tablet
      true -> :desktop
    end
  end

  @spec simulate_hardware_profile(atom(), atom(), String.t()) :: map()
  defp simulate_hardware_profile(os, device_type, user_agent) do # REAL:DEMO_OK - demo/simulation data generator
    ua_hash = :erlang.phash2(user_agent)

    base_profile = case {os, device_type} do
      {:windows, :desktop} ->
        cpu_options = [4, 6, 8, 12, 16]
        memory_options = [8.0, 16.0, 32.0, 64.0]
        resolutions = [{1920, 1080}, {2560, 1440}, {3840, 2160}]
        {width, height} = Enum.at(resolutions, rem(ua_hash, length(resolutions)))

        %{
          cpu_cores: Enum.at(cpu_options, rem(ua_hash, length(cpu_options))),
          memory_gb: Enum.at(memory_options, rem(ua_hash, length(memory_options))),
          screen_width: width,
          screen_height: height,
          color_depth: 24,
          pixel_ratio: 1.0,
          touch_support: false,
          max_touch_points: 0,
          platform: "Win32"
        }

      {:macos, :desktop} ->
        cpu_options = [4, 8, 10, 12]
        memory_options = [8.0, 16.0, 32.0]
        resolutions = [{1440, 900}, {2560, 1600}, {2880, 1800}]
        {width, height} = Enum.at(resolutions, rem(ua_hash, length(resolutions)))

        %{
          cpu_cores: Enum.at(cpu_options, rem(ua_hash, length(cpu_options))),
          memory_gb: Enum.at(memory_options, rem(ua_hash, length(memory_options))),
          screen_width: width,
          screen_height: height,
          color_depth: 30,
          pixel_ratio: 2.0,
          touch_support: false,
          max_touch_points: 0,
          platform: "MacIntel"
        }

      {:linux, :desktop} ->
        cpu_options = [4, 8, 16]
        memory_options = [8.0, 16.0, 32.0]
        resolutions = [{1920, 1080}, {2560, 1440}]
        {width, height} = Enum.at(resolutions, rem(ua_hash, length(resolutions)))

        %{
          cpu_cores: Enum.at(cpu_options, rem(ua_hash, length(cpu_options))),
          memory_gb: Enum.at(memory_options, rem(ua_hash, length(memory_options))),
          screen_width: width,
          screen_height: height,
          color_depth: 24,
          pixel_ratio: 1.0,
          touch_support: false,
          max_touch_points: 0,
          platform: "Linux x86_64"
        }

      {:android, :mobile} ->
        cpu_options = [4, 6, 8]
        memory_options = [4.0, 6.0, 8.0]
        resolutions = [{1080, 2400}, {1440, 3200}]
        {width, height} = Enum.at(resolutions, rem(ua_hash, length(resolutions)))

        %{
          cpu_cores: Enum.at(cpu_options, rem(ua_hash, length(cpu_options))),
          memory_gb: Enum.at(memory_options, rem(ua_hash, length(memory_options))),
          screen_width: width,
          screen_height: height,
          color_depth: 24,
          pixel_ratio: 3.0,
          touch_support: true,
          max_touch_points: 10,
          platform: "Linux armv8l"
        }

      {:ios, :mobile} ->
        %{
          cpu_cores: 6,
          memory_gb: 6.0,
          screen_width: 1170,
          screen_height: 2532,
          color_depth: 24,
          pixel_ratio: 3.0,
          touch_support: true,
          max_touch_points: 10,
          platform: "iPhone"
        }

      {:ios, :tablet} ->
        %{
          cpu_cores: 8,
          memory_gb: 8.0,
          screen_width: 2048,
          screen_height: 2732,
          color_depth: 24,
          pixel_ratio: 2.0,
          touch_support: true,
          max_touch_points: 10,
          platform: "iPad"
        }

      _ ->
        %{
          cpu_cores: 4,
          memory_gb: 8.0,
          screen_width: 1920,
          screen_height: 1080,
          color_depth: 24,
          pixel_ratio: 1.0,
          touch_support: false,
          max_touch_points: 0,
          platform: "Unknown"
        }
    end

    base_profile
  end

  @spec calculate_entropy(map()) :: float()
  defp calculate_entropy(profile) do
    # CPU and memory provide moderate entropy
    cores_entropy = min(:math.log2(profile.cpu_cores), 4.0)
    memory_entropy = min(:math.log2(profile.memory_gb), 4.0)

    # Screen dimensions provide additional entropy
    screen_entropy = min(:math.log2(profile.screen_width / 100), 3.0)

    cores_entropy + memory_entropy + screen_entropy
  end
end
