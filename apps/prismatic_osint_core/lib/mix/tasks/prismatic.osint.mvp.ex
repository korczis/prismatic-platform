defmodule Mix.Tasks.Prismatic.Osint.Mvp do
  @moduledoc """
  Run the OSINT MVP investigation engine.

  ## Usage

      mix prismatic.osint.mvp --tenant t1 --case c42 --target domain#example.com

  ## Options

  - `--tenant` - Tenant identifier (required)
  - `--case` - Case identifier (required)
  - `--target` - Target in format "type#value" (required)
    - Types: domain, email, ip, username
  - `--verbose` - Print detailed output
  - `--help` - Show this help

  ## Examples

      # Investigate a domain
      mix prismatic.osint.mvp --tenant acme --case inv-001 --target domain#example.com

      # Investigate an email
      mix prismatic.osint.mvp -t corp -c case42 --target email#john@example.com --verbose

      # Investigate a username
      mix prismatic.osint.mvp -t t1 -c c1 --target username#johndoe

  ## Output

  The runner outputs:
  - Tool availability status
  - Hypotheses created
  - Evidence collected
  - Conflicts detected
  - Trinity Gate decisions
  - Final epistemic states

  Remember: This outputs EPISTEMIC UNCERTAINTY, not truth.
  """

  use Mix.Task

  @shortdoc "Run OSINT MVP hypothesis-driven investigation"

  @switches [
    tenant: :string,
    case: :string,
    target: :string,
    verbose: :boolean,
    help: :boolean
  ]

  @aliases [
    t: :tenant,
    c: :case,
    v: :verbose,
    h: :help
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
    else
      validate_and_run(opts)
    end
  end

  defp validate_and_run(opts) do
    tenant = Map.get(opts, :tenant)
    case_id = Map.get(opts, :case)
    target = Map.get(opts, :target)

    cond do
      is_nil(tenant) ->
        Mix.shell().error("Error: --tenant is required")

        Mix.shell().info(
          "Usage: mix prismatic.osint.mvp --tenant t1 --case c42 --target domain#example.com"
        )

      is_nil(case_id) ->
        Mix.shell().error("Error: --case is required")

        Mix.shell().info(
          "Usage: mix prismatic.osint.mvp --tenant t1 --case c42 --target domain#example.com"
        )

      is_nil(target) ->
        Mix.shell().error("Error: --target is required")

        Mix.shell().info(
          "Usage: mix prismatic.osint.mvp --tenant t1 --case c42 --target domain#example.com"
        )

      not valid_target?(target) ->
        Mix.shell().error(
          "Error: --target must be in format 'type#value' (e.g., domain#example.com)"
        )

      true ->
        # Start any required applications
        {:ok, _} = Application.ensure_all_started(:logger)

        # Run the investigation
        result =
          PrismaticOsintCore.Runner.run(
            tenant_id: tenant,
            case_id: case_id,
            target: target,
            verbose: Map.get(opts, :verbose, false)
          )

        # Return exit code based on result
        case result.hypotheses do
          [_ | _] ->
            :ok

          [] ->
            Mix.shell().error("No hypotheses could be generated for target: #{target}")
        end
    end
  end

  defp valid_target?(target) do
    case String.split(target, "#", parts: 2) do
      [type, value] when byte_size(type) > 0 and byte_size(value) > 0 -> true
      _ -> false
    end
  end
end
