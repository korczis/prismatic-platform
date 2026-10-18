# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Helpers do
  @moduledoc """
  Shared helpers for doctrine enforcement pillars.

  Provides file collection, exemption checking, violation formatting,
  and git integration used by all pillar modules.
  """

  @type violation :: %{
          file: String.t(),
          line: non_neg_integer() | nil,
          check: String.t(),
          message: String.t(),
          pillar: atom()
        }

  @type check_result :: :ok | {:violations, [violation()]}

  # `enforcement/` used to be listed here. It reads as "exclude the doctrine machinery",
  # but the doctrine machinery is `check/doctrines/` and `doctrine/`, which are excluded
  # separately. `apps/prismatic/lib/prismatic/enforcement/` is the hot-reload and
  # self-modification subsystem - the exact code ADR-0111 was written about - so this
  # entry meant the pillars could not see the one place they most needed to look.
  @excluded_path_segments ~w(
    _build deps/ node_modules .elixir_ls .git/ .cache
    /tmp/ cover/ .pack doctrine/ /migrations/
    check/doctrines/
  )

  # A: added · C: copied · M: modified · R: renamed.
  #
  # `R` was missing until 2026-08-16. Renaming a file in the same commit that
  # edits it produced a single `R` entry, which this filter dropped — so the file
  # was staged, changed, and invisible to all eight pillars. Rename detection is
  # on by default in `git diff`, so the omission was silent rather than rare.
  #
  # `D` stays out deliberately: a deleted path has no content left to scan.
  # Every pillar reaches the file through `read_file/1` or `staged_content/1`,
  # both of which yield "" for a path that is gone, so including `D` would add
  # phantom entries that scan empty text and can only report false negatives —
  # while inflating the "checked N files" count that operators read as coverage.
  # `T` (typechange) is likewise out: the content check that matters travels with
  # the `M` entry, and a file→symlink flip carries no source to analyse.
  @staged_files_args ["diff", "--cached", "--name-only", "--diff-filter=ACMR"]

  @doc """
  Returns list of git-staged files (for pre-commit mode).

  Raises `Mix.Tasks.Check.Doctrines.Helpers.GitCommandError` when git exits
  non-zero, with the captured git output in the message.

  🇨🇿 **Proč to musí spadnout, a ne vrátit `[]`**: tahle funkce určuje vstupní
  množinu pro `mix check.doctrines --changed`. Do 2026-08-16 každý nenulový exit
  gitu vracel prázdný seznam, chybový výstup se zahodil v `_ ->` větvi — všech
  osm pilířů pak proběhlo nad NULOU souborů, každý vrátil `:ok` a brána vypsala
  „All pillars passed". Selhání brány bylo bajt po bajtu k nerozeznání od
  úspěchu, takže se neprojevilo v exit kódu, v hlášení ani v ledgeru.

  The failure modes are all live in this repository: a `GIT_DIR` leaked from a
  worktree hook (which redirects every git call away from the tree being
  committed), `index.lock` contention with a parallel session, and a corrupt
  index. During the 2026-08-16 `GIT_DIR` incident the pillars were almost
  certainly unenforced while reporting green, and nothing in the output said so.

  A gate that cannot determine its own input set has not passed — it has failed
  to run. Reporting that distinction is the whole job, so this fails closed:
  callers see an exception carrying git's own diagnosis instead of a silent
  green.
  """
  @spec staged_files() :: [String.t()]
  def staged_files do
    case System.cmd("git", @staged_files_args, stderr_to_stdout: true) do
      {output, 0} ->
        output |> String.split("\n", trim: true)

      {output, status} ->
        raise Mix.Tasks.Check.Doctrines.Helpers.GitCommandError,
          command: Enum.join(["git" | @staged_files_args], " "),
          exit_status: status,
          output: output
    end
  end

  @doc """
  Returns all lib/*.ex files across all umbrella apps and the umbrella root's own
  `lib/` tree.

  Paths are relative to the current working directory, which must be the umbrella
  root (where `mix check.doctrines` runs). From an app directory the root `lib/`
  glob would return that app's own lib tree instead.
  """
  # The umbrella root has its own lib/ tree. Globbing only apps/*/lib left those files
  # unscanned in both --changed and full modes, so a pillar could report PASS over a set
  # that never included them.
  @spec all_lib_files() :: [String.t()]
  def all_lib_files do
    Path.wildcard("apps/*/lib/**/*.ex") ++ Path.wildcard("lib/**/*.ex")
  end

  @doc """
  Returns all app directories (those containing mix.exs).
  """
  @spec app_dirs() :: [String.t()]
  def app_dirs do
    Path.wildcard("apps/*/mix.exs")
    |> Enum.map(&Path.dirname/1)
    |> Enum.sort()
  end

  @doc """
  Filters files to only lib/*.ex files (not tests, configs, migrations).

  Accepts both app paths (`apps/<app>/lib/...`) and umbrella-root paths
  (`lib/...`), minus the excluded segments.
  """
  @spec lib_files_only([String.t()]) :: [String.t()]
  def lib_files_only(files) do
    Enum.filter(files, fn f ->
      # A repository-root path begins "lib/" with no leading slash, so a
      # contains?("/lib/") test alone silently dropped every root-lib file.
      String.ends_with?(f, ".ex") and
        (String.contains?(f, "/lib/") or String.starts_with?(f, "lib/")) and
        not excluded?(f)
    end)
  end

  @doc """
  Filters files to only Elixir files (.ex and .exs).
  """
  @spec elixir_files_only([String.t()]) :: [String.t()]
  def elixir_files_only(files) do
    Enum.filter(files, fn f ->
      (String.ends_with?(f, ".ex") or String.ends_with?(f, ".exs")) and
        not excluded?(f)
    end)
  end

  @doc """
  Checks if a file is exempt from a specific pillar via marker comment.
  """
  @spec exempt?(String.t(), String.t(), atom()) :: boolean()
  def exempt?(content, _file, pillar) do
    marker = "# #{String.upcase(to_string(pillar))}:EXEMPT"
    String.contains?(content, marker)
  end

  @doc """
  Checks if a file has a specific exemption marker.
  """
  @spec has_marker?(String.t(), String.t()) :: boolean()
  def has_marker?(content, marker) do
    String.contains?(content, marker)
  end

  @doc """
  Checks if a violation at `line_num` is opted-out by a line-scoped marker.

  Granular per-violation counterpart to `has_marker?/2`. Marker is honored if
  present on the violation line itself or within 3 lines on either side, so a
  developer can annotate a defensive boundary inline, via a comment above, or
  on the body line that follows a multi-line `rescue ->` form — without
  exempting the entire file.

  Indexing is 1-based to match `scan_lines/2` output.

  ## Examples

      iex> alias Mix.Tasks.Check.Doctrines.Helpers
      iex> lines = ["a", "# ZERO:BARE_RESCUE_OK", "rescue _ -> :ok"]
      iex> Helpers.line_scoped_skip?(lines, 3, "# ZERO:BARE_RESCUE_OK")
      true
      iex> Helpers.line_scoped_skip?(lines, 1, "# ZERO:BARE_RESCUE_OK")
      true
      iex> Helpers.line_scoped_skip?(["foo"], 1, "# ZERO:BARE_RESCUE_OK")
      false
  """
  @spec line_scoped_skip?([String.t()], non_neg_integer(), String.t()) :: boolean()
  def line_scoped_skip?(lines, line_num, marker) when is_integer(line_num) and line_num >= 1 do
    first = max(1, line_num - 3)
    last = line_num + 3

    Enum.any?(first..last, fn n ->
      case Enum.at(lines, n - 1) do
        nil -> false
        line -> String.contains?(line, marker)
      end
    end)
  end

  def line_scoped_skip?(_lines, _line_num, _marker), do: false

  @doc """
  Checks if file path is in an excluded directory.
  """
  @spec excluded?(String.t()) :: boolean()
  def excluded?(path) do
    Enum.any?(@excluded_path_segments, &String.contains?(path, &1))
  end

  @doc """
  Creates a violation struct.
  """
  @spec violation(String.t(), String.t(), String.t(), atom(), non_neg_integer() | nil) ::
          violation()
  def violation(file, check, message, pillar, line \\ nil) do
    %{file: file, check: check, message: message, pillar: pillar, line: line}
  end

  @doc """
  Wraps a list of violations into a check result.
  """
  @spec to_result([violation()]) :: check_result()
  def to_result([]), do: :ok
  def to_result(violations), do: {:violations, violations}

  @doc """
  Reads file content, returns empty string if file doesn't exist.
  """
  @spec read_file(String.t()) :: String.t()
  def read_file(path) do
    case File.read(path) do
      {:ok, content} -> content
      _ -> ""
    end
  end

  @doc """
  Line numbers (1-based, **in the file**) that the staged diff adds to `file`.

  Returns `nil` when there is no staged diff for the file — an untracked or
  unstaged file has no "added lines" to speak of, and callers should fall back to
  scanning everything rather than scanning nothing.

  🇨🇿 **Proč to existuje**: dřívější přístup slepil přidané řádky do jednoho proudu
  bez jejich pozic, takže „řádek 3" znamenalo „třetí přidaný řádek", ne třetí řádek
  souboru. Kontroly, které se dívají na sousední řádek (typovaný `rescue` má
  klauzuli na dalším řádku) pak četly nesouvisející hunk, a hlášená čísla řádků
  i dosah `# ZERO:*_OK` markerů mířily jinam.
  """
  @spec changed_line_numbers(String.t()) :: MapSet.t(pos_integer()) | nil
  def changed_line_numbers(file) do
    case System.cmd("git", ["diff", "--cached", "-U0", file], stderr_to_stdout: true) do
      {output, 0} -> parse_added_line_numbers(output)
      _ -> nil
    end
  end

  @doc """
  Walks a unified diff, tracking the new-file line counter through each hunk
  header (`@@ -a,b +c,d @@`) so every `+` line is recorded at its real position.

  Returns `nil` when the diff contains no hunk header — there is nothing to
  count from, which callers treat as "no staged diff" rather than "no changes".

  Public so the position arithmetic can be tested directly against synthetic
  diffs, without a repository fixture.
  """
  @spec parse_added_line_numbers(String.t()) :: MapSet.t(pos_integer()) | nil
  def parse_added_line_numbers(diff) do
    diff
    |> String.split("\n")
    |> Enum.reduce({MapSet.new(), nil}, &accumulate_added_line/2)
    |> case do
      {_added, nil} -> nil
      {added, _cursor} -> added
    end
  end

  @spec accumulate_added_line(String.t(), {MapSet.t(pos_integer()), pos_integer() | nil}) ::
          {MapSet.t(pos_integer()), pos_integer() | nil}
  defp accumulate_added_line(line, {added, cursor}) do
    cond do
      hunk_start = hunk_new_start(line) ->
        {added, hunk_start}

      # Nothing counts before the first hunk header — there is no position to
      # count from. The `+++ b/path` header lives in that preamble, so it is
      # skipped here rather than by matching on "+++": once a hunk has started,
      # a line rendered as `+++i;` is an ADDED line whose content begins with
      # `++`, and treating it as a header would drop it and shift every later
      # position by one.
      cursor == nil ->
        {added, cursor}

      String.starts_with?(line, "+") ->
        {MapSet.put(added, cursor), cursor + 1}

      # Removals do not advance the new-file counter.
      String.starts_with?(line, "-") ->
        {added, cursor}

      # `\ No newline at end of file` annotates the preceding line rather than
      # being one; counting it would shift every subsequent position by one.
      String.starts_with?(line, "\\") ->
        {added, cursor}

      true ->
        # Context lines do advance it. `-U0` should not emit any, but a caller
        # passing a wider diff must not silently skew every later line number.
        {added, cursor + 1}
    end
  end

  @spec hunk_new_start(String.t()) :: pos_integer() | nil
  defp hunk_new_start(line) do
    case Regex.run(~r/^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@/, line) do
      [_, start] -> String.to_integer(start)
      nil -> nil
    end
  end

  @doc """
  Lines to scan, each carrying its **line number in the file**: `[{line, text}]`.

  In `--changed` mode only the newly-added lines are returned, which keeps
  pre-existing violations in untouched code from being reported. The numbering
  stays absolute, so a reported violation points at the real location,
  `# ZERO:*_OK` markers resolve against the right lines, and a check may
  legitimately consult a neighbouring line in the file.

  Untracked or unstaged files have no staged diff to narrow by, so everything is
  scanned rather than nothing.

  Exemption markers are always checked against the full file content.
  """
  @spec scannable_lines(String.t(), keyword()) :: [{pos_integer(), String.t()}]
  def scannable_lines(file, opts) do
    if opts[:changed] do
      case changed_line_numbers(file) do
        # Untracked or unstaged — nothing to narrow by, so scan everything.
        nil ->
          numbered(read_file(file))

        changed ->
          # Read the INDEX, not the working tree. changed_line_numbers/1 derives
          # its positions from `git diff --cached`, so mixing in working-tree
          # content would misalign every line as soon as unstaged edits sit on top
          # of staged ones (`git add -p`). The commit gate judges what is about to
          # be committed, which is the index.
          file
          |> staged_content()
          |> numbered()
          |> Enum.filter(fn {line, _text} -> MapSet.member?(changed, line) end)
      end
    else
      numbered(read_file(file))
    end
  end

  @doc """
  File content as staged in the index, falling back to the working tree when the
  path is not in the index (untracked, or deleted from the index).
  """
  @spec staged_content(String.t()) :: String.t()
  def staged_content(file) do
    case System.cmd("git", ["show", ":#{file}"], stderr_to_stdout: true) do
      {content, 0} -> content
      _ -> read_file(file)
    end
  end

  @spec numbered(String.t()) :: [{pos_integer(), String.t()}]
  defp numbered(content) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.map(fn {text, line} -> {line, text} end)
  end

  @doc """
  Whole source a pillar should scan, as one string with intact line numbering.

  For checks that need surrounding context (a multi-line construct, an enclosing
  `Enum` call) the added lines alone are not enough to decide anything, so this
  hands back the complete text either way. In `--changed` mode that text comes
  from the index, matching what is about to be committed; narrow the *result*
  with `only_changed_lines/3` rather than narrowing the input.

  Use `scannable_lines/2` instead when a check is purely line-local.
  """
  @spec scan_source(String.t(), keyword()) :: String.t()
  def scan_source(file, opts) do
    if opts[:changed], do: staged_content(file), else: read_file(file)
  end

  @doc """
  Drops violations on lines this commit did not touch.

  The counterpart to `scan_source/2`: scan with full context, then report only
  what the commit is responsible for. File-scope violations (`line: nil`) survive
  — the file is staged, so they are this commit's to answer for.

  Outside `--changed` mode, or when the file has no staged diff to narrow by
  (untracked, unstaged), everything is kept.
  """
  @spec only_changed_lines([violation()], String.t(), keyword()) :: [violation()]
  def only_changed_lines(violations, file, opts) do
    changed = if opts[:changed], do: changed_line_numbers(file)

    if changed do
      Enum.filter(violations, fn v -> v.line == nil or MapSet.member?(changed, v.line) end)
    else
      violations
    end
  end

  @doc """
  Checks if changes are comment-only (no code changes).
  Returns false if the file is not tracked by git (always check untracked files).

  ⚠️ Spawns two git subprocesses per call. Inside a per-file/per-pillar loop that
  multiplies into `files × pillars × 2` processes — the 2026-08-30 CI timeout was
  exactly this (≈138k spawns for a full scan that answered `false` every time,
  because a CI checkout has a clean index). Hot paths must use
  `comment_only_changes?/2` with the set precomputed once by
  `comment_only_staged_files/0`; this arity stays as the semantic reference
  implementation and the fallback for direct callers.
  """
  @spec comment_only_changes?(String.t()) :: boolean()
  def comment_only_changes?(file) do
    # If file is not tracked by git, it's new — always check it
    case System.cmd("git", ["ls-files", "--error-unmatch", file], stderr_to_stdout: true) do
      {_, 0} -> staged_diff_comment_only?(file)
      _ -> false
    end
  end

  @doc """
  Precomputed-set variant of `comment_only_changes?/1` for per-file hot paths.

  When the caller's `opts` carry `:comment_only` (a `MapSet` built once per task
  invocation by `comment_only_staged_files/0`), this is a pure in-memory
  membership test — zero subprocesses. Without the key it falls back to the
  per-file reference implementation, so pillar modules invoked directly (tests,
  ad-hoc calls) keep the exact historical behavior.
  """
  @spec comment_only_changes?(String.t(), keyword()) :: boolean()
  def comment_only_changes?(file, opts) when is_list(opts) do
    case Keyword.fetch(opts, :comment_only) do
      {:ok, %MapSet{} = precomputed} -> MapSet.member?(precomputed, file)
      _ -> comment_only_changes?(file)
    end
  end

  @doc """
  The set of files whose staged changes are comment-only, computed with a
  bounded number of git subprocesses: one `git diff --cached --name-only` for
  the candidate list plus one `git diff --cached -U0 <file>` per staged file.
  With a clean index (every CI full scan) that is exactly one subprocess,
  independent of how many files or pillars will consult the result.

  Only files with a staged ACMR change can be comment-only under the
  `comment_only_changes?/1` contract: an untracked file fails its `ls-files`
  gate and a tracked-but-unstaged file has an empty `--cached` diff, and both
  answer `false`. Every file with a staged change is in the index, so the
  per-file `ls-files` gate is subsumed by the candidate list. Deletions (`D`)
  answer `false` either way and are filtered out rather than diffed.

  If git itself fails, the set is empty — nothing gets skipped, matching the
  fail-closed `false` of the reference implementation.

  Since #2055 step 1 the classifier answers `false` for every staged change, so
  the set is empty in practice; the comment on the private classifier explains
  why and names the open decision.
  """
  @spec comment_only_staged_files() :: MapSet.t(String.t())
  def comment_only_staged_files do
    args = ["diff", "--cached", "--name-only", "-z", "--diff-filter=ACMR"]

    case System.cmd("git", args, stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split(<<0>>, trim: true)
        |> Enum.filter(&staged_diff_comment_only?/1)
        |> MapSet.new()

      _ ->
        MapSet.new()
    end
  end

  # The porcelain `git diff` honours user configuration that rewrites its output:
  # `color.ui=always` prefixes every line with an escape sequence, `diff.external`
  # hands the diff to another program, and a textconv driver replaces the content.
  # Any of them leaves no line that begins with `+`/`-`. The flags pin the plain
  # unified format. They come after `-U0` so the argv still contains the
  # contiguous `diff --cached -U0` signature that the spawn-bound tests count.
  @classifier_diff_args [
    "diff",
    "--cached",
    "-U0",
    "--no-color",
    "--no-ext-diff",
    "--no-textconv",
    "--"
  ]

  # Classifies the staged diff of one file for the comment-only skip that ten
  # pillars consult (DOCS, M5M, NMND, NMSC, NWB, OTEL, PERF, SEAL, TACH, ZERO).
  #
  # #2055, step 1: fail closed. The previous classifier never matched a real
  # comment edit: `String.trim_leading(line, "+-")` strips the literal string
  # "+-", so `+# comment` kept its prefix and counted as code. Every `true` it
  # returned was a file the pillars should have checked:
  #
  #   * a staged diff with no content line: a mode-only change, a binary
  #     modification ("Binary files ... differ"), a newly added empty file;
  #   * any staged diff once `color.ui=always`, `diff.external` or textconv had
  #     rewritten the output so that no line began with `+`/`-`;
  #   * content lines dropped as file headers because they began with `++`/`--`
  #     (the old filter matched the `+++`/`---` prefix anywhere in the diff);
  #   * added lines whose own text begins with `-` (`+-# x`, `+-`), which the
  #     literal "+-" strip turned into a comment or a blank.
  #
  # Now the output format is pinned (`@classifier_diff_args`), content lines come
  # only from hunk bodies (after an `@@` header), a diff without a content line
  # answers false, and no content line counts as a comment. The classifier
  # therefore answers false for every staged change.
  #
  # Whether a genuinely comment-only edit should be skipped at all — remove the
  # exemption, or classify comments properly — is the open decision on #2055.
  # This change takes neither side and widens nothing; deciding it means either
  # deleting this machinery or replacing `comment_line?/1`.
  @spec staged_diff_comment_only?(String.t()) :: boolean()
  defp staged_diff_comment_only?(file) do
    case System.cmd("git", @classifier_diff_args ++ [file], stderr_to_stdout: true) do
      {output, 0} -> output |> hunk_content_lines() |> only_comment_lines?()
      _ -> false
    end
  end

  # Nothing to classify (no hunk, so no content line) is not "comment-only": the
  # change still has to be checked.
  @spec only_comment_lines?([String.t()]) :: boolean()
  defp only_comment_lines?([]), do: false
  defp only_comment_lines?(lines), do: Enum.all?(lines, &comment_line?/1)

  # No content line is classified as a comment until #2055 settles the semantics
  # (see `staged_diff_comment_only?/1`).
  @spec comment_line?(String.t()) :: boolean()
  defp comment_line?(_line), do: false

  # The `+`/`-` lines inside hunk bodies, in order. File headers (`--- a/x`,
  # `+++ b/x`) sit before the first `@@` header and are never collected, so a
  # content line whose own text begins with `++` or `--` is kept rather than
  # mistaken for a header.
  @spec hunk_content_lines(String.t()) :: [String.t()]
  defp hunk_content_lines(diff) do
    diff
    |> String.split("\n")
    |> Enum.reduce({[], false}, &collect_hunk_content_line/2)
    |> elem(0)
    |> Enum.reverse()
  end

  @spec collect_hunk_content_line(String.t(), {[String.t()], boolean()}) ::
          {[String.t()], boolean()}
  defp collect_hunk_content_line(line, {acc, in_hunk?}) do
    cond do
      hunk_new_start(line) != nil -> {acc, true}
      String.starts_with?(line, "diff --git ") -> {acc, false}
      in_hunk? and String.starts_with?(line, ["+", "-"]) -> {[line | acc], true}
      true -> {acc, in_hunk?}
    end
  end

  @doc """
  Scans content for a regex pattern, returns list of {line_number, line_content}.
  """
  @spec scan_lines(String.t(), Regex.t()) :: [{non_neg_integer(), String.t()}]
  def scan_lines(content, pattern) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _idx} -> Regex.match?(pattern, line) end)
    |> Enum.map(fn {line, idx} -> {idx, line} end)
  end

  @doc """
  Discovers all public modules in an app directory via AST parsing.
  """
  @spec discover_modules(String.t()) :: [String.t()]
  def discover_modules(app_dir) do
    Path.wildcard(Path.join([app_dir, "lib", "**", "*.ex"]))
    |> Enum.flat_map(fn path ->
      case File.read(path) do
        {:ok, content} -> extract_module_names(content)
        _ -> []
      end
    end)
    |> Enum.sort()
    |> Enum.uniq()
  end

  defp extract_module_names(content) do
    case Code.string_to_quoted(content,
           warn_on_unnecessary_quotes: false,
           columns: false,
           token_metadata: false
         ) do
      {:ok, ast} -> walk_ast_for_modules(ast)
      _ -> []
    end
  end

  defp walk_ast_for_modules({:defmodule, _, [{:__aliases__, _, parts} | rest]}) do
    mod_name = Enum.map_join(parts, ".", &to_string/1)

    nested =
      case rest do
        [[do: block]] -> walk_ast_for_modules(block)
        _ -> []
      end

    [mod_name | nested]
  end

  defp walk_ast_for_modules({:__block__, _, children}) when is_list(children) do
    Enum.flat_map(children, &walk_ast_for_modules/1)
  end

  defp walk_ast_for_modules(_), do: []
