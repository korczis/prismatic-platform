defmodule Mix.Tasks.Billing.SeedProductMappings do
  @moduledoc """
  Seeds provider product mappings from configuration.

  This task creates or updates product mappings in the database based on
  environment variables and configuration.

  ## Usage

      mix billing.seed_product_mappings

  ## Environment Variables

  The following environment variables control the product mappings:

    - `DODO_STARTER_PRODUCT_ID` - Dodo product ID for starter package
    - `DODO_PRO_PRODUCT_ID` - Dodo product ID for pro package
    - `DODO_ENTERPRISE_PRODUCT_ID` - Dodo product ID for enterprise package (optional)

  You can also use provider-agnostic names:

    - `STRIPE_STARTER_PRODUCT_ID` - Stripe product ID for starter package
    - `STRIPE_PRO_PRODUCT_ID` - Stripe product ID for pro package

  ## Options

    - `--environment` - Override environment (test/sandbox/staging/production)
    - `--provider` - Override provider (dodo/stripe/lemonsqueezy)
    - `--dry-run` - Show what would be seeded without making changes

  ## Examples

      # Seed with defaults from env vars
      mix billing.seed_product_mappings

      # Seed for production environment
      mix billing.seed_product_mappings --environment production

      # Seed Stripe mappings
      mix billing.seed_product_mappings --provider stripe

      # Dry run to see what would be created
      mix billing.seed_product_mappings --dry-run
  """

  use Mix.Task
  alias Sparkline.Billing.ProviderProductMapping
  require Logger

  @shortdoc "Seeds provider product mappings from configuration"

  @impl Mix.Task
  def run(args) do
    # Start the app to get database access
    Mix.Task.run("app.start")

    # Parse arguments
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          environment: :string,
          provider: :string,
          dry_run: :boolean
        ]
      )

    dry_run = Keyword.get(opts, :dry_run, false)
    environment = Keyword.get(opts, :environment) || get_environment()
    provider = Keyword.get(opts, :provider) || get_provider()

    if dry_run do
      Logger.info("🔍 DRY RUN MODE - No changes will be made")
    end

    Logger.info("🌱 Seeding product mappings for #{provider} in #{environment} environment...")

    # Get product IDs from environment
    mappings = build_mappings(provider, environment)

    if dry_run do
      display_dry_run(mappings)
    else
      seed_mappings(mappings)
    end
  end

  defp get_environment do
    cond do
      System.get_env("MIX_ENV") == "prod" -> "production"
      System.get_env("FLY_APP_NAME") != nil -> "production"
      System.get_env("RAILWAY_ENVIRONMENT") != nil -> System.get_env("RAILWAY_ENVIRONMENT")
      System.get_env("ENVIRONMENT") != nil -> System.get_env("ENVIRONMENT")
      true -> "test"
    end
  end

  defp get_provider do
    Application.get_env(:sparkline, :billing_provider_name) ||
      System.get_env("BILLING_PROVIDER") ||
      "dodo"
  end

  defp build_mappings(provider, environment) do
    provider_upper = String.upcase(provider)

    # Try provider-specific env vars first, then fall back to DODO_ vars
    starter_product_id =
      System.get_env("#{provider_upper}_STARTER_PRODUCT_ID") ||
        System.get_env("DODO_STARTER_PRODUCT_ID")

    pro_product_id =
      System.get_env("#{provider_upper}_PRO_PRODUCT_ID") ||
        System.get_env("DODO_PRO_PRODUCT_ID")

    enterprise_product_id =
      System.get_env("#{provider_upper}_ENTERPRISE_PRODUCT_ID") ||
        System.get_env("DODO_ENTERPRISE_PRODUCT_ID")

    # Use test defaults if not configured
    starter_product_id =
      starter_product_id || get_default_product_id(provider, "starter", environment)

    pro_product_id = pro_product_id || get_default_product_id(provider, "pro", environment)

    # Build base mappings
    mappings = []

    mappings =
      if starter_product_id do
        [build_starter_mapping(provider, environment, starter_product_id) | mappings]
      else
        mappings
      end

    mappings =
      if pro_product_id do
        [build_pro_mapping(provider, environment, pro_product_id) | mappings]
      else
        mappings
      end

    mappings =
      if enterprise_product_id do
        [build_enterprise_mapping(provider, environment, enterprise_product_id) | mappings]
      else
        mappings
      end

    Enum.reverse(mappings)
  end

  defp get_default_product_id("dodo", "starter", "test"), do: "pdt_0NVgfw3xekACXtEBDfnWf"
  defp get_default_product_id("dodo", "pro", "test"), do: "pdt_0NW0UkePdYk623AZeRwpZ"
  defp get_default_product_id(_, _, _), do: nil

  defp build_starter_mapping(provider, environment, product_id) do
    %{
      provider: provider,
      environment: environment,
      external_product_id: product_id,
      internal_package_id: "starter",
      credits: 6,
      price_cents: 1000,
      currency: "USD",
      name: "Starter Package",
      description: "Perfect for trying out the platform",
      metadata: %{
        "features" => ["6 analysis credits", "Standard support", "API access"],
        "renewal" => "monthly",
        "trial_days" => 0
      }
    }
  end

  defp build_pro_mapping(provider, environment, product_id) do
    %{
      provider: provider,
      environment: environment,
      external_product_id: product_id,
      internal_package_id: "pro",
      credits: 25,
      price_cents: 3000,
      currency: "USD",
      name: "Pro Package",
      description: "For power users and small teams",
      metadata: %{
        "features" => ["25 analysis credits", "Priority support", "Advanced API access"],
        "renewal" => "monthly",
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
      metadata: %{
        "features" => [
          "100 analysis credits",
          "Dedicated support",
          "Full API access",
          "Custom integrations",
          "SLA guarantee"
        ],
        "renewal" => "monthly",
        "custom_pricing" => true
      }
    }
  end

  defp display_dry_run(mappings) do
    Logger.info("\n📋 Would create/update the following mappings:\n")

    Enum.each(mappings, fn mapping ->
      Logger.info("""
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      📦 Package: #{mapping.internal_package_id}
      🔑 Product ID: #{mapping.external_product_id}
      💳 Provider: #{mapping.provider}
      🌍 Environment: #{mapping.environment}
      💰 Price: $#{mapping.price_cents / 100} #{mapping.currency}
      ✨ Credits: #{mapping.credits}
      📝 Description: #{mapping.description}
      """)
    end)

    Logger.info("\n✅ Dry run complete. Use without --dry-run to apply changes.")
  end

  defp seed_mappings(mappings) do
    Logger.info("📤 Upserting #{Enum.count(mappings)} product mapping(s)...")

    case ProviderProductMapping.upsert_mappings(mappings) do
      {:ok, created_mappings} ->
        Logger.info("✅ Successfully seeded #{Enum.count(created_mappings)} product mapping(s):")

        Enum.each(created_mappings, fn mapping ->
          Logger.info("  • #{mapping.internal_package_id} => #{mapping.external_product_id}")
        end)

        verify_mappings(created_mappings)

      {:error, errors} ->
        Logger.error("❌ Failed to seed product mappings:")

        Enum.each(errors, fn
          {:error, %Ecto.Changeset{} = changeset} ->
            errors = format_changeset_errors(changeset)
            Logger.error("  • #{errors}")

          {:error, reason} ->
            Logger.error("  • #{inspect(reason)}")
        end)

        Mix.raise("Product mapping seeding failed")
    end
  end

  defp verify_mappings(mappings) do
    Logger.info("\n🔍 Verifying mappings...")

    Enum.each(mappings, fn mapping ->
      # Test lookup by product ID
      result =
        ProviderProductMapping.get_by_product_id(
          mapping.external_product_id,
          mapping.provider,
          mapping.environment
        )

      if result do
        Logger.info("  ✓ #{mapping.internal_package_id}: Lookup successful")
      else
        Logger.warning("  ✗ #{mapping.internal_package_id}: Lookup failed!")
      end
    end)

    Logger.info("\n🎉 Product mapping seeding complete!")
  end

  defp format_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
    |> Enum.map(fn {field, errors} ->
      "#{field}: #{Enum.join(errors, ", ")}"
    end)
    |> Enum.join("; ")
  end
end
