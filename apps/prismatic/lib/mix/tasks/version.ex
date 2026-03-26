defmodule Mix.Tasks.Version do
  @moduledoc """
  Automatic version management for Prismatic Platform.

  Supports semantic versioning with patch, minor, and major version bumps.
  Integrates with GitLab CI for automatic version management on merge to main.

  ## Usage

      # Bump patch version (0.6.0 -> 0.6.1)
      mix version.bump patch

      # Bump minor version (0.6.0 -> 0.7.0)
      mix version.bump minor

      # Bump major version (0.6.0 -> 1.0.0)
      mix version.bump major

      # Just show current version
      mix version.current

      # Commit version bump to git
      mix version.commit

      # Auto-bump based on git commit messages
      mix version.auto
  """
  use Mix.Task

  @version_regex ~r/version: "(\d+)\.(\d+)\.(\d+)"/
  @mix_exs_path "mix.exs"

  @shortdoc "Manage semantic versioning for Prismatic Platform"

  def run(["current"]) do
    current_version = get_current_version()
    Mix.shell().info("Current version: #{current_version}")
  end

  def run(["bump", type]) when type in ["patch", "minor", "major"] do
    type_atom = String.to_existing_atom(type)
    old_version = get_current_version()
    new_version = bump_version(old_version, type_atom)

    Mix.shell().info("Bumping #{type} version: #{old_version} -> #{new_version}")
    update_mix_exs(old_version, new_version)
    Mix.shell().info("✅ Version updated successfully!")
    Mix.shell().info("Run `mix version.commit` to commit the changes")
  end

  def run(["commit"]) do
    version = get_current_version()

    # Stage mix.exs
    {_, 0} = System.cmd("git", ["add", @mix_exs_path])

    # Create commit
    commit_msg =
      "chore(version): bump to v#{version}\n\nAutomatic version bump via mix version.commit\n\nCo-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>"

    {_, 0} = System.cmd("git", ["commit", "-m", commit_msg])

    # Create tag
    {_, 0} = System.cmd("git", ["tag", "v#{version}"])

    Mix.shell().info("✅ Committed version bump to v#{version}")
    Mix.shell().info("📌 Created git tag v#{version}")
    Mix.shell().info("💡 Push with: git push origin main --tags")
  end

  def run(["auto"]) do
    # Analyze git commits since last version tag to determine bump type
    bump_type = analyze_commits_for_bump_type()

    if bump_type do
      Mix.shell().info("🔍 Auto-detected bump type: #{bump_type}")
      run(["bump", Atom.to_string(bump_type)])
      run(["commit"])
    else
      Mix.shell().info("ℹ️  No version bump needed based on recent commits")
    end
  end

  def run(_) do
    Mix.shell().info("""
    Prismatic Platform Version Management

    Available commands:
      mix version.current        Show current version
      mix version.bump patch     Bump patch version (0.6.0 -> 0.6.1)
      mix version.bump minor     Bump minor version (0.6.0 -> 0.7.0)
      mix version.bump major     Bump major version (0.6.0 -> 1.0.0)
      mix version.commit         Commit version changes to git
      mix version.auto           Auto-bump based on commit messages

    Examples:
      mix version.current
      mix version.bump patch && mix version.commit
      mix version.auto
    """)
  end

  # --- Private implementation ---

  defp get_current_version do
    case File.read(@mix_exs_path) do
      {:ok, content} ->
        case Regex.run(@version_regex, content) do
          [_, major, minor, patch] -> "#{major}.#{minor}.#{patch}"
          nil -> raise "Could not find version in #{@mix_exs_path}"
        end

      {:error, reason} ->
        raise "Could not read #{@mix_exs_path}: #{reason}"
    end
  end

  defp bump_version(version_string, type) do
    [major, minor, patch] = version_string |> String.split(".") |> Enum.map(&String.to_integer/1)

    {new_major, new_minor, new_patch} =
      case type do
        :patch -> {major, minor, patch + 1}
        :minor -> {major, minor + 1, 0}
        :major -> {major + 1, 0, 0}
      end

    "#{new_major}.#{new_minor}.#{new_patch}"
  end

  defp update_mix_exs(old_version, new_version) do
    content = File.read!(@mix_exs_path)

    # Update all version occurrences
    updated_content =
      String.replace(content, ~s(version: "#{old_version}"), ~s(version: "#{new_version}"))

    File.write!(@mix_exs_path, updated_content)
  end

  defp analyze_commits_for_bump_type do
    # Get commits since last version tag
    case System.cmd("git", ["describe", "--tags", "--abbrev=0"], stderr_to_stdout: true) do
      {last_tag, 0} ->
        last_tag = String.trim(last_tag)
        {commits, 0} = System.cmd("git", ["log", "#{last_tag}..HEAD", "--oneline"])
        determine_bump_from_commits(commits)

      {_, _} ->
        # No tags found, check last 10 commits
        {commits, 0} = System.cmd("git", ["log", "-10", "--oneline"])
        determine_bump_from_commits(commits)
    end
  end

  defp determine_bump_from_commits(commits) do
    lines = String.split(commits, "\n", trim: true)

    cond do
      Enum.any?(lines, &breaking_change?/1) -> :major
      Enum.any?(lines, &feature_commit?/1) -> :minor
      Enum.any?(lines, &fix_commit?/1) -> :patch
      true -> nil
    end
  end

  defp breaking_change?(commit),
    do: String.contains?(commit, ["BREAKING CHANGE", "!:", "breaking:"])

  defp feature_commit?(commit),
    do: String.starts_with?(commit, ["feat(", "feat:", "feature(", "feature:"])

  defp fix_commit?(commit),
    do: String.starts_with?(commit, ["fix(", "fix:", "bugfix(", "bugfix:", "hotfix(", "hotfix:"])
end
