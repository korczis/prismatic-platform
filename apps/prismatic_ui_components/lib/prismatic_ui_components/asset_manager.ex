defmodule PrismaticUiComponents.AssetManager do
  @moduledoc """
  Asset management for UI components including CSS generation,
  npm package creation, and CDN deployment preparation.
  """

  use GenServer

  # Client API

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @doc """
  Generate CSS styles for a specific component.
  """
  def generate_component_styles(component) do
    GenServer.call(__MODULE__, {:generate_styles, component})
  end

  @doc """
  Create npm packages from generated component libraries.
  """
  def create_npm_packages(library_paths) do
    GenServer.call(__MODULE__, {:create_packages, library_paths})
  end

  @doc """
  Prepare assets for CDN deployment.
  """
  def prepare_cdn_assets(output_path) do
    GenServer.call(__MODULE__, {:prepare_cdn, output_path})
  end

  @doc """
  Generate unified CSS bundle for all components.
  """
  def generate_unified_css(components, output_path) do
    GenServer.call(__MODULE__, {:generate_unified_css, components, output_path})
  end

  # Server Implementation

  @impl true
  def init([]) do
    {:ok, %{}}
  end

  @impl true
  def handle_call({:generate_styles, component}, _from, state) do
    result = do_generate_component_styles(component)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:create_packages, library_paths}, _from, state) do
    result = do_create_npm_packages(library_paths)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:prepare_cdn, output_path}, _from, state) do
    result = do_prepare_cdn_assets(output_path)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:generate_unified_css, components, output_path}, _from, state) do
    result = do_generate_unified_css(components, output_path)
    {:reply, result, state}
  end

  # Private Implementation

  defp do_generate_component_styles(component) do
    base_styles = generate_base_component_styles()
    component_specific_styles = generate_component_specific_styles(component)
    responsive_styles = generate_responsive_styles(component)
    theme_styles = generate_theme_styles(component)

    """
    /* #{component.name} Component Styles */

    #{base_styles}

    #{component_specific_styles}

    #{responsive_styles}

    #{theme_styles}
    """
  end

  defp do_create_npm_packages(library_paths) do
    try do
      packages = Enum.map(library_paths, &create_single_npm_package/1)
      {:ok, packages}
    rescue
      error -> {:error, error}
    end
  end

  defp do_prepare_cdn_assets(output_path) do
    try do
      File.mkdir_p!(output_path)

      # Generate minified versions
      minified_js = generate_minified_js()
      minified_css = generate_minified_css()

      # Write CDN files
      File.write!(Path.join(output_path, "web-components.js"), minified_js)
      File.write!(Path.join(output_path, "styles.css"), minified_css)

      # Generate version manifest
      manifest = generate_version_manifest()
      File.write!(Path.join(output_path, "manifest.json"), Jason.encode!(manifest, pretty: true))

      {:ok, output_path}
    rescue
      error -> {:error, error}
    end
  end

  defp do_generate_unified_css(components, output_path) do
    try do
      File.mkdir_p!(output_path)

      unified_css = """
      /*
       * Prismatic UI Components - Unified CSS Bundle
       * Version: 0.6.0
       * Generated: #{DateTime.utc_now() |> DateTime.to_iso8601()}
       */

      #{generate_css_reset()}

      #{generate_base_utilities()}

      #{generate_theme_variables()}

      #{components
      |> Enum.map(&do_generate_component_styles/1)
      |> Enum.join("\n\n")}

      #{generate_responsive_utilities()}

      #{generate_animation_utilities()}
      """

      css_path = Path.join(output_path, "prismatic-ui-components.css")
      File.write!(css_path, unified_css)

      # Generate minified version
      minified_css = minify_css(unified_css)
      minified_path = Path.join(output_path, "prismatic-ui-components.min.css")
      File.write!(minified_path, minified_css)

      {:ok, %{full: css_path, minified: minified_path}}
    rescue
      error -> {:error, error}
    end
  end

  defp create_single_npm_package(library_path) do
    package_json_path = Path.join(library_path, "package.json")

    if File.exists?(package_json_path) do
      package_json = File.read!(package_json_path) |> Jason.decode!()
      package_name = package_json["name"]

      # Run npm pack equivalent
      tarball_name = create_tarball(library_path, package_name, package_json["version"])

      %{
        name: package_name,
        version: package_json["version"],
        path: library_path,
        tarball: tarball_name
      }
    else
      {:error, "package.json not found in #{library_path}"}
    end
  end

  defp create_tarball(library_path, package_name, version) do
    # Simplified tarball creation - in production would use proper npm pack
    sanitized_name = String.replace(package_name, ~r/[@\/]/, "-")
    tarball_name = "#{sanitized_name}-#{version}.tgz"
    tarball_path = Path.join(library_path, tarball_name)

    # Create a simple archive (in real implementation would use proper tar)
    File.touch!(tarball_path)
    tarball_name
  end

  # CSS Generation Functions

  defp generate_base_component_styles do
    """
    .prismatic-component {
      box-sizing: border-box;
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      line-height: 1.5;
    }

    .prismatic-component *,
    .prismatic-component *::before,
    .prismatic-component *::after {
      box-sizing: inherit;
    }
    """
  end

  defp generate_component_specific_styles(component) do
    case component.name do
      "SecurityRatingCard" -> security_rating_card_styles()
      "IntelligenceGrid" -> intelligence_grid_styles()
      "RiskHeatmap" -> risk_heatmap_styles()
      "NetworkGraph" -> network_graph_styles()
      _ -> default_component_styles(component)
    end
  end

  defp security_rating_card_styles do
    """
    .security-rating-card {
      background: var(--prismatic-card-bg, #ffffff);
      border: 1px solid var(--prismatic-border-color, #e5e7eb);
      border-radius: var(--prismatic-border-radius, 12px);
      padding: var(--prismatic-spacing-6, 24px);
      box-shadow: var(--prismatic-shadow-lg, 0 10px 15px -3px rgba(0, 0, 0, 0.1));
      transition: all 0.2s ease-in-out;
    }

    .security-rating-card:hover {
      box-shadow: var(--prismatic-shadow-xl, 0 20px 25px -5px rgba(0, 0, 0, 0.1));
    }

    .security-rating-grade {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      width: 3rem;
      height: 3rem;
      border-radius: 50%;
      font-weight: 700;
      font-size: 1.5rem;
      border: 2px solid;
    }

    .security-rating-grade.grade-a {
      background-color: var(--prismatic-green-50, #f0fdf4);
      color: var(--prismatic-green-700, #15803d);
      border-color: var(--prismatic-green-200, #bbf7d0);
    }

    .security-rating-grade.grade-b {
      background-color: var(--prismatic-blue-50, #eff6ff);
      color: var(--prismatic-blue-700, #1d4ed8);
      border-color: var(--prismatic-blue-200, #bfdbfe);
    }

    .security-rating-grade.grade-c {
      background-color: var(--prismatic-yellow-50, #fefce8);
      color: var(--prismatic-yellow-700, #a16207);
      border-color: var(--prismatic-yellow-200, #fde047);
    }

    .security-rating-grade.grade-d {
      background-color: var(--prismatic-orange-50, #fff7ed);
      color: var(--prismatic-orange-700, #c2410c);
      border-color: var(--prismatic-orange-200, #fed7aa);
    }

    .security-rating-grade.grade-f {
      background-color: var(--prismatic-red-50, #fef2f2);
      color: var(--prismatic-red-700, #b91c1c);
      border-color: var(--prismatic-red-200, #fecaca);
    }

    .security-factor {
      display: flex;
      align-items: center;
      justify-content: space-between;
      padding: var(--prismatic-spacing-3, 12px);
      background-color: var(--prismatic-gray-50, #f9fafb);
      border-radius: var(--prismatic-border-radius-lg, 8px);
      transition: all 0.2s ease-in-out;
      cursor: pointer;
      margin-bottom: var(--prismatic-spacing-2, 8px);
    }

    .security-factor:hover {
      background-color: var(--prismatic-gray-100, #f3f4f6);
      transform: translateY(-1px);
    }

    .security-factor.severity-low {
      border-left: 4px solid var(--prismatic-green-500, #10b981);
    }

    .security-factor.severity-medium {
      border-left: 4px solid var(--prismatic-yellow-500, #f59e0b);
    }

    .security-factor.severity-high {
      border-left: 4px solid var(--prismatic-red-500, #ef4444);
    }

    .security-factor.severity-critical {
      border-left: 4px solid var(--prismatic-red-700, #b91c1c);
    }
    """
  end

  defp intelligence_grid_styles do
    """
    .intelligence-grid {
      background: var(--prismatic-card-bg, #ffffff);
      border: 1px solid var(--prismatic-border-color, #e5e7eb);
      border-radius: var(--prismatic-border-radius, 12px);
      overflow: hidden;
      box-shadow: var(--prismatic-shadow-lg, 0 10px 15px -3px rgba(0, 0, 0, 0.1));
    }

    .intelligence-grid-header {
      background-color: var(--prismatic-gray-50, #f9fafb);
      padding: var(--prismatic-spacing-4, 16px) var(--prismatic-spacing-6, 24px);
      border-bottom: 1px solid var(--prismatic-border-color, #e5e7eb);
    }

    .intelligence-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      padding: var(--prismatic-spacing-4, 16px) var(--prismatic-spacing-6, 24px);
      border-bottom: 1px solid var(--prismatic-border-color, #e5e7eb);
      transition: background-color 0.2s ease-in-out;
      cursor: pointer;
    }

    .intelligence-row:hover {
      background-color: var(--prismatic-gray-50, #f9fafb);
    }

    .intelligence-type {
      display: inline-flex;
      align-items: center;
      padding: 0.25rem 0.625rem;
      border-radius: 9999px;
      font-size: 0.75rem;
      font-weight: 500;
      text-transform: uppercase;
    }

    .intelligence-type.type-ip {
      background-color: var(--prismatic-blue-100, #dbeafe);
      color: var(--prismatic-blue-800, #1e40af);
    }

    .intelligence-type.type-domain {
      background-color: var(--prismatic-green-100, #dcfce7);
      color: var(--prismatic-green-800, #166534);
    }

    .intelligence-type.type-hash {
      background-color: var(--prismatic-purple-100, #e9d5ff);
      color: var(--prismatic-purple-800, #6b21a8);
    }

    .intelligence-type.type-email {
      background-color: var(--prismatic-yellow-100, #fef3c7);
      color: var(--prismatic-yellow-800, #92400e);
    }

    .threat-score-bar {
      width: 5rem;
      height: 0.5rem;
      background-color: var(--prismatic-gray-200, #e5e7eb);
      border-radius: 9999px;
      overflow: hidden;
    }

    .threat-score-fill {
      height: 100%;
      border-radius: 9999px;
      transition: width 0.5s ease-in-out;
    }

    .threat-score-fill.score-high {
      background-color: var(--prismatic-red-500, #ef4444);
    }

    .threat-score-fill.score-medium {
      background-color: var(--prismatic-yellow-500, #f59e0b);
    }

    .threat-score-fill.score-low {
      background-color: var(--prismatic-green-500, #10b981);
    }
    """
  end

  defp risk_heatmap_styles do
    """
    .risk-heatmap {
      background: var(--prismatic-card-bg, #ffffff);
      border: 1px solid var(--prismatic-border-color, #e5e7eb);
      border-radius: var(--prismatic-border-radius, 12px);
      padding: var(--prismatic-spacing-6, 24px);
      box-shadow: var(--prismatic-shadow-lg, 0 10px 15px -3px rgba(0, 0, 0, 0.1));
    }

    .risk-heatmap-grid {
      display: grid;
      gap: 0.25rem;
      grid-template-columns: repeat(auto-fit, minmax(4rem, 1fr));
    }

    .risk-cell {
      position: relative;
      width: 4rem;
      height: 4rem;
      border-radius: var(--prismatic-border-radius-lg, 8px);
      display: flex;
      align-items: center;
      justify-content: center;
      color: white;
      font-size: 0.875rem;
      font-weight: 500;
      cursor: pointer;
      transition: all 0.2s ease-in-out;
    }

    .risk-cell:hover {
      transform: scale(1.05);
    }

    .risk-cell-tooltip {
      position: absolute;
      bottom: 100%;
      left: 50%;
      transform: translateX(-50%);
      margin-bottom: 0.5rem;
      padding: 0.75rem 1rem;
      background-color: var(--prismatic-gray-900, #111827);
      color: white;
      font-size: 0.75rem;
      border-radius: var(--prismatic-border-radius-lg, 8px);
      opacity: 0;
      pointer-events: none;
      transition: opacity 0.2s ease-in-out;
      z-index: 20;
      white-space: nowrap;
    }

    .risk-cell:hover .risk-cell-tooltip {
      opacity: 1;
    }

    .risk-cell-tooltip::after {
      content: '';
      position: absolute;
      top: 100%;
      left: 50%;
      transform: translateX(-50%);
      border-width: 0.25rem;
      border-style: solid;
      border-color: var(--prismatic-gray-900, #111827) transparent transparent transparent;
    }
    """
  end

  defp network_graph_styles do
    """
    .network-graph {
      background: var(--prismatic-card-bg, #ffffff);
      border: 1px solid var(--prismatic-border-color, #e5e7eb);
      border-radius: var(--prismatic-border-radius, 12px);
      padding: var(--prismatic-spacing-6, 24px);
      box-shadow: var(--prismatic-shadow-lg, 0 10px 15px -3px rgba(0, 0, 0, 0.1));
    }

    .network-graph-container {
      position: relative;
      background-color: var(--prismatic-gray-50, #f9fafb);
      border-radius: var(--prismatic-border-radius-lg, 8px);
      overflow: hidden;
    }

    .network-controls {
      position: absolute;
      top: 1rem;
      right: 1rem;
      display: flex;
      flex-direction: column;
      gap: 0.5rem;
      z-index: 10;
    }

    .network-control-btn {
      padding: 0.5rem;
      background-color: var(--prismatic-card-bg, #ffffff);
      border: 1px solid var(--prismatic-border-color, #e5e7eb);
      border-radius: var(--prismatic-border-radius, 6px);
      box-shadow: var(--prismatic-shadow-sm, 0 1px 2px rgba(0, 0, 0, 0.05));
      cursor: pointer;
      transition: background-color 0.2s ease-in-out;
    }

    .network-control-btn:hover {
      background-color: var(--prismatic-gray-50, #f9fafb);
    }

    .network-node {
      cursor: pointer;
      transition: all 0.2s ease-in-out;
    }

    .network-node:hover {
      filter: brightness(1.2);
      transform: scale(1.1);
    }

    .network-edge {
      stroke: var(--prismatic-gray-400, #9ca3af);
      transition: stroke 0.2s ease-in-out;
    }

    .network-edge:hover {
      stroke: var(--prismatic-gray-600, #4b5563);
    }
    """
  end

  defp default_component_styles(component) do
    css_classes = Map.get(component, :css_classes, [])

    css_classes
    |> Enum.map(fn class_name ->
      """
      .#{class_name} {
        /* Styles for #{class_name} */
        transition: all 0.2s ease-in-out;
      }
      """
    end)
    |> Enum.join("\n")
  end

  defp generate_responsive_styles(component) do
    """
    /* Responsive Styles for #{component.name} */

    @media (min-width: 640px) {
      .#{String.downcase(component.name)} {
        /* Small screens and up */
      }
    }

    @media (min-width: 768px) {
      .#{String.downcase(component.name)} {
        /* Medium screens and up */
      }
    }

    @media (min-width: 1024px) {
      .#{String.downcase(component.name)} {
        /* Large screens and up */
      }
    }

    @media (min-width: 1280px) {
      .#{String.downcase(component.name)} {
        /* Extra large screens and up */
      }
    }
    """
  end

  defp generate_theme_styles(component) do
    """
    /* Theme Styles for #{component.name} */

    @media (prefers-color-scheme: dark) {
      .#{String.downcase(component.name)} {
        --prismatic-card-bg: #1f2937;
        --prismatic-border-color: #374151;
        --prismatic-text-primary: #f9fafb;
        --prismatic-text-secondary: #d1d5db;
      }
    }

    .theme-light .#{String.downcase(component.name)} {
      --prismatic-card-bg: #ffffff;
      --prismatic-border-color: #e5e7eb;
      --prismatic-text-primary: #111827;
      --prismatic-text-secondary: #6b7280;
    }

    .theme-dark .#{String.downcase(component.name)} {
      --prismatic-card-bg: #1f2937;
      --prismatic-border-color: #374151;
      --prismatic-text-primary: #f9fafb;
      --prismatic-text-secondary: #d1d5db;
    }
    """
  end

  defp generate_css_reset do
    """
    /* CSS Reset for Prismatic UI Components */

    .prismatic-ui *,
    .prismatic-ui *::before,
    .prismatic-ui *::after {
      box-sizing: border-box;
    }

    .prismatic-ui {
      line-height: 1.5;
      -webkit-text-size-adjust: 100%;
      tab-size: 4;
      font-family: ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont,
        "Segoe UI", Roboto, "Helvetica Neue", Arial, "Noto Sans", sans-serif,
        "Apple Color Emoji", "Segoe UI Emoji", "Segoe UI Symbol", "Noto Color Emoji";
    }
    """
  end

  defp generate_base_utilities do
    """
    /* Base Utilities */

    .prismatic-btn {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      border-radius: var(--prismatic-border-radius, 6px);
      padding: var(--prismatic-spacing-2, 8px) var(--prismatic-spacing-4, 16px);
      font-size: 0.875rem;
      font-weight: 500;
      transition: all 0.2s ease-in-out;
      cursor: pointer;
      border: none;
      outline: none;
    }

    .prismatic-btn-primary {
      background-color: var(--prismatic-primary-600, #2563eb);
      color: white;
    }

    .prismatic-btn-primary:hover {
      background-color: var(--prismatic-primary-700, #1d4ed8);
    }

    .prismatic-btn-secondary {
      background-color: transparent;
      color: var(--prismatic-gray-700, #374151);
      border: 1px solid var(--prismatic-border-color, #e5e7eb);
    }

    .prismatic-btn-secondary:hover {
      background-color: var(--prismatic-gray-50, #f9fafb);
    }
    """
  end

  defp generate_theme_variables do
    """
    /* Theme Variables */

    :root {
      /* Primary Colors */
      --prismatic-primary-50: #eff6ff;
      --prismatic-primary-100: #dbeafe;
      --prismatic-primary-200: #bfdbfe;
      --prismatic-primary-300: #93c5fd;
      --prismatic-primary-400: #60a5fa;
      --prismatic-primary-500: #3b82f6;
      --prismatic-primary-600: #2563eb;
      --prismatic-primary-700: #1d4ed8;
      --prismatic-primary-800: #1e40af;
      --prismatic-primary-900: #1e3a8a;

      /* Gray Colors */
      --prismatic-gray-50: #f9fafb;
      --prismatic-gray-100: #f3f4f6;
      --prismatic-gray-200: #e5e7eb;
      --prismatic-gray-300: #d1d5db;
      --prismatic-gray-400: #9ca3af;
      --prismatic-gray-500: #6b7280;
      --prismatic-gray-600: #4b5563;
      --prismatic-gray-700: #374151;
      --prismatic-gray-800: #1f2937;
      --prismatic-gray-900: #111827;

      /* Semantic Colors */
      --prismatic-green-50: #f0fdf4;
      --prismatic-green-100: #dcfce7;
      --prismatic-green-200: #bbf7d0;
      --prismatic-green-500: #22c55e;
      --prismatic-green-700: #15803d;
      --prismatic-green-800: #166534;

      --prismatic-red-50: #fef2f2;
      --prismatic-red-100: #fee2e2;
      --prismatic-red-200: #fecaca;
      --prismatic-red-500: #ef4444;
      --prismatic-red-700: #b91c1c;

      --prismatic-yellow-50: #fefce8;
      --prismatic-yellow-100: #fef3c7;
      --prismatic-yellow-200: #fde047;
      --prismatic-yellow-500: #eab308;
      --prismatic-yellow-700: #a16207;
      --prismatic-yellow-800: #92400e;

      --prismatic-blue-50: #eff6ff;
      --prismatic-blue-100: #dbeafe;
      --prismatic-blue-200: #bfdbfe;
      --prismatic-blue-700: #1d4ed8;
      --prismatic-blue-800: #1e40af;

      --prismatic-purple-100: #e9d5ff;
      --prismatic-purple-800: #6b21a8;

      --prismatic-orange-50: #fff7ed;
      --prismatic-orange-200: #fed7aa;
      --prismatic-orange-700: #c2410c;

      /* Spacing */
      --prismatic-spacing-1: 4px;
      --prismatic-spacing-2: 8px;
      --prismatic-spacing-3: 12px;
      --prismatic-spacing-4: 16px;
      --prismatic-spacing-5: 20px;
      --prismatic-spacing-6: 24px;
      --prismatic-spacing-8: 32px;
      --prismatic-spacing-10: 40px;
      --prismatic-spacing-12: 48px;

      /* Border Radius */
      --prismatic-border-radius: 6px;
      --prismatic-border-radius-lg: 8px;
      --prismatic-border-radius-xl: 12px;

      /* Shadows */
      --prismatic-shadow-sm: 0 1px 2px 0 rgba(0, 0, 0, 0.05);
      --prismatic-shadow-lg: 0 10px 15px -3px rgba(0, 0, 0, 0.1), 0 4px 6px -2px rgba(0, 0, 0, 0.05);
      --prismatic-shadow-xl: 0 20px 25px -5px rgba(0, 0, 0, 0.1), 0 10px 10px -5px rgba(0, 0, 0, 0.04);

      /* Component Specific */
      --prismatic-card-bg: #ffffff;
      --prismatic-border-color: #e5e7eb;
      --prismatic-text-primary: #111827;
      --prismatic-text-secondary: #6b7280;
    }
    """
  end

  defp generate_responsive_utilities do
    """
    /* Responsive Utilities */

    @media (max-width: 639px) {
      .prismatic-hidden-sm {
        display: none;
      }

      .prismatic-component-card {
        margin: var(--prismatic-spacing-4, 16px);
        padding: var(--prismatic-spacing-4, 16px);
      }
    }

    @media (min-width: 640px) {
      .prismatic-hidden-sm {
        display: block;
      }

      .security-rating-grade {
        width: 3.5rem;
        height: 3.5rem;
        font-size: 1.875rem;
      }

      .risk-cell {
        width: 5rem;
        height: 5rem;
      }
    }

    @media (min-width: 1024px) {
      .security-rating-grade {
        width: 4rem;
        height: 4rem;
        font-size: 2.25rem;
      }

      .risk-cell {
        width: 6rem;
        height: 6rem;
      }
    }
    """
  end

  defp generate_animation_utilities do
    """
    /* Animation Utilities */

    .prismatic-fade-in {
      animation: prismatic-fade-in 0.5s ease-in-out;
    }

    .prismatic-slide-in-up {
      animation: prismatic-slide-in-up 0.3s ease-out;
    }

    .prismatic-bounce-in {
      animation: prismatic-bounce-in 0.6s ease-out;
    }

    @keyframes prismatic-fade-in {
      from {
        opacity: 0;
      }
      to {
        opacity: 1;
      }
    }

    @keyframes prismatic-slide-in-up {
      from {
        opacity: 0;
        transform: translateY(20px);
      }
      to {
        opacity: 1;
        transform: translateY(0);
      }
    }

    @keyframes prismatic-bounce-in {
      0% {
        opacity: 0;
        transform: scale(0.3);
      }
      50% {
        opacity: 1;
        transform: scale(1.05);
      }
      70% {
        transform: scale(0.9);
      }
      100% {
        opacity: 1;
        transform: scale(1);
      }
    }

    /* Loading States */

    .prismatic-loading-skeleton {
      animation: prismatic-pulse 2s cubic-bezier(0.4, 0, 0.6, 1) infinite;
      background-color: var(--prismatic-gray-300, #d1d5db);
      border-radius: var(--prismatic-border-radius, 6px);
    }

    .prismatic-loading-spinner {
      animation: prismatic-spin 1s linear infinite;
      border-radius: 50%;
      border: 4px solid var(--prismatic-gray-300, #d1d5db);
      border-top-color: var(--prismatic-primary-600, #2563eb);
    }

    @keyframes prismatic-pulse {
      0%, 100% {
        opacity: 1;
      }
      50% {
        opacity: 0.5;
      }
    }

    @keyframes prismatic-spin {
      from {
        transform: rotate(0deg);
      }
      to {
        transform: rotate(360deg);
      }
    }
    """
  end

  # Asset Generation Functions

  defp generate_minified_js do
    """
    /*! Prismatic UI Components - Web Components Bundle v0.6.0 */
    !function(){"use strict";console.log("Prismatic UI Components Web Bundle Loaded")}();
    """
  end

  defp generate_minified_css do
    """
    /*! Prismatic UI Components - CSS Bundle v0.6.0 */
    .prismatic-component{box-sizing:border-box;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;line-height:1.5}.prismatic-component *,.prismatic-component *::before,.prismatic-component *::after{box-sizing:inherit}.prismatic-component-card{background:var(--prismatic-card-bg,#fff);border:1px solid var(--prismatic-border-color,#e5e7eb);border-radius:var(--prismatic-border-radius,12px);padding:var(--prismatic-spacing-6,24px);box-shadow:var(--prismatic-shadow-lg,0 10px 15px -3px rgba(0,0,0,0.1));transition:all .2s ease-in-out}
    """
  end

  defp generate_version_manifest do
    %{
      version: "0.6.0",
      build_time: DateTime.utc_now() |> DateTime.to_iso8601(),
      files: [
        %{
          name: "web-components.js",
          type: "javascript",
          size: "~25KB (minified)"
        },
        %{
          name: "styles.css",
          type: "css",
          size: "~15KB (minified)"
        }
      ],
      cdn_urls: [
        "https://cdn.prismatic-platform.org/ui-components/0.6.0/web-components.js",
        "https://cdn.prismatic-platform.org/ui-components/0.6.0/styles.css"
      ],
      integrity: %{
        "web-components.js" => "sha384-placeholder-hash",
        "styles.css" => "sha384-placeholder-hash"
      }
    }
  end

  defp minify_css(css) do
    css
    |> String.replace(~r/\s+/, " ")
    |> String.replace(~r/\s*{\s*/, "{")
    |> String.replace(~r/\s*}\s*/, "}")
    |> String.replace(~r/\s*;\s*/, ";")
    |> String.replace(~r/\s*:\s*/, ":")
    |> String.replace(~r/\s*,\s*/, ",")
    |> String.replace(~r/\/\*.*?\*\//, "")
    |> String.trim()
  end
end