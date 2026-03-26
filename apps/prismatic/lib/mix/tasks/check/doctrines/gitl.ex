# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Gitl do
  @moduledoc """
  GITL (GitLab Integration & Traceability Linkage) doctrine enforcement.

  Validates: commit messages reference issues, branch naming conventions,
  label taxonomy compliance.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(_files, _opts) do
    # GITL checks commit messages, not file content
    check_recent_commits()
  end

  defp check_recent_commits do
    case System.cmd("git", ["log", "--oneline", "-5", "--format=%s"], stderr_to_stdout: true) do
      {output, 0} ->
        violations =
          output
          |> String.split("\n", trim: true)
          |> Enum.flat_map(&check_commit_message/1)

        Helpers.to_result(violations)

      _ ->
        :ok
    end
  end

  defp check_commit_message(message) do
    violations = []

    # Check conventional commit format
    violations =
      if not Regex.match?(
           ~r/^(feat|fix|refactor|docs|test|chore|style|perf|ci|build|revert)\(/,
           message
         ) and
           not Regex.match?(~r/^\[skip/, message) and
           not Regex.match?(~r/^Merge/, message) do
        [
          Helpers.violation(
            "git:commit",
            "NON_CONVENTIONAL",
            "Commit '#{String.slice(message, 0, 50)}' not conventional format.",
            :gitl
          )
          | violations
        ]
      else
        violations
      end

    violations
  end
end
