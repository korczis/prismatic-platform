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

  ## Reference-graph extension (`--with-graph`, opt-in, full-scan only)

  The typed platform reference graph (`Prismatic.Evidence.Reference`) is a
  second, DB-backed source of "links" alongside markdown files: a
  `reference_nodes` row's `source_path` claims a file exists on disk, and
  every edge's `inverse_edge_type` claims to match the `EdgeType` registry.
  Passing `--with-graph` extends this same "no link left behind" check to
  that graph:

  - `BROKEN_REFERENCE_NODE_PATH` — a node's `source_path` does not exist
  - `EDGE_INVERSE_MISMATCH` — an edge's stored `inverse_edge_type` no
    longer matches `EdgeType.inverse/1` for its `edge_type`

  This starts `Prismatic.Repo`, so it is **not** wired into `--changed`
  (pre-commit) — that path must stay DB-free and fast. It is intended for
  full-scan/CI runs (`mix check.doctrines --pillar nllb --with-graph`) and
  for local verification via `mix refs.validate`, which performs the same
  checks plus orphan/alias-uniqueness validation the graph itself needs but
  that isn't "a link" in the markdown sense NLLB otherwise governs.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers
  alias Prismatic.Evidence.Reference.EdgeType
  alias Prismatic.Evidence.Reference.Schemas.{EdgeSchema, NodeSchema}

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

    markdown_violations = target_files |> Enum.flat_map(&check_file/1)
    graph_violations = if opts[:with_graph], do: check_reference_graph(), else: []

    (markdown_violations ++ graph_violations)
    |> Helpers.to_result()
  end

  @doc """
  Validates the reference graph's own "no link left behind" invariants:
  every node's `source_path` (when set) must resolve on disk, and every
  edge's stored `inverse_edge_type` must still match the `EdgeType`
  registry. Requires `Prismatic.Repo` to be started — callers running this
  outside an already-started application (e.g. a bare `mix check.doctrines`
  invocation) get it started here via `Mix.Task.run("app.start")`.
  """
  @spec check_reference_graph() :: [Helpers.violation()]
  def check_reference_graph do
    Mix.Task.run("app.start")

    node_violations =
      Prismatic.Repo.all(NodeSchema)
      |> Enum.filter(&(&1.source_path not in [nil, ""]))
      |> Enum.reject(&File.exists?(&1.source_path))
      |> Enum.map(fn node ->
        Helpers.violation(
          node.source_path,
          "BROKEN_REFERENCE_NODE_PATH",
          "reference node #{inspect(node.canonical_id)} claims source_path #{inspect(node.source_path)}, which does not exist on disk.",
          :nllb
        )
      end)

    edge_violations =
      Prismatic.Repo.all(EdgeSchema)
      |> Enum.reject(fn edge ->
        Atom.to_string(EdgeType.inverse(edge.edge_type)) == Atom.to_string(edge.inverse_edge_type)
      end)
      |> Enum.map(fn edge ->
        Helpers.violation(
          "reference_edges/#{edge.id}",
          "EDGE_INVERSE_MISMATCH",
          "edge #{edge.id} (#{edge.edge_type}) has stored inverse_edge_type=#{edge.inverse_edge_type}, expected #{EdgeType.inverse(edge.edge_type)}.",
          :nllb
        )
      end)

    node_violations ++ edge_violations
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

  @doc """
  Resolves a markdown link `target` relative to `base_dir` (the linking
  file's directory), applying the same Zola `_index.md` fallback
  `check_file/1` uses. Returns `{:ok, resolved_path}` where `resolved_path`
  is a path that actually exists on disk — for a Zola-fallback match
  that's the `_index.md` file, NOT the literal (non-existent) target, so
  callers never receive a "resolved" path that isn't real. Returns
  `:broken` if neither the literal target nor its Zola fallback exists.

  Exposed as a public function so `mix refs.scan` can reuse the exact same
  resolution semantics NLLB validates against, rather than re-implementing
  (and risking drifting from) this logic.
  """
  @spec resolve_link_target(String.t(), String.t()) :: {:ok, String.t()} | :broken
  def resolve_link_target(target, base_dir) do
    resolved = Path.expand(target, base_dir)

    cond do
      File.exists?(resolved) ->
        {:ok, resolved}

      zola_section_index_exists?(resolved) ->
        {:ok, Path.join(Path.rootname(resolved), "_index.md")}

      true ->
        :broken
    end
  end

  @doc """
  Checks the links of one markdown file, resolved against that file's own
  directory, and returns one `BROKEN_LINK` violation per link that resolves to
  nothing. A file carrying `# NLLB:EXEMPT` yields no violations.

  `check/2` chooses its files relative to the working directory, so a full scan
  from an app directory and one from the umbrella root read different trees.
  This entry point judges a named file the same way from either, which is what a
  test pinning one document's links needs.
  """
  @spec check_file(String.t()) :: [Helpers.violation()]
  def check_file(file) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :nllb) do
      []
    else
      base_dir = Path.dirname(file)

      content
      |> extract_internal_links()
      |> Enum.flat_map(fn {line_number, _text, target} ->
        case resolve_link_target(target, base_dir) do
          {:ok, _resolved} ->
            []

          :broken ->
            [
              Helpers.violation(
                file,
                "BROKEN_LINK",
                "Link target '#{target}' does not exist (resolved to #{Path.expand(target, base_dir)}).",
                :nllb,
                line_number
              )
            ]
        end
      end)
    end
  end

  # --- Private ---

  defp in_excluded_dir?(path) do
    Enum.any?(@excluded_dirs, &String.starts_with?(path, &1))
  end

  # Zola-aware resolution: a link target `foo.md` may also point at the
  # section index `foo/_index.md`. Examples (from `docs/applications/_index.md`):
  #
  #   [medical-monitoring.md] → docs/applications/medical-monitoring/_index.md
  #
  # Without this fallback NLLB produces ~1,300 false positives in section pages.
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
