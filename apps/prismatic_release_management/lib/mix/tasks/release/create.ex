defmodule Mix.Tasks.Release.Create do
  @moduledoc """
  Create a new release with version bumping and comprehensive quality gates.

  This task orchestrates the complete release process including:
  - Version management and semantic version bumping
  - Comprehensive quality gate enforcement (NO MERCY mode)
  - Automated changelog generation
  - Git operations (commit, tag, push)
  - Release metrics collection

  ## Usage

      # Create patch release
      mix release.create patch

      # Create minor release with custom message
      mix release.create minor --message "New features and improvements"

      # Create major release with dry run
      mix release.create major --dry-run

      # Skip quality gates (not recommended)
      mix release.create patch --force

  ## Options

  * `--message` - Custom release message
  * `--dry-run` - Perform all operations without actual commits
  * `--force` - Skip quality gate failures (dangerous)
  * `--skip-ci` - Skip CI/CD pipeline triggers
  * `--no-push` - Create release locally without pushing
  * `--changelog-sections` - Specific changelog sections (comma-separated)

  ## Examples

      # Standard patch release
      mix release.create patch

      # Feature release with custom message
      mix release.create minor --message "Add user dashboard and reporting"

      # Test release process
      mix release.create patch --dry-run

      # Emergency hotfix (bypasses quality gates)
      mix release.create patch --force --message "Critical security patch"

  """
  use Mix.Task

  @shortdoc "Create a new release with version bumping and quality gates"

  alias PrismaticReleaseManagement

  @switches [
    message: :string,
    dry_run: :boolean,
    force: :boolean,
    skip_ci: :boolean,
    no_push: :boolean,
    changelog_sections: :string,
    help: :boolean
  ]

  @aliases [
    m: :message,
    d: :dry_run,
    f: :force,
    h: :help
  ]

  @impl Mix.Task
  def run(args) do
    {options, argv, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Map.get(options, :help) do
      show_help()
    else
      case argv do
        [version_type] ->
          create_release(version_type, options)

        [] ->
          Mix.shell().error("Missing version type. Use: mix release.create <major|minor|patch|pre>")
          show_help()

        _ ->
          Mix.shell().error("Too many arguments. Use: mix release.create <version_type> [options]")
          show_help()
      end
    end
  end

  defp create_release(version_type_string, options) do
    # Start the application if not already started
    Mix.Task.run("app.start")

    # Parse version type
    version_type = parse_version_type(version_type_string)

    case version_type do
      :invalid ->
        Mix.shell().error("Invalid version type: #{version_type_string}")
        Mix.shell().error("Valid types: major, minor, patch, pre")

      _ ->
        do_create_release(version_type, options)
    end
  end

  defp do_create_release(version_type, options) do
    # Build options map
    release_options = build_release_options(options)

    # Display release plan
    display_release_plan(version_type, release_options)

    # Confirm release unless dry run or force
    confirmed = Map.get(release_options, :dry_run) or Map.get(release_options, :force) or confirm_release()

    if confirmed do
      execute_release(version_type, release_options)
    else
      Mix.shell().info("Release cancelled.")
    end
  end

  defp execute_release(version_type, release_options) do
    Mix.shell().info("Creating #{version_type} release...")

    case PrismaticReleaseManagement.create_release(version_type, release_options) do
      {:ok, result} ->
        display_release_success(result, release_options)

      {:error, reason} ->
        display_release_error(reason, release_options)
        System.halt(1)
    end
  end

  defp parse_version_type(version_type_string) do
    case String.downcase(version_type_string) do
      "major" -> :major
      "minor" -> :minor
      "patch" -> :patch
      "pre" -> :pre
      "prerelease" -> :pre
      _ -> :invalid
    end
  end

  defp build_release_options(options) do
    base_options = %{
      dry_run: Map.get(options, :dry_run, false),
      force: Map.get(options, :force, false),
      skip_ci: Map.get(options, :skip_ci, false)
    }

    base_options
    |> maybe_add_option(:message, Map.get(options, :message))
    |> maybe_add_changelog_sections(Map.get(options, :changelog_sections))
    |> maybe_add_push_option(Map.get(options, :no_push))
  end

  defp maybe_add_option(options, _key, nil), do: options
  defp maybe_add_option(options, key, value), do: Map.put(options, key, value)

  defp maybe_add_changelog_sections(options, nil), do: options

  defp maybe_add_changelog_sections(options, sections_string) do
    sections = sections_string
               |> String.split(",")
               |> Enum.map(&String.trim/1)
               |> Enum.map(&String.to_atom/1)

    Map.put(options, :changelog_sections, sections)
  end

  defp maybe_add_push_option(options, true), do: Map.put(options, :push, false)
  defp maybe_add_push_option(options, _), do: options

  defp display_release_plan(version_type, options) do
    Mix.shell().info([
      :bright, :blue, "\n=== RELEASE PLAN ===", :reset
    ])

    Mix.shell().info("Version Type: #{version_type}")

    if Map.get(options, :message) do
      Mix.shell().info("Message: #{options[:message]}")
    end

    if Map.get(options, :dry_run) do
      Mix.shell().info([:yellow, "Mode: DRY RUN (no actual changes)", :reset])
    end

    if Map.get(options, :force) do
      Mix.shell().info([:red, :bright, "⚠️  FORCE MODE: Quality gates will be bypassed!", :reset])
    end

    Mix.shell().info("\nOperations to be performed:")
    Mix.shell().info("  1. Current version detection")
    Mix.shell().info("  2. Quality gate enforcement (NO MERCY mode)")
    Mix.shell().info("  3. Version bumping")
    Mix.shell().info("  4. Changelog generation")
    Mix.shell().info("  5. Git commit and tag creation")

    unless Map.get(options, :no_push) == false do
      Mix.shell().info("  6. Push to remote repository")
    end

    Mix.shell().info("  7. Release metrics collection")
    Mix.shell().info("")
  end

  defp confirm_release do
    case Mix.shell().yes?("Proceed with release creation?") do
      true -> true
      false -> false
    end
  end

  defp display_release_success(result, options) do
    Mix.shell().info([
      :bright, :green, "\n✅ RELEASE CREATED SUCCESSFULLY!", :reset
    ])

    Mix.shell().info([
      :bright, "Version: ", :reset, result.version
    ])

    Mix.shell().info([
      :bright, "Tag: ", :reset, result.tag
    ])

    Mix.shell().info([
      :bright, "Commit: ", :reset, String.slice(result.commit_sha, 0, 8)
    ])

    Mix.shell().info([
      :bright, "Quality Score: ", :reset, "#{Float.round(result.quality_score * 100, 1)}%"
    ])

    Mix.shell().info([
      :bright, "Duration: ", :reset, "#{result.duration_ms}ms"
    ])

    if Map.get(options, :dry_run) do
      Mix.shell().info([
        :yellow, "\n(DRY RUN - No actual changes were made)", :reset
      ])
    else
      Mix.shell().info([
        :green, "\nRelease is ready for deployment!", :reset
      ])
    end

    # Display changelog preview
    if result.changelog != [] do
      Mix.shell().info([
        :bright, "\nChangelog Preview:", :reset
      ])
      changelog_str = if is_binary(result.changelog), do: result.changelog, else: inspect(result.changelog)
      Mix.shell().info(String.slice(changelog_str, 0, 500))
      if String.length(changelog_str) > 500 do
        Mix.shell().info("... (truncated)")
      end
    end
  end

  defp display_release_error(reason, options) do
    Mix.shell().error([
      :red, :bright, "\n❌ RELEASE FAILED!", :reset
    ])

    case reason do
      {:release_failed, {:quality_gates_failed, failures}} ->
        display_quality_gate_failures(failures)

      {:release_failed, {:environment_validation_failed, issues}} ->
        display_environment_issues(issues)

      {:release_failed, error} ->
        Mix.shell().error("Release error: #{inspect(error)}")

      other ->
        Mix.shell().error("Unexpected error: #{inspect(other)}")
    end

    if Map.get(options, :force) do
      Mix.shell().error("\n💡 The --force flag was used but release still failed.")
      Mix.shell().error("This indicates a critical system issue that must be resolved.")
    else
      Mix.shell().error("\n💡 To bypass quality gates (not recommended), use --force flag.")
      Mix.shell().error("To test the release process without changes, use --dry-run flag.")
    end
  end

  defp display_quality_gate_failures(failures) do
    Mix.shell().error("Quality gate failures (NO MERCY mode):")

    Enum.each(failures, fn failure ->
      status = if failure.critical do
        [:red, :bright, "CRITICAL", :reset]
      else
        [:yellow, "WARNING", :reset]
      end

      Mix.shell().error([
        "  • ", status, " #{failure.gate}: ",
        "score #{failure.score} below threshold #{failure.threshold}"
      ])

      if Map.has_key?(failure, :message) do
        Mix.shell().error("    #{failure.message}")
      end
    end)
  end

  defp display_environment_issues(issues) do
    Mix.shell().error("Environment validation issues:")

    Enum.each(issues, fn {status, message} ->
      case status do
        :error ->
          Mix.shell().error("  ❌ #{message}")
        :warning ->
          Mix.shell().error("  ⚠️  #{message}")
      end
    end)
  end

  defp show_help do
    Mix.shell().info("""
    Create a new release with comprehensive quality enforcement.

    Usage: mix release.create <version_type> [options]

    Version Types:
      major       Increment major version (breaking changes)
      minor       Increment minor version (new features)
      patch       Increment patch version (bug fixes)
      pre         Create pre-release version

    Options:
      --message, -m       Custom release message
      --dry-run, -d       Test run without actual changes
      --force, -f         Skip quality gate failures (dangerous)
      --skip-ci           Skip CI/CD pipeline triggers
      --no-push           Create release locally without pushing
      --changelog-sections Specific sections (e.g., "added,fixed")
      --help, -h          Show this help

    Examples:
      mix release.create patch
      mix release.create minor --message "Add user dashboard"
      mix release.create major --dry-run
      mix release.create patch --force --message "Hotfix"

    Quality Gates (enforced unless --force):
      • Compilation (0 warnings)
      • Tests (100% pass, coverage ≥80%)
      • Static Analysis (Credo + Dialyzer)
      • Documentation (≥85% @spec coverage)
      • Performance (page loads <250ms)
      • Security (dependency audit)
      • Consistency (formatting)

    The NO MERCY, NO DOUBTS doctrine ensures only high-quality releases.
    """)
  end
end