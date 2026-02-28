defmodule Prismatic.OrchestrationFixtures do
  @moduledoc """
  Test fixtures for Orchestration domain.

  Provides factory functions for creating test data for sessions, jobs, artifacts, and reports.
  """

  alias Prismatic.Investigations

  @doc """
  Create sample session parameters.
  """
  def session_params(attrs \\ %{}) do
    identifier =
      Map.get(attrs, :identifier, "test-#{System.unique_integer([:positive])}@example.com")

    %{
      identifier: identifier,
      identifier_type: Map.get(attrs, :identifier_type, :email),
      priority: Map.get(attrs, :priority, :normal),
      metadata: Map.get(attrs, :metadata, %{origin: "test", api_version: "v1"})
    }
  end

  @doc """
  Create sample session with custom attributes.
  """
  def session_fixture(attrs \\ %{}) do
    params = session_params(attrs)
    {:ok, case_record} = Investigations.create_case(params)

    %{
      session_id: case_record.id,
      identifier: case_record.identifier,
      identifier_type: Atom.to_string(case_record.identifier_type),
      status: Atom.to_string(case_record.status),
      priority: Atom.to_string(case_record.priority || :normal),
      metadata: case_record.metadata,
      created_at: case_record.inserted_at,
      updated_at: case_record.updated_at
    }
  end

  @doc """
  Create sample job for session.
  """
  def job_fixture(session_id, attrs \\ %{}) do
    case_record = Investigations.get_case!(session_id)
    {:ok, run} = Investigations.start_epistemic_run(case_record)

    %{
      job_id: run.id,
      session_id: session_id,
      status: Atom.to_string(run.status),
      phase: Map.get(attrs, :phase, "init"),
      progress:
        Map.get(attrs, :progress, %{completion_pct: 0, agents_active: [], artifacts_collected: 0}),
      created_at: run.inserted_at,
      updated_at: run.updated_at
    }
  end

  @doc """
  Create sample artifact parameters.
  """
  def artifact_params(run_id, attrs \\ %{}) do
    %{
      run_id: run_id,
      agent_id: Map.get(attrs, :agent_id, "test-agent"),
      result_type: Map.get(attrs, :result_type, :osint_data),
      osint_data: Map.get(attrs, :osint_data, %{test: "data"}),
      confidence_score: Map.get(attrs, :confidence_score, 0.85)
    }
  end

  @doc """
  Create sample artifact fixture.
  """
  def artifact_fixture(run_id, attrs \\ %{}) do
    params = artifact_params(run_id, attrs)
    {:ok, result} = Investigations.create_ir_result(params)

    %{
      artifact_id: result.id,
      job_id: run_id,
      agent_id: result.agent_id,
      type: Atom.to_string(result.result_type),
      data: result.osint_data || result.analysis || result.evidence || %{},
      confidence: result.confidence_score || 0.0,
      timestamp: result.inserted_at
    }
  end

  @doc """
  Create sample report parameters.
  """
  def report_params(run_id, attrs \\ %{}) do
    %{
      run_id: run_id,
      summary: Map.get(attrs, :summary, "Test investigation summary"),
      sources:
        Map.get(attrs, :sources, [
          %{type: "test", url: "https://example.com", timestamp: "2025-11-16T10:00:00Z"}
        ]),
      risk_assessment: Map.get(attrs, :risk_assessment, %{level: :medium, score: 0.5}),
      evidence: Map.get(attrs, :evidence, []),
      recommendations: Map.get(attrs, :recommendations, []),
      confidence_score: Map.get(attrs, :confidence_score, 0.75)
    }
  end

  @doc """
  Create sample report fixture.
  """
  def report_fixture(run_id, attrs \\ %{}) do
    params = report_params(run_id, attrs)
    {:ok, report} = Investigations.create_report(params)

    %{
      report_id: report.id,
      job_id: run_id,
      summary: report.summary,
      sources: report.sources,
      risk_assessment: report.risk_assessment,
      evidence: report.evidence,
      recommendations: report.recommendations,
      confidence_score: report.confidence_score,
      generated_at: report.generated_at
    }
  end

  @doc """
  Create sample command parameters.
  """
  def command_params(command_name, attrs \\ %{}) do
    %{
      command: command_name,
      identifier: Map.get(attrs, :identifier, "test@example.com"),
      priority: Map.get(attrs, :priority, :normal)
    }
  end

  @doc """
  Create complete investigation workflow (session + job + artifacts + report).
  """
  def investigation_workflow_fixture(attrs \\ %{}) do
    session = session_fixture(attrs)
    job = job_fixture(session.session_id)

    artifacts = [
      artifact_fixture(job.job_id, %{agent_id: "osint-agent", result_type: :osint_data}),
      artifact_fixture(job.job_id, %{agent_id: "analysis-agent", result_type: :analysis})
    ]

    report = report_fixture(job.job_id)

    %{
      session: session,
      job: job,
      artifacts: artifacts,
      report: report
    }
  end
end
