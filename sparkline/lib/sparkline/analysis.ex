defmodule Sparkline.Analysis do
  @moduledoc """
  The Analysis context for SPARKLINE's epistemic content analysis.
  Provides core analysis functionality with Lite and Pro modes.
  """

  import Ecto.Query
  alias Sparkline.Repo
  alias Sparkline.Analysis.{Analysis, Analyzer}

  @doc """
  Creates and executes an analysis.
  """
  def create_analysis(attrs \\ %{}) do
    %Analysis{}
    |> Analysis.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, analysis} ->
        # Start supervised async processing
        task_spec = %{
          id: "analysis_#{analysis.id}",
          start: {Task, :start_link, [fn -> execute_analysis_safe(analysis) end]},
          restart: :temporary
        }

        case DynamicSupervisor.start_child(Sparkline.AnalysisSupervisor, task_spec) do
          {:ok, _pid} -> {:ok, analysis}
          {:error, reason} ->
            # Fallback: mark as failed immediately
            update_analysis(analysis, %{
              status: "failed",
              error_message: "Failed to start analysis: #{inspect(reason)}",
              failed_at: DateTime.utc_now()
            })
            {:ok, analysis}
        end

      error ->
        error
    end
  end

  @doc """
  Safely executes the analysis pipeline with comprehensive error handling.
  """
  def execute_analysis_safe(%Analysis{} = analysis) do
    try do
      # Update to processing with started_at timestamp
      analysis =
        case update_analysis(analysis, %{
          status: "processing",
          started_at: DateTime.utc_now()
        }) do
          {:ok, updated_analysis} -> updated_analysis
          {:error, _} -> analysis  # Continue with original if update fails
        end

      # Execute analysis with timeout for lite mode
      result = case analysis.analysis_type do
        "lite" ->
          # 2 second timeout for lite mode (user requirement)
          task = Task.async(fn -> Analyzer.analyze(analysis) end)
          try do
            Task.await(task, 2000)
          catch
            :exit, {:timeout, _} -> {:error, "timeout"}
          end

        _ ->
          # No timeout for pro/auto modes
          Analyzer.analyze(analysis)
      end

      # Handle result
      case result do
        {:ok, analysis_result} ->
          processing_time = case analysis.started_at do
            nil -> nil
            started -> DateTime.diff(DateTime.utc_now(), started, :millisecond)
          end

          update_analysis(analysis, %{
            status: "completed",
            result_data: analysis_result,
            processing_time_ms: processing_time,
            completed_at: DateTime.utc_now()
          })

        {:error, "timeout"} ->
          update_analysis(analysis, %{
            status: "failed",
            error_message: "Analysis timeout (#{analysis.analysis_type} mode)",
            failed_at: DateTime.utc_now()
          })

        {:error, reason} ->
          update_analysis(analysis, %{
            status: "failed",
            error_message: to_string(reason),
            failed_at: DateTime.utc_now()
          })
      end

    rescue
      e ->
        update_analysis(analysis, %{
          status: "failed",
          error_message: "Analysis error: #{Exception.message(e)}",
          error_details: %{
            exception: Exception.format(:error, e, __STACKTRACE__)
          },
          failed_at: DateTime.utc_now()
        })
    catch
      :exit, reason ->
        update_analysis(analysis, %{
          status: "failed",
          error_message: "Analysis process exited: #{inspect(reason)}",
          failed_at: DateTime.utc_now()
        })
    end
  end

  @doc """
  Executes the analysis pipeline (legacy - kept for compatibility).
  """
  def execute_analysis(%Analysis{} = analysis) do
    execute_analysis_safe(analysis)
  end

  @doc """
  Gets an analysis by ID.
  """
  def get_analysis(id), do: Repo.get(Analysis, id)

  @doc """
  Gets an analysis by ID for a specific workspace.
  """
  def get_analysis_for_workspace(id, workspace_id) do
    Repo.get_by(Analysis, id: id, workspace_id: workspace_id)
  end

  @doc """
  Lists analyses for a workspace with pagination.
  """
  def list_analyses(workspace_id, params \\ %{}) do
    page = Map.get(params, "page", 1)
    per_page = Map.get(params, "per_page", 20)

    query =
      from a in Analysis,
        where: a.workspace_id == ^workspace_id,
        order_by: [desc: a.inserted_at]

    query
    |> Repo.paginate(page: page, page_size: per_page)
  end

  @doc """
  Updates an analysis.
  """
  def update_analysis(%Analysis{} = analysis, attrs) do
    analysis
    |> Analysis.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Updates the status of an analysis.
  """
  def update_status(%Analysis{} = analysis, status) do
    update_analysis(analysis, %{status: status})
  end

  @doc """
  Deletes an analysis.
  """
  def delete_analysis(%Analysis{} = analysis) do
    Repo.delete(analysis)
  end

  @doc """
  Archives an analysis (soft delete).
  """
  def archive_analysis(%Analysis{} = analysis) do
    update_analysis(analysis, %{archived_at: DateTime.utc_now()})
  end

  @doc """
  Gets analysis statistics for a workspace.
  """
  def get_statistics(workspace_id) do
    query =
      from a in Analysis,
        where: a.workspace_id == ^workspace_id,
        select: %{
          total: count(a.id),
          completed: sum(fragment("CASE WHEN ? = 'completed' THEN 1 ELSE 0 END", a.status)),
          failed: sum(fragment("CASE WHEN ? = 'failed' THEN 1 ELSE 0 END", a.status)),
          processing: sum(fragment("CASE WHEN ? = 'processing' THEN 1 ELSE 0 END", a.status)),
          avg_processing_time: avg(a.processing_time_ms)
        }

    Repo.one(query)
  end
end