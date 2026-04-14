# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintCore.InvestigationOrchestrator do
  @moduledoc """
  Coordinates multi-tool OSINT investigations with DB persistence.

  Orchestrates the full investigation lifecycle:
  1. Creates an investigation case via `Prismatic.Investigations`
  2. Starts an epistemic run
  3. Executes selected OSINT tools concurrently via `ToolExecutor`
  4. Stores each tool result as an IR result
  5. Generates a summary report
  6. Broadcasts progress via PubSub

  ## PubSub Topics

  - `"osint:investigation:{case_id}"` — per-investigation progress events
  - Events: `{:tool_started, slug}`, `{:tool_completed, slug, result}`,
            `{:tool_failed, slug, error}`, `{:investigation_complete, summary}`

  ## Usage

      # Start investigation with auto-extracted tools
      {:ok, case_id} = InvestigationOrchestrator.start_investigation(%{
        query: "jan@example.cz",
        identifier_type: :email,
        tool_slugs: ["global-hunter-io", "global-hibp"],
        title: "Email investigation"
      })

      # Re-run single tool on existing case
      {:ok, result} = InvestigationOrchestrator.rerun_tool(case_id, "global-hibp")

      # Get full investigation
      {:ok, investigation} = InvestigationOrchestrator.get_investigation(case_id)
  """

  require Logger

  # Prismatic.Investigations lives in :prismatic app which can't be a compile-time
  # dependency (circular). Functions are resolved at runtime in the umbrella.
  @compile {:no_warn_undefined, Prismatic.Investigations}
  alias Prismatic.Investigations
  alias PrismaticOsintCore.ToolExecutor
  alias PrismaticOsintCore.ToolRegistry

  @pubsub PrismaticOsintCore.PubSub
  @task_supervisor PrismaticOsintCore.TaskSupervisor

  @type investigation_params :: %{
          query: String.t(),
          identifier_type: atom(),
          tool_slugs: [String.t()],
          title: String.t() | nil,
          description: String.t() | nil,
          metadata: map() | nil
        }

  @doc """
  Start a new multi-tool investigation.

  Creates a case, starts an epistemic run, and executes all selected tools
  concurrently. Progress is broadcast via PubSub.

  Returns the case ID immediately; tools execute asynchronously.
  """
  @spec start_investigation(investigation_params()) :: {:ok, String.t()} | {:error, term()}
  def start_investigation(params) do
    with {:ok, case_record} <- create_case(params),
         {:ok, run} <- Investigations.start_epistemic_run(case_record),
         :ok <- execute_tools(case_record, run, params) do
      {:ok, case_record.id}
    end
  end

  @doc """
  Re-run a single tool on an existing investigation case.

  Creates a new epistemic run, executes the tool, and stores the result.
  """
  @spec rerun_tool(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def rerun_tool(case_id, tool_slug) do
    with {:ok, case_record} <- Investigations.get_case_with_runs(case_id),
         {:ok, run} <- Investigations.start_epistemic_run(case_record),
         {:ok, _tool} <- ToolRegistry.get_tool(tool_slug) do
      query = case_record.identifier

      Task.Supervisor.start_child(@task_supervisor, fn ->
        execute_single_tool(case_record.id, run, tool_slug, query)
      end)

      {:ok, %{run_id: run.id, tool_slug: tool_slug, status: :started}}
    end
  end

  @doc """
  Get full investigation data: case + runs + results + reports.
  """
  @spec get_investigation(String.t()) :: {:ok, map()} | {:error, term()}
  def get_investigation(case_id) do
    with {:ok, case_record} <- Investigations.get_case_with_runs(case_id) do
      runs = Investigations.list_runs_for_case(case_id)

      runs_with_results =
        Enum.map(runs, fn run ->
          results = Investigations.list_ir_results(run.id)
          report = Investigations.get_report_for_run(run.id)

          %{
            run: run,
            results: results,
            report: report
          }
        end)

      {:ok,
       %{
         case: case_record,
         runs: runs_with_results,
         latest_run: List.first(runs_with_results)
       }}
    end
  end

  @doc """
  List recent investigations with basic metadata.
  """
  @spec list_recent(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_recent(opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    Investigations.list_cases(limit: limit)
  end

  # Private implementation

  @spec create_case(investigation_params()) :: {:ok, struct()} | {:error, term()}
  defp create_case(params) do
    identifier_type = Map.get(params, :identifier_type, :person)

    attrs = %{
      identifier: params.query,
      identifier_type: identifier_type,
      title: Map.get(params, :title, "OSINT Investigation: #{params.query}"),
      description: Map.get(params, :description),
      status: :initialized,
      priority: :normal,
      metadata:
        Map.get(params, :metadata, %{
          tool_slugs: params.tool_slugs,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }),
      tags: ["osint", "investigation", to_string(identifier_type)]
    }

    Investigations.create_case(attrs)
  end

  @spec execute_tools(struct(), struct(), investigation_params()) :: :ok
  defp execute_tools(case_record, run, params) do
    tool_slugs = params.tool_slugs
    total = length(tool_slugs)
    query = params.query

    # Update case to running
    Investigations.update_case(case_record, %{status: :running})

    # Execute each tool in a supervised task
    Task.Supervisor.start_child(@task_supervisor, fn ->
      results =
        tool_slugs
        |> Enum.with_index(1)
        |> Enum.map(fn {slug, index} ->
          broadcast_progress(case_record.id, %{
            phase: :executing,
            current_tool: slug,
            tool_index: index,
            total_tools: total,
            percentage: round(index / total * 80)
          })

          execute_single_tool(case_record.id, run, slug, query)
        end)

      # Update run progress
      completed_count = Enum.count(results, fn {status, _} -> status == :ok end)
      failed_count = Enum.count(results, fn {status, _} -> status == :error end)

      broadcast_progress(case_record.id, %{
        phase: :synthesizing,
        percentage: 90,
        completed: completed_count,
        failed: failed_count
      })

      # Generate report
      generate_report(case_record, run, completed_count, failed_count, total)

      # Complete run
      Investigations.complete_run(run)
      Investigations.update_case(case_record, %{status: :completed})

      broadcast_progress(case_record.id, %{
        phase: :completed,
        percentage: 100,
        completed: completed_count,
        failed: failed_count,
        total: total
      })

      Phoenix.PubSub.broadcast(
        @pubsub,
        "osint:investigation:#{case_record.id}",
        {:investigation_complete,
         %{
           case_id: case_record.id,
           run_id: run.id,
           completed: completed_count,
           failed: failed_count,
           total: total
         }}
      )
    end)

    :ok
  rescue
    e in [
      Ecto.QueryError,
      Postgrex.Error,
      DBConnection.ConnectionError,
      ArgumentError,
      RuntimeError,
      MatchError,
      KeyError,
      ErlangError
    ] ->
      Logger.error("Failed to start tool execution: #{Exception.message(e)}")
      {:error, :execution_failed}
  end

  @spec execute_single_tool(String.t(), struct(), String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  defp execute_single_tool(case_id, run, tool_slug, query) do
    Phoenix.PubSub.broadcast(
      @pubsub,
      "osint:investigation:#{case_id}",
      {:tool_started, tool_slug}
    )

    case ToolExecutor.execute_sync(tool_slug, query, %{}, timeout: 30_000) do
      {:ok, tool_run} ->
        # Store as IR result
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: tool_slug,
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{
            tool_slug: tool_slug,
            status: tool_run.status,
            result: tool_run.result,
            started_at: tool_run.started_at,
            completed_at: tool_run.completed_at
          },
          metadata: %{source: "osint_tool", tool_slug: tool_slug}
        })

        Phoenix.PubSub.broadcast(
          @pubsub,
          "osint:investigation:#{case_id}",
          {:tool_completed, tool_slug, tool_run}
        )

        {:ok, tool_run}

      {:error, reason} ->
        error_str = if is_binary(reason), do: reason, else: inspect(reason)

        # Store failed result
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: tool_slug,
          artifact_type: :osint_data,
          confidence: 0.0,
          data: %{
            tool_slug: tool_slug,
            status: :failed,
            error: error_str
          },
          metadata: %{source: "osint_tool", tool_slug: tool_slug, failed: true}
        })

        Phoenix.PubSub.broadcast(
          @pubsub,
          "osint:investigation:#{case_id}",
          {:tool_failed, tool_slug, error_str}
        )

        {:error, reason}
    end
  rescue
    e in [
      Ecto.QueryError,
      Postgrex.Error,
      DBConnection.ConnectionError,
      ArgumentError,
      RuntimeError,
      MatchError,
      KeyError,
      ErlangError
    ] ->
      error_msg = Exception.message(e)
      Logger.error("Tool execution error for #{tool_slug}: #{error_msg}")

      Phoenix.PubSub.broadcast(
        @pubsub,
        "osint:investigation:#{case_id}",
        {:tool_failed, tool_slug, error_msg}
      )

      {:error, {:execution_error, error_msg}}
  end

  defp generate_report(case_record, run, completed, failed, total) do
    ir_results = Investigations.list_ir_results(run.id)

    successful_results =
      ir_results
      |> Enum.filter(fn r ->
        data = r.data || %{}
        Map.get(data, "status") != "failed" and Map.get(data, :status) != :failed
      end)

    tool_names =
      successful_results
      |> Enum.map(fn r -> r.agent_id end)
      |> Enum.uniq()
      |> Enum.join(", ")

    summary =
      "OSINT investigation for '#{case_record.identifier}' completed. " <>
        "#{completed}/#{total} tools succeeded, #{failed} failed. " <>
        "Tools used: #{tool_names}."

    report_data = Investigations.synthesize_report_data(run.id)

    sections = [
      %{
        "title" => "OSINT Results",
        "content" => summary,
        "confidence" => if(total > 0, do: completed / total, else: 0.0)
      }
    ]

    Investigations.create_report(%{
      case_id: case_record.id,
      run_id: run.id,
      summary: summary,
      sections: sections,
      sources:
        Enum.map(successful_results, fn r ->
          %{
            "type" => r.agent_id,
            "timestamp" => DateTime.to_iso8601(r.inserted_at)
          }
        end),
      risk_assessment: report_data.risk_assessment,
      evidence: report_data.evidence
    })
  rescue
    e in [
      Ecto.QueryError,
      Postgrex.Error,
      DBConnection.ConnectionError,
      ArgumentError,
      RuntimeError,
      MatchError,
      KeyError
    ] ->
      Logger.error("Failed to generate report: #{Exception.message(e)}")
      :ok
  end

  defp broadcast_progress(case_id, progress) do
    Phoenix.PubSub.broadcast(
      @pubsub,
      "osint:investigation:#{case_id}",
      {:investigation_progress, progress}
    )
  rescue
    _ in [ArgumentError, RuntimeError] -> :ok
  end
end
