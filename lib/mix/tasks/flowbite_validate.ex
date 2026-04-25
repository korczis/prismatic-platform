defmodule Mix.Tasks.FlowbiteValidate do
  @moduledoc """
  Validates Flowbite LLM design system compliance across the platform.

  ## Usage

      mix flowbite.validate [options]

  ## Options

      --scope PATH    # Limit validation to specific path
      --verbose       # Show detailed output
      --json          # Output results in JSON format

  ## Authority

  - **Doctrine**: NO MERCY, NO DOUBTS + NO WAY BACK
  - **Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
  - **Policy**: `.aiad/policies/flowbite-llm-compliance.policy.md`

  ## Examples

      # Validate entire platform
      mix flowbite.validate

      # Validate specific file
      mix flowbite.validate --scope CLAUDE.md

      # Get JSON output for CI/CD
      mix flowbite.validate --json
  """
  use Mix.Task

  @shortdoc "Validates Flowbite LLM design system compliance"

  def run(args) do
    {opts, _args, _} = OptionParser.parse(args, switches: [
      scope: :string,
      verbose: :boolean,
      json: :boolean
    ])

    Mix.shell().info("#{IO.ANSI.blue()}🔍 Validating Flowbite LLM compliance...#{IO.ANSI.reset()}")

    script_path = Path.join([File.cwd!(), "scripts", "validate-flowbite-components.sh"])

    case File.exists?(script_path) do
      true ->
        case System.cmd("bash", [script_path], stderr_to_stdout: true) do
          {output, 0} ->
            if opts[:json] do
              json_output = %{
                status: "passed",
                message: "Flowbite compliance validation successful",
                timestamp: DateTime.utc_now()
              }
              Mix.shell().info(Jason.encode!(json_output))
            else
              Mix.shell().info(output)
              Mix.shell().info("#{IO.ANSI.green()}✅ Compliance validation completed successfully#{IO.ANSI.reset()}")
            end

          {output, exit_code} ->
            if opts[:json] do
              json_output = %{
                status: "failed",
                message: "Flowbite compliance validation failed",
                exit_code: exit_code,
                details: output,
                timestamp: DateTime.utc_now()
              }
              Mix.shell().info(Jason.encode!(json_output))
            else
              Mix.shell().error(output)
              Mix.shell().error("#{IO.ANSI.red()}❌ Compliance validation failed (exit code: #{exit_code})#{IO.ANSI.reset()}")
            end
            System.halt(1)
        end

      false ->
        Mix.shell().error("#{IO.ANSI.red()}❌ Validation script not found: #{script_path}#{IO.ANSI.reset()}")
        System.halt(1)
    end
  end
end
