defmodule Prismatic.Orchestration do
  @moduledoc """
  Thin REST control plane for session-based orchestration.

  Provides stable API semantics for Custom GPT and external integrations,
  wrapping existing investigations domain with maximum infrastructure reuse.

  ## Architecture

  This module serves as an **adapter layer** providing:
  - **Session semantics** - Maps to `Prismatic.Investigations.Case`
  - **Job semantics** - Maps to `Prismatic.Investigations.EpistemicRun`
  - **Artifact semantics** - Maps to `Prismatic.Investigations.IRResult`

  ## Infrastructure Reuse (95%)

  - Case/EpistemicRun/IRResult schemas (existing)
  - RunCoordinator GenServer orchestration (existing)
  - MCP blackboard integration (existing)
  - Agent society ecosystem (existing)
  - PhaseExecutor pipeline logic (existing)

  ## Usage

      # Create session
      {:ok, session} = Orchestration.create_session(%{
        identifier: "target@example.com",
        identifier_type: :email
      })

      # Start job
      {:ok, job} = Orchestration.start_job(session.id)

      # Poll job status
      {:ok, status} = Orchestration.get_job_status(job.id)

      # List artifacts
      {:ok, artifacts} = Orchestration.list_artifacts(job.id)

      # Get final report
      {:ok, report} = Orchestration.get_report(job.id)
  """

  alias Prismatic.Orchestration.{APIAdapter, CommandRouter, SessionManager}

  require Logger

  @type session_id :: binary()
  @type job_id :: binary()
  @type artifact_id :: binary()
  @type report_id :: binary()

  ## Session Management

  @doc """
  Create new orchestration session.

  Maps to Case with session-specific metadata.

  ## Examples

      iex> Orchestration.create_session(%{
      ...>   identifier: "example@email.com",
      ...>   identifier_type: :email,
      ...>   priority: :high
      ...> })
      {:ok, %{session_id: "...", status: "initialized", ...}}
  """
  @spec create_session(map()) :: {:ok, map()} | {:error, term()}
  def create_session(params) do
    SessionManager.create_session(params)
  end

  @doc """
  Get session details.

  ## Examples

      iex> Orchestration.get_session(session_id)
      {:ok, %{session_id: "...", identifier: "...", status: "active", ...}}
  """
  @spec get_session(session_id()) :: {:ok, map()} | {:error, :not_found | term()}
  def get_session(session_id) do
    SessionManager.get_session(session_id)
  end

  @doc """
  List all sessions with optional filters.

  ## Examples

      iex> Orchestration.list_sessions(status: "active", limit: 10)
      {:ok, [%{session_id: "...", ...}, ...]}
  """
  @spec list_sessions(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_sessions(opts \\ []) do
    SessionManager.list_sessions(opts)
  end

  @doc """
  Update session metadata.

  ## Examples

      iex> Orchestration.update_session(session_id, %{priority: :urgent})
      {:ok, %{session_id: "...", priority: "urgent", ...}}
  """
  @spec update_session(session_id(), map()) :: {:ok, map()} | {:error, term()}
  def update_session(session_id, updates) do
    SessionManager.update_session(session_id, updates)
  end

  @doc """
  Archive session (soft delete).

  ## Examples

      iex> Orchestration.archive_session(session_id)
      {:ok, %{session_id: "...", status: "archived", ...}}
  """
  @spec archive_session(session_id()) :: {:ok, map()} | {:error, term()}
  def archive_session(session_id) do
    SessionManager.archive_session(session_id)
  end

  ## Job Management

  @doc """
  Start new job for session.

  Initiates epistemic run via RunCoordinator with full agent orchestration.

  ## Examples

      iex> Orchestration.start_job(session_id)
      {:ok, %{job_id: "...", status: "pending", phase: "init", ...}}
  """
  @spec start_job(session_id()) :: {:ok, map()} | {:error, term()}
  def start_job(session_id) do
    SessionManager.start_job(session_id)
  end

  @doc """
  Get job status and progress.

  ## Examples

      iex> Orchestration.get_job_status(job_id)
      {:ok, %{
        job_id: "...",
        status: "running",
        phase: "osint_collection",
        completion_pct: 35,
        agents_active: ["email-intelligence-specialist"],
        artifacts_collected: 12
      }}
  """
  @spec get_job_status(job_id()) :: {:ok, map()} | {:error, :not_found | term()}
  def get_job_status(job_id) do
    SessionManager.get_job_status(job_id)
  end

  @doc """
  List jobs for session.

  ## Examples

      iex> Orchestration.list_jobs(session_id)
      {:ok, [%{job_id: "...", status: "completed", ...}, ...]}
  """
  @spec list_jobs(session_id()) :: {:ok, [map()]} | {:error, term()}
  def list_jobs(session_id) do
    SessionManager.list_jobs(session_id)
  end

  @doc """
  Cancel running job.

  ## Examples

      iex> Orchestration.cancel_job(job_id)
      {:ok, %{job_id: "...", status: "cancelled", ...}}
  """
  @spec cancel_job(job_id()) :: {:ok, map()} | {:error, term()}
  def cancel_job(job_id) do
    SessionManager.cancel_job(job_id)
  end

  ## Artifact Management

  @doc """
  List artifacts produced by job.

  ## Examples

      iex> Orchestration.list_artifacts(job_id, type: "osint_data")
      {:ok, [%{
        artifact_id: "...",
        type: "osint_data",
        agent_id: "email-intelligence-specialist",
        confidence: 0.87,
        data: %{...}
      }, ...]}
  """
  @spec list_artifacts(job_id(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_artifacts(job_id, opts \\ []) do
    SessionManager.list_artifacts(job_id, opts)
  end

  @doc """
  Get specific artifact details.

  ## Examples

      iex> Orchestration.get_artifact(artifact_id)
      {:ok, %{
        artifact_id: "...",
        job_id: "...",
        type: "analysis",
        agent_id: "risk-intelligence-commander",
        confidence: 0.92,
        data: %{risk_score: 0.63, ...}
      }}
  """
  @spec get_artifact(artifact_id()) :: {:ok, map()} | {:error, :not_found | term()}
  def get_artifact(artifact_id) do
    SessionManager.get_artifact(artifact_id)
  end

  ## Report Management

  @doc """
  Get final synthesized report for job.

  ## Examples

      iex> Orchestration.get_report(job_id)
      {:ok, %{
        report_id: "...",
        job_id: "...",
        summary: "...",
        risk_assessment: %{...},
        evidence: [...],
        recommendations: [...],
        confidence_score: 0.85
      }}
  """
  @spec get_report(job_id()) :: {:ok, map()} | {:error, :not_found | term()}
  def get_report(job_id) do
    SessionManager.get_report(job_id)
  end

  @doc """
  Export report in specified format.

  ## Examples

      iex> Orchestration.export_report(report_id, :markdown)
      {:ok, "# Epistemic OSINT Report\\n\\n..."}

      iex> Orchestration.export_report(report_id, :json)
      {:ok, %{...}}
  """
  @spec export_report(report_id(), :markdown | :json) ::
          {:ok, String.t() | map()} | {:error, term()}
  @spec export_report(term(), term()) :: term()
  def export_report(report_id, format) do
    SessionManager.export_report(report_id, format)
  end

  ## Command Routing (OSINT Commands)

  @doc """
  Execute OSINT command for session.

  Routes command to appropriate agent society via CommandRouter.

  ## Examples

      iex> Orchestration.execute_command("czech_ico_network", %{
      ...>   session_id: session_id,
      ...>   ico: "12345678",
      ...>   depth: 2
      ...> })
      {:ok, %{job_id: "...", status: "pending", ...}}
  """
  @spec execute_command(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_command(command_name, params) do
    CommandRouter.route_command(command_name, params)
  end

  @doc """
  List available commands for identifier type.

  ## Examples

      iex> Orchestration.list_commands(:email)
      {:ok, [
        %{name: "email_osint", description: "..."},
        %{name: "breach_check", description: "..."}
      ]}
  """
  @spec list_commands(atom()) :: {:ok, [map()]} | {:error, term()}
  def list_commands(identifier_type) do
    CommandRouter.list_commands(identifier_type)
  end

  ## Health & Status

  @doc """
  Health check for orchestration subsystem.

  ## Examples

      iex> Orchestration.health_check()
      {:ok, %{status: "healthy", subsystems: %{...}}}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    APIAdapter.health_check()
  end
end
