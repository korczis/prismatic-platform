defmodule Prismatic.Orchestration.APIAdapter do
  @moduledoc """
  API response transformation for orchestration.

  Converts internal domain objects (Case/Run/Result) to stable API schemas.
  """

  alias Prismatic.Investigations.{Case, EpistemicRun, IRResult, EpistemicReport}

  ## Case → Session Transformation

  @spec case_to_session(term()) :: term()
  def case_to_session(%Case{} = case_record) do
    %{
      session_id: case_record.id,
      identifier: case_record.identifier,
      identifier_type: Atom.to_string(case_record.identifier_type),
      status: map_case_status(case_record.status),
      priority: Atom.to_string(case_record.priority),
      metadata: case_record.metadata || %{},
      created_at: case_record.inserted_at,
      updated_at: case_record.updated_at
    }
  end

  ## EpistemicRun → Job Transformation

  @spec run_to_job(term()) :: term()
  def run_to_job(%EpistemicRun{} = run) do
    %{
      job_id: run.id,
      session_id: run.case_id,
      status: map_run_status(run.status),
      phase: map_run_phase(run),
      created_at: run.inserted_at,
      started_at: run.started_at,
      completed_at: run.completed_at
    }
  end

  @spec run_to_job_status(term()) :: term()
  def run_to_job_status(%EpistemicRun{} = run) do
    progress = run.progress || %{}

    %{
      job_id: run.id,
      session_id: run.case_id,
      status: map_run_status(run.status),
      phase: extract_phase(progress),
      completion_pct: progress["completion_pct"] || 0,
      agents_active: progress["agents_active"] || [],
      agents_completed: progress["agents_completed"] || [],
      artifacts_collected: progress["artifacts_collected"] || 0,
      started_at: run.started_at,
      completed_at: run.completed_at,
      error_message: run.error_message
    }
  end

  ## IRResult → Artifact Transformation

  @spec ir_result_to_artifact(term()) :: term()
  def ir_result_to_artifact(%IRResult{} = result) do
    %{
      artifact_id: result.id,
      job_id: result.run_id,
      type: Atom.to_string(result.artifact_type),
      agent_id: result.agent_id,
      confidence: result.confidence,
      data: result.data,
      metadata: result.metadata || %{},
      created_at: result.inserted_at
    }
  end

  ## EpistemicReport → API Report Transformation

  @spec report_to_api(term()) :: term()
  def report_to_api(%EpistemicReport{} = report) do
    %{
      report_id: report.id,
      job_id: report.run_id,
      summary: report.summary,
      sources: report.sources || [],
      risk_assessment: report.risk_assessment || %{},
      evidence: report.evidence || [],
      sections: report.sections || [],
      generated_at: report.generated_at,
      created_at: report.inserted_at
    }
  end

  ## Error Handling

  @spec changeset_to_error(term()) :: term()
  def changeset_to_error(changeset) do
    errors =
      Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
        Enum.reduce(opts, msg, fn {key, value}, acc ->
          String.replace(acc, "%{#{key}}", to_string(value))
        end)
      end)

    %{errors: errors}
  end

  ## Health Check

  @spec health_check() :: term()
  def health_check do
    {:ok,
     %{
       status: "healthy",
       subsystems: %{
         investigations: check_investigations(),
         database: check_database(),
         mcp: check_mcp()
       },
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  ## Private Helpers

  defp map_case_status(:initialized), do: "initialized"
  defp map_case_status(:running), do: "running"
  defp map_case_status(:completed), do: "completed"
  defp map_case_status(:archived), do: "archived"
  defp map_case_status(status), do: Atom.to_string(status)

  defp map_run_status(:pending), do: "pending"
  defp map_run_status(:initializing), do: "initializing"
  defp map_run_status(:collecting), do: "running"
  defp map_run_status(:analyzing), do: "running"
  defp map_run_status(:validating), do: "running"
  defp map_run_status(:synthesizing), do: "running"
  defp map_run_status(:completed), do: "completed"
  defp map_run_status(:failed), do: "failed"
  defp map_run_status(:cancelled), do: "cancelled"
  defp map_run_status(status), do: Atom.to_string(status)

  defp map_run_phase(%EpistemicRun{progress: nil}), do: "init"

  defp map_run_phase(%EpistemicRun{progress: progress}) do
    extract_phase(progress)
  end

  defp extract_phase(%{"current_phase" => phase}) when is_binary(phase), do: phase

  defp extract_phase(%{"current_phase" => phase}) when is_atom(phase),
    do: Atom.to_string(phase)

  defp extract_phase(_), do: "init"

  defp check_investigations do
    try do
      # Simple check: can we query cases?
      case Prismatic.Investigations.list_cases(limit: 1) do
        {:ok, _} -> "healthy"
        {:error, _} -> "degraded"
      end
    rescue
      _ -> "unhealthy"
    end
  end

  defp check_database do
    try do
      case Prismatic.Repo.query("SELECT 1", []) do
        {:ok, _} -> "healthy"
        {:error, _} -> "unhealthy"
      end
    rescue
      _ -> "unhealthy"
    end
  end

  defp check_mcp do
    # MCP health check would go here
    # For now, always report as healthy
    "healthy"
  end
end
