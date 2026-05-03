defmodule Mix.Tasks.Promo.Passes.SectionTypo do
  @moduledoc """
  Pass: redirect known kompendium / glossary section typos to canonical
  paths. The mapping is verified at runtime — only redirects fire when
  the canonical target actually exists in `content/`.

  Each entry maps `typo_path` → `canonical_path`. Replacement only
  happens within markdown link syntax `](typo...)` to avoid clobbering
  prose that legitimately contains the typo string.

  This is the Elixir port of the historical Python script
  `fix_kompendium_typos.py` that landed during the Phase 1 sweep.
  """

  @behaviour Mix.Tasks.Promo.Passes.Pass

  alias Mix.Tasks.Promo.Passes.Helpers

  @impl true
  def id, do: :section_typo

  @impl true
  def name, do: "SECTION_TYPO"

  @doc """
  Default mapping. Each canonical target MUST resolve to either a `.md`
  file or a directory with `_index.md`. Unverified pairs are skipped.
  """
  def default_mappings do
    %{
      "/kompendium/06-klinicke/" => "/kompendium/06-klinicke-aplikace/",
      "/kompendium/07-teoreticke/" => "/kompendium/07-teoreticke-reflexe/",
      "/kompendium/08-etika/" => "/kompendium/08-prilohy/",
      "/kompendium/techniky/" => "/kompendium/techniques/",
      "/kompendium/06-zotaveni/" => "/kompendium/recovery-protocols/",
      "/kompendium/07-prevence/" => "/kompendium/prevention-resilience/",
      "/kompendium/05-recovery/" => "/kompendium/recovery-protocols/",
      "/kompendium/05-detekce/" => "/kompendium/detection-signatures/",
      "/kompendium/04-techniky/" => "/kompendium/05-ultramari-techniky/",
      "/kompendium/04-mechanismy/" => "/kompendium/03-zakladni-kategorie/",
      "/kompendium/03-mechanismy/" => "/kompendium/03-zakladni-kategorie/",
      "/kompendium/03-taxonomie/" => "/kompendium/03-zakladni-kategorie/",
      "/kompendium/06-etika/" => "/kompendium/08-prilohy/"
    }
  end

  @impl true
  def run(files, opts) do
    content_root = Keyword.fetch!(opts, :content_root)
    mappings = Keyword.get(opts, :section_mappings, default_mappings())
    verified = verify_mappings(mappings, content_root)
    check? = Keyword.get(opts, :check, false)

    {total, violations} =
      Enum.reduce(files, {0, []}, fn file, {n, viols} ->
        text = File.read!(file)
        {new_text, count} = apply_redirects(text, verified)

        cond do
          count == 0 ->
            {n, viols}

          check? ->
            rel = Path.relative_to(file, content_root)

            v = %{
              file: rel,
              check: name(),
              message: "#{count} section-typo link(s) need redirect (autofix: mix promo.fix_links)",
              pass: id()
            }

            {n + count, [v | viols]}

          true ->
            File.write!(file, new_text)
            {n + count, viols}
        end
      end)

    if check? and violations != [] do
      {:violations, Enum.reverse(violations)}
    else
      {:ok, total}
    end
  end

  @doc false
  def verify_mappings(mappings, content_root) do
    Enum.filter(mappings, fn {_typo, canon} ->
      rel = String.trim(canon, "/")

      File.regular?(Path.join(content_root, "#{rel}.md")) or
        File.regular?(Path.join([content_root, rel, "_index.md"]))
    end)
    |> Map.new()
  end

  @doc false
  def apply_redirects(text, mappings) do
    chunks = Helpers.split_code_blocks(text)

    Helpers.transform_prose(chunks, fn chunk ->
      Enum.reduce(mappings, {chunk, 0}, fn {typo, canon}, {acc, n} ->
        # Match within link syntax `](typo<anything>)` and replace prefix
        pat = Regex.compile!("\\]\\(" <> Regex.escape(typo) <> "([^)]*)\\)")

        new_acc =
          Regex.replace(pat, acc, fn _full, suffix -> "](#{canon}#{suffix})" end)

        delta = (length(Regex.scan(pat, acc)) - length(Regex.scan(pat, new_acc))) |> abs()
        {new_acc, n + delta}
      end)
    end)
  end
end
