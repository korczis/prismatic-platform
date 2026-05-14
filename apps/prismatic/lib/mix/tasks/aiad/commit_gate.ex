defmodule Mix.Tasks.Aiad.CommitGate do
  @moduledoc """
  Canonical AI review commit gate runner.

  Invokes the bash-based AIAD Commit Gate without shell dependency. This task
  provides a CI-friendly interface for running the gate via Elixir/Mix instead
  of direct bash invocation.

  Per docs/ai-review/ENFORCEMENT_CONTRACT.md §4.1, the commit gate runs BEFORE
  the commit object is created. Exit codes follow the contract:
  - 0 = PASS (commit allowed)
  - 10-17 = FAIL (various failure reasons, commit blocked)

  ## Usage

      # Run pre-commit gate (from pre-commit hook)
      mix aiad.commit_gate --phase pre-commit

      # Run pre-push gate (from pre-push hook)
      mix aiad.commit_gate --phase pre-push

      # Run against specific commit
      mix aiad.commit_gate --phase pre-push --commit abc123def

      # Run with verbose output
      mix aiad.commit_gate --phase pre-commit --verbose

      # Dry-run (report findings without blocking)
      mix aiad.commit_gate --phase pre-commit --dry-run

  ## Exit Codes

  - 0: PASS — commit allowed (no violations)
  - 10: FAIL — AI review returned non-zero (contract §3)
  - 11: FAIL — doctrine check failed
  - 12: ERROR — gate runner missing or not executable
  - 13: ERROR — invalid phase argument
  - 14: ERROR — missing commit hash (when required)
  - 15: ERROR — override policy rejected
  - 16: ERROR — missing gate marker (pre-push sentinel)
  - 17: ERROR — protected-branch override attempt (branch policy)

  ## Implementation

  This task wraps the canonical bash gate runner at:
  `scripts/hooks/aiad-commit-gate.sh`

  The bash script is the authoritative implementation. This task is provided
  for CI systems and automation that may prefer Mix over direct bash.
  """

  use Mix.Task

  @shortdoc "Run canonical AI review commit gate"

  @requirements ["app.start"]

  @impl Mix.Task
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          phase: :string,
          commit: :string,
          verbose: :boolean,
          dry_run: :boolean,
          json: :boolean
        ],
        aliases: [p: :phase, c: :commit, v: :verbose, d: :dry_run, j: :json]
      )

    phase = Keyword.get(opts, :phase, "pre-commit")
    commit = Keyword.get(opts, :commit)
    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    json = Keyword.get(opts, :json, false)

    unless phase in ["pre-commit", "pre-push"] do
      IO.warn("Invalid phase: #{phase}. Must be 'pre-commit' or 'pre-push'")
      exit(13)
    end

    # Build the bash script path
    project_root = File.cwd!()
    gate_runner = Path.join(project_root, "scripts/hooks/aiad-commit-gate.sh")

    unless File.exists?(gate_runner) do
      IO.warn("Gate runner not found: #{gate_runner}")
      exit(12)
    end

    # Build command line
    cmd = [gate_runner]
    cmd = cmd ++ [phase]
    cmd = cmd ++ if commit, do: ["--commit", commit], else: []
    cmd = cmd ++ if verbose, do: ["--verbose"], else: []
    cmd = cmd ++ if dry_run, do: ["--dry-run"], else: []
    cmd = cmd ++ if json, do: ["--json"], else: []

    # Run the gate runner
    case System.cmd(List.first(cmd), Enum.drop(cmd, 1), into: IO.stream(:stdio, :line)) do
      {_stream, 0} ->
        # Success
        if verbose, do: IO.puts("Commit gate passed")
        :ok

      {_stream, exit_code} ->
        # Failure — exit with the same code
        if verbose, do: IO.puts("Commit gate failed (exit=#{exit_code})")
        exit(exit_code)
    end
  end
end
