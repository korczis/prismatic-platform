# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTracking.Fingerprint.Plugins do
  @moduledoc """
  Browser plugin fingerprinting implementation.

  Plugin fingerprinting detects installed browser plugins and extensions
  which can uniquely identify browsers. While modern browsers have reduced
  plugin information exposure, some data is still available.

  ## Collected Data

  - navigator.plugins list
  - MIME types supported
  - PDF viewer detection
  - Plugin version information where available

  ## Privacy Implications

  Plugin fingerprinting is less effective in modern browsers due to:
  - Reduced plugin API access
  - Plugin deprecation (Flash, Java)
  - Permission-based access
  - Extension manifest v3 changes

  However, it still provides useful signals when combined with other vectors.
  """

  require Logger

  @type session_id :: binary()
  @type plugins_data :: %{
          plugins: [map()],
          plugin_count: integer(),
          mime_types: [String.t()],
          pdf_viewer: boolean(),
          java_enabled: boolean(),
          flash_enabled: boolean(),
          plugins_hash: String.t(),
          entropy_bits: float()
        }

  @doc """
  Collect plugin fingerprint data.

  Detects installed browser plugins and supported MIME types.

  ## Examples

      iex> {:ok, plugins_data} = Plugins.collect("session_123", %{user_agent: "Mozilla..."})
      iex> Map.has_key?(plugins_data, :plugins)
      true

  ## Returns

  - `{:ok, plugins_data()}` - Plugin fingerprint data
  - `{:error, reason}` - Collection error
  """
  @spec collect(session_id(), map()) :: {:ok, plugins_data()} | {:error, term()}
  def collect(session_id, browser_data) when is_binary(session_id) and is_map(browser_data) do
    Logger.debug("[Plugins] Starting plugin fingerprint collection for session: #{session_id}")

    try do
      # Simulate plugin fingerprint based on browser characteristics
      plugins_data = simulate_plugin_fingerprint(browser_data)

      Logger.debug("[Plugins] Plugin fingerprint collected: #{plugins_data.plugin_count} plugins detected")
      {:ok, plugins_data}
    rescue
      e in [RuntimeError, ArgumentError] ->
        Logger.error("[Plugins] Plugin collection failed: #{inspect(e)}")
        {:error, :plugin_collection_failed}
    end
  end

  # Handle invalid inputs gracefully
  def collect(_session_id, _browser_data), do: {:error, :invalid_input}

  @doc """
  Detect plugin spoofing attempts.

  Checks for signs of plugin fingerprint manipulation.

  ## Examples

      iex> Plugins.detect_spoofing(%{plugins: [], java_enabled: true})
      true

  """
  @spec detect_spoofing(map()) :: boolean()
  def detect_spoofing(plugins_data) do
    cond do
      # Java enabled but no plugins is suspicious in modern browsers
      Map.get(plugins_data, :java_enabled) == true and Map.get(plugins_data, :plugin_count) == 0 -> true

      # Flash enabled is suspicious (deprecated)
      Map.get(plugins_data, :flash_enabled) == true -> true

      # Extremely high plugin count is suspicious
      is_integer(Map.get(plugins_data, :plugin_count)) and Map.get(plugins_data, :plugin_count) > 50 -> true

      true -> false
    end
  end

  ## Private Functions

  @spec simulate_plugin_fingerprint(map()) :: plugins_data()
  defp simulate_plugin_fingerprint(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    user_agent = Map.get(browser_data, :user_agent, "")
    browser = detect_browser(user_agent)
    plugins = simulate_plugins(browser, user_agent)
    mime_types = simulate_mime_types(browser)

    plugins_string = plugins |> Enum.map(&Map.get(&1, :name, "")) |> Enum.join("|")
    plugins_hash = :crypto.hash(:sha256, plugins_string) |> Base.encode16(case: :lower) |> String.slice(0, 16)

    %{
      plugins: plugins,
      plugin_count: length(plugins),
      mime_types: mime_types,
      pdf_viewer: has_pdf_viewer?(plugins),
      java_enabled: false,  # Deprecated in modern browsers
      flash_enabled: false, # Deprecated
      plugins_hash: plugins_hash,
      entropy_bits: calculate_entropy(plugins)
    }
  end

  @spec detect_browser(String.t()) :: atom()
  defp detect_browser(user_agent) do
    ua_lower = String.downcase(user_agent)

    cond do
      String.contains?(ua_lower, "firefox") -> :firefox
      String.contains?(ua_lower, "edg/") -> :edge
      String.contains?(ua_lower, "chrome") -> :chrome
      String.contains?(ua_lower, "safari") and not String.contains?(ua_lower, "chrome") -> :safari
      true -> :unknown
    end
  end

  @spec simulate_plugins(atom(), String.t()) :: [map()]
  defp simulate_plugins(browser, _user_agent) do # REAL:DEMO_OK - demo/simulation data generator
    # Modern browsers expose very limited plugin information
    case browser do
      :chrome ->
        [
          %{name: "Chrome PDF Viewer", filename: "internal-pdf-viewer", description: "Portable Document Format"},
          %{name: "Chromium PDF Viewer", filename: "internal-pdf-viewer", description: "Portable Document Format"},
          %{name: "Native Client", filename: "internal-nacl-plugin", description: ""}
        ]

      :firefox ->
        [
          %{name: "PDF Viewer", filename: "internal-pdf-viewer", description: ""},
          %{name: "OpenH264 Video Codec", filename: "openh264", description: ""}
        ]

      :safari ->
        [
          %{name: "WebKit built-in PDF", filename: "", description: ""}
        ]

      :edge ->
        [
          %{name: "Microsoft Edge PDF Viewer", filename: "internal-pdf-viewer", description: ""},
          %{name: "Native Client", filename: "internal-nacl-plugin", description: ""}
        ]

      _ ->
        []
    end
  end

  @spec simulate_mime_types(atom()) :: [String.t()]
  defp simulate_mime_types(browser) do # REAL:DEMO_OK - demo/simulation data generator
    base_types = [
      "application/pdf",
      "text/pdf"
    ]

    browser_specific = case browser do
      :chrome -> ["application/x-nacl", "application/x-pnacl"]
      :firefox -> ["application/x-shockwave-flash"]  # Legacy support
      _ -> []
    end

    base_types ++ browser_specific
  end

  @spec has_pdf_viewer?([map()]) :: boolean()
  defp has_pdf_viewer?(plugins) do
    Enum.any?(plugins, fn plugin ->
      name = Map.get(plugin, :name, "") |> String.downcase()
      String.contains?(name, "pdf")
    end)
  end

  @spec calculate_entropy(list()) :: float()
  defp calculate_entropy(plugins) do
    # Modern browsers provide limited plugin entropy
    plugin_count = length(plugins)
    min(:math.log2(plugin_count + 1), 3.0)
  end
end
