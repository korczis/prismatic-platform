# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Mix.Tasks.Kernel.Heal do
  @moduledoc """
  Mix task to run the automated healing process.

  This task triggers the Prismatic Self-Healing Kernel to detect and fix issues
  automatically. It can run in different modes and provides options for
  customizing the healing process.

  ## Usage

      mix kernel.heal                    # Run healing in current mode
      mix kernel.heal --mode auto        # Run in AUTO mode
      mix kernel.heal --mode assist      # Run in ASSIST mode (requires approval)
      mix kernel.heal --mode drive       # Run in DRIVE mode (interactive)
      mix kernel.heal --dry-run          # Simulate healing without applying changes
      mix kernel.heal --force            # Force healing even if system is healthy

  ## Options

  - `--mode` - Set the operational mode (auto, assist, drive)
  - `--dry-run` - Simulate the healing process without applying changes
  - `--force` - Force healing even if no issues are detected
  - `--timeout` - Set timeout in milliseconds (default: 300000)
  - `--verbose` - Enable verbose output

  ## Examples

      # Run healing with approval required
      mix kernel.heal --mode assist

      # Simulate healing to see what would be done
      mix kernel.heal --dry-run

      # Force healing in auto mode
      mix kernel.heal --mode auto --force

  """

  use Mix.Task

  require Logger

  alias PrismaticKernel.Core.Kernel
  alias PrismaticKernel.Health.Monitor

  @shortdoc "Run automated healing process"

  @switches [
    mode: :string,
    dry_run: :boolean,
    force: :boolean,
    timeout: :integer,
    verbose: :boolean,
    help: :boolean
  ]

  @aliases [
    m: :mode,
    d: :dry_run,
    f: :force,
    t: :timeout,
    v: :verbose,
    h: :help
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _args} = OptionParser.parse!(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      print_help()
      :ok
    end

    # Start the application if not already started
    Mix.Task.run("app.start")

    mode = parse_mode(Map.get(opts, :mode))
    dry_run = Map.get(opts, :dry_run, false)
    force = Map.get(opts, :force, false)
    timeout = Map.get(opts, :timeout) || 300_000
    verbose = Map.get(opts, :verbose, false)

    if verbose do
      Logger.configure(level: :debug)
    end

    Mix.shell().info("Starting Prismatic Self-Healing Kernel...")
    Mix.shell().info("Mode: #{mode}")
    Mix.shell().info("Dry run: #{dry_run}")
    Mix.shell().info("Force: #{force}")

    # Set mode if specified
    if Map.get(opts, :mode) do
      case PrismaticKernel.Core.ModeManager.set_mode(mode, reason: "Mix task mode change") do
        :ok ->
          Mix.shell().info("Mode set to #{mode}")
        {:error, reason} ->
          Mix.shell().error("Failed to set mode: #{inspect(reason)}")
          exit({:shutdown, 1})
      end
    end

    # Run health check first unless forced
    unless force do
      Mix.shell().info("Running health check...")

      case Monitor.run_health_check() do
        {:ok, health_result} ->
          if health_result.status in [:healthy, :warning] do
            Mix.shell().info("System is healthy (#{health_result.status}). Use --force to heal anyway.")
            :ok
          else
            Mix.shell().info("Health issues detected: #{health_result.status}")
          end

        {:error, reason} ->
          Mix.shell().error("Health check failed: #{inspect(reason)}")
          exit({:shutdown, 1})
      end
    end

    # Start healing process
    if dry_run do
      Mix.shell().info("DRY RUN: Simulating healing process...")
      simulate_healing(timeout, verbose)
    else
      Mix.shell().info("Starting healing process...")
      run_healing(timeout, verbose)
    end
  end

  defp parse_mode(nil), do: PrismaticKernel.mode()
  defp parse_mode("auto"), do: :auto
  defp parse_mode("assist"), do: :assist
  defp parse_mode("drive"), do: :drive
  defp parse_mode(invalid) do
    Mix.shell().error("Invalid mode: #{invalid}. Must be one of: auto, assist, drive")
    exit({:shutdown, 1})
  end

  defp simulate_healing(_timeout, verbose) do # REAL:DEMO_OK - demo/simulation data generator
    Mix.shell().info("Simulating healing process...")

    # Get current health status
    case Monitor.get_status() do
      {:ok, health_result} ->
        if verbose do
          Mix.shell().info("Health status: #{health_result.status}")
          Mix.shell().info("Health score: #{health_result.score}")
          Mix.shell().info("Issues found: #{length(health_result.checks)}")
        end

        Mix.shell().info("Would start healing operation for #{length(health_result.checks)} issues")
        Mix.shell().info("Estimated duration: #{estimate_healing_duration(health_result.checks)}ms")
        Mix.shell().info("DRY RUN completed successfully")

      {:error, reason} ->
        Mix.shell().error("Failed to get health status: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp run_healing(timeout, verbose) do
    # Start healing operation
    case Kernel.heal() do
      {:ok, operation_id} ->
        Mix.shell().info("Healing operation started: #{operation_id}")

        # Monitor progress
        monitor_healing_progress(operation_id, timeout, verbose)

      {:error, reason} ->
        Mix.shell().error("Failed to start healing: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp monitor_healing_progress(operation_id, timeout, verbose) do
    start_time = System.monotonic_time(:millisecond)

    # Subscribe to kernel state updates
    Phoenix.PubSub.subscribe(PrismaticKernel.PubSub, "kernel:state")

    monitor_loop(operation_id, start_time, timeout, verbose)
  end

  defp monitor_loop(operation_id, start_time, timeout, verbose) do
    elapsed = System.monotonic_time(:millisecond) - start_time

    if elapsed > timeout do
      Mix.shell().error("Healing operation timed out after #{timeout}ms")
      exit({:shutdown, 1})
    end

    receive do
      {:state_change, new_state, context} ->
        if context && context.operation_id == operation_id do
          if verbose do
            Mix.shell().info("State: #{new_state}")
          end

          case new_state do
            :idle ->
              # Operation completed
              {state, _context} = Kernel.get_state()
              if state == :idle do
                Mix.shell().info("Healing completed successfully!")
              else
                Mix.shell().info("Healing operation finished")
              end

            :waiting_approval ->
              Mix.shell().info("Healing requires approval. Use the web interface to approve or reject.")

            :waiting_input ->
              Mix.shell().info("Healing requires user input. Use the web interface to provide input.")

            _ ->
              if verbose do
                Mix.shell().info("Healing in progress: #{new_state}")
              end
              monitor_loop(operation_id, start_time, timeout, verbose)
          end
        else
          monitor_loop(operation_id, start_time, timeout, verbose)
        end

    after
      1000 ->
        if verbose do
          Mix.shell().info("Waiting for healing progress... (#{div(elapsed, 1000)}s elapsed)")
        end
        monitor_loop(operation_id, start_time, timeout, verbose)
    end
  end

  defp estimate_healing_duration(diagnostic_results) do
    # Rough estimation based on number and type of issues
    base_duration = 60_000  # 1 minute base
    issue_duration = length(diagnostic_results) * 30_000  # 30 seconds per issue

    base_duration + issue_duration
  end

  defp print_help do
    Mix.shell().info("""
    mix kernel.heal - Run automated healing process

    Usage:
        mix kernel.heal [options]

    Options:
        --mode MODE         Set operational mode (auto, assist, drive)
        --dry-run           Simulate healing without applying changes
        --force             Force healing even if system is healthy
        --timeout TIMEOUT   Set timeout in milliseconds (default: 300000)
        --verbose           Enable verbose output
        --help              Show this help

    Examples:
        mix kernel.heal --mode assist
        mix kernel.heal --dry-run
        mix kernel.heal --mode auto --force
    """)
  end
end
