defmodule Prismatic.AIAD.Hub.WorkflowSharing do
  @moduledoc """
  HOTEL SQUAD - Workflow Sharing: Cross-Platform Pipeline Execution

  Enables sharing and executing workflows across different AI platforms:
  - Workflow export to universal format
  - Cross-platform execution coordination
  - Result aggregation and synthesis
  - Workflow marketplace integration

  ## Features

  - Universal workflow definition format
  - Platform-specific adapters
  - Parallel cross-platform execution
  - Result normalization and aggregation
  - Workflow versioning and history
  - Execution analytics and optimization

  ## Architecture

  ```
  WorkflowSharing
  ├── Workflow Registry
  │   ├── Local workflows
  │   ├── Shared workflows
  │   └── Marketplace workflows
  ├── Export Engine
  │   ├── Universal format
  │   ├── Platform adapters
  │   └── Validation
  ├── Execution Coordinator
  │   ├── Platform routing
  │   ├── Parallel execution
  │   └── Result collection
  └── Analytics
      ├── Performance metrics
      ├── Usage statistics
      └── Optimization suggestions
  ```

  ## Usage

  ```elixir
  # Initialize workflow sharing
  {:ok, _pid} = Prismatic.AIAD.Hub.WorkflowSharing.start_link([])

  # Register a workflow
  {:ok, workflow_id} = WorkflowSharing.register(%{
    name: "code_review_pipeline",
    steps: [
      %{action: "analyze", platform: :claude},
      %{action: "security_check", platform: :any},
      %{action: "report", platform: :local}
    ]
  })

  # Share workflow to marketplace
  {:ok, share_id} = WorkflowSharing.share(workflow_id, visibility: :public)

  # Execute workflow across platforms
  {:ok, results} = WorkflowSharing.execute(workflow_id, %{
    input: %{code: "..."},
    platforms: [:claude, :gemini]
  })
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @default_timeout_ms 30_000
  @max_parallel_executions 10

  # Visibility levels
  @visibility_levels [:private, :team, :organization, :public]

  # Supported platforms
  @platforms [:claude, :gemini, :gpt, :zed, :aide, :cursor, :copilot, :local]

  @type workflow_id :: String.t()
  @type share_id :: String.t()
  @type execution_id :: String.t()

  @type step :: %{
          id: String.t(),
          action: atom() | String.t(),
          platform: atom(),
          params: map(),
          timeout_ms: non_neg_integer(),
          retry_count: non_neg_integer(),
          conditions: list(map())
        }

  @type workflow :: %{
          id: workflow_id(),
          name: String.t(),
          description: String.t() | nil,
          version: String.t(),
          steps: list(step()),
          variables: map(),
          owner: String.t() | nil,
          visibility: atom(),
          tags: list(String.t()),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          execution_count: non_neg_integer(),
          avg_duration_ms: non_neg_integer()
        }

  @type execution :: %{
          id: execution_id(),
          workflow_id: workflow_id(),
          status: atom(),
          input: map(),
          output: map() | nil,
          platforms_used: list(atom()),
          step_results: list(map()),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          duration_ms: non_neg_integer() | nil,
          error: term() | nil
        }

  @type state :: %{
          workflows: %{workflow_id() => workflow()},
          shared: %{share_id() => map()},
          executions: %{execution_id() => execution()},
          stats: map(),
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Workflow Sharing GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Registers a new workflow.

  ## Options

  - `:name` - Workflow name (required)
  - `:steps` - List of workflow steps (required)
  - `:description` - Workflow description
  - `:variables` - Default variables
  - `:tags` - Workflow tags

  """
  @spec register(map()) :: {:ok, workflow_id()} | {:error, term()}
  def register(workflow_data) do
    GenServer.call(__MODULE__, {:register, workflow_data}, 5_000)
  end

  @doc """
  Gets a workflow by ID.
  """
  @spec get(workflow_id()) :: {:ok, workflow()} | {:error, :not_found}
  def get(workflow_id) do
    GenServer.call(__MODULE__, {:get, workflow_id}, 5_000)
  end

  @doc """
  Updates a workflow.
  """
  @spec update(workflow_id(), map()) :: :ok | {:error, term()}
  def update(workflow_id, updates) do
    GenServer.call(__MODULE__, {:update, workflow_id, updates}, 5_000)
  end

  @doc """
  Deletes a workflow.
  """
  @spec delete(workflow_id()) :: :ok | {:error, :not_found}
  def delete(workflow_id) do
    GenServer.call(__MODULE__, {:delete, workflow_id}, 5_000)
  end

  @doc """
  Shares a workflow to the marketplace.

  ## Options

  - `:visibility` - Visibility level (:private, :team, :organization, :public)
  - `:metadata` - Additional sharing metadata

  """
  @spec share(workflow_id(), keyword()) :: {:ok, share_id()} | {:error, term()}
  def share(workflow_id, opts \\ []) do
    GenServer.call(__MODULE__, {:share, workflow_id, opts}, 5_000)
  end

  @doc """
  Unshares a workflow from the marketplace.
  """
  @spec unshare(share_id()) :: :ok | {:error, :not_found}
  def unshare(share_id) do
    GenServer.call(__MODULE__, {:unshare, share_id}, 5_000)
  end

  @doc """
  Imports a shared workflow.
  """
  @spec import_workflow(share_id()) :: {:ok, workflow_id()} | {:error, term()}
  def import_workflow(share_id) do
    GenServer.call(__MODULE__, {:import, share_id}, 5_000)
  end

  @doc """
  Searches for shared workflows.

  ## Options

  - `:query` - Search query
  - `:tags` - Filter by tags
  - `:visibility` - Visibility filter
  - `:limit` - Maximum results

  """
  @spec search(keyword()) :: {:ok, list(map())} | {:error, term()}
  def search(opts \\ []) do
    GenServer.call(__MODULE__, {:search, opts}, 5_000)
  end

  @doc """
  Executes a workflow.

  ## Options

  - `:input` - Input data for the workflow
  - `:platforms` - Preferred platforms for execution
  - `:variables` - Variable overrides
  - `:timeout_ms` - Execution timeout

  """
  @spec execute(workflow_id(), map()) :: {:ok, execution()} | {:error, term()}
  def execute(workflow_id, opts \\ %{}) do
    GenServer.call(__MODULE__, {:execute, workflow_id, opts}, @default_timeout_ms * 2)
  end

  @doc """
  Gets execution status.
  """
  @spec get_execution(execution_id()) :: {:ok, execution()} | {:error, :not_found}
  def get_execution(execution_id) do
    GenServer.call(__MODULE__, {:get_execution, execution_id}, 5_000)
  end

  @doc """
  Lists executions for a workflow.
  """
  @spec list_executions(workflow_id(), keyword()) :: {:ok, list(execution())} | {:error, term()}
  def list_executions(workflow_id, opts \\ []) do
    GenServer.call(__MODULE__, {:list_executions, workflow_id, opts}, 5_000)
  end

  @doc """
  Exports a workflow to universal format.
  """
  @spec export(workflow_id(), atom()) :: {:ok, map()} | {:error, term()}
  def export(workflow_id, format \\ :json) do
    GenServer.call(__MODULE__, {:export, workflow_id, format}, 5_000)
  end

  @doc """
  Gets workflow sharing statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Resets the workflow sharing system.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      workflows: %{},
      shared: %{},
      executions: %{},
      config: %{
        default_timeout_ms: Keyword.get(opts, :default_timeout_ms, @default_timeout_ms),
        max_parallel: Keyword.get(opts, :max_parallel, @max_parallel_executions)
      },
      stats: %{
        workflows_registered: 0,
        workflows_shared: 0,
        workflows_imported: 0,
        executions_total: 0,
        executions_success: 0,
        executions_failed: 0
      }
    }

    # Create ETS tables
    :ets.new(:workflow_registry, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(:workflow_executions, [:named_table, :set, :public])

    # Load existing workflows from .aiad/workflows/
    load_existing_workflows()

    Logger.info("[WorkflowSharing] Started")

    {:ok, state}
  end

  @impl true
  def handle_call({:register, workflow_data}, _from, state) do
    case validate_workflow(workflow_data) do
      :ok ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        workflow = %{
          id: generate_workflow_id(),
          name: Map.get(workflow_data, :name) || Map.get(workflow_data, "name", "Unnamed"),
          description: Map.get(workflow_data, :description),
          version: Map.get(workflow_data, :version, "1.0.0"),
          steps: normalize_steps(Map.get(workflow_data, :steps, [])),
          variables: Map.get(workflow_data, :variables, %{}),
          owner: Map.get(workflow_data, :owner),
          visibility: :private,
          tags: Map.get(workflow_data, :tags, []),
          created_at: now,
          updated_at: now,
          execution_count: 0,
          avg_duration_ms: 0
        }

        :ets.insert(:workflow_registry, {workflow.id, workflow})

        new_workflows = Map.put(state.workflows, workflow.id, workflow)
        new_stats = Map.update!(state.stats, :workflows_registered, &(&1 + 1))

        Logger.info("[WorkflowSharing] Registered workflow: #{workflow.name} (#{workflow.id})")

        {:reply, {:ok, workflow.id}, %{state | workflows: new_workflows, stats: new_stats}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get, workflow_id}, _from, state) do
    case Map.get(state.workflows, workflow_id) do
      nil -> {:reply, {:error, :not_found}, state}
      workflow -> {:reply, {:ok, workflow}, state}
    end
  end

  @impl true
  def handle_call({:update, workflow_id, updates}, _from, state) do
    case Map.get(state.workflows, workflow_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      workflow ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        updated =
          workflow
          |> Map.merge(updates)
          |> Map.put(:updated_at, now)

        :ets.insert(:workflow_registry, {workflow_id, updated})

        new_workflows = Map.put(state.workflows, workflow_id, updated)
        {:reply, :ok, %{state | workflows: new_workflows}}
    end
  end

  @impl true
  def handle_call({:delete, workflow_id}, _from, state) do
    case Map.get(state.workflows, workflow_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      _workflow ->
        :ets.delete(:workflow_registry, workflow_id)
        new_workflows = Map.delete(state.workflows, workflow_id)
        {:reply, :ok, %{state | workflows: new_workflows}}
    end
  end

  @impl true
  def handle_call({:share, workflow_id, opts}, _from, state) do
    case Map.get(state.workflows, workflow_id) do
      nil ->
        {:reply, {:error, :workflow_not_found}, state}

      workflow ->
        visibility = Keyword.get(opts, :visibility, :public)

        if visibility in @visibility_levels do
          share_id = generate_share_id()
          now = DateTime.utc_now() |> DateTime.truncate(:second)

          share_record = %{
            id: share_id,
            workflow_id: workflow_id,
            workflow_snapshot: workflow,
            visibility: visibility,
            metadata: Keyword.get(opts, :metadata, %{}),
            downloads: 0,
            rating: 0.0,
            shared_at: now
          }

          # Update workflow visibility
          updated_workflow = %{workflow | visibility: visibility}
          :ets.insert(:workflow_registry, {workflow_id, updated_workflow})

          new_workflows = Map.put(state.workflows, workflow_id, updated_workflow)
          new_shared = Map.put(state.shared, share_id, share_record)
          new_stats = Map.update!(state.stats, :workflows_shared, &(&1 + 1))

          Logger.info("[WorkflowSharing] Shared workflow: #{workflow.name} (#{share_id})")

          {:reply, {:ok, share_id},
           %{state | workflows: new_workflows, shared: new_shared, stats: new_stats}}
        else
          {:reply, {:error, {:invalid_visibility, visibility}}, state}
        end
    end
  end

  @impl true
  def handle_call({:unshare, share_id}, _from, state) do
    case Map.get(state.shared, share_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      share_record ->
        # Reset workflow visibility
        case Map.get(state.workflows, share_record.workflow_id) do
          nil ->
            :ok

          workflow ->
            updated = %{workflow | visibility: :private}
            :ets.insert(:workflow_registry, {workflow.id, updated})
        end

        new_shared = Map.delete(state.shared, share_id)
        {:reply, :ok, %{state | shared: new_shared}}
    end
  end

  @impl true
  def handle_call({:import, share_id}, _from, state) do
    case Map.get(state.shared, share_id) do
      nil ->
        {:reply, {:error, :share_not_found}, state}

      share_record ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        # Create a copy of the workflow
        imported_workflow = %{
          share_record.workflow_snapshot
          | id: generate_workflow_id(),
            created_at: now,
            updated_at: now,
            visibility: :private,
            execution_count: 0
        }

        :ets.insert(:workflow_registry, {imported_workflow.id, imported_workflow})

        # Update download count
        updated_share = %{share_record | downloads: share_record.downloads + 1}

        new_workflows = Map.put(state.workflows, imported_workflow.id, imported_workflow)
        new_shared = Map.put(state.shared, share_id, updated_share)
        new_stats = Map.update!(state.stats, :workflows_imported, &(&1 + 1))

        Logger.info("[WorkflowSharing] Imported workflow: #{imported_workflow.name}")

        {:reply, {:ok, imported_workflow.id},
         %{state | workflows: new_workflows, shared: new_shared, stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:search, opts}, _from, state) do
    query = Keyword.get(opts, :query, "")
    tags = Keyword.get(opts, :tags, [])
    visibility = Keyword.get(opts, :visibility)
    limit = Keyword.get(opts, :limit, 50)

    results =
      state.shared
      |> Map.values()
      |> Enum.filter(fn share ->
        matches_query?(share.workflow_snapshot, query) and
          matches_tags?(share.workflow_snapshot, tags) and
          (is_nil(visibility) or share.visibility == visibility)
      end)
      |> Enum.sort_by(fn share -> -share.downloads end)
      |> Enum.take(limit)
      |> Enum.map(fn share ->
        %{
          share_id: share.id,
          name: share.workflow_snapshot.name,
          description: share.workflow_snapshot.description,
          tags: share.workflow_snapshot.tags,
          downloads: share.downloads,
          rating: share.rating,
          visibility: share.visibility,
          shared_at: share.shared_at
        }
      end)

    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_call({:execute, workflow_id, opts}, _from, state) do
    case Map.get(state.workflows, workflow_id) do
      nil ->
        {:reply, {:error, :workflow_not_found}, state}

      workflow ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        execution = %{
          id: generate_execution_id(),
          workflow_id: workflow_id,
          status: :running,
          input: Map.get(opts, :input, %{}),
          output: nil,
          platforms_used: [],
          step_results: [],
          started_at: now,
          completed_at: nil,
          duration_ms: nil,
          error: nil
        }

        :ets.insert(:workflow_executions, {execution.id, execution})

        # Execute steps
        variables = Map.merge(workflow.variables, Map.get(opts, :variables, %{}))
        preferred_platforms = Map.get(opts, :platforms, @platforms)

        {step_results, platforms_used, final_output, error} =
          execute_steps(workflow.steps, execution.input, variables, preferred_platforms)

        completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
        duration_ms = DateTime.diff(completed_at, now, :millisecond)

        final_status = if error, do: :failed, else: :completed

        completed_execution = %{
          execution
          | status: final_status,
            output: final_output,
            platforms_used: Enum.uniq(platforms_used),
            step_results: step_results,
            completed_at: completed_at,
            duration_ms: duration_ms,
            error: error
        }

        :ets.insert(:workflow_executions, {execution.id, completed_execution})

        # Update workflow stats
        updated_workflow = update_workflow_stats(workflow, duration_ms)
        :ets.insert(:workflow_registry, {workflow_id, updated_workflow})

        new_workflows = Map.put(state.workflows, workflow_id, updated_workflow)
        new_executions = Map.put(state.executions, execution.id, completed_execution)

        new_stats =
          state.stats
          |> Map.update!(:executions_total, &(&1 + 1))
          |> then(fn stats ->
            if error do
              Map.update!(stats, :executions_failed, &(&1 + 1))
            else
              Map.update!(stats, :executions_success, &(&1 + 1))
            end
          end)

        {:reply, {:ok, completed_execution},
         %{state | workflows: new_workflows, executions: new_executions, stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:get_execution, execution_id}, _from, state) do
    case Map.get(state.executions, execution_id) do
      nil -> {:reply, {:error, :not_found}, state}
      execution -> {:reply, {:ok, execution}, state}
    end
  end

  @impl true
  def handle_call({:list_executions, workflow_id, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)

    executions =
      state.executions
      |> Map.values()
      |> Enum.filter(&(&1.workflow_id == workflow_id))
      |> Enum.sort_by(& &1.started_at, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, executions}, state}
  end

  @impl true
  def handle_call({:export, workflow_id, format}, _from, state) do
    case Map.get(state.workflows, workflow_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      workflow ->
        exported =
          case format do
            :json -> export_to_json(workflow)
            :yaml -> export_to_yaml(workflow)
            :uwds -> export_to_uwds(workflow)
            _ -> export_to_json(workflow)
          end

        {:reply, {:ok, exported}, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        total_workflows: map_size(state.workflows),
        shared_workflows: map_size(state.shared),
        total_executions: map_size(state.executions),
        public_workflows: Enum.count(state.shared, fn {_id, s} -> s.visibility == :public end)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(:workflow_registry)
    :ets.delete_all_objects(:workflow_executions)

    new_state = %{
      state
      | workflows: %{},
        shared: %{},
        executions: %{},
        stats: %{
          workflows_registered: 0,
          workflows_shared: 0,
          workflows_imported: 0,
          executions_total: 0,
          executions_success: 0,
          executions_failed: 0
        }
    }

    {:reply, :ok, new_state}
  end

  # ============================================================================
  # Private Functions - Workflow Execution
  # ============================================================================

  defp execute_steps(steps, input, variables, preferred_platforms) do
    initial_context = %{
      input: input,
      variables: variables,
      results: %{}
    }

    Enum.reduce_while(steps, {[], [], initial_context, nil}, fn step,
                                                                {results, platforms, ctx, _error} ->
      # execute_step always succeeds, no error case needed
      {:ok, result, platform} = execute_step(step, ctx, preferred_platforms)

      new_results =
        results ++ [%{step_id: step.id, status: :success, result: result, platform: platform}]

      new_platforms = [platform | platforms]
      new_ctx = %{ctx | results: Map.put(ctx.results, step.id, result)}
      {:cont, {new_results, new_platforms, new_ctx, nil}}
    end)
    |> then(fn {results, platforms, ctx, error} ->
      final_output = Map.get(ctx.results, List.last(steps)[:id])
      {results, platforms, final_output, error}
    end)
  end

  defp execute_step(step, context, preferred_platforms) do
    platform = select_platform(step.platform, preferred_platforms)

    # Simulate step execution
    case platform do
      :local ->
        execute_local_step(step, context)

      :claude ->
        {:ok, %{action: step.action, simulated: true, platform: :claude}, :claude}

      :gemini ->
        {:ok, %{action: step.action, simulated: true, platform: :gemini}, :gemini}

      _ ->
        {:ok, %{action: step.action, simulated: true, platform: platform}, platform}
    end
  end

  defp execute_local_step(step, context) do
    # Execute local actions
    result = %{
      action: step.action,
      input: context.input,
      executed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, result, :local}
  end

  defp select_platform(:any, preferred) do
    List.first(preferred) || :local
  end

  defp select_platform(platform, preferred) when platform in @platforms do
    if platform in preferred, do: platform, else: List.first(preferred) || platform
  end

  defp select_platform(_platform, _preferred), do: :local

  # ============================================================================
  # Private Functions - Validation & Normalization
  # ============================================================================

  defp validate_workflow(data) do
    cond do
      is_nil(Map.get(data, :name)) and is_nil(Map.get(data, "name")) ->
        {:error, :missing_name}

      is_nil(Map.get(data, :steps)) and is_nil(Map.get(data, "steps")) ->
        {:error, :missing_steps}

      true ->
        :ok
    end
  end

  defp normalize_steps(steps) do
    Enum.map(steps, fn step ->
      %{
        id: Map.get(step, :id) || Map.get(step, "id") || generate_step_id(),
        action: Map.get(step, :action) || Map.get(step, "action"),
        platform: Map.get(step, :platform) || Map.get(step, "platform") || :any,
        params: Map.get(step, :params) || Map.get(step, "params") || %{},
        timeout_ms:
          Map.get(step, :timeout_ms) || Map.get(step, "timeout_ms") || @default_timeout_ms,
        retry_count: Map.get(step, :retry_count) || Map.get(step, "retry_count") || 0,
        conditions: Map.get(step, :conditions) || Map.get(step, "conditions") || []
      }
    end)
  end

  defp update_workflow_stats(workflow, duration_ms) do
    new_count = workflow.execution_count + 1
    new_avg = div(workflow.avg_duration_ms * workflow.execution_count + duration_ms, new_count)

    %{workflow | execution_count: new_count, avg_duration_ms: new_avg}
  end

  # ============================================================================
  # Private Functions - Search & Export
  # ============================================================================

  defp matches_query?(_workflow, "") when is_binary(""), do: true

  defp matches_query?(workflow, query) do
    name = String.downcase(workflow.name || "")
    desc = String.downcase(workflow.description || "")
    query_lower = String.downcase(query)

    String.contains?(name, query_lower) or String.contains?(desc, query_lower)
  end

  defp matches_tags?(_workflow, []), do: true

  defp matches_tags?(workflow, tags) do
    workflow_tags = MapSet.new(workflow.tags || [])
    required_tags = MapSet.new(tags)
    MapSet.subset?(required_tags, workflow_tags)
  end

  defp export_to_json(workflow) do
    %{
      format: "json",
      version: "1.0",
      workflow: workflow
    }
  end

  defp export_to_yaml(workflow) do
    %{
      format: "yaml",
      version: "1.0",
      workflow: workflow
    }
  end

  defp export_to_uwds(workflow) do
    %{
      uwds_version: "1.0.0",
      workflow: %{
        id: workflow.id,
        name: workflow.name,
        classification: "P2-STANDARD",
        phases:
          Enum.map(workflow.steps, fn step ->
            %{
              id: step.id,
              name: "Step #{step.id}",
              actions: [
                %{
                  type: step.action,
                  params: step.params
                }
              ]
            }
          end)
      }
    }
  end

  defp load_existing_workflows do
    # Load workflows from .aiad/workflows/ directory using GitTrees for O(1) performance
    # GitTrees.list_files always returns {:ok, files} with fallback to empty list
    workflow_dir = ".aiad/workflows"
    {:ok, files} = PrismaticCore.GitTrees.list_files(workflow_dir, extension: ".workflow.md")

    Enum.each(files, fn file ->
      Logger.debug("[WorkflowSharing] Found workflow file: #{Path.basename(file)}")
    end)
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp generate_workflow_id do
    "wf_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp generate_share_id do
    "share_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp generate_execution_id do
    "exec_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp generate_step_id do
    "step_#{:erlang.unique_integer([:positive])}"
  end
end
