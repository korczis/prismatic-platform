defmodule Knowledge.Source.GitTimeoutError do
  @moduledoc """
  Raised when `git ls-files` does not complete within `@git_timeout_ms`
  (see `Knowledge.Source`).

  `System.cmd/3` has no built-in timeout; this wraps the call in a
  supervised `Task` so a hung invocation (corrupted `.git/index`, a
  network-mounted worktree that stalls, etc.) fails `mix knowledge.sync`
  loudly after a bounded wait instead of hanging the task indefinitely
  with no feedback — an AI review finding. Note this bounds how long
  discovery *waits*; it does not guarantee the underlying `git` OS process
  is killed (Elixir has no portable way to do that for a `System.cmd`
  child without a Port-based rewrite, judged out of scope for what is, in
  practice, always a sub-second call).
  """
  defexception [:root, :timeout_ms]

  @impl true
  def message(%__MODULE__{root: root, timeout_ms: timeout_ms}) do
    "git ls-files in #{root} did not complete within #{timeout_ms}ms"
  end
end

defmodule Knowledge.Source.GitError do
  @moduledoc """
  Raised when `git ls-files` fails (non-zero exit) during source discovery.

  MUST be raised rather than swallowed into an empty file list — the
  previous implementation returned `[]` on any git failure, which
  `discover/1`/`curated_core/1` would then treat as "the repository
  genuinely has zero matching files" rather than "discovery itself
  failed". Left unfixed, a transient git error (wrong cwd, corrupted
  index, git not on PATH) would make `mix knowledge.sync` silently
  produce an empty/stale vault instead of failing loudly — caught by an
  AI review pass on this same change.
  """
  defexception [:root, :exit_code, :output]

  @impl true
  def message(%__MODULE__{root: root, exit_code: exit_code, output: output}) do
    "git ls-files failed in #{root} (exit #{exit_code}): #{String.trim(output)}"
  end
end

