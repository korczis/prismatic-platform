defmodule Prismatic.Healing.AutoCommitter do
  @moduledoc """
  Automatic git committer for auto-fixed warnings.

  ## Features

  - Conventional commit message generation
  - Batch commits for multiple related fixes
  - Safe commit with pre-flight checks
  - Co-authored-by Claude annotation

  ## Usage

      # Commit a single fix
      {:ok, sha} = AutoCommitter.commit_fix(%{file: "lib/foo.ex", action: "added @impl"})

      # Batch commit multiple fixes
      {:ok, sha} = AutoCommitter.commit_batch([fix1, fix2, fix3])

  """

  require Logger

  @commit_footer """
  🤖 Generated with [Claude Code](https://claude.com/claude-code)

  Co-Authored-By: Claude <noreply@anthropic.com>
  """

  @type fix_changes :: %{
          file: String.t(),
          line: integer() | nil,
          action: String.t()
        }

  @type commit_result :: {:ok, sha :: String.t()} | {:error, reason :: term()}

  @doc """
  Commit a single fix with auto-generated commit message.
  """
  @spec commit_fix(fix_changes()) :: commit_result()
  def commit_fix(changes) do
    file = Map.get(changes, :file, "unknown")
    _action = Map.get(changes, :action, "auto-fix")

    # Stage the file
    case stage_file(file) do
      :ok ->
        # Generate commit message
        message = generate_commit_message(:single, [changes])

        # Commit
        commit(message)

      {:error, reason} ->
        {:error, {:staging_failed, reason}}
    end
  end

  @doc """
  Commit multiple fixes in a single commit.
  """
  @spec commit_batch(list(fix_changes())) :: commit_result()
  def commit_batch([]), do: {:error, :no_changes}

  def commit_batch(changes_list) do
    # Stage all files
    files = changes_list |> Enum.map(&Map.get(&1, :file)) |> Enum.uniq()

    staging_results =
      Enum.map(files, fn file ->
        {file, stage_file(file)}
      end)

    failed = Enum.filter(staging_results, fn {_, result} -> result != :ok end)

    if Enum.empty?(failed) do
      message = generate_commit_message(:batch, changes_list)
      commit(message)
    else
      {:error, {:staging_failed, failed}}
    end
  end

  @doc """
  Check if there are staged changes to commit.
  """
  @spec has_staged_changes?() :: boolean()
  def has_staged_changes? do
    case System.cmd("git", ["diff", "--cached", "--quiet"], stderr_to_stdout: true) do
      {_, 0} -> false
      {_, 1} -> true
      _ -> false
    end
  end

  @doc """
  Get the current git status.
  """
  @spec git_status() :: {:ok, String.t()} | {:error, term()}
  def git_status do
    case System.cmd("git", ["status", "--porcelain"], stderr_to_stdout: true) do
      {output, 0} -> {:ok, output}
      {error, _} -> {:error, error}
    end
  end

  # Private functions

  defp stage_file(file) do
    case System.cmd("git", ["add", file], stderr_to_stdout: true) do
      {_, 0} ->
        Logger.debug("[AutoCommitter] Staged: #{file}")
        :ok

      {error, _} ->
        Logger.warning("[AutoCommitter] Failed to stage #{file}: #{error}")
        {:error, error}
    end
  end

  defp commit(message) do
    # Use HEREDOC-style commit for proper formatting
    case System.cmd("git", ["commit", "-m", message], stderr_to_stdout: true) do
      {output, 0} ->
        # Extract commit SHA from output
        sha = extract_commit_sha(output)
        Logger.info("[AutoCommitter] Committed: #{sha}")
        {:ok, sha}

      {error, _} ->
        Logger.warning("[AutoCommitter] Commit failed: #{error}")
        {:error, error}
    end
  end

  defp generate_commit_message(:single, [changes]) do
    file = Map.get(changes, :file, "unknown")
    action = Map.get(changes, :action, "auto-fix")
    line = Map.get(changes, :line)

    # Get category from file path
    category = extract_category(file)

    location = if line, do: ":#{line}", else: ""

    """
    fix(#{category}): Auto-fix warning in #{Path.basename(file)}#{location}

    #{String.capitalize(action)}

    File: #{file}

    #{@commit_footer}
    """
  end

  defp generate_commit_message(:batch, changes_list) do
    # Group by category
    by_category =
      changes_list
      |> Enum.group_by(fn changes ->
        extract_category(Map.get(changes, :file, "unknown"))
      end)

    categories = Map.keys(by_category)

    scope =
      if Enum.count(categories) == 1 do
        hd(categories)
      else
        "healing"
      end

    files_count = Enum.count(changes_list)
    files_summary = summarize_files(changes_list)

    """
    fix(#{scope}): Auto-fix #{files_count} warnings

    Fixed warnings:
    #{files_summary}

    #{@commit_footer}
    """
  end

  defp extract_category(file_path) do
    cond do
      String.contains?(file_path, "/healing/") -> "healing"
      String.contains?(file_path, "/agents/") -> "agents"
      String.contains?(file_path, "/mcp/") -> "mcp"
      String.contains?(file_path, "/osint/") -> "osint"
      String.contains?(file_path, "/investigations/") -> "investigations"
      String.contains?(file_path, "/storage/") -> "storage"
      String.contains?(file_path, "/llm/") -> "llm"
      String.contains?(file_path, "/web/") -> "web"
      String.contains?(file_path, "_test.exs") -> "test"
      true -> "core"
    end
  end

  defp summarize_files(changes_list) do
    changes_list
    |> Enum.map(fn changes ->
      file = Map.get(changes, :file, "unknown")
      action = Map.get(changes, :action, "fix")
      line = Map.get(changes, :line)

      location = if line, do: ":#{line}", else: ""
      "- #{Path.basename(file)}#{location}: #{action}"
    end)
    |> Enum.join("\n")
  end

  defp extract_commit_sha(output) do
    case Regex.run(~r/\[[\w-]+\s+([a-f0-9]+)\]/, output) do
      [_, sha] -> sha
      _ -> "unknown"
    end
  end
end
