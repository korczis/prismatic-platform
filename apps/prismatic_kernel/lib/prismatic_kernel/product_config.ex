defmodule PrismaticKernel.ProductConfig do
  @moduledoc """
  Product configuration management for the Prismatic Platform.

  Provides configuration access and validation for different product modes.

  ## Product Modes

  - `nil` - Full platform (all features)
  - `:perimeter` - External Attack Surface Management
  - `:sparkline` - Contract verification and formal methods
  - `:ai_drift` - AI model drift detection
  - `:prismatic_web` - Web interface only

  ## Usage

      # Get configuration for current product
      config = PrismaticKernel.ProductConfig.get_product_config(nil)

      # Check if app is enabled
      PrismaticKernel.ProductConfig.app_enabled?(:sparkline)

      # List all products
      products = PrismaticKernel.ProductConfig.list_products()
  """

  @type product :: :perimeter | :sparkline | :ai_drift | :prismatic_web | nil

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
          :prismatic_kernel,  # Add kernel for ProductGate
          :prismatic_perimeter_core  # Add perimeter_core for business logic
        ],
        optional: [
          # These are nice to have but not required for basic API
          :prismatic_compliance,
          :prismatic_osint_sources,
          :prismatic_osint_network
        ],
        disabled: [
          # Explicitly disable all other apps
          :sparkline,
          :ai_drift,
          :ai_drift_web,
          :prismatic,
          :prismatic_web,
          :prismatic_mcp,
          :prismatic_agents,
          :prismatic_visitor_intelligence,
          :social_agents,
          :prismatic_browser,
          :prismatic_cer,
          :prismatic_storage_ecto,
          :prismatic_storage_meilisearch,
          :prismatic_storage_kuzudb,
          :prismatic_transcendence,
          :prismatic_annihilation,
          :prismatic_osint_monitoring,
          :prismatic_audio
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
        normalized = value |> String.trim() |> String.downcase() |> String.to_existing_atom()
        if Map.has_key?(@products, normalized) do
          normalized
        else
          require Logger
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
            core: [],
            required: [],
            optional: [],
            disabled: []
          }
        }
      atom when is_atom(atom) ->
        Map.get(@products, atom)
      _ ->
        nil
    end
  end

  @doc """
  Lists all available product modes.

  Returns a list of product atoms (excluding nil for full mode).
  """
  @spec list_products() :: [atom()]
  def list_products do
    @products
    |> Map.keys()
    |> Enum.reject(&is_nil/1)
    |> Enum.sort()
  end

  @doc """
  Checks if an application is enabled for the current product mode.

  An app is enabled if it's not in the disabled list.
  """
  @spec app_enabled?(atom()) :: boolean()
  def app_enabled?(app) when is_atom(app) do
    product = PrismaticKernel.ProductGate.current_product()
    config = get_product_config(product)

    case config do
      nil ->
        true

      %{apps: %{disabled: disabled}} ->
        app not in disabled

      _ ->
        true
    end
  end

  @doc """
  Validates that all dependencies for a product are available.

  Returns `:ok` if all required apps can be loaded, or
  `{:error, missing_apps}` with a list of unavailable apps.
  """
  @spec validate_product_dependencies(product()) :: :ok | {:error, [atom()]}
  def validate_product_dependencies(product) do
    config = get_product_config(product)

    case config do
      nil ->
        :ok

      %{apps: %{required: required}} ->
        missing =
          Enum.filter(required, fn app ->
            not application_available?(app)
          end)

        if Enum.empty?(missing) do
          :ok
        else
          {:error, missing}
        end

      _ ->
        :ok
    end
  end

  @doc """
  Returns the default port for a product.
  """
  @spec get_default_port(product()) :: pos_integer()
  def get_default_port(product) do
    case get_product_config(product) do
      nil -> 4000
      %{default_port: port} -> port
      _ -> 4000
    end
  end

  @doc """
  Returns the features enabled for a product.
  """
  @spec get_features(product()) :: [atom()]
  def get_features(product) do
    case get_product_config(product) do
      nil -> [:all]
      %{features: features} -> features
      _ -> []
    end
  end

  # Private functions

  defp application_available?(app) do
    case Application.load(app) do
      :ok -> true
      {:error, {:already_loaded, _}} -> true
      {:error, _} -> false
    end
  end
end
