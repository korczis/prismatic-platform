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
          name: atom() | nil,
          description: String.t(),
          apps: %{
            core: [atom()],
            required: [atom()],
            optional: [atom()],
            disabled: [atom()]
          },
          default_port: pos_integer(),
          features: [atom()]
        }

  # Product configurations
  @products %{
    nil => %{
      name: nil,
      description: "Full Prismatic Platform",
      apps: %{
        core: [:prismatic_kernel, :prismatic_core, :prismatic_storage_core],
        required: [],
        optional: [],
        disabled: []
      },
      default_port: 4000,
      features: [:all]
    },
    perimeter: %{
      name: :perimeter,
      description: "Prismatic Perimeter - External Attack Surface Management",
      apps: %{
        core: [:prismatic_kernel, :prismatic_core, :prismatic_storage_core],
        required: [:prismatic_perimeter, :prismatic_web],
        optional: [:prismatic_auth, :prismatic_telemetry],
        disabled: [:sparkline, :prismatic_mcp, :ai_drift]
      },
      default_port: 4005,
      features: [:easm, :security_ratings, :compliance]
    },
    sparkline: %{
      name: :sparkline,
      description: "Sparkline - Contract Verification",
      apps: %{
        core: [:prismatic_kernel, :prismatic_core, :prismatic_storage_core],
        required: [:sparkline],
        optional: [:prismatic_web],
        disabled: [:prismatic_mcp, :ai_drift, :prismatic_perimeter]
      },
      default_port: 4006,
      features: [:contracts, :formal_verification, :lean4]
    },
    ai_drift: %{
      name: :ai_drift,
      description: "AI Drift - Model Drift Detection",
      apps: %{
        core: [:prismatic_kernel, :prismatic_core, :prismatic_storage_core],
        required: [:ai_drift, :prismatic_web],
        optional: [:prismatic_auth, :prismatic_telemetry],
        disabled: [:sparkline, :prismatic_mcp, :prismatic_perimeter]
      },
      default_port: 4007,
      features: [:drift_detection, :monitoring, :alerts]
    },
    prismatic_web: %{
      name: :prismatic_web,
      description: "Prismatic Web - User Interface Only",
      apps: %{
        core: [:prismatic_kernel, :prismatic_core, :prismatic_storage_core],
        required: [:prismatic_web],
        optional: [:prismatic_auth, :prismatic_telemetry],
        disabled: [:sparkline, :prismatic_mcp, :ai_drift]
      },
      default_port: 4000,
      features: [:web_ui, :dashboard]
    }
  }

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
  Gets the configuration for a specific product.

  ## Examples

      iex> PrismaticKernel.ProductConfig.get_product_config(:perimeter)
      %{name: :perimeter, description: "...", apps: %{...}}
  """
  @spec get_product_config(product()) :: product_config() | nil
  def get_product_config(product) do
    Map.get(@products, product)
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
