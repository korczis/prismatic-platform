defmodule Prismatic.AIAD.Pipeline.Executor do
  @moduledoc """
  AIAD Pipeline Executor for issue pipeline integration.

  Executes AIAD pipelines by running through defined stages sequentially,
  delegating agent execution to `Prismatic.Agents.Coordinator`. Each pipeline
  defines a sequence of stages, each backed by a specific agent.

  ## Usage

      {:ok, result} = Executor.execute("issue-created.pipe", %{issue_id: "123"})

  ## Supported Pipelines

  - `issue-created.pipe` - Triggered when a new issue is created
  - `issue-started.pipe` - Triggered when work begins on an issue
  - `issue-review.pipe` - Triggered when issue moves to review
  - `issue-completed.pipe` - Triggered when issue is completed
  - `issue-blocked.pipe` - Triggered when issue becomes blocked
  - `issue-unblocked.pipe` - Triggered when issue is unblocked
  - `issue-reopened.pipe` - Triggered when issue is reopened
  """

  require Logger

  alias Prismatic.Agents.Coordinator

  @type pipeline_id :: String.t()
  @type context :: map()
  @type result :: {:ok, map()} | {:error, term()}
  @type stage :: %{
          id: String.t(),
          agent: String.t(),
          description: String.t(),
          timeout: pos_integer()
        }

  @pipelines %{
    "issue-created.pipe" => [
      %{
        id: "classify",
        agent: "issue-classifier",
        description: "Classify issue type and priority",
        timeout: 10_000
      },
      %{
        id: "notify",
        agent: "notification-agent",
        description: "Send notifications to stakeholders",
        timeout: 5_000
      },
      %{
        id: "setup-env",
        agent: "environment-setup-agent",
        description: "Prepare development environment",
        timeout: 15_000
      }
    ],
    "issue-started.pipe" => [
      %{
        id: "metrics",
        agent: "metrics-collector-agent",
        description: "Collect baseline metrics",
        timeout: 5_000
      },
      %{
        id: "notify",
        agent: "notification-agent",
        description: "Notify team of work start",
        timeout: 5_000
      }
    ],
    "issue-review.pipe" => [
      %{
        id: "review",
        agent: "code-review-agent",
        description: "Perform automated code review",
        timeout: 30_000
      },
      %{
        id: "metrics",
        agent: "metrics-collector-agent",
        description: "Collect review metrics",
        timeout: 5_000
      },
      %{
        id: "notify",
        agent: "notification-agent",
        description: "Notify reviewers",
        timeout: 5_000
      }
    ],
    "issue-completed.pipe" => [
      %{
        id: "metrics",
        agent: "metrics-collector-agent",
        description: "Collect completion metrics",
        timeout: 5_000
      },
      %{
        id: "archive",
        agent: "archival-agent",
        description: "Archive issue artifacts",
        timeout: 10_000
      },
      %{
        id: "notify",
        agent: "notification-agent",
        description: "Send completion notifications",
        timeout: 5_000
      }
    ],
    "issue-blocked.pipe" => [
      %{
        id: "analyze",
        agent: "blocker-analyzer-agent",
        description: "Analyze blocking dependencies",
        timeout: 10_000
      },
      %{
        id: "escalate",
        agent: "escalation-agent",
        description: "Escalate to appropriate team",
        timeout: 5_000
      },
      %{
        id: "notify",
        agent: "notification-agent",
        description: "Notify stakeholders of blocker",
        timeout: 5_000
      }
    ],
    "issue-unblocked.pipe" => [
      %{
        id: "metrics",
        agent: "metrics-collector-agent",
        description: "Record unblock metrics",
        timeout: 5_000
      },
      %{
        id: "notify",
        agent: "notification-agent",
        description: "Notify team issue is unblocked",
        timeout: 5_000
      }
    ],
    "issue-reopened.pipe" => [
      %{
        id: "classify",
        agent: "issue-classifier",
        description: "Reclassify reopened issue",
        timeout: 10_000
      },
      %{
        id: "metrics",
        agent: "metrics-collector-agent",
        description: "Collect reopen metrics",
        timeout: 5_000
      },
      %{
        id: "notify",
        agent: "notification-agent",
        description: "Notify of issue reopen",
        timeout: 5_000
      }
    ]
  }

  @doc """
  Executes an AIAD pipeline with the given context.

  Runs through all stages sequentially, delegating each to the
  `Prismatic.Agents.Coordinator`. Collects results from each stage
  and returns a summary.

  ## Parameters

  - `pipeline_id` - The pipeline identifier (e.g., "issue-created.pipe")
  - `context` - A map containing pipeline execution context

  ## Returns

  - `{:ok, result}` - Pipeline executed successfully with stage results
  - `{:error, reason}` - Pipeline execution failed
  """
  @spec execute(pipeline_id(), context()) :: result()
  def execute(pipeline_id, context) when is_binary(pipeline_id) and is_map(context) do
    case Map.fetch(@pipelines, pipeline_id) do
      {:ok, stages} ->
        execute_stages(pipeline_id, stages, context)

      :error ->
        {:error, {:pipeline_not_found, pipeline_id}}
    end
  end

  def execute(pipeline_id, _context) when is_binary(pipeline_id) do
    {:error, {:invalid_context, "Context must be a map"}}
  end

  def execute(_pipeline_id, _context) do
    {:error, {:invalid_pipeline_id, "Pipeline ID must be a string"}}
  end

  @doc """
  Checks if a pipeline exists.

  ## Examples

      iex> Executor.pipeline_exists?("issue-created.pipe")
      true

      iex> Executor.pipeline_exists?("nonexistent.pipe")
      false
  """
  @spec pipeline_exists?(pipeline_id()) :: boolean()
  def pipeline_exists?(pipeline_id) when is_binary(pipeline_id) do
    Map.has_key?(@pipelines, pipeline_id)
  end

  def pipeline_exists?(_), do: false

  @doc """
  Lists all known pipeline IDs.

  ## Returns

  A list of pipeline identifier strings.
  """
  @spec list_pipelines() :: [pipeline_id()]
  def list_pipelines do
    Map.keys(@pipelines)
  end

  @doc """
  Returns the stage definitions for a given pipeline.

  ## Parameters

  - `pipeline_id` - The pipeline identifier

  ## Returns

  - `{:ok, stages}` - List of stage definitions
  - `{:error, reason}` - Pipeline not found
  """
  @spec get_stages(pipeline_id()) :: {:ok, [stage()]} | {:error, term()}
  def get_stages(pipeline_id) when is_binary(pipeline_id) do
    case Map.fetch(@pipelines, pipeline_id) do
      {:ok, stages} -> {:ok, stages}
      :error -> {:error, {:pipeline_not_found, pipeline_id}}
    end
  end

  def get_stages(_), do: {:error, {:invalid_pipeline_id, "Pipeline ID must be a string"}}

  # --- Private ---

  @spec execute_stages(pipeline_id(), [stage()], context()) :: result()
  defp execute_stages(pipeline_id, stages, context) do
    start_time = System.monotonic_time(:millisecond)

    Logger.debug(
      "[AIAD.Pipeline.Executor] Executing pipeline: #{pipeline_id} (#{length(stages)} stages)"
    )

    stage_results =
      Enum.map(stages, fn stage_def ->
        execute_stage(stage_def, context)
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    emit_telemetry(pipeline_id, stage_results, duration_ms)

    {:ok,
     %{
       status: :completed,
       pipeline_id: pipeline_id,
       stages_executed: length(stage_results),
       stage_results: stage_results,
       duration_ms: duration_ms,
       executed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
     }}
  end

  @spec execute_stage(stage(), context()) :: map()
  defp execute_stage(%{id: stage_id, agent: agent_id, timeout: timeout} = _stage_def, context) do
    stage_start = System.monotonic_time(:millisecond)

    agent_context = %{
      stage: %{id: stage_id},
      context: context
    }

    {status, result_data} =
      case Coordinator.execute(agent_id, agent_context, timeout: timeout) do
        {:ok, agent_result} ->
          {:completed, agent_result}

        {:error, reason} ->
          Logger.warning("[AIAD.Pipeline.Executor] Stage #{stage_id} failed: #{inspect(reason)}")
          {:failed, %{error: reason}}
      end

    stage_duration = System.monotonic_time(:millisecond) - stage_start

    %{
      stage_id: stage_id,
      agent_id: agent_id,
      status: status,
      result: result_data,
      duration_ms: stage_duration
    }
  end

  @spec emit_telemetry(pipeline_id(), [map()], non_neg_integer()) :: :ok
  defp emit_telemetry(pipeline_id, stage_results, duration_ms) do
    failed_count = Enum.count(stage_results, &(&1.status == :failed))
    status = if failed_count == 0, do: :success, else: :partial_failure

    :telemetry.execute(
      [:prismatic, :aiad, :pipeline, :execute],
      %{
        duration_ms: duration_ms,
        stages_count: length(stage_results),
        failed_count: failed_count
      },
      %{pipeline_id: pipeline_id, status: status}
    )

    :ok
  end
end
