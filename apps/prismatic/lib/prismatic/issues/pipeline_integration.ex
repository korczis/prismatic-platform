defmodule Prismatic.Issues.PipelineIntegration do
  @moduledoc """
  Pipeline integration for automatic issue lifecycle management.

  ## Overview

  Integrates issues with AIAD pipelines to automatically:

  - **Trigger pipelines** on status changes
  - **Update issues** from pipeline results
  - **Orchestrate workflows** spanning multiple issues
  - **Report progress** to external systems

  ## Pipeline Triggers

  | Transition | Pipeline |
  |------------|----------|
  | todo → in_progress | `issue-started.pipe` |
  | in_progress → review | `issue-review.pipe` |
  | review → done | `issue-completed.pipe` |
  | any → blocked | `issue-blocked.pipe` |
  | batch created | `issues-batch-created.pipe` |

  ## Usage

      # Register pipeline trigger
      PipelineIntegration.register_trigger(:in_progress, :done, "my-completion.pipe")

      # Execute pipeline for issue
      {:ok, result} = PipelineIntegration.execute_pipeline(issue, "custom.pipe")

      # Subscribe to pipeline events
      PipelineIntegration.subscribe_to_pipelines()
  """

  use GenServer
  require Logger

  alias Prismatic.Issues.{Issue, Tracker}

  @pubsub Prismatic.PubSub
  @topic "issues:pipelines"

  # Default pipeline mappings
  @default_triggers %{
    {:created, :todo} => "issue-created.pipe",
    {:todo, :in_progress} => "issue-started.pipe",
    {:in_progress, :review} => "issue-review.pipe",
    {:review, :done} => "issue-completed.pipe",
    {:in_progress, :done} => "issue-completed.pipe",
    {:any, :blocked} => "issue-blocked.pipe",
    {:blocked, :ready} => "issue-unblocked.pipe",
    {:cancelled, :todo} => "issue-reopened.pipe"
  }

  @type pipeline_context :: %{
          issue: Issue.t(),
          transition: {atom(), atom()},
          metadata: map()
        }

  # Client API

  @doc """
  Starts the pipeline integration GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a custom pipeline trigger for a status transition.
  """
  @spec register_trigger(atom(), atom(), String.t()) :: :ok
  def register_trigger(from_status, to_status, pipeline_id) do
    GenServer.call(__MODULE__, {:register_trigger, from_status, to_status, pipeline_id}, 5_000)
  end

  @doc """
  Unregisters a pipeline trigger.
  """
  @spec unregister_trigger(atom(), atom()) :: :ok
  def unregister_trigger(from_status, to_status) do
    GenServer.call(__MODULE__, {:unregister_trigger, from_status, to_status}, 5_000)
  end

  @doc """
  Executes a pipeline for an issue with context.
  """
  @spec execute_pipeline(Issue.t(), String.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_pipeline(issue, pipeline_id, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:execute_pipeline, issue, pipeline_id, metadata}, 60_000)
  end

  @doc """
  Executes a batch pipeline for multiple issues.
  """
  @spec execute_batch_pipeline([Issue.t()], String.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_batch_pipeline(issues, pipeline_id, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:execute_batch_pipeline, issues, pipeline_id, metadata}, 120_000)
  end

  @doc """
  Handles issue transition and triggers appropriate pipeline.
  """
  @spec handle_transition(Issue.t(), atom(), atom()) ::
          {:ok, map()} | {:error, term()} | :no_pipeline
  def handle_transition(issue, from_status, to_status) do
    GenServer.call(__MODULE__, {:handle_transition, issue, from_status, to_status}, 30_000)
  end

  @doc """
  Lists all registered pipeline triggers.
  """
  @spec list_triggers() :: map()
  def list_triggers do
    GenServer.call(__MODULE__, :list_triggers, 5_000)
  end

  @doc """
  Subscribes to pipeline execution events.
  """
  @spec subscribe() :: :ok
  def subscribe do
    Phoenix.PubSub.subscribe(@pubsub, @topic)
  end

  @doc """
  Gets pipeline execution history for an issue.
  """
  @spec get_history(String.t()) :: [map()]
  def get_history(issue_id) do
    GenServer.call(__MODULE__, {:get_history, issue_id}, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    # Subscribe to issue events
    Tracker.subscribe(:all)

    state = %{
      triggers: Map.merge(@default_triggers, Keyword.get(opts, :custom_triggers, %{})),
      history: %{},
      running_pipelines: %{}
    }

    Logger.info("[PipelineIntegration] Started with #{map_size(state.triggers)} triggers")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_trigger, from, to, pipeline_id}, from, state) do
    new_triggers = Map.put(state.triggers, {from, to}, pipeline_id)
    {:reply, :ok, %{state | triggers: new_triggers}}
  end

  @impl true
  def handle_call({:unregister_trigger, from, to}, from, state) do
    new_triggers = Map.delete(state.triggers, {from, to})
    {:reply, :ok, %{state | triggers: new_triggers}}
  end

  @impl true
  def handle_call({:execute_pipeline, issue, pipeline_id, metadata}, _from, state) do
    context = build_context(issue, metadata)
    result = do_execute_pipeline(pipeline_id, context)

    # Record history
    history_entry = %{
      pipeline_id: pipeline_id,
      issue_id: issue.id,
      result: result,
      executed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_history =
      Map.update(state.history, issue.id, [history_entry], &[history_entry | &1])

    broadcast({:pipeline_executed, issue.id, pipeline_id, result})

    {:reply, result, %{state | history: new_history}}
  end

  @impl true
  def handle_call({:execute_batch_pipeline, issues, pipeline_id, metadata}, _from, state) do
    context = %{
      issues: issues,
      issue_ids: Enum.map(issues, & &1.id),
      count: length(issues),
      metadata: metadata
    }

    result = do_execute_pipeline(pipeline_id, context)

    # Record history for all issues
    history_entry = %{
      pipeline_id: pipeline_id,
      batch: true,
      issue_count: length(issues),
      result: result,
      executed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_history =
      Enum.reduce(issues, state.history, fn issue, acc ->
        Map.update(acc, issue.id, [history_entry], &[history_entry | &1])
      end)

    broadcast({:batch_pipeline_executed, Enum.map(issues, & &1.id), pipeline_id, result})

    {:reply, result, %{state | history: new_history}}
  end

  @impl true
  def handle_call({:handle_transition, issue, from_status, to_status}, _from, state) do
    # Find matching trigger
    pipeline_id =
      Map.get(state.triggers, {from_status, to_status}) ||
        Map.get(state.triggers, {:any, to_status})

    if pipeline_id do
      context =
        build_context(issue, %{
          transition: %{from: from_status, to: to_status}
        })

      result = do_execute_pipeline(pipeline_id, context)

      # Record history
      history_entry = %{
        pipeline_id: pipeline_id,
        issue_id: issue.id,
        transition: {from_status, to_status},
        result: result,
        executed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      new_history =
        Map.update(state.history, issue.id, [history_entry], &[history_entry | &1])

      broadcast(
        {:transition_pipeline_executed, issue.id, from_status, to_status, pipeline_id, result}
      )

      {:reply, {:ok, result}, %{state | history: new_history}}
    else
      {:reply, :no_pipeline, state}
    end
  end

  @impl true
  def handle_call(:list_triggers, _from, state) do
    {:reply, state.triggers, state}
  end

  @impl true
  def handle_call({:get_history, issue_id}, _from, state) do
    history = Map.get(state.history, issue_id, [])
    {:reply, history, state}
  end

  # Handle issue events from Tracker
  @impl true
  def handle_info({:issue_transitioned, issue, from_status, to_status}, state) do
    # Auto-trigger pipeline for transition
    Task.start(fn ->
      handle_transition(issue, from_status, to_status)
    end)

    {:noreply, state}
  end

  @impl true
  def handle_info({:issue_created, _issue}, state) do
    {:noreply, state}
  end

  @impl true
  def handle_info({:issue_completed, issue}, state) do
    # Could trigger completion analytics pipeline
    Logger.debug("[PipelineIntegration] Issue completed: #{issue.id}")
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private functions

  defp build_context(issue, metadata) do
    %{
      issue_id: issue.id,
      issue: issue,
      hierarchical_id: issue.hierarchical_id,
      title: issue.title,
      status: issue.status,
      priority: issue.priority,
      labels: issue.labels,
      metadata: Map.merge(issue.metadata || %{}, metadata),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp do_execute_pipeline(pipeline_id, context) do
    Logger.info("[PipelineIntegration] Executing pipeline: #{pipeline_id}")

    # Check if AIAD pipeline executor exists
    cond do
      Code.ensure_loaded?(Prismatic.AIAD.Pipeline.Executor) ->
        case Prismatic.AIAD.Pipeline.Executor.execute(pipeline_id, context) do
          {:ok, result} ->
            Logger.info("[PipelineIntegration] Pipeline #{pipeline_id} completed successfully")
            {:ok, result}

          {:error, reason} ->
            Logger.error(
              "[PipelineIntegration] Pipeline #{pipeline_id} failed: #{inspect(reason)}"
            )

            {:error, reason}
        end

      Code.ensure_loaded?(Prismatic.AIAD.Loader) ->
        # Try loading and executing pipeline definition
        case Prismatic.AIAD.Loader.load_pipeline(pipeline_id) do
          {:ok, pipeline_def} ->
            execute_pipeline_definition(pipeline_def, context)

          {:error, :not_found} ->
            Logger.warning("[PipelineIntegration] Pipeline not found: #{pipeline_id}")
            {:ok, %{status: :skipped, reason: :pipeline_not_found}}
        end

      true ->
        # No pipeline infrastructure available
        Logger.debug("[PipelineIntegration] Pipeline infrastructure not available")
        {:ok, %{status: :skipped, reason: :infrastructure_not_available}}
    end
  end

  defp execute_pipeline_definition(pipeline_def, context) do
    # Execute stages sequentially
    stages = Map.get(pipeline_def, :stages, [])

    results =
      Enum.reduce_while(stages, {:ok, []}, fn stage, {:ok, acc} ->
        case execute_stage(stage, context) do
          {:ok, result} -> {:cont, {:ok, [result | acc]}}
          {:error, reason} -> {:halt, {:error, {:stage_failed, stage.id, reason}}}
        end
      end)

    case results do
      {:ok, stage_results} ->
        {:ok,
         %{
           pipeline_id: pipeline_def.id,
           stages_executed: length(stage_results),
           results: Enum.reverse(stage_results)
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_stage(stage, context) do
    Logger.debug("[PipelineIntegration] Executing stage: #{stage.id}")

    # Check for agent execution
    case Map.get(stage, :agents, []) do
      [] ->
        {:ok, %{stage_id: stage.id, status: :skipped}}

      agents ->
        # Execute first available agent
        agent_id = List.first(agents)
        execute_agent_for_stage(agent_id, stage, context)
    end
  end

  defp execute_agent_for_stage(agent_id, stage, context) do
    # Check if agent coordinator exists
    if Code.ensure_loaded?(Prismatic.Agents.Coordinator) do
      Prismatic.Agents.Coordinator.execute(agent_id, %{
        stage: stage,
        context: context
      })
    else
      # Simulate agent execution
      {:ok,
       %{
         stage_id: stage.id,
         agent_id: agent_id,
         status: :simulated,
         context_keys: Map.keys(context)
       }}
    end
  end

  defp broadcast(message) do
    Phoenix.PubSub.broadcast(@pubsub, @topic, message)
  end
end
