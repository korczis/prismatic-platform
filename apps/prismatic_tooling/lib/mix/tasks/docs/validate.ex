defmodule Mix.Tasks.Docs.Validate do
  @moduledoc """
  Validates all documentation completeness and structure across umbrella apps.

  This task checks for:
  - Required file presence (README.md, CLAUDE.md)
  - Required sections in each file
  - Markdown syntax validity
  - Internal link integrity

  ## Usage

      # Validate all apps
      mix docs.validate

      # Validate specific apps
      mix docs.validate --apps prismatic_core,prismatic_web

      # Skip link checking (faster)
      mix docs.validate --no-links

      # Verbose output
      mix docs.validate --verbose

  ## Options

    * `--apps` - Comma-separated list of apps to validate (default: all)
    * `--no-links` - Skip internal link validation
    * `--verbose` - Show detailed output
    * `--format` - Output format: text, json (default: text)

  ## Exit Codes

    * 0 - All documentation is valid
    * 1 - Documentation issues found

  ## Integration

  This task integrates with the Prismatic quality gates system and can be
  used in CI/CD pipelines to enforce documentation standards.
  """

  use Mix.Task

  @shortdoc "Validates documentation completeness across all umbrella apps"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          apps: :string,
          no_links: :boolean,
          verbose: :boolean,
          format: :string
        ],
        aliases: [a: :apps, v: :verbose, f: :format]
      )

    # Parse options
    apps =
      case Keyword.get(opts, :apps) do
        nil -> nil
        apps_str -> String.split(apps_str, ",") |> Enum.map(&String.trim/1)
      end

    check_links = not Keyword.get(opts, :no_links, false)
    verbose = Keyword.get(opts, :verbose, false)
    format = Keyword.get(opts, :format, "text")

    # Print header
    Mix.shell().info("")
    Mix.shell().info("=================================================================")
    Mix.shell().info("PRISMATIC DOCUMENTATION VALIDATOR")
    Mix.shell().info("=================================================================")
    Mix.shell().info("")

    # Run validation
    validation_opts = [
      apps: apps,
      check_links: check_links,
      check_frontmatter: true
    ]

    {:ok, results} = PrismaticTooling.Docs.validate_all(validation_opts)

    # Output results based on format
    case format do
      "json" ->
        output_json(results)

      _ ->
        output_text(results, verbose)
    end

    # Determine exit code
    has_errors = Enum.any?(results, fn r -> r.status == :error end)

    if has_errors do
      Mix.shell().info("")
      Mix.shell().error("Documentation validation FAILED")
      Mix.shell().info("Run 'mix docs.generate' to generate missing files")
      Mix.shell().info("")
      System.halt(1)
    else
      Mix.shell().info("")
      Mix.shell().info("Documentation validation PASSED")
      Mix.shell().info("")
    end
  end

  defp output_text(results, verbose) do
    # Group by status
    errors = Enum.filter(results, fn r -> r.status == :error end)
    warnings = Enum.filter(results, fn r -> r.status == :warning end)
    ok = Enum.filter(results, fn r -> r.status == :ok end)

    # Print summary
    Mix.shell().info("Summary:")
    Mix.shell().info("  Total apps:  #{length(results)}")
    Mix.shell().info("  Passed:      #{length(ok)}")
    Mix.shell().info("  Warnings:    #{length(warnings)}")
    Mix.shell().info("  Errors:      #{length(errors)}")
    Mix.shell().info("")

    # Print errors
    if length(errors) > 0 do
      Mix.shell().error("ERRORS:")
      Mix.shell().info("")

      for result <- errors do
        Mix.shell().error("  #{result.app}:")

        for issue <- result.issues do
          severity_icon = severity_icon(issue.severity)
          Mix.shell().info("    #{severity_icon} [#{issue.severity}] #{issue.description}")

          if verbose and Map.has_key?(issue, :file) do
            Mix.shell().info("       File: #{issue.file}")
          end
        end

        if verbose and length(result.files_missing) > 0 do
          Mix.shell().info("    Missing files: #{Enum.join(result.files_missing, ", ")}")
        end

        Mix.shell().info("")
      end
    end

    # Print warnings
    if length(warnings) > 0 and verbose do
      Mix.shell().info("WARNINGS:")
      Mix.shell().info("")

      for result <- warnings do
        Mix.shell().info("  #{result.app}:")

        for issue <- result.issues do
          severity_icon = severity_icon(issue.severity)
          Mix.shell().info("    #{severity_icon} [#{issue.severity}] #{issue.description}")
        end

        Mix.shell().info("")
      end
    end

    # Print passed apps in verbose mode
    if verbose and length(ok) > 0 do
      Mix.shell().info("PASSED:")
      Mix.shell().info("")

      for result <- ok do
        Mix.shell().info("  #{result.app}: #{result.files_checked} files checked")
      end

      Mix.shell().info("")
    end
  end

  defp output_json(results) do
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      total_apps: length(results),
      passed: Enum.count(results, fn r -> r.status == :ok end),
      warnings: Enum.count(results, fn r -> r.status == :warning end),
      errors: Enum.count(results, fn r -> r.status == :error end),
      results: results
    }

    json = Jason.encode!(output, pretty: true)
    Mix.shell().info(json)
  end

  defp severity_icon(:critical), do: "[X]"
  defp severity_icon(:high), do: "[!]"
  defp severity_icon(:medium), do: "[~]"
  defp severity_icon(:low), do: "[-]"
  defp severity_icon(_), do: "[?]"
end
