defmodule Mix.Tasks.Billing.UpdateStagingPackages do
  @moduledoc """
  Updates package configurations for staging environment with new pricing.

  ## Usage

      mix billing.update_staging_packages

  This will update:
  - Starter Package: $19 USD → 49 Credits
  - Pro Package: $39 USD → 119 Credits

  NOTE: This task ONLY affects staging environment.
  Production configurations remain unchanged.
  """

  use Mix.Task

  alias Sparkline.Billing.ProviderProductMapping
  alias Sparkline.Repo

  @shortdoc "Updates staging package pricing and credits"

  @impl Mix.Task
  def run(args) do
    # Ensure the app is started
    Mix.Task.run("app.start")

    # Parse arguments
    {opts, _} = OptionParser.parse!(args, strict: [dry_run: :boolean, force: :boolean])
    dry_run = Keyword.get(opts, :dry_run, false)
    force = Keyword.get(opts, :force, false)

    # Check if we're in staging
    is_staging = check_staging_environment()

    if !is_staging && !force do
      Mix.shell().error("❌ This command should only be run in staging environment!")
      Mix.shell().error("   Current environment: #{get_environment_info()}")
      Mix.shell().error("   Use --force to override (DANGEROUS!)")
      System.halt(1)
    end

    Mix.shell().info("🔄 Updating staging package configurations...")
    Mix.shell().info("   Environment: #{get_environment_info()}")
    Mix.shell().info("   Dry run: #{dry_run}")

    # Get current mappings
    provider = get_provider()
    environment = get_environment()

    Mix.shell().info("   Provider: #{provider}")
    Mix.shell().info("   Environment: #{environment}")

    # Update starter package
    update_package(
      provider,
      environment,
      "starter",
      # New credits
      49,
      # New price ($19.00)
      1900,
      dry_run
    )

    # Update pro package
    update_package(
      provider,
      environment,
      "pro",
      # New credits
      119,
      # New price ($39.00)
      3900,
      dry_run
    )

    if dry_run do
      Mix.shell().info("\n⚠️  DRY RUN - No changes were made")
      Mix.shell().info("Run without --dry-run to apply changes")
    else
      Mix.shell().info("\n✅ Package configurations updated successfully!")
    end
  end

  defp update_package(provider, environment, package_id, new_credits, new_price_cents, dry_run) do
    Mix.shell().info("\n📦 Updating #{package_id} package...")

    # Find existing mappings
    mappings =
      ProviderProductMapping.list_mappings(
        provider,
        environment,
        package_id: package_id
      )

    if Enum.empty?(mappings) do
      Mix.shell().warn("   ⚠️  No existing mapping found for #{package_id}")
    else
      Enum.each(mappings, fn mapping ->
        old_credits = mapping.credits
        old_price = mapping.price_cents

        Mix.shell().info("   Found: #{mapping.external_product_id}")
        Mix.shell().info("   Old: #{old_credits} credits, $#{old_price / 100}")
        Mix.shell().info("   New: #{new_credits} credits, $#{new_price_cents / 100}")

        if !dry_run do
          attrs = %{
            credits: new_credits,
            price_cents: new_price_cents,
            metadata:
              Map.merge(mapping.metadata || %{}, %{
                "features" => [
                  "#{new_credits} analysis credits",
                  "Priority support",
                  "Advanced API access"
                ],
                "updated_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
                "updated_by" => "staging_package_update"
              })
          }

          changeset = ProviderProductMapping.changeset(mapping, attrs)

          case Repo.update(changeset) do
            {:ok, _updated} ->
              Mix.shell().info("   ✅ Updated successfully")

            {:error, changeset} ->
              Mix.shell().error("   ❌ Update failed: #{inspect(changeset.errors)}")
          end
        end
      end)
    end
  end

  defp check_staging_environment do
    environment = System.get_env("ENVIRONMENT")
    fly_app_name = System.get_env("FLY_APP_NAME")
    database_url = System.get_env("DATABASE_URL") || ""

    cond do
      environment == "staging" -> true
      fly_app_name == "sparkline-staging" -> true
      String.contains?(database_url, "sparkline-staging-db.flycast") -> true
      true -> false
    end
  end

  defp get_environment_info do
    %{
      environment: System.get_env("ENVIRONMENT"),
      fly_app_name: System.get_env("FLY_APP_NAME"),
      mix_env: System.get_env("MIX_ENV"),
      database_url: System.get_env("DATABASE_URL") |> mask_database_url()
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Enum.map(fn {k, v} -> "#{k}=#{v}" end)
    |> Enum.join(", ")
  end

  defp mask_database_url(nil), do: nil

  defp mask_database_url(url) do
    if String.contains?(url, "staging") do
      "***staging-db***"
    else
      "***production-db***"
    end
  end

  defp get_provider do
    Application.get_env(:sparkline, :billing_provider_name) ||
      System.get_env("BILLING_PROVIDER") ||
      "dodo"
  end

  defp get_environment do
    config = Application.get_env(:sparkline, :dodo, [])

    case config[:environment] do
      :production ->
        "production"

      :sandbox ->
        "sandbox"

      :test ->
        "test"

      nil ->
        cond do
          System.get_env("FLY_APP_NAME") != nil -> "production"
          System.get_env("ENVIRONMENT") != nil -> System.get_env("ENVIRONMENT")
          true -> "test"
        end
    end
  end
end
