defmodule Prismatic.Dev.GitFixture do
  @moduledoc """
  Test helper: throwaway git repositories (main root + linked worktree) with
  an optional worktree registry, mirroring the layout `scripts/wt` produces.
  """

  alias Prismatic.Dev.Validation.GitEnv

  @env GitEnv.scrubbed() ++
         [
           {"GIT_AUTHOR_NAME", "fixture"},
           {"GIT_AUTHOR_EMAIL", "fixture@example.invalid"},
           {"GIT_COMMITTER_NAME", "fixture"},
           {"GIT_COMMITTER_EMAIL", "fixture@example.invalid"},
           {"GIT_CONFIG_GLOBAL", "/dev/null"},
           {"GIT_CONFIG_NOSYSTEM", "1"}
         ]

  @doc "Run git in `cwd`, raising on failure; returns trimmed stdout."
  @spec git!(String.t(), [String.t()]) :: String.t()
  def git!(cwd, args) do
    case System.cmd("git", args, cd: cwd, env: @env, stderr_to_stdout: true) do
      {out, 0} -> String.trim(out)
      {out, code} -> raise "git #{Enum.join(args, " ")} failed (#{code}): #{out}"
    end
  end

  @doc """
  Initialise a main repository under `dir` with one commit containing
  `files` (a map of relative path → content). Returns its canonical path.
  """
  @spec init_main!(String.t(), %{optional(String.t()) => String.t()}) :: String.t()
  def init_main!(dir, files \\ %{"README.md" => "fixture\n"}) do
    File.mkdir_p!(dir)
    git!(dir, ["init", "-q", "-b", "main"])
    write_files!(dir, files)
    git!(dir, ["add", "-A"])
    git!(dir, ["commit", "-q", "-m", "fixture"])
    canonical(dir)
  end

  @doc "Add a linked worktree on a fresh branch; returns its canonical path."
  @spec add_worktree!(String.t(), String.t(), String.t()) :: String.t()
  def add_worktree!(main_root, path, branch) do
    File.mkdir_p!(Path.dirname(path))
    git!(main_root, ["worktree", "add", "-q", "-b", branch, path])
    canonical(path)
  end

  @doc "Write a registry entry under `<main_root>/.claude/worktrees/active/<id>.json`."
  @spec register!(String.t(), String.t(), String.t(), keyword()) :: String.t()
  def register!(main_root, id, path, extra \\ []) do
    dir = Path.join([main_root, ".claude", "worktrees", "active"])
    File.mkdir_p!(dir)
    file = Path.join(dir, id <> ".json")

    entry =
      %{
        "schema_version" => 1,
        "id" => id,
        "path" => path,
        "branch" => Keyword.get(extra, :branch, "wt/#{id}"),
        "base_branch" => "main",
        "base_commit" => Keyword.get(extra, :base_commit, git!(main_root, ["rev-parse", "HEAD"])),
        "status" => "active"
      }

    File.write!(file, JSON.encode!(entry))
    file
  end

  @doc "Write files (relative path → content) under `root`."
  @spec write_files!(String.t(), %{optional(String.t()) => String.t()}) :: :ok
  def write_files!(root, files) do
    Enum.each(files, fn {rel, content} ->
      target = Path.join(root, rel)
      File.mkdir_p!(Path.dirname(target))
      File.write!(target, content)
    end)
  end

  @doc "Physical path (symlinks resolved), like `pwd -P`."
  @spec canonical(String.t()) :: String.t()
  def canonical(path) do
    {out, 0} = System.cmd("pwd", ["-P"], cd: path, env: [])
    String.trim(out)
  end
end
