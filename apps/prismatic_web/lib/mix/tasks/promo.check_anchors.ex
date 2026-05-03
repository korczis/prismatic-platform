defmodule Mix.Tasks.Promo.CheckAnchors do
  @shortdoc "Verify every markdown anchor link resolves to an existing heading."

  @moduledoc """
  Anchor-resolution gate for the Prismatic Zola promo site.

  Walks `apps/prismatic_web/priv/content/**/*.md`, skips fenced code blocks,
  and verifies that EVERY anchor link in three syntactic forms resolves to a
  real heading (or `{#explicit-id}`) in the target file.

  ## Forms checked

      [text](#anchor)                   intra-page
      [text](/section/slug/#anchor)     host-absolute permalink form
      [text](/section/slug#anchor)      same, no trailing slash
      [text](@/section/slug.md#anchor)  Zola @-form

  Relative `[text](other.md#anchor)` links and external `https://…#frag`
  refs are ignored — those classes belong to other gates.

  ## Why a separate task?

  `mix promo.fix_links` only handles the `@/path.md#anchor` class via its
  `:anchor_mismatch` pass. Track B (2026-05-02) discovered 331 broken
  anchors in the same-page (`#x`) and host-absolute (`/section/page/#x`)
  forms — neither covered by Zola 0.22.1's link-checker nor by
  fix_links. This task closes that gap permanently.

  ## Slugify

  Mirrors Zola 0.22.1's heading-slug algorithm:

    1. Strip inline markdown decoration (\\`code\\`, **bold**, *italic*, [text](url))
    2. Lowercase
    3. NFD-decompose + strip combining diacritics (Unicode-correct, NOT
       a Czech-only translit table — covers all Latin-script accents)
    4. Replace any run of non-alphanumerics with single `-`
    5. Trim leading/trailing `-`

  Explicit IDs declared via `## Heading {#explicit-id}` win over the
  slugified form.

  ## Usage

      mix promo.check_anchors                # report broken anchors, exit 0
      mix promo.check_anchors --check        # exit 1 if any broken (CI mode)
      mix promo.check_anchors --quiet        # only show summary line
      mix promo.check_anchors --scope lab    # restrict to one section
      mix promo.check_anchors --scope dd     # restrict to dd section

  ## Exit codes

    * 0 — no broken anchors, OR `--check` not set
    * 1 — `--check` set AND ≥1 broken anchor

  ## Doctrine

  Wired into NLLB (No Link Left Behind) pillar:

    * `mix.exs` `check.precommit` and `check.ci` aliases call
      `promo.check_anchors --check` after `promo.fix_links --check`.
    * `.githooks/pre-commit.d/42-nllb-enforcement` Check 9 invokes this
      for staged `apps/prismatic_web/priv/content/**.md` files.
  """
  use Mix.Task

  @content_root "apps/prismatic_web/priv/content"

  # Matches markdown links: [text](href). text may be empty, href runs to first ).
  @link_re ~r/\[([^\]]*)\]\(([^)]+)\)/

  # Matches headings: # ... ###### with optional {#explicit-id} suffix.
  @heading_re ~r/^(\#{1,6})\s+(.+?)(?:\s+\{#([a-zA-Z0-9_\-]+)\})?\s*$/

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [check: :boolean, quiet: :boolean, scope: :string],
        aliases: [c: :check, q: :quiet, s: :scope]
      )

    check? = Keyword.get(opts, :check, false)
    quiet? = Keyword.get(opts, :quiet, false)
    scope = Keyword.get(opts, :scope)

    repo_root = find_repo_root!(File.cwd!())
    content_dir = Path.join(repo_root, @content_root)

    if !File.dir?(content_dir),
      do: Mix.raise("Content directory not found: #{content_dir}")

    files = list_files(content_dir, scope)

    if !quiet?,
      do: Mix.shell().info("Files scanned: #{length(files)}")

    # anchor cache: %{absolute_md_path => MapSet.t(slug)}
    anchor_cache = build_anchor_cache(files)

    {broken, files_with_broken} =
      Enum.reduce(files, {[], 0}, fn file, {acc, file_count} ->
        case check_file(file, content_dir, anchor_cache) do
          [] -> {acc, file_count}
          violations -> {acc ++ violations, file_count + 1}
        end
      end)

    report(broken, files_with_broken, quiet?, check?)
  end

  # -------- file enumeration --------

  defp list_files(content_dir, nil), do: Path.wildcard(Path.join(content_dir, "**/*.md"))

  defp list_files(content_dir, scope), do: Path.wildcard(Path.join([content_dir, scope, "**/*.md"]))

  # -------- anchor cache --------

  @doc false
  def build_anchor_cache(files) do
    Map.new(files, fn f -> {f, collect_anchors(File.read!(f))} end)
  end

  @doc """
  Extract every anchor available in a markdown file: explicit `{#id}`
  attributes plus slugified heading text. Skips fenced code blocks
  (\\`\\`\\` and ~~~).
  """
  @spec collect_anchors(String.t()) :: MapSet.t()
  def collect_anchors(text) do
    text
    |> String.split("\n")
    |> Enum.reduce({MapSet.new(), false, nil}, fn line, {acc, in_code, fence} ->
      cond do
        in_code and fence_close?(line, fence) ->
          {acc, false, nil}

        in_code ->
          {acc, true, fence}

        opener = fence_open(line) ->
          {acc, true, opener}

        true ->
          {add_heading_anchor(acc, line), false, nil}
      end
    end)
    |> elem(0)
  end

  defp fence_open(line) do
    cond do
      Regex.match?(~r/^[ \t]*```/, line) -> "```"
      Regex.match?(~r/^[ \t]*~~~/, line) -> "~~~"
      true -> nil
    end
  end

  defp fence_close?(line, "```"), do: Regex.match?(~r/^[ \t]*```/, line)
  defp fence_close?(line, "~~~"), do: Regex.match?(~r/^[ \t]*~~~/, line)
  defp fence_close?(_line, _), do: false

  defp add_heading_anchor(acc, line) do
    case Regex.run(@heading_re, line) do
      [_full, _hashes, _heading, explicit] when explicit != "" ->
        MapSet.put(acc, explicit)

      [_full, _hashes, heading] ->
        MapSet.put(acc, slugify(heading))

      [_full, _hashes, heading, ""] ->
        MapSet.put(acc, slugify(heading))

      nil ->
        acc
    end
  end

  @doc """
  Zola 0.22.1 heading-slug algorithm — see module doc for steps.

  Examples:
      iex> Mix.Tasks.Promo.CheckAnchors.slugify("Why ZERO matters")
      "why-zero-matters"

      iex> Mix.Tasks.Promo.CheckAnchors.slugify("Česká doložka & ASCII")
      "ceska-dolozka-ascii"

      iex> Mix.Tasks.Promo.CheckAnchors.slugify("**Bold** `code` heading")
      "bold-code-heading"
  """
  @spec slugify(String.t()) :: String.t()
  def slugify(text) do
    text
    # Strip inline markdown decoration before slugifying
    |> String.replace(~r/`([^`]+)`/, "\\1")
    |> String.replace(~r/\*\*([^*]+)\*\*/, "\\1")
    |> String.replace(~r/\*([^*]+)\*/, "\\1")
    |> String.replace(~r/\[([^\]]+)\]\([^)]+\)/, "\\1")
    |> String.downcase()
    |> String.normalize(:nfd)
    |> String.replace(~r/[\x{0300}-\x{036f}]/u, "")
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  # -------- per-file check --------

  defp check_file(file, content_dir, anchor_cache) do
    text = File.read!(file)

    text
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.reduce({[], false, nil}, fn {line, lineno}, {acc, in_code, fence} ->
      cond do
        in_code and fence_close?(line, fence) ->
          {acc, false, nil}

        in_code ->
          {acc, true, fence}

        opener = fence_open(line) ->
          {acc, true, opener}

        true ->
          {scan_line(line, lineno, file, content_dir, anchor_cache) ++ acc, false, nil}
      end
    end)
    |> elem(0)
    |> Enum.reverse()
  end

  defp scan_line(line, lineno, file, content_dir, anchor_cache) do
    @link_re
    |> Regex.scan(line)
    |> Enum.reduce([], fn [_full, link_text, href], acc ->
      case classify_link(href, file, content_dir) do
        {:ignore} ->
          acc

        {:check, target_path, anchor} ->
          slugs = Map.get(anchor_cache, target_path) || load_target_anchors(target_path)

          if MapSet.member?(slugs, anchor) do
            acc
          else
            v = %{
              file: Path.relative_to(file, content_dir),
              line: lineno,
              link_text: link_text,
              target: Path.relative_to(target_path, content_dir),
              anchor: anchor,
              suggestion: best_suggestion(anchor, slugs)
            }

            [v | acc]
          end
      end
    end)
  end

  # Cold-cache fallback (target outside enumerated set, e.g. _index.md
  # in a scope we didn't walk). Read once, then memoize by relying on
  # ETS via Process dict to avoid double-reads in the same call.
  defp load_target_anchors(target_path) do
    cache = Process.get(:promo_check_anchors_overflow, %{})

    case Map.fetch(cache, target_path) do
      {:ok, slugs} ->
        slugs

      :error ->
        slugs =
          if File.regular?(target_path) do
            collect_anchors(File.read!(target_path))
          else
            MapSet.new()
          end

        Process.put(:promo_check_anchors_overflow, Map.put(cache, target_path, slugs))
        slugs
    end
  end

  # Returns {:ignore} or {:check, abs_target_md, anchor_string}
  defp classify_link(href, file, content_dir) do
    # Strip optional Markdown title: (url "title")
    href = href |> String.split(" ", parts: 2) |> hd()

    case String.split(href, "#", parts: 2) do
      [_url] ->
        {:ignore}

      [_url, ""] ->
        {:ignore}

      [url_part, anchor] ->
        # Normalize anchor: drop any trailing query/fragment garbage already
        # split out. Keep as-is otherwise.
        cond do
          # Same-page anchor
          url_part == "" ->
            {:check, file, anchor}

          # Zola @/path.md#anchor form
          String.starts_with?(url_part, "@/") and String.ends_with?(url_part, ".md") ->
            target = Path.join(content_dir, String.replace_prefix(url_part, "@/", ""))
            {:check, target, anchor}

          # Host-absolute permalink: /section/slug/ or /section/slug
          String.starts_with?(url_part, "/") ->
            case resolve_url_to_md(url_part, content_dir) do
              nil -> {:ignore}
              path -> {:check, path, anchor}
            end

          # Anything else (relative `foo.md`, external URL, mailto:, etc.)
          true ->
            {:ignore}
        end
    end
  end

  defp resolve_url_to_md(url_path, content_dir) do
    rel = url_path |> String.trim_leading("/") |> String.trim_trailing("/")

    candidates = [
      Path.join([content_dir, rel, "_index.md"]),
      Path.join(content_dir, "#{rel}.md"),
      Path.join([content_dir, rel, "index.md"])
    ]

    Enum.find(candidates, &File.regular?/1)
  end

  # -------- suggestion (fuzzy match for typos) --------

  defp best_suggestion(_anchor, slugs) when slugs == %MapSet{}, do: nil

  defp best_suggestion(anchor, slugs) do
    list = MapSet.to_list(slugs)

    Enum.find(list, fn s -> String.starts_with?(s, anchor <> "-") end) ||
      Enum.find(list, fn s -> String.contains?(s, anchor) end) ||
      closest_by_overlap(anchor, list)
  end

  defp closest_by_overlap(_anchor, []), do: nil

  defp closest_by_overlap(anchor, list) do
    {best, score} =
      list
      |> Enum.map(fn s -> {s, overlap(anchor, s)} end)
      |> Enum.max_by(fn {_s, sc} -> sc end, fn -> {nil, 0.0} end)

    if score >= 0.5, do: best
  end

  defp overlap(a, b) do
    common = Enum.count(String.graphemes(a), &String.contains?(b, &1))
    common / max(String.length(a), String.length(b))
  end

  # -------- reporting --------

  defp report([], _files_with_broken, quiet?, _check?) do
    if !quiet?, do: Mix.shell().info("[promo.check_anchors] 0 broken anchors. NLLB compliant.")
    Mix.shell().info("0 broken anchors")
  end

  defp report(broken, files_with_broken, quiet?, check?) do
    count = length(broken)

    Mix.shell().info("#{count} broken anchors across #{files_with_broken} file(s)")

    if !quiet? do
      broken
      |> Enum.take(50)
      |> Enum.each(fn v ->
        suffix =
          case v.suggestion do
            nil -> ""
            sug -> " (did you mean ##{sug}?)"
          end

        Mix.shell().error("  #{v.file}:#{v.line}  [#{truncate(v.link_text, 40)}]  →  #{v.target}##{v.anchor}#{suffix}")
      end)

      if count > 50 do
        Mix.shell().error("  ... #{count - 50} more")
      end
    end

    if check? do
      Mix.shell().error("\nFix manually or via heading rename. Run without --check to see all.")
      Mix.raise("NLLB anchor violations: #{count}")
    end
  end

  defp truncate(s, n) when byte_size(s) <= n, do: s
  defp truncate(s, n), do: binary_part(s, 0, n) <> "…"

  # -------- repo-root discovery (mirror promo.fix_links) --------

  defp find_repo_root!(start) do
    cond do
      File.exists?(Path.join(start, ".git")) -> start
      start == "/" -> Mix.raise("Could not find repo root from #{File.cwd!()}")
      true -> find_repo_root!(Path.dirname(start))
    end
  end
end
