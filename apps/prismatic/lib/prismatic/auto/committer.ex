defmodule Prismatic.Auto.Committer do
  @moduledoc """
  Git operations for the Auto development loop.

  Handles branch creation, staging, committing with GitLab issue references,
  and pushing to remote. All commits follow GITL doctrine with proper
  conventional commit format and issue linkage.

  ## Commit Format

      type(scope): description

      Refs: #NNN
      Co-Authored-By: Claude <noreply@anthropic.com>

  ## Usage

      {:ok, sha} = Committer.commit_changes(work_item, %{
        type: "fix",
        scope: "auth",
        message: "resolve token expiration race condition"
      })
  """

  require Logger

  alias Prismatic.Auto.WorkItem

  @doc """
  Creates a feature branch for the work item.

  Branch name format: `auto/{iid}-{slug}`

  ## Examples

      iex> item = %Prismatic.Auto.WorkItem{id: "x", gitlab_iid: 42, title: "Fix login bug", status: :implementing}
      iex> {:ok, branch} = Prismatic.Auto.Committer.create_branch(item)
      iex> String.starts_with?(branch, "auto/42-")
      true
  """
  @spec create_branch(WorkItem.t()) :: {:ok, String.t()} | {:error, term()}
  def create_branch(%WorkItem{gitlab_iid: iid, title: title}) do
    slug =
      title
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9\s-]/, "")
      |> String.replace(~r/\s+/, "-")
      |> String.slice(0, 40)
      |> String.trim_trailing("-")

    branch_name = "auto/#{iid}-#{slug}"

    case System.cmd("git", ["checkout", "-b", branch_name], stderr_to_stdout: true) do
      {_output, 0} ->
        Logger.info("[Auto.Committer] Created branch: #{branch_name}")
        {:ok, branch_name}

      {output, _code} ->
        # Branch may already exist, try checkout
        case System.cmd("git", ["checkout", branch_name], stderr_to_stdout: true) do
          {_output, 0} ->
            {:ok, branch_name}

          _ ->
            {:error, "Failed to create/checkout branch #{branch_name}: #{String.trim(output)}"}
        end
    end
  end

  @doc """
  Commits staged changes with GITL-compliant message and issue reference.

  ## Options

  - `:type` - Commit type (feat, fix, refactor, docs, test, chore)
  - `:scope` - Commit scope (optional)
  - `:message` - Commit description
  - `:close` - Whether to use "Closes" instead of "Refs" (default: false)

  ## Examples

      iex> item = %Prismatic.Auto.WorkItem{id: "x", gitlab_iid: 42, title: "Fix bug", status: :committing}
      iex> opts = %{type: "fix", scope: "auth", message: "resolve token race condition"}
      iex> Prismatic.Auto.Committer.format_commit_message(item, opts)
      "fix(auth): resolve token race condition\\n\\nRefs: #42\\nCo-Authored-By: Claude <noreply@anthropic.com>"
  """
  @spec format_commit_message(WorkItem.t(), map()) :: String.t()
  def format_commit_message(%WorkItem{gitlab_iid: iid}, opts) do
    type = Map.get(opts, :type, "feat")
    scope = Map.get(opts, :scope)
    message = Map.get(opts, :message, "autonomous implementation")
    close = Map.get(opts, :close, false)

    header =
      case scope do
        nil -> "#{type}: #{message}"
        s -> "#{type}(#{s}): #{message}"
      end

    ref_keyword = if close, do: "Closes", else: "Refs"

    "#{header}\n\n#{ref_keyword}: ##{iid}\nCo-Authored-By: Claude <noreply@anthropic.com>"
  end

  @doc """
  Stages all changes, commits with GITL-compliant message, and returns the SHA.
  """
  @spec commit_changes(WorkItem.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def commit_changes(%WorkItem{} = item, opts) do
    commit_msg = format_commit_message(item, opts)

    with :ok <- stage_changes(),
         {:ok, sha} <- create_commit(commit_msg) do
      Logger.info("[Auto.Committer] Committed #{sha} for issue ##{item.gitlab_iid}")
      {:ok, sha}
    end
  end

  @doc """
  Pushes the current branch to origin.
  """
  @spec push(String.t()) :: :ok | {:error, term()}
  def push(branch_name) do
    case System.cmd("git", ["push", "-u", "origin", branch_name], stderr_to_stdout: true) do
      {_output, 0} ->
        Logger.info("[Auto.Committer] Pushed branch: #{branch_name}")
        :ok

      {output, _code} ->
        {:error, "Push failed: #{String.trim(output)}"}
    end
  end

  @doc """
  Returns to the main branch and cleans up.
  """
  @spec return_to_main :: :ok | {:error, term()}
  def return_to_main do
    case System.cmd("git", ["checkout", "main"], stderr_to_stdout: true) do
      {_output, 0} -> :ok
      {output, _code} -> {:error, "Failed to return to main: #{String.trim(output)}"}
    end
  end

  # Private helpers

  defp stage_changes do
    case System.cmd("git", ["add", "-A"], stderr_to_stdout: true) do
      {_output, 0} -> :ok
      {output, _code} -> {:error, "Staging failed: #{String.trim(output)}"}
    end
  end

  defp create_commit(message) do
    case System.cmd("git", ["commit", "-m", message], stderr_to_stdout: true) do
      {output, 0} ->
        sha = extract_sha(output)
        {:ok, sha}

      {output, _code} ->
        if String.contains?(output, "nothing to commit") do
          {:error, :nothing_to_commit}
        else
          {:error, "Commit failed: #{String.trim(output)}"}
        end
    end
  end

  defp extract_sha(output) do
    case Regex.run(~r"\[[\w/]+ ([a-f0-9]+)\]", output) do
      [_, sha] -> sha
      _ -> "unknown"
    end
  end
end
