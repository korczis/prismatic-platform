defmodule PrismaticKernel.ProductConfig do
  @moduledoc """
  Central product configuration registry for the Prismatic Platform.

  Defines which applications are included in each product mode and their dependencies.

  ## Product Modes

  - `perimeter` - Prismatic Perimeter (EASM) only
  - `ai_drift` - AI Drift detection only
  - `sparkline` - Sparkline content analysis only
  - `prismatic_web` - Main web interface only
  - `nil` (default) - Full umbrella mode with all applications

  ## Usage

      # Get configuration for current product
      config = Prismatic.ProductConfig.get_product_config()

      # Check specific product configuration
      config = Prismatic.ProductConfig.get_product_config(:perimeter)
  """

  require Logger

  @type product :: :perimeter | :ai_drift | :sparkline | :prismatic_web | nil
  @type app_category :: :core | :required | :optional | :disabled
  @type product_config :: %{
    name: String.t(),
    description: String.t(),
    port: integer(),
    apps: %{
      core: [atom()],
      required: [atom()],
      optional: [atom()],
      disabled: [atom()]
    }
  }

  # Product registry with comprehensive app categorization
  @products %{
    perimeter: %{
      name: "Prismatic Perimeter",
      description: "External Attack Surface Management (EASM)",
      port: 4001,
      apps: %{
        core: [:prismatic_perimeter, :prismatic_perimeter_web],
        required: [
          :prismatic,
          :prismatic_web,
          :prismatic_storage_core,
          :prismatic_storage_ets,
          :prismatic_storage_ecto,
          :prismatic_compliance,
          :prismatic_osint_sources
        ],
        optional: [
          :prismatic_storage_meilisearch,
          :prismatic_storage_kuzudb
        ],
        disabled: [
          :sparkline,
          :sparkline_web,
          :ai_drift,
          :ai_drift_web,
          :prismatic_mcp,
          :prismatic_agents,
          :prismatic_visitor_intelligence,
          :social_agents,
          :prismatic_browser
        ]
      }
    },

    ai_drift: %{
      name: "AI Drift",
      description: "AI Model Drift Detection and Monitoring",
      port: 4003,
      apps: %{
        core: [:ai_drift, :ai_drift_web],
        required: [
          :prismatic,
          :prismatic_web,
          :prismatic_storage_core,
          :prismatic_storage_ets,
          :prismatic_storage_ecto
        ],
        optional: [
          :prismatic_ml,
          :prismatic_analytics
        ],
        disabled: [
          :sparkline,
          :sparkline_web,
          :prismatic_perimeter,
          :prismatic_perimeter_web,
          :prismatic_mcp,
          :prismatic_agents,
          :prismatic_visitor_intelligence,
          :social_agents,
          :prismatic_browser,
          :prismatic_osint_sources
        ]
      }
    },

    sparkline: %{
      name: "Sparkline",
      description: "Content Virality and Engagement Analysis",
      port: 4002,
      apps: %{
        core: [:sparkline, :sparkline_web],
        required: [
          :prismatic,
          :prismatic_web,
          :prismatic_storage_core,
          :prismatic_storage_ets,
          :prismatic_storage_ecto
        ],
        optional: [
          :prismatic_compliance,
          :prismatic_perimeter
        ],
        disabled: [
          :ai_drift,
          :ai_drift_web,
          :prismatic_mcp,
          :prismatic_agents,
          :prismatic_visitor_intelligence,
          :social_agents,
          :prismatic_browser,
          :prismatic_osint_sources
        ]
      }
    },

    prismatic_web: %{
      name: "Prismatic Web",
      description: "Main Prismatic Web Interface",
      port: 4000,
      apps: %{
        core: [:prismatic, :prismatic_web],
        required: [
          :prismatic_storage_core,
          :prismatic_storage_ets,
          :prismatic_storage_ecto,
          :prismatic_kernel
        ],
        optional: [
          :prismatic_storage_meilisearch,
          :prismatic_storage_kuzudb
        ],
        disabled: [
          :sparkline,
          :sparkline_web,
          :ai_drift,
          :ai_drift_web,
          :prismatic_perimeter,
          :prismatic_perimeter_web,
          :prismatic_mcp,
          :prismatic_agents,
          :prismatic_visitor_intelligence,
          :social_agents,
          :prismatic_browser,
          :prismatic_osint_sources
        ]
      }
    }
  }

  @doc """
  Get the current product mode from environment.

  Returns nil if no product mode is set (full umbrella mode).
  """
  @spec current_product() :: product()
  def current_product do
    case System.get_env("PRISMATIC_PRODUCT") do
      nil -> nil
      "" -> nil
      value ->
        normalized = value |> String.trim() |> String.downcase() |> String.to_atom()
        if Map.has_key?(@products, normalized) do
          normalized
        else
          Logger.warning("[ProductConfig] Unknown PRISMATIC_PRODUCT value: #{value}, defaulting to full mode")
          nil
        end
    end
  end

  @doc """
  Get configuration for a specific product or the current product.
  """
  @spec get_product_config(product()) :: product_config() | nil
  def get_product_config(product \\ nil) do
    product = product || current_product()

    case product do
      nil ->
        # Full umbrella mode - all apps enabled
        %{
          name: "Prismatic Platform (Full)",
          description: "Complete Prismatic Platform with all applications",
          port: 4000,
          apps: %{
            core: all_applications(),
            required: [],
            optional: [],
            disabled: []
          }
        }
      product ->
        Map.get(@products, product)
    end
  end

  @doc """
  Get all registered products.
  """
  @spec list_products() :: [product()]
  def list_products do
    Map.keys(@products)
  end

  @doc """
  Get all applications across all products.
  """
  @spec all_applications() :: [atom()]
  def all_applications do
    @products
    |> Map.values()
    |> Enum.flat_map(fn config ->
      config.apps
      |> Map.values()
      |> List.flatten()
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @doc """
  Get the port for a product.
  """
  @spec get_product_port(product()) :: integer()
  def get_product_port(product \\ nil) do
    config = get_product_config(product)
    config[:port] || 4000
  end

  @doc """
  Check if an application should be started for the current product.
  """
  @spec app_enabled?(atom()) :: boolean()
  def app_enabled?(app_name) do
    config = get_product_config()

    cond do
      app_name in (config[:apps][:core] || []) -> true
      app_name in (config[:apps][:required] || []) -> true
      app_name in (config[:apps][:optional] || []) -> true
      app_name in (config[:apps][:disabled] || []) -> false
      true ->
        # In full mode, all apps are enabled
        current_product() == nil
    end
  end

  @doc """
  Get dependency chain for a product.
  """
  @spec get_dependencies(product()) :: [atom()]
  def get_dependencies(product \\ nil) do
    config = get_product_config(product)

    (config[:apps][:core] || []) ++
    (config[:apps][:required] || []) ++
    (config[:apps][:optional] || [])
  end

  @doc """
  Validate that required apps are available for a product.
  """
  @spec validate_product_dependencies(product()) :: :ok | {:error, [atom()]}
  def validate_product_dependencies(product \\ nil) do
    config = get_product_config(product)
    required_apps = (config[:apps][:core] || []) ++ (config[:apps][:required] || [])

    available_apps = Application.loaded_applications()
    |> Enum.map(fn {app, _, _} -> app end)

    missing_apps = required_apps -- available_apps

    if missing_apps == [] do
      :ok
    else
      {:error, missing_apps}
    end
  end

  @doc """
  Log current product configuration.
  """
  @spec log_configuration() :: :ok
  def log_configuration do
    product = current_product()
    config = get_product_config(product)

    mode = if product, do: "#{product}", else: "full"

    Logger.info("""

    =====================================
    PRISMATIC PRODUCT CONFIGURATION
    =====================================
    Mode: #{mode}
    Name: #{config[:name]}
    Port: #{config[:port]}

    Core Apps: #{inspect(config[:apps][:core], pretty: true)}
    Required Apps: #{inspect(config[:apps][:required], pretty: true)}
    Optional Apps: #{inspect(config[:apps][:optional], pretty: true)}
    Disabled Apps: #{inspect(config[:apps][:disabled], pretty: true)}
    =====================================
    """)

    :ok
  end
end