defmodule Mix.Tasks.Docs.Links do
  @moduledoc """
  Validates hierarchical links across all documentation files.

  This task checks for broken links and validates the documentation hierarchy:
  - Internal markdown links between apps
  - Links to root documentation
  - Cross-references between README.md and CLAUDE.md
  - Optional external URL validation

  ## Usage

      # Check all internal links
      mix docs.links

      # Also check external URLs (slower)
      mix docs.links --external

      # Check specific apps
      mix docs.links --apps prismatic_core,prismatic_web

      # Check hierarchical structure only
      mix docs.links --hierarchy

  ## Options

    * `--apps` - Comma-separated list of apps to check (default: all)
    * `--external` - Also validate external HTTP/HTTPS URLs
    * `--hierarchy` - Only check hierarchical documentation structure
    * `--timeout` - Timeout for external URL checks in ms (default: 5000)
    * `--verbose` - Show detailed output
    * `--format` - Output format: text, json (default: text)

  ## Hierarchical Requirements

  Each app should have proper cross-references:
  - README.md should link to CLAUDE.md
  - CLAUDE.md should link to README.md
  - CLAUDE.md should link to root ../../CLAUDE.md

  ## Exit Codes

    * 0 - All links valid
    * 1 - Broken links found
  """

  use Mix.Task

  @shortdoc "Validates documentation links across all apps"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          apps: :string,
          external: :boolean,
          hierarchy: :boolean,
          timeout: :integer,
          verbose: :boolean,
          format: :string
        ],
        aliases: [a: :apps, e: :external, h: :hierarchy, v: :verbose, f: :format]
      )

    # Parse options
    apps =
      case Keyword.get(opts, :apps) do
        nil -> nil
        apps_str -> String.split(apps_str, ",") |> Enum.map(&String.trim/1)
      end

    check_external = Keyword.get(opts, :external, false)
    hierarchy_only = Keyword.get(opts, :hierarchy, false)
    timeout = Keyword.get(opts, :timeout, 5000)
    verbose = Keyword.get(opts, :verbose, false)
    format = Keyword.get(opts, :format, "text")

    # Print header
    Mix.shell().info("")
    Mix.shell().info("=================================================================")
    Mix.shell().info("PRISMATIC DOCUMENTATION LINK VALIDATOR")
    Mix.shell().info("=================================================================")
    Mix.shell().info("")

    if check_external do
      Mix.shell().info("Mode: Including external URL validation (timeout: #{timeout}ms)")
      Mix.shell().info("")
    end

    has_errors =
      if hierarchy_only do
        check_hierarchy_only(format, verbose)
      else
        check_all_links(apps, check_external, timeout, format, verbose)
      end

    if has_errors do
      Mix.shell().info("")
      Mix.shell().error("Link validation FAILED")
      Mix.shell().info("")
      System.halt(1)
    else
      Mix.shell().info("")
      Mix.shell().info("Link validation PASSED")
      Mix.shell().info("")
    end
  end

  defp check_all_links(apps, check_external, timeout, format, verbose) do
    link_opts = [
      apps: apps,
      check_external: check_external,
      timeout: timeout
    ]

    {:ok, results} = PrismaticTooling.Docs.validate_links(link_opts)

    case format do
      "json" ->
        output_json(results)

      _ ->
        output_text(results, verbose)
    end

    results.broken_links > 0
  end

  defp check_hierarchy_only(format, verbose) do
    {:ok, results} = PrismaticTooling.Docs.LinkChecker.check_hierarchical_links()

    case format do
      "json" ->
        json = Jason.encode!(results, pretty: true)
        Mix.shell().info(json)

      _ ->
        output_hierarchy_text(results, verbose)
    end

    results.non_compliant_apps > 0
  end

  defp output_text(results, verbose) do
    # Print summary
    Mix.shell().info("Link Summary:")
    Mix.shell().info("  Total links:   #{results.total_links}")
    Mix.shell().info("  Valid:         #{results.valid_links}")
    Mix.shell().info("  Broken:        #{results.broken_links}")
    Mix.shell().info("  Warnings:      #{results.warning_links}")
    Mix.shell().info("")

    # Print broken links
    broken = Enum.filter(results.details, fn r -> r.status == :broken end)

    if length(broken) > 0 do
      Mix.shell().error("BROKEN LINKS:")
      Mix.shell().info("")

      # Group by source file
      by_file = Enum.group_by(broken, fn r -> r.source_file end)

      for {file, links} <- by_file do
        Mix.shell().info("  #{file}:")

        for link <- links do
          Mix.shell().error("    [X] #{link.link}")

          if verbose do
            Mix.shell().info("        Text: \"#{link.link_text}\"")
            Mix.shell().info("        Error: #{link.error}")
          end
        end

        Mix.shell().info("")
      end
    end

    # Print warnings in verbose mode
    if verbose do
      warnings = Enum.filter(results.details, fn r -> r.status == :warning end)

      if length(warnings) > 0 do
        Mix.shell().info("WARNINGS:")
        Mix.shell().info("")

        for link <- Enum.take(warnings, 20) do
          Mix.shell().info("  [~] #{link.source_file}")
          Mix.shell().info("      #{link.link}")
        end

        if length(warnings) > 20 do
          Mix.shell().info("  ... and #{length(warnings) - 20} more")
        end

        Mix.shell().info("")
      end
    end
  end

  defp output_hierarchy_text(results, verbose) do
    Mix.shell().info("Hierarchical Link Compliance:")
    Mix.shell().info("  Total apps:      #{results.total_apps}")
    Mix.shell().info("  Compliant:       #{results.compliant_apps}")
    Mix.shell().info("  Non-compliant:   #{results.non_compliant_apps}")
    Mix.shell().info("  Compliance:      #{Float.round(results.compliance_percentage, 1)}%")
    Mix.shell().info("")

    # Print non-compliant apps
    non_compliant =
      results.details
      |> Enum.filter(fn {_, details} -> not details.compliant end)

    if length(non_compliant) > 0 do
      Mix.shell().error("NON-COMPLIANT APPS:")
      Mix.shell().info("")

      for {app, details} <- non_compliant do
        Mix.shell().info("  #{app}:")

        if not details.readme_exists do
          Mix.shell().error("    [X] README.md missing")
        end

        if not details.claude_exists do
          Mix.shell().error("    [X] CLAUDE.md missing")
        end

        if details.readme_exists and not details.readme_links_to_claude do
          Mix.shell().info("    [~] README.md missing link to CLAUDE.md")
        end

        if details.claude_exists and not details.claude_links_to_readme do
          Mix.shell().info("    [~] CLAUDE.md missing link to README.md")
        end

        if details.claude_exists and not details.claude_links_to_root do
          Mix.shell().info("    [~] CLAUDE.md missing link to root CLAUDE.md")
        end

        Mix.shell().info("")
      end
    end

    # Print compliant apps in verbose mode
    if verbose do
      compliant =
        results.details
        |> Enum.filter(fn {_, details} -> details.compliant end)

      if length(compliant) > 0 do
        Mix.shell().info("COMPLIANT APPS:")
        Mix.shell().info("")

        for {app, _} <- compliant do
          Mix.shell().info("  [OK] #{app}")
        end

        Mix.shell().info("")
      end
    end
  end

  defp output_json(results) do
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      summary: %{
        total_links: results.total_links,
        valid: results.valid_links,
        broken: results.broken_links,
        warnings: results.warning_links
      },
      broken_links:
        results.details
        |> Enum.filter(fn r -> r.status == :broken end)
    }

    json = Jason.encode!(output, pretty: true)
    Mix.shell().info(json)
  end
end
