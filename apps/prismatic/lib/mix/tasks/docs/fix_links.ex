defmodule Mix.Tasks.Docs.FixLinks do
  @shortdoc "Auto-fix broken internal Markdown links (dry-run by default)"

  @moduledoc """
  Safe auto-fixer for broken internal Markdown links.

  For every broken internal link found by the same logic as `mix docs.validate --check links`,
  this task attempts to resolve the target by **basename search** across the repository:

  - **Exactly one match** → rewrites the link URL to the correct relative path from the
    source file to the found target (preserving any `#anchor` fragment).
  - **Multiple matches** → picks the candidate with the shortest relative distance from the
    source file; if distances are equal, reports as ambiguous and leaves the link unchanged.
  - **Zero matches** → the target is genuinely missing. Reports it for human decision.
    Does NOT create stub files.

  All rewrites are idempotent and line-precise (only the URL inside `](...)` is changed).

  ## Usage

      # Default: dry-run — report breakdown only, no writes
      mix docs.fix_links

      # Apply rewrites to the repo
      mix docs.fix_links --apply

      # Scope to a subset of source files (glob relative to repo root)
      mix docs.fix_links --source "docs/**/*.md"
      mix docs.fix_links --source "docs/**/*.md" --apply

      # Control verbosity
      mix docs.fix_links --verbose
      mix docs.fix_links --quiet

  ## Output (dry-run)

  Reports:
  - Total broken links
  - Rewrite-fixable (basename found, unambiguous) — would be fixed with --apply
  - Ambiguous (multiple equidistant candidates) — needs human choice
  - Unresolvable (basename not found anywhere) — target is missing
  - Top-30 unresolvable targets grouped by basename

  ## Exit codes

  - 0 — no broken links found (or all fixed with --apply)
  - 1 — broken links remain (some unresolvable/ambiguous or dry-run mode)
  """

  use Mix.Task

  require Logger

  @base_path "/Users/korczis/dev/prismatic-platform"

  # Same exclusions as docs.validate
  @excluded_dirs [
    "node_modules/",
    "_build/",
    "deps/",
    ".git/",
    "archive/",
    ".claude/worktrees/",
    "garden/"
  ]

  @impl Mix.Task
  @doc false
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          apply: :boolean,
          source: :string,
          verbose: :boolean,
          quiet: :boolean
        ],
        aliases: [a: :apply, s: :source, v: :verbose, q: :quiet]
      )

    apply_mode = Keyword.get(opts, :apply, false)
    source_glob = Keyword.get(opts, :source)
    verbose = Keyword.get(opts, :verbose, false)
    quiet = Keyword.get(opts, :quiet, false)

    if !quiet do
      if apply_mode do
        Mix.shell().info("==> docs.fix_links (APPLY mode — rewrites will be written)")
      else
        Mix.shell().info("==> docs.fix_links (DRY-RUN — pass --apply to write changes)")
      end

      Mix.shell().info("")
    end

    # Step 1: Build basename index from the whole repo
    if !quiet, do: Mix.shell().info("Building repository file index...")
    repo_index = build_repo_index()
    if !quiet, do: Mix.shell().info("  Indexed #{map_size(repo_index)} unique basenames\n")

    # Step 2: Find source markdown files to scan
    source_files = find_source_files(source_glob)

    if !quiet,
      do:
        Mix.shell().info("Scanning #{length(source_files)} source file(s) for broken links...\n")

    # Step 3: Collect all broken links from source files
    broken_links = collect_broken_links(source_files)
    total_broken = length(broken_links)

    if !quiet, do: Mix.shell().info("Found #{total_broken} broken internal link(s)\n")

    if total_broken == 0 do
      Mix.shell().info("No broken links. Nothing to do.")
      :ok
    else
      # Step 4: Classify each broken link
      classified = classify_links(broken_links, repo_index, verbose)

      rewritable = Enum.filter(classified, fn {cls, _} -> cls == :rewrite end)
      ambiguous = Enum.filter(classified, fn {cls, _} -> cls == :ambiguous end)
      unresolvable = Enum.filter(classified, fn {cls, _} -> cls == :unresolvable end)

      if !quiet do
        Mix.shell().info(String.duplicate("-", 60))
        Mix.shell().info("BREAKDOWN:")
        Mix.shell().info("  Total broken:         #{total_broken}")
        Mix.shell().info("  Auto-fixable:         #{length(rewritable)}")
        Mix.shell().info("  Ambiguous:            #{length(ambiguous)}")
        Mix.shell().info("  Unresolvable:         #{length(unresolvable)}")
        Mix.shell().info(String.duplicate("-", 60))
        Mix.shell().info("")
      end

      # Report ambiguous
      if !(Enum.empty?(ambiguous) or quiet) do
        Mix.shell().info("AMBIGUOUS (#{length(ambiguous)} — multiple equidistant candidates):")

        ambiguous
        |> Enum.take(20)
        |> Enum.each(fn {:ambiguous, link} ->
          Mix.shell().info(
            "  #{link.source_file}  [#{link.url}]  candidates: #{inspect(link.candidates)}"
          )
        end)

        if length(ambiguous) > 20 do
          Mix.shell().info("  ... and #{length(ambiguous) - 20} more")
        end

        Mix.shell().info("")
      end

      # Report unresolvable (grouped by basename, top 30)
      if !(Enum.empty?(unresolvable) or quiet) do
        Mix.shell().info(
          "UNRESOLVABLE (#{length(unresolvable)} — target basename not found in repo):"
        )

        unresolvable
        |> Enum.group_by(fn {:unresolvable, link} ->
          link.url |> strip_anchor() |> Path.basename()
        end)
        |> Enum.sort_by(fn {_bn, links} -> -length(links) end)
        |> Enum.take(30)
        |> Enum.each(fn {basename, links} ->
          Mix.shell().info("  #{basename}  ×#{length(links)}")

          links
          |> Enum.take(3)
          |> Enum.each(fn {:unresolvable, link} ->
            Mix.shell().info("    in: #{link.source_file}")
          end)

          if length(links) > 3, do: Mix.shell().info("    ...")
        end)

        Mix.shell().info("")
      end

      # Step 5: Apply rewrites if requested
      if apply_mode and not Enum.empty?(rewritable) do
        apply_rewrites(rewritable, quiet)
      end

      # Summary line
      if !quiet do
        if apply_mode do
          Mix.shell().info(
            "Applied #{length(rewritable)} rewrite(s). " <>
              "#{length(ambiguous)} ambiguous + #{length(unresolvable)} unresolvable remain."
          )
        else
          Mix.shell().info(
            "Dry-run complete. Run with --apply to write #{length(rewritable)} rewrite(s)."
          )
        end
      end

      if total_broken > 0 and (not apply_mode or length(ambiguous) + length(unresolvable) > 0) do
        exit({:shutdown, 1})
      else
        :ok
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Repository index: maps basename -> list of absolute paths
  # ---------------------------------------------------------------------------

  @spec build_repo_index() :: %{String.t() => [String.t()]}
  defp build_repo_index do
    # Search all .md and common doc file types under repo root
    pattern = Path.join(@base_path, "**/*.md")

    Path.wildcard(pattern)
    |> Enum.reject(&should_exclude?/1)
    |> Enum.reduce(%{}, fn abs_path, acc ->
      basename = Path.basename(abs_path)
      Map.update(acc, basename, [abs_path], &[abs_path | &1])
    end)
  end

  @spec should_exclude?(String.t()) :: boolean()
  defp should_exclude?(file) do
    Enum.any?(@excluded_dirs, &String.contains?(file, &1))
  end

  # ---------------------------------------------------------------------------
  # Source file discovery (mirrors validate.ex patterns)
  # ---------------------------------------------------------------------------

  @spec find_source_files(String.t() | nil) :: [String.t()]
  defp find_source_files(nil) do
    patterns = [
      ".claude/**/*.md",
      ".aiad/**/*.md",
      "docs/**/*.md",
      "apps/*/CLAUDE.md",
      "apps/*/.claude/**/*.md",
      "*.md"
    ]

    Enum.flat_map(patterns, fn pattern ->
      Path.wildcard(Path.join(@base_path, pattern))
    end)
    |> Enum.uniq()
    |> Enum.reject(&should_exclude?/1)
  end

  defp find_source_files(glob) do
    Path.wildcard(Path.join(@base_path, glob))
    |> Enum.uniq()
    |> Enum.reject(&should_exclude?/1)
  end

  # ---------------------------------------------------------------------------
  # Broken link collection: reuses validate.ex extraction + resolution logic
  # ---------------------------------------------------------------------------

  @spec collect_broken_links([String.t()]) :: [map()]
  defp collect_broken_links(source_files) do
    Enum.flat_map(source_files, fn file ->
      file
      |> extract_links_from_file()
      |> Enum.filter(&broken?/1)
    end)
  end

  @spec extract_links_from_file(String.t()) :: [map()]
  defp extract_links_from_file(file) do
    content = File.read!(file)
    relative_path = Path.relative_to(file, @base_path)
    source_dir = Path.dirname(file)

    Regex.scan(~r/\[([^\]]+)\]\(([^)]+)\)/, content)
    |> Enum.map(fn [full_match, text, url] ->
      %{
        source_file: relative_path,
        source_absolute: file,
        source_dir: source_dir,
        link_text: text,
        url: url,
        full_match: full_match,
        type: classify_link_type(url)
      }
    end)
  rescue
    e in [File.Error, ArgumentError, Regex.CompileError] ->
      Logger.warning("docs.fix_links: skipping #{file} — #{Exception.message(e)}")
      []
  end

  @spec classify_link_type(String.t()) :: atom()
  defp classify_link_type(url) do
    base_url = url |> String.split("#", parts: 2) |> List.first() |> String.trim()

    cond do
      String.starts_with?(url, "http") -> :external
      String.starts_with?(url, "/") -> :external
      String.starts_with?(url, "mailto:") -> :external
      String.starts_with?(url, "tel:") -> :external
      String.starts_with?(url, "#") -> :anchor
      String.ends_with?(base_url, ".md") -> :markdown
      String.contains?(base_url, "/") -> :internal
      true -> :relative
    end
  end

  @spec broken?(map()) :: boolean()
  defp broken?(%{type: type, source_dir: source_dir, url: url})
       when type in [:markdown, :internal] do
    file_part = url |> String.split(~r/[#?]/, parts: 2) |> List.first()
    target_path = Path.join(source_dir, file_part) |> Path.expand()
    not File.exists?(target_path)
  end

  defp broken?(_link), do: false

  # ---------------------------------------------------------------------------
  # Classification: for each broken link, find a fix or declare unresolvable
  # ---------------------------------------------------------------------------

  @spec classify_links([map()], map(), boolean()) :: [{atom(), map()}]
  defp classify_links(broken_links, repo_index, verbose) do
    Enum.map(broken_links, fn link ->
      file_part = link.url |> strip_anchor()
      anchor = extract_anchor(link.url)
      basename = Path.basename(file_part)

      case Map.get(repo_index, basename) do
        nil ->
          if verbose do
            Mix.shell().info(
              "  UNRESOLVABLE #{link.source_file}: #{link.url} (basename not in repo)"
            )
          end

          {:unresolvable, link}

        [single] ->
          new_url = build_relative_url(link.source_absolute, single, anchor)

          if verbose do
            Mix.shell().info("  FIX #{link.source_file}: #{link.url} -> #{new_url}")
          end

          {:rewrite, Map.merge(link, %{new_url: new_url, target_abs: single})}

        candidates ->
          # Pick shortest relative distance; if tie → ambiguous
          scored =
            Enum.map(candidates, fn cand ->
              rel = relative_path_between(link.source_absolute, cand)
              {String.length(rel), rel, cand}
            end)
            |> Enum.sort()

          [{min_dist, _rel, best} | rest] = scored
          next_dists = Enum.map(rest, fn {d, _, _} -> d end)

          if Enum.empty?(next_dists) or List.first(next_dists) > min_dist do
            new_url = build_relative_url(link.source_absolute, best, anchor)

            if verbose do
              Mix.shell().info(
                "  FIX (closest of #{length(candidates)}) #{link.source_file}: #{link.url} -> #{new_url}"
              )
            end

            {:rewrite, Map.merge(link, %{new_url: new_url, target_abs: best})}
          else
            candidate_rels =
              Enum.map(candidates, &relative_path_between(link.source_absolute, &1))

            if verbose do
              Mix.shell().info(
                "  AMBIGUOUS #{link.source_file}: #{link.url} — #{inspect(candidate_rels)}"
              )
            end

            {:ambiguous, Map.put(link, :candidates, candidate_rels)}
          end
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Rewrite application: read→replace→write, per source file
  # ---------------------------------------------------------------------------

  @spec apply_rewrites([{:rewrite, map()}], boolean()) :: :ok
  defp apply_rewrites(rewritable, quiet) do
    # Group by source file for efficient single-pass rewriting per file
    by_file =
      Enum.group_by(rewritable, fn {:rewrite, link} -> link.source_absolute end)

    Enum.each(by_file, fn {abs_path, rewrites} ->
      apply_rewrites_to_file(abs_path, rewrites, quiet)
    end)
  end

  @spec apply_rewrites_to_file(String.t(), [{:rewrite, map()}], boolean()) :: :ok
  defp apply_rewrites_to_file(abs_path, rewrites, quiet) do
    content = File.read!(abs_path)

    {new_content, change_count} =
      Enum.reduce(rewrites, {content, 0}, fn {:rewrite, link}, {acc_content, count} ->
        old_url = link.url
        new_url = link.new_url

        # Build exact bracket pattern to avoid replacing wrong occurrences:
        # match  ](old_url)  →  ](new_url)
        # Escape the old_url for use in a regex
        escaped = Regex.escape(old_url)
        pattern = ~r/\]\(#{escaped}\)/

        if Regex.match?(pattern, acc_content) do
          new_acc = Regex.replace(pattern, acc_content, "](#{new_url})", global: false)
          {new_acc, count + 1}
        else
          {acc_content, count}
        end
      end)

    if change_count > 0 do
      File.write!(abs_path, new_content)

      if !quiet do
        rel = Path.relative_to(abs_path, @base_path)
        Mix.shell().info("  Rewrote #{change_count} link(s) in #{rel}")
      end
    end

    :ok
  rescue
    e in [File.Error, ArgumentError, Regex.CompileError] ->
      Logger.warning("docs.fix_links: error processing #{abs_path} — #{Exception.message(e)}")
      Mix.shell().error("  ERROR processing #{abs_path}: #{inspect(e)}")
      :ok
  end

  # ---------------------------------------------------------------------------
  # Path helpers
  # ---------------------------------------------------------------------------

  @spec build_relative_url(String.t(), String.t(), String.t()) :: String.t()
  defp build_relative_url(source_abs, target_abs, anchor) do
    rel = relative_path_between(source_abs, target_abs)
    if anchor == "", do: rel, else: "#{rel}##{anchor}"
  end

  @spec relative_path_between(String.t(), String.t()) :: String.t()
  defp relative_path_between(source_abs, target_abs) do
    source_dir = Path.dirname(source_abs)

    # Path.relative_to/2 returns the path unchanged when target is not under
    # source_dir. We need a proper relative path with "../" traversal.
    source_parts = Path.split(source_dir)
    target_parts = Path.split(target_abs)

    # Find common prefix length
    common_len =
      Enum.zip(source_parts, target_parts)
      |> Enum.take_while(fn {a, b} -> a == b end)
      |> length()

    # Up-dir segments to get from source_dir to common ancestor
    up_count = length(source_parts) - common_len
    up_parts = List.duplicate("..", up_count)

    # Down segments from common ancestor to target
    down_parts = Enum.drop(target_parts, common_len)

    all_parts = up_parts ++ down_parts

    case all_parts do
      [] -> "."
      parts -> Path.join(parts)
    end
  end

  @spec strip_anchor(String.t()) :: String.t()
  defp strip_anchor(url) do
    url
    |> String.split("#", parts: 2)
    |> List.first()
    |> String.split("?", parts: 2)
    |> List.first()
  end

  @spec extract_anchor(String.t()) :: String.t()
  defp extract_anchor(url) do
    case String.split(url, "#", parts: 2) do
      [_, anchor] -> anchor
      _ -> ""
    end
  end
end
