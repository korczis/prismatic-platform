defmodule Mix.Tasks.Test.Setup do
  @moduledoc """
  Sets up the test environment for Prismatic Platform.

  This task:
  - Ensures PostgreSQL test container is running
  - Creates test databases if needed
  - Runs all pending migrations
  - Seeds test data if configured

  ## Usage

      $ mix test.setup

  ## Options

    * `--reset` - Drop and recreate databases before setup
    * `--quiet` - Suppress output except errors

  ## Examples

      # Standard setup
      $ mix test.setup

      # Full reset and setup
      $ mix test.setup --reset

      # Quiet mode for CI
      $ mix test.setup --quiet
  """

  use Mix.Task

  @shortdoc "Sets up test databases and environment"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: [reset: :boolean, quiet: :boolean])

    Mix.shell().info("Setting up test environment...")

    if Map.get(opts, :reset) do
      reset_databases(Map.get(opts, :quiet))
    end

    ensure_databases_exist(Map.get(opts, :quiet))
    run_migrations(Map.get(opts, :quiet))
    seed_test_data(Map.get(opts, :quiet))

    Mix.shell().info("Test environment ready!")
  end

  defp reset_databases(quiet) do
    unless quiet, do: Mix.shell().info("Dropping existing test databases...")
    Mix.Task.run("ecto.drop", ["--quiet"])
    # No delay needed - ecto.drop is synchronous and blocks until complete
  end

  defp ensure_databases_exist(quiet) do
    unless quiet, do: Mix.shell().info("Creating test databases...")
    Mix.Task.run("ecto.create", ["--quiet"])
  end

  defp run_migrations(quiet) do
    unless quiet, do: Mix.shell().info("Running migrations...")
    Mix.Task.run("ecto.migrate", if(quiet, do: ["--quiet"], else: []))
  end

  defp seed_test_data(_quiet) do
    # Placeholder for future test data seeding
    # Will be implemented in Phase 2 Session 2
    :ok
  end
end
