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

  # Default product mappings (test environment)
  @default_products %{
    "starter" => "pdt_0NVgfw3xekACXtEBDfnWf",
    "pro" => "pdt_0NW0UkePdYk623AZeRwpZ"
  }

  # Package credit amounts
  @package_credits %{
    "starter" => 6,
    "pro" => 25
  }

  # Package pricing (in USD)
  @package_pricing %{
    "starter" => Decimal.new("10.00"),
    "pro" => Decimal.new("30.00")
  }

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
  @spec get_product_id(package_id()) :: product_id() | nil
  def get_product_id(package_id) when is_binary(package_id) do
    provider = get_provider()
    environment = get_environment()

    # Try database first
    case get_from_database(package_id, provider, environment) do
      {:ok, product_id} ->
        product_id

      {:error, _} ->
        # Fall back to hardcoded config
        products = get_configured_products()
        Map.get(products, package_id)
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
  @spec get_credits(package_id()) :: credits() | nil
  def get_credits(package_id) when is_binary(package_id) do
    if is_staging_environment?() do
      # Staging pricing
      case package_id do
        "starter" -> 49
        "pro" -> 119
        _ -> nil
      end
    else
      # Production pricing (default)
      Map.get(@package_credits, package_id)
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
  @spec get_price(package_id()) :: Decimal.t() | nil
  def get_price(package_id) when is_binary(package_id) do
    if is_staging_environment?() do
      # Staging pricing
      case package_id do
        "starter" -> Decimal.new("19.00")
        "pro" -> Decimal.new("39.00")
        _ -> nil
      end
    else
      # Production pricing (default)
      Map.get(@package_pricing, package_id)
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
    Map.get(@package_names, package_id)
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
  @spec get_package_details(package_id()) :: package_details() | nil
  def get_package_details(package_id) when is_binary(package_id) do
    with product_id when not is_nil(product_id) <- get_product_id(package_id),
         credits when not is_nil(credits) <- get_credits(package_id),
         price when not is_nil(price) <- get_price(package_id),
         name when not is_nil(name) <- get_name(package_id) do
      %{
        product_id: product_id,
        credits: credits,
        price: price,
        name: name,
        currency: "USD"
      }
    else
      _ -> nil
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
  @spec list_packages() :: [package_details()]
  def list_packages do
    ["starter", "pro"]
    |> Enum.map(fn package_id ->
      details = get_package_details(package_id)
      Map.put(details, :id, package_id)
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
  @spec get_package_by_product_id(product_id()) :: package_id() | nil
  def get_package_by_product_id(product_id) when is_binary(product_id) do
    provider = get_provider()
    environment = get_environment()

    # ENHANCED LOGGING for webhook debugging
    require Logger

    Logger.info("🔍 Looking up product mapping",
      product_id: product_id,
      provider: provider,
      environment: environment,
      dodo_config: inspect(Application.get_env(:sparkline, :dodo, [])),
      dodo_env_var: System.get_env("DODO_ENVIRONMENT")
    )

    # Try database lookup first
    alias Sparkline.Billing.ProviderProductMapping

    case ProviderProductMapping.get_by_product_id(product_id, provider, environment) do
      nil ->
        Logger.warning("⚠️  No product mapping found in database, trying fallback",
          product_id: product_id,
          provider: provider,
          environment: environment
        )

        # Fall back to hardcoded reverse lookup
        products = get_configured_products()

        result =
          Enum.find_value(products, fn {package_id, prod_id} ->
            if prod_id == product_id, do: package_id, else: nil
          end)

        if result do
          Logger.info("✅ Found product mapping via fallback",
            product_id: product_id,
            package_id: result
          )
        else
          Logger.error("❌ Product mapping not found anywhere!",
            product_id: product_id,
            provider: provider,
            environment: environment,
            configured_products: inspect(products)
          )
        end

        result

      mapping ->
        Logger.info("✅ Found product mapping in database",
          product_id: product_id,
          package_id: mapping.internal_package_id,
          credits: mapping.credits
        )

        mapping.internal_package_id
    end
  end

  # Private functions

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

  defp get_configured_products do
    config = Application.get_env(:sparkline, :dodo, [])
    products = config[:products] || %{}
    environment = config[:environment] || :test

    case environment do
      :production ->
        Map.get(products, :production, @default_products)

      _ ->
        Map.get(products, :test, @default_products)
    end
  end

  defp is_staging_environment? do
    # Check multiple sources to determine if we're in staging
    environment = System.get_env("ENVIRONMENT")
    fly_app_name = System.get_env("FLY_APP_NAME")
    database_url = System.get_env("DATABASE_URL") || ""

    cond do
      # Explicitly set to staging
      environment == "staging" ->
        true

      # Fly.io staging app name
      fly_app_name == "sparkline-staging" ->
        true

      # Staging database connection
      String.contains?(database_url, "sparkline-staging-db.flycast") ->
        true

      # Default to false (production behavior)
      true ->
        false
    end
  end
end
