# TACH:EXEMPT - Enforcement infrastructure, not business logic
# DOCS:NO_DOC_OK - Mix.Task pillar module
# DOCS:NO_DOCTEST_OK - Functions inspect environment + git side effects
defmodule Mix.Tasks.Check.Doctrines.Team do
  @moduledoc """
  TEAM doctrine enforcement — quality gates apply to everyone (no bypass).

  Detects use of bypass environment variables and forbidden `--no-verify`
  references in the most recent commit. Bypass is only acceptable when paired
  with a documented `[TEAM:NARROW_CASE] <reason>` tag in the commit message.

  ## Bypass environment variables (rejected without narrow-case tag)

    * `SKIP_PERFORMANCE_CHECK`
    * `SKIP_PRECOMMIT_LAYER2`
    * `SKIP_QUALITY_CHECK`

  ## Documented narrow-case reasons

    * `[TEAM:NARROW_CASE] build-lock`
    * `[TEAM:NARROW_CASE] concurrent-agent-whitespace`
    * `[TEAM:NARROW_CASE] infrastructure-flake`
    * `[TEAM:NARROW_CASE] dev-reloader-noise`

  ## Forbidden unconditionally

  Any reference to `--no-verify` in the commit message is rejected
  unconditionally — there is no narrow-case escape hatch for bypassing
  hooks at commit time.

  ## Usage

      mix check.doctrines --pillar team           # Inspect env + last commit
      mix check.doctrines --pillar team --changed # Same (no file-level state)

  Plná policy: `.aiad/policies/team-no-bypass-doctrine.policy.md`
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @bypass_vars ~w(SKIP_PERFORMANCE_CHECK SKIP_PRECOMMIT_LAYER2 SKIP_QUALITY_CHECK)

  @narrow_case_pattern ~r/\[TEAM:NARROW_CASE\]\s+(build-lock|concurrent-agent-whitespace|infrastructure-flake|dev-reloader-noise)/

  @no_verify_pattern ~r/--no-verify/

  @file_label "TEAM doctrine"

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(_files, _opts) do
    commit_msg = read_last_commit_message()

    violations =
      env_bypass_violations(commit_msg) ++ no_verify_violations(commit_msg)

    Helpers.to_result(violations)
  end

  @spec env_bypass_violations(String.t()) :: [Helpers.violation()]
  defp env_bypass_violations(commit_msg) do
    set_vars = Enum.filter(@bypass_vars, fn var -> System.get_env(var) not in [nil, ""] end)

    cond do
      set_vars == [] ->
        []

      narrow_case_tag?(commit_msg) ->
        []

      true ->
        joined = Enum.join(set_vars, ",")

        [
          Helpers.violation(
            @file_label,
            "TEAM_BYPASS_WITHOUT_NARROW_CASE",
            "Bypass env var(s) [#{joined}] set without [TEAM:NARROW_CASE] tag in last commit message",
            :team
          )
        ]
    end
  end

  @spec no_verify_violations(String.t()) :: [Helpers.violation()]
  defp no_verify_violations(commit_msg) do
    if Regex.match?(@no_verify_pattern, commit_msg) do
      [
        Helpers.violation(
          @file_label,
          "TEAM_NO_VERIFY_REFERENCE",
          "Commit message contains '--no-verify' which is forbidden unconditionally",
          :team
        )
      ]
    else
      []
    end
  end

  @spec narrow_case_tag?(String.t()) :: boolean()
  defp narrow_case_tag?(commit_msg) do
    Regex.match?(@narrow_case_pattern, commit_msg)
  end

  @spec read_last_commit_message() :: String.t()
  defp read_last_commit_message do
    case System.cmd("git", ["log", "-1", "--pretty=%B"], stderr_to_stdout: true) do
      {output, 0} -> output
      _ -> ""
    end
  end
end
