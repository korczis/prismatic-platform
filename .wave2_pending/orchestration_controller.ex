defmodule PrismaticWeb.API.OrchestrationController do
  @moduledoc """
  REST API controller for session-based orchestration.

  Provides stable control plane for Custom GPT and external integrations.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Prismatic.Orchestration
  alias PrismaticWeb.API.OrchestrationView
  alias OpenApiSpex.Schema

  require Logger

  action_fallback PrismaticWeb.API.FallbackController

  ## OpenAPI Tags

  tags ["Orchestration"]

  ## Session Management Endpoints

  @doc """
  Create new orchestration session.
  """
  operation :create_session,
    summary: "Create orchestration session",
    request_body:
      {"Session parameters", "application/json",
       %Schema{
         type: :object,
         required: [:identifier, :identifier_type],
         properties: %{
           identifier: %Schema{type: :string, description: "Target identifier"},
           identifier_type: %Schema{
             type: :string,
             enum: ["email", "ico", "domain", "ip", "phone", "person"],
             description: "Identifier type"
           },
           priority: %Schema{
             type: :string,
             enum: ["low", "normal", "high", "urgent"],
             description: "Investigation priority"
           }
         },
         example: %{
           identifier: "example@email.com",
           identifier_type: "email",
           priority: "high"
         }
       }},
    responses: [
      ok: {"Session created", "application/json", OrchestrationView.SessionResponse},
      unprocessable_entity: {"Validation error", "application/json", OrchestrationView.ErrorResponse}
    ]

  def create_session(conn, params) do
    case Orchestration.create_session(params) do
      {:ok, session} ->
        conn
        |> put_status(:created)
        |> put_resp_header("location", ~p"/api/prismatic/sessions/#{session.session_id}")
        |> render(:session, session: session)

      {:error, errors} ->
        {:error, :unprocessable_entity, errors}
    end
  end

  @doc """
  Get session details.
  """
  operation :get_session,
    summary: "Get session details",
    parameters: [
      session_id: [in: :path, description: "Session ID", schema: %Schema{type: :string}, required: true]
    ],
    responses: [
      ok: {"Session details", "application/json", OrchestrationView.SessionResponse},
      not_found: {"Session not found", "application/json", OrchestrationView.ErrorResponse}
    ]

  def get_session(conn, %{"session_id" => session_id}) do
    case Orchestration.get_session(session_id) do
      {:ok, session} ->
        render(conn, :session, session: session)

      {:error, :not_found} ->
        {:error, :not_found, %{message: "Session not found"}}
    end
  end

  @doc """
  List sessions with filters.
  """
  operation :list_sessions,
    summary: "List orchestration sessions",
    parameters: [
      status: [
        in: :query,
        description: "Filter by status",
        schema: %Schema{type: :string, enum: ["initialized", "running", "completed", "archived"]}
      ],
      priority: [
        in: :query,
        description: "Filter by priority",
        schema: %Schema{type: :string, enum: ["low", "normal", "high", "urgent"]}
      ],
      limit: [in: :query, description: "Maximum results", schema: %Schema{type: :integer, default: 100}]
    ],
    responses: [
      ok: {"Session list", "application/json", OrchestrationView.SessionListResponse}
    ]

  def list_sessions(conn, params) do
    opts = build_list_opts(params)

    case Orchestration.list_sessions(opts) do
      {:ok, sessions} ->
        render(conn, :sessions, sessions: sessions)

      {:error, reason} ->
        {:error, :internal_server_error, %{message: "Failed to list sessions: #{inspect(reason)}"}}
    end
  end

  ## Job Management Endpoints

  @doc """
  Start new job for session.
  """
  operation :start_job,
    summary: "Start orchestration job",
    parameters: [
      session_id: [in: :path, description: "Session ID", schema: %Schema{type: :string}, required: true]
    ],
    responses: [
      created: {"Job started", "application/json", OrchestrationView.JobResponse},
      not_found: {"Session not found", "application/json", OrchestrationView.ErrorResponse}
    ]

  def start_job(conn, %{"session_id" => session_id}) do
    case Orchestration.start_job(session_id) do
      {:ok, job} ->
        conn
        |> put_status(:created)
        |> put_resp_header("location", ~p"/api/prismatic/jobs/#{job.job_id}")
        |> render(:job, job: job)

      {:error, :not_found} ->
        {:error, :not_found, %{message: "Session not found"}}

      {:error, reason} ->
        {:error, :unprocessable_entity, %{message: "Failed to start job: #{inspect(reason)}"}}
    end
  end

  @doc """
  Get job status and progress.
  """
  operation :get_job_status,
    summary: "Get job status",
    parameters: [
      job_id: [in: :path, description: "Job ID", schema: %Schema{type: :string}, required: true]
    ],
    responses: [
      ok: {"Job status", "application/json", OrchestrationView.JobStatusResponse},
      not_found: {"Job not found", "application/json", OrchestrationView.ErrorResponse}
    ]

  def get_job_status(conn, %{"job_id" => job_id}) do
    case Orchestration.get_job_status(job_id) do
      {:ok, status} ->
        render(conn, :job_status, status: status)

      {:error, :not_found} ->
        {:error, :not_found, %{message: "Job not found"}}
    end
  end

  ## Artifact Management Endpoints

  @doc """
  List artifacts produced by job.
  """
  operation :list_artifacts,
    summary: "List job artifacts",
    parameters: [
      job_id: [in: :path, description: "Job ID", schema: %Schema{type: :string}, required: true],
      artifact_type: [
        in: :query,
        description: "Filter by artifact type",
        schema: %Schema{type: :string, enum: ["osint_data", "analysis", "evidence", "metadata"]}
      ]
    ],
    responses: [
      ok: {"Artifact list", "application/json", OrchestrationView.ArtifactListResponse},
      not_found: {"Job not found", "application/json", OrchestrationView.ErrorResponse}
    ]

  def list_artifacts(conn, %{"job_id" => job_id} = params) do
    opts =
      if type = params["type"] do
        [artifact_type: String.to_existing_atom(type)]
      else
        []
      end

    case Orchestration.list_artifacts(job_id, opts) do
      {:ok, artifacts} ->
        render(conn, :artifacts, artifacts: artifacts)

      {:error, reason} ->
        {:error, :internal_server_error, %{message: "Failed to list artifacts: #{inspect(reason)}"}}
    end
  end

  ## Report Management Endpoints

  @doc """
  Get final report for job.
  """
  operation :get_report,
    summary: "Get job report",
    parameters: [
      job_id: [in: :path, description: "Job ID", schema: %Schema{type: :string}, required: true]
    ],
    responses: [
      ok: {"Job report", "application/json", OrchestrationView.ReportResponse},
      not_found: {"Report not found", "application/json", OrchestrationView.ErrorResponse}
    ]

  def get_report(conn, %{"job_id" => job_id}) do
    case Orchestration.get_report(job_id) do
      {:ok, report} ->
        render(conn, :report, report: report)

      {:error, :not_found} ->
        {:error, :not_found, %{message: "Report not found (job may not be completed)"}}
    end
  end

  ## Private Helpers

  defp build_list_opts(params) do
    []
    |> maybe_add_opt(:status, params["status"])
    |> maybe_add_opt(:priority, params["priority"])
    |> maybe_add_opt(:limit, params["limit"])
  end

  defp maybe_add_opt(opts, _key, nil), do: opts

  defp maybe_add_opt(opts, key, value) when key in [:status, :priority] do
    Keyword.put(opts, key, String.to_existing_atom(value))
  rescue
    ArgumentError -> opts
  end

  defp maybe_add_opt(opts, key, value) when key == :limit do
    case Integer.parse(value) do
      {limit, _} -> Keyword.put(opts, key, limit)
      :error -> opts
    end
  end

  defp maybe_add_opt(opts, key, value) do
    Keyword.put(opts, key, value)
  end
end
