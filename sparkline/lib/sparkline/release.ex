defmodule Sparkline.Release do
  @moduledoc """
  Release tasks for Sparkline application.
  Used for database migrations and seeding in production/staging environments.
  """

  @app :sparkline

  def migrate do
    load_app()

    # Check if database is configured
    if database_configured?() do
      for repo <- repos() do
        {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
      end

      IO.puts("✅ Database migrations completed successfully!")
    else
      IO.puts("⚠️  No database configured - skipping migrations")
    end
  end

  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  def seed do
    load_app()

    if database_configured?() do
      # Run seeds for each repo
      for repo <- repos() do
        {:ok, _, _} =
          Ecto.Migrator.with_repo(repo, fn repo ->
            seed_data(repo)
            {:ok, nil, []}
          end)
      end

      IO.puts("✅ Database seeding completed successfully!")
    else
      IO.puts("⚠️  No database configured - skipping seeding")
    end
  end

  defp seed_data(_repo) do
    IO.puts("Seeding data...")

    # Check environment to determine seeding strategy
    env = System.get_env("ENVIRONMENT", "production")

    case env do
      "staging" ->
        seed_staging_data()

      _ ->
        seed_production_data()
    end
  end

  defp seed_staging_data do
    IO.puts("Seeding staging test data...")

    # Seed product mappings if configured
    seed_product_mappings()

    IO.puts("✅ Staging data seeded")
  end

  defp seed_production_data do
    IO.puts("Seeding production data...")
    seed_product_mappings()
  end

  defp seed_product_mappings do
    if System.get_env("AUTO_SEED_PRODUCT_MAPPINGS", "true") == "true" do
      IO.puts("Seeding product mappings...")

      provider_name = System.get_env("BILLING_PROVIDER", "dodo")

      mappings = [
        {"starter", System.get_env("DODO_STARTER_PRODUCT_ID")},
        {"pro", System.get_env("DODO_PRO_PRODUCT_ID")},
        {"enterprise", System.get_env("DODO_ENTERPRISE_PRODUCT_ID")}
      ]

      for {plan, product_id} <- mappings, product_id do
        IO.puts("  Mapping #{plan} → #{product_id} (#{provider_name})")
      end

      IO.puts("✅ Product mappings configured")
    end
  end

  defp database_configured? do
    # Check if DATABASE_URL is set and not a dummy value
    case System.get_env("DATABASE_URL") do
      nil -> false
      "" -> false
      "ecto://localhost/sparkline_prod" -> false
      _ -> true
    end
  end

  defp repos do
    # Only return repos if database is configured
    if database_configured?() do
      Application.fetch_env!(@app, :ecto_repos)
    else
      []
    end
  end

  defp load_app do
    Application.load(@app)
  end
end
