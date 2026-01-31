defmodule PrismaticKernel.ProductGate do
  @moduledoc """
  Universal gating logic for the Prismatic Platform product modes.

  Provides a unified interface for checking whether applications and features
  should be enabled based on the current product mode.

  ## Features

  - Application startup gating
  - Product mode detection with backward compatibility
  - Port configuration per product
  - Feature flag integration

  ## Backward Compatibility

  Supports both new PRISMATIC_PRODUCT and legacy STANDALONE environment variables:
  - STANDALONE=true → Minimal mode (similar to perimeter-only)
  - PRISMATIC_PRODUCT takes precedence over STANDALONE

  ## Usage

      # In application.ex
      if ProductGate.should_start?(:sparkline) do
        start_application()
      else
        :ignore
      end

      # Check current product
      product = ProductGate.current_product()

      # Get port for current product
      port = ProductGate.get_product_port()
  """

  require Logger
  alias PrismaticKernel.ProductConfig

  @doc """
  Check if an application should start based on current product mode.

  Handles backward compatibility with STANDALONE environment variable.
  """
  @spec should_start?(atom()) :: boolean()
  def should_start?(app_name) do
    cond do
      # New PRISMATIC_PRODUCT takes precedence
      System.get_env("PRISMATIC_PRODUCT") != nil ->
        ProductConfig.app_enabled?(app_name)

      # Legacy STANDALONE mode (backward compatibility)
      standalone_mode?() ->
        # In standalone mode, disable non-essential apps
        app_name not in [:sparkline, :sparkline_web, :prismatic_mcp, :social_agents,
                         :prismatic_browser, :prismatic_agents, :prismatic_visitor_intelligence]

      # Legacy PRISMATIC_MODE=hawkeye
      System.get_env("PRISMATIC_MODE") == "hawkeye" ->
        # In hawkeye mode, only specific apps are enabled
        app_name in [:prismatic, :prismatic_web, :prismatic_hawkeye,
                    :prismatic_visitor_intelligence]

      # Default: all apps start
      true ->
        true
    end
  end

  @doc """
  Get the current product mode.

  Returns nil for full umbrella mode.
  """
  @spec current_product() :: PrismaticKernel.ProductConfig.product()
  def current_product do
    cond do
      # New PRISMATIC_PRODUCT environment variable
      System.get_env("PRISMATIC_PRODUCT") != nil ->
        ProductConfig.current_product()

      # Legacy STANDALONE mode maps to minimal perimeter-like mode
      standalone_mode?() ->
        :perimeter

      # Legacy PRISMATIC_MODE=hawkeye maps to hawkeye product
      System.get_env("PRISMATIC_MODE") == "hawkeye" ->
        :hawkeye

      # Default: full mode
      true ->
        nil
    end
  end

  @doc """
  Check if a specific product is enabled.
  """
  @spec product_enabled?(atom()) :: boolean()
  def product_enabled?(product_name) do
    current_product() == product_name
  end

  @doc """
  Get the port for the current product.
  """
  @spec get_product_port() :: integer()
  def get_product_port do
    # Allow PORT env var to override
    case System.get_env("PORT") do
      nil ->
        ProductConfig.get_product_port(current_product())
      port ->
        String.to_integer(port)
    end
  end

  @doc """
  Check if running in standalone mode (legacy compatibility).

  Returns true if STANDALONE environment variable is set to "true", "1", "yes" or "YES".
  """
  @spec standalone_mode?() :: boolean()
  def standalone_mode? do
    case System.get_env("STANDALONE") do
      nil -> false
      "" -> false
      value ->
        normalized = value |> String.trim() |> String.downcase()
        normalized in ["true", "1", "yes"]
    end
  end

  @doc """
  Get a human-readable description of the current mode.
  """
  @spec mode_description() :: String.t()
  def mode_description do
    case current_product() do
      nil -> "Full Umbrella Mode (all applications)"
      :perimeter -> "Perimeter Mode (EASM only)"
      :ai_drift -> "AI Drift Mode (drift detection only)"
      :sparkline -> "Sparkline Mode (content analysis only)"
      :prismatic_web -> "Prismatic Web Mode (main interface only)"
      :hawkeye -> "Hawkeye Mode (visitor intelligence)"
      product -> "#{product} Mode"
    end
  end

  @doc """
  Log the current product gate configuration at startup.
  """
  @spec log_startup_configuration() :: :ok
  def log_startup_configuration do
    product = current_product()
    mode = mode_description()
    port = get_product_port()

    # Detect configuration source
    source = cond do
      System.get_env("PRISMATIC_PRODUCT") != nil ->
        "PRISMATIC_PRODUCT=#{System.get_env("PRISMATIC_PRODUCT")}"
      standalone_mode?() ->
        "STANDALONE=#{System.get_env("STANDALONE")} (legacy)"
      System.get_env("PRISMATIC_MODE") == "hawkeye" ->
        "PRISMATIC_MODE=hawkeye (legacy)"
      true ->
        "default"
    end

    Logger.info("""

    ╔══════════════════════════════════════════════════╗
    ║         PRISMATIC PRODUCT GATE ACTIVE           ║
    ╠══════════════════════════════════════════════════╣
    ║ Mode: #{String.pad_trailing(mode, 42)} ║
    ║ Port: #{String.pad_trailing(to_string(port), 42)} ║
    ║ Source: #{String.pad_trailing(source, 40)} ║
    ╚══════════════════════════════════════════════════╝
    """)

    # Log detailed configuration if not in full mode
    if product != nil do
      ProductConfig.log_configuration()
    end

    :ok
  end

  @doc """
  Check if the system is running in minimal/optimized mode.

  Returns true if running with any product restriction.
  """
  @spec minimal_mode?() :: boolean()
  def minimal_mode? do
    current_product() != nil
  end

  @doc """
  Get list of disabled applications for current mode.
  """
  @spec disabled_apps() :: [atom()]
  def disabled_apps do
    config = ProductConfig.get_product_config(current_product())
    config[:apps][:disabled] || []
  end

  @doc """
  Get list of enabled applications for current mode.
  """
  @spec enabled_apps() :: [atom()]
  def enabled_apps do
    config = ProductConfig.get_product_config(current_product())

    (config[:apps][:core] || []) ++
    (config[:apps][:required] || []) ++
    (config[:apps][:optional] || [])
  end

  @doc """
  Validate that the current product configuration is valid.
  """
  @spec validate_configuration() :: :ok | {:error, term()}
  def validate_configuration do
    product = current_product()

    with :ok <- ProductConfig.validate_product_dependencies(product) do
      Logger.info("[ProductGate] Configuration validated successfully for #{inspect(product)}")
      :ok
    else
      {:error, missing_apps} ->
        Logger.error("[ProductGate] Missing required applications: #{inspect(missing_apps)}")
        {:error, {:missing_apps, missing_apps}}
    end
  end
end