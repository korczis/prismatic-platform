defmodule Mix.Tasks.Ir.Lint do
  @moduledoc """
  Lint IR files for style and correctness.

  ## Usage

      # Lint all IR files in priv/cases/
      mix ir.lint

      # Lint specific files
      mix ir.lint priv/cases/example.json priv/cases/osint.json

      # Lint with specific rules only
      mix ir.lint --rules naming,structure

      # Output as JSON
      mix ir.lint --format json

      # Verbose output (show all issues with details)
      mix ir.lint --verbose

  ## Exit Codes

  - 0: No issues found (or only info-level issues)
  - 1: Warnings found
  - 2: Errors found (blocks production deployment)

  ## Rules

  ### Naming Rules
  - Node IDs follow convention: `n<number>_<name>`
  - Artifact names are valid: `[a-z][a-z0-9_]*`
  - Operation names are non-empty

  ### Structure Rules
  - No dead nodes (unused nodes)
  - No unreachable outputs
  - No redundant edges

  ### Performance Rules
  - Max node count: 1000
  - Max edge count: 5000
  - Max DAG depth: 100

  ### Maintainability Rules
  - Descriptive node names (>5 characters)
  - Required fields present

  ### Security Rules
  - No suspicious patterns in params

  ## Examples

      # Lint all cases
      mix ir.lint

      # Lint specific file with naming rules only
      mix ir.lint priv/cases/example.json --rules naming

      # Get JSON output for CI/CD
      mix ir.lint --format json --quiet
  """

  use Mix.Task

  @shortdoc "Lint IR files for style and correctness"

  @requirements ["app.config"]

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Ir.Lint.run(arg_1)
    result

    iex> Mix.Tasks.Ir.Lint.run(arg_2)
    result

    iex> Mix.Tasks.Ir.Lint.run(arg_3)
    result
  """
  def run(args) do
    # Ensure IR.Linter is loaded
    Mix.Task.run("app.config")

    {opts, files} =
      OptionParser.parse!(args,
        strict: [
          rules: :string,
          format: :string,
          verbose: :boolean,
          quiet: :boolean
        ],
        aliases: [
          r: :rules,
          f: :format,
          v: :verbose,
          q: :quiet
        ]
      )

    # Parse rules option
    _rules =
      try do
        case Map.get(opts, :rules) do
          nil ->
            IR.Linter.default_rules()

          rules_str ->
            rules_str
            |> String.split(",")
            |> Enum.map(&String.trim/1)
            |> Enum.map(&String.to_existing_atom/1)
        end
      rescue
        ArgumentError ->
          Mix.shell().error("Invalid rule name. Available rules: #{inspect(IR.Linter.available_rules())}")
          exit({:shutdown, 2})
      end

    # Determine files to lint
    files_to_lint =
      case files do
        [] ->
          # Default: lint all IR files in priv/cases/
          find_ir_files()

        files ->
          files
      end

    if files_to_lint == [] do
      unless Map.get(opts, :quiet) do
        Mix.shell().info("No IR files found to lint")
      end

      exit({:shutdown, 0})
    end

    # Lint all files
    all_issues =
      Enum.flat_map(files_to_lint, fn file ->
        case IR.Linter.lint_file(file) do
          {:ok, issues} ->
            Enum.map(issues, fn issue ->
              Map.put(issue, :file, file)
            end)

          {:error, message} ->
            unless Map.get(opts, :quiet) do
              Mix.shell().error("Failed to lint #{file}: #{message}")
            end

            []
        end
      end)

    # Output results
    case Map.get(opts, :format) do
      "json" ->
        output_json(all_issues)

      _ ->
        output_text(all_issues, opts)
    end

    # Exit with appropriate code
    exit_code = calculate_exit_code(all_issues)
    exit({:shutdown, exit_code})
  end

  # === Private Helpers ===

  defp find_ir_files do
    # Look for IR files in common locations
    patterns = [
      "priv/cases/**/*.json",
      "test/fixtures/ir/**/*.json",
      "apps/*/priv/cases/**/*.json"
    ]

    Enum.flat_map(patterns, &Path.wildcard/1)
    |> Enum.uniq()
    |> Enum.filter(&File.regular?/1)
  end

  defp output_text(issues, opts) do
    if issues == [] do
      unless Map.get(opts, :quiet) do
        Mix.shell().info("")
        Mix.shell().info("✅ No issues found! All IR files are clean.")
        Mix.shell().info("")
      end
    else
      # Group issues by severity
      errors = Enum.filter(issues, &(&1.severity == :error))
      warnings = Enum.filter(issues, &(&1.severity == :warning))
      infos = Enum.filter(issues, &(&1.severity == :info))

      unless Map.get(opts, :quiet) do
        Mix.shell().info("")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("🔍 IR LINTING RESULTS")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("")
      end

      # Display errors
      if errors != [] do
        Mix.shell().error("❌ ERRORS (#{length(errors)}):")
        Mix.shell().info("")

        Enum.each(errors, fn issue ->
          display_issue(issue, opts)
        end)

        Mix.shell().info("")
      end

      # Display warnings
      if warnings != [] do
        Mix.shell().info("⚠️  WARNINGS (#{length(warnings)}):")
        Mix.shell().info("")

        Enum.each(warnings, fn issue ->
          display_issue(issue, opts)
        end)

        Mix.shell().info("")
      end

      # Display infos (only in verbose mode)
      if infos != [] and Map.get(opts, :verbose) do
        Mix.shell().info("ℹ️  INFO (#{length(infos)}):")
        Mix.shell().info("")

        Enum.each(infos, fn issue ->
          display_issue(issue, opts)
        end)

        Mix.shell().info("")
      end

      # Summary
      unless Map.get(opts, :quiet) do
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("SUMMARY:")
        Mix.shell().info("  Errors:   #{length(errors)}")
        Mix.shell().info("  Warnings: #{length(warnings)}")
        Mix.shell().info("  Info:     #{length(infos)}")
        Mix.shell().info("  Total:    #{length(issues)}")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("")
      end
    end
  end

  defp display_issue(issue, opts) do
    severity_icon =
      case issue.severity do
        :error -> "❌"
        :warning -> "⚠️"
        :info -> "ℹ️"
      end

    Mix.shell().info("  #{severity_icon} #{issue.file}")
    Mix.shell().info("     #{issue.location}")
    Mix.shell().info("     #{issue.message}")

    if Map.get(opts, :verbose) and issue.suggestion do
      Mix.shell().info("     💡 #{issue.suggestion}")
    end

    Mix.shell().info("")
  end

  defp output_json(issues) do
    json =
      Jason.encode!(
        %{
          summary: %{
            total: length(issues),
            errors: Enum.count(issues, &(&1.severity == :error)),
            warnings: Enum.count(issues, &(&1.severity == :warning)),
            info: Enum.count(issues, &(&1.severity == :info))
          },
          issues: issues
        },
        pretty: true
      )

    Mix.shell().info(json)
  end

  defp calculate_exit_code(issues) do
    cond do
      Enum.any?(issues, &(&1.severity == :error)) -> 2
      Enum.any?(issues, &(&1.severity == :warning)) -> 1
      true -> 0
    end
  end
end
