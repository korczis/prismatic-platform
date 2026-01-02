defmodule Mix.Tasks.Hawkeye.Supervision do
  @moduledoc """
  Mix task to inspect and verify the Hawkeye supervision tree.

  ## Usage

      # Show supervision tree
      mix hawkeye.supervision

      # Show with detailed stats
      mix hawkeye.supervision --verbose

      # Test crash recovery
      mix hawkeye.supervision --test-crash

      # Monitor continuously
      mix hawkeye.supervision --monitor
  """

  use Mix.Task
  require Logger

  alias PrismaticHawkeye.Enrichment.{IPInfoServer, Monitor}

  @shortdoc "Inspect and verify Hawkeye supervision tree"

  @switches [
    verbose: :boolean,
    test_crash: :boolean,
    monitor: :boolean
  ]

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Hawkeye.Supervision.run(arg_1)
    result

    iex> Mix.Tasks.Hawkeye.Supervision.run(arg_2)
    result

    iex> Mix.Tasks.Hawkeye.Supervision.run(arg_3)
    result
  """
  def run(args) do
    {opts, _} = OptionParser.parse!(args, switches: @switches)

    # Start the application
    Mix.Task.run("app.start")

    cond do
      opts[:test_crash] ->
        test_crash_recovery()

      opts[:monitor] ->
        start_monitoring()

      opts[:verbose] ->
        show_detailed_status()

      true ->
        show_supervision_tree()
    end
  end

  defp show_supervision_tree do
    IO.puts("\n=== Hawkeye Supervision Tree ===\n")

    # Get supervisor info
    case Process.whereis(PrismaticHawkeye.Supervisor) do
      nil ->
        IO.puts("❌ Supervisor not running")

      pid ->
        IO.puts("✅ Supervisor PID: #{inspect(pid)}")

        # Get children
        children = Supervisor.which_children(PrismaticHawkeye.Supervisor)

        IO.puts("\nChildren (#{length(children)}):")
        Enum.each(children, fn {id, child_pid, type, modules} ->
          status = if is_pid(child_pid) and Process.alive?(child_pid) do
            "✅ Running"
          else
            "❌ Not running"
          end

          IO.puts("  • #{inspect(id)}")
          IO.puts("    PID: #{inspect(child_pid)}")
          IO.puts("    Type: #{type}")
          IO.puts("    Modules: #{inspect(modules)}")
          IO.puts("    Status: #{status}")
          IO.puts("")
        end)
    end

    # Check Registry
    IO.puts("\n=== Registry Status ===\n")
    check_registry()

    # Check IPInfo Server
    IO.puts("\n=== IPInfo Server Status ===\n")
    check_ipinfo_server()
  end

  defp show_detailed_status do
    show_supervision_tree()

    IO.puts("\n=== Detailed Service Status ===\n")
    Monitor.print_status()

    # Test functionality
    IO.puts("\n=== Functionality Test ===\n")
    test_functionality()
  end

  defp test_crash_recovery do
    IO.puts("\n=== Testing Crash Recovery ===\n")

    # Get initial PID
    case Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server) do
      [{original_pid, _}] ->
        IO.puts("Original PID: #{inspect(original_pid)}")
        IO.puts("Killing process...")

        # Kill the process
        Process.exit(original_pid, :kill)

        # Wait for restart
        IO.puts("Waiting for restart...")
        Process.sleep(500)

        # Check new PID
        case Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server) do
          [{new_pid, _}] ->
            if new_pid != original_pid do
              IO.puts("✅ Process restarted with new PID: #{inspect(new_pid)}")

              # Verify it's working
              case IPInfoServer.health_check() do
                :ok ->
                  IO.puts("✅ Health check passed")
                error ->
                  IO.puts("❌ Health check failed: #{inspect(error)}")
              end
            else
              IO.puts("❌ Process has same PID (unexpected)")
            end

          [] ->
            IO.puts("❌ Process did not restart")
        end

      [] ->
        IO.puts("❌ IPInfo server not registered")
    end
  end

  defp start_monitoring do
    IO.puts("\n=== Starting Continuous Monitoring ===")
    IO.puts("Press Ctrl+C to stop\n")

    Monitor.monitor(interval: 2000)

    # Keep the task running - intentional blocking for CLI monitoring
    # credo:disable-for-next-line Prismatic.Credo.Check.ProcessSleepInLib
    Process.sleep(:infinity)
  end

  defp check_registry do
    case Process.whereis(PrismaticHawkeye.Registry) do
      nil ->
        IO.puts("❌ Registry not running")

      pid ->
        IO.puts("✅ Registry PID: #{inspect(pid)}")

        # Count registrations
        registrations = Registry.select(PrismaticHawkeye.Registry, [{{:"$1", :"$2", :"$3"}, [], [:"$1"]}])
        IO.puts("   Registered processes: #{length(registrations)}")

        case registrations do
          [_ | _] ->
            IO.puts("\n   Registrations:")
            Enum.each(registrations, fn name ->
              IO.puts("     • #{inspect(name)}")
            end)

          [] ->
            :ok
        end
    end
  end

  defp check_ipinfo_server do
    case Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server) do
      [{pid, _}] ->
        IO.puts("✅ Registered with PID: #{inspect(pid)}")
        IO.puts("   Alive: #{Process.alive?(pid)}")

        case IPInfoServer.health_check() do
          :ok ->
            IO.puts("   Health: ✅ Healthy")
          error ->
            IO.puts("   Health: ❌ #{inspect(error)}")
        end

        stats = IPInfoServer.get_stats()
        IO.puts("\n   Statistics:")
        IO.puts("     Uptime: #{stats.uptime_seconds} seconds")
        IO.puts("     Requests: #{stats.request_count}")
        IO.puts("     Errors: #{stats.error_count}")
        IO.puts("     Success Rate: #{stats.success_rate}%")

      [] ->
        IO.puts("❌ Not registered")
    end
  end

  defp test_functionality do
    IO.puts("Testing get_company...")
    case IPInfoServer.get_company("google.com") do
      {:ok, company} ->
        IO.puts("  ✅ Success: #{company.name}")
      error ->
        IO.puts("  ❌ Failed: #{inspect(error)}")
    end

    IO.puts("\nTesting get_ip_info...")
    case IPInfoServer.get_ip_info("8.8.8.8") do
      {:ok, ip_data} ->
        IO.puts("  ✅ Success: #{ip_data.city}, #{ip_data.country}")
      error ->
        IO.puts("  ❌ Failed: #{inspect(error)}")
    end
  end
end