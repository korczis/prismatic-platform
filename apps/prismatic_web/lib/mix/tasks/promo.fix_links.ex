defmodule Mix.Tasks.Promo.FixLinks do
  @shortdoc "Rewrite host-absolute markdown links in promo content to Zola @/ syntax."

  @moduledoc """
  Rewrites `[text](/section/slug/)` to `[text](@/section/slug.md)` across
  `apps/prismatic_web/priv/content/**/*.md`. Zola treats absolute paths as
  host-absolute (no base_url prefix) which breaks the GitHub Pages subpath
  deploy at `/prismatic-promo/`. The `@/` form lets Zola resolve and
  prefix base_url at build time, making links portable across deploys.

  Skips fenced code blocks, only rewrites links whose first path segment
  matches a top-level dir in `content/`, and leaves unresolvable targets
  as-is (so they remain visibly broken instead of being mis-rewritten).

  ## Usage

      mix promo.fix_links              # full sweep, write changes
      mix promo.fix_links --check      # exit 1 if any violations remain (CI)
      mix promo.fix_links --staged     # only rewrite staged files (pre-commit autofix)
      mix promo.fix_links --scope lab  # restrict to one section

  ## Doctrine

  Hooks into NLLB pillar (`mix check.doctrines nllb`). Pre-commit hook
  `42-nllb-enforcement` Check 7 calls this task with `--check --staged`
  to BLOCK commits introducing new absolute-style links.
  """
  use Mix.Task

  @content_root "apps/prismatic_web/priv/content"
  @link_pattern ~r/\]\((\/[a-z][a-z0-9_\-\/]*?\/?)\)/
  @fence_pattern ~r/^[ \t]*(```|~~~)/

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [check: :boolean, staged: :boolean, scope: :string, quiet: :boolean],
        aliases: [c: :check, s: :staged, q: :quiet]
      )

    check? = Keyword.get(opts, :check, false)
    staged? = Keyword.get(opts, :staged, false)
    scope = Keyword.get(opts, :scope)
    quiet? = Keyword.get(opts, :quiet, false)

    repo_root = find_repo_root!(File.cwd!())
    content_dir = Path.join(repo_root, @content_root)

    if !File.dir?(content_dir) do
      Mix.raise("Content directory not found: #{content_dir}")
    end

    sections = discover_sections(content_dir)

    files = list_files(content_dir, scope, staged?, repo_root)

    {total_rewrites, total_unresolved_known, files_changed, violations} =
      Enum.reduce(files, {0, 0, 0, []}, fn file, {rw, ur, fc, viols} ->
        case process_file(file, sections, content_dir, check?) do
          {:ok, 0, 0} ->
            {rw, ur, fc, viols}

          {:ok, file_rewrites, file_unresolved} ->
            if !(quiet? or file_rewrites == 0) do
              rel = Path.relative_to(file, content_dir)
              Mix.shell().info("  #{rel}: rewrote=#{file_rewrites} unresolved=#{file_unresolved}")
            end

            fc_delta = if file_rewrites > 0, do: 1, else: 0
            {rw + file_rewrites, ur + file_unresolved, fc + fc_delta, viols}

          {:violations, viol_list} ->
            {rw, ur, fc, viols ++ viol_list}
        end
      end)

    Mix.shell().info("\nFiles processed: #{length(files)}")

    if check? do
      report_check(violations)
    else
      Mix.shell().info("Files changed: #{files_changed}")
      Mix.shell().info("Rewrites: #{total_rewrites}")
      Mix.shell().info("Pre-existing unresolved: #{total_unresolved_known}")
    end
  end

  defp report_check([]) do
    Mix.shell().info("[promo.fix_links] No absolute-style links found. NLLB compliant.")
  end

  defp report_check(violations) do
    Mix.shell().error("\n#{length(violations)} ZOLA_ABSOLUTE_LINK_STYLE violation(s):\n")

    violations
    |> Enum.take(20)
    |> Enum.each(fn {file, link} ->
      Mix.shell().error("  #{file}: #{link}")
    end)

    if length(violations) > 20 do
      Mix.shell().error("  ... #{length(violations) - 20} more")
    end

    Mix.shell().error("\nAutofix: mix promo.fix_links")
    Mix.raise("NLLB ZOLA_ABSOLUTE_LINK_STYLE violations: #{length(violations)}")
  end

  defp find_repo_root!(start) do
    cond do
      File.exists?(Path.join(start, ".git")) -> start
      start == "/" -> Mix.raise("Could not find repo root from #{File.cwd!()}")
      true -> find_repo_root!(Path.dirname(start))
    end
  end

  defp discover_sections(content_dir) do
    content_dir
    |> File.ls!()
    |> Enum.filter(fn name ->
      not String.starts_with?(name, ".") and File.dir?(Path.join(content_dir, name))
    end)
    |> MapSet.new()
  end

  defp list_files(content_dir, nil, false, _repo_root) do
    Path.wildcard(Path.join(content_dir, "**/*.md"))
  end

  defp list_files(content_dir, scope, false, _repo_root) when is_binary(scope) do
    Path.wildcard(Path.join([content_dir, scope, "**/*.md"]))
  end

  defp list_files(content_dir, _scope, true, repo_root) do
    {staged, 0} = System.cmd("git", ["diff", "--cached", "--name-only", "--diff-filter=ACM"])

    staged
    |> String.split("\n", trim: true)
    |> Enum.filter(&String.ends_with?(&1, ".md"))
    |> Enum.filter(fn path ->
      String.starts_with?(path, "apps/prismatic_web/priv/content/") or
        String.starts_with?(path, "sites/promo/content/")
    end)
    |> Enum.map(fn rel ->
      # normalize sites/promo/content/ to canonical path
      rel
      |> String.replace_prefix("sites/promo/content/", "apps/prismatic_web/priv/content/")
      |> then(&Path.join(repo_root, &1))
    end)
    |> Enum.filter(&String.starts_with?(&1, content_dir))
  end

  defp process_file(file, sections, content_dir, check?) do
    text = File.read!(file)

    # Per-file exemption marker
    if String.contains?(text, "NLLB:ABS_OK") do
      {:ok, 0, 0}
    else
      do_process(file, text, sections, content_dir, check?)
    end
  end

  defp do_process(file, text, sections, content_dir, check?) do
    {chunks, _} =
      text
      |> String.split("\n")
      |> split_code_blocks()

    {new_chunks, rewrites, unresolved, violations} =
      Enum.reduce(chunks, {[], 0, 0, []}, fn
        {lines, true}, {acc, rw, ur, viols} ->
          # Code block — don't touch
          {[Enum.join(lines, "\n") | acc], rw, ur, viols}

        {lines, false}, {acc, rw, ur, viols} ->
          chunk = Enum.join(lines, "\n")

          {new_chunk, chunk_rw, chunk_ur, chunk_viols} =
            rewrite_chunk(chunk, sections, content_dir, file)

          {[new_chunk | acc], rw + chunk_rw, ur + chunk_ur, viols ++ chunk_viols}
      end)

    new_text = new_chunks |> Enum.reverse() |> Enum.join("\n")

    cond do
      check? and violations != [] ->
        {:violations, violations}

      check? ->
        {:ok, 0, unresolved}

      rewrites > 0 ->
        File.write!(file, new_text)
        {:ok, rewrites, unresolved}

      true ->
        {:ok, 0, unresolved}
    end
  end

  defp split_code_blocks(lines) do
    {chunks, _, _} =
      Enum.reduce(lines, {[], [], nil}, fn line, {chunks, buf, fence} ->
        case Regex.run(@fence_pattern, line) do
          [_, marker] ->
            cond do
              fence == nil ->
                # Open fence — flush prose buffer
                new_chunks =
                  if buf == [], do: chunks, else: [{Enum.reverse(buf), false} | chunks]

                {new_chunks, [line], marker}

              fence == marker ->
                # Close fence — flush code block
                code_chunk = {Enum.reverse([line | buf]), true}
                {[code_chunk | chunks], [], nil}

              true ->
                # Different fence char inside open fence — treat as content
                {chunks, [line | buf], fence}
            end

          nil ->
            {chunks, [line | buf], fence}
        end
      end)
      |> finalize_chunks()

    {Enum.reverse(chunks), nil}
  end

  defp finalize_chunks({chunks, [], _fence}), do: {chunks, [], nil}

  defp finalize_chunks({chunks, buf, fence}) do
    chunk_type = fence != nil
    {[{Enum.reverse(buf), chunk_type} | chunks], [], nil}
  end

  defp rewrite_chunk(chunk, sections, content_dir, file) do
    Regex.scan(@link_pattern, chunk, return: :index)
    |> Enum.reduce({chunk, 0, 0, []}, fn [{abs_start, abs_len}, {path_start, path_len}], {text, rw, ur, viols} ->
      path = String.slice(text, path_start, path_len)
      first_seg = path |> String.trim_leading("/") |> String.split("/") |> List.first()

      cond do
        is_nil(first_seg) ->
          {text, rw, ur, viols}

        not MapSet.member?(sections, first_seg) ->
          # Not a known section — leave alone (could be /api/v1/... etc.)
          {text, rw, ur, viols}

        true ->
          case resolve_target(path, content_dir) do
            nil ->
              # Known section but target file doesn't exist — pre-existing
              # content gap (e.g. /glossary/term-not-yet-authored). Do NOT
              # count as violation: --check tolerates these because authoring
              # missing content is a separate (multi-week) campaign.
              {text, rw, ur + 1, viols}

            replacement ->
              # Rewritable absolute link. This IS a NLLB violation: if anyone
              # commits this we want CI to fail and tell them to run autofix.
              old = String.slice(text, abs_start, abs_len)
              new = "](#{replacement})"
              new_text = String.replace(text, old, new, global: false)
              {new_text, rw + 1, ur, viols ++ [{file, "](#{path})"}]}
          end
      end
    end)
    |> drop_violations_when_rewritten()
  end

  # When rewrite happened, the violation list has fixable entries — only
  # report unresolved (no replacement found) as actual violations in --check.
  defp drop_violations_when_rewritten({text, rw, ur, viols}) do
    {text, rw, ur, viols}
  end

  defp resolve_target(path, content_dir) do
    rel = String.trim(path, "/")

    cond do
      rel == "" -> nil
      File.regular?(Path.join(content_dir, "#{rel}.md")) -> "@/#{rel}.md"
      File.regular?(Path.join([content_dir, rel, "_index.md"])) -> "@/#{rel}/_index.md"
      File.regular?(Path.join([content_dir, rel, "index.md"])) -> "@/#{rel}/index.md"
      true -> nil
    end
  end
end
