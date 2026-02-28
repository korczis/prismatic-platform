defmodule Mix.Tasks.Production.Deploy do
  @moduledoc """
  Execute production deployment with validation and smoke tests.

  ## Usage

      # Deploy with default strategy (blue-green)
      mix production.deploy --version 1.2.0

      # Deploy with specific strategy
      mix production.deploy --version 1.2.0 --strategy rolling

      # Skip migrations
      mix production.deploy --version 1.2.0 --skip-migrations

      # Skip smoke tests (not recommended)
      mix production.deploy --version 1.2.0 --no-smoke-tests

  ## Options

    * `--version` - Version to deploy (required)
    * `--strategy` - Deployment strategy: blue_green, rolling, recreate (default: blue_green)
    * `--skip-migrations` - Skip database migrations
    * `--no-smoke-tests` - Skip smoke tests after deployment
    * `--force` - Skip confirmation prompt

  ## Examples

      mix production.deploy --version 1.2.0
      mix production.deploy --version 1.2.0 --strategy rolling
      mix production.deploy --version 1.2.0 --skip-migrations --force
  """

  use Mix.Task
  require Logger

  alias Prismatic.Production.Deployment

  @shortdoc "Execute production deployment"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Parse arguments
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        strict: [
          version: :string,
          strategy: :string,
          skip_migrations: :boolean,
          no_smoke_tests: :boolean,
          force: :boolean
        ]
      )

    # Validate required arguments
    version = Map.get(opts, :version) || Mix.raise("--version is required")

    strategy =
      case Map.get(opts, :strategy) do
        nil -> :blue_green
        "blue_green" -> :blue_green
        "rolling" -> :rolling
        "recreate" -> :recreate
        other -> Mix.raise("Invalid strategy: #{other}. Use: blue_green, rolling, recreate")
      end

    skip_migrations? = Map.get(opts, :skip_migrations, false)
    smoke_tests? = !Map.get(opts, :no_smoke_tests)
    force? = Map.get(opts, :force, false)

    # Start application
    Mix.Task.run("app.start")

    # Display deployment plan
    display_deployment_plan(version, strategy, skip_migrations?, smoke_tests?)

    # Confirm deployment
    unless force? do
      unless confirm_deployment?() do
        Mix.shell().info("Deployment cancelled.")
        exit(:normal)
      end
    end

    # Execute deployment
    Mix.shell().info("\n🚀 Starting deployment...")

    case Deployment.deploy(
           version: version,
           strategy: strategy,
           skip_migrations: skip_migrations?,
           smoke_tests: smoke_tests?
         ) do
      {:ok, result} ->
        display_deployment_result(result)
        Mix.shell().info("\n✅ Deployment completed successfully!")

      {:error, reason} ->
        Mix.shell().error("\n❌ Deployment failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp display_deployment_plan(version, strategy, skip_migrations?, smoke_tests?) do
    Mix.shell().info("""

    ============================================================
    DEPLOYMENT PLAN
    ============================================================

    Version: #{version}
    Strategy: #{strategy}
    Skip Migrations: #{skip_migrations?}
    Smoke Tests: #{smoke_tests?}

    Deployment Steps:
    1. Pre-deployment validation
    #{unless skip_migrations?, do: "2. Database migrations with backup", else: "2. (Migrations skipped)"}
    3. #{humanize_strategy(strategy)} deployment
    4. Post-deployment health checks
    #{if smoke_tests?, do: "5. Smoke tests execution", else: "5. (Smoke tests skipped)"}

    ============================================================
    """)
  end

  defp confirm_deployment? do
    case Mix.shell().prompt("Proceed with deployment? [y/N]") do
      answer when answer in ["y", "Y", "yes", "Yes", "YES"] -> true
      _ -> false
    end
  end

  defp display_deployment_result(result) do
    Mix.shell().info("""

    ============================================================
    DEPLOYMENT RESULT
    ============================================================

    Status: #{result.status}
    Version: #{result.version}
    Duration: #{result.duration_ms}ms
    Migrations Applied: #{length(result.migrations_applied)}
    Timestamp: #{result.timestamp}

    Health Checks: #{inspect(result.health_checks.status)}
    Smoke Tests: #{inspect_smoke_tests(result.smoke_tests)}

    ============================================================
    """)
  end

  defp humanize_strategy(:blue_green), do: "Blue-green"
  defp humanize_strategy(:rolling), do: "Rolling"
  defp humanize_strategy(:recreate), do: "Recreate"

  defp inspect_smoke_tests(%{skipped: true}), do: "Skipped"

  defp inspect_smoke_tests(tests) do
    passed = Enum.count(tests, fn {_k, v} -> v == :passed end)
    total = map_size(tests)
    "#{passed}/#{total} passed"
  end
end
