defmodule AppIde.Git.Client do
  @moduledoc """
  Wrapper around git CLI commands.
  """

  require Logger

  @doc """
  Returns the git status of the given repository path.
  Returns {:ok, %{staged: [file], unstaged: [file], untracked: [file]}}
  """
  def status(repo_path) do
    case run_git(repo_path, ["status", "--porcelain"]) do
      {:ok, output} ->
        parse_status(output)

      error ->
        error
    end
  end

  @doc """
  Stages a file.
  """
  def stage(repo_path, file) do
    run_git(repo_path, ["add", file])
  end

  @doc """
  Unstages a file (reset HEAD).
  """
  def unstage(repo_path, file) do
    run_git(repo_path, ["restore", "--staged", file])
  end

  @doc """
  Commits staged changes.
  """
  def commit(repo_path, message) do
    # Escape quotes in message? System.cmd should handle args safely.
    run_git(repo_path, ["commit", "-m", message])
  end

  # Private Helpers

  defp run_git(repo_path, args) do
    # Ensure repo_path exists
    if File.dir?(repo_path) do
      # We need to run git inside the repo
      opts = [cd: repo_path, stderr_to_stdout: true]

      case System.cmd("git", args, opts) do
        {output, 0} ->
          {:ok, String.trim(output)}

        {output, code} ->
          Logger.error("Git command failed: git #{Enum.join(args, " ")} -> #{code}: #{output}")
          {:error, output}
      end
    else
      {:error, :invalid_repo_path}
    end
  end

  defp parse_status(output) do
    lines = String.split(output, "\n", trim: true)

    {staged, unstaged, untracked} =
      Enum.reduce(lines, {[], [], []}, fn line, {s, u, un} ->
        if String.length(line) >= 4 do
          code = String.slice(line, 0, 2)
          file = String.slice(line, 3, String.length(line)) |> String.trim()

          # XY format: X = staged, Y = unstaged/worktree
          x = String.at(code, 0)
          y = String.at(code, 1)

          # Classify
          cond do
            # Untracked
            x == "?" ->
              {s, u, [file | un]}

            # Staged (M, A, D, R, C)
            x != " " and x != "?" ->
              # If y is also modified/deleted, it appears in both lists potentially
              # But for simplicity, let's treat the file based on its primary status
              # Actually, a file can be both staged and unstaged.
              # Let's simplify: if X is set, it's staged. If Y is set, it's unstaged.
              new_s = [file | s]
              new_u = if y != " ", do: [file | u], else: u
              {new_s, new_u, un}

            # Unstaged only
            y != " " ->
              {s, [file | u], un}

            true ->
              {s, u, un}
          end
        else
          {s, u, un}
        end
      end)

    {:ok,
     %{
       staged: Enum.reverse(staged),
       unstaged: Enum.reverse(unstaged),
       untracked: Enum.reverse(untracked)
     }}
  end
end
