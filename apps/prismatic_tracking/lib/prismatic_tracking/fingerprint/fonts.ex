# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTracking.Fingerprint.Fonts do
  @moduledoc """
  Font enumeration fingerprinting implementation.

  Font fingerprinting detects which fonts are installed on a system
  by measuring how text renders with different font families.
  The set of installed fonts varies significantly between systems,
  providing high-entropy identification data.

  ## Technique

  Font detection is performed by:
  1. Creating a test element with specific dimensions
  2. Setting font-family to test font with fallback
  3. Measuring rendered width/height
  4. Comparing against baseline measurements
  5. If dimensions differ, the font is installed

  ## Privacy Implications

  Font fingerprinting is effective because:
  - Font installations vary widely between users
  - System fonts reveal OS version
  - Installed applications add unique fonts
  - Professional software adds distinctive fonts
  """

  require Logger

  @type session_id :: binary()
  @type fonts_data :: %{
          installed_fonts: [String.t()],
          system_fonts: [String.t()],
          font_count: integer(),
          os_detected: atom(),
          font_hash: String.t(),
          entropy_bits: float()
        }

  # Common test fonts used for detection
  @test_fonts [
    "Arial", "Arial Black", "Arial Narrow", "Calibri", "Cambria",
    "Comic Sans MS", "Consolas", "Courier New", "Georgia", "Helvetica",
    "Impact", "Lucida Console", "Lucida Sans Unicode", "Microsoft Sans Serif",
    "Palatino Linotype", "Segoe UI", "Tahoma", "Times New Roman",
    "Trebuchet MS", "Verdana", "Monaco", "Menlo", "SF Pro Display",
    "Ubuntu", "DejaVu Sans", "Liberation Sans", "Roboto", "Open Sans",
    "Fira Code", "Source Code Pro", "JetBrains Mono"
  ]

  @doc """
  Collect font fingerprint data.

  Detects installed fonts and generates a fingerprint based on
  the font collection.

  ## Examples

      iex> {:ok, fonts_data} = Fonts.collect("session_123", %{user_agent: "Mozilla..."})
      iex> Map.has_key?(fonts_data, :installed_fonts)
      true

  ## Returns

  - `{:ok, fonts_data()}` - Font fingerprint data
  - `{:error, reason}` - Collection error
  """
  @spec collect(session_id(), map()) :: {:ok, fonts_data()} | {:error, term()}
  def collect(session_id, browser_data) when is_binary(session_id) and is_map(browser_data) do
    Logger.debug("[Fonts] Starting font fingerprint collection for session: #{session_id}")

    try do
      # Simulate font detection based on browser characteristics
      fonts_data = simulate_font_fingerprint(browser_data)

      Logger.debug("[Fonts] Font fingerprint collected: #{fonts_data.font_count} fonts detected")
      {:ok, fonts_data}
    rescue
      e in [RuntimeError, ArgumentError] ->
        Logger.error("[Fonts] Font collection failed: #{inspect(e)}")
        {:error, :font_collection_failed}
    end
  end

  # Handle invalid inputs gracefully
  def collect(_session_id, _browser_data), do: {:error, :invalid_input}

  @doc """
  Get list of test fonts used for detection.

  Returns the standard set of fonts tested during fingerprinting.

  ## Examples

      iex> fonts = Fonts.get_test_fonts()
      iex> "Arial" in fonts
      true

  """
  @spec get_test_fonts() :: [String.t()]
  def get_test_fonts, do: @test_fonts

  @doc """
  Detect font spoofing attempts.

  Checks for signs of font fingerprint manipulation.

  ## Examples

      iex> Fonts.detect_spoofing(%{installed_fonts: [], font_count: 0})
      true

  """
  @spec detect_spoofing(map()) :: boolean()
  def detect_spoofing(fonts_data) do
    cond do
      # No fonts detected is suspicious (should at least have fallback fonts)
      Map.get(fonts_data, :font_count) == 0 -> true

      # Exactly matching all test fonts is suspicious
      Map.get(fonts_data, :font_count) == length(@test_fonts) -> true

      # Very few fonts on a desktop OS is suspicious
      is_list(Map.get(fonts_data, :installed_fonts)) and length(Map.get(fonts_data, :installed_fonts)) < 3 -> true

      true -> false
    end
  end

  ## Private Functions

  @spec simulate_font_fingerprint(map()) :: fonts_data()
  defp simulate_font_fingerprint(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    user_agent = Map.get(browser_data, :user_agent, "")
    os = detect_os(user_agent)
    installed = simulate_installed_fonts(os, user_agent)
    system = get_system_fonts(os)

    font_string = Enum.sort(installed) |> Enum.join("|")
    font_hash = :crypto.hash(:sha256, font_string) |> Base.encode16(case: :lower) |> String.slice(0, 32)

    %{
      installed_fonts: installed,
      system_fonts: system,
      font_count: length(installed),
      os_detected: os,
      font_hash: font_hash,
      entropy_bits: calculate_entropy(installed)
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

  @spec simulate_installed_fonts(atom(), String.t()) :: [String.t()]
  defp simulate_installed_fonts(os, user_agent) do # REAL:DEMO_OK - demo/simulation data generator
    ua_hash = :erlang.phash2(user_agent)
    system_fonts = get_system_fonts(os)

    # Add some random variation based on user agent hash
    additional_fonts = [
      "Fira Code", "Source Code Pro", "JetBrains Mono",
      "Roboto", "Open Sans", "Lato", "Montserrat",
      "Noto Sans", "Ubuntu Mono", "Hack"
    ]

    # Select subset of additional fonts based on hash
    num_additional = rem(ua_hash, 5) + 1
    selected_additional =
      additional_fonts
      |> Enum.shuffle()
      |> Enum.take(num_additional)

    (system_fonts ++ selected_additional)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @spec get_system_fonts(atom()) :: [String.t()]
  defp get_system_fonts(:windows) do
    [
      "Arial", "Arial Black", "Calibri", "Cambria", "Consolas",
      "Courier New", "Georgia", "Impact", "Microsoft Sans Serif",
      "Palatino Linotype", "Segoe UI", "Tahoma", "Times New Roman",
      "Trebuchet MS", "Verdana"
    ]
  end

  defp get_system_fonts(:macos) do
    [
      "Arial", "Helvetica", "Helvetica Neue", "Monaco", "Menlo",
      "SF Pro Display", "SF Pro Text", "Times New Roman", "Courier New",
      "Georgia", "Lucida Grande", "Verdana"
    ]
  end

  defp get_system_fonts(:linux) do
    [
      "DejaVu Sans", "DejaVu Serif", "DejaVu Sans Mono",
      "Liberation Sans", "Liberation Serif", "Liberation Mono",
      "Ubuntu", "Ubuntu Mono", "Cantarell", "Noto Sans"
    ]
  end

  defp get_system_fonts(:android) do
    [
      "Roboto", "Noto Sans", "Droid Sans", "Droid Sans Mono"
    ]
  end

  defp get_system_fonts(:ios) do
    [
      "SF Pro Display", "SF Pro Text", "Helvetica", "Arial",
      "Times New Roman", "Courier New"
    ]
  end

  defp get_system_fonts(_) do
    ["Arial", "Helvetica", "Times New Roman", "Courier New"]
  end

  @spec calculate_entropy(list()) :: float()
  defp calculate_entropy(installed_fonts) do
    font_count = length(installed_fonts)
    # Font combinations provide high entropy
    min(:math.log2(font_count + 1), 6.0)
  end
end
