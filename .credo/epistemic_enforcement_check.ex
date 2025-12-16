defmodule Credo.Check.Custom.EpistemicEnforcementCheck do
  @moduledoc """
  STEP D: Static enforcement check for epistemic consistency violations.

  This check fails if it detects:
  1. Direct access to `inference.primary_role` without abstention guard
  2. Direct access to `candidate.name`, `candidate.email`, `candidate.title` in controllers
     without EpistemicGuard usage

  ## What it checks

  ### Violation Pattern 1: Unguarded inference.primary_role access
  ```elixir
  # ❌ BAD - No abstention check
  role = inference.primary_role.role

  # ✅ GOOD - Uses EpistemicGuard
  case EpistemicGuard.safe_role_inference(inference) do
    {:ok, safe_inference} -> safe_inference.primary_role
    _ -> nil
  end
  ```

  ### Violation Pattern 2: Unguarded candidate PII access in controllers
  ```elixir
  # ❌ BAD - Direct PII access in controller
  %{name: candidate.name, email: candidate.email}

  # ✅ GOOD - Uses EpistemicGuard
  redacted = EpistemicGuard.redact_pii_if_needed(candidate, confidence)
  %{name: redacted.name, email: redacted.email}
  ```

  ## Configuration

  Add to `.credo.exs`:
  ```elixir
  {Credo.Check.Custom.EpistemicEnforcementCheck, []}
  ```

  ## Usage in CI

  ```bash
  mix credo --strict --only EpistemicEnforcementCheck
  ```
  """

  use Credo.Check,
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Epistemic consistency enforcement: Direct access to role inference or candidate PII
      must go through EpistemicGuard to ensure confidence thresholds and abstention are respected.

      ## Why this matters

      The HAWKEYE system enforces epistemic honesty through confidence thresholds and abstention.
      Direct access to `inference.primary_role` or `candidate.name/email/title` bypasses these
      guardrails and can expose unverified data to users.

      ## How to fix

      1. For role inference: Use `EpistemicGuard.safe_role_inference/1`
      2. For candidate PII: Use `EpistemicGuard.redact_pii_if_needed/2`
      """
    ]

  @doc false
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    # Only check controller and API files
    if should_check_file?(source_file.filename) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      {source_file, []}
    end
  end

  # Only check files that are likely to expose data to users
  defp should_check_file?(filename) do
    String.contains?(filename, "controller") or
    String.contains?(filename, "api") or
    String.contains?(filename, "live") or
    String.contains?(filename, "_web/")
  end

  # Traverse AST looking for violations
  defp traverse({:., meta, [var, field]} = ast, issues, issue_meta) do
    new_issues = check_field_access(ast, var, field, meta, issue_meta)
    {ast, issues ++ new_issues}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  # Check for inference.primary_role access
  defp check_field_access(_ast, {:inference, _meta}, :primary_role, meta, issue_meta) do
    # Check if this is within an EpistemicGuard.safe_role_inference block
    # For now, flag all direct accesses
    [
      format_issue(
        issue_meta,
        message: "Direct access to inference.primary_role detected. Use EpistemicGuard.safe_role_inference/1 instead.",
        trigger: "inference.primary_role",
        line_no: meta[:line],
        column: meta[:column]
      )
    ]
  end

  # Check for candidate.name access
  defp check_field_access(_ast, {:candidate, _meta}, :name, meta, issue_meta) do
    [
      format_issue(
        issue_meta,
        message: "Direct access to candidate.name detected. Use EpistemicGuard.redact_pii_if_needed/2 before exposing PII.",
        trigger: "candidate.name",
        line_no: meta[:line],
        column: meta[:column]
      )
    ]
  end

  # Check for candidate.email access
  defp check_field_access(_ast, {:candidate, _meta}, :email, meta, issue_meta) do
    [
      format_issue(
        issue_meta,
        message: "Direct access to candidate.email detected. Use EpistemicGuard.redact_pii_if_needed/2 before exposing PII.",
        trigger: "candidate.email",
        line_no: meta[:line],
        column: meta[:column]
      )
    ]
  end

  # Check for candidate.title access
  defp check_field_access(_ast, {:candidate, _meta}, :title, meta, issue_meta) do
    [
      format_issue(
        issue_meta,
        message: "Direct access to candidate.title detected. Use EpistemicGuard.redact_pii_if_needed/2 before exposing PII.",
        trigger: "candidate.title",
        line_no: meta[:line],
        column: meta[:column]
      )
    ]
  end

  # Allow all other field accesses
  defp check_field_access(_ast, _var, _field, _meta, _issue_meta) do
    []
  end
end
