defmodule Mix.Tasks.Production.Rollback do
  @moduledoc """
  Rollback to previous deployment version.

  ## Usage

      # Rollback to specific version
      mix production.rollback --to-version 1.1.0

      # Rollback without migration rollback
      mix production.rollback --to-version 1.1.0 --no-rollback-migrations

      # Force rollback without confirmation
      mix production.rollback --to-version 1.1.0 --force

  ## Options

    * `--to-version` - Version to rollback to (required)
    * `--no-rollback-migrations` - Skip database migration rollback
    * `--force` - Skip confirmation prompt

  ## Examples

      mix production.rollback --to-version 1.1.0
      mix production.rollback --to-version 1.1.0 --force
  """

  use Mix.Task
  require Logger

  alias Prismatic.Production.Deployment

  @shortdoc "Rollback production deployment"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Parse arguments
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        strict: [
          to_version: :string,
          no_rollback_migrations: :boolean,
          force: :boolean
        ]
      )

    # Validate required arguments
    to_version = Map.get(opts, :to_version) || Mix.raise("--to-version is required")
    rollback_migrations? = !Map.get(opts, :no_rollback_migrations)
    force? = Map.get(opts, :force, false)

    # Start application
    Mix.Task.run("app.start")

    # Display rollback plan
    display_rollback_plan(to_version, rollback_migrations?)

    # Confirm rollback
    unless force? do
      unless confirm_rollback?() do
        Mix.shell().info("Rollback cancelled.")
        exit(:normal)
      end
    end

    # Execute rollback
    Mix.shell().info("\n⚠️  Starting rollback...")

    case Deployment.rollback(
           to_version: to_version,
           rollback_migrations: rollback_migrations?
         ) do
      {:ok, :rolled_back} ->
        Mix.shell().info("\n✅ Rollback completed successfully!")
        Mix.shell().info("System restored to version #{to_version}")

      {:error, reason} ->
        Mix.shell().error("\n❌ Rollback failed: #{inspect(reason)}")
        Mix.shell().error("⚠️  CRITICAL: Manual intervention required!")
        exit({:shutdown, 1})
    end
  end

  defp display_rollback_plan(to_version, rollback_migrations?) do
    Mix.shell().info("""

    ============================================================
    ROLLBACK PLAN
    ============================================================

    ⚠️  WARNING: This will rollback the current deployment

    Target Version: #{to_version}
    Rollback Migrations: #{rollback_migrations?}

    Rollback Steps:
    #{if rollback_migrations?, do: "1. Rollback database migrations", else: "1. (Migration rollback skipped)"}
    2. Deploy previous version (#{to_version})
    3. Verify deployment health
    4. Smoke tests

    ============================================================
    """)
  end

  defp confirm_rollback? do
    Mix.shell().error("⚠️  This is a destructive operation!")

    case Mix.shell().prompt("Proceed with rollback? [y/N]") do
      answer when answer in ["y", "Y", "yes", "Yes", "YES"] -> true
      _ -> false
    end
  end
end
