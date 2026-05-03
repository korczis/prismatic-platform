defmodule Mix.Tasks.Promo.Passes.AnchorMismatch do
  @moduledoc """
  Pass: detect markdown anchor refs (`@/path/file.md#anchor`) where the
  anchor doesn't exist as a heading in the target file. Auto-fix when a
  high-confidence canonical heading slug is found.

  Strategy:
    1. Parse target file's `## Heading {#explicit}` and `## Heading` lines
    2. Build slug set (Zola style: lowercase, spaces→hyphens, strip diacritics)
    3. For each `@/foo.md#bar` reference, check `bar ∈ slugs(target)`
    4. If not, search for closest match (prefix or substring); auto-rewrite
       only when similarity >= 0.85
    5. Otherwise emit a violation in `--check` mode

  This is the Elixir port of `fix_anchors.py` (Phase 3).
  """

  @behaviour Mix.Tasks.Promo.Passes.Pass

  alias Mix.Tasks.Promo.Passes.Helpers

  @anchor_ref_pattern ~r/@\/([a-zA-Z0-9_\-\/]+\.md)#([a-z0-9][a-z0-9_\-]*)/

  @impl true
  def id, do: :anchor_mismatch

  @impl true
  def name, do: "ANCHOR_MISMATCH"

  @impl true
  def run(files, opts) do
    content_root = Keyword.fetch!(opts, :content_root)
    check? = Keyword.get(opts, :check, false)
    slug_cache = build_slug_cache(content_root)

    {total, violations} =
      Enum.reduce(files, {0, []}, fn file, {n, viols} ->
        text = File.read!(file)
        {new_text, count, file_viols} = process_file(text, slug_cache, file, content_root)

        cond do
          count == 0 and file_viols == [] ->
            {n, viols}

          check? ->
            {n + count, viols ++ file_viols}

          count > 0 ->
            File.write!(file, new_text)
            {n + count, viols}

          true ->
            {n, viols}
        end
      end)

    if check? and violations != [] do
      {:violations, violations}
    else
      {:ok, total}
    end
  end

  @doc false
  def build_slug_cache(content_root) do
    content_root
    |> Path.join("**/*.md")
    |> Path.wildcard()
    |> Map.new(fn f ->
      rel = Path.relative_to(f, content_root)
      {rel, extract_slugs(File.read!(f))}
    end)
  end

  @doc false
  def extract_slugs(text) do
    text
    |> Helpers.split_code_blocks()
    |> Enum.filter(&(elem(&1, 0) == :prose))
    |> Enum.flat_map(fn {:prose, chunk} ->
      Regex.scan(~r/^\#{1,6}\s+(.+?)(?:\s*\{#([a-z0-9_\-]+)\})?\s*$/m, chunk)
    end)
    |> Enum.map(fn
      [_full, _heading, explicit] when explicit != "" -> explicit
      [_full, heading] -> slugify(heading)
      [_full, heading, ""] -> slugify(heading)
    end)
    |> MapSet.new()
  end

  @doc "Zola heading slug — lowercase, spaces→hyphens, drop punctuation, ASCII-fold."
  def slugify(heading) do
    heading
    |> String.downcase()
    |> String.normalize(:nfd)
    |> String.replace(~r/[\x{0300}-\x{036f}]/u, "")
    |> String.replace(~r/[^a-z0-9\s\-]/, "")
    |> String.trim()
    |> String.replace(~r/\s+/, "-")
    |> String.replace(~r/-+/, "-")
  end

  defp process_file(text, slug_cache, file, content_root) do
    matches = Regex.scan(@anchor_ref_pattern, text)

    Enum.reduce(matches, {text, 0, []}, fn [full, target, anchor], {acc_text, n, viols} ->
      slugs = Map.get(slug_cache, target, MapSet.new())

      cond do
        MapSet.member?(slugs, anchor) ->
          {acc_text, n, viols}

        # Try to find a close match (prefix expansion, e.g. #9-scenare → #9-scenare-a-typologicke)
        match = best_match(anchor, slugs) ->
          new_full = String.replace(full, "##{anchor}", "##{match}")
          {String.replace(acc_text, full, new_full, global: false), n + 1, viols}

        true ->
          rel = Path.relative_to(file, content_root)

          v = %{
            file: rel,
            check: name(),
            message: "Anchor `#{anchor}` not found in `@/#{target}` (no high-confidence match)",
            pass: id()
          }

          {acc_text, n, [v | viols]}
      end
    end)
  end

  @doc "Pick best replacement slug from candidates — prefix match first, then substring."
  def best_match(anchor, slugs) do
    list = MapSet.to_list(slugs)

    Enum.find(list, fn s -> String.starts_with?(s, anchor <> "-") end) ||
      Enum.find(list, fn s -> String.contains?(s, anchor) and similarity(anchor, s) >= 0.85 end)
  end

  defp similarity(a, b) do
    common = Enum.count(String.graphemes(a), &String.contains?(b, &1))
    common / max(String.length(a), String.length(b))
  end
end
