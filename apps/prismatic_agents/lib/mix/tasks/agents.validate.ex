defmodule Mix.Tasks.Agents.Validate do
  @moduledoc """
  Validates agent specifications against the frontmatter schema.

  ## Usage

      # Validate all agents
      mix agents.validate

      # Validate specific type
      mix agents.validate --type agents
      mix agents.validate --type workflows
      mix agents.validate --type commands

      # Validate single file
      mix agents.validate --file .claude/agents/meta/consolidation-architect.md

      # Generate report without failing
      mix agents.validate --report

      # Fail on warnings (strict mode)
      mix agents.validate --strict
  """

  use Mix.Task

  alias PrismaticAgents.Schema.Validator

  @shortdoc "Validates agent specifications"

  @switches [
    type: :string,
    file: :string,
    report: :boolean,
    strict: :boolean
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    case opts do
      [file: file_path] ->
        validate_single_file(file_path, opts)

      [type: type] ->
        validate_by_type(type, opts)

      _ ->
        validate_all(opts)
    end
  end

  defp validate_single_file(file_path, opts) do
    Mix.shell().info("\n🔍 Validating #{file_path}...\n")

    case Validator.validate_file(file_path) do
      {:ok, result} ->
        print_result(result, opts)
        exit_with_status(result, opts)

      {:error, reason} ->
        Mix.shell().error("❌ Error: #{reason}")
        System.halt(1)
    end
  end

  defp validate_by_type(type, opts) do
    Mix.shell().info("\n🔍 Validating #{type}...\n")

    result =
      case type do
        "agents" -> Validator.validate_all_agents()
        "workflows" -> Validator.validate_all_workflows()
        "commands" -> Validator.validate_all_commands()
        _ -> {:error, "Unknown type: #{type}"}
      end

    case result do
      {:ok, results} ->
        print_results(results, opts)
        exit_with_status_multiple(results, opts)

      {:error, reason} ->
        Mix.shell().error("❌ Error: #{reason}")
        System.halt(1)
    end
  end

  defp validate_all(opts) do
    if Map.get(opts, :report) do
      Validator.validate_and_report()
    else
      Mix.shell().info("\n🔍 Validating all specifications...\n")

      {:ok, agent_results} = Validator.validate_all_agents()
      {:ok, workflow_results} = Validator.validate_all_workflows()
      {:ok, command_results} = Validator.validate_all_commands()

      all_results = agent_results ++ workflow_results ++ command_results

      print_results(all_results, opts)
      exit_with_status_multiple(all_results, opts)
    end
  end

  defp print_result(result, _opts) do
    if result.valid do
      Mix.shell().info("✅ Valid")

      if length(result.warnings) > 0 do
        Mix.shell().info("\n⚠️  Warnings:")

        Enum.each(result.warnings, fn warning ->
          Mix.shell().info("   • #{warning}")
        end)
      end
    else
      Mix.shell().error("❌ Invalid\n")
      Mix.shell().error("Errors:")

      Enum.each(result.errors, fn error ->
        Mix.shell().error("   • #{error}")
      end)
    end
  end

  defp print_results(results, _opts) do
    total = length(results)
    valid = Enum.count(results, & &1.valid)
    invalid = total - valid

    Mix.shell().info("📊 Summary:")
    Mix.shell().info("  Total: #{total}")
    Mix.shell().info("  ✅ Valid: #{valid}")
    Mix.shell().info("  ❌ Invalid: #{invalid}")

    if invalid > 0 do
      Mix.shell().info("\n❌ Invalid files:\n")

      results
      |> Enum.filter(&(not &1.valid))
      |> Enum.each(fn result ->
        Mix.shell().error("  #{Path.relative_to_cwd(result.file)}")

        Enum.each(result.errors, fn error ->
          Mix.shell().error("    • #{error}")
        end)
      end)
    end

    warnings_count = Enum.reduce(results, 0, fn r, acc -> acc + length(r.warnings) end)

    if warnings_count > 0 do
      Mix.shell().info("\n⚠️  Total warnings: #{warnings_count}")
      Mix.shell().info("    Run with --strict to treat warnings as errors")
    end
  end

  defp exit_with_status(result, opts) do
    cond do
      not result.valid ->
        System.halt(1)

      Map.get(opts, :strict) and length(result.warnings) > 0 ->
        Mix.shell().error("\n❌ Failed (strict mode): File has warnings")
        System.halt(1)

      true ->
        :ok
    end
  end

  defp exit_with_status_multiple(results, opts) do
    invalid = Enum.count(results, &(not &1.valid))
    warnings = Enum.reduce(results, 0, fn r, acc -> acc + length(r.warnings) end)

    cond do
      invalid > 0 ->
        System.halt(1)

      Map.get(opts, :strict) and warnings > 0 ->
        Mix.shell().error("\n❌ Failed (strict mode): #{warnings} warnings found")
        System.halt(1)

      true ->
        Mix.shell().info("\n✅ All validations passed!")
        :ok
    end
  end
end
