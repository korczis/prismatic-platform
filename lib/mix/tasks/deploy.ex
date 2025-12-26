defmodule Mix.Tasks.Deploy do
  @moduledoc """
  Unified deployment control center - Elixir wrapper for deploy.sh.

  ## Usage

      # Show deployment status
      mix deploy
      mix deploy status

      # Deploy to staging
      mix deploy staging

      # Deploy to production (with safety gates)
      mix deploy production

      # Emergency rollback
      mix deploy rollback staging
      mix deploy rollback production

      # Stream logs
      mix deploy logs staging

      # SSH into instance
      mix deploy ssh staging

      # Health check
      mix deploy health staging

  ## Safety Features

  - Clean working directory required
  - Quality gates must pass
  - Production requires explicit confirmation
  - Automatic health checks post-deploy
  - Easy rollback on failure

  ## Options

      --dry-run       Show what would be done without executing
      --skip-quality  Skip quality gates (dangerous!)
      --force, -f     Skip confirmation prompts
      --verbose, -v   Show detailed output

  ## Integration

  This task integrates with:
  - Quality gates (mix quality.gates)
  - Git status verification
  - Fly.io deployment infrastructure
  """

  use Mix.Task

  @shortdoc "Unified deployment control center"

  @script_path "scripts/deploy.sh"

  @impl Mix.Task
  def run([]) do
    run(["status"])
  end

  def run(args) do
    script = Path.join(File.cwd!(), @script_path)

    if File.exists?(script) do
      case System.cmd("bash", [script | args], into: IO.stream(:stdio, :line)) do
        {_, 0} -> :ok
        {_, code} -> Mix.raise("Deployment failed with code #{code}")
      end
    else
      Mix.shell().error("Script not found: #{@script_path}")
      Mix.shell().info("Run from project root directory")
    end
  end
end

defmodule Mix.Tasks.Deploy.Staging do
  @moduledoc "Deploy to staging environment"
  use Mix.Task
  @shortdoc "Deploy to staging"

  @impl Mix.Task
  def run(args), do: Mix.Tasks.Deploy.run(["staging" | args])
end

defmodule Mix.Tasks.Deploy.Production do
  @moduledoc "Deploy to production environment (with safety gates)"
  use Mix.Task
  @shortdoc "Deploy to production"

  @impl Mix.Task
  def run(args), do: Mix.Tasks.Deploy.run(["production" | args])
end

defmodule Mix.Tasks.Deploy.Rollback do
  @moduledoc "Emergency rollback to previous release"
  use Mix.Task
  @shortdoc "Rollback deployment"

  @impl Mix.Task
  def run([]), do: Mix.Tasks.Deploy.run(["rollback", "staging"])
  def run(args), do: Mix.Tasks.Deploy.run(["rollback" | args])
end

defmodule Mix.Tasks.Deploy.Status do
  @moduledoc "Show deployment status for all environments"
  use Mix.Task
  @shortdoc "Show deployment status"

  @impl Mix.Task
  def run(_args), do: Mix.Tasks.Deploy.run(["status"])
end

defmodule Mix.Tasks.Deploy.Logs do
  @moduledoc "Stream logs from environment"
  use Mix.Task
  @shortdoc "Stream deployment logs"

  @impl Mix.Task
  def run([]), do: Mix.Tasks.Deploy.run(["logs", "staging"])
  def run(args), do: Mix.Tasks.Deploy.run(["logs" | args])
end

defmodule Mix.Tasks.Deploy.Health do
  @moduledoc "Check environment health"
  use Mix.Task
  @shortdoc "Check deployment health"

  @impl Mix.Task
  def run([]), do: Mix.Tasks.Deploy.run(["health", "staging"])
  def run(args), do: Mix.Tasks.Deploy.run(["health" | args])
end
