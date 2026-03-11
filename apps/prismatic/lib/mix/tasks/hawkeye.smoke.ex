defmodule Mix.Tasks.Hawkeye.Smoke do
  @moduledoc """
  HAWKEYE Smoke Test Mix Task

  This task validates HAWKEYE configuration and runs comprehensive smoke tests.

  ## Usage

      mix hawkeye.smoke

  ## What it does

  1. Validates current database configuration
  2. Ensures database is hawkeye_dev in development mode
  3. Executes the bash smoke test script
  4. Returns appropriate exit code

  ## Requirements

  - HAWKEYE server must be running on http://127.0.0.1:4001
  - Database must be properly configured
  - All required environment variables set

  ## Examples

      # Basic smoke test
      mix hawkeye.smoke

      # With verbose output
      VERBOSE=true mix hawkeye.smoke

      # Check database configuration only
      mix hawkeye.smoke --database-only

  """

  use Mix.Task

  @shortdoc "Run HAWKEYE smoke tests and validate configuration"

  # Configuration
  @expected_port 4001
  @expected_database_dev "hawkeye_dev"

  @impl Mix.Task
  def run(args) do
    # Parse arguments
    {opts, _remaining, _errors} =
      OptionParser.parse(args,
        switches: [
          database_only: :boolean,
          verbose: :boolean,
          help: :boolean
        ],
        aliases: [
          d: :database_only,
          v: :verbose,
          h: :help
        ]
      )

    cond do
      Map.get(opts, :help) ->
        print_help()
        :ok

      Map.get(opts, :database_only) ->
        validate_database_only()

      true ->
        run_full_smoke_test(opts)
    end
  end

  defp print_help do
    IO.puts("""
    HAWKEYE Smoke Test

    Usage: mix hawkeye.smoke [options]

    Options:
      -d, --database-only    Only validate database configuration
      -v, --verbose         Enable verbose output
      -h, --help            Show this help

    Environment Variables:
      VERBOSE               Enable verbose output (true/false)

    Examples:
      mix hawkeye.smoke                    # Run full smoke tests
      mix hawkeye.smoke --database-only    # Only check database
      VERBOSE=true mix hawkeye.smoke       # Verbose output

    The server must be running on http://127.0.0.1:#{@expected_port} for smoke tests.
    """)
  end

  defp validate_database_only do
    Mix.shell().info("🔍 Validating HAWKEYE database configuration...")

    case validate_database_configuration() do
      :ok ->
        Mix.shell().info("✅ Database configuration valid")
        :ok

      {:error, reason} ->
        Mix.shell().error("❌ Database configuration invalid: #{reason}")
        System.halt(1)
    end
  end

  defp run_full_smoke_test(opts) do
    Mix.shell().info("🦅 Running HAWKEYE smoke tests...")

    # Step 1: Validate database configuration
    case validate_database_configuration() do
      :ok ->
        Mix.shell().info("✅ Database configuration validated")

      {:error, reason} ->
        Mix.shell().error("❌ Database validation failed: #{reason}")
        System.halt(1)
    end

    # Step 2: Validate environment
    case validate_environment() do
      :ok ->
        Mix.shell().info("✅ Environment validated")

      {:error, reason} ->
        Mix.shell().error("❌ Environment validation failed: #{reason}")
        System.halt(1)
    end

    # Step 3: Execute smoke test script
    execute_smoke_script(opts)
  end

  defp validate_database_configuration do
    mix_env = System.get_env("MIX_ENV", "dev")

    # Only validate in development (test uses hawkeye_test or hawkeye_dev)
    if mix_env == "dev" do
      repo_config = Application.get_env(:prismatic_web, PrismaticWeb.Repo, [])

      # Get the configured database name (either from config or DATABASE_URL)
      database_name =
        case Map.get(repo_config, :url) do
          nil ->
            # No URL override, use configured database name
            Map.get(repo_config, :database)

          url when is_binary(url) ->
            # Extract database name from URL
            uri = URI.parse(url)
            String.trim_leading(uri.path || "", "/")
        end

      Mix.shell().info("📊 Current database: #{inspect(database_name)}")

      # Validate database name
      if database_name == @expected_database_dev do
        :ok
      else
        {:error, "Expected #{@expected_database_dev}, got #{inspect(database_name)}"}
      end
    else
      # In non-dev environments, assume configuration is correct
      Mix.shell().info("📊 Environment: #{mix_env} (skipping dev-specific validation)")
      :ok
    end
  end

  defp validate_environment do
    issues = []

    # Check PRISMATIC_MODE
    issues =
      case System.get_env("PRISMATIC_MODE") do
        "hawkeye" ->
          Mix.shell().info("📊 PRISMATIC_MODE: hawkeye ✅")
          issues

        mode ->
          ["PRISMATIC_MODE should be 'hawkeye', got: #{inspect(mode)}" | issues]
      end

    # Check PORT (if set)
    issues =
      case System.get_env("PORT") do
        nil ->
          Mix.shell().info("📊 PORT: not set (will use default)")
          issues

        port ->
          if port == "4001" do
            Mix.shell().info("📊 PORT: #{port} ✅")
            issues
          else
            ["PORT should be #{@expected_port} for HAWKEYE, got: #{port}" | issues]
          end
      end

    # Check if PrismaticWeb.Repo is available
    issues =
      try do
        Code.ensure_loaded!(PrismaticWeb.Repo)
        Mix.shell().info("📊 PrismaticWeb.Repo: available ✅")
        issues
      rescue
        _ ->
          ["PrismaticWeb.Repo is not available" | issues]
      end

    if Enum.empty?(issues) do
      :ok
    else
      {:error, Enum.join(issues, "; ")}
    end
  end

  defp execute_smoke_script(opts) do
    verbose = opts[:verbose] || System.get_env("VERBOSE") == "true"

    script_path =
      Path.join([
        File.cwd!(),
        "scripts",
        "hawkeye",
        "smoke.sh"
      ])

    unless File.exists?(script_path) do
      Mix.shell().error("❌ Smoke test script not found: #{script_path}")
      System.halt(1)
    end

    Mix.shell().info("🧪 Executing smoke test script...")
    Mix.shell().info("📍 Script: #{script_path}")

    # Set environment variables for the script
    env = [
      {"VERBOSE", if(verbose, do: "true", else: "false")}
    ]

    # Execute the script
    case System.cmd("bash", [script_path], env: env, into: IO.stream(:stdio, :line)) do
      {_, 0} ->
        Mix.shell().info("")
        Mix.shell().info("🎉 All smoke tests passed!")
        :ok

      {_, exit_code} ->
        Mix.shell().error("")
        Mix.shell().error("💥 Smoke tests failed with exit code: #{exit_code}")
        System.halt(exit_code)
    end
  rescue
    error ->
      Mix.shell().error("💥 Failed to execute smoke tests: #{Exception.message(error)}")
      System.halt(1)
  end

  # Additional helper functions for debugging
  def validate_configuration do
    """
    === HAWKEYE Configuration Validation ===

    Mix Environment: #{System.get_env("MIX_ENV", "dev")}
    PRISMATIC_MODE: #{System.get_env("PRISMATIC_MODE", "not_set")}
    PORT: #{System.get_env("PORT", "not_set")}
    DATABASE_URL: #{if System.get_env("DATABASE_URL"), do: "set", else: "not_set"}

    Expected Values:
    - PRISMATIC_MODE: hawkeye
    - PORT: #{@expected_port}
    - Database: #{@expected_database_dev} (in dev)
    """
  end

  def print_configuration do
    IO.puts(validate_configuration())
  end
end
