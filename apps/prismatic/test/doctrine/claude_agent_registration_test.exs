defmodule Doctrine.ClaudeAgentRegistrationTest do
  @moduledoc """
  Regression tests for issue #1913 — every agent exposed under `.claude/agents/`
  must carry YAML frontmatter, or Claude Code will not register it as a
  subagent type and multi-agent orchestration silently stops working.

  Doctrine: DX + NMND — a capability that reports itself as present while being
  structurally incapable of running is a placeholder implementation.

  Pre-fix: commit `18f9a8eaf7` (2026-02-19) replaced 167 real agent files with
  symlinks into `.aiad/agents/*.agent.md`. The replaced files carried
  frontmatter whose own comment read
  `# CLAUDE CODE COMPATIBILITY (Required for @ menu registration)`; the `.aiad`
  polyglot format never had any. Claude Code registers a subagent only from a
  leading `---\\nname:\\ndescription:\\n---` block, so 182 of 183 agents became
  invisible and the `ORCHESTRATION_FANOUT` contract in 45 skills could never
  execute. Nothing errored — the skills still loaded and `registry.jsonl` still
  listed 546 agents.

  Post-fix: every `.claude/agents/**/*.md` entry resolves, parses, and carries a
  usable `name` + `description`. Descriptions must also be distinct: they are
  the entire selection signal, and 119/166 of the pre-regression ones were the
  identical string "Domain Expertise - Specialized knowledge with tactical
  autonomy", which no selector can act on.
  """

  use ExUnit.Case, async: true

  @agents_dir Path.expand("../../../../.claude/agents", __DIR__)

  # Uppercase entries under .claude/agents/ are documentation and guides, not
  # agent definitions, and are not expected to register.
  defp agent_files do
    @agents_dir
    |> Path.join("**/*.md")
    |> Path.wildcard(match_dot: false)
    |> Enum.reject(&(Path.basename(&1) =~ ~r/^[A-Z0-9_]+\.md$/))
  end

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

  test "the agents directory is populated" do
    assert length(agent_files()) > 100,
           "expected the .claude/agents/ tree to hold the platform agent set"
  end

  test "every agent entry resolves (no broken symlinks)" do
    broken =
      Enum.reject(agent_files(), &File.exists?/1)

    assert broken == [],
           "broken agent symlinks (Claude Code cannot register these):\n" <>
             Enum.map_join(broken, "\n", &"  #{Path.relative_to(&1, @agents_dir)}")
  end

  test "every agent carries parseable YAML frontmatter" do
    missing =
      agent_files()
      |> Enum.filter(&File.exists?/1)
      |> Enum.reject(&match?({:ok, _}, frontmatter(&1)))

    assert missing == [],
           "agents without YAML frontmatter are NOT registered by Claude Code:\n" <>
             Enum.map_join(missing, "\n", &"  #{Path.relative_to(&1, @agents_dir)}")
  end

  test "every agent declares a name and a substantive description" do
    bad =
      for path <- agent_files(),
          File.exists?(path),
          {:ok, block} <- [frontmatter(path)],
          reason = registration_defect(block),
          reason != nil do
        "  #{Path.relative_to(path, @agents_dir)}: #{reason}"
      end

    assert bad == [], "agent frontmatter defects:\n" <> Enum.join(bad, "\n")
  end

  test "every agent's frontmatter name matches its definition filename" do
    # The pre-regression tree already carried one violation of this
    # (`devops-operations-engineer.md` declared `name: Run`), which a purely
    # structural frontmatter check would happily preserve. Registry lookups and
    # `subagent_type` routing both key off the slug, so they must agree.
    mismatched =
      for path <- agent_files(),
          File.exists?(path),
          {:ok, block} <- [frontmatter(path)],
          name = field(block, "name"),
          name != nil,
          slug = path |> Path.expand() |> File.read_link() |> definition_slug(path),
          name != slug do
        "  #{Path.relative_to(path, @agents_dir)}: name=#{inspect(name)} slug=#{inspect(slug)}"
      end

    assert mismatched == [],
           "frontmatter `name` must equal the agent definition slug:\n" <>
             Enum.join(mismatched, "\n")
  end

  defp definition_slug({:ok, target}, _path),
    do: target |> Path.basename() |> String.replace_suffix(".agent.md", "")

  defp definition_slug(_not_a_link, path),
    do: path |> Path.basename() |> String.replace_suffix(".md", "")

  test "descriptions are distinct enough to drive agent selection" do
    descriptions =
      for path <- agent_files(),
          File.exists?(path),
          {:ok, block} <- [frontmatter(path)],
          desc = field(block, "description"),
          desc != nil,
          do: desc

    duplicates =
      descriptions
      |> Enum.frequencies()
      |> Enum.filter(fn {_desc, count} -> count > 1 end)

    assert duplicates == [],
           "identical descriptions give the selection algorithm no signal:\n" <>
             Enum.map_join(duplicates, "\n", fn {desc, n} ->
               "  [#{n}x] #{String.slice(desc, 0, 90)}"
             end)
  end

  defp registration_defect(block) do
    name = field(block, "name")
    desc = field(block, "description")

    cond do
      name == nil -> "missing `name`"
      not Regex.match?(~r/^[a-z0-9][a-z0-9-]*$/, name) -> "invalid `name`: #{inspect(name)}"
      desc == nil -> "missing `description`"
      String.length(desc) < 40 -> "description too short to select on: #{inspect(desc)}"
      true -> nil
    end
  end
end
