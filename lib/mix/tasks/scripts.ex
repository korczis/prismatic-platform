defmodule Mix.Tasks.Scripts do
  @moduledoc """
  Unified script discovery and management - Elixir wrapper for shell scripts.

  ## Usage

      # List all scripts by category
      mix scripts

      # Search for scripts by name or content
      mix scripts search deploy

      # Show script documentation
      mix scripts info quality

      # Run a script with arguments
      mix scripts run quality quick

      # Show script statistics
      mix scripts stats

  ## Integration

  This task integrates with the shell-based scripts.sh tool, providing:
  - Native Elixir interface for script management
  - Consistent error handling and output formatting
  - Integration with Mix environment

  ## Categories

  Scripts are organized into categories:
  - quality: Quality & Testing
  - deploy: Deployment & Release
  - dev: Development Tools
  - ci: CI/CD Integration
  - security: Security
  - verify: Verification
  - analysis: Code Analysis
  - setup: Setup & Configuration
  - git: Git Operations
  - utils: Utilities
  """

  use Mix.Task

  @shortdoc "Discover and manage platform scripts"

  @script_path "scripts/scripts.sh"

  @impl Mix.Task
  def run([]) do
    run(["list"])
  end

  def run(["list" | rest]) do
    execute_script(["list" | rest])
  end

  def run(["search", term | rest]) do
    execute_script(["search", term | rest])
  end

  def run(["info", name | rest]) do
    execute_script(["info", name | rest])
  end

  def run(["run", name | rest]) do
    execute_script(["run", name | rest])
  end

  def run(["stats" | rest]) do
    execute_script(["stats" | rest])
  end

  def run(["help" | _]) do
    Mix.shell().info("""

    ╔═══════════════════════════════════════════════════════════════╗
    ║  📋 mix scripts - Script Discovery & Management               ║
    ╚═══════════════════════════════════════════════════════════════╝

    COMMANDS:
      mix scripts              List all scripts by category
      mix scripts list         Same as above (--all to include archived)
      mix scripts search TERM  Search scripts by name or content
      mix scripts info NAME    Show script documentation
      mix scripts run NAME     Execute a script by name
      mix scripts stats        Show script statistics
      mix scripts help         Show this help

    EXAMPLES:
      mix scripts search deploy      # Find deployment scripts
      mix scripts info quality       # View quality.sh documentation
      mix scripts run quality quick  # Run quality.sh quick mode
      mix scripts stats              # View script statistics

    """)
  end

  def run([unknown | _]) do
    Mix.shell().error("Unknown command: #{unknown}")
    Mix.shell().info("Run 'mix scripts help' for usage")
  end

  defp execute_script(args) do
    script = Path.join(File.cwd!(), @script_path)

    if File.exists?(script) do
      case System.cmd("bash", [script | args], into: IO.stream(:stdio, :line)) do
        {_, 0} -> :ok
        {_, code} -> Mix.raise("Script exited with code #{code}")
      end
    else
      Mix.shell().error("Script not found: #{@script_path}")
      Mix.shell().info("Run from project root directory")
    end
  end
end
