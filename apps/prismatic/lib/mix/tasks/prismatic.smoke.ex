defmodule Mix.Tasks.Prismatic.Smoke do
  @moduledoc """
  Runs comprehensive smoke tests for Prismatic Platform deployment validation.

  This task performs end-to-end smoke testing to validate that all critical
  platform components are operational and properly configured.

  ## Workflow

  1. Database setup (ecto.create → ecto.migrate)
  2. Data seeding (unless --no-seed flag provided)
  3. Component health checks with configurable timeout
  4. Results reporting with exit codes

  ## Usage

      mix prismatic.smoke [--no-seed] [--timeout 300]

  ## Options

  - `--no-seed` - Skip database seeding
  - `--timeout` - Timeout in milliseconds for health checks (default: 5000)

  ## Exit Codes

  - 0: All checks passed (ok or degraded status acceptable)
  - 1: Invalid arguments or setup failure
  - 2: Critical system failure (down status)

  ## Examples

      # Full smoke test with seeding
      mix prismatic.smoke

      # Quick smoke test without seeding
      mix prismatic.smoke --no-seed

      # Smoke test with custom timeout
      mix prismatic.smoke --timeout 10000
  """

  use Mix.Task

  @shortdoc "Runs deployment smoke tests"

  @requirements ["app.config"]

  @doc false
  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _remaining} =
      OptionParser.parse!(args,
        strict: [no_seed: :boolean, timeout: :integer],
        aliases: [n: :no_seed, t: :timeout]
      )

    no_seed = Keyword.get(opts, :no_seed, false)
    timeout = Keyword.get(opts, :timeout, 5000)

    Mix.shell().info("🏹 ARCHER SUPREME - Smoke Test Execution")
    Mix.shell().info("Configuration: seed=#{!no_seed}, timeout=#{timeout}ms")
    Mix.shell().info("")

    # Step 1: Database setup
    Mix.shell().info("Step 1/4: Database Setup")

    with :ok <- create_database(),
         :ok <- run_migrations() do
      Mix.shell().info("✓ Database setup completed")
    else
      {:error, reason} ->
        Mix.shell().error("✗ Database setup failed: #{reason}")
        System.halt(1)
    end

    Mix.shell().info("")

    # Step 2: Seed data (conditional)
    unless no_seed do
      Mix.shell().info("Step 2/4: Data Seeding")

      case seed_database() do
        :ok ->
          Mix.shell().info("✓ Data seeding completed")

        {:error, reason} ->
          Mix.shell().error("✗ Data seeding failed: #{reason}")
          System.halt(1)
      end

      Mix.shell().info("")
    else
      Mix.shell().info("Step 2/4: Data Seeding (SKIPPED)")
      Mix.shell().info("")
    end

    # Step 3: Ensure application started
    Mix.shell().info("Step 3/4: Application Startup")

    case ensure_app_started() do
      :ok ->
        Mix.shell().info("✓ Application started successfully")

      {:error, reason} ->
        Mix.shell().error("✗ Application startup failed: #{reason}")
        System.halt(1)
    end

    Mix.shell().info("")

    # Step 4: Health checks
    Mix.shell().info("Step 4/4: Component Health Checks")
    health_result = perform_health_checks(timeout)
    print_health_results(health_result)

    # Determine exit code based on status
    exit_code = determine_exit_code(health_result.status)

    Mix.shell().info("")
    Mix.shell().info("=" <> String.duplicate("=", 79))

    case exit_code do
      0 ->
        Mix.shell().info("✓ SMOKE TEST PASSED - System operational")
        Mix.shell().info("Status: #{health_result.status}")

      2 ->
        Mix.shell().error("✗ SMOKE TEST FAILED - Critical system failure")
        Mix.shell().error("Status: #{health_result.status}")
    end

    Mix.shell().info("=" <> String.duplicate("=", 79))

    System.halt(exit_code)
  end

  defp create_database do
    case Mix.Task.run("ecto.create", ["--quiet"]) do
      :ok -> :ok
      {:error, reason} -> {:error, "ecto.create failed: #{inspect(reason)}"}
      _ -> :ok
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp run_migrations do
    case Mix.Task.run("ecto.migrate", ["--quiet"]) do
      :ok -> :ok
      {:error, reason} -> {:error, "ecto.migrate failed: #{inspect(reason)}"}
      _ -> :ok
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp seed_database do
    case Mix.Task.run("run", ["priv/repo/seeds.exs"]) do
      :ok -> :ok
      {:error, reason} -> {:error, "seeding failed: #{inspect(reason)}"}
      _ -> :ok
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp ensure_app_started do
    # Ensure repo is started
    case Application.ensure_all_started(:prismatic) do
      {:ok, _apps} -> :ok
      {:error, reason} -> {:error, "Failed to start :prismatic - #{inspect(reason)}"}
    end
  end

  defp perform_health_checks(timeout) do
    # Use centralized health check module
    Prismatic.Health.check(timeout: timeout)
  end

  defp print_health_results(health_result) do
    # Print header
    Mix.shell().info("")

    Mix.shell().info(
      String.pad_trailing("COMPONENT", 20) <>
        String.pad_trailing("STATUS", 15) <> String.pad_trailing("LAT(ms)", 12) <> "NOTE"
    )

    Mix.shell().info(String.duplicate("-", 80))

    # Print each component
    for component <- health_result.components do
      status_display = format_status_display(component.status)
      latency_display = if component.latency_ms, do: to_string(component.latency_ms), else: "-"
      note_display = component.error || "-"

      line =
        String.pad_trailing(component.name, 20) <>
          String.pad_trailing(status_display, 15) <>
          String.pad_trailing(latency_display, 12) <>
          note_display

      Mix.shell().info(line)
    end

    Mix.shell().info(String.duplicate("-", 80))
  end

  defp format_status_display(status) do
    case status do
      "ok" -> "OK"
      "degraded" -> "DEGRADED"
      "down" -> "DOWN"
      "unknown" -> "UNKNOWN"
      other -> String.upcase(other)
    end
  end

  defp determine_exit_code(status) do
    case status do
      "ok" -> 0
      "degraded" -> 0
      "down" -> 2
      _ -> 2
    end
  end
end
