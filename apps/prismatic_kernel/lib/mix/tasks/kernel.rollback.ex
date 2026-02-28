defmodule Mix.Tasks.Kernel.Rollback do
  @moduledoc """
  Mix task to rollback kernel operations.

  This task allows you to rollback the last kernel operation or a specific
  operation to a previous state. It provides safety mechanisms and validation
  before performing rollbacks.

  ## Usage

      mix kernel.rollback                    # Rollback last operation
      mix kernel.rollback OPERATION_ID       # Rollback specific operation
      mix kernel.rollback --list             # List available rollback points
      mix kernel.rollback --last             # Rollback last operation
      mix kernel.rollback --dry-run ID       # Simulate rollback

  ## Options

  - `--list` - List all available rollback points
  - `--last` - Rollback the last operation
  - `--dry-run` - Simulate rollback without applying changes
  - `--force` - Force rollback without confirmation
  - `--reason` - Provide reason for rollback

  ## Examples

      # List available rollback points
      mix kernel.rollback --list

      # Rollback last operation
      mix kernel.rollback --last

      # Rollback specific operation
      mix kernel.rollback heal_1696550400000_a1b2c3d4

      # Simulate rollback
      mix kernel.rollback --dry-run heal_1696550400000_a1b2c3d4

  """

  use Mix.Task

  require Logger

  alias PrismaticKernel.Core.SafetyController
  alias PrismaticKernel.Operations.Manager

  @shortdoc "Rollback kernel operations"

  @switches [
    list: :boolean,
    last: :boolean,
    dry_run: :boolean,
    force: :boolean,
    reason: :string,
    help: :boolean
  ]

  @aliases [
    l: :list,
    d: :dry_run,
    f: :force,
    r: :reason,
    h: :help
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, args} = OptionParser.parse!(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      print_help()
      :ok
    end

    # Start the application if not already started
    Mix.Task.run("app.start")

    cond do
      Map.get(opts, :list) ->
        list_rollback_points()

      Map.get(opts, :last) ->
        rollback_last_operation(opts)

      Map.get(opts, :dry_run) and length(args) == 1 ->
        simulate_rollback(List.first(args), opts)

      length(args) == 1 ->
        rollback_operation(List.first(args), opts)

      Enum.empty?(args) and not Map.get(opts, :list) and not Map.get(opts, :last) ->
        rollback_last_operation(opts)

      true ->
        Mix.shell().error("Invalid arguments. Use --help for usage information.")
        exit({:shutdown, 1})
    end
  end

  defp list_rollback_points do
    Mix.shell().info("Available rollback points:")
    Mix.shell().info("")

    rollback_points = SafetyController.list_rollback_points()

    if Enum.empty?(rollback_points) do
      Mix.shell().info("No rollback points available")
    else
      Enum.each(rollback_points, fn point ->
        timestamp = Calendar.strftime(point.created_at, "%Y-%m-%d %H:%M:%S")
        Mix.shell().info("#{point.id}")
        Mix.shell().info("  Operation: #{point.operation_id}")
        Mix.shell().info("  Type: #{point.type}")
        Mix.shell().info("  Created: #{timestamp}")
        Mix.shell().info("  Description: #{point.description}")
        Mix.shell().info("")
      end)
    end
  end

  defp rollback_last_operation(opts) do
    # Get the most recent operation
    operations = Manager.list_operation_history(1)

    case operations do
      [] ->
        Mix.shell().info("No operations available for rollback")

      [last_operation | _] ->
        Mix.shell().info("Rolling back last operation: #{last_operation.operation_id}")
        rollback_operation(last_operation.operation_id, opts)
    end
  end

  defp rollback_operation(operation_id, opts) do
    force = Map.get(opts, :force, false)
    reason = Map.get(opts, :reason) || "Manual rollback via mix task"

    # Find rollback point for the operation
    rollback_points = SafetyController.list_rollback_points()
    rollback_point = Enum.find(rollback_points, &(&1.operation_id == operation_id))

    case rollback_point do
      nil ->
        Mix.shell().error("No rollback point found for operation: #{operation_id}")
        exit({:shutdown, 1})

      point ->
        # Confirm rollback unless forced
        unless force do
          if not confirm_rollback(point) do
            Mix.shell().info("Rollback cancelled")
            :ok
          end
        end

        Mix.shell().info("Rolling back operation #{operation_id} to point #{point.id}...")

        case SafetyController.initiate_rollback(self(), operation_id, point.id) do
          :ok ->
            Mix.shell().info("Rollback completed successfully")

            # Show rollback details
            Mix.shell().info("")
            Mix.shell().info("Rollback details:")
            Mix.shell().info("  Operation: #{operation_id}")
            Mix.shell().info("  Rollback point: #{point.id}")
            Mix.shell().info("  Type: #{point.type}")
            Mix.shell().info("  Reason: #{reason}")

          {:error, reason} ->
            Mix.shell().error("Rollback failed: #{inspect(reason)}")
            exit({:shutdown, 1})
        end
    end
  end

  defp simulate_rollback(operation_id, _opts) do
    # Find rollback point for the operation
    rollback_points = SafetyController.list_rollback_points()
    rollback_point = Enum.find(rollback_points, &(&1.operation_id == operation_id))

    case rollback_point do
      nil ->
        Mix.shell().error("No rollback point found for operation: #{operation_id}")
        exit({:shutdown, 1})

      point ->
        Mix.shell().info("DRY RUN: Simulating rollback for operation #{operation_id}")
        Mix.shell().info("")
        Mix.shell().info("Would rollback to:")
        Mix.shell().info("  Rollback point: #{point.id}")
        Mix.shell().info("  Type: #{point.type}")
        Mix.shell().info("  Created: #{Calendar.strftime(point.created_at, "%Y-%m-%d %H:%M:%S")}")
        Mix.shell().info("  Description: #{point.description}")

        if point.git_commit do
          Mix.shell().info("  Git commit: #{point.git_commit}")
        end

        if not Enum.empty?(point.files_backed_up) do
          Mix.shell().info("  Files to restore: #{length(point.files_backed_up)}")
        end

        Mix.shell().info("")
        Mix.shell().info("DRY RUN completed - no changes made")
    end
  end

  defp confirm_rollback(rollback_point) do
    Mix.shell().info("")
    Mix.shell().info("Rollback details:")
    Mix.shell().info("  Point ID: #{rollback_point.id}")
    Mix.shell().info("  Operation: #{rollback_point.operation_id}")
    Mix.shell().info("  Type: #{rollback_point.type}")
    Mix.shell().info("  Created: #{Calendar.strftime(rollback_point.created_at, "%Y-%m-%d %H:%M:%S")}")
    Mix.shell().info("  Description: #{rollback_point.description}")

    if rollback_point.git_commit do
      Mix.shell().info("  Git commit: #{rollback_point.git_commit}")
    end

    Mix.shell().info("")
    Mix.shell().yes?("Are you sure you want to proceed with this rollback?")
  end

  defp print_help do
    Mix.shell().info("""
    mix kernel.rollback - Rollback kernel operations

    Usage:
        mix kernel.rollback [OPERATION_ID] [options]

    Options:
        --list              List all available rollback points
        --last              Rollback the last operation
        --dry-run           Simulate rollback without applying changes
        --force             Force rollback without confirmation
        --reason REASON     Provide reason for rollback
        --help              Show this help

    Examples:
        mix kernel.rollback                           # Rollback last operation
        mix kernel.rollback heal_1696550400000_a1b2c3d4
        mix kernel.rollback --list                    # List rollback points
        mix kernel.rollback --last --force            # Force rollback last
        mix kernel.rollback --dry-run OPERATION_ID    # Simulate rollback
    """)
  end
end
