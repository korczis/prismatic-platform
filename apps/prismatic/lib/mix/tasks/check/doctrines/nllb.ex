# TACH:EXEMPT - Enforcement infrastructure
# KNOW:INTERNAL - Internal doctrine enforcement tool
defmodule Mix.Tasks.Check.Doctrines.Nllb do
  @moduledoc """
  NLLB (No Link Left Behind) doctrine enforcement.

  Validates internal link integrity across all markdown documentation files.
  Every `[text](relative/path)` link in markdown files must resolve to an
  existing file on disk. External URLs (http/https) are ignored.

  ## Scanned locations

  - Root: CLAUDE.md, README.md, AGENTS.md
  - docs/**/*.md
  - .claude/**/*.md
  - .aiad/**/*.md

  ## Exemptions

  Files containing `# NLLB:EXEMPT` are skipped entirely.

  ## Excluded directories (never scanned)

  Frozen-archive and runtime-state locations are skipped wholesale at the
  collector layer. Adding individual `# NLLB:EXEMPT` markers to thousands
  of historical files isn't worth the churn — the directories themselves
  are read-only by policy:

  - `.aiad/agents/backups/` — agent registry snapshots
  - `.claude/archive/` — single frozen version snapshot (CLAUDE-vN.N.N-*)
  - `.claude/archives/` — frozen session, agent and report archives
  - `.claude/backups/` — rotation backups with timestamped subdirs
  - `.claude/modernization-2025-10-30/` — phase-closure deliverable archive
  - `.claude/session-context-archive/` — rotated session context
  - `.claude/session-context/` — runtime session context
  - `.claude/stack-conversation/` — runtime stack-conversation state

  ## Zola section resolution

  Zola treats `_index.md` as the section index for a directory. A link like
  `[medical-monitoring.md](medical-monitoring.md)` from a section page
  resolves through the content tree to `medical-monitoring/_index.md`,
  not the literal `medical-monitoring.md` file. NLLB mirrors this: when
  `<target>` doesn't exist, also try `<target without .md>/_index.md`
  before flagging the link as broken.

  ## Modes

  - `--changed` (pre-commit): only checks staged .md files
  - Full (CI): checks all markdown files in scanned locations
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @md_globs [
    "CLAUDE.md",
    "README.md",
    "AGENTS.md",
    "docs/**/*.md",
    ".claude/**/*.md",
    ".aiad/**/*.md"
  ]

  @excluded_dirs [
    ".aiad/agents/backups/",
    ".claude/archive/",
    ".claude/archives/",
    ".claude/backups/",
    ".claude/modernization-2025-10-30/",
    ".claude/session-context-archive/",
    ".claude/session-context/",
    ".claude/stack-conversation/"
  ]

  @doc """
  Checks internal link integrity in markdown files.

  In `--changed` mode, only staged .md files are checked.
  In full mode, all markdown files matching the configured globs are checked.

  Returns `:ok` when no broken links are found, or
  `{:violations, list}` with one violation per broken link.
  """
  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    target_files = collect_markdown_files(files, opts)

    target_files
    |> Enum.flat_map(&check_file/1)
    |> Helpers.to_result()
  end

  @doc """
  Collects markdown files to check based on mode.

  In `--changed` mode, filters the staged file list to only .md files
  within the scanned locations. In full mode, expands all configured globs.
  """
  @spec collect_markdown_files([String.t()], keyword()) :: [String.t()]
  def collect_markdown_files(files, opts) do
    if opts[:changed] == true do
      staged = if files != [], do: files, else: Helpers.staged_files()

      Enum.filter(staged, fn f ->
        String.ends_with?(f, ".md") and in_scanned_location?(f)
      end)
    else
      @md_globs
      |> Enum.flat_map(&Path.wildcard/1)
      |> Enum.reject(&in_excluded_dir?/1)
      |> Enum.uniq()
      |> Enum.sort()
    end
  end

  @doc """
  Extracts internal markdown links from content.

  Returns a list of `{line_number, link_text, target_path}` tuples.
  Skips external URLs (http://, https://, mailto:), anchor-only links (#...),
  and absolute paths (/...) which are typically web routes.
  """
  @spec extract_internal_links(String.t()) :: [{pos_integer(), String.t(), String.t()}]
  def extract_internal_links(content) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_number} ->
      Regex.scan(~r/\[([^\]]*)\]\(([^)]+)\)/, line)
      |> Enum.flat_map(fn [_full, text, target] ->
        target = strip_anchor(target)

        if external_or_anchor?(target) or target == "" do
          []
        else
          [{line_number, text, target}]
        end
      end)
    end)
  end

  # --- Private ---

  defp check_file(file) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :nllb) do
      []
    else
      base_dir = Path.dirname(file)

      content
      |> extract_internal_links()
      |> Enum.flat_map(fn {line_number, _text, target} ->
        resolved = Path.expand(target, base_dir)

        if link_resolves?(resolved) do
          []
        else
          [
            Helpers.violation(
              file,
              "BROKEN_LINK",
              "Link target '#{target}' does not exist (resolved to #{resolved}).",
              :nllb,
              line_number
            )
          ]
        end
      end)
    end
  end

  defp in_excluded_dir?(path) do
    Enum.any?(@excluded_dirs, &String.starts_with?(path, &1))
  end

  # Zola-aware resolution: a link target `foo.md` may also point at the
  # section index `foo/_index.md`. Examples (from `docs/applications/_index.md`):
  #
  #   [medical-monitoring.md] → docs/applications/medical-monitoring/_index.md
  #
  # Without this fallback NLLB produces ~1,300 false positives in section pages.
  defp link_resolves?(resolved) do
    File.exists?(resolved) or zola_section_index_exists?(resolved)
  end

  defp zola_section_index_exists?(resolved) do
    String.ends_with?(resolved, ".md") and
      File.exists?(Path.join(Path.rootname(resolved), "_index.md"))
  end

  defp in_scanned_location?(path) do
    # Root-level .md files
    (not String.contains?(path, "/") and String.ends_with?(path, ".md")) or
      String.starts_with?(path, "docs/") or
      String.starts_with?(path, ".claude/") or
      String.starts_with?(path, ".aiad/")
  end

  defp external_or_anchor?(target) do
    # Zola content-root syntax — `@/path/to/file.md` resolves through
    # Zola's content tree, not the filesystem. Validation belongs to
    # `zola check`; treating these as filesystem paths produces 1,900+
    # false positives concentrated in `docs/applications/*/_index.md`
    # and similar Zola promo content.
    String.starts_with?(target, "http://") or
      String.starts_with?(target, "https://") or
      String.starts_with?(target, "mailto:") or
      String.starts_with?(target, "#") or
      String.starts_with?(target, "/") or
      String.starts_with?(target, "@/")
  end

  defp strip_anchor(target) do
    case String.split(target, "#", parts: 2) do
      [path, _anchor] -> path
      [path] -> path
    end
  end
end
