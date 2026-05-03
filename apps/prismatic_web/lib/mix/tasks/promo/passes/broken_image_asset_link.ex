defmodule Mix.Tasks.Promo.Passes.BrokenImageAssetLink do
  @moduledoc """
  Pass: detect markdown image refs `![alt](path)` and frontmatter `image
  = "..."` fields whose target asset does not exist in any of the
  static-asset roots. Detect-only — no autofix because broken image
  paths cannot be safely guessed.

  ## Why

  A 2026-05-03 audit of `apps/prismatic_web/priv/content/` found 161
  frontmatter `image` fields referencing files that 404 on the
  deployed site (5.4% of all such fields). Categories included:

    * `/images/sections/{executive,dd,hub,…}.png` — high-visibility
      landing-page hero images
    * `/images/blog/*.png` — every blog post's OG/header image
    * `/images/{dd,philosophy}/*.png` — feature documentation images

  Without a detection pass, every new content page can introduce more
  broken refs invisibly. With this pass, CI fails on regression and
  the existing baseline can be ratcheted down over time.

  ## Detection

  Two ref kinds are scanned:

    1. Markdown image syntax `![alt](path)` and `![alt](path "title")`
       in prose chunks (code-fenced examples are skipped via
       `Helpers.split_code_blocks/1`).
    2. Frontmatter `image = "..."` fields in the TOML block delimited
       by `+++ ... +++` at the top of each file.

  External URLs (`https://`, `http://`, `//`, `data:`, `mailto:`) are
  skipped. Query strings and fragments are stripped before resolution.

  ## Resolution

  For each candidate path, try each static root in turn:

    1. `sites/promo/static/`        — Zola static (rooted at `/`)
    2. `apps/prismatic_web/priv/static/` — Phoenix static

  Root-relative paths (`/foo.png`) have the leading slash stripped
  before joining. Bare relative paths (`foo.png`) are tried directly
  against each root.

  ## Per-file exemption

  `<!-- NLLB:IMG_OK -->` marker disables the pass for that file. Use
  for legitimate placeholders, demo references, or pages that
  intentionally show broken-image fallback rendering.

  ## No autofix

  Image paths are not auto-fixable. The pass returns violations in
  check mode and a no-op `{:ok, 0}` in apply mode. Fixes are the
  author's responsibility: either provide the missing asset, change
  the path to one that exists, remove the ref, or add the exemption
  marker with a one-line justification.
  """

  @behaviour Mix.Tasks.Promo.Passes.Pass

  alias Mix.Tasks.Promo.Passes.Helpers

  @md_image_pattern ~r/!\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)/
  @frontmatter_image ~r/^image\s*=\s*"([^"]+)"\s*$/m
  @frontmatter_block ~r/\A\+\+\+\n(.*?)\n\+\+\+/s
  @external_prefixes ["http://", "https://", "//", "data:", "mailto:"]
  @exempt_marker "<!-- NLLB:IMG_OK -->"

  @static_roots [
    "sites/promo/static",
    "apps/prismatic_web/priv/static"
  ]

  @impl true
  def id, do: :broken_image_asset_link

  @impl true
  def name, do: "BROKEN_IMAGE_ASSET_LINK"

  @impl true
  def run(files, opts) do
    content_root = Keyword.fetch!(opts, :content_root)
    check? = Keyword.get(opts, :check, false)
    repo_root = derive_repo_root!(content_root)

    violations =
      files
      |> Enum.flat_map(fn file ->
        text = File.read!(file)

        if Helpers.exempt?(text, @exempt_marker) do
          []
        else
          process_file(text, file, content_root, repo_root)
        end
      end)
      |> Enum.sort_by(&{&1.file, &1.message})

    if check? and violations != [] do
      {:violations, violations}
    else
      {:ok, 0}
    end
  end

  @doc false
  def process_file(text, file, content_root, repo_root) do
    rel_file = Path.relative_to(file, content_root)

    md_violations =
      text
      |> Helpers.split_code_blocks()
      |> Enum.filter(&(elem(&1, 0) == :prose))
      |> Enum.flat_map(fn {:prose, chunk} ->
        Regex.scan(@md_image_pattern, chunk)
      end)
      |> Enum.flat_map(fn [_full, _alt, path] ->
        violation_for(path, rel_file, repo_root, "markdown image ref")
      end)

    frontmatter_violations =
      case Regex.run(@frontmatter_block, text) do
        [_, fm_str] ->
          @frontmatter_image
          |> Regex.scan(fm_str)
          |> Enum.flat_map(fn [_full, path] ->
            violation_for(path, rel_file, repo_root, "frontmatter image field")
          end)

        _ ->
          []
      end

    md_violations ++ frontmatter_violations
  end

  defp violation_for(path, rel_file, repo_root, kind) do
    cleaned = path |> String.split("?") |> hd() |> String.split("#") |> hd()

    cond do
      cleaned == "" -> []
      external?(cleaned) -> []
      resolve_asset(cleaned, repo_root) != nil -> []
      true -> [violation(rel_file, kind, cleaned)]
    end
  end

  defp violation(rel_file, kind, path) do
    %{
      file: rel_file,
      check: name(),
      pass: id(),
      message: "Broken image asset (#{kind}): `#{path}` not found in #{Enum.join(@static_roots, " or ")}"
    }
  end

  defp external?(path), do: Enum.any?(@external_prefixes, &String.starts_with?(path, &1))

  @doc false
  def resolve_asset(path, repo_root) do
    rel = String.trim_leading(path, "/")

    Enum.find(@static_roots, fn root ->
      File.regular?(Path.join([repo_root, root, rel]))
    end)
  end

  # content_root is `<repo>/apps/prismatic_web/priv/content` — go up 4 levels.
  defp derive_repo_root!(content_root) do
    candidate = Path.expand("../../../..", content_root)

    if File.dir?(Path.join(candidate, ".git")) do
      candidate
    else
      Mix.raise("Cannot derive repo root from content_root=#{content_root}")
    end
  end
end
