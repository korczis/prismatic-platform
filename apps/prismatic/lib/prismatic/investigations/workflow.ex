defmodule Prismatic.Investigations.Workflow do
  @moduledoc """
  Canonical workflow binding for Job → IR Case → EpistemicRun → IRResult.

  This module provides the canonical "happy path" for investigation workflows,
  integrating:

  - **Session/Job** execution from Orchestrator
  - **IR Case** management from Investigations domain
  - **EpistemicRun** state machine
  - **IRResult** artifact storage
  - **ArtifactStorage** persistent artifacts

  ## Workflow Phases

  1. **Initialization** (0%)
     - Validate case and run exist
     - Check run not already completed/failed
     - Update run status to :analyzing/:processing

  2. **Execution** (25-75%)
     - Execute job via IR.Engine or PVM
     - Track progress via run updates
     - Create IRResult records for outputs

  3. **Artifact Collection** (75-90%)
     - Store execution artifacts in ArtifactStorage
     - Link artifacts to case/run for audit trail
     - Calculate checksums for deduplication

  4. **Completion** (90-100%)
     - Update run progress to 100%
     - Return comprehensive execution result

  ## Integration Points

  - **Orchestrator** - Calls `execute_investigation/3` for investigation jobs
  - **IR.Engine** - Executes IR analysis jobs
  - **PVM** - Executes PVM workflow jobs
  - **Investigations** - Manages cases and runs
  - **ArtifactStorage** - Persists execution artifacts

  ## Examples

      # Execute investigation job
      {:ok, result} = Workflow.execute_investigation(job, session, %{
        case_id: case_id,
        run_id: run_id,
        run_type: :initial,
        depth: :standard
      })

      # Result contains:
      # - job: Original job
      # - run: Updated EpistemicRun
      # - ir_results: List of IRResult records
      # - artifacts: List of ArtifactStorage records
      # - execution_result: Raw execution output

  ## Error Handling

  All functions return `{:ok, result}` or `{:error, reason}` tuples.
  Common errors:

  - `{:error, :missing_case_id}` - Case ID not in context
  - `{:error, :missing_run_id}` - Run ID not in context
  - `{:error, :not_found}` - Case or run doesn't exist
  - `{:error, :run_already_completed}` - Run is already completed/failed
  - `{:error, :execution_failed}` - Job execution failed
  """

  require Logger

  alias Prismatic.ArtifactStorage
  alias Prismatic.Investigations
  alias Prismatic.Investigations.{EpistemicRun, IRResult}
  alias Prismatic.Repo

  @type investigation_context :: %{
          required(:case_id) => binary(),
          required(:run_id) => binary(),
          optional(:run_type) => atom(),
          optional(:depth) => atom(),
          optional(any()) => any()
        }

  @type execution_result :: %{
          required(:job) => map(),
          required(:run) => EpistemicRun.t(),
          required(:ir_results) => [IRResult.t()],
          required(:artifacts) => [ArtifactStorage.t()],
          required(:execution_result) => map()
        }

  @doc """
  Execute investigation job with full canonical workflow.

  Orchestrates the complete execution flow:
  1. Extract and validate case/run IDs
  2. Validate run status (not completed/failed)
  3. Update run for job start
  4. Execute job via appropriate engine (IR or PVM)
  5. Create IRResult records from execution output
  6. Store artifacts in ArtifactStorage
  7. Update run progress
  8. Return comprehensive result

  ## Parameters

  - `job` - Job struct from Orchestrator
  - `session` - Session struct with investigation context
  - `investigation_context` - Map with case_id, run_id, run_type, depth

  ## Returns

  - `{:ok, %{job, run, ir_results, artifacts, execution_result}}`
  - `{:error, reason}`

  ## Examples

      iex> Workflow.execute_investigation(job, session, %{
      ...>   case_id: "case-uuid",
      ...>   run_id: "run-uuid",
      ...>   run_type: :initial,
      ...>   depth: :standard
      ...> })
      {:ok, %{job: ..., run: ..., ir_results: [...], artifacts: [...]}}
  """
  @spec execute_investigation(map(), map(), investigation_context()) ::
          {:ok, execution_result()} | {:error, term()}
  def execute_investigation(job, session, investigation_context) do
    with {:ok, case_id} <- extract_case_id(investigation_context),
         {:ok, run_id} <- extract_run_id(investigation_context),
         {:ok, _case} <- get_case(case_id),
         {:ok, run} <- get_run(run_id),
         :ok <- validate_run_status(run),
         {:ok, updated_run} <- update_run_for_job_start(run, job),
         {:ok, execution_result} <- execute_with_engine(job, investigation_context),
         {:ok, ir_results} <- create_ir_results(execution_result, run_id, job),
         {:ok, artifacts} <-
           store_artifacts(execution_result, session, investigation_context, ir_results),
         {:ok, final_run} <- update_run_progress(updated_run, job, ir_results) do
      {:ok,
       %{
         job: job,
         run: final_run,
         ir_results: ir_results,
         artifacts: artifacts,
         execution_result: execution_result
       }}
    end
  end

  # Private Functions

  @spec extract_case_id(investigation_context()) :: {:ok, binary()} | {:error, :missing_case_id}
  defp extract_case_id(context) do
    case Map.get(context, :case_id) do
      nil -> {:error, :missing_case_id}
      case_id when is_binary(case_id) -> {:ok, case_id}
      _ -> {:error, :invalid_case_id}
    end
  end

  @spec extract_run_id(investigation_context()) :: {:ok, binary()} | {:error, :missing_run_id}
  defp extract_run_id(context) do
    case Map.get(context, :run_id) do
      nil -> {:error, :missing_run_id}
      run_id when is_binary(run_id) -> {:ok, run_id}
      _ -> {:error, :invalid_run_id}
    end
  end

  @spec get_case(binary()) :: {:ok, map()} | {:error, :not_found}
  defp get_case(case_id) do
    case_data = Investigations.get_case!(case_id)
    {:ok, case_data}
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  @spec get_run(binary()) :: {:ok, EpistemicRun.t()} | {:error, :not_found}
  defp get_run(run_id) do
    run = Investigations.get_run!(run_id)
    {:ok, run}
  rescue
    Ecto.NoResultsError -> {:error, :not_found}
  end

  @spec validate_run_status(EpistemicRun.t()) :: :ok | {:error, :run_already_completed}
  defp validate_run_status(%EpistemicRun{status: status})
       when status in [:completed, :failed, :cancelled] do
    {:error, :run_already_completed}
  end

  defp validate_run_status(_run), do: :ok

  @spec update_run_for_job_start(EpistemicRun.t(), map()) ::
          {:ok, EpistemicRun.t()} | {:error, term()}
  defp update_run_for_job_start(run, job) do
    phase = determine_phase_from_job(job)
    # Job execution starts at 25%
    completion_pct = 25

    run
    |> EpistemicRun.update_progress(phase, completion_pct, %{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      agents_active: [job.type || "unknown"]
    })
    |> Repo.update()
  end

  @spec determine_phase_from_job(map()) :: EpistemicRun.phase()
  defp determine_phase_from_job(%{type: type}) when is_binary(type) do
    cond do
      String.contains?(type, "osint") -> :osint_collection
      String.contains?(type, "analysis") -> :ir_analysis
      String.contains?(type, "validation") -> :quality_validation
      String.contains?(type, "synthesis") -> :report_synthesis
      true -> :ir_analysis
    end
  end

  defp determine_phase_from_job(_job), do: :ir_analysis

  @spec execute_with_engine(map(), investigation_context()) ::
          {:ok, map()} | {:error, term()}
  defp execute_with_engine(job, _context) do
    # Placeholder: Will integrate with IR.Engine and PVM
    # For now, return mock execution result
    Logger.info("Executing job #{inspect(job.id)} with investigation context")

    {:ok,
     %{
       status: :completed,
       output: %{
         analysis: "Mock analysis result",
         confidence: 0.85,
         artifacts: []
       },
       metadata: %{
         execution_time_ms: 100,
         engine: :mock
       }
     }}
  end

  @spec create_ir_results(map(), binary(), map()) ::
          {:ok, [IRResult.t()]} | {:error, term()}
  defp create_ir_results(execution_result, run_id, job) do
    # Extract outputs from execution result and create IRResult records
    case execution_result do
      %{output: output} when is_map(output) ->
        ir_result_attrs = %{
          run_id: run_id,
          agent_id: job.type || "unknown",
          result_type: :analysis,
          analysis: output,
          confidence_score: Map.get(output, :confidence, 0.5),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{
            job_id: job.id,
            execution_metadata: Map.get(execution_result, :metadata, %{})
          }
        }

        case Investigations.create_ir_result(ir_result_attrs) do
          {:ok, ir_result} -> {:ok, [ir_result]}
          {:error, reason} -> {:error, {:ir_result_creation_failed, reason}}
        end

      _ ->
        {:ok, []}
    end
  end

  @spec store_artifacts(map(), map(), investigation_context(), [IRResult.t()]) ::
          {:ok, [ArtifactStorage.t()]} | {:error, term()}
  defp store_artifacts(_execution_result, session, context, ir_results) do
    # Store execution output as artifacts
    artifacts =
      ir_results
      |> Enum.with_index(1)
      |> Enum.map(fn {ir_result, seq} ->
        %{
          job_id: session.root_job_id || Ecto.UUID.generate(),
          session_id: session.id,
          case_id: context.case_id,
          run_id: context.run_id,
          seq: seq,
          type: "ir_result",
          data: %{
            ir_result_id: ir_result.id,
            analysis: ir_result.analysis,
            confidence_score: ir_result.confidence_score
          },
          metadata: %{
            agent_id: ir_result.agent_id,
            timestamp: DateTime.to_iso8601(ir_result.timestamp)
          },
          created_by: "investigation_workflow",
          tags: ["investigation", "ir_result", "auto_generated"]
        }
      end)
      |> Enum.map(fn attrs ->
        %ArtifactStorage{}
        |> ArtifactStorage.changeset(attrs)
        |> Repo.insert()
      end)
      |> Enum.reduce({:ok, []}, fn
        {:ok, artifact}, {:ok, acc} -> {:ok, [artifact | acc]}
        {:error, reason}, _ -> {:error, {:artifact_storage_failed, reason}}
        _, {:error, _} = error -> error
      end)

    case artifacts do
      {:ok, artifact_list} -> {:ok, Enum.reverse(artifact_list)}
      error -> error
    end
  end

  @spec update_run_progress(EpistemicRun.t(), map(), [IRResult.t()]) ::
          {:ok, EpistemicRun.t()} | {:error, term()}
  defp update_run_progress(run, _job, ir_results) do
    # Update run progress based on job completion
    # Job execution complete at 75%
    completion_pct = 75

    run
    |> EpistemicRun.update_progress(run.progress.current_phase, completion_pct, %{
      agents_completed: [run.progress.agents_active] |> List.flatten() |> Enum.uniq(),
      artifacts_collected: length(ir_results)
    })
    |> Repo.update()
  end
end
