defmodule Sparkline.Billing.ProductMappingSeeder do
  @moduledoc """
  Automatically seeds product mappings on application startup.

  This module is called during application initialization to ensure
  product mappings are present in the database. It only runs if
  AUTO_SEED_PRODUCT_MAPPINGS is set to "true" (default).

  ## Configuration

  Set these environment variables before starting the application:

    - `AUTO_SEED_PRODUCT_MAPPINGS` - Enable auto-seeding (default: "true")
    - `DODO_STARTER_PRODUCT_ID` - Product ID for starter package
    - `DODO_PRO_PRODUCT_ID` - Product ID for pro package
    - `DODO_ENTERPRISE_PRODUCT_ID` - Product ID for enterprise package (optional)

  ## Usage

  This module is automatically called by the application supervisor.
  You can also manually trigger seeding:

      Sparkline.Billing.ProductMappingSeeder.seed()
  """

  require Logger
  alias Sparkline.Billing.ProviderProductMapping

  # In dev/test, billing env vars are typically not configured.
  # Use debug level to avoid noisy warnings/errors during local development.
  @dev_or_test Mix.env() in [:dev, :test]

  @doc """
  Seeds product mappings if auto-seeding is enabled.

  Called automatically on application startup.
  """
  @spec seed() :: :ok | {:error, any()}
  def seed do
    if auto_seed_enabled?() do
      Logger.info("🌱 Auto-seeding product mappings...")
      do_seed()
    else
      Logger.debug("Product mapping auto-seed disabled")
      :ok
    end
  end

  @doc """
  Forces seeding regardless of auto-seed configuration.
  """
  @spec seed!() :: :ok | {:error, any()}
  def seed! do
    Logger.info("🌱 Force seeding product mappings...")
    do_seed()
  end

  @doc """
  Generates product mappings for testing.

  This function is used by tests to generate mappings without seeding them to the database.
  """
  @spec generate_mappings(String.t(), String.t()) :: [map()]
  def generate_mappings(provider, environment) do
    build_mappings(provider, environment)
  end

  @doc """
  Seeds mappings if auto-seed is enabled. Used by tests.
  """
  @spec seed_if_enabled() :: :ok | {:error, any()}
  def seed_if_enabled, do: seed()

  defp do_seed do
    provider = get_provider()
    environment = get_environment()

    # ENHANCED: Structured logging for production debugging
    Logger.info("🌱 Product mapping seeder starting",
      provider: provider,
      environment: environment,
      auto_seed_enabled: auto_seed_enabled?(),
      dodo_environment: System.get_env("DODO_ENVIRONMENT"),
      dodo_config: inspect(Application.get_env(:sparkline, :dodo, [])),
      fly_app_name: System.get_env("FLY_APP_NAME"),
      mix_env: System.get_env("MIX_ENV")
    )

    # Build mappings from environment variables
    mappings = build_mappings(provider, environment)

    # Enhanced logging with environment variable status
    env_vars_status = %{
      dodo_starter: System.get_env("DODO_STARTER_PRODUCT_ID"),
      dodo_pro: System.get_env("DODO_PRO_PRODUCT_ID"),
      dodo_enterprise: System.get_env("DODO_ENTERPRISE_PRODUCT_ID"),
      billing_provider: System.get_env("BILLING_PROVIDER")
    }

    if Enum.empty?(mappings) do
      if @dev_or_test do
        Logger.debug("No product mappings configured (billing env vars not set in dev/test)",
          provider: provider,
          environment: environment
        )
      else
        Logger.warning("No product mappings configured. Using defaults for test environment.",
          provider: provider,
          environment: environment,
          env_vars_found: env_vars_status
        )
      end

      if environment == "test" || environment == "sandbox" do
        # STRICT FIX: Only seed the current environment - no cross-contamination
        environment = get_environment()
        current_env_mappings = build_environment_specific_mappings(provider, environment)

        all_mappings = current_env_mappings

        # ARCHER SUPREME FIX: Handle empty environment-specific mappings gracefully
        if Enum.empty?(all_mappings) do
          if @dev_or_test do
            Logger.debug("No environment-specific mappings found for #{environment} environment",
              provider: provider,
              environment: environment
            )
          else
            Logger.info("No environment-specific mappings found for #{environment} environment",
              provider: provider,
              environment: environment,
              env_vars_checked: env_vars_status
            )
          end

          :ok
        else
          Logger.info(
            "📝 Using environment-specific mappings only (no cross-contamination)",
            environment: environment,
            count: Enum.count(all_mappings),
            mappings:
              Enum.map(all_mappings, fn m ->
                env_str = if m.environment, do: m.environment, else: "global"
                "#{env_str}:#{m.internal_package_id} => #{m.external_product_id}"
              end)
          )

          seed_mappings(all_mappings)
        end
      else
        if @dev_or_test do
          Logger.debug("No product ID env vars configured (expected in dev/test)",
            provider: provider,
            environment: environment
          )

          :ok
        else
          Logger.error("Production/staging requires explicit product ID configuration!",
            provider: provider,
            environment: environment,
            required_env_vars: [
              "#{String.upcase(provider)}_STARTER_PRODUCT_ID",
              "#{String.upcase(provider)}_PRO_PRODUCT_ID"
            ],
            current_env_vars: env_vars_status
          )

          {:error, :no_mappings_configured}
        end
      end
    else
      Logger.info("🔧 Using configured environment variable mappings",
        provider: provider,
        environment: environment,
        count: Enum.count(mappings),
        env_vars_found: env_vars_status
      )

      seed_mappings(mappings)
    end
  end

  defp seed_mappings(mappings) do
    mapping_count = Enum.count(mappings)

    # ARCHER SUPREME FIX: Handle empty mappings gracefully
    if mapping_count == 0 do
      Logger.info("🔍 No product mappings to seed (empty configuration)")
      :ok
    else
      Logger.info("🚀 Starting upsert of #{mapping_count} product mappings...")

      case ProviderProductMapping.upsert_mappings(mappings) do
        {:ok, created} ->
          # Get the actual total count from database after upsert
          total_count =
            try do
              import Ecto.Query

              query = from m in ProviderProductMapping, select: count(m.id)
              Sparkline.Repo.one(query) || Enum.count(created)
            rescue
              _ -> Enum.count(created)
            end

          created_count = Enum.count(created)

          # ARCHER SUPREME FIX: Safe access to first element with proper guards
          {sample_provider, sample_environment} =
            case created do
              [] -> {"unknown", "unknown"}
              [first_mapping | _] -> {first_mapping.provider, first_mapping.environment}
            end

          Logger.info(
            "✅ Successfully seeded #{created_count} product mapping(s) - Total in DB: #{total_count}",
            provider: sample_provider,
            environment: sample_environment,
            seeded_count: created_count,
            total_mappings: total_count
          )

          Enum.each(created, fn mapping ->
            env_str = if mapping.environment, do: "(#{mapping.environment})", else: "(global)"

            Logger.info(
              "  📦 #{env_str} #{mapping.internal_package_id} => #{mapping.external_product_id} (#{mapping.credits} credits, $#{mapping.price_cents / 100})",
              package_id: mapping.internal_package_id,
              product_id: mapping.external_product_id,
              environment: mapping.environment,
              credits: mapping.credits,
              price_cents: mapping.price_cents,
              enabled: mapping.enabled
            )
          end)

          :ok

        {:error, errors} ->
          Logger.error("❌ Failed to seed product mappings",
            error_count: Enum.count(errors),
            errors: inspect(errors, limit: :infinity)
          )

          {:error, errors}
      end
    end
  end

  defp build_mappings(provider, environment) do
    provider_upper = String.upcase(provider)

    # Get product IDs from environment
    starter_id =
      System.get_env("#{provider_upper}_STARTER_PRODUCT_ID") ||
        System.get_env("DODO_STARTER_PRODUCT_ID")

    pro_id =
      System.get_env("#{provider_upper}_PRO_PRODUCT_ID") ||
        System.get_env("DODO_PRO_PRODUCT_ID")

    enterprise_id =
      System.get_env("#{provider_upper}_ENTERPRISE_PRODUCT_ID") ||
        System.get_env("DODO_ENTERPRISE_PRODUCT_ID")

    mappings = []

    mappings =
      if starter_id do
        [build_starter_mapping(provider, environment, starter_id) | mappings]
      else
        mappings
      end

    mappings =
      if pro_id do
        [build_pro_mapping(provider, environment, pro_id) | mappings]
      else
        mappings
      end

    mappings =
      if enterprise_id do
        [build_enterprise_mapping(provider, environment, enterprise_id) | mappings]
      else
        mappings
      end

    Enum.reverse(mappings)
  end

  defp build_environment_specific_mappings(provider, environment) do
    provider_upper = String.upcase(provider)

    # Get product IDs from environment variables
    starter_id =
      System.get_env("#{provider_upper}_STARTER_PRODUCT_ID") ||
        System.get_env("DODO_STARTER_PRODUCT_ID")

    pro_id =
      System.get_env("#{provider_upper}_PRO_PRODUCT_ID") ||
        System.get_env("DODO_PRO_PRODUCT_ID")

    # Only generate mappings if we have actual product IDs
    mappings = []

    mappings =
      if starter_id do
        [build_starter_mapping(provider, environment, starter_id) | mappings]
      else
        if @dev_or_test do
          Logger.debug("No STARTER_PRODUCT_ID configured for #{provider} in #{environment}")
        else
          Logger.warning("No STARTER_PRODUCT_ID configured for #{provider} in #{environment}")
        end

        mappings
      end

    mappings =
      if pro_id do
        [build_pro_mapping(provider, environment, pro_id) | mappings]
      else
        if @dev_or_test do
          Logger.debug("No PRO_PRODUCT_ID configured for #{provider} in #{environment}")
        else
          Logger.warning("No PRO_PRODUCT_ID configured for #{provider} in #{environment}")
        end

        mappings
      end

    if Enum.empty?(mappings) do
      if @dev_or_test do
        Logger.debug("No product IDs found in environment variables for #{provider}")
      else
        Logger.error("No product IDs found in environment variables for #{provider}")
        Logger.error("   Please set DODO_STARTER_PRODUCT_ID and DODO_PRO_PRODUCT_ID")
      end

      []
    else
      mappings
    end
  end

  # REMOVED: build_default_mappings with dangerous nil environment support

  defp build_starter_mapping(provider, environment, product_id) do
    # Check if we're in staging environment
    is_staging = is_staging_environment?()

    # Use different pricing for staging vs production
    {credits, price_cents} =
      if is_staging do
        # Staging: $19 USD → 49 Credits
        {49, 1900}
      else
        # Production: $19 USD → 40 Credits
        {40, 1900}
      end

    %{
      provider: provider,
      environment: environment,
      external_product_id: product_id,
      internal_package_id: "starter",
      credits: credits,
      price_cents: price_cents,
      currency: "USD",
      name: "Starter Package",
      description: "Perfect for trying out the platform",
      enabled: true,
      priority: 100,
      metadata: %{
        "features" => ["#{credits} analysis credits", "Standard support", "API access"],
        "renewal" => "monthly",
        "recommended" => false
      }
    }
  end

  defp build_pro_mapping(provider, environment, product_id) do
    # Check if we're in staging environment
    is_staging = is_staging_environment?()

    # Use different pricing for staging vs production
    {credits, price_cents} =
      if is_staging do
        # Staging: $39 USD → 119 Credits
        {119, 3900}
      else
        # Production: $39 USD → 110 Credits
        {110, 3900}
      end

    %{
      provider: provider,
      environment: environment,
      external_product_id: product_id,
      internal_package_id: "pro",
      credits: credits,
      price_cents: price_cents,
      currency: "USD",
      name: "Pro Package",
      description: "For power users and small teams",
      enabled: true,
      priority: 100,
      metadata: %{
        "features" => ["#{credits} analysis credits", "Priority support", "Advanced API access"],
        "renewal" => "monthly",
        "recommended" => true,
        "popular" => true
      }
    }
  end

  defp build_enterprise_mapping(provider, environment, product_id) do
    %{
      provider: provider,
      environment: environment,
      external_product_id: product_id,
      internal_package_id: "enterprise",
      credits: 100,
      price_cents: 10_000,
      currency: "USD",
      name: "Enterprise Package",
      description: "For large teams and organizations",
      enabled: true,
      priority: 100,
      metadata: %{
        "features" => [
          "100 analysis credits",
          "Dedicated support",
          "Full API access",
          "Custom integrations",
          "SLA guarantee"
        ],
        "renewal" => "monthly",
        "custom_pricing" => true,
        "contact_sales" => true
      }
    }
  end

  defp auto_seed_enabled? do
    Application.get_env(:sparkline, :product_mappings, [])
    |> Keyword.get(:auto_seed, true)
  end

  defp get_provider do
    Application.get_env(:sparkline, :billing_provider_name) ||
      System.get_env("BILLING_PROVIDER") ||
      "dodo"
  end

  defp get_environment do
    # CRITICAL: This MUST match billing_controller.ex get_webhook_environment() EXACTLY
    # Both seeder and webhook handler must use identical environment detection
    config = Application.get_env(:sparkline, :dodo, [])
    # ARCHER SUPREME FIX: Use keyword list access, not Map.get on list
    env_atom = config[:environment]

    Logger.debug("Environment detection",
      config_env_atom: inspect(env_atom),
      dodo_env_var: System.get_env("DODO_ENVIRONMENT"),
      will_return:
        case env_atom do
          :production -> "production"
          :sandbox -> "sandbox"
          _ -> "test"
        end
    )

    case env_atom do
      :production -> "production"
      :sandbox -> "sandbox"
      # Default to test (matches webhook handler)
      _ -> "test"
    end
  end

  defp is_staging_environment? do
    # Check multiple sources to determine if we're in staging
    # This matches the detection logic used in config/runtime.exs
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