defmodule Knowledge.Source do
  @moduledoc """
  Source discovery: walks the repository (via `git ls-files`, so it only
  ever sees tracked, non-ignored files — no need to hand-roll exclusion
  globs for `_build/`, `deps/`, `node_modules/`, etc.) and classifies paths
  into the curated-core vault scope.

  ## Curated-core scope (Phase 1 decision, 2026-08-23)

  The corpus is 21,714 tracked Markdown files. Rendering all of them as
  individual Obsidian notes would produce an unnavigable graph and mostly
  duplicate/near-duplicate agent-definition boilerplate. The curated-core
  scope covers the documents that carry unique architectural, historical,
  and decision-making knowledge:

    * `docs/**`                      — architecture, guides, reports, research, roadmaps
    * `docs/adrs/**`, `**/adr*/**`   — Architecture Decision Records (custom frontmatter)
    * `.aiad/policies/**`            — the 23-pillar doctrine policy files (Decisions)
    * top-level `*.md`               — README, AGENTS.md, CHANGELOG.md, CLAUDE.md, etc.
    * `apps/*/README*`               — one README per umbrella app (component anchor)
    * `apps/*/docs/**`               — app-local architecture/design docs
    * `.aiad/prompts/**`             — first-class AIAD prompt templates (spec §27)

  Explicitly OUT of curated-core scope (still counted, not rendered as notes):

    * `.claude/session-context/**` and `.claude/archives/**/session-context/**`
      (1,030 + archived session logs — surfaced as a compact timeline index, not
      one note per session)
    * `.claude/skills/**` (236 files — Claude Code skill defs, not knowledge-base prose)
    * `garden/` submodule (excluded platform-wide per project convention)
    * nested `apps/**/lib/**/README*` (module-local READMEs — too granular for
      standalone notes per spec §10; folded into the owning app's note as a
      `Related documentation` list in a later pass, not Phase 1)
    * `docs/generated/**` (ExDoc/tool-generated output, not source-of-truth)

  This module returns *classified* discovery results; it does not itself
  decide whether a class is "in scope" for rendering — that's
  `Knowledge.Extractor.Markdown`'s job, driven by `scope: :curated_core |
  :all`.
  """

  @exclude_dirs ~w(
    .git node_modules deps _build vendor target dist build coverage tmp
    .cache garden
  )

  @curated_core_globs [
    ~r{^docs/},
    ~r{^\.aiad/policies/},
    ~r{^\.aiad/prompts/},
    ~r{^[^/]+\.md$},
    ~r{^apps/[^/]+/README},
    ~r{^apps/[^/]+/docs/}
  ]

  @session_context_globs [
    ~r{^\.claude/session-context/},
    ~r{^\.claude/session-context-archive/},
    ~r/^\.claude\/archives\/\d{4}\/session-context\//
  ]

  @doc """
  List all tracked Markdown files under `root`, classified by scope.

  Returns a list of `%{path: relative_path, class: :curated_core | :session_context | :excluded}`.
  """
  @spec discover(String.t()) :: [%{path: String.t(), class: atom()}]
  def discover(root) do
    root
    |> git_ls_files()
    |> Enum.reject(&excluded_dir?/1)
    |> Enum.filter(&markdown?/1)
    |> Enum.map(fn path -> %{path: path, class: classify(path)} end)
  end

  @doc "Only the curated-core subset, ready for extraction."
  @spec curated_core(String.t()) :: [String.t()]
  def curated_core(root) do
    root
    |> discover()
    |> Enum.filter(&(&1.class == :curated_core))
    |> Enum.map(& &1.path)
    |> Enum.sort()
  end

  @doc "Session-context / archive paths, for the compact timeline index (not per-file notes)."
  @spec session_context(String.t()) :: [String.t()]
  def session_context(root) do
    root
    |> discover()
    |> Enum.filter(&(&1.class == :session_context))
    |> Enum.map(& &1.path)
    |> Enum.sort()
  end

  @spec classify(String.t()) :: :curated_core | :session_context | :excluded
  def classify(path) do
    cond do
      Enum.any?(@session_context_globs, &Regex.match?(&1, path)) -> :session_context
      nested_module_readme?(path) -> :excluded
      generated_docs?(path) -> :excluded
      claude_skills?(path) -> :excluded
      Enum.any?(@curated_core_globs, &Regex.match?(&1, path)) -> :curated_core
      true -> :excluded
    end
  end

  defp nested_module_readme?(path) do
    Regex.match?(~r{^apps/[^/]+/lib/.*README}i, path)
  end

  defp generated_docs?(path), do: String.starts_with?(path, "docs/generated/")
  defp claude_skills?(path), do: String.starts_with?(path, ".claude/skills/")

  defp markdown?(path), do: String.ends_with?(path, ".md") or String.ends_with?(path, ".markdown")

  defp excluded_dir?(path) do
    [first | _] = Path.split(path)
    first in @exclude_dirs
  end

  # git ls-files is a sub-second call on every repo this has been run
  # against, but has no built-in timeout via System.cmd/3 — bounded so a
  # hung invocation fails loudly instead of blocking `mix knowledge.sync`
  # forever with no feedback. Overridable via application env so tests can
  # exercise the timeout branch without a real 30s wait.
  @default_git_timeout_ms 30_000

  defp git_timeout_ms do
    Application.get_env(:knowledge, :git_timeout_ms, @default_git_timeout_ms)
  end

  defp git_ls_files(root) do
    task = Task.async(fn -> System.cmd("git", ["ls-files"], cd: root, stderr_to_stdout: true) end)
    timeout = git_timeout_ms()

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, {output, 0}} ->
        output |> String.split("\n", trim: true)

      {:ok, {output, exit_code}} ->
        raise Knowledge.Source.GitError, root: root, exit_code: exit_code, output: output

      nil ->
        raise Knowledge.Source.GitTimeoutError, root: root, timeout_ms: timeout
    end
  end
end
