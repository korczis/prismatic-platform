defmodule Mix.Tasks.Aiad.Agents.SyncSymlinks do
  @shortdoc "Create missing .claude/agents/ symlinks for .aiad/agents/ definitions"

  @moduledoc """
  Backfills `.claude/agents/<slug>.md` registration symlinks for canonical
  agents under `.aiad/agents/**/<slug>.agent.md` that don't have one yet.

  Background: commit `18f9a8eaf7` (2026-02-19) created the symlink
  convention (`.claude/agents/<slug>.md -> ../../.aiad/agents/<slug>.agent.md`,
  depth-adjusted) as a one-time backfill for the 167 agents that existed at
  the time. No generator ever ran again, so every canonical agent added
  since has no registration symlink and is invisible to Claude Code's
  subagent picker.

  An agent is only linked if it would pass every assertion in
  `apps/prismatic/test/doctrine/claude_agent_registration_test.exs`:
  parseable `---\\n...\\n---` frontmatter, a `name` field matching
  `^[a-z0-9][a-z0-9-]*$` that equals the file's own slug, a `description`
  of at least 40 characters, and a description that doesn't collide with
  one already in use. Symlinking a file that fails any of these would
  create a symlink that resolves but that Claude Code still can't register
  — worse than the current gap, because it would look fixed while
  remaining broken, and it would break the registration test outright.
  Agents that fail any check are reported, not linked; fixing their
  frontmatter is a separate, per-agent content task.

  ## Usage

      # Report what would be created, change nothing
      mix aiad.agents.sync_symlinks --check

      # Create the missing symlinks
      mix aiad.agents.sync_symlinks

      # Operate on a different root (used by the test suite against a fixture tree)
      mix aiad.agents.sync_symlinks --root /path/to/fixture
  """

  use Mix.Task

  @claude_agents_dir ".claude/agents"
  @aiad_agents_dir ".aiad/agents"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} = OptionParser.parse(args, strict: [check: :boolean, root: :string])
    check_only? = Keyword.get(opts, :check, false)
    root = Keyword.get(opts, :root, File.cwd!())

    registered = registered_slugs(root)
    canonical = canonical_agents(root)
    existing_descriptions = existing_descriptions(root, registered)

    missing = Enum.reject(canonical, fn {slug, _path} -> MapSet.member?(registered, slug) end)

    # Duplicate-description rejection must not depend on enumeration
    # order: two currently-unregistered agents sharing a description are
    # BOTH rejected, not just whichever one Path.wildcard happened to
    # yield second (wildcard order is filesystem-dependent, not stable
    # across runs). Count descriptions across the full candidate set
    # up front, once, rather than accumulating a seen-set incrementally.
    duplicate_within_candidates =
      missing
      |> Enum.map(fn {_slug, path} -> description(path) end)
      |> Enum.reject(&is_nil/1)
      |> Enum.frequencies()
      |> Enum.filter(fn {_desc, count} -> count > 1 end)
      |> Enum.map(fn {desc, _count} -> desc end)
      |> MapSet.new()

    {linkable, rejects} =
      Enum.reduce(missing, {[], []}, fn {slug, path}, {ok, bad} ->
        case registration_defect(slug, path, existing_descriptions, duplicate_within_candidates) do
          nil -> {[{slug, path} | ok], bad}
          reason -> {ok, [{slug, reason} | bad]}
        end
      end)

    linkable = Enum.reverse(linkable)
    rejects = Enum.reverse(rejects)

    Mix.shell().info("Canonical agents: #{length(canonical)}")
    Mix.shell().info("Already registered: #{MapSet.size(registered)}")

    Mix.shell().info(
      "Missing symlink, passes registration checks (linkable): #{length(linkable)}"
    )

    Mix.shell().info("Missing symlink, FAILS registration checks (skipped): #{length(rejects)}")

    if rejects != [] do
      Mix.shell().info(
        "\nSkipped (would fail claude_agent_registration_test.exs — needs content work, not a sync issue):"
      )

      Enum.each(rejects, fn {slug, reason} ->
        Mix.shell().info("  #{slug}: #{reason}")
      end)
    end

    cond do
      linkable == [] ->
        Mix.shell().info("\nNothing to link.")

      check_only? ->
        Mix.shell().info("\nWould create #{length(linkable)} symlink(s):")
        Enum.each(linkable, fn {slug, path} -> Mix.shell().info("  #{slug} -> #{path}") end)
        Mix.raise("--check: #{length(linkable)} symlink(s) missing")

      true ->
        Enum.each(linkable, fn {slug, path} -> create_symlink!(root, slug, path) end)
        Mix.shell().info("\nCreated #{length(linkable)} symlink(s).")
    end
  end

  # Only a symlink that actually resolves counts as "registered" — Claude
  # Code cannot read a dangling link any more than it can read a missing
  # file, so treating a broken/stray link as registered would silently
  # mask a canonical agent that has no working registration at all,
  # defeating this task's purpose for exactly the agents it exists to fix.
  defp registered_slugs(root) do
    root
    |> Path.join(@claude_agents_dir)
    |> Path.join("**/*.md")
    |> Path.wildcard(match_dot: false)
    |> Enum.filter(&resolves?/1)
    |> Enum.map(&(&1 |> Path.basename() |> String.replace_suffix(".md", "")))
    |> MapSet.new()
  end

  defp resolves?(path) do
    case File.lstat(path) do
      {:ok, %{type: :symlink}} -> File.exists?(path)
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  defp canonical_agents(root) do
    root
    |> Path.join(@aiad_agents_dir)
    |> Path.join("**/*.agent.md")
    |> Path.wildcard(match_dot: false)
    |> Enum.map(fn path ->
      slug = path |> Path.basename() |> String.replace_suffix(".agent.md", "")
      {slug, path}
    end)
  end

  # Mirrors apps/prismatic/test/doctrine/claude_agent_registration_test.exs
  # exactly, so a symlink is only ever created for an agent that would pass
  # every assertion in that suite.
  defp frontmatter(path) do
    with {:ok, content} <- File.read(path),
         "---\n" <> rest <- content,
         [block | _] <- String.split(rest, "\n---", parts: 2) do
      {:ok, block}
    else
      _ -> :error
    end
  end

  defp field(block, key) do
    case Regex.run(~r/^#{key}:\s*"?(.+?)"?\s*$/m, block) do
      [_, value] -> String.trim(value)
      _ -> nil
    end
  end

  defp description(path) do
    with {:ok, block} <- frontmatter(path) do
      field(block, "description")
    else
      _ -> nil
    end
  end

  defp registration_defect(slug, path, existing_descriptions, duplicate_within_candidates) do
    with {:ok, block} <- frontmatter(path) do
      name = field(block, "name")
      desc = field(block, "description")

      cond do
        name == nil ->
          "missing `name`"

        not Regex.match?(~r/^[a-z0-9][a-z0-9-]*$/, name) ->
          "invalid `name`: #{inspect(name)}"

        name != slug ->
          "`name` #{inspect(name)} does not match slug #{inspect(slug)}"

        desc == nil ->
          "missing `description`"

        String.length(desc) < 40 ->
          "description too short to select on: #{inspect(desc)}"

        MapSet.member?(existing_descriptions, desc) ->
          "description duplicates an already-registered agent"

        MapSet.member?(duplicate_within_candidates, desc) ->
          "description duplicates another currently-unregistered agent"

        true ->
          nil
      end
    else
      :error -> "no parseable YAML frontmatter"
    end
  end

  defp existing_descriptions(root, registered_slugs) do
    registered_slugs
    |> Enum.map(fn slug -> Path.join([root, @claude_agents_dir, "#{slug}.md"]) end)
    |> Enum.map(&description/1)
    |> Enum.reject(&is_nil/1)
    |> MapSet.new()
  end

  defp create_symlink!(root, slug, target_path) do
    link_path = Path.join([root, @claude_agents_dir, "#{slug}.md"])
    relative_target = relative_path(target_path, Path.dirname(link_path))

    File.ln_s!(relative_target, link_path)
    Mix.shell().info("  linked #{slug}")
  end

  # Elixir's Path.relative_to/2 only strips a common prefix — it never
  # inserts `../` segments — so it can't produce a working symlink target
  # when the two paths diverge above their common ancestor (which is always
  # the case here: .claude/agents/ and .aiad/agents/ only share the repo
  # root). Walk both absolute, expanded paths and build the `../` climb by
  # hand instead.
  defp relative_path(target, from_dir) do
    target_parts = target |> Path.expand() |> Path.split()
    from_parts = from_dir |> Path.expand() |> Path.split()

    common_len =
      Enum.zip(target_parts, from_parts)
      |> Enum.take_while(fn {a, b} -> a == b end)
      |> length()

    ups = List.duplicate("..", length(from_parts) - common_len)
    downs = Enum.drop(target_parts, common_len)

    Path.join(ups ++ downs)
  end
end
