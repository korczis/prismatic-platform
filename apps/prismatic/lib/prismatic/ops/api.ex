defmodule Prismatic.Ops.API do
  @moduledoc """
  Behaviour for OPS data adapters.

  Provides read-only access to operational metrics, playbook runs, and MR data.
  Implementations: Mock (default), GitHost (production).
  """

  @doc """
  Get current operational metrics.

  Returns:
  - coverage: test coverage percentage and trend
  - todo_debt: TODO count and trend
  - ci_p95_ms: CI pipeline p95 latency
  - warnings: compilation warning count
  """
  @callback get_metrics() :: {:ok, map()} | {:error, term()}

  @doc """
  Get recent playbook runs.

  Options:
  - limit: max number of runs to return (default: 10)
  - status: filter by status (completed/failed/running)
  """
  @callback get_playbook_runs(opts :: keyword()) :: {:ok, list(map())} | {:error, term()}

  @doc """
  Get pending merge requests created by OPS playbooks.

  Options:
  - limit: max number of MRs (default: 20)
  - status: filter by status (draft/open/merged)
  """
  @callback get_pending_mrs(opts :: keyword()) :: {:ok, list(map())} | {:error, term()}

  @doc """
  Get detailed playbook run by ID.
  """
  @callback get_run_details(run_id :: String.t()) :: {:ok, map()} | {:error, term()}
end
