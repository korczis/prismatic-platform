defmodule Prismatic.Orchestration.SessionManager do
  @moduledoc """
  Session lifecycle manager for orchestration API.

  Provides session semantics over Case/EpistemicRun infrastructure.
  """

  alias Prismatic.Investigations
  alias Prismatic.Investigations.RunCoordinator
  alias Prismatic.Orchestration.APIAdapter

  require Logger

  ## Session Management

  @doc """
  Create new orchestration session (maps to Case).
  """
  @spec create_session(term()) :: {:ok, term()} | {:error, term()}
  def create_session(params) do
    case_params = %{
      identifier: Map.get(params, :identifier) || params["identifier"],
      identifier_type:
        parse_identifier_type(Map.get(params, :identifier_type) || params["identifier_type"]),
      priority: parse_priority(Map.get(params, :priority) || params["priority"] || :normal),
      metadata: %{
        orchestration_session: true,
        created_via: "api",
        api_version: "v1"
      }
    }

    case Investigations.create_case(case_params) do
      {:ok, case_record} ->
        {:ok, APIAdapter.case_to_session(case_record)}

      {:error, changeset} ->
        {:error, APIAdapter.changeset_to_error(changeset)}
    end
  end

  @doc """
  Get session details.
  """
  @spec get_session(term()) :: {:ok, term()} | {:error, term()}
  def get_session(session_id) do
    case Investigations.get_case_with_runs(session_id) do
      {:ok, case_record} ->
        {:ok, APIAdapter.case_to_session(case_record)}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  List sessions with filters.
  """
  @spec list_sessions(term()) :: list()
  def list_sessions(opts \\ []) do
    case Investigations.list_cases(opts) do
      {:ok, cases} ->
        sessions = Enum.map(cases, &APIAdapter.case_to_session/1)
        {:ok, sessions}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Update session metadata.
  """
  @spec update_session(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_session(session_id, updates) do
    with {:ok, case_record} <- get_case(session_id),
         {:ok, updated_case} <- Investigations.update_case(case_record, updates) do
      {:ok, APIAdapter.case_to_session(updated_case)}
    end
  end

  @doc """
  Archive session (soft delete).
  """
  @spec archive_session(term()) :: term()
  def archive_session(session_id) do
    with {:ok, case_record} <- get_case(session_id),
         {:ok, archived_case} <-
           Investigations.update_case(case_record, %{status: :archived}) do
      {:ok, APIAdapter.case_to_session(archived_case)}
    end
  end

  ## Job Management

  @doc """
  Start new job for session.
  """
  @spec start_job(term()) :: {:ok, pid()} | {:error, term()}
  def start_job(session_id) do
    with {:ok, case_record} <- get_case(session_id),
         {:ok, run} <- Investigations.start_epistemic_run(case_record),
         {:ok, _coordinator} <- start_coordinator(run.id) do
      {:ok, APIAdapter.run_to_job(run)}
    end
  end

  @doc """
  Get job status and progress.
  """
  @spec get_job_status(term()) :: {:ok, term()} | {:error, term()}
  def get_job_status(job_id) do
    case Investigations.get_run_with_results(job_id) do
      {:ok, run} ->
        {:ok, APIAdapter.run_to_job_status(run)}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  List jobs for session.
  """
  @spec list_jobs(term()) :: list()
  def list_jobs(session_id) do
    runs = Investigations.list_runs_for_case(session_id)
    jobs = Enum.map(runs, &APIAdapter.run_to_job/1)
    {:ok, jobs}
  end

  @doc """
  Cancel running job.
  """
  @spec cancel_job(term()) :: term()
  def cancel_job(job_id) do
    with {:ok, run} <- get_run(job_id),
         :ok <- cancel_coordinator(job_id),
         {:ok, cancelled_run} <- Investigations.fail_run(run, "Cancelled by user") do
      {:ok, APIAdapter.run_to_job(cancelled_run)}
    end
  end

  ## Artifact Management

  @doc """
  List artifacts for job.
  """
  @spec list_artifacts(term(), term()) :: list()
  def list_artifacts(job_id, opts \\ []) do
    artifacts =
      job_id
      |> Investigations.list_ir_results(opts)
      |> Enum.map(&APIAdapter.ir_result_to_artifact/1)

    {:ok, artifacts}
  end

  @doc """
  Get specific artifact.

  Retrieves an IR result artifact by its ID. Since IRResult doesn't have a direct
  get_by_id function, we query through Ecto directly.
  """
  @spec get_artifact(term()) :: {:ok, term()} | {:error, term()}
  def get_artifact(artifact_id) when is_binary(artifact_id) do
    import Ecto.Query

    query =
      from r in Prismatic.Investigations.IRResult,
        where: r.id == ^artifact_id,
        preload: [:run]

    case Prismatic.Repo.one(query) do
      nil ->
        {:error, :not_found}

      ir_result ->
        {:ok, APIAdapter.ir_result_to_artifact(ir_result)}
    end
  rescue
    Ecto.Query.CastError ->
      {:error, :invalid_artifact_id}
  end

  def get_artifact(artifact_id) when is_atom(artifact_id) do
    get_artifact(Atom.to_string(artifact_id))
  end

  def get_artifact(_artifact_id) do
    {:error, :invalid_artifact_id}
  end

  ## Report Management

  @doc """
  Get final report for job.
  """
  @spec get_report(term()) :: {:ok, term()} | {:error, term()}
  def get_report(job_id) do
    case Investigations.get_report_for_run(job_id) do
      nil ->
        {:error, :not_found}

      report ->
        {:ok, APIAdapter.report_to_api(report)}
    end
  end

  @doc """
  Export report in specified format.
  """
  @spec export_report(term(), term()) :: term()
  def export_report(report_id, format) do
    with {:ok, report} <- get_report_by_id(report_id) do
      case format do
        :markdown ->
          markdown = Prismatic.Investigations.EpistemicReport.to_markdown(report)
          {:ok, markdown}

        :json ->
          {:ok, APIAdapter.report_to_api(report)}

        _ ->
          {:error, :unsupported_format}
      end
    end
  end

  ## Private Helpers

  defp get_case(case_id) do
    case Investigations.get_case_with_runs(case_id) do
      {:ok, case_record} -> {:ok, case_record}
      {:error, :not_found} -> {:error, :not_found}
    end
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  defp get_run(run_id) do
    run = Investigations.get_run!(run_id)
    {:ok, run}
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  defp get_report_by_id(report_id) do
    report = Investigations.get_report!(report_id)
    {:ok, report}
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  defp start_coordinator(run_id) do
    case RunCoordinator.start_link(run_id: run_id) do
      {:ok, pid} ->
        # Start the run via coordinator
        RunCoordinator.start_run(run_id)
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        {:ok, pid}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp cancel_coordinator(run_id) do
    via = {:via, Registry, {Prismatic.Investigations.Registry, run_id}}

    case GenServer.whereis(via) do
      nil ->
        :ok

      pid ->
        GenServer.call(pid, {:fail, "Cancelled by API"}, 30_000)
    end
  rescue
    _ -> :ok
  end

  defp parse_identifier_type(type) when is_atom(type), do: type
  defp parse_identifier_type(type) when is_binary(type), do: String.to_existing_atom(type)
  defp parse_identifier_type(_), do: :email

  defp parse_priority(priority) when is_atom(priority), do: priority
  defp parse_priority(priority) when is_binary(priority), do: String.to_existing_atom(priority)
  defp parse_priority(_), do: :normal
end
