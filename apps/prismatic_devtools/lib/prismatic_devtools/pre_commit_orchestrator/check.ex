defmodule PrismaticDevtools.PreCommitOrchestrator.Check do
  @moduledoc """
  Behaviour for pre-commit orchestrator checks.

  All pre-commit checks must implement this behaviour to be eligible
  for orchestrated execution with parallel processing and reporting.
  """

  @doc """
  Runs the check on the given list of staged files.

  Returns {:ok, success_message} if the check passes, or
  {:error, error_details} if the check fails.

  The success_message should be a brief description of what was validated.
  The error_details should provide actionable information for fixing issues.
  """
  @callback run([String.t()]) :: {:ok, String.t()} | {:error, String.t()}
end