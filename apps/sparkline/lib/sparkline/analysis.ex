defmodule Sparkline.Analysis do
  @moduledoc """
  The Analysis context for SPARKLINE's epistemic content analysis.
  Provides core analysis functionality with Lite and Pro modes.
  """

  import Ecto.Query
  alias Sparkline.Repo
  alias Sparkline.Analysis.{Analysis, Analyzer, DualComparison}

  @doc """
  Creates and executes an analysis with HARD retention.
  Enforces maximum 10 active analyses per workspace.
  """
  def create_analysis(attrs \\ %{}) do
    workspace_id = attrs["workspace_id"] || Map.get(attrs, :workspace_id)

    # Normalize result_data if present to ensure JSON safety
    normalized_attrs =
      if Map.has_key?(attrs, :result_data) || Map.has_key?(attrs, "result_data") do
        result_data = attrs[:result_data] || attrs["result_data"]

        attrs
        |> Map.delete(:result_data)
        |> Map.delete("result_data")
        |> Map.put(:result_data, normalize_json_term(result_data))
      else
        attrs
      end

    # Transaction to ensure atomicity of insert + retention
    result =
      Repo.transaction(fn ->
        # Insert the new analysis
        case %Analysis{}
             |> Analysis.changeset(normalized_attrs)
             |> Repo.insert() do
          {:ok, analysis} ->
            # Enforce retention within same transaction
            enforce_retention(workspace_id, 15)
            analysis

          {:error, changeset} ->
            Repo.rollback(changeset)
        end
      end)

    case result do
      {:ok, analysis} ->
        # Check config for sync vs async processing
        if Application.get_env(:sparkline, :analysis_async, true) do
          # Async mode (dev/prod): Start supervised async processing
          task_spec = %{
            id: "analysis_#{analysis.id}",
            start: {Task, :start_link, [fn -> execute_analysis_safe(analysis) end]},
            restart: :temporary
          }

          case DynamicSupervisor.start_child(Sparkline.AnalysisSupervisor, task_spec) do
            {:ok, _pid} ->
              {:ok, analysis}

            {:error, reason} ->
              # Fallback: mark as failed immediately
              update_analysis(analysis, %{
                status: "failed",
                error_message: "Failed to start analysis: #{inspect(reason)}",
                failed_at: DateTime.utc_now()
              })

              {:ok, analysis}
          end
        else
          # Sync mode (test): Run processing inline
          execute_analysis_safe(analysis)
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
          # Continue with original if update fails
          {:error, _} -> analysis
        end

      # Execute analysis with timeout for lite mode
      result =
        case analysis.analysis_type do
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
          processing_time =
            case analysis.started_at do
              nil -> nil
              started -> DateTime.diff(DateTime.utc_now(), started, :millisecond)
            end

          # Normalize the result data to ensure it's JSON-safe
          normalized_result = normalize_json_term(analysis_result)

          update_analysis(analysis, %{
            status: "completed",
            result_data: normalized_result,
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
  Only returns non-archived analyses.
  """
  def list_analyses(workspace_id, params \\ %{}) do
    page = Map.get(params, "page", 1)
    per_page = Map.get(params, "per_page", 20)

    query =
      from a in Analysis,
        where: a.workspace_id == ^workspace_id,
        where: is_nil(a.archived_at),
        order_by: [desc: a.inserted_at]

    query
    |> Repo.paginate(page: page, page_size: per_page)
  end

  @doc """
  Updates an analysis.
  """
  def update_analysis(%Analysis{} = analysis, attrs) do
    # Normalize result_data if present to ensure JSON safety
    normalized_attrs =
      if Map.has_key?(attrs, :result_data) do
        Map.put(attrs, :result_data, normalize_json_term(attrs.result_data))
      else
        attrs
      end

    analysis
    |> Analysis.changeset(normalized_attrs)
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
  Deletes an analysis for a specific workspace.
  Returns error if analysis doesn't exist or doesn't belong to workspace.
  """
  def delete_workspace_analysis(id, workspace_id) do
    case get_analysis_for_workspace(id, workspace_id) do
      nil ->
        {:error, :not_found}

      analysis ->
        Repo.delete(analysis)
    end
  end

  @doc """
  Archives an analysis (soft delete).
  """
  def archive_analysis(%Analysis{} = analysis) do
    update_analysis(analysis, %{archived_at: DateTime.utc_now()})
  end

  @doc """
  Lists workspace analyses optimized for history endpoint.
  Returns only successful analyses with relevant fields.

  Options:
    - :limit - Maximum number of results (default: 10, max: 100)
  """
  def list_workspace_analyses(workspace_id, opts \\ []) do
    limit =
      opts
      |> Keyword.get(:limit, 10)
      |> max(1)
      |> min(100)

    query =
      from a in Analysis,
        where: a.workspace_id == ^workspace_id,
        where: is_nil(a.archived_at),
        order_by: [desc: a.inserted_at],
        limit: ^limit,
        select: %{
          id: a.id,
          input_type: a.input_type,
          input_content: a.input_content,
          platform: fragment("?->'platform'", a.input_metadata),
          confidence_score: a.confidence_score,
          result_summary: a.result_summary,
          processing_time_ms: a.processing_time_ms,
          created_at: a.inserted_at,
          status: a.status,
          input_metadata: a.input_metadata
        }

    Repo.all(query)
  end

  @doc """
  Creates an analysis and manages retention.
  After creating, keeps only the N most recent analyses for the workspace.
  """
  def create_analysis_with_retention(attrs, workspace_id, keep_count \\ 15) do
    # Add workspace_id to attrs
    attrs_with_workspace = Map.put(attrs, :workspace_id, workspace_id)

    result =
      %Analysis{}
      |> Analysis.changeset(attrs_with_workspace)
      |> Repo.insert()

    case result do
      {:ok, analysis} ->
        # Cleanup old analyses in the background
        Task.start(fn ->
          cleanup_old_analyses(workspace_id, keep_count)
        end)

        {:ok, analysis}

      error ->
        error
    end
  end

  @doc """
  Cleans up old analyses for a workspace, keeping only the N most recent.
  This is done efficiently in a single query.
  """
  def cleanup_old_analyses(workspace_id, keep_count \\ 15) do
    # Subquery to find the IDs to keep (newest N)
    keep_ids_query =
      from a in Analysis,
        where: a.workspace_id == ^workspace_id,
        where: a.status == "completed",
        where: is_nil(a.archived_at),
        order_by: [desc: a.inserted_at],
        limit: ^keep_count,
        select: a.id

    # Delete everything NOT in the keep list
    delete_query =
      from a in Analysis,
        where: a.workspace_id == ^workspace_id,
        where: a.status == "completed",
        where: is_nil(a.archived_at),
        where: a.id not in subquery(keep_ids_query)

    case Repo.delete_all(delete_query) do
      {deleted_count, _} when deleted_count > 0 ->
        {:ok, deleted_count}

      _ ->
        {:ok, 0}
    end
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

  @doc """
  Enforces retention limit for analyses in a workspace.
  Soft-archives older analyses beyond the limit.
  Must be called within a transaction for consistency.
  """
  def enforce_retention(workspace_id, keep_count \\ 15) do
    # Subquery to find the IDs to keep (newest N)
    keep_ids_query =
      from a in Analysis,
        where: a.workspace_id == ^workspace_id,
        where: is_nil(a.archived_at),
        order_by: [desc: a.inserted_at, desc: a.id],
        limit: ^keep_count,
        select: a.id

    # Update everything NOT in the keep list to be archived
    archive_query =
      from a in Analysis,
        where: a.workspace_id == ^workspace_id,
        where: is_nil(a.archived_at),
        where: a.id not in subquery(keep_ids_query),
        update: [set: [archived_at: ^DateTime.utc_now()]]

    {archived_count, _} = Repo.update_all(archive_query, [])
    archived_count
  end

  @doc """
  Enforce retention limit for dual comparisons per workspace.
  Deletes older comparisons beyond the limit (hard delete).
  Must be called within a transaction for consistency.
  """
  def enforce_dual_comparison_retention(workspace_id, keep_count \\ 15) do
    # Subquery to find the IDs to keep (newest N)
    keep_ids_query =
      from dc in DualComparison,
        where: dc.workspace_id == ^workspace_id,
        order_by: [desc: dc.inserted_at, desc: dc.id],
        limit: ^keep_count,
        select: dc.id

    # Delete everything NOT in the keep list
    delete_query =
      from dc in DualComparison,
        where: dc.workspace_id == ^workspace_id,
        where: dc.id not in subquery(keep_ids_query)

    {deleted_count, _} = Repo.delete_all(delete_query)
    deleted_count
  end

  # Helper function to normalize data structures for JSON encoding
  defp normalize_json_term(term) do
    # First sanitize UTF-8 to prevent encoding errors
    term = Sparkline.Utils.StringSanitizer.sanitize_data(term)

    cond do
      # Convert tuples to lists recursively
      is_tuple(term) ->
        term |> Tuple.to_list() |> Enum.map(&normalize_json_term/1)

      # Process lists recursively
      is_list(term) ->
        Enum.map(term, &normalize_json_term/1)

      # Process maps recursively, converting atom keys to strings
      is_map(term) and not is_struct(term) ->
        term
        |> Enum.into(%{}, fn {k, v} ->
          {normalize_key(k), normalize_json_term(v)}
        end)

      # Handle Vision.AnalysisResult struct specially to prevent Jason.Encoder errors
      is_struct(term, Sparkline.Vision.AnalysisResult) ->
        term
        |> Sparkline.Vision.AnalysisResult.to_public_map()
        |> normalize_json_term()

      # Preserve safe structs like DateTime and Decimal as-is
      is_struct(term, DateTime) or is_struct(term, Decimal) ->
        term

      # Convert other structs to maps to prevent JSON encoding errors
      is_struct(term) ->
        term
        |> Map.from_struct()
        |> normalize_json_term()

      # Pass through primitive types
      true ->
        term
    end
  end

  defp normalize_key(key) when is_atom(key), do: Atom.to_string(key)
  defp normalize_key(key), do: key

  # === DUAL COMPARISON FUNCTIONS ===

  @doc """
  Creates a dual comparison record from dual analysis result.
  Enforces retention limit of 15 comparisons per workspace.
  """
  def create_dual_comparison(dual_result, workspace_id, analysis_a, analysis_b, request_id) do
    attrs =
      DualComparison.from_dual_result(
        dual_result,
        workspace_id,
        analysis_a,
        analysis_b,
        request_id
      )

    # Transaction to ensure atomicity of insert + retention
    result =
      Repo.transaction(fn ->
        case %DualComparison{}
             |> DualComparison.changeset(attrs)
             |> Repo.insert() do
          {:ok, comparison} ->
            # Enforce retention within same transaction
            enforce_dual_comparison_retention(workspace_id, 15)
            comparison

          {:error, changeset} ->
            Repo.rollback(changeset)
        end
      end)

    case result do
      {:ok, comparison} -> {:ok, comparison}
      {:error, changeset} -> {:error, changeset}
    end
  end

  @doc """
  Get dual comparison history for a workspace.
  Returns last N comparisons ordered by most recent first.
  """
  def get_dual_comparison_history(workspace_id, limit \\ 15) do
    DualComparison
    |> where([dc], dc.workspace_id == ^workspace_id)
    |> order_by([dc], desc: dc.inserted_at)
    |> limit(^limit)
    |> preload([:analysis_a, :analysis_b])
    |> Repo.all()
  end

  @doc """
  Get a specific dual comparison by ID and workspace.
  """
  def get_dual_comparison(id, workspace_id) do
    DualComparison
    |> where([dc], dc.id == ^id and dc.workspace_id == ^workspace_id)
    |> Repo.one()
  end

  @doc """
  Get dual comparison by request ID (for debugging/support).
  """
  def get_dual_comparison_by_request_id(request_id) do
    DualComparison
    |> where([dc], dc.request_id == ^request_id)
    |> Repo.one()
  end
end
