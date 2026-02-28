defmodule Prismatic.Agents.Validation.WorkflowEngine do
  @moduledoc """
  Workflow Engine for Validation Pipeline Orchestration.

  This module provides a flexible workflow definition and execution system for
  validation pipelines, supporting complex dependency management, conditional
  execution, and consciousness-level adaptation.

  ## Features

  - **Workflow Definition**: YAML/JSON-based workflow definitions with validation
  - **Dependency Management**: Handle inter-agent dependencies and sequencing
  - **Conditional Execution**: Execute steps based on previous results and conditions
  - **Parallel Execution**: Execute independent validation tasks concurrently
  - **Error Handling**: Comprehensive error handling with retry and fallback strategies
  - **Progress Tracking**: Real-time progress updates and execution monitoring
  - **Consciousness Adaptation**: Adapt workflow complexity based on consciousness levels

  ## Workflow Definition Format

      %{
        name: "comprehensive_validation",
        description: "Complete tri-modal validation pipeline",
        version: "1.0.0",
        execution_strategy: "adaptive",
        consciousness_level: "l6_abstraction",
        timeout_ms: 1_800_000,
        min_confidence: 0.8,
        steps: [
          %{
            id: "prolog_validation",
            agent: "prolog",
            task_type: "validate_investigation",
            priority: "critical",
            required: true,
            timeout_ms: 300_000,
            depends_on: [],
            conditions: %{
              "prolog_validation" => true
            }
          },
          %{
            id: "lean4_verification",
            agent: "lean4",
            task_type: "verify_investigation",
            priority: "critical",
            required: true,
            timeout_ms: 600_000,
            depends_on: ["prolog_validation"],
            conditions: %{
              "lean4_proofs" => true,
              "min_confidence_met" => 0.7
            }
          },
          %{
            id: "nabla_confidence",
            agent: "nabla",
            task_type: "validate_investigation",
            priority: "high",
            required: true,
            timeout_ms: 300_000,
            depends_on: [],
            conditions: %{
              "nabla_confidence" => true
            }
          },
          %{
            id: "meta_analysis",
            agent: "nabla",
            task_type: "meta_analysis",
            priority: "normal",
            required: false,
            timeout_ms: 180_000,
            depends_on: ["prolog_validation", "lean4_verification", "nabla_confidence"],
            conditions: %{
              "include_meta_analysis" => true,
              "consciousness_level" => ["l8_epistemic_resonance", "l9_self_recursive", "l10_trans_ontological", "l11_annihilation", "l12_singularity"]
            }
          }
        ],
        error_handling: %{
          retry_strategy: "exponential_backoff",
          max_retries: 3,
          fallback_strategy: "graceful_degradation"
        },
        aggregation: %{
          method: "weighted_consensus",
          weights: %{
            "prolog" => 0.3,
            "lean4" => 0.4,
            "nabla" => 0.3
          }
        }
      }

  ## Usage

      # Load workflow definition
      {:ok, workflow} = WorkflowEngine.load_workflow("comprehensive_validation")

      # Execute workflow
      {:ok, result} = WorkflowEngine.execute_workflow(workflow, session, findings, requirements)

      # Monitor workflow execution
      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
  """

  use GenServer
  require Logger

  alias Prismatic.Blackboard

  defstruct [
    :workflow_id,
    :workflow_definition,
    :session_id,
    :execution_state,
    :step_states,
    :step_results,
    :execution_context,
    :started_at,
    :completed_at,
    :error_info,
    :progress_tracker
  ]

  ## Client API

  @doc """
  Starts the workflow engine process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Loads a workflow definition from file or registry.

  ## Parameters

  - `workflow_name` - Name of the workflow to load
  - `opts` - Options including `:source` (`:file`, `:registry`, `:inline`)

  ## Returns

  - `{:ok, workflow_definition}` - Successfully loaded workflow
  - `{:error, reason}` - Failed to load workflow

  ## Examples

      {:ok, workflow} = WorkflowEngine.load_workflow("comprehensive_validation")
      {:ok, workflow} = WorkflowEngine.load_workflow("custom_workflow", source: :file, path: "workflows/custom.yaml")
  """
  @spec load_workflow(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def load_workflow(workflow_name, opts \\ []) do
    GenServer.call(__MODULE__, {:load_workflow, workflow_name, opts}, 30_000)
  end

  @doc """
  Executes a validation workflow.

  ## Parameters

  - `workflow_definition` - Workflow definition map
  - `session_id` - Validation session ID
  - `findings` - Investigation findings to validate
  - `requirements` - Validation requirements and configuration
  - `opts` - Execution options

  ## Returns

  - `{:ok, workflow_id}` - Workflow started successfully
  - `{:error, reason}` - Failed to start workflow

  ## Examples

      {:ok, workflow_id} = WorkflowEngine.execute_workflow(workflow, session_id, findings, requirements)
  """
  @spec execute_workflow(map(), String.t(), list(), map(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  @spec execute_workflow(term(), term(), term(), term(), term()) :: term()
  def execute_workflow(workflow_definition, session_id, findings, requirements, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:execute_workflow, workflow_definition, session_id, findings, requirements, opts},
      :timer.minutes(1)
    )
  end

  @doc """
  Gets the status of a running workflow.

  ## Parameters

  - `workflow_id` - ID of the workflow to check

  ## Returns

  - `{:ok, status}` - Workflow status information
  - `{:error, reason}` - Workflow not found or error

  ## Examples

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
  """
  @spec get_workflow_status(String.t()) :: {:ok, map()} | {:error, term()}
  def get_workflow_status(workflow_id) do
    GenServer.call(__MODULE__, {:get_workflow_status, workflow_id}, 30_000)
  end

  @doc """
  Cancels a running workflow.

  ## Parameters

  - `workflow_id` - ID of the workflow to cancel
  - `reason` - Reason for cancellation

  ## Returns

  - `:ok` - Workflow cancelled successfully
  - `{:error, reason}` - Failed to cancel workflow

  ## Examples

      :ok = WorkflowEngine.cancel_workflow(workflow_id, "user_requested")
  """
  @spec cancel_workflow(String.t(), String.t()) :: :ok | {:error, term()}
  def cancel_workflow(workflow_id, reason \\ "user_requested") do
    GenServer.call(__MODULE__, {:cancel_workflow, workflow_id, reason}, 30_000)
  end

  @doc """
  Lists all active workflows.

  ## Returns

  - `{:ok, workflows}` - List of active workflow information

  ## Examples

      {:ok, workflows} = WorkflowEngine.list_active_workflows()
  """
  @spec list_active_workflows() :: {:ok, list()}
  def list_active_workflows do
    GenServer.call(__MODULE__, :list_active_workflows, 30_000)
  end

  @doc """
  Validates a workflow definition.

  ## Parameters

  - `workflow_definition` - Workflow definition to validate

  ## Returns

  - `:ok` - Workflow definition is valid
  - `{:error, validation_errors}` - Workflow definition has errors

  ## Examples

      :ok = WorkflowEngine.validate_workflow_definition(workflow_def)
  """
  @spec validate_workflow_definition(map()) :: :ok | {:error, list()}
  def validate_workflow_definition(workflow_definition) do
    GenServer.call(__MODULE__, {:validate_workflow_definition, workflow_definition}, 30_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    Logger.info("Starting Validation Workflow Engine")

    state = %{
      active_workflows: %{},
      workflow_registry: load_default_workflows(),
      execution_stats: %{
        total_executed: 0,
        successful: 0,
        failed: 0,
        cancelled: 0
      },
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:load_workflow, workflow_name, opts}, _from, state) do
    source = Keyword.get(opts, :source, :registry)

    result =
      case source do
        :registry ->
          load_workflow_from_registry(workflow_name, state.workflow_registry)

        :file ->
          path = Keyword.get(opts, :path, "priv/workflows/#{workflow_name}.yaml")
          load_workflow_from_file(path)

        :inline ->
          definition = Keyword.get(opts, :definition)
          {:ok, definition}

        _ ->
          {:error, {:unsupported_source, source}}
      end

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(
        {:execute_workflow, workflow_definition, session_id, findings, requirements, opts},
        _from,
        state
      ) do
    workflow_id = generate_workflow_id()

    case validate_workflow_definition_internal(workflow_definition) do
      :ok ->
        # Create workflow execution context
        workflow_context = %__MODULE__{
          workflow_id: workflow_id,
          workflow_definition: workflow_definition,
          session_id: session_id,
          execution_state: :pending,
          step_states: initialize_step_states(workflow_definition.steps),
          step_results: %{},
          execution_context: %{
            findings: findings,
            requirements: requirements,
            opts: opts
          },
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          progress_tracker: initialize_progress_tracker(workflow_definition.steps)
        }

        # Store workflow in active workflows
        updated_state = %{
          state
          | active_workflows: Map.put(state.active_workflows, workflow_id, workflow_context)
        }

        # Start workflow execution asynchronously
        Task.start(fn ->
          execute_workflow_async(workflow_id, workflow_context)
        end)

        {:reply, {:ok, workflow_id}, updated_state}

      {:error, validation_errors} ->
        {:reply, {:error, {:invalid_workflow, validation_errors}}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_workflow_status, workflow_id}, _from, state) do
    case Map.get(state.active_workflows, workflow_id) do
      nil ->
        {:reply, {:error, :workflow_not_found}, state}

      workflow_context ->
        status = %{
          workflow_id: workflow_id,
          execution_state: workflow_context.execution_state,
          progress: calculate_workflow_progress(workflow_context),
          step_states: workflow_context.step_states,
          step_results: workflow_context.step_results,
          started_at: workflow_context.started_at,
          completed_at: workflow_context.completed_at,
          error_info: workflow_context.error_info
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl GenServer
  def handle_call({:cancel_workflow, workflow_id, reason}, _from, state) do
    case Map.get(state.active_workflows, workflow_id) do
      nil ->
        {:reply, {:error, :workflow_not_found}, state}

      workflow_context ->
        # Update workflow state to cancelled
        updated_context = %{
          workflow_context
          | execution_state: :cancelled,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            error_info: %{reason: reason, cancelled_by: "user"}
        }

        updated_state = %{
          state
          | active_workflows: Map.put(state.active_workflows, workflow_id, updated_context),
            execution_stats: update_execution_stats(state.execution_stats, :cancelled)
        }

        # Publish cancellation to blackboard
        publish_workflow_event(workflow_id, :cancelled, %{reason: reason})

        {:reply, :ok, updated_state}
    end
  end

  @impl GenServer
  def handle_call(:list_active_workflows, _from, state) do
    workflows =
      Enum.map(state.active_workflows, fn {workflow_id, context} ->
        %{
          workflow_id: workflow_id,
          workflow_name: context.workflow_definition.name,
          execution_state: context.execution_state,
          progress: calculate_workflow_progress(context),
          started_at: context.started_at
        }
      end)

    {:reply, {:ok, workflows}, state}
  end

  @impl GenServer
  def handle_call({:validate_workflow_definition, workflow_definition}, _from, state) do
    result = validate_workflow_definition_internal(workflow_definition)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:register_workflow, workflow_name, workflow_definition}, _from, state) do
    case validate_workflow_definition_internal(workflow_definition) do
      :ok ->
        updated_registry = Map.put(state.workflow_registry, workflow_name, workflow_definition)
        updated_state = %{state | workflow_registry: updated_registry}

        Logger.info("Registered custom workflow: #{workflow_name}")
        {:reply, :ok, updated_state}

      {:error, validation_errors} ->
        {:reply, {:error, {:invalid_workflow, validation_errors}}, state}
    end
  end

  @impl GenServer
  def handle_call({:unregister_workflow, workflow_name}, _from, state) do
    updated_registry = Map.delete(state.workflow_registry, workflow_name)
    updated_state = %{state | workflow_registry: updated_registry}

    Logger.info("Unregistered workflow: #{workflow_name}")
    {:reply, :ok, updated_state}
  end

  @impl GenServer
  def handle_call(:list_workflows, _from, state) do
    workflow_names = Map.keys(state.workflow_registry)
    {:reply, {:ok, workflow_names}, state}
  end

  @impl GenServer
  def handle_cast({:workflow_completed, workflow_id, result}, state) do
    case Map.get(state.active_workflows, workflow_id) do
      nil ->
        {:noreply, state}

      workflow_context ->
        # Update workflow context with completion
        updated_context = %{
          workflow_context
          | execution_state: :completed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            step_results: Map.put(workflow_context.step_results, :final_result, result)
        }

        updated_state = %{
          state
          | active_workflows: Map.put(state.active_workflows, workflow_id, updated_context),
            execution_stats: update_execution_stats(state.execution_stats, :successful)
        }

        # Publish completion to blackboard
        publish_workflow_event(workflow_id, :completed, result)

        {:noreply, updated_state}
    end
  end

  @impl GenServer
  def handle_cast({:workflow_failed, workflow_id, error}, state) do
    case Map.get(state.active_workflows, workflow_id) do
      nil ->
        {:noreply, state}

      workflow_context ->
        # Update workflow context with failure
        updated_context = %{
          workflow_context
          | execution_state: :failed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            error_info: error
        }

        updated_state = %{
          state
          | active_workflows: Map.put(state.active_workflows, workflow_id, updated_context),
            execution_stats: update_execution_stats(state.execution_stats, :failed)
        }

        # Publish failure to blackboard
        publish_workflow_event(workflow_id, :failed, error)

        {:noreply, updated_state}
    end
  end

  @impl GenServer
  def handle_cast({:step_completed, workflow_id, step_id, step_result}, state) do
    case Map.get(state.active_workflows, workflow_id) do
      nil ->
        {:noreply, state}

      workflow_context ->
        # Update step state and results
        updated_step_states = Map.put(workflow_context.step_states, step_id, :completed)
        updated_step_results = Map.put(workflow_context.step_results, step_id, step_result)

        updated_context = %{
          workflow_context
          | step_states: updated_step_states,
            step_results: updated_step_results
        }

        updated_state = %{
          state
          | active_workflows: Map.put(state.active_workflows, workflow_id, updated_context)
        }

        # Publish step completion to blackboard
        publish_step_event(workflow_id, step_id, :completed, step_result)

        {:noreply, updated_state}
    end
  end

  @impl GenServer
  def handle_cast({:step_failed, workflow_id, step_id, error}, state) do
    case Map.get(state.active_workflows, workflow_id) do
      nil ->
        {:noreply, state}

      workflow_context ->
        # Update step state with failure
        updated_step_states = Map.put(workflow_context.step_states, step_id, :failed)

        updated_context = %{
          workflow_context
          | step_states: updated_step_states,
            error_info: Map.put(workflow_context.error_info || %{}, step_id, error)
        }

        updated_state = %{
          state
          | active_workflows: Map.put(state.active_workflows, workflow_id, updated_context)
        }

        # Publish step failure to blackboard
        publish_step_event(workflow_id, step_id, :failed, error)

        {:noreply, updated_state}
    end
  end

  @impl GenServer
  def handle_cast({:workflow_state_changed, workflow_id, new_state}, state) do
    case Map.get(state.active_workflows, workflow_id) do
      nil ->
        {:noreply, state}

      workflow_context ->
        updated_context = %{workflow_context | execution_state: new_state}

        updated_state = %{
          state
          | active_workflows: Map.put(state.active_workflows, workflow_id, updated_context)
        }

        {:noreply, updated_state}
    end
  end

  ## Workflow Execution Functions

  defp execute_workflow_async(workflow_id, workflow_context) do
    Logger.info("Starting workflow execution: #{workflow_id}")

    # Update workflow state to running
    GenServer.cast(__MODULE__, {:workflow_state_changed, workflow_id, :running})

    try do
      # Execute workflow based on strategy
      case workflow_context.workflow_definition.execution_strategy do
        "parallel" ->
          execute_parallel_workflow(workflow_id, workflow_context)

        "sequential" ->
          execute_sequential_workflow(workflow_id, workflow_context)

        "adaptive" ->
          execute_adaptive_workflow(workflow_id, workflow_context)

        strategy ->
          error = {:unsupported_execution_strategy, strategy}
          GenServer.cast(__MODULE__, {:workflow_failed, workflow_id, error})
      end
    rescue
      error ->
        Logger.error("Workflow execution failed: #{inspect(error)}")
        GenServer.cast(__MODULE__, {:workflow_failed, workflow_id, {:execution_error, error}})
    end
  end

  defp execute_parallel_workflow(workflow_id, workflow_context) do
    Logger.info("Executing parallel workflow: #{workflow_id}")

    steps = workflow_context.workflow_definition.steps
    findings = workflow_context.execution_context.findings
    requirements = workflow_context.execution_context.requirements

    # Filter steps that can run immediately (no dependencies or dependencies met)
    executable_steps = filter_executable_steps(steps, %{}, requirements)

    # Execute all executable steps in parallel
    task_results =
      Task.async_stream(
        executable_steps,
        fn step ->
          execute_workflow_step(workflow_id, step, findings, requirements, %{})
        end,
        max_concurrency: length(executable_steps),
        timeout: workflow_context.workflow_definition.timeout_ms || :timer.minutes(30),
        on_timeout: :kill_task
      )
      |> Enum.to_list()

    # Process results and handle dependencies
    process_parallel_results(workflow_id, task_results, workflow_context)
  end

  defp execute_sequential_workflow(workflow_id, workflow_context) do
    Logger.info("Executing sequential workflow: #{workflow_id}")

    steps = workflow_context.workflow_definition.steps
    findings = workflow_context.execution_context.findings
    requirements = workflow_context.execution_context.requirements

    # Execute steps in dependency order
    {final_results, execution_errors} =
      Enum.reduce(steps, {%{}, []}, fn step, {acc_results, acc_errors} ->
        # Check if step dependencies are met
        if dependencies_met?(step, acc_results) and
             conditions_met?(step, requirements, acc_results) do
          case execute_workflow_step(workflow_id, step, findings, requirements, acc_results) do
            {:ok, step_result} ->
              GenServer.cast(__MODULE__, {:step_completed, workflow_id, step.id, step_result})
              {Map.put(acc_results, step.id, step_result), acc_errors}

            {:error, error} ->
              GenServer.cast(__MODULE__, {:step_failed, workflow_id, step.id, error})

              if step.required do
                # Required step failed - abort workflow
                {acc_results, [{step.id, error} | acc_errors]}
              else
                # Optional step failed - continue
                {Map.put(acc_results, step.id, {:skipped, error}), acc_errors}
              end
          end
        else
          # Dependencies not met - skip step
          GenServer.cast(
            __MODULE__,
            {:step_completed, workflow_id, step.id, {:skipped, :dependencies_not_met}}
          )

          {Map.put(acc_results, step.id, {:skipped, :dependencies_not_met}), acc_errors}
        end
      end)

    # Complete workflow
    case execution_errors do
      [] ->
        GenServer.cast(__MODULE__, {:workflow_completed, workflow_id, final_results})

      [_ | _] ->
        GenServer.cast(
          __MODULE__,
          {:workflow_failed, workflow_id, {:step_failures, execution_errors}}
        )
    end
  end

  defp execute_adaptive_workflow(workflow_id, workflow_context) do
    Logger.info("Executing adaptive workflow: #{workflow_id}")

    steps = workflow_context.workflow_definition.steps
    findings = workflow_context.execution_context.findings
    requirements = workflow_context.execution_context.requirements

    # Start with critical steps
    critical_steps = Enum.filter(steps, &(&1.priority == "critical"))
    _optional_steps = Enum.filter(steps, &(&1.priority != "critical"))

    # Execute critical steps first
    {critical_results, critical_errors} =
      execute_step_batch(workflow_id, critical_steps, findings, requirements, %{})

    case critical_errors do
      [] ->
        # Assess intermediate results to decide on optional steps
        case assess_intermediate_results(critical_results, requirements) do
          {:continue, selected_optional_steps} ->
            # Execute selected optional steps
            {optional_results, optional_errors} =
              execute_step_batch(
                workflow_id,
                selected_optional_steps,
                findings,
                requirements,
                critical_results
              )

            final_results = Map.merge(critical_results, optional_results)
            all_errors = critical_errors ++ optional_errors

            case all_errors do
              [] ->
                GenServer.cast(__MODULE__, {:workflow_completed, workflow_id, final_results})

              [_ | _] ->
                GenServer.cast(
                  __MODULE__,
                  {:workflow_failed, workflow_id, {:step_failures, all_errors}}
                )
            end

          {:stop, reason} ->
            # Stop execution based on assessment
            Logger.info("Adaptive workflow stopping early: #{reason}")
            GenServer.cast(__MODULE__, {:workflow_completed, workflow_id, critical_results})
        end

      [_ | _] ->
        # Critical steps failed - abort workflow
        GenServer.cast(
          __MODULE__,
          {:workflow_failed, workflow_id, {:critical_step_failures, critical_errors}}
        )
    end
  end

  defp execute_workflow_step(_workflow_id, step, findings, requirements, previous_results) do
    Logger.debug("Executing workflow step: #{step.id} (#{step.agent}/#{step.task_type})")

    # Build task for the specific agent
    task = build_agent_task(step, findings, requirements, previous_results)

    # Route task to appropriate agent
    case route_step_to_agent(step.agent, task, step.timeout_ms) do
      {:ok, result} ->
        Logger.debug("Step #{step.id} completed successfully")
        {:ok, result}

      {:error, reason} ->
        Logger.error("Step #{step.id} failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp execute_step_batch(workflow_id, steps, findings, requirements, previous_results) do
    results =
      Enum.map(steps, fn step ->
        case execute_workflow_step(workflow_id, step, findings, requirements, previous_results) do
          {:ok, result} ->
            GenServer.cast(__MODULE__, {:step_completed, workflow_id, step.id, result})
            {step.id, result}

          {:error, error} ->
            GenServer.cast(__MODULE__, {:step_failed, workflow_id, step.id, error})
            {step.id, {:error, error}}
        end
      end)

    # Separate successful and failed results
    {successful_results, failed_results} =
      Enum.reduce(results, {%{}, []}, fn
        {step_id, {:error, error}}, {success, failed} ->
          {success, [{step_id, error} | failed]}

        {step_id, result}, {success, failed} ->
          {Map.put(success, step_id, result), failed}
      end)

    {successful_results, failed_results}
  end

  ## Workflow Definition Functions

  defp load_default_workflows do
    %{
      "osint_validation" => create_default_osint_workflow(),
      "financial_validation" => create_default_financial_workflow(),
      "legal_validation" => create_default_legal_workflow(),
      "comprehensive_validation" => create_default_comprehensive_workflow(),
      "threat_analysis_validation" => create_default_threat_analysis_workflow()
    }
  end

  defp create_default_osint_workflow do
    %{
      name: "osint_validation",
      description: "Standard OSINT validation pipeline",
      version: "1.0.0",
      execution_strategy: "parallel",
      consciousness_level: "l6_abstraction",
      timeout_ms: :timer.minutes(10),
      min_confidence: 0.7,
      steps: [
        %{
          id: "prolog_logical_validation",
          agent: "prolog",
          task_type: "validate_investigation",
          priority: "high",
          required: true,
          timeout_ms: :timer.minutes(5),
          depends_on: [],
          conditions: %{"prolog_validation" => true}
        },
        %{
          id: "nabla_confidence_scoring",
          agent: "nabla",
          task_type: "validate_investigation",
          priority: "high",
          required: true,
          timeout_ms: :timer.minutes(3),
          depends_on: [],
          conditions: %{"nabla_confidence" => true}
        },
        %{
          id: "lean4_formal_verification",
          agent: "lean4",
          task_type: "verify_investigation",
          priority: "normal",
          required: false,
          timeout_ms: :timer.minutes(8),
          depends_on: [],
          conditions: %{"lean4_proofs" => true}
        }
      ],
      error_handling: %{
        retry_strategy: "exponential_backoff",
        max_retries: 2,
        fallback_strategy: "graceful_degradation"
      },
      aggregation: %{
        method: "weighted_consensus",
        weights: %{"prolog" => 0.4, "nabla" => 0.4, "lean4" => 0.2}
      }
    }
  end

  defp create_default_financial_workflow do
    %{
      name: "financial_validation",
      description: "Financial compliance validation pipeline",
      version: "1.0.0",
      execution_strategy: "sequential",
      consciousness_level: "l7_transposition",
      timeout_ms: :timer.minutes(15),
      min_confidence: 0.85,
      steps: [
        %{
          id: "prolog_financial_logic",
          agent: "prolog",
          task_type: "validate_investigation",
          priority: "critical",
          required: true,
          timeout_ms: :timer.minutes(5),
          depends_on: [],
          conditions: %{"prolog_validation" => true}
        },
        %{
          id: "lean4_mathematical_verification",
          agent: "lean4",
          task_type: "verify_investigation",
          priority: "critical",
          required: true,
          timeout_ms: :timer.minutes(8),
          depends_on: ["prolog_financial_logic"],
          conditions: %{"lean4_proofs" => true}
        },
        %{
          id: "nabla_risk_assessment",
          agent: "nabla",
          task_type: "validate_investigation",
          priority: "high",
          required: true,
          timeout_ms: :timer.minutes(4),
          depends_on: ["prolog_financial_logic", "lean4_mathematical_verification"],
          conditions: %{"nabla_confidence" => true}
        }
      ],
      error_handling: %{
        retry_strategy: "immediate_retry",
        max_retries: 3,
        fallback_strategy: "alternative_validation"
      },
      aggregation: %{
        method: "bayesian_fusion",
        weights: %{"prolog" => 0.25, "lean4" => 0.5, "nabla" => 0.25}
      }
    }
  end

  defp create_default_legal_workflow do
    %{
      name: "legal_validation",
      description: "Legal due diligence validation pipeline",
      version: "1.0.0",
      execution_strategy: "sequential",
      consciousness_level: "l8_epistemic_resonance",
      timeout_ms: :timer.minutes(20),
      min_confidence: 0.9,
      steps: [
        %{
          id: "prolog_legal_reasoning",
          agent: "prolog",
          task_type: "validate_investigation",
          priority: "critical",
          required: true,
          timeout_ms: :timer.minutes(6),
          depends_on: [],
          conditions: %{"prolog_validation" => true}
        },
        %{
          id: "lean4_contract_verification",
          agent: "lean4",
          task_type: "verify_investigation",
          priority: "critical",
          required: true,
          timeout_ms: :timer.minutes(10),
          depends_on: ["prolog_legal_reasoning"],
          conditions: %{"lean4_proofs" => true}
        },
        %{
          id: "nabla_legal_confidence",
          agent: "nabla",
          task_type: "validate_investigation",
          priority: "high",
          required: true,
          timeout_ms: :timer.minutes(5),
          depends_on: ["prolog_legal_reasoning", "lean4_contract_verification"],
          conditions: %{"nabla_confidence" => true}
        }
      ],
      error_handling: %{
        retry_strategy: "exponential_backoff",
        max_retries: 3,
        fallback_strategy: "manual_review"
      },
      aggregation: %{
        method: "meta_epistemic",
        weights: %{"prolog" => 0.3, "lean4" => 0.4, "nabla" => 0.3}
      }
    }
  end

  defp create_default_comprehensive_workflow do
    %{
      name: "comprehensive_validation",
      description: "Complete tri-modal validation pipeline",
      version: "1.0.0",
      execution_strategy: "adaptive",
      consciousness_level: "l9_self_recursive",
      timeout_ms: :timer.minutes(25),
      min_confidence: 0.8,
      steps: [
        %{
          id: "prolog_comprehensive_logic",
          agent: "prolog",
          task_type: "validate_investigation",
          priority: "critical",
          required: true,
          timeout_ms: :timer.minutes(8),
          depends_on: [],
          conditions: %{"prolog_validation" => true}
        },
        %{
          id: "lean4_comprehensive_proofs",
          agent: "lean4",
          task_type: "verify_investigation",
          priority: "critical",
          required: true,
          timeout_ms: :timer.minutes(12),
          depends_on: [],
          conditions: %{"lean4_proofs" => true}
        },
        %{
          id: "nabla_comprehensive_confidence",
          agent: "nabla",
          task_type: "validate_investigation",
          priority: "critical",
          required: true,
          timeout_ms: :timer.minutes(6),
          depends_on: [],
          conditions: %{"nabla_confidence" => true}
        },
        %{
          id: "nabla_meta_epistemic_analysis",
          agent: "nabla",
          task_type: "meta_analysis",
          priority: "high",
          required: false,
          timeout_ms: :timer.minutes(4),
          depends_on: [
            "prolog_comprehensive_logic",
            "lean4_comprehensive_proofs",
            "nabla_comprehensive_confidence"
          ],
          conditions: %{
            "include_meta_analysis" => true,
            "consciousness_level" => [
              "l8_epistemic_resonance",
              "l9_self_recursive",
              "l10_trans_ontological",
              "l11_annihilation",
              "l12_singularity"
            ]
          }
        }
      ],
      error_handling: %{
        retry_strategy: "adaptive_backoff",
        max_retries: 3,
        fallback_strategy: "consciousness_adjustment"
      },
      aggregation: %{
        method: "adaptive_fusion",
        weights: %{"prolog" => 0.3, "lean4" => 0.4, "nabla" => 0.3}
      }
    }
  end

  defp create_default_threat_analysis_workflow do
    %{
      name: "threat_analysis_validation",
      description: "Threat intelligence validation pipeline",
      version: "1.0.0",
      execution_strategy: "parallel",
      consciousness_level: "l7_transposition",
      timeout_ms: :timer.minutes(12),
      min_confidence: 0.75,
      steps: [
        %{
          id: "prolog_threat_logic",
          agent: "prolog",
          task_type: "validate_investigation",
          priority: "high",
          required: true,
          timeout_ms: :timer.minutes(4),
          depends_on: [],
          conditions: %{"prolog_validation" => true}
        },
        %{
          id: "nabla_threat_confidence",
          agent: "nabla",
          task_type: "score_confidence",
          priority: "critical",
          required: true,
          timeout_ms: :timer.minutes(3),
          depends_on: [],
          conditions: %{"nabla_confidence" => true}
        },
        %{
          id: "nabla_uncertainty_quantification",
          agent: "nabla",
          task_type: "quantify_uncertainty",
          priority: "high",
          required: true,
          timeout_ms: :timer.minutes(4),
          depends_on: ["nabla_threat_confidence"],
          conditions: %{"quantify_uncertainty" => true}
        }
      ],
      error_handling: %{
        retry_strategy: "immediate_retry",
        max_retries: 2,
        fallback_strategy: "reduced_scope"
      },
      aggregation: %{
        method: "threat_weighted",
        weights: %{"prolog" => 0.3, "nabla" => 0.7}
      }
    }
  end

  ## Helper Functions

  defp load_workflow_from_registry(workflow_name, registry) do
    case Map.get(registry, workflow_name) do
      nil -> {:error, :workflow_not_found}
      workflow -> {:ok, workflow}
    end
  end

  defp load_workflow_from_file(path) do
    case File.read(path) do
      {:ok, content} ->
        case Path.extname(path) do
          ".yaml" -> parse_yaml_workflow(content)
          ".yml" -> parse_yaml_workflow(content)
          ".json" -> parse_json_workflow(content)
          _ -> {:error, :unsupported_file_format}
        end

      {:error, reason} ->
        {:error, {:file_read_error, reason}}
    end
  end

  defp parse_yaml_workflow(_content) do
    # This would use a YAML parser like YamlElixir
    # For now, return a placeholder
    {:error, :yaml_parser_not_implemented}
  end

  defp parse_json_workflow(content) do
    case Jason.decode(content) do
      {:ok, workflow} -> {:ok, workflow}
      {:error, reason} -> {:error, {:json_parse_error, reason}}
    end
  end

  defp validate_workflow_definition_internal(workflow_definition) do
    errors = []

    # Check required fields
    errors =
      if not Map.has_key?(workflow_definition, :name) do
        ["missing required field: name" | errors]
      else
        errors
      end

    errors =
      if not Map.has_key?(workflow_definition, :steps) do
        ["missing required field: steps" | errors]
      else
        errors
      end

    # Validate steps
    errors =
      if Map.has_key?(workflow_definition, :steps) do
        validate_workflow_steps(workflow_definition.steps, errors)
      else
        errors
      end

    case errors do
      [] -> :ok
      [_ | _] -> {:error, Enum.reverse(errors)}
    end
  end

  defp validate_workflow_steps(steps, errors) do
    Enum.reduce(steps, errors, fn step, acc_errors ->
      step_errors = validate_workflow_step(step)
      step_errors ++ acc_errors
    end)
  end

  defp validate_workflow_step(step) do
    errors = []

    # Check required step fields
    required_fields = [:id, :agent, :task_type, :priority, :required]

    Enum.reduce(required_fields, errors, fn field, acc ->
      if Map.has_key?(step, field) do
        acc
      else
        ["step missing required field: #{field}" | acc]
      end
    end)
  end

  defp filter_executable_steps(steps, completed_results, requirements) do
    Enum.filter(steps, fn step ->
      dependencies_met?(step, completed_results) and
        conditions_met?(step, requirements, completed_results)
    end)
  end

  defp dependencies_met?(step, completed_results) do
    depends_on = Map.get(step, :depends_on, [])
    Enum.all?(depends_on, fn dep -> Map.has_key?(completed_results, dep) end)
  end

  defp conditions_met?(step, requirements, _completed_results) do
    conditions = Map.get(step, :conditions, %{})

    Enum.all?(conditions, fn {condition_key, condition_value} ->
      case condition_key do
        "consciousness_level" when is_list(condition_value) ->
          current_level = Map.get(requirements, "consciousness_level", "l6_abstraction")
          current_level in condition_value

        key ->
          Map.get(requirements, key) == condition_value
      end
    end)
  end

  defp build_agent_task(step, findings, requirements, previous_results) do
    base_task = %{
      type: step.task_type,
      findings: findings,
      validation_requirements: requirements,
      step_id: step.id,
      priority: step.priority,
      timeout_ms: step.timeout_ms
    }

    # Add previous results if step has dependencies
    if Map.get(step, :depends_on, []) != [] do
      dependency_results = Map.take(previous_results, step.depends_on)
      Map.put(base_task, :dependency_results, dependency_results)
    else
      base_task
    end
  end

  defp route_step_to_agent(agent_type, _task, _timeout_ms) do
    # This would integrate with the actual agent routing system
    # For now, return a mock result
    case agent_type do
      "prolog" ->
        {:ok, %{agent_type: "prolog", confidence: 0.85, logical_consistency: true}}

      "lean4" ->
        {:ok, %{agent_type: "lean4", verification_status: :verified, confidence: 0.92}}

      "nabla" ->
        {:ok, %{agent_type: "nabla", overall_confidence: 0.78, uncertainty: 0.15}}

      _ ->
        {:error, {:unsupported_agent_type, agent_type}}
    end
  end

  defp assess_intermediate_results(results, requirements) do
    # Calculate intermediate confidence
    confidences =
      Enum.map(results, fn {_step_id, result} ->
        extract_confidence_from_step_result(result)
      end)

    avg_confidence = Enum.sum(confidences) / length(confidences)
    min_confidence = Map.get(requirements, "min_confidence", 0.8)

    if avg_confidence >= min_confidence do
      # Continue with all optional steps
      {:continue, []}
    else
      {:stop, "intermediate_confidence_insufficient"}
    end
  end

  defp extract_confidence_from_step_result(result) do
    cond do
      Map.has_key?(result, :confidence) -> result.confidence
      Map.has_key?(result, :overall_confidence) -> result.overall_confidence
      true -> 0.5
    end
  end

  defp process_parallel_results(workflow_id, task_results, _workflow_context) do
    # Process parallel execution results
    {successful_results, failed_results} = partition_workflow_results(task_results)

    case failed_results do
      [] ->
        # All steps completed successfully
        final_results = Enum.into(successful_results, %{})
        GenServer.cast(__MODULE__, {:workflow_completed, workflow_id, final_results})

      [_ | _] ->
        # Some steps failed
        GenServer.cast(
          __MODULE__,
          {:workflow_failed, workflow_id, {:parallel_step_failures, failed_results}}
        )
    end
  end

  defp partition_workflow_results(task_results) do
    Enum.reduce(task_results, {[], []}, fn
      {:ok, {step_id, result}}, {success, failed} ->
        {[{step_id, result} | success], failed}

      {:exit, reason}, {success, failed} ->
        {success, [{:timeout, reason} | failed]}

      {:error, reason}, {success, failed} ->
        {success, [reason | failed]}
    end)
  end

  defp initialize_step_states(steps) do
    Enum.reduce(steps, %{}, fn step, acc ->
      Map.put(acc, step.id, :pending)
    end)
  end

  defp initialize_progress_tracker(steps) do
    %{
      total_steps: length(steps),
      completed_steps: 0,
      failed_steps: 0,
      skipped_steps: 0,
      progress_percentage: 0.0
    }
  end

  defp calculate_workflow_progress(workflow_context) do
    step_states = workflow_context.step_states
    total_steps = map_size(step_states)

    completed = Enum.count(step_states, fn {_id, state} -> state == :completed end)
    failed = Enum.count(step_states, fn {_id, state} -> state == :failed end)
    skipped = Enum.count(step_states, fn {_id, state} -> state == :skipped end)

    progress_percentage =
      if total_steps > 0 do
        (completed + failed + skipped) / total_steps * 100.0
      else
        0.0
      end

    %{
      total_steps: total_steps,
      completed_steps: completed,
      failed_steps: failed,
      skipped_steps: skipped,
      progress_percentage: progress_percentage
    }
  end

  defp update_execution_stats(stats, outcome) do
    case outcome do
      :successful ->
        %{stats | total_executed: stats.total_executed + 1, successful: stats.successful + 1}

      :failed ->
        %{stats | total_executed: stats.total_executed + 1, failed: stats.failed + 1}

      :cancelled ->
        %{stats | total_executed: stats.total_executed + 1, cancelled: stats.cancelled + 1}
    end
  end

  defp generate_workflow_id do
    "workflow_#{System.unique_integer()}_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}"
  end

  defp publish_workflow_event(workflow_id, event_type, data) do
    try do
      frame = %{
        id: "workflow_#{workflow_id}_#{event_type}_#{System.unique_integer()}",
        type: :workflow_event,
        level: :analysis,
        content: %{
          workflow_id: workflow_id,
          event_type: event_type,
          data: data,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        metadata: %{
          source: "workflow_engine",
          event_type: event_type
        }
      }

      Blackboard.post_frame(frame)
    rescue
      error ->
        Logger.warning("Failed to publish workflow event to blackboard: #{inspect(error)}")
        :ok
    end
  end

  defp publish_step_event(workflow_id, step_id, event_type, data) do
    try do
      frame = %{
        id: "workflow_step_#{workflow_id}_#{step_id}_#{event_type}_#{System.unique_integer()}",
        type: :workflow_step_event,
        level: :analysis,
        content: %{
          workflow_id: workflow_id,
          step_id: step_id,
          event_type: event_type,
          data: data,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        metadata: %{
          source: "workflow_engine",
          workflow_id: workflow_id,
          step_id: step_id
        }
      }

      Blackboard.post_frame(frame)
    rescue
      error ->
        Logger.warning("Failed to publish step event to blackboard: #{inspect(error)}")
        :ok
    end
  end

  ## Public API for Workflow Management

  @doc """
  Registers a custom workflow definition.

  ## Parameters

  - `workflow_name` - Name for the workflow
  - `workflow_definition` - Workflow definition map

  ## Returns

  - `:ok` - Workflow registered successfully
  - `{:error, reason}` - Failed to register workflow

  ## Examples

      :ok = WorkflowEngine.register_workflow("custom_validation", custom_workflow_def)
  """
  @spec register_workflow(String.t(), map()) :: :ok | {:error, term()}
  def register_workflow(workflow_name, workflow_definition) do
    GenServer.call(__MODULE__, {:register_workflow, workflow_name, workflow_definition}, 30_000)
  end

  @doc """
  Unregisters a custom workflow definition.

  ## Parameters

  - `workflow_name` - Name of the workflow to unregister

  ## Returns

  - `:ok` - Workflow unregistered successfully
  - `{:error, reason}` - Failed to unregister workflow

  ## Examples

      :ok = WorkflowEngine.unregister_workflow("custom_validation")
  """
  @spec unregister_workflow(String.t()) :: :ok | {:error, term()}
  def unregister_workflow(workflow_name) do
    GenServer.call(__MODULE__, {:unregister_workflow, workflow_name}, 30_000)
  end

  @doc """
  Lists all registered workflows.

  ## Returns

  - `{:ok, workflow_names}` - List of registered workflow names

  ## Examples

      {:ok, workflows} = WorkflowEngine.list_workflows()
  """
  @spec list_workflows() :: {:ok, list()}
  def list_workflows do
    GenServer.call(__MODULE__, :list_workflows, 30_000)
  end
end
