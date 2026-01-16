defmodule Sparkline.Billing.Providers.Dodo.ProductMapping do
  @moduledoc """
  Product mapping for Dodo Payments integration.

  This module provides backward compatibility with the existing codebase
  while using the new database-backed ProviderProductMapping system.

  Maps Sparkline package IDs to Dodo product IDs and maintains
  credit amounts for each package tier.

  ## Migration Notice

  This module now delegates to the database-backed ProviderProductMapping.
  The hardcoded values are kept as fallbacks for backward compatibility.

  ## Usage

      ProductMapping.get_product_id("starter")
      #=> "pdt_0NVgfw3xekACXtEBDfnWf"

      ProductMapping.get_credits("pro")
      #=> 25

      ProductMapping.get_package_details("starter")
      #=> %{product_id: "pdt_...", credits: 6, price: Decimal.new("10.00")}
  """

  @type package_id :: String.t()
  @type product_id :: String.t()
  @type credits :: non_neg_integer()

  @type package_details :: %{
          product_id: product_id(),
          credits: credits(),
          price: Decimal.t(),
          name: String.t(),
          currency: String.t()
        }

  # REMOVED: All hardcoded fallbacks removed - database is single source of truth
  # All product mappings must be explicitly configured in the database

  # Package display names
  @package_names %{
    "starter" => "Starter Package",
    "pro" => "Pro Package"
  }

  @doc """
  Gets the Dodo product ID for a given package.

  First attempts to fetch from database, falls back to hardcoded values.

  ## Examples

      iex> ProductMapping.get_product_id("starter")
      "pdt_0NVgfw3xekACXtEBDfnWf"

      iex> ProductMapping.get_product_id("pro")
      "pdt_0NW0UkePdYk623AZeRwpZ"

      iex> ProductMapping.get_product_id("invalid")
      nil
  """
  @spec get_product_id(package_id()) :: {:ok, product_id()} | {:error, atom()}
  def get_product_id(package_id) when is_binary(package_id) do
    provider = get_provider()
    environment = get_environment()

    # Database-only lookup - NO FALLBACKS
    case get_from_database(package_id, provider, environment) do
      {:ok, product_id} ->
        {:ok, product_id}

      {:error, :not_found} ->
        {:error, :product_mapping_not_found}

      {:error, :database_unavailable} ->
        {:error, :database_unavailable}
    end
  end

  @doc """
  Gets the number of credits for a given package.

  Returns environment-aware values:
  - Staging: Starter=49, Pro=119
  - Production: Starter=6, Pro=25

  ## Examples

      iex> ProductMapping.get_credits("starter")
      6  # (or 49 in staging)

      iex> ProductMapping.get_credits("pro")
      25  # (or 119 in staging)

      iex> ProductMapping.get_credits("invalid")
      nil
  """
  @spec get_credits(package_id()) :: {:ok, credits()} | {:error, atom()}
  def get_credits(package_id) when is_binary(package_id) do
    provider = get_provider()
    environment = get_environment()

    # Database-only lookup - NO FALLBACKS
    case Sparkline.Billing.ProviderProductMapping.get_by_package_id(package_id, provider, environment) do
      {:ok, mapping} -> {:ok, mapping.credits}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets the price for a given package.

  Returns environment-aware values:
  - Staging: Starter=$19, Pro=$39
  - Production: Starter=$10, Pro=$30

  ## Examples

      iex> ProductMapping.get_price("starter")
      #Decimal<10.00>  # (or #Decimal<19.00> in staging)

      iex> ProductMapping.get_price("pro")
      #Decimal<30.00>  # (or #Decimal<39.00> in staging)
  """
  @spec get_price(package_id()) :: {:ok, Decimal.t()} | {:error, atom()}
  def get_price(package_id) when is_binary(package_id) do
    provider = get_provider()
    environment = get_environment()

    # Database-only lookup - NO FALLBACKS
    case Sparkline.Billing.ProviderProductMapping.get_by_package_id(package_id, provider, environment) do
      {:ok, mapping} -> {:ok, Decimal.div(mapping.price_cents, 100)}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets the display name for a given package.

  ## Examples

      iex> ProductMapping.get_name("starter")
      "Starter Package"

      iex> ProductMapping.get_name("pro")
      "Pro Package"
  """
  @spec get_name(package_id()) :: String.t() | nil
  def get_name(package_id) when is_binary(package_id) do
    name = Map.get(@package_names, package_id)
    if is_nil(name) do
      # Support additional packages for testing
      case package_id do
        "custom" -> "Custom Package"
        "enterprise" -> "Enterprise Package"
        _ -> nil
      end
    else
      name
    end
  end

  @doc """
  Gets complete package details including product ID, credits, and pricing.

  ## Examples

      iex> ProductMapping.get_package_details("starter")
      %{
        product_id: "pdt_0NVgfw3xekACXtEBDfnWf",
        credits: 6,
        price: #Decimal<10.00>,
        name: "Starter Package",
        currency: "USD"
      }
  """
  @spec get_package_details(package_id()) :: {:ok, package_details()} | {:error, atom()}
  def get_package_details(package_id) when is_binary(package_id) do
    with {:ok, product_id} <- get_product_id(package_id),
         {:ok, credits} <- get_credits(package_id),
         {:ok, price} <- get_price(package_id),
         name when not is_nil(name) <- get_name(package_id) do
      # Add environment-specific product_id validation
      case validate_product_id_for_environment(product_id) do
        :ok ->
          {:ok, %{
            product_id: product_id,
            credits: credits,
            price: price,
            name: name,
            currency: "USD"
          }}
        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, reason} -> {:error, reason}
      nil -> {:error, :missing_package_data}
      _ -> {:error, :invalid_package_configuration}
    end
  end

  @doc """
  Lists all available packages with their details.

  ## Examples

      iex> ProductMapping.list_packages()
      [
        %{
          id: "starter",
          product_id: "pdt_0NVgfw3xekACXtEBDfnWf",
          credits: 6,
          price: #Decimal<10.00>,
          name: "Starter Package",
          currency: "USD"
        },
        %{
          id: "pro",
          product_id: "pdt_0NW0UkePdYk623AZeRwpZ",
          credits: 25,
          price: #Decimal<30.00>,
          name: "Pro Package",
          currency: "USD"
        }
      ]
  """
  @spec list_packages() :: [map()]
  def list_packages do
    ["starter", "pro"]
    |> Enum.map(fn package_id ->
      case get_package_details(package_id) do
        {:ok, details} -> Map.put(details, :id, package_id)
        {:error, _reason} -> nil
      end
    end)
    |> Enum.filter(& &1)
  end

  @doc """
  Validates if a package ID exists.

  ## Examples

      iex> ProductMapping.valid_package?("starter")
      true

      iex> ProductMapping.valid_package?("invalid")
      false
  """
  @spec valid_package?(package_id()) :: boolean()
  def valid_package?(package_id) when is_binary(package_id) do
    package_id in ["starter", "pro"]
  end

  @doc """
  Gets the package ID for a given Dodo product ID (reverse lookup).

  First attempts to fetch from database, falls back to hardcoded values.

  ## Examples

      iex> ProductMapping.get_package_by_product_id("pdt_0NVgfw3xekACXtEBDfnWf")
      "starter"

      iex> ProductMapping.get_package_by_product_id("invalid")
      nil
  """
  @spec get_package_by_product_id(product_id()) :: {:ok, package_id()} | {:error, atom()}
  def get_package_by_product_id(product_id) when is_binary(product_id) do
    provider = get_provider()
    environment = get_environment()

    # ENHANCED LOGGING for webhook debugging
    require Logger

    Logger.info("🔍 Looking up product mapping",
      product_id: product_id,
      provider: provider,
      environment: environment
    )

    # Database-only lookup - NO FALLBACKS
    alias Sparkline.Billing.ProviderProductMapping

    case ProviderProductMapping.get_by_product_id(product_id, provider, environment) do
      nil ->
        Logger.error("❌ Product mapping not found in database",
          product_id: product_id,
          provider: provider,
          environment: environment
        )
        {:error, :product_mapping_not_found}

      mapping ->
        Logger.info("✅ Found product mapping in database",
          product_id: product_id,
          package_id: mapping.internal_package_id,
          credits: mapping.credits
        )

        {:ok, mapping.internal_package_id}
    end
  end

  # Private functions

  # Validates that a product_id matches the expected pattern for the current environment.
  # This prevents test product IDs from being used in production and vice versa.
  defp validate_product_id_for_environment(product_id) do
    environment = get_environment()

    cond do
      # Production environment - must use pdt_prod_* pattern
      environment == "production" and String.starts_with?(product_id, "pdt_prod_") ->
        :ok

      # Production environment - reject non-production patterns
      environment == "production" ->
        {:error, :invalid_production_product_id}

      # Sandbox environment - must use pdt_sandbox_* pattern
      environment == "sandbox" and String.starts_with?(product_id, "pdt_sandbox_") ->
        :ok

      # Sandbox environment - reject non-sandbox patterns
      environment == "sandbox" ->
        {:error, :invalid_sandbox_product_id}

      # Test environment - must use pdt_test_* pattern
      environment == "test" and String.starts_with?(product_id, "pdt_test_") ->
        :ok

      # Test environment - reject non-test patterns
      environment == "test" ->
        {:error, :invalid_test_product_id}

      # Unknown environment or invalid format
      true ->
        {:error, :invalid_product_id_format}
    end
  end

  defp get_from_database(package_id, provider, environment) do
    alias Sparkline.Billing.ProviderProductMapping

    # Find mapping by internal package ID
    mappings =
      ProviderProductMapping.list_mappings(provider, environment,
        package_id: package_id,
        include_disabled: false
      )

    case mappings do
      [mapping | _] -> {:ok, mapping.external_product_id}
      [] -> {:error, :not_found}
    end
  rescue
    # If database is not available or table doesn't exist, fall back
    _ -> {:error, :database_unavailable}
  end

  defp get_provider do
    Application.get_env(:sparkline, :billing_provider_name, "dodo")
  end

  defp get_environment do
    config = Application.get_env(:sparkline, :dodo, [])

    case config[:environment] do
      :production -> "production"
      :sandbox -> "sandbox"
      _ -> "test"
    end
  end

  # REMOVED: get_configured_products/0 and @default_products fallback
  # All product mappings must now be in the database - no silent fallbacks
end
