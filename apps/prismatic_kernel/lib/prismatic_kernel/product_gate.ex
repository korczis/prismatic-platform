defmodule PrismaticKernel.ProductGate do
  @moduledoc """
  Product gating system for the Prismatic Platform.

  Controls which applications should start based on the configured product mode.
  Supports multiple product configurations:

  - `nil` (full mode) - All applications enabled
  - `:perimeter` - External Attack Surface Management
  - `:sparkline` - Contract verification
  - `:ai_drift` - AI drift detection
  - `:prismatic_web` - Web interface only

  ## Environment Variables

  - `PRISMATIC_PRODUCT` - Set product mode (perimeter, ai_drift, sparkline, prismatic_web)
  - `STANDALONE` - Legacy standalone mode (backward compatibility)
  - `PRISMATIC_MODE` - Legacy mode setting

  ## Usage

      # Check if an app should start
      if PrismaticKernel.ProductGate.should_start?(:sparkline) do
        # Start sparkline
      end

      # Get current product
      product = PrismaticKernel.ProductGate.current_product()
  """

  @type product :: :perimeter | :sparkline | :ai_drift | :prismatic_web | nil

  # Apps that should be disabled in standalone mode
  @standalone_disabled_apps [:sparkline, :prismatic_mcp, :ai_drift]

  # Product-specific app configurations
  @product_apps %{
    perimeter: %{
      core: [:prismatic_kernel, :prismatic_core, :prismatic_storage_core],
      required: [:prismatic_perimeter, :prismatic_perimeter_web],
      optional: [:prismatic_auth, :prismatic_telemetry],
      disabled: [:sparkline, :prismatic_mcp, :ai_drift, :prismatic_web]
    },
    sparkline: %{
      core: [:prismatic_kernel, :prismatic_core, :prismatic_storage_core],
      required: [:sparkline],
      optional: [:prismatic_web],
      disabled: [:prismatic_mcp, :ai_drift, :prismatic_perimeter]
    },
    ai_drift: %{
      core: [:prismatic_kernel, :prismatic_core, :prismatic_storage_core],
      required: [:app_ai_drift, :app_ai_drift_web],
      optional: [:prismatic_auth, :prismatic_telemetry],
      disabled: [:sparkline, :prismatic_mcp, :prismatic_perimeter, :prismatic_web, :prismatic_agents]
    },
    prismatic_web: %{
      core: [:prismatic_kernel, :prismatic_core, :prismatic_storage_core],
      required: [:prismatic_web],
      optional: [:prismatic_auth, :prismatic_telemetry],
      disabled: [:sparkline, :prismatic_mcp, :ai_drift]
    }
  }

  @doc """
  Returns the currently configured product mode.

  Returns `nil` for full mode (all apps enabled).
  """
  @spec current_product() :: product()
  def current_product do
    case System.get_env("PRISMATIC_PRODUCT") do
      nil -> nil
      "" -> nil
      product -> String.to_existing_atom(product)
    end
  rescue
    ArgumentError -> nil
  end

  @doc """
  Returns a human-readable description of the current product mode.
  """
  @spec mode_description() :: String.t()
  def mode_description do
    case current_product() do
      nil -> "full (all applications)"
      :perimeter -> "Prismatic Perimeter (EASM)"
      :sparkline -> "Sparkline (Contract Verification)"
      :ai_drift -> "AI Drift (Drift Detection)"
      :prismatic_web -> "Prismatic Web (UI Only)"
      product -> "#{product}"
    end
  end

  @doc """
  Returns the default port for the current product.
  """
  @spec get_product_port() :: pos_integer()
  def get_product_port do
    case current_product() do
      :perimeter -> 4005
      :sparkline -> 4006
      :ai_drift -> 4007
      :prismatic_web -> 4000
      nil -> 4000
      _ -> 4000
    end
  end

  @doc """
  Determines if an application should start based on current product configuration.

  ## Examples

      iex> PrismaticKernel.ProductGate.should_start?(:sparkline)
      true  # In full mode

      iex> PrismaticKernel.ProductGate.should_start?(:sparkline)
      false # In perimeter mode
  """
  @spec should_start?(atom()) :: boolean()
  def should_start?(app) when is_atom(app) do
    cond do
      # Standalone mode takes precedence
      standalone_mode?() ->
        app not in @standalone_disabled_apps

      # Check product-specific configuration
      product = current_product() ->
        product_should_start?(product, app)

      # Full mode - everything starts
      true ->
        true
    end
  end

  @doc """
  Checks if running in legacy standalone mode.

  Standalone mode is enabled when `STANDALONE=true` environment variable is set.
  """
  @spec standalone_mode?() :: boolean()
  def standalone_mode? do
    System.get_env("STANDALONE") == "true"
  end

  @doc """
  Logs the current startup configuration.

  This is called during application startup to log the product mode
  and enabled applications.
  """
  @spec log_startup_configuration() :: :ok
  def log_startup_configuration do
    require Logger
    Logger.info("[ProductGate] Starting in #{mode_description()} mode")
    :ok
  end

  # Private functions

  defp product_should_start?(product, app) do
    case Map.get(@product_apps, product) do
      nil ->
        # Unknown product, allow everything
        true

      config ->
        core = Map.get(config, :core, [])
        required = Map.get(config, :required, [])
        optional = Map.get(config, :optional, [])
        disabled = Map.get(config, :disabled, [])

        cond do
          app in disabled -> false
          app in core -> true
          app in required -> true
          app in optional -> true
          true -> true
        end
    end
  end
end
