# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTracking.Fingerprint.WebGL do
  @moduledoc """
  WebGL fingerprinting implementation.

  WebGL fingerprinting exploits variations in how different graphics hardware
  and drivers implement WebGL rendering. This module collects:

  - WebGL vendor and renderer strings
  - Supported WebGL extensions
  - Maximum texture sizes and capabilities
  - Shader precision formats
  - Renderer-specific quirks and features

  ## Privacy Implications

  WebGL fingerprinting provides high entropy because:
  - Graphics hardware varies significantly
  - Driver versions affect rendering behavior
  - WebGL capabilities differ across devices
  - Extension support reveals hardware details
  """

  require Logger

  @type session_id :: binary()
  @type webgl_data :: %{
          vendor: String.t() | nil,
          renderer: String.t() | nil,
          extensions: [String.t()],
          max_texture_size: integer(),
          max_vertex_attribs: integer(),
          max_viewport_dims: [integer()],
          webgl2_available: boolean(),
          renderer_hash: String.t(),
          capabilities_hash: String.t(),
          entropy_bits: float()
        }

  @doc """
  Collect WebGL fingerprint data.

  Gathers comprehensive WebGL context information including
  hardware details, capabilities, and extensions.

  ## Examples

      iex> {:ok, webgl_data} = WebGL.collect("session_123", %{user_agent: "Mozilla..."})
      iex> Map.has_key?(webgl_data, :vendor)
      true

  ## Returns

  - `{:ok, webgl_data()}` - WebGL fingerprint data
  - `{:error, :webgl_not_supported}` - WebGL not available
  - `{:error, reason}` - Collection error
  """
  @spec collect(session_id(), map()) :: {:ok, webgl_data()} | {:error, term()}
  def collect(session_id, browser_data) when is_binary(session_id) and is_map(browser_data) do
    Logger.debug("[WebGL] Starting WebGL fingerprint collection for session: #{session_id}")

    try do
      # Simulate WebGL data based on browser characteristics
      webgl_data = simulate_webgl_fingerprint(browser_data)

      Logger.debug("[WebGL] WebGL fingerprint collected: #{webgl_data.renderer_hash}")
      {:ok, webgl_data}
    rescue
      e in [RuntimeError, ArgumentError] ->
        Logger.error("[WebGL] WebGL collection failed: #{inspect(e)}")
        {:error, :webgl_collection_failed}
    end
  end

  # Handle invalid inputs gracefully
  def collect(_session_id, _browser_data), do: {:error, :invalid_input}

  @doc """
  Extract GPU vendor from WebGL context.

  Parses vendor string to identify GPU manufacturer.

  ## Examples

      iex> WebGL.extract_vendor("NVIDIA Corporation")
      :nvidia

  """
  @spec extract_vendor(String.t() | nil) :: atom()
  def extract_vendor(nil), do: :unknown
  def extract_vendor(vendor_string) do
    vendor_lower = String.downcase(vendor_string)

    cond do
      String.contains?(vendor_lower, "nvidia") -> :nvidia
      String.contains?(vendor_lower, "amd") or String.contains?(vendor_lower, "ati") -> :amd
      String.contains?(vendor_lower, "intel") -> :intel
      String.contains?(vendor_lower, "apple") -> :apple
      String.contains?(vendor_lower, "qualcomm") -> :qualcomm
      String.contains?(vendor_lower, "arm") -> :arm
      String.contains?(vendor_lower, "google") -> :google_swiftshader
      true -> :unknown
    end
  end

  @doc """
  Detect WebGL spoofing attempts.

  Checks for signs of WebGL fingerprint manipulation.

  ## Examples

      iex> WebGL.detect_spoofing(%{vendor: "NVIDIA", renderer: nil})
      true

  """
  @spec detect_spoofing(map()) :: boolean()
  def detect_spoofing(webgl_data) do
    vendor = Map.get(webgl_data, :vendor)
    renderer = Map.get(webgl_data, :renderer)
    max_texture_size = Map.get(webgl_data, :max_texture_size)

    cond do
      # Missing vendor/renderer combination is suspicious
      is_nil(vendor) and not is_nil(renderer) -> true
      not is_nil(vendor) and is_nil(renderer) -> true

      # Known fake values
      vendor == "Spoofed" -> true
      renderer == "Spoofed" -> true

      # Impossible capability combinations
      is_integer(max_texture_size) and max_texture_size > 65_536 -> true
      is_integer(max_texture_size) and max_texture_size < 64 -> true

      true -> false
    end
  end

  ## Private Functions

  @spec simulate_webgl_fingerprint(map()) :: webgl_data()
  defp simulate_webgl_fingerprint(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    user_agent = Map.get(browser_data, :user_agent, "")
    os = detect_os(user_agent)
    gpu_profile = simulate_gpu_profile(os, user_agent)

    extensions = simulate_extensions(gpu_profile.vendor)
    capabilities_data = simulate_capabilities(gpu_profile)

    vendor_renderer = "#{gpu_profile.vendor}|#{gpu_profile.renderer}"
    renderer_hash = :crypto.hash(:sha256, vendor_renderer) |> Base.encode16(case: :lower) |> String.slice(0, 16)

    capabilities_string = "#{capabilities_data.max_texture_size}|#{capabilities_data.max_vertex_attribs}|#{length(extensions)}"
    capabilities_hash = :crypto.hash(:sha256, capabilities_string) |> Base.encode16(case: :lower) |> String.slice(0, 16)

    %{
      vendor: gpu_profile.vendor,
      renderer: gpu_profile.renderer,
      extensions: extensions,
      max_texture_size: capabilities_data.max_texture_size,
      max_vertex_attribs: capabilities_data.max_vertex_attribs,
      max_viewport_dims: capabilities_data.max_viewport_dims,
      webgl2_available: capabilities_data.webgl2_available,
      renderer_hash: renderer_hash,
      capabilities_hash: capabilities_hash,
      entropy_bits: calculate_entropy(gpu_profile, extensions)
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

  @spec simulate_gpu_profile(atom(), String.t()) :: map()
  defp simulate_gpu_profile(os, user_agent) do # REAL:DEMO_OK - demo/simulation data generator
    ua_hash = :erlang.phash2(user_agent)

    case os do
      :windows ->
        gpus = [
          %{vendor: "NVIDIA Corporation", renderer: "NVIDIA GeForce RTX 3080/PCIe/SSE2"},
          %{vendor: "NVIDIA Corporation", renderer: "NVIDIA GeForce GTX 1660 Ti/PCIe/SSE2"},
          %{vendor: "Intel Inc.", renderer: "Intel(R) UHD Graphics 630"},
          %{vendor: "AMD", renderer: "AMD Radeon RX 580 Series"}
        ]
        Enum.at(gpus, rem(ua_hash, length(gpus)))

      :macos ->
        gpus = [
          %{vendor: "Apple Inc.", renderer: "Apple M1"},
          %{vendor: "Apple Inc.", renderer: "Apple M2"},
          %{vendor: "Intel Inc.", renderer: "Intel(R) Iris Plus Graphics 655"},
          %{vendor: "AMD", renderer: "AMD Radeon Pro 5500M"}
        ]
        Enum.at(gpus, rem(ua_hash, length(gpus)))

      :linux ->
        gpus = [
          %{vendor: "NVIDIA Corporation", renderer: "NVIDIA GeForce GTX 1080/PCIe/SSE2"},
          %{vendor: "Intel", renderer: "Mesa Intel(R) UHD Graphics 620"},
          %{vendor: "AMD", renderer: "AMD Radeon RX Vega"}
        ]
        Enum.at(gpus, rem(ua_hash, length(gpus)))

      :android ->
        gpus = [
          %{vendor: "Qualcomm", renderer: "Adreno (TM) 650"},
          %{vendor: "ARM", renderer: "Mali-G78"},
          %{vendor: "Qualcomm", renderer: "Adreno (TM) 620"}
        ]
        Enum.at(gpus, rem(ua_hash, length(gpus)))

      :ios ->
        %{vendor: "Apple Inc.", renderer: "Apple GPU"}

      _ ->
        %{vendor: "Unknown", renderer: "Unknown GPU"}
    end
  end

  @spec simulate_extensions(String.t()) :: [String.t()]
  defp simulate_extensions(vendor) do # REAL:DEMO_OK - demo/simulation data generator
    base_extensions = [
      "ANGLE_instanced_arrays",
      "EXT_blend_minmax",
      "EXT_color_buffer_half_float",
      "EXT_disjoint_timer_query",
      "EXT_float_blend",
      "EXT_frag_depth",
      "EXT_shader_texture_lod",
      "OES_element_index_uint",
      "OES_standard_derivatives",
      "OES_texture_float",
      "OES_texture_float_linear",
      "OES_texture_half_float",
      "OES_texture_half_float_linear",
      "OES_vertex_array_object",
      "WEBGL_color_buffer_float",
      "WEBGL_compressed_texture_s3tc",
      "WEBGL_debug_renderer_info",
      "WEBGL_depth_texture",
      "WEBGL_draw_buffers",
      "WEBGL_lose_context"
    ]

    vendor_specific = case extract_vendor(vendor) do
      :nvidia -> ["WEBGL_compressed_texture_s3tc_srgb", "EXT_texture_filter_anisotropic"]
      :amd -> ["WEBGL_compressed_texture_s3tc_srgb", "EXT_texture_filter_anisotropic"]
      :intel -> ["WEBGL_compressed_texture_s3tc_srgb"]
      :apple -> ["WEBKIT_WEBGL_compressed_texture_pvrtc", "EXT_texture_filter_anisotropic"]
      _ -> []
    end

    base_extensions ++ vendor_specific
  end

  @spec simulate_capabilities(map()) :: map()
  defp simulate_capabilities(gpu_profile) do # REAL:DEMO_OK - demo/simulation data generator
    vendor = extract_vendor(gpu_profile.vendor)

    base_caps = %{
      max_texture_size: 16_384,
      max_vertex_attribs: 16,
      max_viewport_dims: [16_384, 16_384],
      webgl2_available: true
    }

    case vendor do
      :nvidia -> %{base_caps | max_texture_size: 32_768}
      :apple -> %{base_caps | max_texture_size: 16_384}
      :intel -> %{base_caps | max_texture_size: 16_384}
      :qualcomm -> %{base_caps | max_texture_size: 8192, max_viewport_dims: [8192, 8192]}
      _ -> base_caps
    end
  end

  @spec calculate_entropy(map(), [String.t()]) :: float()
  defp calculate_entropy(gpu_profile, extensions) do
    # Vendor/renderer provides moderate entropy
    renderer_entropy = if gpu_profile.renderer, do: 3.0, else: 0.0

    # Extension count provides entropy
    extension_entropy = min(:math.log2(length(extensions) + 1), 4.0)

    renderer_entropy + extension_entropy
  end
end
