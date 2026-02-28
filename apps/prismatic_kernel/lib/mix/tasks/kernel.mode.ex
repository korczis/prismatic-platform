defmodule Mix.Tasks.Kernel.Mode do
  @moduledoc """
  Mix task to manage kernel operational modes.

  This task allows you to view and change the operational mode of the
  Prismatic Self-Healing Kernel. It provides information about available
  modes and their configurations.

  ## Usage

      mix kernel.mode                    # Show current mode
      mix kernel.mode auto               # Set to AUTO mode
      mix kernel.mode assist             # Set to ASSIST mode
      mix kernel.mode drive              # Set to DRIVE mode
      mix kernel.mode --list             # List all available modes
      mix kernel.mode --history          # Show mode change history

  ## Modes

  - **AUTO**: Automatically detect and fix issues without human intervention
  - **ASSIST**: Generate fixes but require human approval before application
  - **DRIVE**: User-guided fix selection and application

  ## Options

  - `--list` - List all available modes with descriptions
  - `--history` - Show mode change history
  - `--force` - Force mode change without validation
  - `--reason` - Provide reason for mode change

  ## Examples

      # Show current mode
      mix kernel.mode

      # Change to AUTO mode with reason
      mix kernel.mode auto --reason "Switching to automated mode for maintenance"

      # List all modes
      mix kernel.mode --list

  """

  use Mix.Task

  require Logger

  alias PrismaticKernel.Core.ModeManager

  @shortdoc "Manage kernel operational modes"

  @switches [
    list: :boolean,
    history: :boolean,
    force: :boolean,
    reason: :string,
    help: :boolean
  ]

  @aliases [
    l: :list,
    h: :history,
    f: :force,
    r: :reason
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
        list_modes()

      Map.get(opts, :history) ->
        show_mode_history()

      match?([_], args) ->
        new_mode = parse_mode(List.first(args))
        change_mode(new_mode, opts)

      Enum.empty?(args) ->
        show_current_mode()

      true ->
        Mix.shell().error("Invalid arguments. Use --help for usage information.")
        exit({:shutdown, 1})
    end
  end

  defp show_current_mode do
    current_mode = ModeManager.get_current_mode()

    Mix.shell().info("Current kernel mode: #{format_mode(current_mode)}")

    case ModeManager.get_mode_config(current_mode) do
      {:ok, config} ->
        Mix.shell().info("")
        Mix.shell().info("Mode configuration:")
        Mix.shell().info("  Automation level: #{config.automation_level}")
        Mix.shell().info("  Requires approval: #{config.requires_approval}")
        Mix.shell().info("  Allows rollback: #{config.allows_rollback}")
        Mix.shell().info("  Max concurrent operations: #{config.max_concurrent_operations}")
        Mix.shell().info("  Timeout: #{config.timeout_ms}ms")

      {:error, _reason} ->
        Mix.shell().error("Failed to get mode configuration")
    end
  end

  defp list_modes do
    Mix.shell().info("Available kernel modes:")
    Mix.shell().info("")

    modes = ModeManager.get_valid_modes()
    current_mode = ModeManager.get_current_mode()

    Enum.each(modes, fn mode ->
      marker = if mode == current_mode, do: "* ", else: "  "

      case ModeManager.get_mode_config(mode) do
        {:ok, config} ->
          Mix.shell().info("#{marker}#{format_mode(mode)}")
          Mix.shell().info("    #{get_mode_description(mode)}")
          Mix.shell().info("    Automation: #{config.automation_level}, Approval: #{config.requires_approval}")

        {:error, _reason} ->
          Mix.shell().info("#{marker}#{format_mode(mode)} (configuration unavailable)")
      end

      Mix.shell().info("")
    end)
  end

  defp show_mode_history do
    history = ModeManager.get_mode_history(10)

    if Enum.empty?(history) do
      Mix.shell().info("No mode change history available")
    else
      Mix.shell().info("Recent mode changes:")
      Mix.shell().info("")

      Enum.each(history, fn transition ->
        from_mode = if transition.from, do: format_mode(transition.from), else: "initial"
        to_mode = format_mode(transition.to)
        timestamp = Calendar.strftime(transition.timestamp, "%Y-%m-%d %H:%M:%S")

        Mix.shell().info("#{timestamp}: #{from_mode} → #{to_mode}")
        Mix.shell().info("  Reason: #{transition.reason}")
        Mix.shell().info("  Approved by: #{transition.approved_by}")
        Mix.shell().info("")
      end)
    end
  end

  defp change_mode(new_mode, opts) do
    current_mode = ModeManager.get_current_mode()

    if current_mode == new_mode do
      Mix.shell().info("Already in #{format_mode(new_mode)} mode")
      :ok
    end

    reason = Map.get(opts, :reason) || "Mode change via mix task"
    force = Map.get(opts, :force, false)

    # Validate transition unless forced
    unless force do
      case ModeManager.validate_transition(current_mode, new_mode) do
        :ok ->
          :ok
        {:error, reason} ->
          Mix.shell().error("Invalid mode transition: #{inspect(reason)}")
          Mix.shell().info("Use --force to override validation")
          exit({:shutdown, 1})
      end
    end

    # Perform mode change
    mode_opts = [reason: reason, approved_by: "mix_task"]

    case ModeManager.set_mode(new_mode, mode_opts) do
      :ok ->
        Mix.shell().info("Mode changed from #{format_mode(current_mode)} to #{format_mode(new_mode)}")
        Mix.shell().info("Reason: #{reason}")

        # Show new mode configuration
        case ModeManager.get_mode_config(new_mode) do
          {:ok, config} ->
            Mix.shell().info("")
            Mix.shell().info("New mode configuration:")
            Mix.shell().info("  Automation level: #{config.automation_level}")
            Mix.shell().info("  Requires approval: #{config.requires_approval}")

          {:error, _reason} ->
            :ok
        end

      {:error, reason} ->
        Mix.shell().error("Failed to change mode: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp parse_mode("auto"), do: :auto
  defp parse_mode("assist"), do: :assist
  defp parse_mode("drive"), do: :drive
  defp parse_mode(invalid) do
    Mix.shell().error("Invalid mode: #{invalid}. Must be one of: auto, assist, drive")
    exit({:shutdown, 1})
  end

  defp format_mode(:auto), do: "AUTO"
  defp format_mode(:assist), do: "ASSIST"
  defp format_mode(:drive), do: "DRIVE"
  defp format_mode(mode), do: String.upcase(to_string(mode))

  defp get_mode_description(:auto) do
    "Automatically detect and fix issues without human intervention"
  end

  defp get_mode_description(:assist) do
    "Generate fixes but require human approval before application"
  end

  defp get_mode_description(:drive) do
    "User-guided fix selection and application"
  end

  defp print_help do
    Mix.shell().info("""
    mix kernel.mode - Manage kernel operational modes

    Usage:
        mix kernel.mode [MODE] [options]

    Modes:
        auto      Automatically detect and fix issues
        assist    Generate fixes but require approval
        drive     User-guided fix selection

    Options:
        --list              List all available modes
        --history           Show mode change history
        --force             Force mode change without validation
        --reason REASON     Provide reason for mode change
        --help              Show this help

    Examples:
        mix kernel.mode                           # Show current mode
        mix kernel.mode auto                      # Set to AUTO mode
        mix kernel.mode assist --reason "Maintenance"
        mix kernel.mode --list                    # List all modes
        mix kernel.mode --history                 # Show history
    """)
  end
end
