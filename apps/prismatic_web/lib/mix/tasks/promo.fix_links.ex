defmodule Mix.Tasks.Promo.FixLinks do
  @shortdoc "Detect + fix multiple classes of broken markdown links in promo content."

  @moduledoc """
  Multi-pass link-fix orchestrator for the Prismatic Zola promo site.

  Runs configurable passes against `apps/prismatic_web/priv/content/**/*.md`.
  Each pass detects and (optionally) fixes one class of broken link:

  | Pass               | Fixes                                                       |
  |--------------------|-------------------------------------------------------------|
  | `:absolute_style`  | `[text](/path/)` → `[text](@/path.md)`                      |
  | `:section_typo`    | `/kompendium/06-klinicke/` → `/kompendium/06-klinicke-aplikace/` |
  | `:phoenix_route`   | `[text](/investigate/)` → `{{ cross_link(...) }}` shortcode |
  | `:anchor_mismatch` | `#9-scenare` → `#9-scenare-a-typologicke-zaskoleni`         |
  | `:broken_at_ref`   | Detects `@/path.md` to non-existent files (no auto-fix)     |

  ## Usage

      mix promo.fix_links              # all passes, autofix
      mix promo.fix_links --check      # exit 1 if any violations remain (CI)
      mix promo.fix_links --staged     # only staged files (pre-commit hook)
      mix promo.fix_links --scope lab  # restrict to one section
      mix promo.fix_links --passes=absolute_style,section_typo  # subset
      mix promo.fix_links --quiet      # suppress per-file output

  ## Doctrine

  Hooks into NLLB pillar via `.githooks/pre-commit.d/42-nllb-enforcement`
  (Check 7 calls this with `--check --staged`) and `mix check.precommit`
  + `mix check.ci` aliases (defined in `mix.exs`).

  ## Per-file exemption marker

      <!-- NLLB:ABS_OK -->        # skip absolute_style rewrite
      <!-- NLLB:PLANNED_OK -->    # tolerate broken @/ refs
  """
  use Mix.Task

  alias Mix.Tasks.Promo.Passes.AbsoluteStyle
  alias Mix.Tasks.Promo.Passes.AnchorMismatch
  alias Mix.Tasks.Promo.Passes.BrokenAtRef
  alias Mix.Tasks.Promo.Passes.BrokenImageAssetLink
  alias Mix.Tasks.Promo.Passes.PhoenixRoute
  alias Mix.Tasks.Promo.Passes.RawHtmlBlankLine
  alias Mix.Tasks.Promo.Passes.SectionTypo

  @content_root "apps/prismatic_web/priv/content"

  @passes %{
    absolute_style: AbsoluteStyle,
    section_typo: SectionTypo,
    phoenix_route: PhoenixRoute,
    anchor_mismatch: AnchorMismatch,
    broken_at_ref: BrokenAtRef,
    raw_html_blank_line: RawHtmlBlankLine,
    broken_image_asset_link: BrokenImageAssetLink
  }

  # broken_image_asset_link is registered but NOT in @default_passes — it
  # surfaces 161 pre-existing broken image refs that need a baseline ratchet
  # before it can run as a blocking gate. Use opt-in via
  # `mix promo.fix_links --check --passes=broken_image_asset_link`.
  @default_passes [
    :absolute_style,
    :section_typo,
    :phoenix_route,
    :anchor_mismatch,
    :raw_html_blank_line
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          check: :boolean,
          staged: :boolean,
          scope: :string,
          quiet: :boolean,
          passes: :string
        ],
        aliases: [c: :check, s: :staged, q: :quiet]
      )

    check? = Keyword.get(opts, :check, false)
    quiet? = Keyword.get(opts, :quiet, false)

    repo_root = find_repo_root!(File.cwd!())
    content_dir = Path.join(repo_root, @content_root)

    if !File.dir?(content_dir), do: Mix.raise("Content directory not found: #{content_dir}")

    files = list_files(content_dir, opts, repo_root)
    passes_to_run = parse_passes(opts)

    pass_opts = [
      content_root: content_dir,
      check: check?,
      quiet: quiet?
    ]

    Mix.shell().info("Files processed: #{length(files)}")

    {total_rewrites, all_violations} =
      Enum.reduce(passes_to_run, {0, []}, fn pass_id, {rw_acc, viol_acc} ->
        module = Map.fetch!(@passes, pass_id)
        report_pass(module, files, pass_opts, quiet?, rw_acc, viol_acc)
      end)

    if check? do
      report_check(all_violations)
    else
      Mix.shell().info("Total rewrites: #{total_rewrites}")
    end
  end

  defp report_pass(module, files, opts, quiet?, rw_acc, viol_acc) do
    case module.run(files, opts) do
      {:ok, count} ->
        if !(quiet? or count == 0) do
          Mix.shell().info("  [#{module.name()}] #{count} change(s)")
        end

        {rw_acc + count, viol_acc}

      {:violations, violations} ->
        if !quiet? do
          Mix.shell().info("  [#{module.name()}] #{length(violations)} violation(s)")
        end

        {rw_acc, viol_acc ++ violations}
    end
  end

  defp report_check([]) do
    Mix.shell().info("[promo.fix_links] No violations found. NLLB compliant.")
  end

  defp report_check(violations) do
    Mix.shell().error("\n#{length(violations)} link violation(s):\n")

    violations
    |> Enum.take(20)
    |> Enum.each(fn %{file: file, check: check, message: msg} ->
      Mix.shell().error("  [#{check}] #{file}: #{msg}")
    end)

    if length(violations) > 20 do
      Mix.shell().error("  ... #{length(violations) - 20} more")
    end

    Mix.shell().error("\nAutofix: mix promo.fix_links")
    Mix.raise("NLLB violations: #{length(violations)}")
  end

  defp parse_passes(opts) do
    case Keyword.get(opts, :passes) do
      nil ->
        @default_passes

      str ->
        str
        |> String.split(",", trim: true)
        |> Enum.map(&String.to_existing_atom/1)
        |> Enum.filter(&Map.has_key?(@passes, &1))
    end
  end

  defp find_repo_root!(start) do
    cond do
      File.exists?(Path.join(start, ".git")) -> start
      start == "/" -> Mix.raise("Could not find repo root from #{File.cwd!()}")
      true -> find_repo_root!(Path.dirname(start))
    end
  end

  defp list_files(content_dir, opts, repo_root) do
    cond do
      Keyword.get(opts, :staged, false) -> list_staged_files(content_dir, repo_root)
      Keyword.get(opts, :scope) -> list_scope_files(content_dir, Keyword.fetch!(opts, :scope))
      true -> Path.wildcard(Path.join(content_dir, "**/*.md"))
    end
  end

  defp list_scope_files(content_dir, scope) do
    Path.wildcard(Path.join([content_dir, scope, "**/*.md"]))
  end

  defp list_staged_files(content_dir, repo_root) do
    {staged, 0} = System.cmd("git", ["diff", "--cached", "--name-only", "--diff-filter=ACM"])

    staged
    |> String.split("\n", trim: true)
    |> Enum.filter(&String.ends_with?(&1, ".md"))
    |> Enum.filter(fn path ->
      String.starts_with?(path, "apps/prismatic_web/priv/content/") or
        String.starts_with?(path, "sites/promo/content/")
    end)
    |> Enum.map(fn rel ->
      rel
      |> String.replace_prefix("sites/promo/content/", "apps/prismatic_web/priv/content/")
      |> then(&Path.join(repo_root, &1))
    end)
    |> Enum.filter(&String.starts_with?(&1, content_dir))
  end
end
