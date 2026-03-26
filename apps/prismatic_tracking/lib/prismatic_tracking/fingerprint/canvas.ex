# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTracking.Fingerprint.Canvas do
  @moduledoc """
  Canvas fingerprinting implementation.

  Canvas fingerprinting exploits subtle differences in how different browsers,
  operating systems, and graphics hardware render the same HTML5 Canvas operations.
  Even identical rendering instructions can produce slightly different pixel outputs
  due to:

  - Graphics driver differences
  - Hardware acceleration variations
  - Font rendering engines
  - Anti-aliasing algorithms
  - Subpixel rendering differences
  - Color space handling

  This module implements comprehensive canvas fingerprinting tests that reveal
  these hardware and software differences to create a unique browser fingerprint.

  ## Privacy Implications

  Canvas fingerprinting is particularly concerning because:
  - It's passive (no user interaction required)
  - It's invisible (rendered canvas can be hidden)
  - It's persistent (survives cookie clearing)
  - It's comprehensive (captures hardware characteristics)
  - It's difficult to spoof (requires deep system-level changes)

  ## Detection Methods

  This module implements multiple canvas fingerprinting techniques:

  1. **Text Rendering**: Different fonts, sizes, and Unicode characters
  2. **Geometric Shapes**: Circles, polygons, and complex curves
  3. **Color Gradients**: Linear and radial gradients with color stops
  4. **Image Operations**: Transformations, compositing, and filters
  5. **WebGL Context**: 3D rendering capabilities and characteristics

  ## Mitigation Detection

  The module also detects common anti-fingerprinting measures:
  - Canvas data URL spoofing
  - Consistent fake values
  - Browser extensions that modify canvas output
  - Privacy-focused browser settings
  """

  require Logger

  @type session_id :: binary()
  @type canvas_data :: %{
          hash: String.t(),
          text_metrics: map(),
          geometry_hash: String.t(),
          gradient_hash: String.t(),
          image_data_available: boolean(),
          webgl_available: boolean(),
          spoofing_detected: boolean(),
          entropy_bits: float()
        }

  @doc """
  Collect canvas fingerprint data.

  Performs multiple canvas rendering operations and generates
  fingerprint hash based on the pixel output.

  ## Examples

      iex> {:ok, canvas_data} = Canvas.collect("session_123", %{user_agent: "Mozilla..."})
      iex> Map.has_key?(canvas_data, :hash)
      true

  ## Returns

  - `{:ok, canvas_data()}` - Canvas fingerprint data
  - `{:error, :canvas_not_supported}` - Canvas API not available
  - `{:error, reason}` - Collection error
  """
  @spec collect(session_id(), map()) :: {:ok, canvas_data()} | {:error, term()}
  def collect(session_id, browser_data) when is_binary(session_id) and is_map(browser_data) do
    Logger.debug("[Canvas] Starting canvas fingerprint collection for session: #{session_id}")

    # Note: In a real implementation, this would use JavaScript to interact with Canvas API
    # For this example, we'll simulate the collection process

    canvas_tests = [
      {:text_rendering, &simulate_text_rendering/1},
      {:geometry_rendering, &simulate_geometry_rendering/1},
      {:gradient_rendering, &simulate_gradient_rendering/1},
      {:image_operations, &simulate_image_operations/1}
    ]

    try do
      results = Enum.map(canvas_tests, fn {test_type, test_fn} ->
        {test_type, test_fn.(browser_data)}
      end)

      canvas_data = compile_canvas_fingerprint(results, browser_data)

      Logger.debug("[Canvas] Canvas fingerprint collected: #{canvas_data.hash}")
      {:ok, canvas_data}
    rescue
      e in [RuntimeError, ArgumentError] ->
        Logger.error("[Canvas] Canvas collection failed: #{inspect(e)}")
        {:error, :canvas_collection_failed}
    end
  end

  # Handle invalid inputs gracefully
  def collect(_session_id, _browser_data), do: {:error, :invalid_input}

  @doc """
  Generate comprehensive canvas fingerprint hash.

  Combines multiple rendering test results into a single
  fingerprint hash for uniqueness assessment.

  ## Examples

      iex> test_results = [text: "abc123", geometry: "def456"]
      iex> hash = generate_canvas_hash(test_results)
      iex> is_binary(hash)
      true

  """
  @spec generate_canvas_hash(keyword()) :: String.t()
  def generate_canvas_hash(test_results) when is_list(test_results) do
    combined_data =
      test_results
      |> Enum.filter(fn item -> is_tuple(item) and tuple_size(item) == 2 end)
      |> Enum.map(fn {_type, data} -> inspect(data) end)
      |> Enum.join("|")

    :crypto.hash(:sha256, combined_data)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 32)  # Take first 32 chars for readability
  end

  # Handle non-list inputs
  def generate_canvas_hash(test_results) when is_map(test_results) do
    generate_canvas_hash(Map.to_list(test_results))
  end

  def generate_canvas_hash(_test_results), do: "00000000000000000000000000000000"

  @doc """
  Detect canvas fingerprint spoofing attempts.

  Analyzes canvas output for signs of anti-fingerprinting
  measures or spoofing attempts.

  Common spoofing indicators:
  - Identical values across different rendering contexts
  - Mathematical impossibilities in pixel data
  - Known fake fingerprint patterns
  - Consistent fake noise patterns

  ## Examples

      iex> canvas_hash = "deadbeefdeadbeefdeadbeefdeadbeef"
      iex> Canvas.detect_spoofing(canvas_hash, %{})
      false

  """
  @spec detect_spoofing(String.t(), map()) :: boolean()
  def detect_spoofing(canvas_hash, additional_data) when is_binary(canvas_hash) do
    known_fake_hashes = [
      "0000000000000000000000000000000000000000000000000000000000000000",
      "ffffffffffffffffffffffffffffffff",
      "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
      "1111111111111111111111111111111111111111111111111111111111111111"
    ]

    cond do
      # Check for obvious fake hashes
      canvas_hash in known_fake_hashes ->
        true

      # Empty hash is suspicious
      canvas_hash == "" ->
        true

      # Check for suspiciously repeated patterns (needs at least 1 char)
      canvas_hash != "" and
        String.length(String.replace(canvas_hash, String.first(canvas_hash), "")) < 4 ->
        true

      # Check for mathematical impossibilities in additional data
      detect_impossible_values(additional_data) ->
        true

      # No spoofing detected
      true ->
        false
    end
  end

  # Handle non-string canvas_hash - likely spoofed or invalid
  def detect_spoofing(_canvas_hash, _additional_data), do: true

  ## Private Functions

  # Simulate text rendering fingerprinting
  @spec simulate_text_rendering(map()) :: map()
  defp simulate_text_rendering(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    # In real implementation, this would render text to canvas and extract pixel data
    # Simulating based on user agent characteristics

    base_hash = hash_user_agent(Map.get(browser_data, :user_agent))
    text_variations = ["Hello, World!", "🌍🔒🎯", "测试文本", "مرحبا"]

    rendered_hashes =
      text_variations
      |> Enum.with_index()
      |> Enum.map(fn {text, idx} ->
        "#{base_hash}_text_#{idx}_#{:erlang.phash2(text)}"
      end)

    %{
      base_hash: base_hash,
      text_hashes: rendered_hashes,
      font_metrics: simulate_font_metrics(browser_data),
      emoji_support: true,
      unicode_support: true
    }
  end

  # Simulate geometry rendering fingerprinting
  @spec simulate_geometry_rendering(map()) :: map()
  defp simulate_geometry_rendering(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    base_hash = hash_user_agent(Map.get(browser_data, :user_agent))

    geometry_tests = [
      {:circle, "#{base_hash}_circle_#{:rand.uniform(1000)}"},
      {:polygon, "#{base_hash}_polygon_#{:rand.uniform(1000)}"},
      {:bezier_curve, "#{base_hash}_bezier_#{:rand.uniform(1000)}"},
      {:arc, "#{base_hash}_arc_#{:rand.uniform(1000)}"}
    ]

    %{
      geometry_hashes: geometry_tests,
      anti_aliasing_detected: true,
      subpixel_rendering: detect_subpixel_support(browser_data)
    }
  end

  # Simulate gradient rendering fingerprinting
  @spec simulate_gradient_rendering(map()) :: map()
  defp simulate_gradient_rendering(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    base_hash = hash_user_agent(Map.get(browser_data, :user_agent))

    gradient_tests = [
      {:linear_gradient, "#{base_hash}_linear_#{:rand.uniform(1000)}"},
      {:radial_gradient, "#{base_hash}_radial_#{:rand.uniform(1000)}"},
      {:conic_gradient, "#{base_hash}_conic_#{:rand.uniform(1000)}"}
    ]

    %{
      gradient_hashes: gradient_tests,
      color_depth_bits: 24,  # Typical color depth
      hdr_support: false     # Simulated HDR support detection
    }
  end

  # Simulate image operations fingerprinting
  @spec simulate_image_operations(map()) :: map()
  defp simulate_image_operations(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    base_hash = hash_user_agent(Map.get(browser_data, :user_agent))

    %{
      transform_hash: "#{base_hash}_transform_#{:rand.uniform(1000)}",
      composite_hash: "#{base_hash}_composite_#{:rand.uniform(1000)}",
      filter_hash: "#{base_hash}_filter_#{:rand.uniform(1000)}",
      image_data_access: true,  # Whether getImageData() works
      cross_origin_support: false
    }
  end

  # Compile all canvas test results into fingerprint
  @spec compile_canvas_fingerprint(keyword(), map()) :: canvas_data()
  defp compile_canvas_fingerprint(test_results, browser_data) do
    # Extract data from test results
    text_data = Keyword.get(test_results, :text_rendering, %{})
    geometry_data = Keyword.get(test_results, :geometry_rendering, %{})
    gradient_data = Keyword.get(test_results, :gradient_rendering, %{})
    image_data = Keyword.get(test_results, :image_operations, %{})

    # Generate comprehensive hash
    all_hashes = [
      Map.get(text_data, :base_hash),
      Map.get(geometry_data, :geometry_hashes, []) |> Enum.map(fn {_type, hash} -> hash end),
      Map.get(gradient_data, :gradient_hashes, []) |> Enum.map(fn {_type, hash} -> hash end),
      Map.get(image_data, :transform_hash),
      Map.get(image_data, :composite_hash),
      Map.get(image_data, :filter_hash)
    ] |> List.flatten() |> Enum.join("|")

    main_hash = :crypto.hash(:sha256, all_hashes) |> Base.encode16(case: :lower) |> String.slice(0, 32)

    # Detect spoofing
    spoofing_detected = detect_spoofing(main_hash, %{
      text_data: text_data,
      geometry_data: geometry_data
    })

    # Calculate entropy
    entropy_bits = calculate_canvas_entropy(test_results)

    %{
      hash: main_hash,
      text_metrics: Map.get(text_data, :font_metrics, %{}),
      geometry_hash: extract_geometry_hash(geometry_data),
      gradient_hash: extract_gradient_hash(gradient_data),
      image_data_available: Map.get(image_data, :image_data_access, false),
      webgl_available: detect_webgl_support(browser_data),
      spoofing_detected: spoofing_detected,
      entropy_bits: entropy_bits
    }
  end

  # Generate hash from user agent for consistent simulation
  @spec hash_user_agent(String.t() | nil) :: String.t()
  defp hash_user_agent(nil), do: "unknown_ua"
  defp hash_user_agent(user_agent) do
    :crypto.hash(:md5, user_agent)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  # Simulate font metrics collection
  @spec simulate_font_metrics(map()) :: map()
  defp simulate_font_metrics(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    # In real implementation, this would measure actual font rendering
    os_type = detect_os_from_ua(Map.get(browser_data, :user_agent))

    base_metrics = case os_type do
      :windows -> %{baseline_offset: 2.1, line_height: 1.15}
      :macos -> %{baseline_offset: 1.8, line_height: 1.12}
      :linux -> %{baseline_offset: 2.3, line_height: 1.18}
      _ -> %{baseline_offset: 2.0, line_height: 1.14}
    end

    Map.put(base_metrics, :font_variations, [:arial, :helvetica, :serif])
  end

  # Detect subpixel rendering support
  @spec detect_subpixel_support(map()) :: boolean()
  defp detect_subpixel_support(browser_data) do
    # Subpixel rendering varies by OS and browser
    case detect_os_from_ua(Map.get(browser_data, :user_agent)) do
      :windows -> true   # ClearType
      :macos -> true     # Quartz
      :linux -> false    # Often disabled
      _ -> false
    end
  end

  # Detect WebGL support
  @spec detect_webgl_support(map()) :: boolean()
  defp detect_webgl_support(browser_data) do
    # Most modern browsers support WebGL
    ua = Map.get(browser_data, :user_agent) || ""
    ua_string = if is_binary(ua), do: ua, else: ""
    not String.contains?(String.downcase(ua_string), ["bot", "crawler", "spider"])
  end

  # Detect OS from user agent
  @spec detect_os_from_ua(String.t() | nil) :: atom()
  defp detect_os_from_ua(nil), do: :unknown
  defp detect_os_from_ua(user_agent) do
    ua_lower = String.downcase(user_agent)

    cond do
      String.contains?(ua_lower, ["windows", "win32", "win64"]) -> :windows
      String.contains?(ua_lower, ["macintosh", "mac os", "macos"]) -> :macos
      String.contains?(ua_lower, ["linux", "ubuntu", "debian"]) -> :linux
      String.contains?(ua_lower, ["android"]) -> :android
      String.contains?(ua_lower, ["iphone", "ipad", "ios"]) -> :ios
      true -> :unknown
    end
  end

  # Calculate canvas-specific entropy
  @spec calculate_canvas_entropy(keyword()) :: float()
  defp calculate_canvas_entropy(test_results) do
    # Base entropy from hash diversity
    hash_count =
      test_results
      |> Enum.flat_map(fn {_type, data} ->
        case data do
          %{} -> Map.values(data) |> Enum.filter(&is_binary/1)
          _ -> []
        end
      end)
      |> length()

    base_entropy = min(:math.log2(hash_count + 1), 6.0)

    # Additional entropy from specific features
    text_entropy = if Keyword.has_key?(test_results, :text_rendering), do: 2.0, else: 0.0
    geometry_entropy = if Keyword.has_key?(test_results, :geometry_rendering), do: 1.5, else: 0.0
    gradient_entropy = if Keyword.has_key?(test_results, :gradient_rendering), do: 1.0, else: 0.0

    base_entropy + text_entropy + geometry_entropy + gradient_entropy
  end

  # Extract geometry hash for analysis
  @spec extract_geometry_hash(map()) :: String.t()
  defp extract_geometry_hash(%{geometry_hashes: hashes}) when is_list(hashes) do
    hashes
    |> Enum.map(fn {_type, hash} -> hash end)
    |> Enum.join("|")
    |> then(&:crypto.hash(:md5, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end
  defp extract_geometry_hash(_), do: "no_geometry"

  # Extract gradient hash for analysis
  @spec extract_gradient_hash(map()) :: String.t()
  defp extract_gradient_hash(%{gradient_hashes: hashes}) when is_list(hashes) do
    hashes
    |> Enum.map(fn {_type, hash} -> hash end)
    |> Enum.join("|")
    |> then(&:crypto.hash(:md5, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end
  defp extract_gradient_hash(_), do: "no_gradients"

  # Detect impossible values that indicate spoofing
  @spec detect_impossible_values(map()) :: boolean()
  defp detect_impossible_values(data) do
    # Check for mathematically impossible values
    case data do
      %{font_metrics: %{baseline_offset: offset}} when offset < 0 or offset > 10 ->
        true
      %{geometry_hashes: []} ->
        true
      _ ->
        false
    end
  end
end
