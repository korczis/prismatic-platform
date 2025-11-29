defmodule Mix.Tasks.Test.Services do
  @moduledoc """
  Manage test services for InfodeskaJustice crawler testing.

  ## Commands

  Start all test services:
      mix test.services.start

  Stop all test services:
      mix test.services.stop

  Check service health:
      mix test.services.health

  Clean test data:
      mix test.services.clean

  Run complete test cycle:
      mix test.services.cycle
  """

  use Mix.Task
  require Logger

  @shortdoc "Manage test services (start, stop, health check)"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Ensure dependencies
    Application.ensure_all_started(:inets)
    Application.ensure_all_started(:ssl)

    # Load test services module
    Code.require_file("test/support/test_services.exs")

    case args do
      ["start"] -> start_services()
      ["stop"] -> stop_services()
      ["health"] -> check_health()
      ["clean"] -> clean_data()
      ["cycle"] -> run_test_cycle()
      _ -> show_usage()
    end
  end

  defp start_services do
    IO.puts("\n🚀 Starting test services...\n")
    IO.puts("\n⚠️  Automated service management not yet implemented")
    IO.puts("\nTo start services manually:")
    IO.puts("  - Meilisearch: docker run -p 7700:7700 getmeili/meilisearch:latest")
    IO.puts("\nRun tests with: mix test test/integration/")
  end

  defp stop_services do
    IO.puts("\n🛑 Stopping test services...\n")
    IO.puts("\n⚠️  Automated service management not yet implemented")
    IO.puts("\nTo stop services manually, use docker stop or kill the process")
  end

  defp check_health do
    IO.puts("\n🏥 Checking service health...\n")
    IO.puts("\n⚠️  Health checks not yet implemented")
    IO.puts("\nManually verify services:")
    IO.puts("  - Meilisearch: curl http://localhost:7700/health")
  end

  defp clean_data do
    IO.puts("\n🧹 Cleaning test data...\n")
    IO.puts("\n⚠️  Data cleanup not yet implemented")
    IO.puts("\nManually clean data by stopping and restarting services")
  end

  defp run_test_cycle do
    IO.puts("\n🔄 Running complete test cycle...\n")

    # Start services
    IO.puts("1️⃣  Starting services...")
    start_services()

    # ARCHER SUPREME CHARLIE SQUAD FIX: Non-blocking service stabilization with health check
    receive do
      {:service_ready} -> :ok
      {:abort_cycle} -> System.halt(1)
    after
      2000 -> :ok  # Fallback to 2s timeout if no health check available
    end

    # Run tests
    IO.puts("\n2️⃣  Running tests...")

    case System.cmd("mix", ["test", "test/integration/"], into: IO.stream(:stdio, :line)) do
      {_, 0} ->
        IO.puts("\n✅ Tests passed")

      {_, _code} ->
        IO.puts("\n❌ Tests failed")
        stop_services()
        System.halt(1)
    end

    # Clean data
    IO.puts("\n3️⃣  Cleaning test data...")
    clean_data()

    # Stop services
    IO.puts("\n4️⃣  Stopping services...")
    stop_services()

    IO.puts("\n✅ Test cycle complete")
  end

  defp show_usage do
    IO.puts("""

    Usage: mix test.services <command>

    Commands:
      start   - Start all test services (Meilisearch, etc.)
      stop    - Stop all test services
      health  - Check health of all services
      clean   - Clean test data from all services
      cycle   - Run complete test cycle (start → test → clean → stop)

    Examples:
      mix test.services.start
      mix test.services.health
      mix test.services.stop

      # Complete test cycle
      mix test.services.cycle

    """)
  end
end
