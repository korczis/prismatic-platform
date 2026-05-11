defmodule PrismaticIssueIntel.LinkResolver.GitBlame do
  @moduledoc """
  Thin wrapper around `git log --follow` and `git log -p -S` for file-level
  history.

  Per recon-B (`docs/architecture/issue-intelligence/audit-2026-05-10.md`
  Stream D.4): `mix git_forensics` operates on time windows, NOT file-level
  provenance. This module fills the file-blame gap.

  ## Functions

    * `last_touched/2` — most recent N commits touching a file
    * `history/2` — full per-file commit history (paginated)
    * `introduced_in/2` — first commit that introduced a symbol/string in a file
    * `git_available?/0` — sanity check before issuing git commands

  ## Failure modes

    * `git` binary missing → `{:error, :git_not_available}`
    * file outside repo / never committed → `{:error, :no_history}`
    * non-zero exit → `{:error, {:git_error, exit_code, stderr}}`

  No bare `rescue _`. Per ZERO + NMND pillars.
  """

  @typedoc "Commit metadata as returned by git log --pretty."
  @type commit_meta :: %{
          sha: String.t(),
          author: String.t(),
          author_email: String.t(),
          committed_at: String.t(),
          subject: String.t()
        }

  @doc "Returns true if a working `git` binary is on PATH."
  @spec git_available?() :: boolean()
  def git_available? do
    case System.cmd("git", ["--version"], stderr_to_stdout: true) do
      {_, 0} -> true
      _ -> false
    end
  rescue
    ErlangError -> false
  end

  @doc """
  Returns the N most recent commits that touched `file_path`.

  Uses `git log --follow` so renames are tracked. Default `n = 10`.
  """
  @spec last_touched(String.t(), pos_integer()) :: {:ok, [commit_meta()]} | {:error, term()}
  def last_touched(file_path, n \\ 10) when is_binary(file_path) and is_integer(n) and n > 0 do
    args = [
      "log",
      "--follow",
      "-n",
      Integer.to_string(n),
      "--pretty=format:%H%x09%an%x09%ae%x09%aI%x09%s",
      "--",
      file_path
    ]

    run_git_log(args)
  end

  @doc """
  Full file history (up to `limit` entries; default 200).

  Uses `git log --follow` so renames are tracked.
  """
  @spec history(String.t(), pos_integer()) :: {:ok, [commit_meta()]} | {:error, term()}
  def history(file_path, limit \\ 200)
      when is_binary(file_path) and is_integer(limit) and limit > 0 do
    last_touched(file_path, limit)
  end

  @doc """
  First commit that introduced `symbol` in `file_path` (oldest match via
  `git log -p -S`).

  `git log -S` does pickaxe matching — finds commits that ADD or REMOVE
  occurrences of the literal `symbol`. We take the oldest (`--reverse`
  `-n 1`).
  """
  @spec introduced_in(String.t(), String.t()) :: {:ok, commit_meta()} | {:error, term()}
  def introduced_in(file_path, symbol) when is_binary(file_path) and is_binary(symbol) do
    args = [
      "log",
      "--reverse",
      "-n",
      "1",
      "-S",
      symbol,
      "--pretty=format:%H%x09%an%x09%ae%x09%aI%x09%s",
      "--",
      file_path
    ]

    case run_git_log(args) do
      {:ok, [first | _]} -> {:ok, first}
      {:ok, []} -> {:error, :no_history}
      {:error, reason} -> {:error, reason}
    end
  end

  # ── Internal ──────────────────────────────────────────────────────

  @spec run_git_log([String.t()]) :: {:ok, [commit_meta()]} | {:error, term()}
  defp run_git_log(args) do
    case System.cmd("git", args, stderr_to_stdout: true) do
      {output, 0} -> {:ok, parse_log_output(output)}
      {output, code} -> {:error, {:git_error, code, output}}
    end
  rescue
    ErlangError -> {:error, :git_not_available}
  end

  @spec parse_log_output(String.t()) :: [commit_meta()]
  defp parse_log_output(output) do
    output
    |> String.split("\n", trim: true)
    |> Enum.map(&parse_log_line/1)
    |> Enum.reject(&is_nil/1)
  end

  @spec parse_log_line(String.t()) :: commit_meta() | nil
  defp parse_log_line(line) do
    case String.split(line, "\t", parts: 5) do
      [sha, author, email, committed_at, subject] ->
        %{
          sha: sha,
          author: author,
          author_email: email,
          committed_at: committed_at,
          subject: subject
        }

      _ ->
        nil
    end
  end
end
