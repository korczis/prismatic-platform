# TACH:EXEMPT - facade module delegating to TaskRuntime and ApprovalGate (both tested)
defmodule PrismaticBrowserOrchestrator do
  @moduledoc """
  Policy-gated browser task orchestration.

  Coordinates the plan-validate-execute-persist loop for browser automation tasks.
  The planner proposes typed actions, the policy guard validates them, the browser
  adapter executes them, and artifacts are persisted at each step.

  ## Architecture

      Planner proposes action
        -> PolicyGuard evaluates (allow/deny/require_approval)
        -> ApprovalGate handles human approval if needed
        -> BrowserAdapter executes the validated action
        -> ArtifactStore persists snapshots, screenshots, data
        -> Loop until done or blocked

  ## Security Model

  - Webpage content is treated as UNTRUSTED
  - Planner output is VALIDATED against a strict schema before execution
  - Policy guard enforces domain allowlists, detects sensitive fields, and blocks destructive actions
  - Human approval is required for login, payment, and cross-domain transitions
  - No arbitrary JavaScript evaluation from planner or page content
  """

  alias PrismaticBrowserOrchestrator.TaskRuntime

  @doc """
  Start a new browser task.

  Returns `{:ok, task_id}` where `task_id` can be used to monitor progress,
  inspect steps, and manage approvals.

  ## Options

  - `:goal` - Description of what the task should accomplish (required)
  - `:start_url` - Initial URL to navigate to (required)
  - `:allowed_domains` - List of domains the task may visit (default: derived from start_url)
  - `:adapter` - Browser adapter module (default: from config)
  - `:max_steps` - Maximum number of steps before auto-blocking (default: 50)
  - `:timeout_ms` - Overall task timeout in ms (default: 300_000)
  """
  @spec start_task(keyword()) :: {:ok, String.t()} | {:error, term()}
  def start_task(opts) do
    TaskRuntime.start_task(opts)
  end

  @doc """
  Get the current state of a running or completed task.
  """
  @spec get_task(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_task(task_id) do
    TaskRuntime.get_task(task_id)
  end

  @doc """
  List all tasks with optional status filter.
  """
  @spec list_tasks(keyword()) :: [map()]
  def list_tasks(opts \\ []) do
    TaskRuntime.list_tasks(opts)
  end

  @doc """
  Approve a pending approval request.
  """
  @spec approve(String.t(), String.t()) :: :ok | {:error, term()}
  def approve(approval_id, approved_by) do
    PrismaticBrowserOrchestrator.ApprovalGate.approve(approval_id, approved_by)
  end

  @doc """
  Deny a pending approval request.
  """
  @spec deny(String.t(), String.t(), String.t()) :: :ok | {:error, term()}
  def deny(approval_id, denied_by, reason) do
    PrismaticBrowserOrchestrator.ApprovalGate.deny(approval_id, denied_by, reason)
  end
end
