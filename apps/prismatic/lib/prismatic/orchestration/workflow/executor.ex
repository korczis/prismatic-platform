# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestration.Workflow.Executor do
  @moduledoc """
  Workflow execution engine with P0 Orchestration integration.

  Executes workflows using DAG-based scheduling with dependency-aware job
  execution, conditional branching, error recovery, and retry logic.
  Integrates with Session, Job, and Artifact modules for state management.

  ## Execution Flow

  1. **Parse & Validate** - Load workflow definition, validate structure
  2. **Create Plan** - Generate execution plan with topological sort
  3. **Start Session** - Create orchestration session for tracking
  4. **Execute Loop**:
     - Get ready jobs from plan
     - Enqueue jobs via Job.enqueue()
     - Execute job logic (agent invocation placeholder)
     - Collect outputs and emit artifacts
     - Update execution plan
     - Check conditional branches
     - Repeat until complete
  5. **Finalize** - Complete session, generate summary

  ## Error Handling

  - **Retry Logic**: Automatic retry with exponential backoff
  - **Conditional Paths**: if/else branches for error recovery
  - **Graceful Degradation**: Continue on non-critical failures
  - **State Preservation**: Checkpoint state for recovery

  ## Usage

      # Execute workflow from YAML file
      {:ok, run} = Executor.execute_workflow_file("workflows/osint_investigation.yml", %{
        target: "example.com" # REAL:DOCTEST_OK - documentation/test example
      })

      # Execute workflow from definition
      {:ok, workflow} = DSL.parse_yaml(yaml_string)
      {:ok, run} = Executor.execute_workflow(workflow, %{target: "example.com"}) # REAL:DOCTEST_OK - documentation/test example

      # Get workflow status
      status = Executor.get_workflow_status(run.session_id)

      # Pause/resume workflow
      :ok = Executor.pause_workflow(run.session_id)
      :ok = Executor.resume_workflow(run.session_id)

  """

  alias Prismatic.Orchestration.{Session, Job, Artifact}

  alias Prismatic.Orchestration.Workflow.{
    DSL,
    Scheduler,
    State,
    AgentBridge,
    ErrorHandler,
    PubSubEvents
  }

  require Logger

  # ETS table for workflow registry
  @workflow_registry :workflow_registry_ets

  @type workflow_status :: %{
          run: State.t(),
          session: Session.t() | nil,
          progress: map(),
          summary: map()
        }

  @doc """
  Execute workflow from YAML file.

  Loads workflow definition, validates, creates execution plan,
  and executes with provided parameters.

  Returns `{:ok, workflow_run}` or `{:error, reason}`.

  ## Example

      {:ok, run} = Executor.execute_workflow_file(
        "workflows/osint_investigation.yml",
        %{target: "example.com"} # REAL:DOCTEST_OK - documentation/test example
      )

  """
  @spec execute_workflow_file(String.t(), map()) :: {:ok, State.t()} | {:error, term()}
  def execute_workflow_file(file_path, params \\ %{}) do
    with {:ok, workflow} <- DSL.parse_file(file_path),
         :ok <- DSL.validate(workflow) do
      execute_workflow(workflow, params)
    end
  end

  @doc """
  Execute workflow from definition.

  Creates orchestration session, execution plan, and runs workflow
  execution loop with P0 integration.

  Returns `{:ok, workflow_run}` or `{:error, reason}`.

  ## Example

      {:ok, workflow} = DSL.parse_yaml(yaml_string)
      {:ok, run} = Executor.execute_workflow(workflow, %{target: "example.com"}) # REAL:DOCTEST_OK - documentation/test example

  """
  @spec execute_workflow(DSL.workflow(), map()) :: {:ok, State.t()} | {:error, term()}
  def execute_workflow(%{name: name} = workflow, params \\ %{}) do
    # Create execution plan
    with {:ok, plan} <- Scheduler.create_execution_plan(workflow) do
      # Create orchestration session
      session = %Session{
        id: generate_session_id(),
        status: :new,
        metadata: %{
          workflow_name: name,
          workflow_version: Map.get(workflow, :version, "1.0.0"),
          params: params
        },
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        finished_at: nil,
        root_job_id: nil
      }

      # Start session
      {:ok, session} = Session.start(session)

      # Create workflow run state
      run = State.new_workflow_run(name, session.id, params)
      run = State.start_execution(run, plan)

      # Register workflow for pause/resume functionality
      register_workflow(session.id, run)

      Logger.info("Starting workflow execution: #{name} (session: #{session.id})")

      # Broadcast workflow started event
      PubSubEvents.emit_workflow_started(session.id, workflow)

      # Execute workflow loop
      run = execute_workflow_loop(run)

      # Complete or fail session based on run status
      case run.status do
        :completed ->
          summary = State.get_summary(run)

          {:ok, _session} =
            Session.complete(session, %{
              workflow_run: run.id,
              summary: summary
            })

          # Broadcast completion event
          PubSubEvents.emit_workflow_completed(session.id, :completed, summary)

          # Clean up workflow registry
          unregister_workflow(session.id)

          {:ok, run}

        :failed ->
          error_message = run.error || "Workflow execution failed"
          {:ok, _session} = Session.fail(session, error_message)

          # Broadcast failure event
          PubSubEvents.emit_workflow_completed(session.id, :failed, %{
            error: error_message,
            summary: State.get_summary(run)
          })

          # Clean up workflow registry
          unregister_workflow(session.id)

          {:error, error_message}

        :paused ->
          # Workflow is paused - keep in registry for resume
          Logger.info("Workflow paused: #{session.id} - keeping in registry")
          {:ok, run}

        _ ->
          {:error, "Unexpected workflow status: #{run.status}"}
      end
    end
  end

  @doc """
  Get workflow status.

  Returns current status including run state, progress, and summary.

  ## Example

      status = Executor.get_workflow_status("sess-abc123")
      # => %{
      #   run: %State{...},
      #   progress: %{completion_pct: 75.0, ...},
      #   summary: %{jobs_completed: 7, ...}
      # }

  """
  @spec get_workflow_status(String.t()) :: workflow_status() | nil
  def get_workflow_status(session_id) when is_binary(session_id) do
    # In production, this would load from ETS/database
    # For MVP, return nil (session storage not yet implemented for workflows)
    Logger.debug("get_workflow_status called for session: #{session_id}")
    nil
  end

  @doc """
  Pause workflow execution.

  Marks workflow as paused to prevent new job starts. Currently running
  jobs are allowed to complete, but no new jobs will be started.

  ## Example

      :ok = Executor.pause_workflow("sess-abc123")

  """
  @spec pause_workflow(String.t()) :: :ok | {:error, term()}
  def pause_workflow(session_id) when is_binary(session_id) do
    ensure_workflow_registry()

    case :ets.lookup(@workflow_registry, session_id) do
      [{^session_id, run}] ->
        if run.status == :running do
          paused_run = State.pause_workflow(run)
          :ets.insert(@workflow_registry, {session_id, paused_run})
          Logger.info("Workflow paused: #{session_id}")
          :ok
        else
          {:error, "Workflow is not running (status: #{run.status})"}
        end

      [] ->
        {:error, "Workflow not found: #{session_id}"}
    end
  end

  @doc """
  Resume paused workflow execution.

  Resumes workflow from paused state, continuing execution where it left off.

  ## Example

      :ok = Executor.resume_workflow("sess-abc123")

  """
  @spec resume_workflow(String.t()) :: :ok | {:error, term()}
  def resume_workflow(session_id) when is_binary(session_id) do
    ensure_workflow_registry()

    case :ets.lookup(@workflow_registry, session_id) do
      [{^session_id, run}] ->
        if run.status == :paused do
          resumed_run = State.resume_workflow(run)
          :ets.insert(@workflow_registry, {session_id, resumed_run})

          # Continue execution loop asynchronously
          Task.start(fn ->
            final_run = execute_workflow_loop(resumed_run)
            # Update registry with final state
            :ets.insert(@workflow_registry, {session_id, final_run})

            # Cleanup when workflow completes
            if final_run.status in [:completed, :failed, :cancelled] do
              :ets.delete(@workflow_registry, session_id)
            end
          end)

          Logger.info("Workflow resumed: #{session_id}")
          :ok
        else
          {:error, "Workflow is not paused (status: #{run.status})"}
        end

      [] ->
        {:error, "Workflow not found: #{session_id}"}
    end
  end

  # Private Functions - Execution Loop

  defp execute_workflow_loop(%State{} = run) do
    case State.get_summary(run).status do
      :running ->
        # Get ready jobs
        ready_jobs = Scheduler.get_ready_jobs(run.execution_plan)

        if Enum.empty?(ready_jobs) do
          # No jobs ready - check if complete
          if Scheduler.is_execution_complete?(run.execution_plan) do
            Logger.info("Workflow #{run.id} execution complete")
            State.complete_workflow(run)
          else
            # Jobs still pending but none ready - possible deadlock
            Logger.warning(
              "Workflow #{run.id}: No jobs ready but execution not complete. Checking for errors..."
            )

            # Check if we have any failed jobs that broke the workflow
            if State.get_summary(run).jobs_failed > 0 do
              error_handling = get_error_handling_strategy(run)

              case error_handling.strategy do
                :continue_on_error ->
                  # Mark blocked jobs as skipped
                  run = skip_blocked_jobs(run)
                  execute_workflow_loop(run)

                _ ->
                  State.fail_workflow(run, "Workflow blocked due to job failures")
              end
            else
              # True deadlock - no failed jobs but nothing can run
              State.fail_workflow(run, "Workflow deadlock detected")
            end
          end
        else
          # Execute ready jobs
          run = execute_ready_jobs(run, ready_jobs)

          # Continue loop
          execute_workflow_loop(run)
        end

      :paused ->
        # Workflow is paused - return current state without processing
        Logger.debug("Workflow #{run.id} is paused - execution suspended")
        run

      _ ->
        # Workflow finished, failed, or cancelled
        run
    end
  end

  defp execute_ready_jobs(%State{} = run, ready_jobs) do
    Logger.debug("Executing #{length(ready_jobs)} ready jobs")

    Enum.reduce(ready_jobs, run, fn job, run_acc ->
      execute_job(run_acc, job)
    end)
  end

  defp execute_job(%State{} = run, %{id: job_id, agent: agent_id} = job_def) do
    Logger.info("Executing job: #{job_id} (agent: #{agent_id})")

    # Broadcast job started event
    PubSubEvents.emit_job_started(run.session_id, job_id, agent_id)

    # Update job state to running
    run = State.update_job_state(run, job_id, :running)

    # Update execution plan
    updated_plan = Scheduler.mark_job_running(run.execution_plan, job_id)
    run = %{run | execution_plan: updated_plan}

    # Enqueue job via P0 Orchestration
    job_spec = %{
      agent_id: agent_id,
      inputs: resolve_job_inputs(job_def, run),
      timeout_ms: Map.get(job_def, :timeout_ms, 30_000)
    }

    case Job.enqueue(run.session_id, :agent_execution, job_spec) do
      {:ok, job} ->
        # Start job (transition from :queued to :running)
        {:ok, running_job} = Job.start(job)

        # Execute job logic (MVP: mock execution)
        case execute_job_logic(job_id, job_spec, run) do
          {:ok, output} ->
            # Job succeeded
            run = State.record_job_output(run, job_id, output)

            # Update execution plan
            updated_plan = Scheduler.mark_job_complete(run.execution_plan, job_id)
            run = %{run | execution_plan: updated_plan}

            # Calculate job duration (approximate)
            duration_ms = Map.get(output, :duration_ms, 0)

            # Broadcast job completion event
            PubSubEvents.emit_job_completed(run.session_id, job_id, agent_id, output, duration_ms)

            # Emit artifact
            Artifact.emit(run.session_id, running_job.id, :agent_result, output, [
              "workflow",
              job_id
            ])

            # Complete job
            {:ok, _completed_job} = Job.complete(running_job, %{output: output})

            run

          {:error, reason} ->
            # Job failed - use ErrorHandler for intelligent recovery
            retry_attempt =
              Prismatic.Orchestration.Workflow.State.get_job_retry_count(run, job_id)

            # Note: ErrorHandler.handle_job_failure/4 always succeeds with {:ok, action}
            # See ErrorHandler.handle_job_failure/4 - all branches return {:ok, _}
            {:ok, recovery_action} =
              ErrorHandler.handle_job_failure(job_id, reason, run, retry_attempt: retry_attempt)

            case recovery_action do
              :retry ->
                Logger.info("ErrorHandler recommends retry for job: #{job_id}")
                # Broadcast job failure with retry recovery action
                PubSubEvents.emit_job_failed(run.session_id, job_id, agent_id, reason, :retry)

                # Reset job state for retry (ErrorHandler handles backoff)
                run = State.update_job_state(run, job_id, :pending)

                run =
                  Prismatic.Orchestration.Workflow.State.increment_job_retry_count(run, job_id)

                execute_job(run, job_def)

              :fallback ->
                Logger.info("ErrorHandler recommends fallback for job: #{job_id}")
                # Broadcast job failure with fallback recovery action
                PubSubEvents.emit_job_failed(run.session_id, job_id, agent_id, reason, :fallback)

                # Attempt fallback execution (simplified for MVP)
                run =
                  State.record_job_error(run, job_id, "Failed, attempting fallback: #{reason}")

                # Mark as failed for now - full fallback implementation in future iteration
                updated_plan = Scheduler.mark_job_failed(run.execution_plan, job_id, reason)
                run = %{run | execution_plan: updated_plan}
                {:ok, _failed_job} = Job.fail(running_job, reason)
                run

              :skip ->
                Logger.info("ErrorHandler recommends skipping job: #{job_id}")
                # Broadcast job failure with skip recovery action
                PubSubEvents.emit_job_failed(run.session_id, job_id, agent_id, reason, :skip)

                # Skip job but continue workflow
                run = State.record_job_error(run, job_id, "Skipped: #{reason}")
                updated_plan = Scheduler.mark_job_skipped(run.execution_plan, job_id)
                run = %{run | execution_plan: updated_plan}
                {:ok, _skipped_job} = Job.complete(running_job, %{skipped: true, reason: reason})
                run

              :fail_workflow ->
                Logger.error(
                  "ErrorHandler recommends failing workflow due to critical job: #{job_id}"
                )

                run = State.record_job_error(run, job_id, reason)
                updated_plan = Scheduler.mark_job_failed(run.execution_plan, job_id, reason)
                run = %{run | execution_plan: updated_plan}
                {:ok, _failed_job} = Job.fail(running_job, reason)
                State.fail_workflow(run, "Critical job failed: #{job_id} - #{reason}")

              :circuit_open ->
                Logger.warning("Circuit breaker open for job agent: #{job_id}")
                run = State.record_job_error(run, job_id, "Circuit breaker open: #{reason}")
                updated_plan = Scheduler.mark_job_failed(run.execution_plan, job_id, reason)
                run = %{run | execution_plan: updated_plan}
                {:ok, _failed_job} = Job.fail(running_job, "Circuit breaker open")
                run
            end
        end

      {:error, reason} ->
        Logger.error("Failed to enqueue job #{job_id}: #{inspect(reason)}")
        State.record_job_error(run, job_id, "Failed to enqueue: #{inspect(reason)}")
    end
  end

  defp execute_job_logic(job_id, job_spec, run) do
    # STAGE 3: Live agent execution via AgentBridge
    Logger.info("Executing job: #{job_id} with agent: #{job_spec.agent_id} via AgentBridge")

    # Execute agent via unified orchestration bridge
    case AgentBridge.execute_agent(
           job_spec.agent_id,
           job_spec.inputs,
           timeout: Map.get(job_spec, :timeout_ms, 30_000),
           session_id: run.session_id,
           priority: :normal
         ) do
      {:ok, result} ->
        Logger.info("Agent execution successful: #{job_id}", %{
          agent_id: job_spec.agent_id,
          duration_ms: result.duration_ms
        })

        # Record success for circuit breaker and monitoring
        ErrorHandler.record_success(job_spec.agent_id, %{
          job_id: job_id,
          session_id: run.session_id,
          duration_ms: result.duration_ms
        })

        # Transform AgentBridge result to workflow output format
        workflow_output = %{
          agent_id: result.agent_id,
          output: result.output,
          duration_ms: result.duration_ms,
          metadata: result.metadata,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          execution_path: "agent_bridge"
        }

        {:ok, workflow_output}

      {:error, :agent_unavailable_queued} ->
        # Agent unavailable but queued for retry - return temporary result
        Logger.warning("Agent unavailable, queued for retry: #{job_id}")
        {:error, "Agent #{job_spec.agent_id} temporarily unavailable"}

      {:error, reason} = error ->
        Logger.error("Agent execution failed: #{job_id}, reason: #{inspect(reason)}")
        error
    end
  end

  # generate_mock_output/2 removed - replaced with AgentBridge.execute_agent/3

  defp resolve_job_inputs(%{inputs: inputs}, run) when is_map(inputs) do
    # Resolve template variables in inputs
    # {{ workflow.params.key }} -> run.params.key
    # {{ jobs.job_id.output }} -> run.job_states["job_id"].output

    Enum.into(inputs, %{}, fn {key, value} ->
      resolved_value = resolve_template_value(value, run)
      {key, resolved_value}
    end)
  end

  defp resolve_job_inputs(_job_def, _run), do: %{}

  defp resolve_template_value(value, run) when is_binary(value) do
    # Simple template resolution (improved version would use DSL.interpolate_inputs/3)
    cond do
      String.contains?(value, "{{ workflow.params.") ->
        # Extract param key
        key =
          value
          |> String.replace("{{ workflow.params.", "")
          |> String.replace(" }}", "")
          |> String.trim()

        Map.get(run.params, key, value)

      String.contains?(value, "{{ jobs.") ->
        # Extract job ID and field
        [job_id, field] =
          value
          |> String.replace("{{ jobs.", "")
          |> String.replace(" }}", "")
          |> String.trim()
          |> String.split(".")

        job_output = State.get_job_output(run, job_id)

        if field == "output" do
          job_output
        else
          value
        end

      true ->
        value
    end
  end

  defp resolve_template_value(value, _run), do: value

  defp get_error_handling_strategy(run) do
    error_handling = Map.get(run.execution_plan.workflow, :error_handling, %{})

    %{
      strategy: Map.get(error_handling, :strategy, :fail_fast),
      max_failures: Map.get(error_handling, :max_failures, 0)
    }
  end

  defp skip_blocked_jobs(run) do
    # Find jobs that are pending but can't run due to failed dependencies
    pending_job_ids =
      run.execution_plan.execution_order
      |> Enum.filter(fn job_id ->
        state = Map.get(run.execution_plan.job_states, job_id)
        state == :pending
      end)

    Enum.reduce(pending_job_ids, run, fn job_id, run_acc ->
      # Check if any dependency failed
      job = Enum.find(run.execution_plan.workflow.jobs, fn j -> j.id == job_id end)
      deps = Map.get(job, :depends_on, [])

      has_failed_dep =
        Enum.any?(deps, fn dep_id ->
          MapSet.member?(run.execution_plan.failed_jobs, dep_id)
        end)

      if has_failed_dep do
        Logger.info("Skipping job #{job_id} due to failed dependency")

        # Mark as skipped
        run_acc = State.update_job_state(run_acc, job_id, :skipped)

        updated_plan = Scheduler.mark_job_skipped(run_acc.execution_plan, job_id)
        %{run_acc | execution_plan: updated_plan}
      else
        run_acc
      end
    end)
  end

  defp generate_session_id do
    "sess-wf-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  # Workflow Registry Management

  defp ensure_workflow_registry do
    # Check if table exists, create if not
    case :ets.info(@workflow_registry) do
      :undefined ->
        try do
          :ets.new(@workflow_registry, [:named_table, :set, :public])
          Logger.debug("Created workflow registry ETS table")
          :ok
        rescue
          ArgumentError ->
            # Table already exists (race condition)
            :ok
        end

      _ ->
        :ok
    end
  end

  defp register_workflow(session_id, run) do
    ensure_workflow_registry()
    :ets.insert(@workflow_registry, {session_id, run})
    Logger.debug("Registered workflow: #{session_id}")
  end

  defp unregister_workflow(session_id) do
    ensure_workflow_registry()
    :ets.delete(@workflow_registry, session_id)
    Logger.debug("Unregistered workflow: #{session_id}")
  end
end