end

# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Helpers.GitCommandError do
  @moduledoc """
  Raised when a git invocation that determines a pillar's input set fails.

  Carries git's own stderr so the operator sees the actual cause (`index.lock`
  contention, a leaked `GIT_DIR`, a corrupt index) rather than a generic
  "enforcement failed". Structured rather than a bare string raise, per the ZERO
  pillar: the fields are what a hook wrapper or CI reporter needs to classify the
  failure without re-parsing prose.
  """

  @typedoc "Exit status and captured output of the failed git invocation."
  @type t :: %__MODULE__{
          message: String.t(),
          command: String.t(),
          exit_status: non_neg_integer(),
          output: String.t()
        }

  defexception [:message, :command, :exit_status, :output]

  # Git's own diagnosis leads with the cause ("fatal: not a git repository",
  # "fatal: Unable to create '.../index.lock'"), so the head of the output is the
  # part an operator needs. A `git diff` run outside a repository answers with a
  # full usage dump instead, which would bury the message — hence the cap. The
  # untruncated text stays on `:output` for anything reading the struct.
  @output_preview_lines 20

  @impl true
  @spec exception(keyword()) :: t()
  def exception(opts) do
    command = Keyword.fetch!(opts, :command)
    exit_status = Keyword.fetch!(opts, :exit_status)
    output = Keyword.get(opts, :output, "")

    %__MODULE__{
      command: command,
      exit_status: exit_status,
      output: output,
      message: build_message(command, exit_status, output)
    }
  end

  @spec build_message(String.t(), non_neg_integer(), String.t()) :: String.t()
  defp build_message(command, exit_status, output) do
    """
    Doctrine enforcement could not determine its input set.

        #{command}

    exited with status #{exit_status}. Git said:

    #{indent(preview(output))}

    The staged file set is unknown, so no pillar has been checked. This is NOT a
    pass — treat it as a blocked commit and fix the git state (stale index.lock,
    a GIT_DIR inherited from another worktree, a corrupt index) before retrying.
    """
  end

  @spec preview(String.t()) :: String.t()
  defp preview(output) do
    trimmed = String.trim(output)

    if trimmed == "" do
      "(git produced no output)"
    else
      lines = String.split(trimmed, "\n")

      case Enum.split(lines, @output_preview_lines) do
        {shown, []} -> Enum.join(shown, "\n")
        {shown, rest} -> Enum.join(shown ++ ["… (#{length(rest)} more line(s))"], "\n")
      end
    end
  end

  @spec indent(String.t()) :: String.t()
  defp indent(text) do
    text
    |> String.split("\n")
    |> Enum.map_join("\n", &("    " <> &1))
    |> String.trim_leading()
  end
end
