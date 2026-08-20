defmodule Mix.Tasks.Aiad.Agents.ExtractFrontmatter do
  @shortdoc "Prepend top-level frontmatter to .agent.md files, extracted from embedded specs"

  @moduledoc """
  Backfills a parseable `---\\nname: ...\\ndescription: ...\\n---` header for
  canonical agents under `.aiad/agents/**/<slug>.agent.md` that lack one.

  Background: `mix aiad.agents.sync_symlinks` found that 380 of 552 canonical
  agents have no top-level frontmatter, so they can never pass
  `apps/prismatic/test/doctrine/claude_agent_registration_test.exs` and are
  invisible to Claude Code's subagent picker even after a symlink is
  created. A sample audit of those 380 files found that every one has real,
  structured `id` / `name` / `description` content, just embedded in a
  body-level spec block instead of top-level YAML frontmatter, in one of a
  few observed shapes:

    * fenced ` ```agent-spec yaml ` block with `id:` / `name:` /
      `description:` as top-level keys inside the fence
    * fenced ` ```yaml ` or ` ```agent-spec ` block wrapping the same keys
      one level under an `agent-spec:` map key
    * a single inline-backtick line collapsing the same keys onto one line
      (` `agent-spec yaml id: "..." name: "..." description: | ...` `)

  This task extracts `id` / `name` / `description` from whichever shape is
  present, validates them against the same contract
  `sync_symlinks.ex`/`claude_agent_registration_test.exs` check (slug-shaped
  `name` matching the file's own filename, `description` >= 40 chars),
  and — in apply mode only — prepends a minimal frontmatter header to the
  top of the file. The existing body (doctrine boilerplate, spec block,
  everything) is left byte-for-byte unchanged below the new header; this is
  purely additive.

  Files whose extracted fields fail validation (no extractable spec, `id`/
  `name` not slug-shaped, description too short, ...) are reported and left
  untouched — fixing their content is a separate, per-agent task.

  ## Usage

      # Report what would be prepended, change nothing
      mix aiad.agents.extract_frontmatter --check

      # Prepend frontmatter to every fixable file
      mix aiad.agents.extract_frontmatter

      # Operate on a single file
      mix aiad.agents.extract_frontmatter --check --root /path/to/one-file.agent.md

      # Operate on a different root directory (used by the test suite
      # against a fixture tree, and safe to point at any directory of
      # *.agent.md files)
      mix aiad.agents.extract_frontmatter --check --root /path/to/fixture
  """

  use Mix.Task

  @aiad_agents_dir ".aiad/agents"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} = OptionParser.parse(args, strict: [check: :boolean, root: :string])
    check_only? = Keyword.get(opts, :check, false)
    root = Keyword.get(opts, :root, File.cwd!())

    files = target_files(root)

    already_framed = Enum.filter(files, &has_frontmatter?/1)
    candidates = files -- already_framed

    {fixable, rejects} =
      Enum.reduce(candidates, {[], []}, fn path, {ok, bad} ->
        case extract(path) do
          {:ok, header} -> {[{path, header} | ok], bad}
          {:error, reason} -> {ok, [{path, reason} | bad]}
        end
      end)

    fixable = Enum.reverse(fixable)
    rejects = Enum.reverse(rejects)

    Mix.shell().info("Agent files scanned: #{length(files)}")
    Mix.shell().info("Already have top-level frontmatter: #{length(already_framed)}")
    Mix.shell().info("Missing frontmatter, extractable (fixable): #{length(fixable)}")
    Mix.shell().info("Missing frontmatter, NOT extractable (skipped): #{length(rejects)}")

    if rejects != [] do
      Mix.shell().info("\nSkipped (needs manual content work, not an extraction issue):")

      Enum.each(rejects, fn {path, reason} ->
        Mix.shell().info("  #{Path.basename(path)}: #{reason}")
      end)
    end

    cond do
      fixable == [] ->
        Mix.shell().info("\nNothing to prepend.")

      check_only? ->
        Mix.shell().info("\nWould prepend frontmatter to #{length(fixable)} file(s):")

        Enum.each(fixable, fn {path, header} ->
          Mix.shell().info("  #{Path.basename(path)}:")

          header
          |> String.trim_trailing()
          |> String.split("\n")
          |> Enum.each(&Mix.shell().info("    #{&1}"))
        end)

        Mix.raise("--check: #{length(fixable)} file(s) missing frontmatter")

      true ->
        Enum.each(fixable, fn {path, header} -> prepend!(path, header) end)
        Mix.shell().info("\nPrepended frontmatter to #{length(fixable)} file(s).")
    end
  end

  # Accepts either a directory (walked for **/*.agent.md, mirroring
  # sync_symlinks.ex's canonical_agents/1) or a single file path, so the
  # task and its tests can target one fixture file directly.
  defp target_files(root) do
    cond do
      File.regular?(root) ->
        [root]

      File.dir?(root) ->
        root
        |> Path.join(@aiad_agents_dir)
        |> maybe_join_agents_dir(root)
        |> Path.join("**/*.agent.md")
        |> Path.wildcard(match_dot: false)

      true ->
        []
    end
  end

  # `--root` may point directly at a fixture directory of *.agent.md files
  # (no .aiad/agents/ nesting) or at a repo root containing .aiad/agents/.
  # Prefer .aiad/agents/ if it exists; fall back to root itself.
  defp maybe_join_agents_dir(aiad_agents_path, root) do
    if File.dir?(aiad_agents_path), do: aiad_agents_path, else: root
  end

  defp has_frontmatter?(path) do
    case File.read(path) do
      {:ok, "---\n" <> _rest} -> true
      _ -> false
    end
  end

  defp slug_from_path(path) do
    path
    |> Path.basename()
    |> String.replace_suffix(".agent.md", "")
  end

  defp extract(path) do
    with {:ok, content} <- File.read(path),
         {:ok, spec_block} <- spec_block(content) do
      id = spec_field(spec_block, "id")
      name = spec_field(spec_block, "name")
      description = spec_field(spec_block, "description")

      slug = slug_from_path(path)

      cond do
        description == nil ->
          {:error, "no extractable `description`"}

        String.length(description) < 40 ->
          {:error, "description too short to select on: #{inspect(description)}"}

        true ->
          case resolve_name(name, id, slug) do
            {:ok, resolved_name} ->
              {:ok,
               "---\nname: #{resolved_name}\ndescription: #{quote_yaml_string(description)}\n---\n\n"}

            {:error, reason} ->
              {:error, reason}
          end
      end
    else
      :error -> {:error, "no extractable agent-spec block (id/name/description)"}
      {:error, reason} -> {:error, "could not read file: #{inspect(reason)}"}
    end
  end

  # `name` is preferred when it is already slug-shaped and matches the
  # file's own slug. Many files carry a human-readable `name` (e.g. "Git
  # Specialist") alongside a slug-shaped `id` (e.g. "git-specialist" or
  # "git-specialist.v1") — fall back to `id` (with any trailing `.vN`
  # stripped) in that case, exactly as the task calls for.
  defp resolve_name(name, id, slug) do
    cond do
      slug_shaped?(name) and name == slug ->
        {:ok, name}

      slug_shaped?(strip_version_suffix(id)) and strip_version_suffix(id) == slug ->
        {:ok, strip_version_suffix(id)}

      name == nil and id == nil ->
        {:error, "missing `name`/`id`"}

      true ->
        candidate = name || strip_version_suffix(id) || "(none)"
        {:error, "no `name`/`id` matches slug #{inspect(slug)} (found #{inspect(candidate)})"}
    end
  end

  defp strip_version_suffix(nil), do: nil
  defp strip_version_suffix(value), do: Regex.replace(~r/\.v\d+$/, value, "")

  defp slug_shaped?(nil), do: false
  defp slug_shaped?(value), do: Regex.match?(~r/^[a-z0-9][a-z0-9-]*$/, value)

  # Locates the embedded agent-spec block regardless of which of the
  # observed shapes it's written in, and returns its raw text for
  # line-based field extraction:
  #
  #   * fenced, e.g. ```agent-spec yaml / ```yaml / ```yaml agent-spec /
  #     ```agent-spec — any fence whose info string mentions "agent-spec"
  #     or "yaml"
  #   * inline single-backtick line starting with `agent-spec yaml`
  #
  # Returns {:ok, text} | :error.
  defp spec_block(content) do
    with :error <- fenced_spec_block(content) do
      inline_spec_block(content)
    end
  end

  defp fenced_spec_block(content) do
    case Regex.run(
           ~r/```[ \t]*(?:agent-spec[ \t]*yaml|yaml[ \t]*agent-spec|agent-spec|yaml)[ \t]*\n(.*?)\n```/s,
           content
         ) do
      [_, block] -> {:ok, block}
      _ -> :error
    end
  end

  defp inline_spec_block(content) do
    case Regex.run(~r/`agent-spec yaml (.+?)`/s, content) do
      [_, block] -> {:ok, block}
      _ -> :error
    end
  end

  # Hand-rolled key extraction, consistent with sync_symlinks.ex's
  # `field/2` — the embedded blocks are not always valid standalone YAML
  # (Shape B collapses an entire document onto one line with a folded `|`
  # scalar and no line breaks, which no YAML parser accepts), so a single
  # extraction strategy that works line-by-line across every shape is more
  # robust than dispatching per-shape to a real YAML library.
  #
  # Matches `key: value` at any indentation level (first match wins, same
  # as field/2), strips surrounding quotes, and handles the two ways a
  # description shows up:
  #   * inline on the `key:` line itself (quoted or bare)
  #   * a YAML folded/literal block scalar (`description: >` / `|`)
  #     followed by more-indented continuation lines
  #   * Shape B's single-line inline form, where `description: |` is
  #     immediately followed on the SAME line by prose text up to the next
  #     recognized top-level key (or end of block)
  defp spec_field(block, "description") do
    case Regex.run(~r/description:\s*(.*)$/m, block) do
      [_, rest] -> extract_description(block, rest)
      _ -> nil
    end
  end

  defp spec_field(block, key) do
    # Try a quoted value first (`key: "..."`) and stop at the closing
    # quote — this is the only reliable terminator on Shape B's
    # single-line blocks, where there is no newline to anchor `$` to and
    # a greedy-to-end-of-string match would swallow every key that
    # follows. Fall back to a `$`-anchored bare/unquoted value for the
    # normal (one-key-per-line) fenced-block shapes.
    case Regex.run(~r/^[ \t]*#{key}:\s*"(.*?)"/m, block) do
      [_, value] ->
        String.trim(value)

      nil ->
        case Regex.run(~r/^[ \t]*#{key}:\s*(.+?)\s*$/m, block) do
          [_, value] -> value |> String.trim() |> String.trim("\"")
          _ -> nil
        end
    end
  end

  @known_keys ~w(authority capabilities roles entrypoint inputs outputs dependencies
                 policies enforcement quality_gates mycelial_intelligence metadata
                 version tier classification category priority model responsibilities
                 tools integrations workflow id name)

  defp extract_description(block, rest) do
    trimmed = String.trim(rest)

    cond do
      trimmed in ["", ">", "|", ">-", "|-"] ->
        extract_multiline_description(block)

      # Shape B: single physical line, folded scalar marker immediately
      # followed by the prose on the same line, running until the next
      # recognized top-level key.
      String.starts_with?(trimmed, ">") or String.starts_with?(trimmed, "|") ->
        trimmed
        |> String.slice(1..-1//1)
        |> String.trim_leading()
        |> stop_at_next_key()
        |> String.trim()

      true ->
        trimmed
        |> String.trim("\"")
        |> String.trim()
        |> stop_at_next_key()
        |> String.trim()
    end
  end

  defp extract_multiline_description(block) do
    lines = String.split(block, "\n")

    idx =
      Enum.find_index(lines, fn line -> Regex.match?(~r/description:\s*[>|][-+]?\s*$/, line) end)

    case idx do
      nil ->
        nil

      idx ->
        lines
        |> Enum.drop(idx + 1)
        |> Enum.take_while(fn line ->
          String.trim(line) != "" and
            (String.starts_with?(line, "  ") or String.starts_with?(line, "\t"))
        end)
        |> Enum.map(&String.trim/1)
        |> Enum.join(" ")
        |> case do
          "" -> nil
          text -> text
        end
    end
  end

  # Shape B has no line breaks at all, so a folded description otherwise
  # runs to the end of the block. Truncate at the first subsequent
  # `<known_key>:` token to avoid swallowing the rest of the spec.
  defp stop_at_next_key(text) do
    pattern = "(?:" <> Enum.join(@known_keys, "|") <> "):"

    case Regex.split(~r/\s#{pattern}/, text, parts: 2) do
      [head | _] -> head
      _ -> text
    end
  end

  # The downstream parsers (`field/2` in both `sync_symlinks.ex` and
  # `claude_agent_registration_test.exs`) match a value with
  # `^key:\s*"?(.+?)"?\s*$` on a SINGLE LINE — they are not a real YAML
  # parser. Writing an extracted description in verbatim would silently
  # corrupt the frontmatter (and therefore keep the agent unregistered,
  # defeating this task's entire purpose) whenever the text contains a
  # literal newline (breaks the `$`-anchored match entirely) or an
  # unescaped `"` (breaks the optional quote-stripping). Always emit a
  # double-quoted, escaped, single-line value so the round trip is safe
  # regardless of what the source text contained.
  defp quote_yaml_string(text) do
    sanitized =
      text
      |> String.replace(~r/[\r\n]+/, " ")
      |> String.replace("\\", "\\\\")
      |> String.replace("\"", "\\\"")
      |> String.trim()

    "\"#{sanitized}\""
  end

  defp prepend!(path, header) do
    original = File.read!(path)
    File.write!(path, header <> original)
    Mix.shell().info("  prepended #{Path.basename(path)}")
  end
end
